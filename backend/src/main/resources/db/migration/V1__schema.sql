-- Hospital Management System - initial schema (MySQL 8)
SET FOREIGN_KEY_CHECKS = 0;

CREATE TABLE `admissions` (
  `admitted_at` datetime(6) NOT NULL,
  `bed_id` bigint NOT NULL,
  `bed_since` datetime(6) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `discharged_at` datetime(6) DEFAULT NULL,
  `doctor_id` bigint NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `patient_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `admission_no` varchar(20) NOT NULL,
  `reason` varchar(500) DEFAULT NULL,
  `discharge_summary` varchar(2000) DEFAULT NULL,
  `status` enum('ADMITTED','DISCHARGED') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKg7a6bnlhyp6w06bui3pek34m0` (`admission_no`),
  KEY `FKbge98m8vnmk3fvlh1p9ljnmnm` (`bed_id`),
  KEY `FK8kge86qfquat1w81lxh8cec16` (`doctor_id`),
  KEY `FKkyky6a6qqfqwfvd92qpopwepy` (`patient_id`),
  CONSTRAINT `FK8kge86qfquat1w81lxh8cec16` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`),
  CONSTRAINT `FKbge98m8vnmk3fvlh1p9ljnmnm` FOREIGN KEY (`bed_id`) REFERENCES `beds` (`id`),
  CONSTRAINT `FKkyky6a6qqfqwfvd92qpopwepy` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `appointments` (
  `rescheduled_count` int DEFAULT NULL,
  `token_no` int DEFAULT NULL,
  `created_at` datetime(6) NOT NULL,
  `doctor_id` bigint NOT NULL,
  `end_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `patient_id` bigint NOT NULL,
  `start_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `booked_by` varchar(60) DEFAULT NULL,
  `cancel_reason` varchar(255) DEFAULT NULL,
  `reason` varchar(255) DEFAULT NULL,
  `status` enum('BOOKED','CANCELLED','CHECKED_IN','COMPLETED','IN_CONSULTATION','NO_SHOW') NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_appt_doctor_start` (`doctor_id`,`start_at`),
  KEY `FK8exap5wmg8kmb1g1rx3by21yt` (`patient_id`),
  CONSTRAINT `FK8exap5wmg8kmb1g1rx3by21yt` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`),
  CONSTRAINT `FKmujeo4tymoo98cmf7uj3vsv76` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `attendance` (
  `check_in` time DEFAULT NULL,
  `check_out` time DEFAULT NULL,
  `date` date NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `employee_id` bigint NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `status` enum('ABSENT','HALF_DAY','LEAVE','PRESENT') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UK1pmfeo7o0nrp1m7r33von8gt6` (`employee_id`,`date`),
  CONSTRAINT `FKb48lmkou5j4rvde9sr88bqgjw` FOREIGN KEY (`employee_id`) REFERENCES `employees` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `audit_logs` (
  `at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `user_id` bigint DEFAULT NULL,
  `action` varchar(20) NOT NULL,
  `entity` varchar(60) NOT NULL,
  `entity_id` varchar(60) DEFAULT NULL,
  `username` varchar(60) DEFAULT NULL,
  `ip` varchar(64) DEFAULT NULL,
  `details` varchar(500) DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_audit_at` (`at`),
  KEY `idx_audit_entity` (`entity`,`entity_id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `beds` (
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `ward_id` bigint NOT NULL,
  `bed_no` varchar(20) NOT NULL,
  `status` enum('AVAILABLE','MAINTENANCE','OCCUPIED') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UK8y8owh7j7i16hf7yheifv9ruh` (`ward_id`,`bed_no`),
  CONSTRAINT `FKccoswfceny9biqfp1jkcpcrqy` FOREIGN KEY (`ward_id`) REFERENCES `wards` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `departments` (
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `code` varchar(20) NOT NULL,
  `description` varchar(255) DEFAULT NULL,
  `name` varchar(255) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKl7tivi5261wxdnvo6cct9gg6t` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `diagnoses` (
  `is_primary` bit(1) DEFAULT NULL,
  `created_at` datetime(6) NOT NULL,
  `encounter_id` bigint NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `icd10_code` varchar(10) DEFAULT NULL,
  `description` varchar(500) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `FK4soleqn6kjtiyvlpjonbwcfa7` (`encounter_id`),
  CONSTRAINT `FK4soleqn6kjtiyvlpjonbwcfa7` FOREIGN KEY (`encounter_id`) REFERENCES `encounters` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `doctor_schedules` (
  `day_of_week` int NOT NULL,
  `end_time` time NOT NULL,
  `slot_minutes` int NOT NULL,
  `start_time` time NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `doctor_id` bigint NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `FKqptts4sun4tpv6elafrnrfeup` (`doctor_id`),
  CONSTRAINT `FKqptts4sun4tpv6elafrnrfeup` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `doctors` (
  `active` bit(1) NOT NULL,
  `consultation_fee` decimal(12,2) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `department_id` bigint NOT NULL,
  `employee_id` bigint NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `license_no` varchar(40) NOT NULL,
  `specialization` varchar(255) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKnfve7sqp99dtkcfrlcmojya6t` (`employee_id`),
  UNIQUE KEY `UKskf2vn0leqvx1468gyc5pqrus` (`license_no`),
  KEY `FKl2mro81neln9topymd898urh1` (`department_id`),
  CONSTRAINT `FK596vk9rc5i8qx1efhefquv811` FOREIGN KEY (`employee_id`) REFERENCES `employees` (`id`),
  CONSTRAINT `FKl2mro81neln9topymd898urh1` FOREIGN KEY (`department_id`) REFERENCES `departments` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `employees` (
  `join_date` date DEFAULT NULL,
  `salary` decimal(12,2) DEFAULT NULL,
  `created_at` datetime(6) NOT NULL,
  `department_id` bigint DEFAULT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `employee_no` varchar(20) NOT NULL,
  `nic` varchar(20) DEFAULT NULL,
  `designation` varchar(255) NOT NULL,
  `email` varchar(255) DEFAULT NULL,
  `first_name` varchar(255) NOT NULL,
  `last_name` varchar(255) NOT NULL,
  `phone` varchar(255) DEFAULT NULL,
  `status` enum('ACTIVE','ON_LEAVE','RESIGNED') DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UK62tjkkmdtpl2vmweafp9rensh` (`employee_no`),
  UNIQUE KEY `UK8wljotw3ll6gl68qftxvpedox` (`nic`),
  KEY `FKgy4qe3dnqrm3ktd76sxp7n4c2` (`department_id`),
  CONSTRAINT `FKgy4qe3dnqrm3ktd76sxp7n4c2` FOREIGN KEY (`department_id`) REFERENCES `departments` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `encounters` (
  `pulse` int DEFAULT NULL,
  `spo2` int DEFAULT NULL,
  `temperature` decimal(4,1) DEFAULT NULL,
  `weight` decimal(5,1) DEFAULT NULL,
  `admission_id` bigint DEFAULT NULL,
  `appointment_id` bigint DEFAULT NULL,
  `closed_at` datetime(6) DEFAULT NULL,
  `created_at` datetime(6) NOT NULL,
  `doctor_id` bigint NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `patient_id` bigint NOT NULL,
  `started_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `blood_pressure` varchar(15) DEFAULT NULL,
  `chief_complaint` varchar(500) DEFAULT NULL,
  `treatment_plan` varchar(2000) DEFAULT NULL,
  `notes` varchar(4000) DEFAULT NULL,
  `status` enum('CLOSED','OPEN') NOT NULL,
  `type` enum('EMERGENCY','IPD','OPD') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UK7mb39tis8bpvbjeof3nhs3rx1` (`appointment_id`),
  KEY `idx_enc_patient` (`patient_id`,`started_at`),
  KEY `FK86glfaec9p55rhrd55i2qbfkk` (`admission_id`),
  KEY `FKmgx7gtqfllaa3scxg5k9e2y60` (`doctor_id`),
  CONSTRAINT `FK40145xu8iu6aevo4wp9durw5x` FOREIGN KEY (`appointment_id`) REFERENCES `appointments` (`id`),
  CONSTRAINT `FK86glfaec9p55rhrd55i2qbfkk` FOREIGN KEY (`admission_id`) REFERENCES `admissions` (`id`),
  CONSTRAINT `FKayk66ui4qce1mg069e4qfykg7` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`),
  CONSTRAINT `FKmgx7gtqfllaa3scxg5k9e2y60` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `invoice_items` (
  `amount` decimal(12,2) NOT NULL,
  `qty` int NOT NULL,
  `unit_price` decimal(12,2) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `invoice_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `source_ref` varchar(40) DEFAULT NULL,
  `description` varchar(255) NOT NULL,
  `source_type` enum('ADMISSION','CONSULTATION','LAB','OTHER','PHARMACY') NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_item_source` (`source_type`,`source_ref`),
  KEY `FK46ae0lhu1oqs7cv91fn6y9n7w` (`invoice_id`),
  CONSTRAINT `FK46ae0lhu1oqs7cv91fn6y9n7w` FOREIGN KEY (`invoice_id`) REFERENCES `invoices` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `invoices` (
  `discount` decimal(12,2) NOT NULL,
  `paid_amount` decimal(12,2) NOT NULL,
  `subtotal` decimal(12,2) NOT NULL,
  `total` decimal(12,2) NOT NULL,
  `admission_id` bigint DEFAULT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `issued_at` datetime(6) DEFAULT NULL,
  `patient_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `invoice_no` varchar(20) NOT NULL,
  `issued_by` varchar(60) DEFAULT NULL,
  `status` enum('CANCELLED','ISSUED','OPEN','PAID','PARTIALLY_PAID') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UK465kfg5i8gam6kc8fnb96fqce` (`invoice_no`),
  KEY `idx_inv_patient_status` (`patient_id`,`status`),
  CONSTRAINT `FKrpyotno5h237hyoaokuggqqog` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `lab_order_items` (
  `collected_at` datetime(6) DEFAULT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `order_id` bigint NOT NULL,
  `resulted_at` datetime(6) DEFAULT NULL,
  `test_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `verified_at` datetime(6) DEFAULT NULL,
  `sample_id` varchar(30) DEFAULT NULL,
  `collected_by` varchar(60) DEFAULT NULL,
  `resulted_by` varchar(60) DEFAULT NULL,
  `verified_by` varchar(60) DEFAULT NULL,
  `result_value` varchar(200) DEFAULT NULL,
  `remarks` varchar(500) DEFAULT NULL,
  `flag` enum('CRITICAL','HIGH','LOW','NORMAL') DEFAULT NULL,
  `status` enum('CANCELLED','REQUESTED','RESULTED','SAMPLE_COLLECTED','VERIFIED') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UK34eafjrlf8oyw6m38q8udwb1f` (`sample_id`),
  KEY `FK2gs8rcy4q4g2t93qm0difp73s` (`order_id`),
  KEY `FK48782imcki573u7rw97dgyuob` (`test_id`),
  CONSTRAINT `FK2gs8rcy4q4g2t93qm0difp73s` FOREIGN KEY (`order_id`) REFERENCES `lab_orders` (`id`),
  CONSTRAINT `FK48782imcki573u7rw97dgyuob` FOREIGN KEY (`test_id`) REFERENCES `lab_tests` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `lab_orders` (
  `created_at` datetime(6) NOT NULL,
  `doctor_id` bigint DEFAULT NULL,
  `encounter_id` bigint DEFAULT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `patient_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `order_no` varchar(20) NOT NULL,
  `ordered_by` varchar(60) DEFAULT NULL,
  `notes` varchar(255) DEFAULT NULL,
  `priority` enum('ROUTINE','URGENT') NOT NULL,
  `status` enum('CANCELLED','COMPLETED','IN_PROGRESS','REQUESTED') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKfip8wx3tltk9xi0p5v6cbox2e` (`order_no`),
  KEY `FKo7am0488341w83mkp8oxmhqcq` (`doctor_id`),
  KEY `FKthw0jarnyedxux7fxbjp6nk7k` (`patient_id`),
  CONSTRAINT `FKo7am0488341w83mkp8oxmhqcq` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`),
  CONSTRAINT `FKthw0jarnyedxux7fxbjp6nk7k` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `lab_tests` (
  `active` bit(1) NOT NULL,
  `price` decimal(12,2) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `code` varchar(20) NOT NULL,
  `unit` varchar(20) DEFAULT NULL,
  `sample_type` varchar(30) NOT NULL,
  `reference_range` varchar(60) DEFAULT NULL,
  `name` varchar(255) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKrxft1pdj4cbw8b73c6tqsfk66` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `leave_requests` (
  `from_date` date NOT NULL,
  `to_date` date NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `decided_at` datetime(6) DEFAULT NULL,
  `employee_id` bigint NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `type` varchar(20) NOT NULL,
  `decided_by` varchar(60) DEFAULT NULL,
  `reason` varchar(255) DEFAULT NULL,
  `status` enum('APPROVED','PENDING','REJECTED') DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `FKrxff2xg1kffbjfh5maxwoqyhw` (`employee_id`),
  CONSTRAINT `FKrxff2xg1kffbjfh5maxwoqyhw` FOREIGN KEY (`employee_id`) REFERENCES `employees` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `medical_reports` (
  `created_at` datetime(6) NOT NULL,
  `encounter_id` bigint DEFAULT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `patient_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `type` varchar(40) NOT NULL,
  `created_by` varchar(60) DEFAULT NULL,
  `content` varchar(8000) DEFAULT NULL,
  `title` varchar(255) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `FK3vms19yslh5fp2ewsda8k71tb` (`patient_id`),
  CONSTRAINT `FK3vms19yslh5fp2ewsda8k71tb` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `medicine_batches` (
  `cost_price` decimal(12,2) DEFAULT NULL,
  `expiry_date` date NOT NULL,
  `qty_on_hand` int NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `medicine_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `batch_no` varchar(40) NOT NULL,
  `supplier` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKlx1wrvux29qsax38wrgd5m3l5` (`medicine_id`,`batch_no`),
  KEY `idx_batch_expiry` (`expiry_date`),
  CONSTRAINT `FKc7xcd7bwmfmmfm24oixxu00a2` FOREIGN KEY (`medicine_id`) REFERENCES `medicines` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `medicines` (
  `active` bit(1) NOT NULL,
  `reorder_level` int NOT NULL,
  `unit_price` decimal(12,2) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `code` varchar(20) NOT NULL,
  `form` varchar(30) NOT NULL,
  `strength` varchar(30) DEFAULT NULL,
  `brand_name` varchar(255) DEFAULT NULL,
  `generic_name` varchar(255) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UK2eauinawkcwc1dgy1xkmkpog5` (`code`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `patient_documents` (
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `patient_id` bigint NOT NULL,
  `size` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `category` varchar(40) DEFAULT NULL,
  `uploaded_by` varchar(60) DEFAULT NULL,
  `content_type` varchar(100) DEFAULT NULL,
  `file_name` varchar(255) NOT NULL,
  `stored_name` varchar(255) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `FKp79ws4v6evvpkfv9il1rxcemc` (`patient_id`),
  CONSTRAINT `FKp79ws4v6evvpkfv9il1rxcemc` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `patients` (
  `active` bit(1) NOT NULL,
  `dob` date NOT NULL,
  `blood_group` varchar(5) DEFAULT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `emergency_contact_phone` varchar(20) DEFAULT NULL,
  `mrn` varchar(20) NOT NULL,
  `nic` varchar(20) DEFAULT NULL,
  `phone` varchar(20) NOT NULL,
  `allergies` varchar(500) DEFAULT NULL,
  `address` varchar(255) DEFAULT NULL,
  `email` varchar(255) DEFAULT NULL,
  `emergency_contact_name` varchar(255) DEFAULT NULL,
  `first_name` varchar(255) NOT NULL,
  `last_name` varchar(255) NOT NULL,
  `gender` enum('FEMALE','MALE','OTHER') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKa8hrptt011ep19dudrbxvqe6m` (`mrn`),
  UNIQUE KEY `UK2bet3hc33mwd8qiepbkgx0bsr` (`nic`),
  KEY `idx_patient_name` (`last_name`,`first_name`),
  KEY `idx_patient_phone` (`phone`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `payments` (
  `amount` decimal(12,2) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `invoice_id` bigint NOT NULL,
  `received_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `receipt_no` varchar(20) NOT NULL,
  `received_by` varchar(60) DEFAULT NULL,
  `reference` varchar(255) DEFAULT NULL,
  `method` enum('BANK_TRANSFER','CARD','CASH','INSURANCE') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKie879iahnd4bsogocfdqv0r18` (`receipt_no`),
  KEY `FKrbqec6be74wab8iifh8g3i50i` (`invoice_id`),
  CONSTRAINT `FKrbqec6be74wab8iifh8g3i50i` FOREIGN KEY (`invoice_id`) REFERENCES `invoices` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `prescription_items` (
  `dispensed_qty` int NOT NULL,
  `duration_days` int NOT NULL,
  `quantity` int NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `medicine_id` bigint NOT NULL,
  `prescription_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `frequency` varchar(30) NOT NULL,
  `dose` varchar(50) NOT NULL,
  `instructions` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `FKacx7kmy9ksr443xpn5dccidro` (`medicine_id`),
  KEY `FK6uh7tdy2lv6sx34u1365acqsf` (`prescription_id`),
  CONSTRAINT `FK6uh7tdy2lv6sx34u1365acqsf` FOREIGN KEY (`prescription_id`) REFERENCES `prescriptions` (`id`),
  CONSTRAINT `FKacx7kmy9ksr443xpn5dccidro` FOREIGN KEY (`medicine_id`) REFERENCES `medicines` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `prescriptions` (
  `created_at` datetime(6) NOT NULL,
  `doctor_id` bigint NOT NULL,
  `encounter_id` bigint NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `patient_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `prescription_no` varchar(20) NOT NULL,
  `status` enum('CANCELLED','DISPENSED','PARTIAL','PENDING') NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKfs9a45748gdgwhu2blrqfwg1e` (`prescription_no`),
  KEY `FK24chc88e4so7cd6melh11rv6` (`doctor_id`),
  KEY `FK5brauc91c7omvqhemvtly1sop` (`encounter_id`),
  KEY `FKqydyol76jn1o37k1bdbkjgq74` (`patient_id`),
  CONSTRAINT `FK24chc88e4so7cd6melh11rv6` FOREIGN KEY (`doctor_id`) REFERENCES `doctors` (`id`),
  CONSTRAINT `FK5brauc91c7omvqhemvtly1sop` FOREIGN KEY (`encounter_id`) REFERENCES `encounters` (`id`),
  CONSTRAINT `FKqydyol76jn1o37k1bdbkjgq74` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `refresh_tokens` (
  `created_at` datetime(6) NOT NULL,
  `expires_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `revoked_at` datetime(6) DEFAULT NULL,
  `updated_at` datetime(6) NOT NULL,
  `user_id` bigint NOT NULL,
  `token_hash` varchar(64) NOT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_refresh_hash` (`token_hash`),
  KEY `FK1lih5y2npsf8u5o3vhdb9y0os` (`user_id`),
  CONSTRAINT `FK1lih5y2npsf8u5o3vhdb9y0os` FOREIGN KEY (`user_id`) REFERENCES `users` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `role_permissions` (
  `role_id` bigint NOT NULL,
  `permission` varchar(60) DEFAULT NULL,
  UNIQUE KEY `UKebe52bruv6ovf6b0wqc1hsuvy` (`role_id`,`permission`),
  CONSTRAINT `FKn5fotdgk8d1xvo8nav9uv3muc` FOREIGN KEY (`role_id`) REFERENCES `roles` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `roles` (
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `name` varchar(40) NOT NULL,
  `description` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKofx66keruapi6vyqpv6f2or37` (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `sequences` (
  `next_value` bigint NOT NULL,
  `name` varchar(30) NOT NULL,
  PRIMARY KEY (`name`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `stock_movements` (
  `qty` int NOT NULL,
  `batch_id` bigint NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `done_by` varchar(60) DEFAULT NULL,
  `reference` varchar(255) DEFAULT NULL,
  `type` enum('ADJUST','DISPENSE','EXPIRE','RECEIVE') NOT NULL,
  PRIMARY KEY (`id`),
  KEY `FKbb54gmh6li4m6hcoy9ai56gvu` (`batch_id`),
  CONSTRAINT `FKbb54gmh6li4m6hcoy9ai56gvu` FOREIGN KEY (`batch_id`) REFERENCES `medicine_batches` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `users` (
  `active` bit(1) NOT NULL,
  `failed_login_count` int DEFAULT NULL,
  `must_change_password` bit(1) DEFAULT NULL,
  `created_at` datetime(6) NOT NULL,
  `employee_id` bigint DEFAULT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `last_login_at` datetime(6) DEFAULT NULL,
  `locked_until` datetime(6) DEFAULT NULL,
  `role_id` bigint NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `username` varchar(60) NOT NULL,
  `full_name` varchar(255) NOT NULL,
  `password_hash` varchar(255) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKr43af9ap4edm43mmtq01oddj6` (`username`),
  UNIQUE KEY `UKd1s31g1a7ilra77m65xmka3ei` (`employee_id`),
  KEY `FKp56c1712k691lhsyewcssf40f` (`role_id`),
  CONSTRAINT `FK6p2ib82uai0pj9yk1iassppgq` FOREIGN KEY (`employee_id`) REFERENCES `employees` (`id`),
  CONSTRAINT `FKp56c1712k691lhsyewcssf40f` FOREIGN KEY (`role_id`) REFERENCES `roles` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
CREATE TABLE `wards` (
  `daily_rate` decimal(12,2) NOT NULL,
  `created_at` datetime(6) NOT NULL,
  `department_id` bigint DEFAULT NULL,
  `id` bigint NOT NULL AUTO_INCREMENT,
  `updated_at` datetime(6) NOT NULL,
  `type` varchar(30) NOT NULL,
  `name` varchar(255) NOT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `UKp4qpc4vqg3wmcws774tb1v0qo` (`name`),
  KEY `FKtne8t1tbs247l9kar3w9ajhon` (`department_id`),
  CONSTRAINT `FKtne8t1tbs247l9kar3w9ajhon` FOREIGN KEY (`department_id`) REFERENCES `departments` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;



SET FOREIGN_KEY_CHECKS = 1;
