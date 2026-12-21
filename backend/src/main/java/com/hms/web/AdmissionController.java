package com.hms.web;

import com.hms.common.ApiException;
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

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.List;

/** Inpatient management: admit to a bed, transfer, discharge (bed charges billed on discharge). */
@RestController
@RequestMapping("/api/admissions")
@RequiredArgsConstructor
public class AdmissionController {
    private final AdmissionRepo admissions;
    private final PatientRepo patients;
    private final BedRepo beds;
    private final DoctorService doctorService;
    private final BillingService billing;
    private final SequenceService seq;

    public record AdmitRequest(@NotNull Long patientId, @NotNull Long doctorId, @NotNull Long bedId, @NotBlank String reason) {}
    public record TransferRequest(@NotNull Long bedId) {}
    public record DischargeRequest(@NotBlank String summary) {}

    @GetMapping
    @PreAuthorize("hasAuthority('" + Perms.ADMISSION_READ + "')")
    public List<Admission> list(@RequestParam(required = false) Enums.AdmissionStatus status) {
        return status == null ? admissions.findAllByOrderByAdmittedAtDesc() : admissions.findByStatusOrderByAdmittedAtDesc(status);
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('" + Perms.ADMISSION_READ + "')")
    public Admission get(@PathVariable Long id) {
        return find(id);
    }

    @PostMapping
    @PreAuthorize("hasAuthority('" + Perms.ADMISSION_WRITE + "')")
    @Transactional
    public Admission admit(@Valid @RequestBody AdmitRequest r) {
        Patient p = patients.findById(r.patientId()).orElseThrow(() -> ApiException.notFound("Patient"));
        if (admissions.existsByPatientIdAndStatus(p.getId(), Enums.AdmissionStatus.ADMITTED))
            throw ApiException.conflict(p.getFullName() + " is already admitted");
        Bed bed = freeBed(r.bedId());
        Admission a = new Admission();
        a.setAdmissionNo(seq.next("admission", "ADM-"));
        a.setPatient(p);
        a.setDoctor(doctorService.get(r.doctorId()));
        a.setBed(bed);
        a.setReason(r.reason());
        a.setAdmittedAt(LocalDateTime.now());
        a.setBedSince(a.getAdmittedAt());
        bed.setStatus(Enums.BedStatus.OCCUPIED);
        admissions.save(a);
        billing.openInvoice(p, a.getId());
        return a;
    }

    @PatchMapping("/{id}/transfer")
    @PreAuthorize("hasAuthority('" + Perms.ADMISSION_WRITE + "')")
    @Transactional
    public Admission transfer(@PathVariable Long id, @Valid @RequestBody TransferRequest r) {
        Admission a = active(id);
        if (a.getBed().getId().equals(r.bedId())) throw ApiException.bad("Patient is already in this bed");
        Bed next = freeBed(r.bedId());
        // Bill the stay in the current ward up to now, then move
        chargeStay(a, LocalDateTime.now());
        a.getBed().setStatus(Enums.BedStatus.AVAILABLE);
        next.setStatus(Enums.BedStatus.OCCUPIED);
        a.setBed(next);
        return a;
    }

    @PatchMapping("/{id}/discharge")
    @PreAuthorize("hasAuthority('" + Perms.ADMISSION_WRITE + "')")
    @Transactional
    public Admission discharge(@PathVariable Long id, @Valid @RequestBody DischargeRequest r) {
        Admission a = active(id);
        LocalDateTime now = LocalDateTime.now();
        chargeStay(a, now);
        a.setStatus(Enums.AdmissionStatus.DISCHARGED);
        a.setDischargedAt(now);
        a.setDischargeSummary(r.summary());
        a.getBed().setStatus(Enums.BedStatus.AVAILABLE);
        return a;
    }

    /** Bed charge for the current bed segment: each started day counts, minimum one day. */
    private void chargeStay(Admission a, LocalDateTime until) {
        long hours = Math.max(1, Duration.between(a.getBedSince(), until).toHours());
        int days = (int) Math.max(1, (hours + 23) / 24);
        Ward w = a.getBed().getWard();
        billing.addCharge(a.getPatient(), a.getId(), Enums.ChargeSource.ADMISSION, a.getAdmissionNo(),
                "Bed charges - " + w.getName() + " (" + a.getBed().getBedNo() + ")", days, w.getDailyRate());
        a.setBedSince(until);
    }

    private Bed freeBed(Long bedId) {
        Bed bed = beds.findById(bedId).orElseThrow(() -> ApiException.notFound("Bed"));
        if (bed.getStatus() != Enums.BedStatus.AVAILABLE) throw ApiException.conflict("Bed " + bed.getBedNo() + " is not available");
        return bed;
    }

    private Admission active(Long id) {
        Admission a = find(id);
        if (a.getStatus() != Enums.AdmissionStatus.ADMITTED) throw ApiException.bad("Patient has already been discharged");
        return a;
    }

    private Admission find(Long id) {
        return admissions.findById(id).orElseThrow(() -> ApiException.notFound("Admission"));
    }
}
