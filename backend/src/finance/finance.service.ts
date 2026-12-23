import { Injectable } from '@nestjs/common';
import { Prisma, TenantType } from '@prisma/client';
import { fail } from '../auth/auth.service';
import { PrismaService } from '../prisma/prisma.service';
import { CustomerDto, EntryDto, LoanDto } from './finance.dto';

const D = Prisma.Decimal;
const notFound = () => fail(404, 'NOT_FOUND', 'Not found');
const sum = (rows: { amount: Prisma.Decimal }[]) => rows.reduce((t, r) => t.plus(r.amount), new D(0));
const include = {
  customer: true,
  entries: { orderBy: { createdAt: 'asc' as const } },
  installments: { orderBy: { seq: 'asc' as const } },
};
type FullAccount = Prisma.AccountGetPayload<{ include: typeof include }>;

function dueDate(first: Date, i: number, frequency: string) {
  const d = new Date(first);
  if (frequency === 'WEEKLY') d.setUTCDate(d.getUTCDate() + 7 * i);
  else {
    // Clamp so that 31 January is followed by the end of February.
    d.setUTCDate(1);
    d.setUTCMonth(d.getUTCMonth() + i);
    const last = new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth() + 1, 0)).getUTCDate();
    d.setUTCDate(Math.min(first.getUTCDate(), last));
  }
  return d;
}

@Injectable()
export class FinanceService {
  constructor(private prisma: PrismaService) {}

  async staff(user: any, type?: TenantType) {
    const m = await this.prisma.tenantMember.findFirst({ where: { userId: user.id }, include: { tenant: true } });
    if (!m || (type && m.tenant.type !== type)) throw fail(403, 'FORBIDDEN', 'Not allowed');
    return m.tenantId;
  }

  private view(a: FullAccount) {
    // Payments (net of their reversals) settle the oldest installments first.
    const payments = a.entries.filter((e) => e.type === 'PAYMENT');
    const ids = new Set(payments.map((e) => e.id));
    let paid = sum([...payments, ...a.entries.filter((e) => e.reversesId && ids.has(e.reversesId))]).negated();
    const today = new Date(Date.now() + 5.5 * 3600_000).toISOString().slice(0, 10); // Sri Lanka date
    return {
      id: a.id, type: a.type, status: a.status, customerName: a.customer.name,
      balance: sum(a.entries).toFixed(2),
      schedule: a.installments.map((i) => {
        const due = i.dueDate.toISOString().slice(0, 10);
        const covered = paid.gte(i.amount);
        paid = D.max(paid.minus(i.amount), 0);
        return { amount: i.amount.toFixed(2), dueDate: due, status: covered ? 'PAID' : due < today ? 'OVERDUE' : 'UPCOMING' };
      }),
      entries: a.entries.map((e) => ({ id: e.id, type: e.type, note: e.note, amount: e.amount.toFixed(2), createdAt: e.createdAt })),
    };
  }

  private async accounts(where: Prisma.AccountWhereInput) {
    const rows = await this.prisma.account.findMany({ where, include, orderBy: { createdAt: 'desc' } });
    return rows.map((a) => this.view(a));
  }

  async account(user: any, id: string) {
    const m = await this.prisma.tenantMember.findFirst({ where: { userId: user.id } });
    const own: Prisma.AccountWhereInput | null = m ? { tenantId: m.tenantId } : user.role === 'CUSTOMER' ? { customer: { phone: user.phone } } : null;
    const a = own && (await this.prisma.account.findFirst({ where: { id, ...own }, include }));
    if (!a) throw notFound();
    return this.view(a);
  }

  myAccounts(user: any) {
    if (user.role !== 'CUSTOMER') throw fail(403, 'FORBIDDEN', 'Not allowed');
    return this.accounts({ customer: { phone: user.phone } });
  }

  async customers(user: any, q?: string) {
    const tenantId = await this.staff(user);
    const rows = await this.prisma.customer.findMany({
      where: { tenantId, ...(q && { OR: [{ name: { contains: q, mode: 'insensitive' as const } }, { phone: { contains: q } }] }) },
      include: { accounts: { include: { entries: true } } },
      orderBy: { name: 'asc' },
    });
    return rows.map((c) => ({ id: c.id, name: c.name, phone: c.phone, balance: sum(c.accounts.flatMap((a) => a.entries)).toFixed(2) }));
  }

  async addCustomer(user: any, d: CustomerDto) {
    const tenantId = await this.staff(user);
    try {
      const c = await this.prisma.customer.create({ data: { ...d, tenantId } });
      return { id: c.id, name: c.name, phone: c.phone, balance: '0.00' };
    } catch (e: any) {
      if (e.code === 'P2002') throw fail(409, 'CUSTOMER_EXISTS', 'A customer with this phone already exists');
      throw e;
    }
  }

  async customerAccounts(user: any, customerId: string) {
    const tenantId = await this.staff(user);
    if (!(await this.prisma.customer.findFirst({ where: { id: customerId, tenantId } }))) throw notFound();
    return this.accounts({ customerId, tenantId });
  }

  async openCredit(user: any, customerId: string) {
    const tenantId = await this.staff(user, 'BUSINESS');
    const id = await this.prisma.$transaction(async (tx) => {
      // Row lock stops two requests from opening two credit accounts.
      await tx.$queryRaw`SELECT id FROM "Customer" WHERE id = ${customerId}::uuid FOR UPDATE`;
      if (!(await tx.customer.findFirst({ where: { id: customerId, tenantId } }))) throw notFound();
      const existing = await tx.account.findFirst({ where: { customerId, tenantId, type: 'CREDIT' } });
      return (existing ?? (await tx.account.create({ data: { tenantId, customerId, type: 'CREDIT' } }))).id;
    });
    return this.account(user, id);
  }

  async createLoan(user: any, d: LoanDto) {
    const tenantId = await this.staff(user, 'LENDER');
    if (!(await this.prisma.customer.findFirst({ where: { id: d.customerId, tenantId } }))) throw notFound();
    const principal = new D(d.principal);
    const total = principal.plus(principal.times(d.interestRate).dividedBy(100).toDecimalPlaces(2));
    const each = total.dividedBy(d.installments).toDecimalPlaces(2, D.ROUND_DOWN);
    if (each.lte(0)) throw fail(400, 'INVALID_AMOUNT', 'Amount is too small');
    const first = new Date(d.firstDueDate.slice(0, 10));
    const a = await this.prisma.account.create({
      data: {
        tenantId, customerId: d.customerId, type: 'LOAN', status: 'PENDING_AGREEMENT', principal, interestRate: d.interestRate,
        installments: {
          create: Array.from({ length: d.installments }, (_, i) => ({
            seq: i + 1,
            dueDate: dueDate(first, i, d.frequency),
            amount: i === d.installments - 1 ? total.minus(each.times(i)) : each,
          })),
        },
      },
    });
    return this.account(user, a.id);
  }

  async addEntry(user: any, accountId: string, d: EntryDto) {
    const tenantId = await this.staff(user);
    const amount = new D(d.amount);
    if (amount.lte(0)) throw fail(400, 'INVALID_AMOUNT', 'Amount must be positive');
    const signed = d.type === 'PAYMENT' ? amount.negated() : amount;
    await this.locked(tenantId, accountId, async (tx, a) => {
      const prior = await tx.ledgerEntry.findUnique({ where: { tenantId_idempotencyKey: { tenantId, idempotencyKey: d.idempotencyKey } } });
      if (prior) {
        if (prior.accountId === accountId && prior.type === d.type && prior.amount.equals(signed)) return;
        throw fail(409, 'KEY_REUSED', 'This request key was used for a different entry');
      }
      if (a.status !== 'ACTIVE') throw fail(409, 'NOT_ACTIVE', 'The agreement is not signed yet');
      if (d.type === 'CHARGE' && a.type !== 'CREDIT') throw fail(409, 'NOT_ALLOWED', 'Charges apply to shop credit only');
      const next = sum(a.entries).plus(signed);
      if (next.lt(0)) throw fail(409, 'OVERPAYMENT', 'Payment exceeds the balance');
      if (d.type === 'CHARGE' && a.customer.creditLimit && next.gt(a.customer.creditLimit))
        throw fail(409, 'CREDIT_LIMIT', 'Credit limit exceeded');
      await tx.ledgerEntry.create({
        data: { tenantId, accountId, type: d.type, amount: signed, note: d.note, idempotencyKey: d.idempotencyKey, createdById: user.id },
      });
    });
    return this.account(user, accountId);
  }

  async reverse(user: any, entryId: string, reason: string) {
    const tenantId = await this.staff(user);
    const entry = await this.prisma.ledgerEntry.findFirst({ where: { id: entryId, tenantId } });
    if (!entry) throw notFound();
    await this.locked(tenantId, entry.accountId, async (tx, a) => {
      if (entry.type === 'REVERSAL' || a.entries.some((e) => e.reversesId === entry.id))
        throw fail(409, 'ALREADY_REVERSED', 'This entry cannot be reversed');
      if (entry.type !== 'PAYMENT' && a.type !== 'CREDIT') throw fail(409, 'NOT_ALLOWED', 'This charge cannot be reversed here');
      if (sum(a.entries).minus(entry.amount).lt(0)) throw fail(409, 'NEGATIVE_BALANCE', 'Reverse the payment first');
      await tx.ledgerEntry.create({
        data: {
          tenantId, accountId: a.id, type: 'REVERSAL', amount: entry.amount.negated(), note: reason,
          idempotencyKey: `reverse:${entry.id}`, reversesId: entry.id, createdById: user.id,
        },
      });
    });
    return this.account(user, entry.accountId);
  }

  /** Serialises all ledger writes for one account. */
  private locked(tenantId: string, id: string, work: (tx: Prisma.TransactionClient, a: FullAccount) => Promise<void>) {
    return this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "Account" WHERE id = ${id}::uuid FOR UPDATE`;
      const a = await tx.account.findFirst({ where: { id, tenantId }, include });
      if (!a) throw notFound();
      await work(tx, a);
    });
  }
}
