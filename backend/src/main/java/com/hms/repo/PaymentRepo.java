package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface PaymentRepo extends JpaRepository<Payment, Long> {
    List<Payment> findByInvoiceIdOrderByReceivedAtAsc(Long invoiceId);
    List<Payment> findByReceivedAtBetweenOrderByReceivedAtAsc(LocalDateTime from, LocalDateTime to);
    @Query("select coalesce(sum(p.amount),0) from Payment p where p.receivedAt >= :from and p.receivedAt < :to") java.math.BigDecimal total(@Param("from") LocalDateTime from, @Param("to") LocalDateTime to);
}
