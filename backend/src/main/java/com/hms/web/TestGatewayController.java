package com.hms.web;

import com.hms.common.ApiException;
import com.hms.service.PayHereService;
import lombok.RequiredArgsConstructor;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.nio.charset.StandardCharsets;
import java.util.Map;

/**
 * The built-in TEST payment page. It looks like a card checkout but no card is read and no money moves.
 * It exists only while the hospital has not set PayHere keys, so payments can be tried safely.
 * Patients and the billing desk are sent here by the same "Pay online" buttons that later go to PayHere.
 */
@RestController
@RequestMapping("/api/payments/test")
@RequiredArgsConstructor
public class TestGatewayController {
    private final PayHereService gateway;

    @RequestMapping(value = "/checkout", method = {RequestMethod.GET, RequestMethod.POST})
    public ResponseEntity<String> checkout(@RequestParam("order_id") String orderId,
                                           @RequestParam(name = "back", defaultValue = "portal") String back) {
        requireTest();
        Map<String, Object> o = gateway.testOrder(orderId);
        if (!"PENDING".equals(o.get("status"))) return page(result(o, back));
        String body = "<h1>Pay online</h1>"
                + "<p class='test'>TEST MODE: no real card is used and no money is taken.</p>"
                + "<table><tr><td>Bill</td><td><b>" + esc(o.get("invoiceNo")) + "</b></td></tr>"
                + "<tr><td>Patient</td><td>" + esc(o.get("patient")) + "</td></tr>"
                + "<tr><td>Amount</td><td><b>" + esc(o.get("currency")) + " " + esc(o.get("amount")) + "</b></td></tr>"
                + "<tr><td>Card</td><td>VISA 4242 4242 4242 4242 (test card)</td></tr></table>"
                + form(orderId, back, "success", "Pay now (test card)", "pay")
                + form(orderId, back, "fail", "Simulate a declined card", "alt")
                + form(orderId, back, "cancel", "Cancel", "alt");
        return page(body);
    }

    @PostMapping("/complete")
    public ResponseEntity<String> complete(@RequestParam("order_id") String orderId,
                                           @RequestParam("result") String result,
                                           @RequestParam(name = "back", defaultValue = "portal") String back) {
        requireTest();
        return page(result(gateway.completeTest(orderId, result), back));
    }

    private void requireTest() {
        if (!gateway.testMode()) throw ApiException.notFound("Page");
    }

    private static String result(Map<String, Object> o, String back) {
        String status = String.valueOf(o.get("status"));
        boolean ok = "SUCCESS".equals(status);
        String link = "staff".equals(back) ? "/#/billing"
                : "/#/portal/bills?payment=" + (ok ? "return" : "cancel") + "&order=" + o.get("orderId");
        return "<h1>" + (ok ? "Payment received" : "Payment not completed") + "</h1>"
                + "<p class='test'>TEST MODE: no real money was taken.</p>"
                + "<p>Bill <b>" + esc(o.get("invoiceNo")) + "</b>: " + esc(o.get("currency")) + " " + esc(o.get("amount")) + "</p>"
                + (ok ? "<p>Receipt <b>" + esc(o.get("receiptNo")) + "</b></p>" : "<p>" + esc(o.get("message")) + "</p>")
                + "<p><a class='pay btn' href='" + link + "'>Back to the hospital system</a></p>";
    }

    private static String form(String orderId, String back, String result, String label, String cls) {
        return "<form method='post' action='/api/payments/test/complete'>"
                + "<input type='hidden' name='order_id' value='" + esc(orderId) + "'>"
                + "<input type='hidden' name='back' value='" + esc(back) + "'>"
                + "<input type='hidden' name='result' value='" + result + "'>"
                + "<button class='" + cls + "' type='submit'>" + label + "</button></form>";
    }

    private static String esc(Object v) {
        return v == null ? "" : String.valueOf(v).replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
                .replace("\"", "&quot;").replace("'", "&#39;");
    }

    private static ResponseEntity<String> page(String body) {
        String html = "<!doctype html><html><head><meta charset='utf-8'><meta name='viewport' content='width=device-width,initial-scale=1'>"
                + "<title>Pay online (test)</title><style>"
                + "body{font-family:Segoe UI,Arial,sans-serif;background:#eef3fb;margin:0;display:flex;justify-content:center;padding:32px 12px}"
                + ".card{background:#fff;border-radius:14px;box-shadow:0 6px 24px rgba(20,40,90,.15);padding:28px;max-width:420px;width:100%}"
                + "h1{margin:0 0 8px;font-size:22px;color:#12326b}.test{background:#fff3cd;color:#6b4a00;padding:8px 12px;border-radius:8px;font-size:13px}"
                + "table{width:100%;margin:14px 0}td{padding:6px 0;font-size:15px}td:first-child{color:#667}"
                + "button,.btn{display:block;width:100%;box-sizing:border-box;text-align:center;text-decoration:none;border:0;border-radius:10px;padding:13px;font-size:15px;font-weight:700;margin-top:10px;cursor:pointer}"
                + ".pay{background:#5b3fd6;color:#fff}.alt{background:#e8ecf5;color:#223}"
                + "</style></head><body><div class='card'>" + body + "</div></body></html>";
        return ResponseEntity.ok().contentType(new MediaType("text", "html", StandardCharsets.UTF_8)).body(html);
    }
}