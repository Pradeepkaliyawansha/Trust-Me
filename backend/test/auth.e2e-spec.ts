import 'reflect-metadata';
import { INestApplication } from '@nestjs/common';
import { Test } from '@nestjs/testing';
import { ThrottlerStorage } from '@nestjs/throttler';
import request from 'supertest';

// Use a disposable database: every test run wipes it.
process.env.DATABASE_URL = process.env.TEST_DATABASE_URL ?? 'postgresql://trustme:trustme@localhost:5432/trustme_test';
process.env.JWT_SECRET = 'e2e-secret';
process.env.OTP_PEPPER = 'e2e-pepper';

const sent: { phone: string; code: string }[] = [];
const lastCode = (phone: string) => [...sent].reverse().find((m) => m.phone === phone)!.code;

describe('Auth and profile (e2e)', () => {
  let app: INestApplication;
  let prisma: any;
  const api = () => request(app.getHttpServer());
  const post = (path: string, body: object) => api().post(`/api/v1${path}`).send(body);
  const skipCooldown = () => prisma.otpCode.updateMany({ data: { createdAt: new Date(Date.now() - 120_000) } });

  const base = { fullName: 'Nimal Perera', password: 'password123', locale: 'en' };

  async function signUp(phone: string, role = 'CUSTOMER', extra: object = {}) {
    await post('/auth/register', { ...base, phone, role, ...extra }).expect(201);
    const res = await post('/auth/otp/verify', { phone, code: lastCode(phone) }).expect(200);
    return res.body as { accessToken: string; refreshToken: string; user: any };
  }

  beforeAll(async () => {
    // Imported here so the env above is set before module decorators read it.
    const { AppModule } = await import('../src/app.module');
    const { configureApp } = await import('../src/app.setup');
    const { SmsService } = await import('../src/auth/sms.service');
    const { PrismaService } = await import('../src/prisma/prisma.service');

    const mod = await Test.createTestingModule({ imports: [AppModule] })
      .overrideProvider(SmsService)
      .useValue({ send: async (phone: string, text: string) => { sent.push({ phone, code: text.match(/\d{6}/)![0] }); } })
      .overrideProvider(ThrottlerStorage) // rate limits are not under test here
      .useValue({ increment: async () => ({ totalHits: 0, timeToExpire: 0, isBlocked: false, timeToBlockExpire: 0 }) })
      .compile();
    app = mod.createNestApplication();
    configureApp(app);
    await app.init();
    prisma = app.get(PrismaService);
  });

  beforeEach(async () => {
    await prisma.$executeRawUnsafe('TRUNCATE "User", "Tenant" CASCADE'); // test database only
    sent.length = 0;
  });

  afterAll(async () => { await app.close(); });

  it('registers a business owner, verifies the OTP and returns a workspace', async () => {
    const s = await signUp('+94771000001', 'BUSINESS_OWNER', { businessName: 'Perera Stores' });
    expect(s.user).toMatchObject({ role: 'BUSINESS_OWNER', isVerified: true, nicStatus: 'NOT_SUBMITTED' });
    expect(s.user.tenantId).toBeTruthy();
    expect(s.user.passwordHash).toBeUndefined();
    await api().get('/api/v1/auth/me').set('Authorization', `Bearer ${s.accessToken}`).expect(200);
  });

  it('rejects self-registration as ADMIN', async () => {
    await post('/auth/register', { ...base, phone: '+94771000002', role: 'ADMIN' }).expect(400);
  });

  it('rotates refresh tokens and revokes the family on reuse', async () => {
    const s = await signUp('+94771000003');
    const rotated = (await post('/auth/refresh', { refreshToken: s.refreshToken }).expect(200)).body;
    await post('/auth/refresh', { refreshToken: s.refreshToken }).expect(401);
    await post('/auth/refresh', { refreshToken: rotated.refreshToken }).expect(401);
  });

  it('invalidates the refresh token on logout', async () => {
    const s = await signUp('+94771000004');
    await post('/auth/logout', { refreshToken: s.refreshToken }).expect(204);
    await post('/auth/refresh', { refreshToken: s.refreshToken }).expect(401);
  });

  it('locks a code after five wrong guesses, even when sent in parallel', async () => {
    const phone = '+94771000005';
    await post('/auth/register', { ...base, phone, role: 'CUSTOMER' }).expect(201);
    const code = lastCode(phone);
    const wrong = code === '000000' ? '111111' : '000000';
    const results = await Promise.all(Array.from({ length: 12 }, () => post('/auth/otp/verify', { phone, code: wrong })));
    expect(results.filter((r) => r.status === 400)).toHaveLength(5);
    expect(results.filter((r) => r.status === 429)).toHaveLength(7);
    await post('/auth/otp/verify', { phone, code }).expect(429);
  });

  it('does not overwrite a pending password during the OTP cooldown', async () => {
    const phone = '+94771000006';
    await post('/auth/register', { ...base, phone, role: 'CUSTOMER' }).expect(201);
    await post('/auth/register', { ...base, password: 'attacker-pass', phone, role: 'CUSTOMER' }).expect(429);
    await post('/auth/otp/verify', { phone, code: lastCode(phone) }).expect(200);
    await post('/auth/login', { phone, password: 'attacker-pass' }).expect(401);
    await post('/auth/login', { phone, password: base.password }).expect(200);
  });

  it('creates a workspace when an unverified user retries with another role', async () => {
    const phone = '+94771000007';
    await post('/auth/register', { ...base, phone, role: 'CUSTOMER' }).expect(201);
    await skipCooldown();
    const s = await signUp(phone, 'MONEY_LENDER');
    expect(s.user.tenantId).toBeTruthy();
    expect(await prisma.tenant.count()).toBe(1);
  });

  it('resets the password and ends existing sessions', async () => {
    const phone = '+94771000008';
    const s = await signUp(phone);
    await skipCooldown();
    await post('/auth/password/forgot', { phone }).expect(204);
    await post('/auth/password/reset', { phone, code: lastCode(phone), newPassword: 'brand-new-pass' }).expect(204);
    await post('/auth/refresh', { refreshToken: s.refreshToken }).expect(401);
    await post('/auth/login', { phone, password: 'brand-new-pass' }).expect(200);
  });

  it('updates the profile and queues the NIC for review', async () => {
    const s = await signUp('+94771000009');
    const auth = { Authorization: `Bearer ${s.accessToken}` };
    const patched = await api().patch('/api/v1/users/me').set(auth).send({ fullName: 'Kamal', email: null }).expect(200);
    expect(patched.body.fullName).toBe('Kamal');
    await api().patch('/api/v1/users/me').set(auth).send({ role: 'ADMIN' }).expect(400);
    const nic = await api().post('/api/v1/users/me/nic').set(auth).send({ nicNumber: '901234567v' }).expect(201);
    expect(nic.body.nicStatus).toBe('PENDING');
  });
});
