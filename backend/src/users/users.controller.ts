import { Body, Controller, Get, Patch, Post, UseGuards } from '@nestjs/common';
import { AuthService, fail } from '../auth/auth.service';
import { NicDto, UpdateProfileDto } from '../auth/auth.dto';
import { CurrentUser, JwtAuthGuard } from '../auth/jwt.strategy';
import { PrismaService } from '../prisma/prisma.service';

@UseGuards(JwtAuthGuard)
@Controller('users/me')
export class UsersController {
  constructor(private prisma: PrismaService, private auth: AuthService) {}

  @Get() me(@CurrentUser() u: any) { return this.auth.toUserDto(u); }

  @Patch()
  async update(@CurrentUser() u: any, @Body() d: UpdateProfileDto) {
    try {
      const updated = await this.prisma.user.update({
        where: { id: u.id },
        data: {
          ...(d.fullName !== undefined && { fullName: d.fullName.trim() }),
          ...(d.locale !== undefined && { locale: d.locale }),
          ...(d.email !== undefined && { email: d.email.trim() === '' ? null : d.email.trim() }),
        },
      });
      return this.auth.toUserDto(updated);
    } catch (e: any) {
      if (e.code === 'P2002') throw fail(409, 'EMAIL_EXISTS', 'This email is already in use');
      throw e;
    }
  }

  @Post('nic')
  async nic(@CurrentUser() u: any, @Body() d: NicDto) {
    if (u.nicStatus === 'VERIFIED') throw fail(409, 'NIC_VERIFIED', 'Identity already verified');
    try {
      const updated = await this.prisma.user.update({
        where: { id: u.id }, data: { nicNumber: d.nicNumber.toUpperCase(), nicStatus: 'PENDING' },
      });
      return this.auth.toUserDto(updated); // never auto-verified; admin reviews in Phase 7
    } catch (e: any) {
      if (e.code === 'P2002') throw fail(409, 'NIC_EXISTS', 'This NIC is already registered');
      throw e;
    }
  }
}
