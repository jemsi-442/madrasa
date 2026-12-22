CREATE TABLE `learner_activation_invites` (
    `student_id` BIGINT NOT NULL,
    `org_id` BIGINT NOT NULL,
    `branch_id` BIGINT NOT NULL,
    `issued_by_id` BIGINT NOT NULL,
    `email` VARCHAR(150) NOT NULL,
    `token_hash` CHAR(64) NOT NULL,
    `expires_at` DATETIME(3) NOT NULL,
    PRIMARY KEY (`student_id`),
    UNIQUE INDEX `learner_activation_invites_token_hash_key` (`token_hash`),
    UNIQUE INDEX `learner_activation_invites_org_id_student_id_key` (`org_id`, `student_id`),
    CONSTRAINT `learner_activation_invites_org_id_student_id_fkey`
      FOREIGN KEY (`org_id`, `student_id`) REFERENCES `students`(`org_id`, `id`) ON DELETE CASCADE ON UPDATE CASCADE,
    CONSTRAINT `learner_activation_invites_issued_by_id_fkey`
      FOREIGN KEY (`issued_by_id`) REFERENCES `users`(`id`) ON DELETE CASCADE ON UPDATE CASCADE
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
