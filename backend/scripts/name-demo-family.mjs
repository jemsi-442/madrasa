import { PrismaClient } from '@prisma/client';
import { developmentEnvironment } from './development-config.mjs';

if (process.argv.slice(2).join(' ') !== '--confirm-local-development') throw new Error('Local development confirmation required.');
const env = await developmentEnvironment(new URL('../.env', import.meta.url));
const db = new PrismaClient({ datasourceUrl: env.DATABASE_URL, log: [] });
try {
  const result = await db.$transaction(async tx => {
    const guardian = await tx.guardian.findFirstOrThrow({
      where: { user: { organization: { code: 'demo-madrasa', status: 'ACTIVE' }, email: 'parent@afaq.test', role: 'PARENT', status: 'ACTIVE' } },
      select: { id: true, orgId: true, fullName: true, user: { select: { id: true, orgId: true, fullName: true } } },
    });
    const { orgId, user } = guardian;
    if (orgId !== user.orgId) throw new Error('Demo family scope mismatch.');
    const students = await tx.student.findMany({
      where: { orgId, status: 'ACTIVE', guardians: { some: { orgId, guardianId: guardian.id } },
        fullName: { in: ['Independent Learner', 'Amina Hassan'] },
        learnerUser: { orgId, role: 'LEARNER', status: 'ACTIVE', email: { endsWith: '.test' }, fullName: { in: ['Independent Learner', 'Amina Hassan'] } } },
      select: { id: true, fullName: true, learnerUser: { select: { id: true, fullName: true } } }, take: 2,
    });
    if (students.length !== 1) throw new Error('Expected one matching demo child; no names changed.');
    const child = students[0];
    let changed = 0;
    for (const [model, row, oldName, newName] of [
      [tx.student, child, 'Independent Learner', 'Amina Hassan'],
      [tx.user, child.learnerUser, 'Independent Learner', 'Amina Hassan'],
      [tx.guardian, guardian, 'Demo Family Parent', 'Mariam Hassan'],
      [tx.user, user, 'Demo Family Parent', 'Mariam Hassan'],
    ]) {
      if (row.fullName === newName) continue;
      if (row.fullName !== oldName) throw new Error('A name was customised; no names changed.');
      const update = await model.updateMany({ where: { orgId, id: row.id, fullName: oldName }, data: { fullName: newName } });
      if (update.count !== 1) throw new Error('A record changed concurrently; no names changed.');
      changed++;
    }
    return changed;
  });
  console.log(`Demo family display names updated: ${result}. No links or credentials changed.`);
} finally {
  await db.$disconnect();
}
