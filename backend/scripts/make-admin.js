// Usage: node --env-file=.env scripts/make-admin.js +947XXXXXXXX  (the user must already be registered)
const { PrismaClient } = require('@prisma/client');
const { PrismaPg } = require('@prisma/adapter-pg');
const prisma = new PrismaClient({ adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }) });
prisma.user
  .updateMany({ where: { phone: process.argv[2] ?? '', isVerified: true }, data: { role: 'ADMIN' } })
  .then((r) => console.log(r.count ? 'Administrator set' : 'No verified user with that phone'))
  .finally(() => prisma.$disconnect());
