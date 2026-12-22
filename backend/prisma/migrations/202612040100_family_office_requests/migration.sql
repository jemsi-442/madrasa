CREATE TABLE family_office_requests (
  id BIGINT NOT NULL AUTO_INCREMENT PRIMARY KEY,
  org_id BIGINT NOT NULL, parent_id BIGINT NOT NULL,
  student_id BIGINT NULL, branch_id BIGINT NULL,
  client_id CHAR(36) NOT NULL, reason VARCHAR(24) NOT NULL,
  body VARCHAR(1200) NOT NULL, status VARCHAR(16) NOT NULL DEFAULT 'RECEIVED',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uniq_office_request_client (org_id,parent_id,client_id),
  KEY idx_office_request_queue (org_id,branch_id,id),
  FOREIGN KEY (org_id,parent_id) REFERENCES users(org_id,id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  FOREIGN KEY (org_id,student_id) REFERENCES students(org_id,id) ON DELETE RESTRICT ON UPDATE RESTRICT,
  CHECK (status IN ('RECEIVED','IN_REVIEW','CLOSED'))
) DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
