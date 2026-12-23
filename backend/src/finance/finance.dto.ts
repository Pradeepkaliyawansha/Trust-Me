import { IsDateString, IsIn, IsInt, IsOptional, IsString, IsUUID, Length, Matches, Max, Min } from 'class-validator';

const MONEY = /^\d{1,11}(\.\d{1,2})?$/;

export class CustomerDto {
  @IsString() @Length(2, 100) name!: string;
  @Matches(/^\+94\d{9}$/) phone!: string;
  @IsOptional() @IsString() @Length(0, 200) address?: string;
  @IsOptional() @Matches(MONEY) creditLimit?: string;
}
export class EntryDto {
  @IsIn(['CHARGE', 'PAYMENT']) type!: 'CHARGE' | 'PAYMENT';
  @Matches(MONEY) amount!: string;
  @IsString() @Length(8, 100) idempotencyKey!: string;
  @IsOptional() @IsString() @Length(0, 200) note?: string;
}
export class ReverseDto {
  @IsString() @Length(3, 200) reason!: string;
}
export class LoanDto {
  @IsUUID() customerId!: string;
  @Matches(MONEY) principal!: string;
  @Matches(/^\d{1,3}(\.\d{1,2})?$/) interestRate!: string;
  @IsInt() @Min(1) @Max(360) installments!: number;
  @IsIn(['WEEKLY', 'MONTHLY']) frequency!: 'WEEKLY' | 'MONTHLY';
  @IsDateString() firstDueDate!: string;
}
