package com.hms.repo;

import com.hms.domain.*;
import org.springframework.data.jpa.repository.*;
import org.springframework.data.domain.*;
import org.springframework.data.repository.query.Param;
import jakarta.persistence.LockModeType;
import java.time.*;
import java.util.*;

public interface InvoiceRepo extends JpaRepository<Invoice, Long> {
    @Query("select i from Invoice i where (:patientId is null or i.patient.id = :patientId) and (:status is null or i.status = :status) and (:q is null or i.invoiceNo like concat('%',:q,'%') or i.patient.mrn = :q or lower(concat(i.patient.firstName,' ',i.patient.lastName)) like lower(concat('%',:q,'%'))) order by i.createdAt desc") Page<Invoice> search(@Param("patientId") Long patientId, @Param("status") Enums.InvoiceStatus status, @Param("q") String q, Pageable p);
    Optional<Invoice> findFirstByPatientIdAndStatusAndAdmissionIdIsNullOrderByIdDesc(Long patientId, Enums.InvoiceStatus status);
    Optional<Invoice> findFirstByAdmissionIdAndStatusOrderByIdDesc(Long admissionId, Enums.InvoiceStatus status);
    List<Invoice> findByPatientIdOrderByCreatedAtDesc(Long patientId);
    /** Invoices holding a charge with this reference, e.g. APT-12 for an appointment fee paid in advance. */
    List<Invoice> findByItemsSourceRef(String sourceRef);
    boolean existsByItemsSourceRef(String sourceRef);
    List<Invoice> findByCreatedAtBetween(LocalDateTime from, LocalDateTime to);
}
