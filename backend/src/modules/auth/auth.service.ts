import crypto from "node:crypto";

import bcrypt from "bcryptjs";
import jwt from "jsonwebtoken";

import { env } from "../../config/env";
import { prisma } from "../../shared/db/prisma";
import { HttpError } from "../../shared/errors/http-error";
import type { LoginInput, RefreshTokenInput } from "./auth.schemas";
import { schoolLoginIdentity } from "./login-identity";

const ACCESS_TOKEN_TTL_SECONDS = 15 * 60;
const REFRESH_TOKEN_TTL_SECONDS = 7 * 24 * 60 * 60;

const hashRefreshToken = (refreshToken: string) =>
  crypto.createHash("sha256").update(refreshToken).digest("hex");

type SessionUser = {
  authVersion?: number;
  id: bigint;
  fullName: string;
  role: "ADMIN" | "ACCOUNTANT" | "TEACHER" | "PARENT" | "LEARNER";
  orgId: bigint;
  branchId: bigint | null;
};

type RefreshTokenPayload = {
  ver?: number;
  sub: string;
  type: "refresh";
  iat: number;
  exp: number;
};

const toUserResponse = (user: SessionUser) => ({
  id: user.id.toString(),
  fullName: user.fullName,
  role: user.role,
  orgId: user.orgId.toString(),
  branchId: user.branchId?.toString() ?? null,
});

const buildAccessToken = (user: SessionUser, sessionHash: string) =>
  jwt.sign(
    {
      orgId: user.orgId.toString(),
      role: user.role,
      branchId: user.branchId?.toString() ?? null,
      type: "access",
      sid: sessionHash,
      ver: user.authVersion ?? 0,
    },
    env.JWT_SECRET,
    {
      subject: user.id.toString(),
      expiresIn: ACCESS_TOKEN_TTL_SECONDS,
    },
  );

const buildRefreshToken = (userId: bigint, version = 0) =>
  jwt.sign(
    {
      type: "refresh",
      jti: crypto.randomUUID(),
      ver: version,
    },
    env.JWT_REFRESH_SECRET,
    {
      subject: userId.toString(),
      expiresIn: REFRESH_TOKEN_TTL_SECONDS,
    },
  );

export const buildSessionResponse = async (user: SessionUser) => {
  const refreshToken = buildRefreshToken(user.id, user.authVersion ?? 0);
  const refreshTokenHash = hashRefreshToken(refreshToken);
  const accessToken = buildAccessToken(user, refreshTokenHash);

  return {
    accessToken,
    refreshToken,
    refreshTokenHash,
    expiresIn: ACCESS_TOKEN_TTL_SECONDS,
    user: toUserResponse(user),
  };
};

const decodeRefreshToken = (token: string) => {
  let payload: RefreshTokenPayload;

  try {
    payload = jwt.verify(token, env.JWT_REFRESH_SECRET) as RefreshTokenPayload;
  } catch {
    throw new HttpError(401, "Invalid refresh token");
  }

  if (payload.type !== "refresh" || !payload.sub) {
    throw new HttpError(401, "Invalid refresh token");
  }

  return payload;
};

const loadActiveUser = async (userId: bigint) => {
  const user = await prisma.user.findFirst({
    where: {
      id: userId,
      status: "ACTIVE",
      organization: { status: { in: ["ACTIVE", "TRIAL"] } },
    },
    select: {
      id: true,
      fullName: true,
      role: true,
      authVersion: true,
      orgId: true,
      branchId: true,
    },
  });

  if (!user) {
    throw new HttpError(401, "User account is not active");
  }

  return user;
};

const revokeAllUserRefreshTokens = async (userId: bigint) => {
  await prisma.refreshToken.updateMany({
    where: {
      userId,
      revokedAt: null,
    },
    data: {
      revokedAt: new Date(),
    },
  });
};

const findStoredRefreshToken = async (refreshToken: string) => {
  const payload = decodeRefreshToken(refreshToken);
  const userId = BigInt(payload.sub);
  const tokenHash = hashRefreshToken(refreshToken);

  const exactToken = await prisma.refreshToken.findFirst({
    where: {
      userId,
      tokenHash,
      expiresAt: {
        gt: new Date(),
      },
    },
    include: {
      user: {
        select: {
          id: true,
          fullName: true,
          role: true,
          orgId: true,
          branchId: true,
          status: true,
        },
      },
    },
  });

  if (exactToken) {
    if (exactToken.user.status !== "ACTIVE") {
      throw new HttpError(401, "User account is not active");
    }

    return exactToken;
  }

  const legacyTokens = await prisma.refreshToken.findMany({
    where: {
      userId,
      expiresAt: {
        gt: new Date(),
      },
    },
    orderBy: [{ createdAt: "desc" }],
    include: {
      user: {
        select: {
          id: true,
          fullName: true,
          role: true,
          orgId: true,
          branchId: true,
          status: true,
        },
      },
    },
  });

  for (const tokenRecord of legacyTokens) {
    if (!tokenRecord.tokenHash.startsWith("$2")) {
      continue;
    }

    const matches = await bcrypt.compare(refreshToken, tokenRecord.tokenHash);

    if (!matches) continue;

    if (tokenRecord.user.status !== "ACTIVE") {
      throw new HttpError(401, "User account is not active");
    }

    return tokenRecord;
  }

  throw new HttpError(401, "Refresh token was not recognized");
};

const rotateRefreshToken = async (
  storedTokenId: bigint,
  user: SessionUser,
  ip?: string,
) => {
  const nextSession = await buildSessionResponse(user);
  const now = new Date();

  const createdToken = await prisma.$transaction(async (tx) => {
    const newToken = await tx.refreshToken.create({
      data: {
        orgId: user.orgId,
        userId: user.id,
        tokenHash: nextSession.refreshTokenHash,
        ipAddress: sessionIp(ip),
        expiresAt: new Date(Date.now() + REFRESH_TOKEN_TTL_SECONDS * 1000),
      },
    });

    const rotated = await tx.refreshToken.updateMany({
      where: { id: storedTokenId, revokedAt: null },
      data: {
        revokedAt: now,
        replacedById: newToken.id,
      },
    });
    if (rotated.count !== 1) throw new HttpError(401, "Session is no longer active");

    await tx.user.update({
      where: { id: user.id },
      data: {
        lastLoginAt: now,
      },
    });

    return newToken;
  });

  return {
    ...nextSession,
    refreshTokenId: createdToken.id,
  };
};

export const login = async (input: LoginInput, ip?: string) => {
  const user = await prisma.user.findFirst({
    where: {
      ...schoolLoginIdentity(input.login),
      status: "ACTIVE",
      organization: { status: { in: ["ACTIVE", "TRIAL"] } },
    },
    select: {
      id: true,
      fullName: true,
      email: true,
      phone: true,
      passwordHash: true,
      authVersion: true,
      role: true,
      orgId: true,
      branchId: true,
    },
  });

  if (!user) {
    throw new HttpError(401, "Invalid credentials");
  }

  const passwordMatches = await bcrypt.compare(input.password, user.passwordHash);

  if (!passwordMatches) {
    throw new HttpError(401, "Invalid credentials");
  }

  const session = await buildSessionResponse(user);

  await prisma.refreshToken.create({
    data: {
      orgId: user.orgId,
      userId: user.id,
      tokenHash: session.refreshTokenHash,
      ipAddress: sessionIp(ip),
      expiresAt: new Date(Date.now() + REFRESH_TOKEN_TTL_SECONDS * 1000),
    },
  });

  try {
    await prisma.user.update({
      where: { id: user.id },
      data: {
        lastLoginAt: new Date(),
      },
    });
  } catch {
    // Login success should not fail because last-login metadata hit a write conflict.
  }

  return {
    accessToken: session.accessToken,
    refreshToken: session.refreshToken,
    expiresIn: session.expiresIn,
    user: session.user,
  };
};

export const refreshSession = async (input: RefreshTokenInput, ip?: string) => {
  const storedToken = await findStoredRefreshToken(input.refreshToken);

  if (storedToken.revokedAt) {
    // A signed-out device cannot renew, but a late renewal from that device
    // should not sign out the others. Reuse after rotation remains a replay.
    if (storedToken.replacedById) await revokeAllUserRefreshTokens(storedToken.userId);
    throw new HttpError(401, "Refresh token has already been revoked");
  }

  const user = await loadActiveUser(storedToken.userId);
  if ((decodeRefreshToken(input.refreshToken).ver ?? 0) !== user.authVersion) {
    throw new HttpError(401, "Please sign in again");
  }
  const nextSession = await rotateRefreshToken(storedToken.id, user, ip);

  return {
    accessToken: nextSession.accessToken,
    refreshToken: nextSession.refreshToken,
    expiresIn: nextSession.expiresIn,
    user: nextSession.user,
  };
};

export const logout = async (input: RefreshTokenInput) => {
  const storedToken = await findStoredRefreshToken(input.refreshToken);

  // A concurrent refresh may have replaced this token before logout commits.
  await prisma.$transaction(async tx => {
    let id = storedToken.id;
    for (;;) {
      const revoked = await tx.refreshToken.updateMany({
        where: { id, userId: storedToken.userId, revokedAt: null }, data: { revokedAt: new Date() },
      });
      if (revoked.count) return;
      const row = await tx.refreshToken.findFirst({ where: { id, userId: storedToken.userId }, select: { replacedById: true } });
      if (!row?.replacedById || row.replacedById <= id) return;
      id = row.replacedById;
    }
  }, { isolationLevel: "ReadCommitted" });
};

export const logoutAll = async (userId: string) => {
  await revokeAllUserRefreshTokens(BigInt(userId));
};
import { sessionIp } from '../../shared/utils/session-ip';
