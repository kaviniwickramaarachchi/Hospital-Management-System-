package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface AppointmentRepo extends JpaRepository<Appointment, Long> {
    @Query("select a from Appointment a where a.startAt >= :from and a.startAt < :to and (:doctorId is null or a.doctor.id = :doctorId) and (:status is null or a.status = :status) order by a.startAt") List<Appointment> search(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to, @Param("doctorId") Long doctorId, @Param("status") Enums.AppointmentStatus status);
    List<Appointment> findByPatientIdOrderByStartAtDesc(Long patientId);
    @Query("select a from Appointment a where a.doctor.id = :doctorId and a.status not in (com.hms.domain.Enums.AppointmentStatus.CANCELLED, com.hms.domain.Enums.AppointmentStatus.NO_SHOW) and a.startAt < :end and a.endAt > :start and (:excludeId is null or a.id <> :excludeId)") List<Appointment> overlapping(@Param("doctorId") Long doctorId, @Param("start") LocalDateTime start, @Param("end") LocalDateTime end, @Param("excludeId") Long excludeId);
    @Query("select coalesce(max(a.tokenNo),0) from Appointment a where a.doctor.id = :doctorId and a.startAt >= :from and a.startAt < :to") int maxToken(@Param("doctorId") Long doctorId, @Param("from") LocalDateTime from, @Param("to") LocalDateTime to);
}
