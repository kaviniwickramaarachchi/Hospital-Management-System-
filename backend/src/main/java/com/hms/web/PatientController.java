package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.common.Perms;
import com.hms.config.HmsProperties;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.SequenceService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.core.io.PathResource;
import org.springframework.core.io.Resource;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.http.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.multipart.MultipartFile;

import java.io.IOException;
import java.nio.file.*;
import java.time.LocalDate;
import java.util.*;

@RestController
@RequestMapping("/api/patients")
@RequiredArgsConstructor
public class PatientController {
    /** Registering, updating and deleting patients (and their portal logins): administrator and reception only. */
    public static final String PATIENT_DESK = "hasRole('ADMIN') or ((hasRole('RECEPTIONIST') or hasRole('PATIENT_MANAGER')) and hasAuthority('" + Perms.PATIENT_WRITE + "'))";

    private static final Set<String> ALLOWED_TYPES = Set.of("application/pdf", "image/jpeg", "image/png");

    private final PatientRepo patients;
    private final PatientDocumentRepo documents;
    private final AppointmentRepo appointments;
    private final AdmissionRepo admissions;
    private final EncounterRepo encounters;
    private final DiagnosisRepo diagnoses;
    private final PrescriptionRepo prescriptions;
    private final LabOrderRepo labOrders;
    private final MedicalReportRepo reports;
    private final InvoiceRepo invoices;
    private final SequenceService seq;
    private final HmsProperties props;
    private final UserRepo users;
    private final com.hms.service.AuthService authService;
    private final RefreshTokenRepo refreshTokens;
    private final com.hms.service.AuditService audit;
    private final org.springframework.security.crypto.password.PasswordEncoder encoder;

    public record PatientRequest(
            @NotBlank @Size(max = 100) String firstName,
            @NotBlank @Size(max = 100) String lastName,
            @NotNull @PastOrPresent LocalDate dob,
            @NotNull Enums.Gender gender,
            @Size(max = 20) String nic,
            @NotBlank @Pattern(regexp = "^[+0-9 -]{7,20}$", message = "must be a valid phone number") String phone,
            @Email String email,
            String address,
            String bloodGroup,
            String allergies,
            String emergencyContactName,
            String emergencyContactPhone) {}

    @GetMapping
    @PreAuthorize("hasAuthority('" + Perms.PATIENT_READ + "')")
    public Page<Patient> search(@RequestParam(required = false) String q,
                                @RequestParam(defaultValue = "0") int page,
                                @RequestParam(defaultValue = "20") int size) {
        return patients.search(AdminController.blank(q), PageRequest.of(page, Math.min(size, 100), Sort.by(Sort.Direction.DESC, "createdAt")));
    }

    @PostMapping
    @PreAuthorize(PATIENT_DESK)
    @Transactional
    public Patient register(@Valid @RequestBody PatientRequest r) {
        if (r.nic() != null && !r.nic().isBlank() && patients.existsByNic(r.nic().trim()))
            throw ApiException.conflict("A patient with this NIC is already registered");
        Patient p = new Patient();
        p.setMrn(seq.next("patient", "HMS-"));
        apply(p, r);
        return patients.save(p);
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('" + Perms.PATIENT_READ + "')")
    public Patient get(@PathVariable Long id) {
        return find(id);
    }

    @PutMapping("/{id}")
    @PreAuthorize(PATIENT_DESK)
    @Transactional
    public Patient update(@PathVariable Long id, @Valid @RequestBody PatientRequest r) {
        Patient p = find(id);
        apply(p, r);
        return p;
    }

    // ───── Patient portal login ─────
    public record PortalAccountRequest(@NotBlank String username, @NotBlank String password) {}

    /** The patient's portal login, if one exists. */
    @GetMapping("/{id}/portal-account")
    @PreAuthorize("hasAuthority('" + Perms.PATIENT_READ + "')")
    public Map<String, Object> portalAccount(@PathVariable Long id) {
        find(id);
        return users.findByPatientId(id)
                .<Map<String, Object>>map(u -> Map.of("exists", true, "username", u.getUsername(), "active", u.isActive()))
                .orElse(Map.of("exists", false));
    }

    /** Creates a portal login for an existing patient. The patient must change the password at first sign-in. */
    @PostMapping("/{id}/portal-account")
    @PreAuthorize(PATIENT_DESK)
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> createPortalAccount(@PathVariable Long id, @Valid @RequestBody PortalAccountRequest r) {
        Patient p = find(id);
        User u = authService.createPatientLogin(p, r.username(), r.password(), true);
        return Map.of("exists", true, "username", u.getUsername(), "active", u.isActive());
    }

    public record PortalAccountUpdate(String username, String password, Boolean active) {}

    /** Changes the portal login's username, sets a new temporary password, or switches it on or off. */
    @PutMapping("/{id}/portal-account")
    @PreAuthorize(PATIENT_DESK)
    @Transactional
    public Map<String, Object> updatePortalAccount(@PathVariable Long id, @RequestBody PortalAccountUpdate r) {
        find(id);
        User u = users.findByPatientId(id).orElseThrow(() -> ApiException.notFound("Portal login"));
        if (r.username() != null && !r.username().isBlank() && !r.username().trim().equals(u.getUsername())) {
            String name = r.username().trim();
            if (!name.matches("^[A-Za-z0-9._-]{4,40}$")) throw ApiException.bad("Username must be 4 to 40 letters, numbers, dots, dashes or underscores");
            if (users.existsByUsername(name)) throw ApiException.conflict("That username is already taken");
            u.setUsername(name);
        }
        if (r.password() != null && !r.password().isBlank()) {
            com.hms.service.AuthService.checkPasswordStrength(r.password());
            u.setPasswordHash(encoder.encode(r.password()));
            u.setMustChangePassword(true);
            u.setFailedLoginCount(0);
            u.setLockedUntil(null);
        }
        if (r.active() != null) {
            u.setActive(r.active());
            if (r.active()) u.setPendingApproval(false);
        }
        audit.record(Current.principal().id(), Current.username(), "PORTAL_LOGIN_EDIT", "patient", String.valueOf(id), u.getUsername(), null);
        return Map.of("exists", true, "username", u.getUsername(), "active", u.isActive());
    }

    /** Removes the patient's portal login. The patient record and medical history stay. */
    @DeleteMapping("/{id}/portal-account")
    @PreAuthorize(PATIENT_DESK)
    @Transactional
    public Map<String, Object> deletePortalAccount(@PathVariable Long id) {
        find(id);
        users.findByPatientId(id).ifPresent(this::removeLogin);
        return Map.of("exists", false);
    }

    /**
     * Deletes a patient: the record is removed from all patient lists and the portal login is deleted.
     * Medical history, bills and results are kept, as hospitals must keep medical records.
     */
    @DeleteMapping("/{id}")
    @PreAuthorize(PATIENT_DESK)
    @Transactional
    public Map<String, Object> delete(@PathVariable Long id) {
        Patient p = find(id);
        users.findByPatientId(id).ifPresent(this::removeLogin);
        p.setActive(false);
        audit.record(Current.principal().id(), Current.username(), "PATIENT_DELETE", "patient", String.valueOf(id), p.getMrn(), null);
        return Map.of("deleted", true, "mrn", p.getMrn());
    }

    private void removeLogin(User u) {
        refreshTokens.deleteByUserId(u.getId());
        users.delete(u);
        audit.record(Current.principal().id(), Current.username(), "PORTAL_LOGIN_DELETE", "user", String.valueOf(u.getId()), u.getUsername(), null);
    }

    private void apply(Patient p, PatientRequest r) {
        p.setFirstName(r.firstName().trim());
        p.setLastName(r.lastName().trim());
        p.setDob(r.dob());
        p.setGender(r.gender());
        p.setNic(r.nic() == null || r.nic().isBlank() ? null : r.nic().trim().toUpperCase());
        p.setPhone(r.phone().trim());
        p.setEmail(r.email());
        p.setAddress(r.address());
        p.setBloodGroup(r.bloodGroup());
        p.setAllergies(r.allergies());
        p.setEmergencyContactName(r.emergencyContactName());
        p.setEmergencyContactPhone(r.emergencyContactPhone());
    }

    /** Full medical history: visits with diagnoses, prescriptions and lab results, admissions, reports. */
    @GetMapping("/{id}/history")
    @PreAuthorize("hasAuthority('" + Perms.EMR_READ + "') or hasAuthority('" + Perms.PATIENT_READ + "')")
    public Map<String, Object> history(@PathVariable Long id) {
        Patient p = find(id);
        boolean clinical = Current.has(Perms.EMR_READ);
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("patient", p);
        out.put("appointments", appointments.findByPatientIdOrderByStartAtDesc(id));
        out.put("admissions", admissions.findByPatientIdOrderByAdmittedAtDesc(id));
        if (clinical) {
            List<Map<String, Object>> visits = new ArrayList<>();
            for (Encounter e : encounters.findByPatientIdOrderByStartedAtDesc(id)) {
                Map<String, Object> v = new LinkedHashMap<>();
                v.put("encounter", e);
                v.put("diagnoses", diagnoses.findByEncounterIdOrderByIdAsc(e.getId()));
                v.put("prescriptions", prescriptions.findByEncounterIdOrderByIdAsc(e.getId()));
                v.put("labOrders", labOrders.findByEncounterIdOrderByIdAsc(e.getId()));
                visits.add(v);
            }
            out.put("visits", visits);
            out.put("labOrders", labOrders.findByPatientIdOrderByCreatedAtDesc(id));
            out.put("reports", reports.findByPatientIdOrderByCreatedAtDesc(id));
        }
        if (Current.has(Perms.BILLING_READ)) out.put("invoices", invoices.findByPatientIdOrderByCreatedAtDesc(id));
        return out;
    }

    // ───── Documents ─────
    @GetMapping("/{id}/documents")
    @PreAuthorize("hasAuthority('" + Perms.PATIENT_READ + "')")
    public List<PatientDocument> listDocuments(@PathVariable Long id) {
        find(id);
        return documents.findByPatientIdOrderByCreatedAtDesc(id);
    }

    @PostMapping(value = "/{id}/documents", consumes = MediaType.MULTIPART_FORM_DATA_VALUE)
    @PreAuthorize("hasAuthority('" + Perms.PATIENT_WRITE + "') or hasAuthority('" + Perms.VITALS_WRITE + "') or hasAuthority('" + Perms.LAB_PROCESS + "')")
    @Transactional
    public PatientDocument upload(@PathVariable Long id, @RequestParam("file") MultipartFile file,
                                  @RequestParam(defaultValue = "OTHER") String category) throws IOException {
        Patient p = find(id);
        if (file.isEmpty()) throw ApiException.bad("The file is empty");
        String type = file.getContentType() == null ? "" : file.getContentType();
        if (!ALLOWED_TYPES.contains(type)) throw ApiException.bad("Only PDF, JPEG and PNG files are allowed");
        String original = Paths.get(Objects.requireNonNullElse(file.getOriginalFilename(), "document")).getFileName().toString();
        String ext = original.contains(".") ? original.substring(original.lastIndexOf('.')).toLowerCase() : "";
        String stored = UUID.randomUUID() + ext.replaceAll("[^.a-z0-9]", "");
        Path dir = Paths.get(props.uploadDir()).toAbsolutePath().normalize();
        Files.createDirectories(dir);
        Files.copy(file.getInputStream(), dir.resolve(stored), StandardCopyOption.REPLACE_EXISTING);

        PatientDocument d = new PatientDocument();
        d.setPatient(p);
        d.setFileName(original);
        d.setStoredName(stored);
        d.setContentType(type);
        d.setSize(file.getSize());
        d.setCategory(category);
        d.setUploadedBy(Current.username());
        return documents.save(d);
    }

    @GetMapping("/{id}/documents/{docId}")
    @PreAuthorize("hasAuthority('" + Perms.PATIENT_READ + "')")
    public ResponseEntity<Resource> download(@PathVariable Long id, @PathVariable Long docId) {
        PatientDocument d = documents.findById(docId).filter(x -> x.getPatient().getId().equals(id))
                .orElseThrow(() -> ApiException.notFound("Document"));
        Path path = Paths.get(props.uploadDir()).toAbsolutePath().normalize().resolve(d.getStoredName());
        if (!Files.exists(path)) throw ApiException.notFound("File");
        return ResponseEntity.ok()
                .contentType(MediaType.parseMediaType(d.getContentType()))
                .header(HttpHeaders.CONTENT_DISPOSITION, ContentDisposition.attachment().filename(d.getFileName()).build().toString())
                .body(new PathResource(path));
    }

    private Patient find(Long id) {
        return patients.findById(id).orElseThrow(() -> ApiException.notFound("Patient"));
    }
}
