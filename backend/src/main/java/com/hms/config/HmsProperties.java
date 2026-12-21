package com.hms.config;

import org.springframework.boot.context.properties.ConfigurationProperties;

@ConfigurationProperties(prefix = "hms")
public record HmsProperties(Jwt jwt, Security security, String uploadDir, Hospital hospital, boolean seedDemoData,
                            Payhere payhere, boolean patientSelfRegistration, boolean paymentTestGateway) {
    public record Jwt(String secret, int accessMinutes, int refreshHours) {}
    public record Security(int maxFailedLogins, int lockMinutes) {}
    public record Hospital(String name, String address, String phone, String currency) {}

    /**
     * PayHere payment gateway. Online payments are switched on only when both the merchant ID and
     * the merchant secret are set (from environment variables, never written in code).
     * publicUrl is the address PayHere can reach this server on, for the payment notification.
     */
    public record Payhere(String merchantId, String merchantSecret, boolean sandbox, String publicUrl) {
        public boolean configured() {
            return merchantId != null && !merchantId.isBlank() && merchantSecret != null && !merchantSecret.isBlank();
        }

        public String checkoutUrl() {
            return sandbox ? "https://sandbox.payhere.lk/pay/checkout" : "https://www.payhere.lk/pay/checkout";
        }

        public String baseUrl() {
            String u = publicUrl == null || publicUrl.isBlank() ? "http://localhost:8080" : publicUrl.trim();
            return u.endsWith("/") ? u.substring(0, u.length() - 1) : u;
        }
    }
}
