package com.hms.web;

import com.hms.service.PayHereService;
import jakarta.servlet.http.HttpServletRequest;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpHeaders;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.net.URI;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;

/** Public endpoints PayHere talks to. They carry no login, so nothing here trusts the caller without a signature. */
@RestController
@RequestMapping("/api/payments/payhere")
@RequiredArgsConstructor
public class PaymentGatewayController {
    private final PayHereService payHere;

    /** Server-to-server payment notification (form-encoded POST). */
    @PostMapping("/notify")
    public ResponseEntity<Void> notify(HttpServletRequest req) {
        Map<String, String> n = new HashMap<>();
        req.getParameterMap().forEach((k, v) -> n.put(k, v.length == 0 ? "" : v[0]));
        boolean ok = payHere.handleNotification(n);
        return ResponseEntity.status(ok ? HttpStatus.OK : HttpStatus.BAD_REQUEST).build();
    }

    /** The patient's browser comes back here after paying. It only shows a page; it never marks anything paid. */
    @GetMapping("/return")
    public ResponseEntity<Void> back(@RequestParam(name = "order_id", required = false) String orderId) {
        return toPortal("return", orderId);
    }

    @GetMapping("/cancel")
    public ResponseEntity<Void> cancel(@RequestParam(name = "order_id", required = false) String orderId) {
        return toPortal("cancel", orderId);
    }

    private ResponseEntity<Void> toPortal(String result, String orderId) {
        String order = orderId == null ? "" : URLEncoder.encode(orderId, StandardCharsets.UTF_8);
        HttpHeaders h = new HttpHeaders();
        h.setLocation(URI.create("/#/portal/bills?payment=" + result + "&order=" + order));
        return new ResponseEntity<>(h, HttpStatus.FOUND);
    }
}
