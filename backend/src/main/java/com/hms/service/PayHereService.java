package com.hms.service;

import com.hms.common.ApiException;
import com.hms.config.HmsProperties;
import com.hms.domain.*;
import com.hms.repo.OnlinePaymentRepo;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.*;

/**
 * PayHere checkout (https://support.payhere.lk/api-&-mobile-sdk/checkout-api).
 * <ol>
 *   <li>{@link #start} records a PENDING online payment and returns the signed form the browser posts to PayHere.
 *       The patient types their card on PayHere's own page; this system never sees or stores card details.</li>
 *   <li>PayHere calls {@link #handleNotification} server-to-server. Only when the md5sig matches, the merchant ID,
 *       amount and currency match the order, and status_code is 2, is the invoice paid and a receipt recorded.</li>
 * </ol>
 */
@Slf4j
@Service
@RequiredArgsConstructor
public class PayHereService {
    private final HmsProperties props;
    private final OnlinePaymentRepo onlinePayments;
    private final BillingService billing;
    private final SecureRandom random = new SecureRandom();

    private boolean payhereConfigured() {
        return props.payhere() != null && props.payhere().configured();
    }

    /** The built-in simulated checkout (no real money). Only while no PayHere keys are set. */
    public boolean testMode() {
        return !payhereConfigured() && props.paymentTestGateway();
    }

    public boolean enabled() {
        return payhereConfigured() || testMode();
    }

    /** True for the built-in test gateway and for PayHere's sandbox: no real money moves. */
    public boolean sandbox() {
        return testMode() || props.payhere() == null || props.payhere().sandbox();
    }

    /** TEST, PAYHERE_SANDBOX, PAYHERE_LIVE or OFF. */
    public String mode() {
        if (payhereConfigured()) return props.payhere().sandbox() ? "PAYHERE_SANDBOX" : "PAYHERE_LIVE";
        return testMode() ? "TEST" : "OFF";
    }

    public Map<String, Object> start(Invoice inv, Patient p, String username) {
        return start(inv, p, username, "portal");
    }

    /** [back] is where the checkout page sends the user afterwards: portal (patient) or staff (billing desk). */
    @Transactional
    public Map<String, Object> start(Invoice inv, Patient p, String username, String back) {
        if (!enabled()) throw ApiException.bad("Online payments are not set up yet. Please pay at the hospital cashier.");
        if (!inv.getPatient().getId().equals(p.getId())) throw ApiException.notFound("Invoice");
        // A patient's own outpatient bill (consultation, pharmacy, lab) can be paid before the cashier issues it
        if (inv.getStatus() == Enums.InvoiceStatus.OPEN && inv.getAdmissionId() == null && !inv.getItems().isEmpty())
            billing.issue(inv, null);
        if (inv.getStatus() != Enums.InvoiceStatus.ISSUED && inv.getStatus() != Enums.InvoiceStatus.PARTIALLY_PAID)
            throw ApiException.bad("This bill is not awaiting payment");
        BigDecimal amount = inv.getBalance().setScale(2, RoundingMode.HALF_UP);
        if (amount.signum() <= 0) throw ApiException.bad("Nothing is due on this bill");
        var cfg = props.payhere();
        String currency = props.hospital().currency() == null ? "LKR" : props.hospital().currency();

        OnlinePayment op = new OnlinePayment();
        op.setOrderId(newOrderId(inv));
        op.setInvoice(inv);
        op.setPatient(p);
        op.setAmount(amount);
        op.setCurrency(currency);
        op.setCreatedBy(username);
        op.setGateway(testMode() ? "TEST" : "PAYHERE");
        onlinePayments.save(op);

        if (testMode()) {
            Map<String, Object> t = new LinkedHashMap<>();
            t.put("action", "/api/payments/test/checkout?back=" + ("staff".equals(back) ? "staff" : "portal"));
            t.put("fields", new LinkedHashMap<>(Map.of("order_id", op.getOrderId())));
            t.put("orderId", op.getOrderId());
            t.put("sandbox", true);
            t.put("mode", "TEST");
            return t;
        }

        String amountText = amount.toPlainString();
        String base = cfg.baseUrl();
        Map<String, String> f = new LinkedHashMap<>();
        f.put("merchant_id", cfg.merchantId().trim());
        f.put("return_url", base + "/api/payments/payhere/return?order_id=" + op.getOrderId());
        f.put("cancel_url", base + "/api/payments/payhere/cancel?order_id=" + op.getOrderId());
        f.put("notify_url", base + "/api/payments/payhere/notify");
        f.put("order_id", op.getOrderId());
        f.put("items", "Hospital bill " + inv.getInvoiceNo());
        f.put("currency", currency);
        f.put("amount", amountText);
        f.put("first_name", p.getFirstName());
        f.put("last_name", p.getLastName());
        f.put("email", p.getEmail() == null || p.getEmail().isBlank() ? "patient@example.com" : p.getEmail());
        f.put("phone", p.getPhone());
        f.put("address", p.getAddress() == null || p.getAddress().isBlank() ? "Sri Lanka" : p.getAddress());
        f.put("city", "Colombo");
        f.put("country", "Sri Lanka");
        f.put("custom_1", inv.getInvoiceNo());
        f.put("hash", md5Upper(cfg.merchantId().trim() + op.getOrderId() + amountText + currency + md5Upper(cfg.merchantSecret().trim())));

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("action", cfg.checkoutUrl());
        out.put("fields", f);
        out.put("orderId", op.getOrderId());
        out.put("sandbox", cfg.sandbox());
        out.put("mode", mode());
        return out;
    }

    /** What the test checkout page shows for an order. */
    @Transactional(readOnly = true)
    public Map<String, Object> testOrder(String orderId) {
        OnlinePayment op = onlinePayments.findByOrderId(orderId).filter(o -> "TEST".equals(o.getGateway()))
                .orElseThrow(() -> ApiException.notFound("Payment"));
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("orderId", op.getOrderId());
        m.put("invoiceNo", op.getInvoiceNo());
        m.put("patient", op.getPatient().getFullName());
        m.put("amount", op.getAmount());
        m.put("currency", op.getCurrency());
        m.put("status", op.getStatus());
        m.put("receiptNo", op.getReceiptNo());
        m.put("message", op.getStatusMessage());
        return m;
    }

    /** Finishes a payment on the built-in test checkout: result is success, fail or cancel. Never used with real PayHere keys. */
    @Transactional
    public Map<String, Object> completeTest(String orderId, String result) {
        if (!testMode()) throw ApiException.bad("The test gateway is switched off");
        OnlinePayment op = onlinePayments.lockByOrderId(orderId).filter(o -> "TEST".equals(o.getGateway()))
                .orElseThrow(() -> ApiException.notFound("Payment"));
        if (OnlinePayment.PENDING.equals(op.getStatus())) {
            op.setNotifiedAt(LocalDateTime.now());
            switch (result == null ? "" : result) {
                case "success" -> {
                    byte[] b = new byte[4];
                    random.nextBytes(b);
                    op.setStatusCode("2");
                    op.setGatewayPaymentId("TEST-" + HexFormat.of().formatHex(b).toUpperCase(Locale.ROOT));
                    op.setCardHint("VISA ************4242 (test)");
                    op.setStatusMessage("Test payment approved");
                    recordSuccess(op);
                }
                case "fail" -> {
                    op.setStatusCode("-2");
                    op.setStatus(OnlinePayment.FAILED);
                    op.setStatusMessage("Test card declined");
                }
                default -> {
                    op.setStatusCode("-1");
                    op.setStatus(OnlinePayment.CANCELLED);
                    op.setStatusMessage("Cancelled by the payer");
                }
            }
        }
        return testOrder(orderId);
    }

    /**
     * Server-to-server notification from PayHere. Returns true when the notification was genuine.
     * Safe to receive more than once for the same order.
     */
    @Transactional
    public boolean handleNotification(Map<String, String> n) {
        if (!payhereConfigured()) return false; // the built-in test gateway never takes PayHere callbacks
        var cfg = props.payhere();
        String merchantId = n.getOrDefault("merchant_id", "");
        String orderId = n.getOrDefault("order_id", "");
        String amount = n.getOrDefault("payhere_amount", "");
        String currency = n.getOrDefault("payhere_currency", "");
        String statusCode = n.getOrDefault("status_code", "");
        String sig = n.getOrDefault("md5sig", "");
        String expected = md5Upper(merchantId + orderId + amount + currency + statusCode + md5Upper(cfg.merchantSecret().trim()));
        if (!MessageDigest.isEqual(expected.getBytes(StandardCharsets.UTF_8), sig.toUpperCase(Locale.ROOT).getBytes(StandardCharsets.UTF_8))
                || !merchantId.equals(cfg.merchantId().trim())) {
            log.warn("Rejected PayHere notification for order {}: signature or merchant does not match", orderId);
            return false;
        }
        OnlinePayment op = onlinePayments.lockByOrderId(orderId).orElse(null);
        if (op == null || "TEST".equals(op.getGateway())) {
            log.warn("PayHere notification for unknown order {}", orderId);
            return false;
        }
        BigDecimal paid;
        try {
            paid = new BigDecimal(amount).setScale(2, RoundingMode.HALF_UP);
        } catch (NumberFormatException e) {
            return false;
        }
        if (paid.compareTo(op.getAmount()) != 0 || !currency.equals(op.getCurrency())) {
            log.warn("PayHere notification for order {} has amount {} {} but the order is {} {}", orderId, amount, currency, op.getAmount(), op.getCurrency());
            op.setStatusMessage("Amount or currency did not match the order");
            return false;
        }
        op.setNotifiedAt(LocalDateTime.now());
        op.setStatusCode(statusCode);
        op.setGatewayPaymentId(trim(n.get("payment_id"), 60));
        String card = n.getOrDefault("method", "") + " " + n.getOrDefault("card_no", "");
        op.setCardHint(trim(card.trim(), 40));
        op.setStatusMessage(trim(n.get("status_message"), 255));

        if (OnlinePayment.SUCCESS.equals(op.getStatus())) return true; // already recorded
        switch (statusCode) {
            case "2" -> recordSuccess(op);
            case "0" -> op.setStatus(OnlinePayment.PENDING);
            case "-1" -> op.setStatus(OnlinePayment.CANCELLED);
            case "-2" -> op.setStatus(OnlinePayment.FAILED);
            case "-3" -> op.setStatus(OnlinePayment.CHARGEDBACK);
            default -> op.setStatus(OnlinePayment.FAILED);
        }
        return true;
    }

    private void recordSuccess(OnlinePayment op) {
        Invoice inv = op.getInvoice();
        BigDecimal toApply = op.getAmount().min(inv.getBalance());
        if (toApply.signum() > 0 && (inv.getStatus() == Enums.InvoiceStatus.ISSUED || inv.getStatus() == Enums.InvoiceStatus.PARTIALLY_PAID)) {
            // Receipts are recorded as received by "online-payment" in the audit trail
            var ctx = SecurityContextHolder.getContext();
            var previous = ctx.getAuthentication();
            ctx.setAuthentication(new UsernamePasswordAuthenticationToken(
                    new com.hms.common.Current.Principal(0L, "online-payment", "Online payment", "SYSTEM"), null, List.of()));
            try {
                Payment pay = billing.pay(inv, toApply, Enums.PaymentMethod.CARD,
                        ("TEST".equals(op.getGateway()) ? "Test gateway " : "PayHere ") + op.getGatewayPaymentId() + " / " + op.getOrderId());
                op.setPayment(pay);
            } finally {
                ctx.setAuthentication(previous);
            }
        } else {
            log.warn("PayHere payment {} succeeded but invoice {} was already settled; refund it from the PayHere dashboard if needed",
                    op.getOrderId(), inv.getInvoiceNo());
            op.setStatusMessage("Paid at PayHere, but the bill was already settled. Check for a refund.");
        }
        op.setStatus(OnlinePayment.SUCCESS);
    }

    private String newOrderId(Invoice inv) {
        byte[] b = new byte[4];
        random.nextBytes(b);
        return inv.getInvoiceNo() + "-" + HexFormat.of().formatHex(b).toUpperCase(Locale.ROOT);
    }

    private static String trim(String s, int max) {
        if (s == null) return null;
        return s.length() <= max ? s : s.substring(0, max);
    }

    static String md5Upper(String s) {
        try {
            return HexFormat.of().formatHex(MessageDigest.getInstance("MD5").digest(s.getBytes(StandardCharsets.UTF_8))).toUpperCase(Locale.ROOT);
        } catch (Exception e) {
            throw new IllegalStateException(e);
        }
    }
}
