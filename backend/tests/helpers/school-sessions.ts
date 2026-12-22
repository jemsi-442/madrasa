import { randomBytes } from 'node:crypto';
import jwt from 'jsonwebtoken';
import { env } from '../../src/config/env';
import { prisma } from '../../src/shared/db/prisma';

// These suites exercise authorization with synthetic users (including mismatched
// role claims). Create ordinary revocable session records for those users only.
export function schoolFixtureSessions() {
  const ids = new Map<string, string>();
  return {
    async start(...userIds: bigint[]) {
      if (env.NODE_ENV === 'production') throw new Error('Test sessions are not allowed in production');
      const users = await prisma.user.findMany({ where: { id: { in: userIds } }, select: { id: true, orgId: true } });
      for (const user of users) {
        const sid = randomBytes(32).toString('hex');
        await prisma.refreshToken.create({ data: { userId: user.id, orgId: user.orgId, tokenHash: sid,
          expiresAt: new Date(Date.now() + 600_000) } });
        ids.set(String(user.id), sid);
      }
    },
    token(claims: { sub: string; orgId: string; role: string; type: string }) {
      return jwt.sign({ ...claims, sid: ids.get(claims.sub) }, env.JWT_SECRET, { expiresIn: '10m' });
    },
    async close() {
      if (!ids.size) return;
      await prisma.refreshToken.deleteMany({ where: { tokenHash: { in: [...ids.values()] } } });
      ids.clear();
    },
  };
}
