import { ValidationPipe } from '@nestjs/common';
import { NestFactory } from '@nestjs/core';
import { DocumentBuilder, SwaggerModule } from '@nestjs/swagger';
import { AppModule } from './app.module';

async function bootstrap() {
  for (const k of ['JWT_SECRET', 'DATABASE_URL', 'OTP_PEPPER'])
    if (!process.env[k]) throw new Error(`Missing env ${k}`);
  const app = await NestFactory.create(AppModule);
  app.setGlobalPrefix('api/v1');
  app.useGlobalPipes(new ValidationPipe({ whitelist: true, forbidNonWhitelisted: true, transform: true }));
  SwaggerModule.setup('docs', app, SwaggerModule.createDocument(app, new DocumentBuilder().setTitle('Trust Me API').addBearerAuth().build()));
  await app.listen(process.env.PORT ?? 3000, '0.0.0.0');
}
bootstrap();
