import { randomBytes, randomUUID } from 'node:crypto';
import { readFile } from 'node:fs/promises';
import { resolve } from 'node:path';
import { it, expect, vi } from 'vitest';
import { prisma } from '../src/shared/db/prisma';
import { schoolFixtureSessions } from './helpers/school-sessions';
import { api } from './helpers/api-client';

const isolated = process.env.PLATFORM_STAGING_RUN === 'isolated' &&
  /^mysql:\/\/root@127\.0\.0\.1:\d+\/afaq_platform_staging_[a-f0-9]+$/.test(process.env.DATABASE_URL ?? '');

it.skipIf(!isolated)('activates the original school record and shows only published lessons to the invited learner', async () => {
  const sessions = schoolFixtureSessions();
  const org = await prisma.organization.create({ data: { code: randomUUID(), name: 'Synthetic school' } });
  const orgId = org.id;
  const branch = await prisma.branch.create({ data: { orgId, name: 'Synthetic campus' } });
  const branchId = branch.id;
  const other = await prisma.branch.create({ data: { orgId, name: 'Other synthetic campus' } });
  const group = await prisma.class.create({ data: { orgId, branchId, name: 'Synthetic class', level: '1', academicYear: '2026' } });
  const student = await prisma.student.create({ data: { orgId, branchId, classId: group.id, fullName: 'Synthetic learner', admissionNo: 'INV-01' } });
  const createActor = async (role: 'ADMIN' | 'TEACHER', campus: bigint) => {
    const u = await prisma.user.create({ data: { orgId, branchId: campus, role, fullName: 'Synthetic actor', passwordHash: 'not-a-login' } });
    await sessions.start(u.id);
    return { id: u.id, auth: 'Bearer ' + sessions.token({ sub: String(u.id), orgId: String(orgId), role, type: 'access' }) };
  };
  const { auth: admin } = await createActor('ADMIN', branchId);
  const { auth: teacher, id: teacherId } = await createActor('TEACHER', branchId);
  const { auth: outside } = await createActor('ADMIN', other.id);
  const email = `learner-${randomUUID()}@example.test`, password = randomBytes(20).toString('hex');
  const issue = (auth: string) => api.post(`/api/students/${student.id}/learner-invitation`).set('Authorization', auth).send({ email });
  const accept = (token: string) => api.post('/api/auth/learner-activation').send({ token, password });
  try {
    vi.stubEnv('NODE_ENV', 'development');
    vi.stubEnv('EMAIL_MODE', 'disabled');
    await issue(teacher).expect(403);
    await issue(outside).expect(404);
    const first = (await issue(admin).expect(201)).body.data.token;
    const second = (await issue(admin).expect(201)).body.data.token;
    await accept(first).expect(410);
    await prisma.learnerActivationInvite.update({ where: { studentId: student.id }, data: { expiresAt: new Date(0) } });
    await accept(second).expect(410);
    const { token } = (await issue(admin).expect(201)).body.data;
    await prisma.student.update({ where: { id: student.id }, data: { status: 'INACTIVE' } });
    await accept(token).expect(410);
    await prisma.student.update({ where: { id: student.id }, data: { status: 'ACTIVE' } });
    await accept(token).expect(200);
    await accept(token).expect(410);
    await issue(admin).expect(409);
    expect(await prisma.student.count({ where: { orgId } })).toBe(1);
    const login = await api.post('/api/auth/login').send({ login: email, password }).expect(200);
    const profile = await api.get('/api/learner/me').set('Authorization', 'Bearer ' + login.body.data.accessToken).expect(200);
    expect(profile.body.data.student).toMatchObject({ id: String(student.id), admissionNo: 'INV-01', programCategory: 'MADRASA_CHILD', currentClass: { id: String(group.id) } });
    await prisma.class.update({ where: { id: group.id }, data: { teacherId } });
    const subject = await prisma.subject.create({ data: { orgId, name: 'Synthetic digital skills', code: 'DIG' } });
    const assigned = await api.post('/api/courses').set('Authorization', admin).send({
      subjectId: String(subject.id), primaryInstructorUserId: String(teacherId), title: 'Class learning',
      slug: 'class-learning', summary: 'Synthetic course', programCategory: 'MADRASA_CHILD',
      publicationStatus: 'PUBLISHED', visibility: 'FREE', requiresApprovalBeforePublish: false,
    }).expect(201);
    await checkLessonVisibility(assigned.body.data.id, teacher, 'Bearer ' + login.body.data.accessToken);
  } finally { vi.unstubAllEnvs(); await sessions.close(); }
}, 25000);

async function checkLessonVisibility(courseId: string, teacher: string, learner: string) {
  const teach = (path: string) => api.post('/api/courses/' + path).set('Authorization', teacher);
  const learn = (path: string) => api.get('/api/learner/' + path).set('Authorization', learner);
  const module = await teach(courseId + '/modules').send({ title: 'Media practice', position: 1 }).expect(201);
  const add = (title: string, position: number) => teach('modules/' + module.body.data.id + '/lessons')
    .send({ title, slug: 'lesson-' + position, position, publicationStatus: 'DRAFT', visibility: 'FREE' }).expect(201);
  const first = (await add('Watch the demonstration', 1)).body.data.id;
  const draft = (await add('Not released yet', 2)).body.data.id;
  const video = await readFile(resolve(__dirname, '../../frontend/assets/media-preview/video.mp4'));
  const upload = await teach('lessons/' + first + '/upload').query({ title: 'Sample video', format: 'mp4', visibility: 'FREE' })
    .set('Content-Type', 'application/octet-stream').send(video).expect(201);
  const asset = upload.body.data.id;
  const publish = (publicationStatus: 'DRAFT' | 'PUBLISHED') => api.patch('/api/courses/lessons/' + first)
    .set('Authorization', teacher).send({ publicationStatus }).expect(200);
  await learn('lessons/' + first).expect(404);
  await learn('assets/' + asset + '/open').expect(404);
  await publish('PUBLISHED');
  const catalog = (await learn('courses').expect(200)).body.data;
  expect(catalog.find((c: {id: string}) => c.id === courseId)?.stats.lessons).toBe(1);
  const outline = (await learn('courses/' + courseId).expect(200)).body.data.course;
  expect(outline.modules[0].lessons.map((l: {id: string}) => l.id)).toEqual([first]);
  await learn('lessons/' + draft).expect(404);
  const lesson = (await learn('lessons/' + first).expect(200)).body.data.lesson;
  expect(lesson.assets).toEqual([expect.objectContaining({ id: asset, assetType: 'VIDEO', sourceReady: true })]);
  const delivery = (await learn('assets/' + asset + '/open').expect(200)).body.data.delivery;
  expect(delivery.playerKind).toBe('VIDEO');
  const url = new URL(delivery.inlineUrl, 'http://localhost');
  const stream = () => api.get(url.pathname + url.search).set('Range', 'bytes=0-31');
  const bytes = await stream().expect(206).expect('Content-Type', /video\/mp4/);
  expect(bytes.headers['content-range']).toBe('bytes 0-31/' + video.length);
  expect((await learn('courses').expect(200)).body.data.find((c: {id: string}) => c.id === courseId).progress.completedLessons).toBe(0);
  await publish('DRAFT');
  await learn('lessons/' + first).expect(404);
  await stream().expect(404);
}
