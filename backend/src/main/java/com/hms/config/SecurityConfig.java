package com.hms.config;

import lombok.RequiredArgsConstructor;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.Customizer;
import org.springframework.security.config.annotation.method.configuration.EnableMethodSecurity;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.crypto.bcrypt.BCryptPasswordEncoder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;
import org.springframework.web.cors.CorsConfiguration;
import org.springframework.web.cors.CorsConfigurationSource;
import org.springframework.web.cors.UrlBasedCorsConfigurationSource;

import java.util.List;

@Configuration
@EnableMethodSecurity
@RequiredArgsConstructor
public class SecurityConfig {
    private final JwtAuthFilter jwtAuthFilter;

    /** Roles that work inside the hospital system. PATIENT is deliberately not one of them. */
    public static final String[] STAFF_ROLES = {"ADMIN", "DOCTOR", "NURSE", "RECEPTIONIST", "LAB_TECHNICIAN", "PHARMACIST", "ACCOUNTANT",
            "AUDIT_ACCOUNTANT", "PATIENT_MANAGER", "IT_ADMIN", "MEDICAL_ADMIN", "ACCOUNTS_ADMIN"};
    /** The Super Administrator and the three section administrators. */
    public static final String[] ADMIN_ROLES = {"ADMIN", "IT_ADMIN", "MEDICAL_ADMIN", "ACCOUNTS_ADMIN"};
    /** Hospital staff, not the administrator: only they use the Staff dashboard's work screens. */
    /** Work pages: hospital staff, plus the administrator, who keeps these pages in the Admin dashboard menu. */
    public static final String[] WORK_ROLES = {"ADMIN", "DOCTOR", "NURSE", "RECEPTIONIST", "LAB_TECHNICIAN", "PHARMACIST", "ACCOUNTANT",
            "AUDIT_ACCOUNTANT", "PATIENT_MANAGER"};

    @Bean
    public PasswordEncoder passwordEncoder() {
        return new BCryptPasswordEncoder(12);
    }

    @Bean
    public SecurityFilterChain filterChain(HttpSecurity http) throws Exception {
        http
                .csrf(c -> c.disable()) // stateless bearer tokens, no cookies
                .cors(Customizer.withDefaults())
                .sessionManagement(s -> s.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
                .headers(h -> h.frameOptions(f -> f.deny()))
                .authorizeHttpRequests(a -> a
                        .requestMatchers(HttpMethod.OPTIONS, "/**").permitAll()
                        .requestMatchers("/api/auth/login", "/api/auth/refresh", "/api/auth/register-patient",
                                "/api/health", "/api/settings/public").permitAll()
                        // "Request a slot" form on the public website (no login)
                        .requestMatchers(HttpMethod.POST, "/api/public/slot-requests").permitAll()
                        // Doctors list on the public home page (names, specialities and clinic times only)
                        .requestMatchers(HttpMethod.GET, "/api/public/doctors").permitAll()
                        // Payment gateway callbacks: PayHere has no login; every notification is checked by its signature
                        .requestMatchers("/api/payments/payhere/notify", "/api/payments/payhere/return",
                                "/api/payments/payhere/cancel", "/api/payments/test/**").permitAll()
                        .requestMatchers("/api/docs/**", "/swagger-ui/**", "/v3/api-docs/**").permitAll()
                        // Shared by every signed-in user (sign out, change password, who am I)
                        .requestMatchers("/api/auth/**").authenticated()
                        // Patient portal: patients only, and the controller limits every query to their own record
                        .requestMatchers("/api/portal/**").hasRole("PATIENT")
                        // Everything else is the hospital system: staff and admin only, never patients
                        // Admin dashboard only
                        .requestMatchers("/api/audit-logs/**").hasRole("ADMIN")
                        // Users and recruitment: the Super Administrator, and section administrators for their own section
                        .requestMatchers("/api/users/**", "/api/roles/**", "/api/sections/**", "/api/recruitment/**").hasAnyRole(ADMIN_ROLES)
                        // Staff dashboard work screens only (not the administrator, not patients)
                        .requestMatchers("/api/appointments/**", "/api/admissions/**", "/api/lab/**", "/api/pharmacy/**",
                                "/api/invoices/**", "/api/payments/**", "/api/encounters/**", "/api/diagnoses/**",
                                "/api/prescriptions/**", "/api/medical-reports/**", "/api/staff-dashboard/**").hasAnyRole(WORK_ROLES)
                        .requestMatchers("/api/**").hasAnyRole(STAFF_ROLES)
                        .anyRequest().permitAll()) // Flutter web app static files
                .exceptionHandling(e -> e.authenticationEntryPoint((req, res, ex) -> {
                    res.setStatus(401);
                    res.setContentType("application/json");
                    res.getWriter().write("{\"status\":401,\"error\":\"Unauthorized\",\"message\":\"Please sign in again\"}");
                }).accessDeniedHandler((req, res, ex) -> {
                    res.setStatus(403);
                    res.setContentType("application/json");
                    res.getWriter().write("{\"status\":403,\"error\":\"Forbidden\",\"message\":\"You do not have access to this\"}");
                }))
                .addFilterBefore(jwtAuthFilter, UsernamePasswordAuthenticationFilter.class);
        return http.build();
    }

    @Bean
    public CorsConfigurationSource corsConfigurationSource() {
        CorsConfiguration c = new CorsConfiguration();
        c.setAllowedOriginPatterns(List.of("*"));
        c.setAllowedMethods(List.of("GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"));
        c.setAllowedHeaders(List.of("*"));
        c.setExposedHeaders(List.of("Content-Disposition"));
        UrlBasedCorsConfigurationSource s = new UrlBasedCorsConfigurationSource();
        s.registerCorsConfiguration("/api/**", c);
        return s;
    }
}
