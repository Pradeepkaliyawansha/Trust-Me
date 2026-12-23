import { Module } from '@nestjs/common';
import { AuthModule } from '../auth/auth.module';
import { FinanceModule } from '../finance/finance.module';
import { AgreementsController } from './agreements.controller';
import { AgreementsService } from './agreements.service';

@Module({ imports: [AuthModule, FinanceModule], controllers: [AgreementsController], providers: [AgreementsService] })
export class AgreementsModule {}
