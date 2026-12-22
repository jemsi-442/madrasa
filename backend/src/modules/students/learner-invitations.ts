import { createHash, randomBytes } from 'node:crypto';
import bcrypt from 'bcryptjs';
import { Prisma } from '@prisma/client';
import { z } from 'zod';
import { prisma } from '../../shared/db/prisma';
import { HttpError } from '../../shared/errors/http-error';
import type { AuthenticatedUser } from '../../shared/middleware/authenticate';
import { createSmtpTransport, smtpEmailConfig } from '../../shared/notifications/smtp-email';
import { newSchoolPassword } from '../auth/password.schemas';

const issueInput = z.object({ email: z.string().trim().toLowerCase().email().max(150) }).strict();
const acceptInput = z.object({ token: z.string().regex(/^[A-Za-z0-9_-]{43}$/), password: newSchoolPassword }).strict();
const digest = (token: string) => createHash('sha256').update(token).digest('hex');
const unavailable = () => new HttpError(410, 'Invitation expired or unavailable. Ask your school for a new invitation.');
const collision = () => new HttpError(409, 'This email cannot be used for a new learner login. Contact the school office.');

async function checkEmail(tx: Prisma.TransactionClient, email: string) {
  if (await tx.user.findFirst({ where: { email }, select: { id: true } }) ||
      await tx.platformAccount.findUnique({ where: { email }, select: { id: true } })) throw collision();
}

function delivery() {
  if (process.env.NODE_ENV === 'development' && process.env.EMAIL_MODE === 'disabled') return null;
  try { return smtpEmailConfig(process.env); }
  catch { throw new HttpError(503, 'Invitation email is not configured. No invitation sent.'); }
}

export async function inviteLearner(actor: AuthenticatedUser, rawId: unknown, input: unknown) {
  if (actor.role !== 'ADMIN') throw new HttpError(403, 'School administrator required');
  const studentId = BigInt(z.string().regex(/^[1-9]\d{0,18}$/).parse(rawId));
  const { email } = issueInput.parse(input);
  const orgId = BigInt(actor.orgId), issuedById = BigInt(actor.userId);
  const token = randomBytes(32).toString('base64url'), expiresAt = new Date(Date.now() + 24 * 3600_000);
  const config = delivery();
  await prisma.$transaction(async tx => {
    const student = await tx.student.findFirst({ where: { id: studentId, orgId,
      ...(actor.branchId ? { branchId: BigInt(actor.branchId) } : {}) },
      select: { branchId: true, learnerUserId: true, status: true } });
    if (!student) throw new HttpError(404, 'Student not found');
    if (student.status !== 'ACTIVE' || student.learnerUserId !== null) throw new HttpError(409, 'Student is inactive or already has a learner login.');
    await checkEmail(tx, email);
    const values = { orgId, branchId: student.branchId, issuedById, email, tokenHash: digest(token), expiresAt };
    await tx.learnerActivationInvite.upsert({ where: { studentId }, create: { studentId, ...values }, update: values });
    await tx.auditLog.create({ data: { orgId, actorUserId: issuedById, action: 'learner.invitation.issued', entityType: 'Student', entityId: String(studentId) } });
  }, { isolationLevel: 'Serializable' });
  if (!config) return { delivery: 'PRIVATE_HANDOFF', token, expiresAt };
  const url = new URL(config.EMAIL_LOGIN_URL);
  url.hash = '/activate-learner';
  const transport = createSmtpTransport(config);
  try {
    const result = await transport.sendMail({ from: { name: 'Afaq', address: config.EMAIL_FROM }, to: email,
      subject: 'Activate your Afaq learner account',
      text: `Your school has invited you to activate your learner account. Open ${url.href} and enter this private code:\n\n${token}\n\nIt expires in 24 hours. Do not forward it. If unexpected, contact your school.` });
    if (result.accepted.some(address => typeof address === 'string' && address.toLowerCase() === email)) return { delivery: 'SMTP_ACCEPTED', expiresAt };
  } catch { /* Delivery may have succeeded before a timeout. */ }
  finally { transport.close(); }
  throw new HttpError(503, 'Email delivery was not confirmed. Check the address before issuing a replacement.');
}

export async function activateLearner(input: unknown) {
  const { token, password } = acceptInput.parse(input);
  const tokenHash = digest(token);
  if (!await prisma.learnerActivationInvite.findFirst({ where: { tokenHash, expiresAt: { gt: new Date() } }, select: { studentId: true } })) throw unavailable();
  const passwordHash = await bcrypt.hash(password, 12);
  try {
    return await prisma.$transaction(async tx => {
      const invite = await tx.learnerActivationInvite.findUnique({ where: { tokenHash },
        include: { student: { select: { fullName: true, status: true, branchId: true, learnerUserId: true, organization: { select: { status: true } } } },
          issuedBy: { select: { orgId: true, branchId: true, status: true, role: true } } } });
      if (!invite) throw unavailable();
      const { student, issuedBy, studentId, branchId, orgId, email } = invite;
      if (student.status !== 'ACTIVE' || student.learnerUserId !== null || branchId !== student.branchId ||
          !['ACTIVE','TRIAL'].includes(student.organization.status) || issuedBy.orgId !== orgId ||
          issuedBy.status !== 'ACTIVE' || issuedBy.role !== 'ADMIN' || (issuedBy.branchId !== null && issuedBy.branchId !== branchId)) throw unavailable();
      const consumed = await tx.learnerActivationInvite.deleteMany({ where: { studentId, tokenHash, expiresAt: { gt: new Date() } } });
      if (consumed.count !== 1) throw unavailable();
      await checkEmail(tx, email);
      const user = await tx.user.create({ data: { orgId, branchId, fullName: student.fullName, email, passwordHash, role: 'LEARNER', status: 'ACTIVE' } });
      const linked = await tx.student.updateMany({ where: { id: studentId, orgId, branchId, learnerUserId: null, status: 'ACTIVE' }, data: { learnerUserId: user.id } });
      if (linked.count !== 1) throw unavailable();
      await tx.auditLog.create({ data: { orgId, actorUserId: user.id, action: 'learner.invitation.accepted', entityType: 'Student', entityId: String(studentId) } });
      return { activated: true };
    }, { isolationLevel: 'Serializable' });
  } catch (error) {
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002') throw collision();
    if (error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2034') throw new HttpError(409, 'Invitation changed. Please try again.');
    throw error;
  }
}
