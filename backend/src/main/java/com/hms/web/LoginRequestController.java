package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.domain.Enums;
import com.hms.domain.Patient;
import com.hms.domain.User;
import com.hms.repo.PatientRepo;
import com.hms.repo.RefreshTokenRepo;
import com.hms.repo.UserRepo;
import com.hms.service.AuditService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.util.*;

/**
 * Patient login requests from the "Create an account" form on the login page.
 * Reception (and the administrator) approve or reject them; only the administrator edits or deletes them.
 */
@RestController
@RequestMapping("/api/patient-requests")
@PreAuthorize("hasAnyRole('ADMIN','RECEPTIONIST','PATIENT_MANAGER')")
@RequiredArgsConstructor
public class LoginRequestController {
    private final UserRepo users;
    private final PatientRepo patients;
    private final RefreshTokenRepo refreshTokens;
    private final AuditService audit;

    public record RequestUpdate(
            @NotBlank @Size(max = 100) String firstName,
            @NotBlank @Size(max = 100) String lastName,
            @NotNull @Past LocalDate dob,
            @NotNull Enums.Gender gender,
            @Size(max = 20) String nic,
            @NotBlank @Pattern(regexp = "^[+0-9 -]{7,20}$", message = "must be a valid phone number") String phone,
            @Email String email,
            @NotBlank @Pattern(regexp = "^[A-Za-z0-9._-]{4,40}$", message = "4 to 40 letters, numbers, dots, dashes or underscores") String username) {}

    @GetMapping
    public List<Map<String, Object>> pending() {
        return users.findAll().stream().filter(User::isPendingApproval).filter(u -> u.getPatient() != null)
                .sorted(Comparator.comparing(User::getCreatedAt))
                .map(this::view).toList();
    }

    @GetMapping("/count")
    public Map<String, Object> count() {
        return Map.of("pending", users.findAll().stream().filter(User::isPendingApproval).count());
    }

    /** Accept: the login starts working and the patient appears in the patient list. */
    @PostMapping("/{id}/approve")
    @Transactional
    public Map<String, Object> approve(@PathVariable Long id) {
        User u = find(id);
        u.setPendingApproval(false);
        u.setActive(true);
        u.getPatient().setActive(true);
        audit.record(Current.principal().id(), Current.username(), "LOGIN_APPROVED", "user", String.valueOf(id), u.getUsername(), null);
        return view(u);
    }

    /** Reject: removes the request and the new patient record made with it. */
    @PostMapping("/{id}/reject")
    @Transactional
    public Map<String, Object> reject(@PathVariable Long id) {
        User u = find(id);
        remove(u, "LOGIN_REJECTED");
        return Map.of("removed", true);
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasAnyRole('ADMIN','PATIENT_MANAGER')")
    @Transactional
    public Map<String, Object> update(@PathVariable Long id, @Valid @RequestBody RequestUpdate r) {
        User u = find(id);
        String name = r.username().trim();
        if (!name.equals(u.getUsername()) && users.existsByUsername(name)) throw ApiException.conflict("That username is already taken");
        String nic = r.nic() == null || r.nic().isBlank() ? null : r.nic().trim().toUpperCase();
        Patient p = u.getPatient();
        if (nic != null && !nic.equals(p.getNic()) && patients.existsByNic(nic)) throw ApiException.conflict("A patient with this NIC is already registered");
        u.setUsername(name);
        p.setFirstName(r.firstName().trim());
        p.setLastName(r.lastName().trim());
        p.setDob(r.dob());
        p.setGender(r.gender());
        p.setNic(nic);
        p.setPhone(r.phone().trim());
        p.setEmail(r.email() == null || r.email().isBlank() ? null : r.email().trim());
        u.setFullName(p.getFullName());
        audit.record(Current.principal().id(), Current.username(), "LOGIN_REQ_EDIT", "user", String.valueOf(id), name, null);
        return view(u);
    }

    @DeleteMapping("/{id}")
    @PreAuthorize("hasAnyRole('ADMIN','PATIENT_MANAGER')")
    @Transactional
    public Map<String, Object> delete(@PathVariable Long id) {
        remove(find(id), "LOGIN_REQ_DELETE");
        return Map.of("removed", true);
    }

    private void remove(User u, String action) {
        Patient p = u.getPatient();
        refreshTokens.deleteByUserId(u.getId());
        users.delete(u);
        users.flush();
        // The record was made by the sign-up form and was never used, so it is removed too
        if (p != null && !p.isActive()) patients.delete(p);
        audit.record(Current.principal().id(), Current.username(), action, "user", String.valueOf(u.getId()), u.getUsername(), null);
    }

    private User find(Long id) {
        return users.findById(id).filter(User::isPendingApproval).filter(u -> u.getPatient() != null)
                .orElseThrow(() -> ApiException.notFound("Login request"));
    }

    private Map<String, Object> view(User u) {
        Patient p = u.getPatient();
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", u.getId());
        m.put("username", u.getUsername());
        m.put("requestedAt", u.getCreatedAt());
        m.put("pending", u.isPendingApproval());
        m.put("patientId", p.getId());
        m.put("mrn", p.getMrn());
        m.put("firstName", p.getFirstName());
        m.put("lastName", p.getLastName());
        m.put("dob", p.getDob());
        m.put("gender", p.getGender().name());
        m.put("nic", p.getNic());
        m.put("phone", p.getPhone());
        m.put("email", p.getEmail());
        return m;
    }
}
