package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.common.Perms;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.BillingService;
import com.hms.service.DoctorService;
import com.hms.service.SequenceService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.*;

/** Electronic medical records: encounters, vitals, diagnoses, prescriptions, treatment notes, medical reports. */
@RestController
@RequestMapping("/api")
@RequiredArgsConstructor
public class EmrController {
    private final EncounterRepo encounters;
    private final DiagnosisRepo diagnoses;
    private final PrescriptionRepo prescriptions;
    private final MedicineRepo medicines;
    private final MedicalReportRepo reports;
    private final AppointmentRepo appointments;
    private final AdmissionRepo admissions;
    private final PatientRepo patients;
    private final LabOrderRepo labOrders;
    private final DoctorService doctorService;
    private final BillingService billing;
    private final InvoiceRepo invoices;
    private final SequenceService seq;

    public record StartEncounterRequest(Long appointmentId, Long patientId, Long admissionId, Long doctorId,
                                        Enums.EncounterType type, String chiefComplaint) {}
    public record EncounterUpdate(String chiefComplaint, String bloodPressure, Integer pulse, BigDecimal temperature,
                                  BigDecimal weight, Integer spo2, String notes, String treatmentPlan) {}
    public record VitalsRequest(String bloodPressure, @Min(20) @Max(250) Integer pulse, @DecimalMin("30") @DecimalMax("45") BigDecimal temperature,
                                @DecimalMin("0") BigDecimal weight, @Min(50) @Max(100) Integer spo2) {}
    public record DiagnosisRequest(String icd10Code, @NotBlank String description, boolean primary) {}
    public record PrescriptionItemRequest(@NotNull Long medicineId, @NotBlank String dose, @NotBlank String frequency,
                                          @Min(1) int durationDays, @Min(1) int quantity, String instructions) {}
    public record PrescriptionRequest(@NotEmpty List<@Valid PrescriptionItemRequest> items) {}
    public record ReportRequest(@NotNull Long patientId, Long encounterId, @NotBlank String type, @NotBlank String title, @NotBlank String content) {}

    @GetMapping("/encounters")
    @PreAuthorize("hasAuthority('" + Perms.EMR_READ + "')")
    public List<Encounter> list(@RequestParam(defaultValue = "false") boolean mine,
                                @RequestParam(required = false) Enums.EncounterStatus status,
                                @RequestParam(defaultValue = "30") int days) {
        Long doctorId = mine ? doctorService.current().map(Doctor::getId).orElse(-1L) : null;
        return encounters.search(doctorId, status, LocalDateTime.now().minusDays(days));
    }

    /** Starts a consultation. From an appointment it also moves the appointment to IN_CONSULTATION and bills the fee. */
    @PostMapping("/encounters")
    @PreAuthorize("hasAuthority('" + Perms.EMR_WRITE + "')")
    @Transactional
    public Encounter start(@RequestBody StartEncounterRequest r) {
        Encounter e = new Encounter();
        e.setStartedAt(LocalDateTime.now());
        e.setChiefComplaint(r.chiefComplaint());
        if (r.appointmentId() != null) {
            Appointment a = appointments.findById(r.appointmentId()).orElseThrow(() -> ApiException.notFound("Appointment"));
            var existing = encounters.findByAppointmentId(a.getId());
            if (existing.isPresent()) return existing.get();
            if (a.getStatus() == Enums.AppointmentStatus.CANCELLED || a.getStatus() == Enums.AppointmentStatus.NO_SHOW)
                throw ApiException.bad("This appointment was " + a.getStatus().name().toLowerCase());
            e.setAppointment(a);
            e.setPatient(a.getPatient());
            e.setDoctor(a.getDoctor());
            e.setType(Enums.EncounterType.OPD);
            if (e.getChiefComplaint() == null) e.setChiefComplaint(a.getReason());
            a.setStatus(Enums.AppointmentStatus.IN_CONSULTATION);
            encounters.save(e);
            // A fee paid or billed in advance (online booking) must not be charged twice
            if (!invoices.existsByItemsSourceRef("APT-" + a.getId()))
                billing.addCharge(a.getPatient(), null, Enums.ChargeSource.CONSULTATION, "ENC-" + e.getId(),
                        "Consultation - " + a.getDoctor().getName(), 1, a.getDoctor().getConsultationFee());
            return e;
        }
        if (r.patientId() == null) throw ApiException.bad("Choose an appointment or a patient");
        Patient p = patients.findById(r.patientId()).orElseThrow(() -> ApiException.notFound("Patient"));
        Doctor d = r.doctorId() != null ? doctorService.get(r.doctorId())
                : doctorService.current().orElseThrow(() -> ApiException.bad("Choose the doctor for this visit"));
        e.setPatient(p);
        e.setDoctor(d);
        if (r.admissionId() != null) {
            Admission adm = admissions.findById(r.admissionId()).orElseThrow(() -> ApiException.notFound("Admission"));
            e.setAdmission(adm);
            e.setType(Enums.EncounterType.IPD);
        } else {
            e.setType(r.type() == null ? Enums.EncounterType.OPD : r.type());
        }
        encounters.save(e);
        if (e.getType() != Enums.EncounterType.IPD) {
            billing.addCharge(p, null, Enums.ChargeSource.CONSULTATION, "ENC-" + e.getId(),
                    (e.getType() == Enums.EncounterType.EMERGENCY ? "Emergency consultation - " : "Consultation - ") + d.getName(),
                    1, d.getConsultationFee());
        }
        return e;
    }

    @GetMapping("/encounters/{id}")
    @PreAuthorize("hasAuthority('" + Perms.EMR_READ + "')")
    public Map<String, Object> get(@PathVariable Long id) {
        Encounter e = find(id);
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("encounter", e);
        m.put("diagnoses", diagnoses.findByEncounterIdOrderByIdAsc(id));
        m.put("prescriptions", prescriptions.findByEncounterIdOrderByIdAsc(id));
        m.put("labOrders", labOrders.findByEncounterIdOrderByIdAsc(id));
        m.put("reports", reports.findByEncounterIdOrderByIdAsc(id));
        return m;
    }

    @PutMapping("/encounters/{id}")
    @PreAuthorize("hasAuthority('" + Perms.EMR_WRITE + "')")
    @Transactional
    public Encounter update(@PathVariable Long id, @RequestBody EncounterUpdate r) {
        Encounter e = editable(id);
        e.setChiefComplaint(r.chiefComplaint());
        e.setBloodPressure(r.bloodPressure());
        e.setPulse(r.pulse());
        e.setTemperature(r.temperature());
        e.setWeight(r.weight());
        e.setSpo2(r.spo2());
        e.setNotes(r.notes());
        e.setTreatmentPlan(r.treatmentPlan());
        return e;
    }

    /** Nurses record vitals without full EMR write access. */
    @PatchMapping("/encounters/{id}/vitals")
    @PreAuthorize("hasAuthority('" + Perms.VITALS_WRITE + "') or hasAuthority('" + Perms.EMR_WRITE + "')")
    @Transactional
    public Encounter vitals(@PathVariable Long id, @Valid @RequestBody VitalsRequest r) {
        Encounter e = find(id);
        if (e.getStatus() == Enums.EncounterStatus.CLOSED) throw ApiException.bad("This visit is closed");
        e.setBloodPressure(r.bloodPressure());
        e.setPulse(r.pulse());
        e.setTemperature(r.temperature());
        e.setWeight(r.weight());
        e.setSpo2(r.spo2());
        return e;
    }

    @PostMapping("/encounters/{id}/close")
    @PreAuthorize("hasAuthority('" + Perms.EMR_WRITE + "')")
    @Transactional
    public Encounter close(@PathVariable Long id) {
        Encounter e = editable(id);
        if (diagnoses.findByEncounterIdOrderByIdAsc(id).isEmpty()) throw ApiException.bad("Add at least one diagnosis before closing the visit");
        e.setStatus(Enums.EncounterStatus.CLOSED);
        e.setClosedAt(LocalDateTime.now());
        if (e.getAppointment() != null) e.getAppointment().setStatus(Enums.AppointmentStatus.COMPLETED);
        return e;
    }

    @PostMapping("/encounters/{id}/diagnoses")
    @PreAuthorize("hasAuthority('" + Perms.EMR_WRITE + "')")
    @Transactional
    public Diagnosis addDiagnosis(@PathVariable Long id, @Valid @RequestBody DiagnosisRequest r) {
        Encounter e = editable(id);
        Diagnosis d = new Diagnosis();
        d.setEncounter(e);
        d.setIcd10Code(r.icd10Code() == null ? null : r.icd10Code().trim().toUpperCase());
        d.setDescription(r.description());
        d.setPrimary(r.primary());
        return diagnoses.save(d);
    }

    @DeleteMapping("/diagnoses/{id}")
    @PreAuthorize("hasAuthority('" + Perms.EMR_WRITE + "')")
    @Transactional
    public void deleteDiagnosis(@PathVariable Long id) {
        Diagnosis d = diagnoses.findById(id).orElseThrow(() -> ApiException.notFound("Diagnosis"));
        editable(d.getEncounter().getId());
        diagnoses.delete(d);
    }

    @PostMapping("/encounters/{id}/prescriptions")
    @PreAuthorize("hasAuthority('" + Perms.EMR_WRITE + "')")
    @Transactional
    public Prescription prescribe(@PathVariable Long id, @Valid @RequestBody PrescriptionRequest r) {
        Encounter e = editable(id);
        Prescription p = new Prescription();
        p.setPrescriptionNo(seq.next("prescription", "RX-"));
        p.setEncounter(e);
        p.setPatient(e.getPatient());
        p.setDoctor(e.getDoctor());
        for (PrescriptionItemRequest i : r.items()) {
            PrescriptionItem it = new PrescriptionItem();
            it.setPrescription(p);
            it.setMedicine(medicines.findById(i.medicineId()).orElseThrow(() -> ApiException.notFound("Medicine")));
            it.setDose(i.dose());
            it.setFrequency(i.frequency());
            it.setDurationDays(i.durationDays());
            it.setQuantity(i.quantity());
            it.setInstructions(i.instructions());
            p.getItems().add(it);
        }
        return prescriptions.save(p);
    }

    @PostMapping("/prescriptions/{id}/cancel")
    @PreAuthorize("hasAuthority('" + Perms.EMR_WRITE + "')")
    @Transactional
    public Prescription cancelPrescription(@PathVariable Long id) {
        Prescription p = prescriptions.findById(id).orElseThrow(() -> ApiException.notFound("Prescription"));
        if (p.getStatus() != Enums.PrescriptionStatus.PENDING) throw ApiException.bad("Only prescriptions not yet dispensed can be cancelled");
        p.setStatus(Enums.PrescriptionStatus.CANCELLED);
        return p;
    }

    // ───── Medical reports (discharge summaries, certificates, referral letters) ─────
    @GetMapping("/patients/{patientId}/reports")
    @PreAuthorize("hasAuthority('" + Perms.EMR_READ + "')")
    public List<MedicalReport> listReports(@PathVariable Long patientId) {
        return reports.findByPatientIdOrderByCreatedAtDesc(patientId);
    }

    @PostMapping("/medical-reports")
    @PreAuthorize("hasAuthority('" + Perms.EMR_WRITE + "')")
    public MedicalReport createReport(@Valid @RequestBody ReportRequest r) {
        MedicalReport m = new MedicalReport();
        m.setPatient(patients.findById(r.patientId()).orElseThrow(() -> ApiException.notFound("Patient")));
        m.setEncounterId(r.encounterId());
        m.setType(r.type());
        m.setTitle(r.title());
        m.setContent(r.content());
        m.setCreatedBy(Current.username());
        return reports.save(m);
    }

    private Encounter find(Long id) {
        return encounters.findById(id).orElseThrow(() -> ApiException.notFound("Visit"));
    }

    /** Open visit that the signed-in doctor owns (admins may edit any). */
    private Encounter editable(Long id) {
        Encounter e = find(id);
        if (e.getStatus() == Enums.EncounterStatus.CLOSED) throw ApiException.bad("This visit is closed");
        if (!"ADMIN".equals(Current.principal().role())) {
            Long me = doctorService.current().map(Doctor::getId).orElse(null);
            if (me != null && !me.equals(e.getDoctor().getId()))
                throw new ApiException(org.springframework.http.HttpStatus.FORBIDDEN, "Only the treating doctor can change this visit");
        }
        return e;
    }
}
