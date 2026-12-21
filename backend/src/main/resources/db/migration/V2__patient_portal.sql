-- Patient portal: a login can belong to a patient (role PATIENT) instead of an employee.
ALTER TABLE `users` ADD COLUMN `patient_id` bigint DEFAULT NULL;
ALTER TABLE `users` ADD UNIQUE KEY `uk_users_patient` (`patient_id`);
ALTER TABLE `users` ADD CONSTRAINT `fk_users_patient` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`);

-- Online card payments through the payment gateway (PayHere).
-- A row is created when the patient starts a payment; it becomes SUCCESS only after the
-- gateway's signed server-to-server notification is verified. Card details are never stored.
CREATE TABLE `online_payments` (
  `id` bigint NOT NULL AUTO_INCREMENT,
  `created_at` datetime(6) NOT NULL,
  `updated_at` datetime(6) NOT NULL,
  `order_id` varchar(40) NOT NULL,
  `invoice_id` bigint NOT NULL,
  `patient_id` bigint NOT NULL,
  `amount` decimal(12,2) NOT NULL,
  `currency` varchar(3) NOT NULL,
  `status` varchar(20) NOT NULL,
  `gateway` varchar(20) NOT NULL,
  `gateway_payment_id` varchar(60) DEFAULT NULL,
  `status_code` varchar(5) DEFAULT NULL,
  `status_message` varchar(255) DEFAULT NULL,
  `card_hint` varchar(40) DEFAULT NULL,
  `payment_id` bigint DEFAULT NULL,
  `created_by` varchar(60) DEFAULT NULL,
  `notified_at` datetime(6) DEFAULT NULL,
  PRIMARY KEY (`id`),
  UNIQUE KEY `uk_online_payments_order` (`order_id`),
  KEY `idx_online_payments_patient` (`patient_id`),
  CONSTRAINT `fk_online_payments_invoice` FOREIGN KEY (`invoice_id`) REFERENCES `invoices` (`id`),
  CONSTRAINT `fk_online_payments_patient` FOREIGN KEY (`patient_id`) REFERENCES `patients` (`id`),
  CONSTRAINT `fk_online_payments_payment` FOREIGN KEY (`payment_id`) REFERENCES `payments` (`id`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
