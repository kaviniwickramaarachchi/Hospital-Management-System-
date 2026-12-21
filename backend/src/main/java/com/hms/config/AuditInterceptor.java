package com.hms.config;

import com.hms.common.Current;
import com.hms.service.AuditService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Component;
import org.springframework.web.servlet.HandlerInterceptor;
import org.springframework.web.servlet.HandlerMapping;

import java.util.List;
import java.util.Map;

/**
 * Writes an audit row for every successful change (POST/PUT/PATCH/DELETE) and for every
 * read of clinical data (patient records, encounters, lab results).
 */
@Component
@RequiredArgsConstructor
public class AuditInterceptor implements HandlerInterceptor {
    private static final List<String> AUDITED_READS = List.of("/api/patients/", "/api/encounters/", "/api/lab/orders/");
    private final AuditService audit;

    @Override
    public void afterCompletion(HttpServletRequest req, HttpServletResponse res, Object handler, Exception ex) {
        String uri = req.getRequestURI();
        if (!uri.startsWith("/api/") || uri.startsWith("/api/auth/") || uri.startsWith("/api/docs")) return;
        if (res.getStatus() >= 400) return;

        String action = switch (req.getMethod()) {
            case "POST" -> "CREATE";
            case "PUT", "PATCH" -> "UPDATE";
            case "DELETE" -> "DELETE";
            case "GET" -> AUDITED_READS.stream().anyMatch(uri::startsWith) ? "VIEW" : null;
            default -> null;
        };
        if (action == null) return;

        String[] parts = uri.substring(5).split("/");
        String entity = parts.length > 0 ? parts[0] : "unknown";
        if (parts.length > 1 && !parts[1].matches("\\d+")) entity = parts[0] + "/" + parts[1];
        @SuppressWarnings("unchecked")
        Map<String, String> vars = (Map<String, String>) req.getAttribute(HandlerMapping.URI_TEMPLATE_VARIABLES_ATTRIBUTE);
        String id = vars == null ? null : vars.getOrDefault("id", null);

        Current.Principal p = Current.principal();
        audit.record(p == null ? null : p.id(), p == null ? null : p.username(), action, entity, id,
                req.getMethod() + " " + uri, clientIp(req));
    }

    static String clientIp(HttpServletRequest req) {
        String f = req.getHeader("X-Forwarded-For");
        return f != null && !f.isBlank() ? f.split(",")[0].trim() : req.getRemoteAddr();
    }
}
