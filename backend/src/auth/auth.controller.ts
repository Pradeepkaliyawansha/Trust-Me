import { Body, Controller, Get, HttpCode, Post, UseGuards } from '@nestjs/common';
import { Throttle } from '@nestjs/throttler';
import { AuthService } from './auth.service';
import { CurrentUser, JwtAuthGuard } from './jwt.strategy';
import { LoginDto, PhoneDto, RefreshDto, RegisterDto, ResetPasswordDto, VerifyOtpDto } from './auth.dto';

@Controller('auth')
export class AuthController {
  constructor(private auth: AuthService) {}

  @Throttle({ default: { limit: 5, ttl: 60_000 } }) @Post('register')
  register(@Body() d: RegisterDto) { return this.auth.register(d); }

  @Throttle({ default: { limit: 10, ttl: 60_000 } }) @Post('otp/verify') @HttpCode(200)
  verify(@Body() d: VerifyOtpDto) { return this.auth.verifyOtp(d.phone, d.code); }

  @Throttle({ default: { limit: 3, ttl: 60_000 } }) @Post('otp/resend') @HttpCode(204)
  resend(@Body() d: PhoneDto) { return this.auth.resendOtp(d.phone); }

  @Throttle({ default: { limit: 5, ttl: 60_000 } }) @Post('login') @HttpCode(200)
  login(@Body() d: LoginDto) { return this.auth.login(d.phone, d.password); }

  @Post('refresh') @HttpCode(200)
  refresh(@Body() d: RefreshDto) { return this.auth.refresh(d.refreshToken); }

  @Post('logout') @HttpCode(204)
  logout(@Body() d: RefreshDto) { return this.auth.logout(d.refreshToken); }

  @Throttle({ default: { limit: 3, ttl: 60_000 } }) @Post('password/forgot') @HttpCode(204)
  forgot(@Body() d: PhoneDto) { return this.auth.forgotPassword(d.phone); }

  @Throttle({ default: { limit: 5, ttl: 60_000 } }) @Post('password/reset') @HttpCode(204)
  reset(@Body() d: ResetPasswordDto) { return this.auth.resetPassword(d.phone, d.code, d.newPassword); }

  @UseGuards(JwtAuthGuard) @Get('me')
  me(@CurrentUser() u: any) { return this.auth.toUserDto(u); }
}
