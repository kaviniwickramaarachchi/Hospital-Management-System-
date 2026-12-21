package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.config.HmsProperties;
import com.hms.domain.Enums;
import com.hms.domain.Patient;
import com.hms.domain.User;
import com.hms.repo.PatientRepo;
import com.hms.repo.UserRepo;
import com.hms.service.AuditService;
import com.hms.service.AuthService;
import com.hms.service.PayHereService;
import com.hms.service.SequenceService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.Map;

@RestController
@RequestMapping("/api")
@RequiredArgsConstructor
public class AuthController {
    private final AuthService auth;
    private final UserRepo users;
    private final PatientRepo patients;
    private final SequenceService seq;
    private final AuditService audit;
    private final PayHereService payHere;
    private final HmsProperties props;

    public record LoginRequest(@NotBlank String username, @NotBlank String password) {}
    public record RefreshRequest(String refreshToken) {}
    public record ChangePasswordRequest(@NotBlank String currentPassword, @NotBlank String newPassword) {}
    public record RegisterPatientRequest(
            @NotBlank @Size(max = 100) String firstName,
            @NotBlank @Size(max = 100) String lastName,
            @NotNull @Past LocalDate dob,
            @NotNull Enums.Gender gender,
            @Size(max = 20) String nic,
            @NotBlank @Pattern(regexp = "^[+0-9 -]{7,20}$", message = "must be a valid phone number") String phone,
            @Email String email,
            @NotBlank String username,
            @NotBlank String password) {}

    @PostMapping("/auth/login")
    public Map<String, Object> login(@Valid @RequestBody LoginRequest r, HttpServletRequest req) {
        return auth.login(r.username(), r.password(), ip(req));
    }

    /**
     * Patient sign-up request: creates the patient record and a login that stays switched off until the
     * reception desk (or an administrator) approves it on the Login requests page.
     */
    @PostMapping("/auth/register-patient")
    @Transactional
    public Map<String, Object> registerPatient(@Valid @RequestBody RegisterPatientRequest r, HttpServletRequest req) {
        if (!props.patientSelfRegistration())
            throw ApiException.bad("Online registration is closed. Please register at the hospital front desk.");
        String nic = r.nic() == null || r.nic().isBlank() ? null : r.nic().trim().toUpperCase();
        if (nic != null && patients.existsByNic(nic))
            throw ApiException.conflict("You are already registered with us. Please ask the front desk to create your portal login.");
        Patient p = new Patient();
        p.setMrn(seq.next("patient", "HMS-"));
        p.setFirstName(r.firstName().trim());
        p.setLastName(r.lastName().trim());
        p.setDob(r.dob());
        p.setGender(r.gender());
        p.setNic(nic);
        p.setPhone(r.phone().trim());
        p.setEmail(r.email() == null || r.email().isBlank() ? null : r.email().trim());
        p.setActive(false); // hidden from patient lists until approved
        patients.save(p);
        User u = auth.createPatientLogin(p, r.username(), r.password(), false);
        u.setActive(false);
        u.setPendingApproval(true);
        audit.record(u.getId(), u.getUsername(), "LOGIN_REQUEST", "patient", String.valueOf(p.getId()), p.getMrn(), ip(req));
        return Map.of("pending", true, "username", u.getUsername(),
                "message", "Thank you. Your login request has been sent to our reception desk. You can sign in once it is approved.");
    }

    @PostMapping("/auth/refresh")
    public Map<String, Object> refresh(@RequestBody RefreshRequest r) {
        return auth.refresh(r.refreshToken());
    }

    @PostMapping("/auth/logout")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void logout(@RequestBody(required = false) RefreshRequest r, HttpServletRequest req) {
        var p = Current.principal();
        if (p != null) auth.logout(p.id(), p.username(), r == null ? null : r.refreshToken(), ip(req));
    }

    @PostMapping("/auth/change-password")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    public void changePassword(@Valid @RequestBody ChangePasswordRequest r) {
        auth.changePassword(Current.principal().id(), r.currentPassword(), r.newPassword());
    }

    @GetMapping("/auth/me")
    public Map<String, Object> me() {
        return auth.userInfo(users.findById(Current.principal().id()).orElseThrow(() -> ApiException.notFound("User")));
    }

    @GetMapping("/health")
    public Map<String, Object> health() {
        return Map.of("status", "UP", "time", LocalDateTime.now().toString());
    }

    @GetMapping("/settings/public")
    public Map<String, Object> settings() {
        var h = props.hospital();
        return Map.of("hospitalName", h.name(), "address", h.address(), "phone", h.phone() == null ? "" : h.phone().trim(),
                "currency", h.currency(), "patientRegistration", props.patientSelfRegistration(),
                "onlinePayments", payHere.enabled(), "paymentSandbox", payHere.sandbox(), "paymentMode", payHere.mode());
    }

    private static String ip(HttpServletRequest req) {
        String f = req.getHeader("X-Forwarded-For");
        return f != null && !f.isBlank() ? f.split(",")[0].trim() : req.getRemoteAddr();
    }
}
