package com.hms.service;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.domain.*;
import com.hms.repo.InvoiceRepo;
import com.hms.repo.PaymentRepo;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.LocalDateTime;

import static com.hms.domain.Enums.InvoiceStatus.*;

/**
 * Charge capture. Every module posts its charges here: consultation, lab, pharmacy, admission.
 * Charges collect on the patient's OPEN invoice (one per admission for inpatients) until it is issued.
 */
@Service
@RequiredArgsConstructor
public class BillingService {
    private final InvoiceRepo invoices;
    private final PaymentRepo payments;
    private final SequenceService seq;

    @Transactional
    public Invoice addCharge(Patient patient, Long admissionId, Enums.ChargeSource source, String sourceRef,
                             String description, int qty, BigDecimal unitPrice) {
        Invoice inv = openInvoice(patient, admissionId);
        InvoiceItem item = new InvoiceItem();
        item.setInvoice(inv);
        item.setSourceType(source);
        item.setSourceRef(sourceRef);
        item.setDescription(description);
        item.setQty(qty);
        item.setUnitPrice(unitPrice);
        item.setAmount(unitPrice.multiply(BigDecimal.valueOf(qty)));
        inv.getItems().add(item);
        inv.recalculate();
        return invoices.save(inv);
    }

    /** A bill of its own (not merged into the patient's open invoice), e.g. an appointment fee paid in advance. */
    @Transactional
    public Invoice standaloneInvoice(Patient patient, Enums.ChargeSource source, String sourceRef, String description,
                                     int qty, BigDecimal unitPrice) {
        Invoice inv = new Invoice();
        inv.setInvoiceNo(seq.next("invoice", "INV-"));
        inv.setPatient(patient);
        inv = invoices.save(inv);
        InvoiceItem item = new InvoiceItem();
        item.setInvoice(inv);
        item.setSourceType(source);
        item.setSourceRef(sourceRef);
        item.setDescription(description);
        item.setQty(qty);
        item.setUnitPrice(unitPrice);
        item.setAmount(unitPrice.multiply(BigDecimal.valueOf(qty)));
        inv.getItems().add(item);
        inv.recalculate();
        return invoices.save(inv);
    }

    @Transactional
    public Invoice openInvoice(Patient patient, Long admissionId) {
        var existing = admissionId != null
                ? invoices.findFirstByAdmissionIdAndStatusOrderByIdDesc(admissionId, OPEN)
                : invoices.findFirstByPatientIdAndStatusAndAdmissionIdIsNullOrderByIdDesc(patient.getId(), OPEN);
        return existing.orElseGet(() -> {
            Invoice i = new Invoice();
            i.setInvoiceNo(seq.next("invoice", "INV-"));
            i.setPatient(patient);
            i.setAdmissionId(admissionId);
            return invoices.save(i);
        });
    }

    @Transactional
    public Invoice issue(Invoice inv, BigDecimal discount) {
        if (inv.getStatus() != OPEN) throw ApiException.bad("Only open invoices can be issued");
        if (inv.getItems().isEmpty()) throw ApiException.bad("The invoice has no charges");
        if (discount != null) {
            if (discount.signum() < 0 || discount.compareTo(inv.getSubtotal()) > 0) throw ApiException.bad("Invalid discount");
            inv.setDiscount(discount);
        }
        inv.recalculate();
        inv.setStatus(inv.getTotal().signum() == 0 ? PAID : ISSUED);
        inv.setIssuedAt(LocalDateTime.now());
        inv.setIssuedBy(Current.username());
        return inv;
    }

    @Transactional
    public Payment pay(Invoice inv, BigDecimal amount, Enums.PaymentMethod method, String reference) {
        if (inv.getStatus() == OPEN) issue(inv, null);
        if (inv.getStatus() != ISSUED && inv.getStatus() != PARTIALLY_PAID)
            throw ApiException.bad("This invoice is not awaiting payment");
        if (amount == null || amount.signum() <= 0) throw ApiException.bad("Amount must be greater than zero");
        if (amount.compareTo(inv.getBalance()) > 0) throw ApiException.bad("Amount exceeds the balance due (" + inv.getBalance() + ")");
        Payment p = new Payment();
        p.setReceiptNo(seq.next("receipt", "RCT-"));
        p.setInvoice(inv);
        p.setAmount(amount);
        p.setMethod(method);
        p.setReference(reference);
        p.setReceivedBy(Current.username());
        p.setReceivedAt(LocalDateTime.now());
        payments.save(p);
        inv.setPaidAmount(inv.getPaidAmount().add(amount));
        inv.setStatus(inv.getBalance().signum() == 0 ? PAID : PARTIALLY_PAID);
        return p;
    }
}
