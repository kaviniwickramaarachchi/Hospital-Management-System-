package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface DiagnosisRepo extends JpaRepository<Diagnosis, Long> {
    @Query("select d from Diagnosis d where d.encounter.id = :encounterId order by d.id") List<Diagnosis> findByEncounterIdOrderByIdAsc(@Param("encounterId") Long encounterId);
    @Query("select d from Diagnosis d where d.encounter.patient.id = :patientId order by d.createdAt desc") List<Diagnosis> findByEncounterPatientIdOrderByCreatedAtDesc(@Param("patientId") Long patientId);
}
