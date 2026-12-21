-- ─────────────────────────────────────────────────────────────────────────
-- Hospital Management System: one-time MySQL setup
-- Run this ONCE as the MySQL root user, for example:
--   MySQL Workbench: File > Open SQL Script > this file, then click the lightning bolt
--   Command line:    mysql -u root -p < setup_mysql.sql
-- The backend creates all tables and demo data by itself on its first start.
-- ─────────────────────────────────────────────────────────────────────────

CREATE DATABASE IF NOT EXISTS hms CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;

CREATE USER IF NOT EXISTS 'hms'@'localhost' IDENTIFIED BY 'hms_password';
CREATE USER IF NOT EXISTS 'hms'@'127.0.0.1' IDENTIFIED BY 'hms_password';
GRANT ALL PRIVILEGES ON hms.* TO 'hms'@'localhost';
GRANT ALL PRIVILEGES ON hms.* TO 'hms'@'127.0.0.1';

-- Lets the backend create the triggers that make the audit log read-only.
-- SET PERSIST keeps the setting after MySQL restarts.
SET PERSIST log_bin_trust_function_creators = 1;

FLUSH PRIVILEGES;

SELECT 'MySQL is ready for the Hospital Management System' AS status;
