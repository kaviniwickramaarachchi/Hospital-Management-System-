package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface AuditLogRepo extends JpaRepository<AuditLog, Long> {
    @Query("select a from AuditLog a where (:username is null or a.username = :username) and (:entity is null or a.entity = :entity) and a.at between :from and :to order by a.at desc") Page<AuditLog> search(@Param("username") String username, @Param("entity") String entity, @Param("from") LocalDateTime from, @Param("to") LocalDateTime to, Pageable pageable);
}
