import { randomUUID } from "node:crypto";
import { schoolFixtureSessions } from "./helpers/school-sessions";
import { afterAll, beforeAll, expect, it } from "vitest";
import { env } from "../src/config/env";
import { prisma } from "../src/shared/db/prisma";
import request from "supertest";
import { api as inProcess } from "./helpers/api-client";

const sessions = schoolFixtureSessions();

const api = process.env.AFAQ_TEST_LOCAL_OFFICE === "1" ? request("http://127.0.0.1:4000") : inProcess;

const base = "/api/parent-portal/office-requests";
let org: bigint, otherOrg: bigint, branch: bigint, secondBranch: bigint, student: bigint;
let parent: string, siblingFamily: string, office: string, otherBranchOffice: string, outside: string;
async function actor(orgId: bigint, role: "ADMIN" | "PARENT", branchId: bigint | null) {
  const { id } = await prisma.user.create({ data: { orgId, role, branchId, fullName: "Synthetic account", passwordHash: "not-a-login" } });
  await sessions.start(id);
  return { id, auth: "Bearer " + sessions.token({ sub: String(id), role, orgId: String(orgId), type: "access" }) };
}
beforeAll(async () => {
  org = (await prisma.organization.create({ data: { code: randomUUID(), name: "Synthetic office" } })).id;
  otherOrg = (await prisma.organization.create({ data: { code: randomUUID(), name: "Synthetic other office" } })).id;
  branch = (await prisma.branch.create({ data: { orgId: org, name: "One" } })).id;
  secondBranch = (await prisma.branch.create({ data: { orgId: org, name: "Two" } })).id;
  const family = await actor(org, "PARENT", null);
  parent = family.auth;
  const otherFamily = await actor(org, "PARENT", null);
  siblingFamily = otherFamily.auth;
  await prisma.guardian.create({ data: { orgId: org, userId: otherFamily.id, fullName: "Synthetic second family", phone: "test2" } });
  office = (await actor(org, "ADMIN", branch)).auth;
  otherBranchOffice = (await actor(org, "ADMIN", secondBranch)).auth;
  outside = (await actor(otherOrg, "ADMIN", null)).auth;
  const guardian = await prisma.guardian.create({ data: { orgId: org, userId: family.id, fullName: "Synthetic family", phone: "test" } });
  student = (await prisma.student.create({ data: { orgId: org, branchId: branch, fullName: "Synthetic child", admissionNo: "TEST-1" } })).id;
  await prisma.studentGuardian.create({ data: { orgId: org, guardianId: guardian.id, studentId: student } });
});
afterAll(async () => {
  await sessions.close();
  const where = { orgId: { in: [org, otherOrg].filter(Boolean) } };
  await prisma.familyOfficeRequest.deleteMany({ where });
  await prisma.studentGuardian.deleteMany({ where });
  await prisma.student.deleteMany({ where });
  await prisma.guardian.deleteMany({ where });
  await prisma.user.deleteMany({ where });
  await prisma.branch.deleteMany({ where });
  await prisma.organization.deleteMany({ where: { id: where.orgId } });
});
it("delivers once, routes to the linked child's office and returns review status only to the sender", async () => {
  const input = { clientId: randomUUID(), reason: "attendance", studentId: String(student), body: "Please review the synthetic attendance record." };
  const send = (auth: string, payload = input) => api.post(base).set("Authorization", auth).send(payload);
  const list = (auth: string) => api.get(base).set("Authorization", auth);
  expect((await send(siblingFamily)).status).toBe(404);
  const [a,b] = await Promise.all([send(parent), send(parent)]);
  expect(a.status).toBe(200);
  expect(b.body.data.id).toBe(a.body.data.id);
  expect((await send(parent, { ...input, body: "Changed request" })).status).toBe(409);
  const id = a.body.data.id;
  const set = (auth: string, status: string, details: object = {}) => api.post(base + "/" + id + "/status").set("Authorization", auth).send({ status, ...details });
  const decision = { officeReply: "The office checked the register.", nextStep: "Review the attendance date." };
  expect((await list(office)).body.data.items).toHaveLength(1);
  for (const auth of [siblingFamily, outside, otherBranchOffice]) expect((await list(auth)).body.data.items).toEqual([]);
  expect((await set(outside, "IN_REVIEW")).status).toBe(404);
  expect((await set(otherBranchOffice, "IN_REVIEW")).status).toBe(404);
  expect((await set(parent, "IN_REVIEW")).status).toBe(403);
  expect((await set(office, "CLOSED", decision)).status).toBe(409);
  expect((await set(office, "IN_REVIEW")).status).toBe(200);
  expect((await list(parent)).body.data.items[0].status).toBe("IN_REVIEW");
  for (const invalid of [{}, { officeReply: "   " }, { officeReply: "x".repeat(1201) }, { ...decision, nextStep: "x".repeat(501) }])
    expect((await set(office, "CLOSED", invalid)).status).toBe(422);
  expect((await set(parent, "CLOSED", decision)).status).toBe(403);
  expect((await set(otherBranchOffice, "CLOSED", decision)).status).toBe(404);
  expect((await list(parent)).body.data.items[0]).toMatchObject({ status: "IN_REVIEW", officeReply: null });
  expect((await set(office, "CLOSED", decision)).status).toBe(200);
  expect((await set(office, "CLOSED", decision)).status).toBe(200);
  expect((await set(office, "CLOSED", { ...decision, officeReply: "Replacement" })).status).toBe(409);
  expect((await list(parent)).body.data.items[0]).toMatchObject({ status: "CLOSED", ...decision });
  const dashboard = "/api/parent-portal/workspace/dashboard/overview";
  const read = (auth: string) => api.post(base + "/" + id + "/read").set("Authorization", auth).send({});
  const beforeRead = (await list(parent)).body.data.items[0];
  expect(beforeRead.replyRead).toBe(false);
  expect((await read(office)).status).toBe(403);
  expect((await read(siblingFamily)).status).toBe(404);
  const newer = await send(parent, { ...input, clientId: randomUUID(), body: "A second synthetic request." });
  const nextId = newer.body.data.id;
  const nextPath = base + "/" + nextId;
  await api.post(nextPath + "/read").set("Authorization", parent).send({}).expect(404);
  await api.post(nextPath + "/status").set("Authorization", office).send({ status: "IN_REVIEW" }).expect(200);
  await api.post(nextPath + "/status").set("Authorization", office).send({ status: "CLOSED", ...decision }).expect(200);
  expect((await api.get(dashboard).set("Authorization", parent)).body.data.unreadOfficeReply.id).toBe(nextId);
  await api.post(nextPath + "/read").set("Authorization", parent).send({}).expect(200);
  expect((await api.get(dashboard).set("Authorization", parent)).body.data.unreadOfficeReply.id).toBe(id);
  expect((await read(parent)).status).toBe(200);
  expect((await read(parent)).status).toBe(200);
  expect((await list(parent)).body.data.items.find((r: { id: string }) => r.id === id)).toMatchObject({
    replyRead: true, updatedAt: beforeRead.updatedAt, ...decision,
  });
  expect((await api.get(dashboard).set("Authorization", parent)).body.data.unreadOfficeReply).toBeNull();
  expect((await api.get(dashboard).set("Authorization", parent).expect(200)).body.data.latestOfficeReply)
    .toMatchObject({ id: nextId, studentId: String(student), ...decision });
  expect((await api.get(dashboard).set("Authorization", siblingFamily).expect(200)).body.data.latestOfficeReply).toBeNull();
  expect((await list(siblingFamily)).body.data.items).toEqual([]);
});
it("accepts a link request without discovering or linking a student", async () => {
  const data = { reason: "link", clientId: randomUUID(), body: "Please help link a synthetic child." };
  expect((await api.post(base).set("Authorization", siblingFamily).send({ ...data, studentId: String(student) })).status).toBe(422);
  const result = await api.post(base).set("Authorization", siblingFamily).send(data);
  expect(result.status).toBe(200);
  expect(result.body.data.studentId).toBeNull();
  expect(result.body.data.status).toBe("RECEIVED");
  const orgOffice = (await actor(org, "ADMIN", null)).auth;
  const inbox = await api.get(base).set("Authorization", orgOffice);
  expect(inbox.body.data.items.map((row: { id: string }) => row.id)).toContain(result.body.data.id);
  const statusPath = base + "/" + result.body.data.id + "/status";
  await api.post(statusPath).set("Authorization", orgOffice).send({ status: "IN_REVIEW" }).expect(200);
  await api.post(statusPath).set("Authorization", orgOffice).send({ status: "CLOSED", officeReply: "No link was made." }).expect(200);
  const history = await api.get(base).set("Authorization", siblingFamily);
  expect(history.body.data.items[0]).toMatchObject({ officeReply: "No link was made.", nextStep: null });
  const dashboard = await api.get("/api/parent-portal/workspace/dashboard/overview").set("Authorization", siblingFamily).expect(200);
  expect(dashboard.body.data.children).toHaveLength(0);
  expect(dashboard.body.data.latestOfficeReply).toMatchObject({ studentId: null, officeReply: "No link was made." });
  expect(await prisma.studentGuardian.count({ where: { orgId: org, studentId: student } })).toBe(1);
});
