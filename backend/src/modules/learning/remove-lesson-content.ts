import { prisma } from "../../shared/db/prisma";
import { HttpError } from "../../shared/errors/http-error";
import type { AuthenticatedUser } from "../../shared/middleware/authenticate";

export async function removeLessonContent(actor: AuthenticatedUser, lesson: string, asset?: string) {
  if (actor.role !== "TEACHER" && actor.role !== "ADMIN") throw new HttpError(403, "Author access required");
  if (![lesson, ...(asset === undefined ? [] : [asset])].every(id => /^[1-9]\d{0,18}$/.test(id))) {
    throw new HttpError(400, "Invalid content identifier");
  }
  const orgId = BigInt(actor.orgId), actorUserId = BigInt(actor.userId), lessonId = BigInt(lesson);
  return prisma.$transaction(async tx => {
    // Lock the parent before checking activity: a concurrent progress insert
    // must not slip between that check and the lesson's cascading delete.
    const [row] = await tx.$queryRaw<{ courseId: bigint; instructor: bigint | null }[]>`
      SELECT l.course_id AS courseId, c.primary_instructor_user_id AS instructor
      FROM course_lessons l JOIN courses c ON c.id = l.course_id AND c.org_id = l.org_id
      WHERE l.id = ${lessonId} AND l.org_id = ${orgId} FOR UPDATE`;
    if (!row) throw new HttpError(404, "Lesson not found");
    if (actor.role === "TEACHER" && row.instructor !== actorUserId) {
      throw new HttpError(403, "You can only manage lessons in your assigned courses");
    }
    if (asset === undefined) {
      const activity = await tx.courseLessonProgress.findFirst({ where: { lessonId }, select: { id: true } });
      if (activity) throw new HttpError(409, "This lesson has recorded learner activity and cannot be deleted.", { code: "LESSON_HAS_ACTIVITY" });
      await tx.courseLesson.delete({ where: { id: lessonId } });
    } else {
      // Detach this resource only; other resources may reference the same stored file.
      const removed = await tx.mediaAsset.deleteMany({ where: { id: BigInt(asset), orgId, lessonId, courseId: row.courseId } });
      if (!removed.count) throw new HttpError(404, "Resource not found in this lesson");
    }
    await tx.auditLog.create({ data: { orgId, actorUserId, action: asset ? "lesson.resource.removed" : "lesson.deleted",
      entityType: asset ? "MediaAsset" : "CourseLesson", entityId: asset ?? lesson,
      metadata: { courseId: String(row.courseId), lessonId: lesson } } });
    return { id: asset ?? lesson };
  });
}
