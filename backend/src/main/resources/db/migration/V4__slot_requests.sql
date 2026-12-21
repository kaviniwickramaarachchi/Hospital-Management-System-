-- "Request a slot" form on the public website: requests wait for the reception desk.
CREATE TABLE `slot_requests` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `full_name` varchar(120) NOT NULL,
  `email` varchar(120) DEFAULT NULL,
  `phone` varchar(20) NOT NULL,
  `service` varchar(80) DEFAULT NULL,
  `preferred_date` date DEFAULT NULL,
  `message` varchar(1000) DEFAULT NULL,
  `status` varchar(20) NOT NULL,
  `staff_note` varchar(500) DEFAULT NULL,
  `handled_by` varchar(60) DEFAULT NULL,
  `handled_at` datetime(6) DEFAULT NULL,
  `ip` varchar(64) DEFAULT NULL,
  PRIMARY KEY (`id`),
  KEY `idx_slot_requests_status` (`status`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;