import { Prisma } from "@prisma/client";
import { Router, type Request } from "express";
import { z } from "zod";
import { prisma } from "../../shared/db/prisma";
import { HttpError } from "../../shared/errors/http-error";
import { requireRole } from "../../shared/middleware/require-role";
import { asyncHandler } from "../../shared/utils/async-handler";
import { jsonRecord } from "../../shared/utils/json-record";

const id = z.string().regex(/^[1-9]\d{0,18}$/).refine(v => BigInt(v) <= 9223372036854775807n);
const create = z.object({
  reason: z.enum(["link", "childCorrection", "guardianUpdate", "attendance", "reports", "familyNumber"]),
  studentId: id.optional(), clientId: z.string().uuid(),
  body: z.string().trim().min(5).max(1200),
}).strict().refine(v => ["childCorrection", "attendance", "reports"].includes(v.reason) === !!v.studentId);
const transition = z.discriminatedUnion("status", [
  z.object({ status: z.literal("IN_REVIEW") }).strict(),
  z.object({ status: z.literal("CLOSED"), officeReply: z.string().trim().min(1).max(1200),
    nextStep: z.string().trim().max(500).optional() }).strict(),
]);
const fields = { id: true, body: true, status: true, reason: true, createdAt: true, updatedAt: true, studentId: true,
  officeReply: true, nextStep: true, replyRead: true } as const;
const scope = (req: Request): Prisma.FamilyOfficeRequestWhereInput => {
  const actor = req.authUser!;
  return { orgId: BigInt(actor.orgId), ...(actor.role === "PARENT" ? { parentId: BigInt(actor.userId) }
    : actor.branchId ? { branchId: BigInt(actor.branchId) } : {}) };
};
export const officeRequests = Router();
officeRequests.use((_req, res, next) => { res.setHeader("Cache-Control", "no-store"); next(); });
officeRequests.get("/", asyncHandler(async (req, res) => {
  const { before } = z.object({ before: id.optional() }).strict().parse(req.query);
  const staff = req.authUser!.role === "ADMIN";
  const rows = await prisma.familyOfficeRequest.findMany({
    where: { ...scope(req), ...(before ? { id: { lt: BigInt(before) } } : {}) },
    select: { ...fields, ...(staff ? { parent: { select: { id: true, fullName: true } } } : {}) },
    orderBy: { id: "desc" }, take: 21,
  });
  res.json({ success: true, data: jsonRecord({ items: rows.slice(0, 20), more: rows.length > 20 }) });
}));
officeRequests.post("/", requireRole("PARENT"), asyncHandler(async (req, res) => {
  const input = create.parse(req.body), actor = req.authUser!;
  const orgId = BigInt(actor.orgId), parentId = BigInt(actor.userId);
  const studentId = input.studentId ? BigInt(input.studentId) : null;
  let branchId = actor.branchId ? BigInt(actor.branchId) : null;
  if (studentId) {
    const student = await prisma.student.findFirst({ where: { orgId, id: studentId,
      guardians: { some: { orgId, guardian: { orgId, userId: parentId } } } }, select: { branchId: true } });
    if (!student) throw new HttpError(404, "Linked child not found");
    branchId = student.branchId;
  }
  const key = { orgId, parentId, clientId: input.clientId };
  const existing = () => prisma.familyOfficeRequest.findUnique({ where: { orgId_parentId_clientId: key }, select: fields });
  let row = await existing();
  if (!row) {
    try {
      row = await prisma.familyOfficeRequest.create({ data: { ...key, studentId, branchId,
        reason: input.reason, body: input.body }, select: fields });
    } catch (e) {
      if (!(e instanceof Prisma.PrismaClientKnownRequestError && e.code === "P2002")) throw e;
      row = await existing();
    }
  }
  if (!row || row.studentId !== studentId || row.reason !== input.reason || row.body !== input.body)
    throw new HttpError(409, "Request reference already used");
  res.json({ success: true, data: jsonRecord(row) });
}));
officeRequests.post("/:id/read", requireRole("PARENT"), asyncHandler(async (req, res) => {
  const requestId = BigInt(id.parse(req.params.id));
  z.object({}).strict().parse(req.body);
  const where = { ...scope(req), id: requestId, status: "CLOSED", officeReply: { not: null } };
  const row = await prisma.familyOfficeRequest.findFirst({ where, select: { updatedAt: true, replyRead: true } });
  if (!row) throw new HttpError(404, "Office reply not found");
  if (row.replyRead !== true) {
    // A read receipt is not a new office decision; preserve the dashboard ordering.
    await prisma.familyOfficeRequest.updateMany({ where, data: { replyRead: true, updatedAt: row.updatedAt } });
  }
  res.json({ success: true, data: { id: String(requestId), replyRead: true } });
}));
officeRequests.post("/:id/status", requireRole("ADMIN"), asyncHandler(async (req, res) => {
  const requestId = BigInt(id.parse(req.params.id));
  const input = transition.parse(req.body);
  const { status } = input;
  const resolution = input.status === "CLOSED" ? { officeReply: input.officeReply, nextStep: input.nextStep || null } : undefined;
  const where = { ...scope(req), id: requestId };
  const changed = await prisma.familyOfficeRequest.updateMany({ where: {
    ...where, status: status === "IN_REVIEW" ? "RECEIVED" : "IN_REVIEW",
  }, data: { status, ...resolution, ...(resolution ? { replyRead: false } : {}) } });
  if (!changed.count) {
    const current = await prisma.familyOfficeRequest.findFirst({ where, select: { status: true, officeReply: true, nextStep: true } });
    if (!current) throw new HttpError(404, "Office request not found");
    if (current.status !== status || (resolution && (current.officeReply !== resolution.officeReply || current.nextStep !== resolution.nextStep)))
      throw new HttpError(409, "Refresh to see the recorded decision");
  }
  res.json({ success: true, data: { id: String(requestId), status, ...resolution } });
}));
