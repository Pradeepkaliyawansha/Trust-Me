import { Body, Controller, Get, HttpCode, Param, ParseUUIDPipe, Post, StreamableFile, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { CurrentUser, JwtAuthGuard } from '../auth/jwt.strategy';
import { DraftDto, SignDto } from './agreements.dto';
import { AgreementsService } from './agreements.service';

@UseGuards(JwtAuthGuard)
@Controller('accounts/:id/agreement')
export class AgreementsController {
  constructor(private agreements: AgreementsService) {}

  @Get() get(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string) { return this.agreements.get(u, id); }
  @Post() draft(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string, @Body() d: DraftDto) { return this.agreements.draft(u, id, d.terms); }
  @Throttle({ default: { limit: 3, ttl: 60_000 } }) @Post('otp') @HttpCode(204)
  otp(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string) { return this.agreements.sendOtp(u, id); }
  @Post('sign') sign(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string, @Body() d: SignDto) { return this.agreements.sign(u, id, d); }
  @Get('pdf') async pdf(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string) {
    return new StreamableFile(await this.agreements.pdf(u, id), { type: 'application/pdf', disposition: 'attachment; filename="agreement.pdf"' });
  }
}
