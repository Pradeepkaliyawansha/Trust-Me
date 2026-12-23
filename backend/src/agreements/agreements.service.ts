import { Injectable } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { createHash } from 'crypto';
import PDFDocument = require('pdfkit');
import { AuthService, fail } from '../auth/auth.service';
import { FinanceService } from '../finance/finance.service';
import { PrismaService } from '../prisma/prisma.service';
import { SignDto } from './agreements.dto';

@Injectable()
export class AgreementsService {
  constructor(private prisma: PrismaService, private finance: FinanceService, private auth: AuthService) {}

  private latest(accountId: string, db: Prisma.TransactionClient = this.prisma) {
    return db.agreementVersion.findFirst({
      where: { agreement: { accountId } }, orderBy: { version: 'desc' }, include: { signatures: true },
    });
  }

  async get(user: any, accountId: string) {
    await this.finance.account(user, accountId); // tenant or own-customer check
    const v = await this.latest(accountId);
    if (!v) throw fail(404, 'NO_AGREEMENT', 'No agreement has been drafted yet');
    const signedBy = v.signatures.map((s) => s.party);
    return { versionId: v.id, version: v.version, content: v.content, sha256: v.sha256, signedBy, fullySigned: signedBy.length === 2 };
  }

  async draft(user: any, accountId: string, terms: string) {
    const tenantId = await this.finance.staff(user);
    await this.prisma.$transaction(async (tx) => {
      // Same row lock as signing, so nobody signs a version while it is replaced.
      await tx.$queryRaw`SELECT id FROM "Account" WHERE id = ${accountId}::uuid FOR UPDATE`;
      const a = await tx.account.findFirst({
        where: { id: accountId, tenantId },
        include: { customer: { include: { tenant: true } }, installments: { orderBy: { seq: 'asc' } } },
      });
      if (!a) throw fail(404, 'NOT_FOUND', 'Not found');
      const content = [
        `Provider: ${a.customer.tenant.name}`,
        `Customer: ${a.customer.name} (${a.customer.phone})`,
        `Account: ${a.id} (${a.type})`,
        ...(a.type === 'LOAN' ? [`Principal: LKR ${a.principal.toFixed(2)}`, `Flat interest for the term: ${a.interestRate.toFixed(2)}%`] : []),
        ...a.installments.map((i) => `Instalment ${i.seq}: LKR ${i.amount.toFixed(2)} due ${i.dueDate.toISOString().slice(0, 10)}`),
        '', 'Terms:', terms.trim(),
      ].join('\n');
      const agreement = await tx.agreement.upsert({ where: { accountId }, create: { accountId }, update: {} });
      const version = (await tx.agreementVersion.count({ where: { agreementId: agreement.id } })) + 1;
      await tx.agreementVersion.create({
        data: { agreementId: agreement.id, version, content, sha256: createHash('sha256').update(content).digest('hex') },
      });
    });
    return this.get(user, accountId);
  }

  private async signer(user: any, accountId: string) {
    await this.finance.account(user, accountId);
    if (user.role === 'CUSTOMER') return 'CUSTOMER';
    const owner = await this.prisma.tenantMember.findFirst({ where: { userId: user.id, role: 'OWNER' } });
    if (!owner) throw fail(403, 'FORBIDDEN', 'Only the owner can sign');
    return 'PROVIDER';
  }

  async sendOtp(user: any, accountId: string) {
    await this.signer(user, accountId);
    await this.auth.issueOtp(user.id, user.phone, `SIGN:${accountId}`);
  }

  async sign(user: any, accountId: string, d: SignDto) {
    const party = await this.signer(user, accountId);
    const stale = () => fail(409, 'VERSION_CHANGED', 'The agreement changed. Review it again');
    if ((await this.latest(accountId))?.id !== d.versionId) throw stale();
    await this.auth.checkOtp(user.id, `SIGN:${accountId}`, d.code);

    await this.prisma.$transaction(async (tx) => {
      await tx.$queryRaw`SELECT id FROM "Account" WHERE id = ${accountId}::uuid FOR UPDATE`;
      const v = await this.latest(accountId, tx);
      if (v?.id !== d.versionId) throw stale();
      if (v.signatures.some((s) => s.party === party)) throw fail(409, 'ALREADY_SIGNED', 'Already signed');
      await tx.signature.create({ data: { versionId: v.id, userId: user.id, party, imagePng: d.imagePng } });
      if (v.signatures.length !== 1) return;

      // Second signature: disburse a pending loan exactly once.
      const a = await tx.account.findUniqueOrThrow({ where: { id: accountId }, include: { installments: true } });
      if (a.type !== 'LOAN' || a.status !== 'PENDING_AGREEMENT') return;
      const total = a.installments.reduce((t, i) => t.plus(i.amount), new Prisma.Decimal(0));
      const entries = [{ type: 'CHARGE', amount: a.principal }, { type: 'INTEREST', amount: total.minus(a.principal) }];
      for (const e of entries.filter((x) => x.amount.gt(0)))
        await tx.ledgerEntry.create({
          data: { ...e, tenantId: a.tenantId, accountId, createdById: user.id, idempotencyKey: `disburse:${accountId}:${e.type}` },
        });
      await tx.account.update({ where: { id: accountId }, data: { status: 'ACTIVE' } });
    });
    return this.get(user, accountId);
  }

  async pdf(user: any, accountId: string): Promise<Buffer> {
    await this.finance.account(user, accountId);
    const v = await this.latest(accountId);
    if (!v) throw fail(404, 'NO_AGREEMENT', 'No agreement has been drafted yet');
    const doc = new PDFDocument({ margin: 50 });
    const chunks: Buffer[] = [];
    const done = new Promise<Buffer>((resolve, reject) => {
      doc.on('data', (c: Buffer) => chunks.push(c)).on('end', () => resolve(Buffer.concat(chunks))).on('error', reject);
    });
    doc.fontSize(16).text(`Trust Me Agreement v${v.version}`).moveDown().fontSize(11).text(v.content).moveDown();
    for (const s of v.signatures) {
      doc.text(`${s.party} signed ${s.signedAt.toISOString()}`);
      doc.image(Buffer.from(s.imagePng, 'base64'), { fit: [200, 80] }).moveDown();
    }
    doc.fontSize(8).text(`SHA-256: ${v.sha256}`);
    doc.end();
    return done;
  }
}
