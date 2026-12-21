package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface AdmissionRepo extends JpaRepository<Admission, Long> {
    List<Admission> findByStatusOrderByAdmittedAtDesc(Enums.AdmissionStatus status);
    List<Admission> findAllByOrderByAdmittedAtDesc();
    List<Admission> findByPatientIdOrderByAdmittedAtDesc(Long patientId);
    Optional<Admission> findFirstByBedIdAndStatus(Long bedId, Enums.AdmissionStatus status);
    boolean existsByPatientIdAndStatus(Long patientId, Enums.AdmissionStatus status);
    long countByStatus(Enums.AdmissionStatus status);
}
