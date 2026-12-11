import { Injectable, UnauthorizedException, createParamDecorator, ExecutionContext } from '@nestjs/common';
import { AuthGuard, PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { PrismaService } from '../prisma/prisma.service';

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy) {
  constructor(private prisma: PrismaService) {
    super({ jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(), secretOrKey: process.env.JWT_SECRET! });
  }
  async validate(p: { sub: string }) {
    const user = await this.prisma.user.findUnique({ where: { id: p.sub } });
    if (!user || !user.isVerified) throw new UnauthorizedException();
    return user; // role comes from the DB, not the token
  }
}
export class JwtAuthGuard extends AuthGuard('jwt') {}
export const CurrentUser = createParamDecorator((_: unknown, ctx: ExecutionContext) => ctx.switchToHttp().getRequest().user);
