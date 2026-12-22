import 'reflect-metadata';
import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { ThrottlerStorage } from '@nestjs/throttler';
import request from 'supertest';

process.env.DATABASE_URL = process.env.TEST_DATABASE_URL ?? 'postgresql://trustme:trustme@localhost:5432/trustme_test';
process.env.JWT_SECRET = 'e2e-secret';
process.env.OTP_PEPPER = 'e2e-pepper';

const PNG = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
const codes: Record<string, string> = {};
const day = (offset: number) => new Date(Date.now() + offset * 86400_000).toISOString().slice(0, 10);

describe('Finance, agreements, admin and rentals (e2e)', () => {
  let app: INestApplication;
  let prisma: any;
  let reminders: any;
  let n = 0;

  const as = (token: string) => {
    const h = { Authorization: `Bearer ${token}` };
    const s = () => request(app.getHttpServer());
    return {
      get: (p: string) => s().get(`/api/v1${p}`).set(h),
      post: (p: string, b: object = {}) => s().post(`/api/v1${p}`).set(h).send(b),
      patch: (p: string, b: object) => s().patch(`/api/v1${p}`).set(h).send(b),
    };
  };

  async function signUp(role: string) {
    const phone = `+9477200${String(++n).padStart(4, '0')}`;
    const s = () => request(app.getHttpServer());
    await s().post('/api/v1/auth/register').send({ fullName: 'Test User', phone, role, password: 'password123', locale: 'en', businessName: 'Test' }).expect(201);
    const res = await s().post('/api/v1/auth/otp/verify').send({ phone, code: codes[phone] }).expect(200);
    return { phone, id: res.body.user.id, api: as(res.body.accessToken), token: res.body.accessToken };
  }

  beforeAll(async () => {
    const { AppModule } = await import('../src/app.module');
    const { configureApp } = await import('../src/app.setup');
    const { SmsService } = await import('../src/auth/sms.service');
    const { PrismaService } = await import('../src/prisma/prisma.service');
    const { RemindersService } = await import('../src/ops/reminders.service');
    const mod = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(SmsService)
      .useValue({ send: async (p: string, t: string) => { codes[p] = t.match(/\d{6}/)![0]; } })
      .overrideProvider(ThrottlerStorage)
      .useValue({ increment: async () => ({ totalHits: 0, timeToExpire: 0, isBlocked: false, timeToBlockExpire: 0 }) })
      .compile();
    app = mod.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
    reminders = app.get(RemindersService);
  });

  // TRUNCATE bypasses the append-only row trigger; test database only.
  beforeEach(() => prisma.$executeRawUnsafe('TRUNCATE "User", "Tenant", "Notification" CASCADE'));
  afterAll(() => app.close());

  async function shop() {
    const owner = await signUp('BUSINESS_OWNER');
    const buyer = await signUp('CUSTOMER');
    const customer = (await owner.api.post('/customers', { name: 'Buyer', phone: buyer.phone, creditLimit: '1000' }).expect(201)).body;
    const account = (await owner.api.post(`/customers/${customer.id}/credit`).expect(201)).body;
    const entry = (type: string, amount: string, key: string) =>
      owner.api.post(`/accounts/${account.id}/entries`, { type, amount, idempotencyKey: key });
    return { owner, buyer, customer, account, entry };
  }

  async function loan(firstDueDate = day(30)) {
    const lender = await signUp('MONEY_LENDER');
    const borrower = await signUp('CUSTOMER');
    const customer = (await lender.api.post('/customers', { name: 'Borrower', phone: borrower.phone }).expect(201)).body;
    const account = (await lender.api.post('/loans', { customerId: customer.id, principal: '1000', interestRate: '10', installments: 3, frequency: 'MONTHLY', firstDueDate }).expect(201)).body;
    const path = `/accounts/${account.id}/agreement`;
    const sign = async (who: typeof lender) => {
      const current = (await who.api.get(path).expect(200)).body;
      await who.api.post(`${path}/otp`).expect(204);
      return who.api.post(`${path}/sign`, { versionId: current.versionId, code: codes[who.phone], imagePng: PNG });
    };
    return { lender, borrower, account, path, sign };
  }

  it('keeps an exact balance, enforces limits and treats retries as one payment', async () => {
    const { entry } = await shop();
    await entry('CHARGE', '0.10', 'key-00000001').expect(201);
    await entry('CHARGE', '0.20', 'key-00000002').expect(201);
    await entry('PAYMENT', '0.30', 'key-00000003').expect(201);
    const again = await entry('PAYMENT', '0.30', 'key-00000003').expect(201);
    expect(again.body.balance).toBe('0.00');
    expect(again.body.entries).toHaveLength(3);
    await entry('PAYMENT', '0.31', 'key-00000003').expect(409);
    await entry('PAYMENT', '1', 'key-00000004').expect(409);
    await entry('CHARGE', '1000.01', 'key-00000005').expect(409);
    await entry('CHARGE', '-5', 'key-00000006').expect(400);
    await entry('CHARGE', '0', 'key-00000007').expect(400);
  });

  it('never lets parallel payments overdraw an account', async () => {
    const { entry } = await shop();
    await entry('CHARGE', '100', 'key-charge-1').expect(201);
    const results = await Promise.all([1, 2, 3, 4, 5].map((i) => entry('PAYMENT', '60', `key-parallel-${i}`)));
    expect(results.map((r) => r.status).sort()).toEqual([201, 409, 409, 409, 409]);
  });

  it('corrects mistakes by reversal and forbids editing history', async () => {
    const { owner, entry, account } = await shop();
    const posted = (await entry('CHARGE', '250', 'key-reverse-1').expect(201)).body;
    const id = posted.entries[0].id;
    const after = await owner.api.post(`/entries/${id}/reverse`, { reason: 'wrong amount' }).expect(201);
    expect(after.body.balance).toBe('0.00');
    await expect(prisma.ledgerEntry.updateMany({ where: { accountId: account.id }, data: { amount: 1 } })).rejects.toThrow();
  });

  it('isolates tenants but lets the customer see their own account', async () => {
    const { buyer, account, customer } = await shop();
    const other = await signUp('BUSINESS_OWNER');
    const stranger = await signUp('CUSTOMER');
    await other.api.get(`/accounts/${account.id}`).expect(404);
    await stranger.api.get(`/accounts/${account.id}`).expect(404);
    await other.api.get(`/customers/${customer.id}/accounts`).expect(404);
    await buyer.api.get(`/accounts/${account.id}`).expect(200);
    await buyer.api.post(`/accounts/${account.id}/entries`, { type: 'PAYMENT', amount: '1', idempotencyKey: 'key-customer' }).expect(403);
  });

  it('disburses a loan only after both parties sign the version they read', async () => {
    const { lender, borrower, account, path, sign } = await loan();
    expect(account.schedule.map((s: any) => s.amount)).toEqual(['366.66', '366.66', '366.68']);
    const pay = () => lender.api.post(`/accounts/${account.id}/entries`, { type: 'PAYMENT', amount: '366.66', idempotencyKey: 'key-loan-pay' });
    await pay().expect(409);
    const v1 = (await lender.api.post(path, { terms: 'Repay on time please.' }).expect(201)).body;
    await borrower.api.post(path, { terms: 'Borrower cannot draft.' }).expect(403);
    await (await sign(lender)).body;
    await lender.api.post(path, { terms: 'Amended repayment terms.' }).expect(201);
    await borrower.api.post(`${path}/otp`).expect(204);
    await borrower.api.post(`${path}/sign`, { versionId: v1.versionId, code: codes[borrower.phone], imagePng: PNG }).expect(409);
    await prisma.otpCode.deleteMany();
    expect((await sign(lender)).status).toBe(201);
    expect((await sign(borrower)).body.fullySigned).toBe(true);
    expect((await lender.api.get(`/accounts/${account.id}`)).body).toMatchObject({ status: 'ACTIVE', balance: '1100.00' });
    const paid = (await pay().expect(201)).body;
    expect(paid.schedule.map((s: any) => s.status)).toEqual(['PAID', 'UPCOMING', 'UPCOMING']);
    const pdf = await lender.api.get(`${path}/pdf`).expect(200);
    expect(pdf.headers['content-type']).toBe('application/pdf');
  });

  it('sends each due reminder once', async () => {
    const { lender, borrower, account, path, sign } = await loan(day(2));
    await lender.api.post(path, { terms: 'Repay on time please.' }).expect(201);
    await sign(lender);
    await sign(borrower);
    await reminders.run();
    await reminders.run();
    const list = (await borrower.api.get('/notifications').expect(200)).body;
    expect(list).toHaveLength(1);
    expect((await lender.api.get('/dashboard').expect(200)).body.outstanding).toBe('1100.00');
    await borrower.api.post('/disputes', { accountId: account.id, reason: 'The amount is wrong' }).expect(201);
  });

  it('restricts admin endpoints and reviews NIC submissions', async () => {
    const user = await signUp('CUSTOMER');
    const admin = await signUp('CUSTOMER');
    await user.api.post('/users/me/nic', { nicNumber: '901234567V' }).expect(201);
    await admin.api.get('/admin/nic-reviews').expect(403);
    await prisma.user.update({ where: { id: admin.id }, data: { role: 'ADMIN' } });
    expect((await admin.api.get('/admin/nic-reviews').expect(200)).body).toHaveLength(1);
    await admin.api.patch(`/admin/users/${user.id}/nic`, { status: 'VERIFIED' }).expect(200);
  });

  it('prevents double booking and reverses the charge on cancellation', async () => {
    const { owner, customer } = await shop();
    const vehicle = (await owner.api.post('/rentals/vehicles', { regNo: 'cab-1234', model: 'Aqua', dailyRate: '5000' }).expect(201)).body;
    const book = (a: number, b: number) => owner.api.post('/rentals/bookings', { vehicleId: vehicle.id, customerId: customer.id, startDate: day(a), endDate: day(b) });
    const first = (await book(5, 8).expect(201)).body;
    await book(7, 9).expect(409);
    await book(8, 9).expect(201);
    expect((await owner.api.get(`/accounts/${first.accountId}`)).body.balance).toBe('15000.00');
    await owner.api.patch(`/rentals/bookings/${first.id}`, { status: 'CANCELLED' }).expect(200);
    expect((await owner.api.get(`/accounts/${first.accountId}`)).body.balance).toBe('0.00');
  });
});
