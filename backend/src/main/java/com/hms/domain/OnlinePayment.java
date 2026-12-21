package com.hms.domain;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/**
 * One attempt to pay an invoice online through the payment gateway.
 * Status: PENDING (sent to the gateway), SUCCESS, FAILED, CANCELLED, CHARGEDBACK.
 * Only a verified gateway notification moves it to SUCCESS and records the receipt.
 */
@Entity
@Table(name = "online_payments")
@Getter
@Setter
public class OnlinePayment extends BaseEntity {
    public static final String PENDING = "PENDING", SUCCESS = "SUCCESS", FAILED = "FAILED",
            CANCELLED = "CANCELLED", CHARGEDBACK = "CHARGEDBACK";

    @Column(name = "order_id", nullable = false, unique = true, length = 40)
    private String orderId;

    @JsonIgnore
    @ManyToOne(optional = false)
    @JoinColumn(name = "invoice_id")
    private Invoice invoice;

    @JsonIgnore
    @ManyToOne(optional = false)
    @JoinColumn(name = "patient_id")
    private Patient patient;

    @Column(nullable = false, precision = 12, scale = 2)
    private BigDecimal amount;

    @Column(nullable = false, length = 3)
    private String currency;

    @Column(nullable = false, length = 20)
    private String status = PENDING;

    @Column(nullable = false, length = 20)
    private String gateway = "PAYHERE";

    @Column(name = "gateway_payment_id", length = 60)
    private String gatewayPaymentId;

    @Column(name = "status_code", length = 5)
    private String statusCode;

    @Column(name = "status_message")
    private String statusMessage;

    /** Card type and masked number as reported by the gateway, e.g. "VISA ************4242". Never the full card. */
    @Column(name = "card_hint", length = 40)
    private String cardHint;

    @JsonIgnore
    @ManyToOne
    @JoinColumn(name = "payment_id")
    private Payment payment;

    @Column(name = "created_by", length = 60)
    private String createdBy;

    @Column(name = "notified_at")
    private LocalDateTime notifiedAt;

    public String getInvoiceNo() {
        return invoice == null ? null : invoice.getInvoiceNo();
    }

    public String getReceiptNo() {
        return payment == null ? null : payment.getReceiptNo();
    }
}
