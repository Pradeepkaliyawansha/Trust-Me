import { Body, Controller, Get, Param, ParseUUIDPipe, Post, Query, UseGuards } from '@nestjs/common';
import { CurrentUser, JwtAuthGuard } from '../auth/jwt.strategy';
import { CustomerDto, EntryDto, LoanDto, ReverseDto } from './finance.dto';
import { FinanceService } from './finance.service';

@UseGuards(JwtAuthGuard)
@Controller()
export class FinanceController {
  constructor(private finance: FinanceService) {}

  @Get('customers') customers(@CurrentUser() u: any, @Query('q') q?: string) { return this.finance.customers(u, typeof q === 'string' ? q : undefined); }
  @Post('customers') add(@CurrentUser() u: any, @Body() d: CustomerDto) { return this.finance.addCustomer(u, d); }
  @Get('customers/:id/accounts') list(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string) { return this.finance.customerAccounts(u, id); }
  @Post('customers/:id/credit') credit(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string) { return this.finance.openCredit(u, id); }
  @Get('my/accounts') mine(@CurrentUser() u: any) { return this.finance.myAccounts(u); }
  @Get('accounts/:id') one(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string) { return this.finance.account(u, id); }
  @Post('accounts/:id/entries') entry(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string, @Body() d: EntryDto) { return this.finance.addEntry(u, id, d); }
  @Post('entries/:id/reverse') reverse(@CurrentUser() u: any, @Param('id', ParseUUIDPipe) id: string, @Body() d: ReverseDto) { return this.finance.reverse(u, id, d.reason); }
  @Post('loans') loan(@CurrentUser() u: any, @Body() d: LoanDto) { return this.finance.createLoan(u, d); }
}
