import { IsEmail, IsIn, IsOptional, IsString, Length, Matches, MaxLength, MinLength, ValidateIf } from 'class-validator';

const PHONE = /^\+947\d{8}$/;
const phoneMsg = 'Enter a valid Sri Lankan phone number';

export class RegisterDto {
  @IsString() @MinLength(2) @MaxLength(100) fullName!: string;
  @Matches(PHONE, { message: phoneMsg }) phone!: string;
  @IsString() @MinLength(8) @MaxLength(128) password!: string;
  @IsIn(['BUSINESS_OWNER', 'MONEY_LENDER', 'CUSTOMER']) role!: 'BUSINESS_OWNER' | 'MONEY_LENDER' | 'CUSTOMER';
  @IsIn(['en', 'si', 'ta']) locale!: string;
  @IsOptional() @IsEmail() email?: string;
  @IsOptional() @IsString() @MaxLength(120) businessName?: string;
}
export class PhoneDto { @Matches(PHONE, { message: phoneMsg }) phone!: string; }
export class VerifyOtpDto extends PhoneDto { @Length(6, 6) @Matches(/^\d{6}$/) code!: string; }
export class LoginDto extends PhoneDto { @IsString() @MinLength(1) password!: string; }
export class RefreshDto { @IsString() refreshToken!: string; }
export class ResetPasswordDto extends VerifyOtpDto { @IsString() @MinLength(8) @MaxLength(128) newPassword!: string; }
export class UpdateProfileDto {
  @IsOptional() @IsString() @MinLength(2) @MaxLength(100) fullName?: string;
  @ValidateIf((o) => o.email !== '') @IsOptional() @IsEmail() email?: string;
  @IsOptional() @IsIn(['en', 'si', 'ta']) locale?: string;
}
export class NicDto { @Matches(/^(\d{9}[VvXx]|\d{12})$/, { message: 'Invalid NIC' }) nicNumber!: string; }
