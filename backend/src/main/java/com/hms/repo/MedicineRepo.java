package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface MedicineRepo extends JpaRepository<Medicine, Long> {
    @Query("select m from Medicine m where :q is null or lower(m.genericName) like lower(concat('%',:q,'%')) or lower(m.brandName) like lower(concat('%',:q,'%')) or m.code like concat('%',:q,'%') order by m.genericName") List<Medicine> search(@Param("q") String q);
}
