package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface LabOrderRepo extends JpaRepository<LabOrder, Long> {
    @Query("select o from LabOrder o where (:status is null or o.status = :status) and o.createdAt >= :from order by case when o.priority = com.hms.domain.Enums.LabPriority.URGENT then 0 else 1 end, o.createdAt") List<LabOrder> worklist(@Param("status") Enums.LabOrderStatus status, @Param("from") LocalDateTime from);
    List<LabOrder> findByPatientIdOrderByCreatedAtDesc(Long patientId);
    List<LabOrder> findByEncounterIdOrderByIdAsc(Long encounterId);
    long countByStatusIn(Collection<Enums.LabOrderStatus> s);
    List<LabOrder> findByCreatedAtBetween(LocalDateTime from, LocalDateTime to);
}
