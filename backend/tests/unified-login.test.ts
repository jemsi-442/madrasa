import type { PrismaClient } from "@prisma/client";
import bcrypt from "bcryptjs";
import express from "express";
import request from "supertest";
import { describe, it, expect, vi } from "vitest";
import { unifiedLogin } from "../src/modules/auth/unified-login";
import { verifyPlatformAccess } from "../src/modules/platform/platform.authentication";
import { errorHandler } from "../src/shared/middleware/error-handler";
import { HttpError } from "../src/shared/errors/http-error";
import { randomBytes } from "node:crypto";
import { encryptMfaSecret, totpCode } from "../src/modules/platform/platform.mfa";

const key = "unified-platform-test-signing-key-123456";
const password = "Demo-password-only-123";
function fixture() {
  const encryptionKey = randomBytes(32).toString('hex'), secret = randomBytes(20);
  const code = totpCode(secret, BigInt(Math.floor(Date.now() / 30000)));
  const account = { id: "company", email: "company@afaq.test", fullName: "Company User", role: "SUPER_ADMIN", status: "ACTIVE", passwordHash: bcrypt.hashSync(password, 4), mfaSecretEncrypted: encryptMfaSecret(secret, "company", encryptionKey), lastMfaStep: -1n };
  const db = {
    platformAccount: { findUnique: vi.fn().mockResolvedValue(account), updateMany: vi.fn().mockResolvedValue({ count: 1 }) },
    user: { count: vi.fn().mockResolvedValue(0) },
    platformSession: { create: vi.fn().mockResolvedValue({}), findUnique: vi.fn() },
    platformAuditEvent: { create: vi.fn().mockResolvedValue({}) },
    $transaction: vi.fn(),
  };
  db.$transaction.mockImplementation((fn) => fn(db));
  const client = db as unknown as PrismaClient;
  const limit = vi.fn().mockResolvedValue(undefined);
  const school = vi.fn((_req, res) => res.json({ school: true }));
  const clear = vi.fn();
  const app = express(); app.use(express.json());
  app.post('/login', unifiedLogin(client, key, encryptionKey, limit, clear), school); app.use(errorHandler);
  return { app, db, account, client, limit, school, clear, code };
}
describe('unified login', () => {
  it.each(['SUPER_ADMIN', 'IT_SECURITY'])('allows %s without enrolment only in explicit development', async role => {
    const f = fixture();
    f.db.platformAccount.findUnique.mockResolvedValue({ ...f.account, role, mfaSecretEncrypted: null });
    const login = { login: f.account.email, password };
    try {
      vi.stubEnv('NODE_ENV', 'development');
      await request(f.app).post('/login').send({ ...login, password: 'wrong' }).expect(401);
      const response = await request(f.app).post('/login').send(login).expect(200);
      const session = f.db.platformSession.create.mock.calls[0]![0].data;
      expect(session.mfaVerifiedAt).toBeNull();
      expect(f.db.platformAccount.updateMany.mock.calls[0]![0].data).not.toHaveProperty('lastMfaStep');
      f.db.platformSession.findUnique.mockResolvedValue(session);
      const verify = () => verifyPlatformAccess(f.client, response.body.data.accessToken, key);
      await expect(verify()).resolves.toMatchObject({ sessionId: session.id });
      for (const mode of ['production', 'test', undefined]) {
        vi.stubEnv('NODE_ENV', mode);
        await request(f.app).post('/login').send(login).expect(401);
        await expect(verify()).rejects.toMatchObject({ statusCode: 401 });
      }
      expect(f.db.platformSession.create).toHaveBeenCalledOnce();
    } finally { vi.unstubAllEnvs(); }
  });
  it('resolves family registration through the same login and rate-limit identity', async () => {
    const f = fixture();
    f.db.platformAccount.findUnique.mockResolvedValue(null);
    f.db.user.count.mockResolvedValue(1);
    await request(f.app).post('/login').send({ login: ' dsm/fam/26/001 ', password }).expect(200);
    expect(f.limit).toHaveBeenCalledWith('DSM/FAM/26/001', expect.any(String));
    expect(f.db.user.count).toHaveBeenCalledWith({ where: { OR: [
      { email: 'DSM/FAM/26/001' }, { phone: 'DSM/FAM/26/001' },
      { familyLoginId: 'DSM/FAM/26/001', role: 'PARENT' },
    ] } });
    expect(f.school.mock.calls[0]![0].body).toEqual({ login: 'DSM/FAM/26/001', password });
  });
  for (const role of ['SUPER_ADMIN', 'IT_SECURITY']) it(`requires verified MFA for ${role}`, async () => {
    const f = fixture(); f.account.role = role;
    await request(f.app).post('/login').send({ login: 'company@afaq.test', password }).expect(401);
    expect(f.db.platformSession.create).not.toHaveBeenCalled();
    const response = await request(f.app).post('/login').send({ login: ' Company@afaq.test ', password, code: f.code }).expect(200);
    expect(response.body.data).toMatchObject({ scope: 'platform', user: { role } });
    expect(f.school).not.toHaveBeenCalled(); expect(f.clear).toHaveBeenCalledOnce();
    expect(f.limit).toHaveBeenCalledWith('company@afaq.test', expect.any(String));
    const session = f.db.platformSession.create.mock.calls[0]![0].data;
    expect(session.mfaVerifiedAt).toBeInstanceOf(Date);
    f.db.platformSession.findUnique.mockResolvedValue(session);
    await expect(verifyPlatformAccess(f.client, response.body.data.accessToken, key)).resolves.toMatchObject({ scope: 'platform', accountId: 'company' });
    session.mfaVerifiedAt = null;
    await expect(verifyPlatformAccess(f.client, response.body.data.accessToken, key)).rejects.toMatchObject({ statusCode: 401 });
  });
  it('delegates only a non-company identity to school login', async () => {
    const f = fixture(); f.db.platformAccount.findUnique.mockResolvedValue(null); f.db.user.count.mockResolvedValue(1);
    await request(f.app).post('/login').send({ login: 'school@afaq.test', password, code: f.code }).expect(401);
    expect(f.school).not.toHaveBeenCalled();
    await request(f.app).post('/login').send({ login: 'school@afaq.test', password }).expect(200);
    expect(f.school).toHaveBeenCalledOnce(); expect(f.db.platformSession.create).not.toHaveBeenCalled();
  });
  for (const failure of ['password', 'disabled', 'collision', 'duplicate-school', 'changed', 'rate-limit']) it(`fails closed: ${failure}`, async () => {
    const f = fixture();
    if (failure === 'disabled') f.account.status = 'DISABLED';
    if (failure === 'collision') f.db.user.count.mockResolvedValue(1);
    if (failure === 'duplicate-school') { f.db.platformAccount.findUnique.mockResolvedValue(null); f.db.user.count.mockResolvedValue(2); }
    if (failure === 'changed') f.db.platformAccount.updateMany.mockResolvedValue({ count: 0 });
    if (failure === 'rate-limit') f.limit.mockRejectedValue(new HttpError(429, 'Try later'));
    await request(f.app).post('/login').send({ login: 'company@afaq.test', password: failure === 'password' ? 'wrong-password' : password, code: f.code }).expect(failure === 'rate-limit' ? 429 : 401);
    expect(f.school).not.toHaveBeenCalled(); expect(f.db.platformSession.create).not.toHaveBeenCalled(); expect(f.clear).not.toHaveBeenCalled();
  });
  it('rejects role selection and malformed verification codes', async () => {
    const f = fixture();
    for (const extra of [{ role: 'SUPER_ADMIN' }, { code: 'invalid' }]) {
      await request(f.app).post('/login').send({ login: 'company@afaq.test', password, ...extra }).expect(422);
    }
    expect(f.limit).not.toHaveBeenCalled();
  });
});
