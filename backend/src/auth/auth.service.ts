import { HttpException, Injectable } from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import * as bcrypt from 'bcrypt';
import { createHash, createHmac, randomBytes, randomInt, randomUUID, timingSafeEqual } from 'crypto';
import { PrismaService } from '../prisma/prisma.service';
import { SmsService } from './sms.service';
import { RegisterDto } from './auth.dto';

const OTP_TTL_MS = 5 * 60_000;
const OTP_COOLDOWN_MS = 60_000;
const OTP_MAX_ATTEMPTS = 5;
const REFRESH_TTL_MS = 30 * 24 * 3600_000;
const DUMMY_HASH = bcrypt.hashSync('dummy-password', 12); // constant-time-ish login for unknown phones

export const fail = (status: number, code: string, message: string) =>
  new HttpException({ statusCode: status, message, code }, status);

@Injectable()
export class AuthService {
  constructor(private prisma: PrismaService, private jwt: JwtService, private sms: SmsService) {}

  private otpHash = (code: string) =>
    createHmac('sha256', process.env.OTP_PEPPER!).update(code).digest('hex');
  private sha = (v: string) => createHash('sha256').update(v).digest('hex');

  async toUserDto(u: any) {
    const m = await this.prisma.tenantMember.findFirst({ where: { userId: u.id, role: 'OWNER' } });
    return {
      id: u.id, fullName: u.fullName, phone: u.phone, role: u.role, email: u.email ?? null,
      isVerified: u.isVerified, nicStatus: u.nicStatus, locale: u.locale, tenantId: m?.tenantId ?? null,
    };
  }

  private async issueOtp(userId: string, phone: string, purpose: string) {
    const last = await this.prisma.otpCode.findFirst({ where: { userId, purpose }, orderBy: { createdAt: 'desc' } });
    if (last && Date.now() - last.createdAt.getTime() < OTP_COOLDOWN_MS)
      throw fail(429, 'OTP_COOLDOWN', 'Please wait before requesting another code');
    await this.prisma.otpCode.updateMany({ where: { userId, purpose, consumedAt: null }, data: { consumedAt: new Date() } });
    const code = String(randomInt(100000, 1000000));
    await this.prisma.otpCode.create({
      data: { userId, purpose, codeHash: this.otpHash(code), expiresAt: new Date(Date.now() + OTP_TTL_MS) },
    });
    await this.sms.send(phone, `Trust Me code: ${code}. Valid for 5 minutes.`);
  }

  private async checkOtp(userId: string, purpose: string, code: string) {
    const otp = await this.prisma.otpCode.findFirst({ where: { userId, purpose, consumedAt: null }, orderBy: { createdAt: 'desc' } });
    if (!otp) throw fail(400, 'OTP_INVALID', 'Invalid code');
    if (otp.expiresAt < new Date()) throw fail(400, 'OTP_EXPIRED', 'Code expired');
    if (otp.attempts >= OTP_MAX_ATTEMPTS) throw fail(429, 'OTP_ATTEMPTS', 'Too many attempts. Request a new code');
    const ok = timingSafeEqual(Buffer.from(this.otpHash(code)), Buffer.from(otp.codeHash));
    if (!ok) {
      await this.prisma.otpCode.update({ where: { id: otp.id }, data: { attempts: { increment: 1 } } });
      throw fail(400, 'OTP_INVALID', 'Invalid code');
    }
    await this.prisma.otpCode.update({ where: { id: otp.id }, data: { consumedAt: new Date() } });
  }

  private async newSession(user: any, familyId = randomUUID()) {
    const refreshToken = randomBytes(48).toString('base64url');
    await this.prisma.refreshToken.create({
      data: { userId: user.id, tokenHash: this.sha(refreshToken), familyId, expiresAt: new Date(Date.now() + REFRESH_TTL_MS) },
    });
    const accessToken = await this.jwt.signAsync({ sub: user.id, role: user.role }, { expiresIn: '15m' });
    return { accessToken, refreshToken };
  }

  async register(d: RegisterDto) {
    if (d.role === 'BUSINESS_OWNER' && !d.businessName?.trim())
      throw fail(400, 'BUSINESS_NAME_REQUIRED', 'Business name is required');
    const email = d.email?.trim() || null;
    const existing = await this.prisma.user.findUnique({ where: { phone: d.phone } });
    if (existing?.isVerified) throw fail(409, 'PHONE_EXISTS', 'This phone number is already registered');
    if (email) {
      const e = await this.prisma.user.findUnique({ where: { email } });
      if (e && e.id !== existing?.id) throw fail(409, 'EMAIL_EXISTS', 'This email is already in use');
    }
    const passwordHash = await bcrypt.hash(d.password, 12);
    const data = { fullName: d.fullName.trim(), passwordHash, role: d.role as any, locale: d.locale, email };

    const user = await this.prisma.$transaction(async (tx) => {
      if (existing) return tx.user.update({ where: { id: existing.id }, data }); // retry before verifying
      const u = await tx.user.create({ data: { ...data, phone: d.phone } });
      if (d.role !== 'CUSTOMER') {
        const t = await tx.tenant.create({
          data: { name: d.businessName?.trim() || `${d.fullName.trim()}'s workspace`, type: d.role === 'BUSINESS_OWNER' ? 'BUSINESS' : 'LENDER' },
        });
        await tx.tenantMember.create({ data: { tenantId: t.id, userId: u.id, role: 'OWNER' } });
      }
      return u;
    });
    await this.issueOtp(user.id, user.phone, 'REGISTER');
    return { phone: user.phone, otpExpiresInSeconds: OTP_TTL_MS / 1000 };
  }

  async verifyOtp(phone: string, code: string) {
    const user = await this.prisma.user.findUnique({ where: { phone } });
    if (!user) throw fail(400, 'OTP_INVALID', 'Invalid code');
    await this.checkOtp(user.id, 'REGISTER', code);
    const verified = await this.prisma.user.update({ where: { id: user.id }, data: { isVerified: true } });
    return { ...(await this.newSession(verified)), user: await this.toUserDto(verified) };
  }

  async resendOtp(phone: string) {
    const user = await this.prisma.user.findUnique({ where: { phone } });
    if (user && !user.isVerified) await this.issueOtp(user.id, phone, 'REGISTER');
  }

  async login(phone: string, password: string) {
    const user = await this.prisma.user.findUnique({ where: { phone } });
    const ok = await bcrypt.compare(password, user?.passwordHash ?? DUMMY_HASH);
    if (!user || !ok) throw fail(401, 'INVALID_CREDENTIALS', 'Incorrect phone number or password');
    if (!user.isVerified) {
      await this.issueOtp(user.id, phone, 'REGISTER').catch(() => undefined);
      throw fail(403, 'PHONE_NOT_VERIFIED', 'Please verify your phone number');
    }
    return { ...(await this.newSession(user)), user: await this.toUserDto(user) };
  }

  async refresh(token: string) {
    const rec = await this.prisma.refreshToken.findUnique({ where: { tokenHash: this.sha(token) } });
    if (!rec) throw fail(401, 'INVALID_REFRESH', 'Session expired');
    if (rec.revokedAt) { // reuse of a rotated token => revoke the whole family
      await this.prisma.refreshToken.updateMany({ where: { familyId: rec.familyId, revokedAt: null }, data: { revokedAt: new Date() } });
      throw fail(401, 'REFRESH_REUSED', 'Session expired');
    }
    if (rec.expiresAt < new Date()) throw fail(401, 'INVALID_REFRESH', 'Session expired');
    const user = await this.prisma.user.findUnique({ where: { id: rec.userId } });
    if (!user) throw fail(401, 'INVALID_REFRESH', 'Session expired');
    const claimed = await this.prisma.refreshToken.updateMany({ where: { id: rec.id, revokedAt: null }, data: { revokedAt: new Date() } });
    if (claimed.count === 0) throw fail(401, 'REFRESH_REUSED', 'Session expired');
    return this.newSession(user, rec.familyId);
  }

  async logout(token: string) {
    const rec = await this.prisma.refreshToken.findUnique({ where: { tokenHash: this.sha(token) } });
    if (rec) await this.prisma.refreshToken.updateMany({ where: { familyId: rec.familyId, revokedAt: null }, data: { revokedAt: new Date() } });
  }

  async forgotPassword(phone: string) {
    const user = await this.prisma.user.findUnique({ where: { phone } });
    if (user?.isVerified) await this.issueOtp(user.id, phone, 'PASSWORD_RESET').catch(() => undefined);
  }

  async resetPassword(phone: string, code: string, newPassword: string) {
    const user = await this.prisma.user.findUnique({ where: { phone } });
    if (!user) throw fail(400, 'OTP_INVALID', 'Invalid code');
    await this.checkOtp(user.id, 'PASSWORD_RESET', code);
    await this.prisma.$transaction([
      this.prisma.user.update({ where: { id: user.id }, data: { passwordHash: await bcrypt.hash(newPassword, 12) } }),
      this.prisma.refreshToken.updateMany({ where: { userId: user.id, revokedAt: null }, data: { revokedAt: new Date() } }),
    ]);
  }
}
