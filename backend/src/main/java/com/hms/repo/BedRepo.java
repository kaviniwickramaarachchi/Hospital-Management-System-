package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface BedRepo extends JpaRepository<Bed, Long> {
    List<Bed> findByWardIdOrderByBedNoAsc(Long wardId);
    List<Bed> findAllByOrderByWardNameAscBedNoAsc();
    long countByStatus(Enums.BedStatus status);
}
