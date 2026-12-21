package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface MedicalReportRepo extends JpaRepository<MedicalReport, Long> {
    List<MedicalReport> findByPatientIdOrderByCreatedAtDesc(Long patientId);

    List<MedicalReport> findByEncounterIdOrderByIdAsc(Long encounterId);
}
