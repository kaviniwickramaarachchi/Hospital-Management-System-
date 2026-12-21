-- Patient sign-ups wait for the reception desk to approve them before the login works.
ALTER TABLE users ADD COLUMN pending_approval bit(1) NOT NULL DEFAULT b'0';
