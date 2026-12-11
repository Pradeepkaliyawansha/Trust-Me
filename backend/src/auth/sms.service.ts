import { Injectable, Logger } from '@nestjs/common';

/** Replace the body with a real Sri Lankan SMS gateway. */
@Injectable()
export class SmsService {
  private readonly log = new Logger(SmsService.name);
  async send(phone: string, text: string): Promise<void> {
    if (process.env.NODE_ENV !== 'production') this.log.warn(`[DEV SMS] ${phone}: ${text}`);
    // TODO(prod): call gateway; never log OTPs in production.
  }
}
