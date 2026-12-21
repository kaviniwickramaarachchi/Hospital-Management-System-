package com.hms.config;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.core.annotation.Order;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * Makes the audit log append-only at database level: MySQL triggers refuse UPDATE and DELETE on audit_logs.
 * Runs at every start and only creates triggers that are missing. If the MySQL account may not create
 * triggers (binary logging on, no SUPER privilege and log_bin_trust_function_creators=0), the app still
 * starts and logs how to fix it; the application itself never updates or deletes audit rows.
 */
@Slf4j
@Component
@Order(0)
@RequiredArgsConstructor
public class AuditTriggerInstaller implements ApplicationRunner {
    private final JdbcTemplate jdbc;

    @Override
    public void run(ApplicationArguments args) {
        create("audit_logs_no_update", "UPDATE");
        create("audit_logs_no_delete", "DELETE");
    }

    private void create(String name, String event) {
        try {
            Integer n = jdbc.queryForObject(
                    "select count(*) from information_schema.TRIGGERS where TRIGGER_SCHEMA = database() and TRIGGER_NAME = ?",
                    Integer.class, name);
            if (n != null && n > 0) return;
            jdbc.execute("CREATE TRIGGER " + name + " BEFORE " + event + " ON audit_logs FOR EACH ROW "
                    + "SIGNAL SQLSTATE '45000' SET MESSAGE_TEXT = 'audit_logs is append-only'");
            log.info("Created audit trigger {}", name);
        } catch (Exception e) {
            log.warn("Could not create audit trigger {} ({}). The app works, but to lock the audit log at database level "
                    + "run as MySQL root: SET PERSIST log_bin_trust_function_creators = 1; then restart.", name, e.getMessage());
        }
    }
}
