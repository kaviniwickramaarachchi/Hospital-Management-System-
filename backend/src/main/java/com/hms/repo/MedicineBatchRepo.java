package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface MedicineBatchRepo extends JpaRepository<MedicineBatch, Long> {
    List<MedicineBatch> findByMedicineIdOrderByExpiryDateAsc(Long medicineId);
    @Lock(LockModeType.PESSIMISTIC_WRITE) @Query("select b from MedicineBatch b where b.medicine.id = :medicineId and b.qtyOnHand > 0 and b.expiryDate > :today order by b.expiryDate asc") List<MedicineBatch> availableForUpdate(@Param("medicineId") Long medicineId, @Param("today") LocalDate today);
    @Query("select coalesce(sum(b.qtyOnHand),0) from MedicineBatch b where b.medicine.id = :medicineId and b.expiryDate > :today") int stockOf(@Param("medicineId") Long medicineId, @Param("today") LocalDate today);
    @Query("select b from MedicineBatch b where b.qtyOnHand > 0 and b.expiryDate <= :until order by b.expiryDate") List<MedicineBatch> expiringBy(@Param("until") LocalDate until);
    @Query("select b from MedicineBatch b where b.qtyOnHand > 0 order by b.medicine.genericName, b.expiryDate") List<MedicineBatch> inStock();
    Optional<MedicineBatch> findByMedicineIdAndBatchNo(Long medicineId, String batchNo);
}
