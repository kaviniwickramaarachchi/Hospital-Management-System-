package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface EncounterRepo extends JpaRepository<Encounter, Long> {
    List<Encounter> findByPatientIdOrderByStartedAtDesc(Long patientId);
    Optional<Encounter> findByAppointmentId(Long appointmentId);
    @Query("select e from Encounter e where (:doctorId is null or e.doctor.id = :doctorId) and (:status is null or e.status = :status) and e.startedAt >= :from order by e.startedAt desc") List<Encounter> search(@Param("doctorId") Long doctorId, @Param("status") Enums.EncounterStatus status, @Param("from") LocalDateTime from);
}
