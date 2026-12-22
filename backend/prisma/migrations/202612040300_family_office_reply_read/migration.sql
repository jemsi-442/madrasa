-- NULL preserves unknown read state for replies issued before tracking.
ALTER TABLE family_office_requests ADD COLUMN reply_read BOOLEAN NULL;
