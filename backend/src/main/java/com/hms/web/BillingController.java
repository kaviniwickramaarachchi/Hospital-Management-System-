package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Perms;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.BillingService;
import com.hms.service.PdfService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.http.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.util.*;

@RestController
@RequestMapping("/api")
@RequiredArgsConstructor
public class BillingController {
    private final InvoiceRepo invoices;
    private final PaymentRepo payments;
    private final PatientRepo patients;
    private final BillingService billing;
    private final PdfService pdf;
    private final com.hms.service.PayHereService gateway;
    private final OnlinePaymentRepo onlinePayments;

    public record ChargeRequest(@NotBlank String description, @Min(1) int qty, @NotNull @DecimalMin("0") BigDecimal unitPrice) {}
    public record NewInvoiceRequest(@NotNull Long patientId) {}
    public record IssueRequest(@DecimalMin("0") BigDecimal discount) {}
    public record PaymentRequest(@NotNull @DecimalMin("0.01") BigDecimal amount, @NotNull Enums.PaymentMethod method, String reference) {}

    @GetMapping("/invoices")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_READ + "')")
    public Page<Invoice> list(@RequestParam(required = false) Long patientId,
                              @RequestParam(required = false) Enums.InvoiceStatus status,
                              @RequestParam(required = false) String q,
                              @RequestParam(defaultValue = "0") int page,
                              @RequestParam(defaultValue = "20") int size) {
        return invoices.search(patientId, status, AdminController.blank(q), PageRequest.of(page, Math.min(size, 100)));
    }

    @GetMapping("/invoices/{id}")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_READ + "')")
    public Map<String, Object> get(@PathVariable Long id) {
        Invoice inv = find(id);
        return Map.of("invoice", inv, "payments", payments.findByInvoiceIdOrderByReceivedAtAsc(id));
    }

    /** Opens (or returns) the patient's current open invoice, e.g. for walk-in charges. */
    @PostMapping("/invoices")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_WRITE + "')")
    @Transactional
    public Invoice open(@Valid @RequestBody NewInvoiceRequest r) {
        return billing.openInvoice(patients.findById(r.patientId()).orElseThrow(() -> ApiException.notFound("Patient")), null);
    }

    @PostMapping("/invoices/{id}/items")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_WRITE + "')")
    @Transactional
    public Invoice addItem(@PathVariable Long id, @Valid @RequestBody ChargeRequest r) {
        Invoice inv = find(id);
        if (inv.getStatus() != Enums.InvoiceStatus.OPEN) throw ApiException.bad("Charges can only be added to open invoices");
        return billing.addCharge(inv.getPatient(), inv.getAdmissionId(), Enums.ChargeSource.OTHER, null, r.description(), r.qty(), r.unitPrice());
    }

    @DeleteMapping("/invoices/{id}/items/{itemId}")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_WRITE + "')")
    @Transactional
    public Invoice removeItem(@PathVariable Long id, @PathVariable Long itemId) {
        Invoice inv = find(id);
        if (inv.getStatus() != Enums.InvoiceStatus.OPEN) throw ApiException.bad("Only open invoices can be changed");
        if (!inv.getItems().removeIf(i -> i.getId().equals(itemId))) throw ApiException.notFound("Invoice item");
        inv.recalculate();
        return inv;
    }

    @PostMapping("/invoices/{id}/issue")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_WRITE + "')")
    @Transactional
    public Invoice issue(@PathVariable Long id, @RequestBody(required = false) IssueRequest r) {
        return billing.issue(find(id), r == null ? null : r.discount());
    }

    /** The billing desk takes a card payment through the payment gateway (test checkout until PayHere is set up). */
    @PostMapping("/invoices/{id}/online-payment")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_WRITE + "')")
    @Transactional
    public Map<String, Object> onlinePayment(@PathVariable Long id) {
        Invoice inv = find(id);
        return gateway.start(inv, inv.getPatient(), com.hms.common.Current.username(), "staff");
    }

    @GetMapping("/invoices/online/{orderId}")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_READ + "')")
    public OnlinePayment onlineStatus(@PathVariable String orderId) {
        return onlinePayments.findByOrderId(orderId).orElseThrow(() -> ApiException.notFound("Payment"));
    }

    @PostMapping("/invoices/{id}/cancel")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_WRITE + "')")
    @Transactional
    public Invoice cancel(@PathVariable Long id) {
        Invoice inv = find(id);
        if (inv.getPaidAmount().signum() > 0) throw ApiException.bad("Invoices with payments cannot be cancelled");
        if (inv.getStatus() == Enums.InvoiceStatus.CANCELLED) throw ApiException.bad("Already cancelled");
        inv.setStatus(Enums.InvoiceStatus.CANCELLED);
        return inv;
    }

    @PostMapping("/invoices/{id}/payments")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_WRITE + "')")
    @Transactional
    public Payment pay(@PathVariable Long id, @Valid @RequestBody PaymentRequest r) {
        return billing.pay(find(id), r.amount(), r.method(), r.reference());
    }

    @GetMapping("/invoices/{id}/pdf")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_READ + "')")
    public ResponseEntity<byte[]> invoicePdf(@PathVariable Long id) {
        Invoice inv = find(id);
        return pdfResponse(inv.getInvoiceNo(), pdf.invoice(inv, payments.findByInvoiceIdOrderByReceivedAtAsc(id)));
    }

    @GetMapping("/payments/{id}/receipt")
    @PreAuthorize("hasAuthority('" + Perms.BILLING_READ + "')")
    public ResponseEntity<byte[]> receipt(@PathVariable Long id) {
        Payment p = payments.findById(id).orElseThrow(() -> ApiException.notFound("Payment"));
        return pdfResponse(p.getReceiptNo(), pdf.receipt(p));
    }

    static ResponseEntity<byte[]> pdfResponse(String name, byte[] body) {
        return ResponseEntity.ok().contentType(MediaType.APPLICATION_PDF)
                .header(HttpHeaders.CONTENT_DISPOSITION, "inline; filename=" + name + ".pdf").body(body);
    }

    private Invoice find(Long id) {
        return invoices.findById(id).orElseThrow(() -> ApiException.notFound("Invoice"));
    }
}
