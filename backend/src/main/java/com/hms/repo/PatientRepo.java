package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface PatientRepo extends JpaRepository<Patient, Long> {
    @Query("select p from Patient p where p.active = true and (:q is null or p.mrn = :q or p.nic = :q or p.phone like concat('%',:q,'%') or lower(concat(p.firstName,' ',p.lastName)) like lower(concat('%',:q,'%')))") Page<Patient> search(@Param("q") String q, Pageable pageable);
    long countByCreatedAtBetween(LocalDateTime from, LocalDateTime to);
    List<Patient> findByCreatedAtBetweenOrderByCreatedAtAsc(LocalDateTime from, LocalDateTime to);
    boolean existsByNic(String nic);
}
