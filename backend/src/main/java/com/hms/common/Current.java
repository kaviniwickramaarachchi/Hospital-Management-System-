package com.hms.common;

import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;

/** The signed-in user, as put in the security context by JwtAuthFilter. */
public final class Current {
    private Current() {}

    public record Principal(Long id, String username, String fullName, String role) {}

    public static Principal principal() {
        Authentication a = SecurityContextHolder.getContext().getAuthentication();
        if (a != null && a.getPrincipal() instanceof Principal p) return p;
        return null;
    }

    public static String username() {
        Principal p = principal();
        return p == null ? "system" : p.username();
    }

    public static boolean has(String authority) {
        Authentication a = SecurityContextHolder.getContext().getAuthentication();
        return a != null && a.getAuthorities().stream().anyMatch(g -> g.getAuthority().equals(authority));
    }
}
