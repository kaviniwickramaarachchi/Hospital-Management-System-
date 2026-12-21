-- Deletes ALL hospital data and starts again with fresh demo data at the next backend start.
-- Run as root (or the hms user). Stop the backend first.
DROP DATABASE IF EXISTS hms;
CREATE DATABASE hms CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
