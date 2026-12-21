package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.common.Perms;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.*;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.http.*;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.LocalDateTime;
import java.util.List;

import static com.hms.domain.Enums.LabItemStatus.*;

/** Test requests → sample collection → result entry → verification → report. */
@RestController
@RequestMapping("/api/lab")
@RequiredArgsConstructor
public class LabController {
    private final LabTestRepo tests;
    private final LabOrderRepo orders;
    private final LabOrderItemRepo items;
    private final PatientRepo patients;
    private final EncounterRepo encounters;
    private final DoctorService doctorService;
    private final BillingService billing;
    private final SequenceService seq;
    private final PdfService pdf;
    private final LabResults labResults;

    public record TestRequest(@NotBlank String code, @NotBlank String name, @NotBlank String sampleType, String unit,
                              String referenceRange, @NotNull @DecimalMin("0") BigDecimal price, Boolean active) {}
    public record OrderRequest(@NotNull Long patientId, Long encounterId, @NotEmpty List<Long> testIds,
                               Enums.LabPriority priority, String notes) {}
    /** values: one result per report parameter (by name). value: a single result for tests with one line. flag: null = work it out. */
    public record ResultRequest(String value, Enums.ResultFlag flag, String remarks, java.util.Map<String, String> values) {}

    // ───── Test catalogue ─────
    @GetMapping("/tests")
    public List<LabTest> listTests(@RequestParam(defaultValue = "false") boolean includeInactive) {
        return includeInactive ? tests.findAllByOrderByNameAsc() : tests.findByActiveTrueOrderByNameAsc();
    }

    @PostMapping("/tests")
    @PreAuthorize("hasAuthority('" + Perms.LAB_MANAGE + "')")
    public LabTest createTest(@Valid @RequestBody TestRequest r) {
        LabTest t = new LabTest();
        applyTest(t, r);
        return tests.save(t);
    }

    @PutMapping("/tests/{id}")
    @PreAuthorize("hasAuthority('" + Perms.LAB_MANAGE + "')")
    @Transactional
    public LabTest updateTest(@PathVariable Long id, @Valid @RequestBody TestRequest r) {
        LabTest t = tests.findById(id).orElseThrow(() -> ApiException.notFound("Test"));
        applyTest(t, r);
        return t;
    }

    private void applyTest(LabTest t, TestRequest r) {
        t.setCode(r.code().trim().toUpperCase());
        t.setName(r.name());
        t.setSampleType(r.sampleType());
        boolean rangeChanged = !java.util.Objects.equals(nz(t.getUnit()), nz(r.unit()))
                || !java.util.Objects.equals(nz(t.getReferenceRange()), nz(r.referenceRange()));
        t.setUnit(r.unit());
        t.setReferenceRange(r.referenceRange());
        // A one-line test whose range was edited here: the report uses the new range from now on
        if (rangeChanged && (t.getParameters() == null || labResults.definition(t).params().size() == 1)) {
            t.setParameters(null);
            t.setParameters(LabResults.toJson(labResults.definition(t)));
        }
        t.setPrice(r.price());
        if (r.active() != null) t.setActive(r.active());
    }

    // ───── Orders ─────
    @GetMapping("/orders")
    @PreAuthorize("hasAuthority('" + Perms.LAB_READ + "')")
    public List<LabOrder> worklist(@RequestParam(required = false) Enums.LabOrderStatus status,
                                   @RequestParam(defaultValue = "30") int days) {
        return orders.worklist(status, LocalDateTime.now().minusDays(days));
    }

    @GetMapping("/orders/{id}")
    @PreAuthorize("hasAuthority('" + Perms.LAB_READ + "')")
    public LabOrder get(@PathVariable Long id) {
        return find(id);
    }

    /** Test request from a doctor (or front desk for walk-in lab patients). Each test is billed. */
    @PostMapping("/orders")
    @PreAuthorize("hasAuthority('" + Perms.LAB_ORDER + "')")
    @Transactional
    public LabOrder order(@Valid @RequestBody OrderRequest r) {
        LabOrder o = new LabOrder();
        o.setOrderNo(seq.next("laborder", "LAB-"));
        o.setPatient(patients.findById(r.patientId()).orElseThrow(() -> ApiException.notFound("Patient")));
        Long admissionId = null;
        if (r.encounterId() != null) {
            Encounter e = encounters.findById(r.encounterId()).orElseThrow(() -> ApiException.notFound("Visit"));
            if (!e.getPatient().getId().equals(r.patientId())) throw ApiException.bad("Visit belongs to another patient");
            o.setEncounterId(e.getId());
            o.setDoctor(e.getDoctor());
            if (e.getAdmission() != null) admissionId = e.getAdmission().getId();
        } else {
            doctorService.current().ifPresent(o::setDoctor);
        }
        o.setOrderedBy(Current.username());
        o.setPriority(r.priority() == null ? Enums.LabPriority.ROUTINE : r.priority());
        o.setNotes(r.notes());
        for (Long testId : r.testIds().stream().distinct().toList()) {
            LabTest t = tests.findById(testId).filter(LabTest::isActive).orElseThrow(() -> ApiException.notFound("Lab test"));
            LabOrderItem i = new LabOrderItem();
            i.setOrder(o);
            i.setTest(t);
            o.getItems().add(i);
        }
        orders.save(o);
        for (LabOrderItem i : o.getItems()) {
            billing.addCharge(o.getPatient(), admissionId, Enums.ChargeSource.LAB, o.getOrderNo(),
                    "Lab: " + i.getTest().getName(), 1, i.getTest().getPrice());
        }
        return o;
    }

    @PatchMapping("/items/{itemId}/collect")
    @PreAuthorize("hasAuthority('" + Perms.LAB_PROCESS + "')")
    @Transactional
    public LabOrder collect(@PathVariable Long itemId) {
        LabOrderItem i = item(itemId);
        if (i.getStatus() != REQUESTED) throw ApiException.bad("Sample already collected");
        i.setStatus(SAMPLE_COLLECTED);
        i.setSampleId(i.getOrder().getOrderNo() + "-" + i.getId());
        i.setCollectedAt(LocalDateTime.now());
        i.setCollectedBy(Current.username());
        return refresh(i.getOrder());
    }

    @PostMapping("/items/{itemId}/result")
    @PreAuthorize("hasAuthority('" + Perms.LAB_PROCESS + "')")
    @Transactional
    public LabOrder result(@PathVariable Long itemId, @Valid @RequestBody ResultRequest r) {
        LabOrderItem i = item(itemId);
        if (i.getStatus() != SAMPLE_COLLECTED && i.getStatus() != RESULTED)
            throw ApiException.bad(i.getStatus() == REQUESTED ? "Collect the sample first" : "Verified results cannot be changed");
        java.util.Map<String, String> values = new java.util.LinkedHashMap<>();
        if (r.values() != null) values.putAll(r.values());
        if (values.isEmpty() && r.value() != null)
            values.put(labResults.definition(i.getTest()).params().get(0).name(), r.value());
        labResults.apply(i, values, r.flag(), i.getOrder().getPatient().getGender());
        i.setRemarks(r.remarks());
        i.setResultedBy(Current.username());
        i.setResultedAt(LocalDateTime.now());
        i.setStatus(RESULTED);
        return refresh(i.getOrder());
    }

    @PatchMapping("/items/{itemId}/verify")
    @PreAuthorize("hasAuthority('" + Perms.LAB_PROCESS + "')")
    @Transactional
    public LabOrder verify(@PathVariable Long itemId) {
        LabOrderItem i = item(itemId);
        if (i.getStatus() != RESULTED) throw ApiException.bad("Enter a result before verifying");
        i.setStatus(VERIFIED);
        i.setVerifiedBy(Current.username());
        i.setVerifiedAt(LocalDateTime.now());
        return refresh(i.getOrder());
    }

    @PostMapping("/orders/{id}/cancel")
    @PreAuthorize("hasAuthority('" + Perms.LAB_ORDER + "') or hasAuthority('" + Perms.LAB_PROCESS + "')")
    @Transactional
    public LabOrder cancel(@PathVariable Long id) {
        LabOrder o = find(id);
        if (o.getItems().stream().anyMatch(i -> i.getStatus() != REQUESTED)) throw ApiException.bad("Samples already collected; the order cannot be cancelled");
        o.getItems().forEach(i -> i.setStatus(CANCELLED));
        o.setStatus(Enums.LabOrderStatus.CANCELLED);
        return o;
    }

    @GetMapping("/orders/{id}/report.pdf")
    @PreAuthorize("hasAuthority('" + Perms.LAB_READ + "')")
    public ResponseEntity<byte[]> report(@PathVariable Long id) {
        LabOrder o = find(id);
        return ResponseEntity.ok().contentType(MediaType.APPLICATION_PDF)
                .header(HttpHeaders.CONTENT_DISPOSITION, "inline; filename=" + o.getOrderNo() + ".pdf")
                .body(pdf.labReport(o));
    }

    private static String nz(String s) {
        return s == null ? "" : s.trim();
    }

    private LabOrder refresh(LabOrder o) {
        var active = o.getItems().stream().filter(i -> i.getStatus() != CANCELLED).toList();
        if (!active.isEmpty() && active.stream().allMatch(i -> i.getStatus() == VERIFIED)) o.setStatus(Enums.LabOrderStatus.COMPLETED);
        else if (active.stream().anyMatch(i -> i.getStatus() != REQUESTED)) o.setStatus(Enums.LabOrderStatus.IN_PROGRESS);
        return o;
    }

    private LabOrderItem item(Long id) {
        return items.findById(id).orElseThrow(() -> ApiException.notFound("Lab test item"));
    }

    private LabOrder find(Long id) {
        return orders.findById(id).orElseThrow(() -> ApiException.notFound("Lab order"));
    }
}
