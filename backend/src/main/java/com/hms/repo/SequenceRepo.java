package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface SequenceRepo extends JpaRepository<Sequence, String> {
    @Lock(LockModeType.PESSIMISTIC_WRITE) @Query("select s from Sequence s where s.name = :name") Optional<Sequence> lock(@Param("name") String name);
}
