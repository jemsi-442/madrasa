import { PrismaClient } from '@prisma/client';
import { developmentEnvironment } from './development-config.mjs';
import { demoStudentName, schoolStaff } from './demo-school-names.mjs';

if (process.argv.slice(2).join(' ') !== '--confirm-local-development') throw new Error('Local development confirmation required.');
const env = await developmentEnvironment(new URL('../.env', import.meta.url));
const db = new PrismaClient({ datasourceUrl: env.DATABASE_URL, log: [] });
try {
  const counts = await db.$transaction(async tx => {
    const { id: orgId } = await tx.organization.findFirstOrThrow({
      where: { code: 'demo-madrasa', status: 'ACTIVE' }, select: { id: true },
    });
    const teacher = await tx.user.findFirstOrThrow({
      where: { orgId, email: 'quran.teacher@afaq.test', role: 'TEACHER', status: 'ACTIVE' },
      select: { id: true, branchId: true },
    });
    if (!teacher.branchId) throw new Error('Demo teacher branch required.');
    const changed = { staff: 0, students: 0 };
    for (const [email, [role, fullName, previous]] of Object.entries(schoolStaff)) {
      changed.staff += (await tx.user.updateMany({
        where: { orgId, role, email, fullName: previous, status: 'ACTIVE' }, data: { fullName },
      })).count;
    }
    for (let group = 1; group <= 3; group++) {
      for (let slot = 1; slot <= 6; slot++) {
        changed.students += (await tx.student.updateMany({
          where: { orgId, branchId: teacher.branchId, status: 'ACTIVE', learnerUserId: null,
            admissionNo: `DEMO-DASH-${group}-${slot}`, fullName: `Demo Learner ${group}-${slot}`,
            notes: 'SYNTHETIC DEMO ONLY. Not a real child record.',
            currentClass: { orgId, branchId: teacher.branchId, teacherId: teacher.id, name: `Demo teaching group ${group}` } },
          data: { fullName: demoStudentName(group, slot) },
        })).count;
      }
    }
    return changed;
  });
  console.log('Local demo display names updated:', counts);
} finally {
  await db.$disconnect();
}
