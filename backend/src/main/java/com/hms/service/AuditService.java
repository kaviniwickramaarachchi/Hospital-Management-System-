package com.hms.service;

import com.hms.domain.AuditLog;
import com.hms.repo.AuditLogRepo;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Propagation;
import org.springframework.transaction.annotation.Transactional;

@Slf4j
@Service
@RequiredArgsConstructor
public class AuditService {
    private final AuditLogRepo repo;

    /** Runs in its own transaction so a failed business transaction still leaves its audit trail. */
    @Transactional(propagation = Propagation.REQUIRES_NEW)
    public void record(Long userId, String username, String action, String entity, String entityId, String details, String ip) {
        try {
            AuditLog a = new AuditLog();
            a.setUserId(userId);
            a.setUsername(username);
            a.setAction(action);
            a.setEntity(entity);
            a.setEntityId(entityId);
            a.setDetails(details != null && details.length() > 500 ? details.substring(0, 500) : details);
            a.setIp(ip);
            repo.save(a);
        } catch (Exception e) {
            log.error("Audit write failed: {}", e.getMessage());
        }
    }
}
