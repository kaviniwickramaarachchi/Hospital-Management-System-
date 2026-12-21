package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface PrescriptionRepo extends JpaRepository<Prescription, Long> {
    List<Prescription> findByEncounterIdOrderByIdAsc(Long encounterId);
    List<Prescription> findByPatientIdOrderByCreatedAtDesc(Long patientId);
    List<Prescription> findByStatusInOrderByCreatedAtAsc(Collection<Enums.PrescriptionStatus> statuses);
    List<Prescription> findByCreatedAtBetween(LocalDateTime from, LocalDateTime to);
}
