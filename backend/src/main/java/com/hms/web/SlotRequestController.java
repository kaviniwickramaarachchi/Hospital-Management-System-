package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.domain.SlotRequest;
import com.hms.repo.SlotRequestRepo;
import com.hms.service.AuditService;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;

/**
 * "Request a slot" from the public website. Anyone can send one (no login); the reception desk
 * accepts, rejects or edits it, and only the administrator (or patient manager) deletes it.
 */
@RestController
@RequiredArgsConstructor
public class SlotRequestController {
    private final SlotRequestRepo repo;
    private final AuditService audit;

    public record SlotForm(
            @NotBlank @Size(max = 120) String fullName,
            @Email @Size(max = 120) String email,
            @NotBlank @Pattern(regexp = "^[+0-9 -]{7,20}$", message = "must be a valid phone number") String phone,
            @Size(max = 80) String service,
            @FutureOrPresent LocalDate preferredDate,
            @Size(max = 1000) String message) {}

    /** Editing keeps the original date even if it has passed (the date is only restricted on a new request). */
    public record SlotEdit(
            @NotBlank @Size(max = 120) String fullName,
            @Email @Size(max = 120) String email,
            @NotBlank @Pattern(regexp = "^[+0-9 -]{7,20}$", message = "must be a valid phone number") String phone,
            @Size(max = 80) String service,
            LocalDate preferredDate,
            @Size(max = 1000) String message) {}

    public record Decision(@Size(max = 500) String note) {}

    /** Public: send a request. At most 5 from one address per hour, to keep out junk. */
    @PostMapping("/api/public/slot-requests")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> submit(@Valid @RequestBody SlotForm f, HttpServletRequest http) {
        String ip = http.getRemoteAddr();
        if (repo.countByIpAndCreatedAtAfter(ip, LocalDateTime.now().minusHours(1)) >= 5) {
            throw new ApiException(HttpStatus.TOO_MANY_REQUESTS, "You have sent several requests already. Please call us instead.");
        }
        SlotRequest r = new SlotRequest();
        apply(r, f);
        r.setIp(ip);
        repo.save(r);
        audit.record(null, null, "SLOT_REQUEST", "slot_request", String.valueOf(r.getId()), r.getFullName(), ip);
        return Map.of("id", r.getId(),
                "message", "Thank you. Your request has reached our reception desk. We will call you to confirm a time.");
    }

    @GetMapping("/api/slot-requests")
    @PreAuthorize("hasAnyRole('ADMIN','RECEPTIONIST','PATIENT_MANAGER')")
    public List<SlotRequest> list(@RequestParam(defaultValue = "NEW") String status) {
        return SlotRequest.NEW.equals(status) ? repo.findByStatusOrderByCreatedAtAsc(SlotRequest.NEW)
                : repo.findTop100ByStatusNotOrderByUpdatedAtDesc(SlotRequest.NEW);
    }

    @GetMapping("/api/slot-requests/count")
    @PreAuthorize("hasAnyRole('ADMIN','RECEPTIONIST','PATIENT_MANAGER')")
    public Map<String, Object> count() {
        return Map.of("pending", repo.countByStatus(SlotRequest.NEW));
    }

    @PostMapping("/api/slot-requests/{id}/accept")
    @PreAuthorize("hasAnyRole('ADMIN','RECEPTIONIST','PATIENT_MANAGER')")
    @Transactional
    public SlotRequest accept(@PathVariable Long id, @Valid @RequestBody(required = false) Decision d) {
        return decide(id, SlotRequest.ACCEPTED, d, "SLOT_ACCEPTED");
    }

    @PostMapping("/api/slot-requests/{id}/reject")
    @PreAuthorize("hasAnyRole('ADMIN','RECEPTIONIST','PATIENT_MANAGER')")
    @Transactional
    public SlotRequest reject(@PathVariable Long id, @Valid @RequestBody(required = false) Decision d) {
        return decide(id, SlotRequest.REJECTED, d, "SLOT_REJECTED");
    }

    /** Reception, the patient manager and the administrator can correct the details of a request. */
    @PutMapping("/api/slot-requests/{id}")
    @PreAuthorize("hasAnyRole('ADMIN','RECEPTIONIST','PATIENT_MANAGER')")
    @Transactional
    public SlotRequest update(@PathVariable Long id, @Valid @RequestBody SlotEdit f) {
        SlotRequest r = find(id);
        apply(r, new SlotForm(f.fullName(), f.email(), f.phone(), f.service(), f.preferredDate(), f.message()));
        audit.record(Current.principal().id(), Current.username(), "SLOT_EDIT", "slot_request", String.valueOf(id), r.getFullName(), null);
        return repo.save(r);
    }

    /** Administrator only. */
    @DeleteMapping("/api/slot-requests/{id}")
    @PreAuthorize("hasAnyRole('ADMIN','PATIENT_MANAGER')")
    @Transactional
    public void delete(@PathVariable Long id) {
        SlotRequest r = find(id);
        repo.delete(r);
        audit.record(Current.principal().id(), Current.username(), "SLOT_DELETE", "slot_request", String.valueOf(id), r.getFullName(), null);
    }

    private SlotRequest decide(Long id, String status, Decision d, String action) {
        SlotRequest r = find(id);
        if (!SlotRequest.NEW.equals(r.getStatus())) throw ApiException.bad("This request was already handled");
        r.setStatus(status);
        if (d != null && d.note() != null && !d.note().isBlank()) r.setStaffNote(d.note().trim());
        r.setHandledBy(Current.username());
        r.setHandledAt(LocalDateTime.now());
        audit.record(Current.principal().id(), Current.username(), action, "slot_request", String.valueOf(id), r.getFullName(), null);
        return repo.save(r);
    }

    private SlotRequest find(Long id) {
        return repo.findById(id).orElseThrow(() -> ApiException.notFound("Request"));
    }

    private static void apply(SlotRequest r, SlotForm f) {
        r.setFullName(f.fullName().trim());
        r.setEmail(f.email() == null || f.email().isBlank() ? null : f.email().trim());
        r.setPhone(f.phone().trim());
        r.setService(f.service() == null || f.service().isBlank() ? null : f.service().trim());
        r.setPreferredDate(f.preferredDate());
        r.setMessage(f.message() == null || f.message().isBlank() ? null : f.message().trim());
    }
}