package com.hms.repo;

import com.hms.domain.OnlinePayment;
import jakarta.persistence.LockModeType;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.List;
import java.util.Optional;

public interface OnlinePaymentRepo extends JpaRepository<OnlinePayment, Long> {
    Optional<OnlinePayment> findByOrderId(String orderId);

    /** Row lock so two notifications for the same order cannot both record a payment. */
    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("select o from OnlinePayment o where o.orderId = :orderId")
    Optional<OnlinePayment> lockByOrderId(@Param("orderId") String orderId);

    List<OnlinePayment> findByPatientIdOrderByCreatedAtDesc(Long patientId);
}
