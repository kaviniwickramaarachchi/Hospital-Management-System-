package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface LeaveRequestRepo extends JpaRepository<LeaveRequest, Long> {
    List<LeaveRequest> findAllByOrderByCreatedAtDesc();
    List<LeaveRequest> findByStatusOrderByCreatedAtDesc(Enums.LeaveStatus status);
    List<LeaveRequest> findByEmployeeIdOrderByCreatedAtDesc(Long employeeId);
    @Query("select l from LeaveRequest l where l.fromDate <= :to and l.toDate >= :from") List<LeaveRequest> overlapping(@Param("from") LocalDate from, @Param("to") LocalDate to);
    @Query("select l from LeaveRequest l where l.status = com.hms.domain.Enums.LeaveStatus.APPROVED and l.fromDate <= :d and l.toDate >= :d") List<LeaveRequest> approvedOn(@Param("d") LocalDate d);
}
