package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.common.Perms;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.BillingService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;

/** Medicine inventory, prescription processing (FEFO dispensing), stock management, expiry monitoring. */
@RestController
@RequestMapping("/api/pharmacy")
@RequiredArgsConstructor
public class PharmacyController {
    public static final int EXPIRY_WARNING_DAYS = 90;

    private final MedicineRepo medicines;
    private final MedicineBatchRepo batches;
    private final StockMovementRepo movements;
    private final PrescriptionRepo prescriptions;
    private final BillingService billing;

    public record MedicineRequest(@NotBlank String code, @NotBlank String genericName, String brandName, @NotBlank String form,
                                  String strength, @NotNull @DecimalMin("0") BigDecimal unitPrice, @Min(0) int reorderLevel, Boolean active) {}
    public record ReceiveRequest(@NotNull Long medicineId, @NotBlank String batchNo, @NotNull @Future LocalDate expiryDate,
                                 @Min(1) int quantity, @DecimalMin("0") BigDecimal costPrice, String supplier) {}
    public record AdjustRequest(@NotNull Long batchId, int quantityChange, @NotBlank String reason) {}
    public record DispenseLine(@NotNull Long itemId, @Min(0) int quantity) {}
    public record DispenseRequest(List<@Valid DispenseLine> lines) {}

    // ───── Medicines ─────
    @GetMapping("/medicines")
    public List<Medicine> list(@RequestParam(required = false) String q) {
        LocalDate today = LocalDate.now();
        List<Medicine> list = medicines.search(AdminController.blank(q));
        list.forEach(m -> m.setStockOnHand(batches.stockOf(m.getId(), today)));
        return list;
    }

    @PostMapping("/medicines")
    @PreAuthorize("hasAuthority('" + Perms.PHARMACY_MANAGE + "')")
    public Medicine create(@Valid @RequestBody MedicineRequest r) {
        Medicine m = new Medicine();
        apply(m, r);
        Medicine saved = medicines.save(m);
        saved.setStockOnHand(0);
        return saved;
    }

    @PutMapping("/medicines/{id}")
    @PreAuthorize("hasAuthority('" + Perms.PHARMACY_MANAGE + "')")
    @Transactional
    public Medicine update(@PathVariable Long id, @Valid @RequestBody MedicineRequest r) {
        Medicine m = medicines.findById(id).orElseThrow(() -> ApiException.notFound("Medicine"));
        apply(m, r);
        m.setStockOnHand(batches.stockOf(id, LocalDate.now()));
        return m;
    }

    private void apply(Medicine m, MedicineRequest r) {
        m.setCode(r.code().trim().toUpperCase());
        m.setGenericName(r.genericName());
        m.setBrandName(r.brandName());
        m.setForm(r.form());
        m.setStrength(r.strength());
        m.setUnitPrice(r.unitPrice());
        m.setReorderLevel(r.reorderLevel());
        if (r.active() != null) m.setActive(r.active());
    }

    // ───── Stock ─────
    @GetMapping("/batches")
    @PreAuthorize("hasAuthority('" + Perms.PHARMACY_READ + "')")
    public List<MedicineBatch> batches(@RequestParam(required = false) Long medicineId) {
        return medicineId == null ? batches.inStock() : batches.findByMedicineIdOrderByExpiryDateAsc(medicineId);
    }

    @PostMapping("/stock/receive")
    @PreAuthorize("hasAuthority('" + Perms.PHARMACY_MANAGE + "')")
    @Transactional
    public MedicineBatch receive(@Valid @RequestBody ReceiveRequest r) {
        Medicine m = medicines.findById(r.medicineId()).orElseThrow(() -> ApiException.notFound("Medicine"));
        MedicineBatch b = batches.findByMedicineIdAndBatchNo(m.getId(), r.batchNo().trim()).orElseGet(() -> {
            MedicineBatch nb = new MedicineBatch();
            nb.setMedicine(m);
            nb.setBatchNo(r.batchNo().trim());
            nb.setExpiryDate(r.expiryDate());
            return nb;
        });
        if (!b.getExpiryDate().equals(r.expiryDate())) throw ApiException.bad("This batch number exists with a different expiry date");
        b.setQtyOnHand(b.getQtyOnHand() + r.quantity());
        b.setCostPrice(r.costPrice());
        b.setSupplier(r.supplier());
        batches.save(b);
        move(b, Enums.StockMovementType.RECEIVE, r.quantity(), r.supplier() == null ? "Stock received" : "From " + r.supplier());
        return b;
    }

    @PostMapping("/stock/adjust")
    @PreAuthorize("hasAuthority('" + Perms.PHARMACY_MANAGE + "')")
    @Transactional
    public MedicineBatch adjust(@Valid @RequestBody AdjustRequest r) {
        MedicineBatch b = batches.findById(r.batchId()).orElseThrow(() -> ApiException.notFound("Batch"));
        if (r.quantityChange() == 0) throw ApiException.bad("Quantity change cannot be zero");
        if (b.getQtyOnHand() + r.quantityChange() < 0) throw ApiException.bad("Stock cannot go below zero");
        b.setQtyOnHand(b.getQtyOnHand() + r.quantityChange());
        move(b, Enums.StockMovementType.ADJUST, r.quantityChange(), r.reason());
        return b;
    }

    /** Removes all expired stock from inventory, recording each write-off. */
    @PostMapping("/stock/write-off-expired")
    @PreAuthorize("hasAuthority('" + Perms.PHARMACY_MANAGE + "')")
    @Transactional
    public Map<String, Object> writeOffExpired() {
        int count = 0, units = 0;
        for (MedicineBatch b : batches.expiringBy(LocalDate.now())) {
            units += b.getQtyOnHand();
            move(b, Enums.StockMovementType.EXPIRE, -b.getQtyOnHand(), "Expired on " + b.getExpiryDate());
            b.setQtyOnHand(0);
            count++;
        }
        return Map.of("batches", count, "units", units);
    }

    @GetMapping("/movements")
    @PreAuthorize("hasAuthority('" + Perms.PHARMACY_READ + "')")
    public List<StockMovement> movements() {
        return movements.findTop100ByOrderByCreatedAtDesc();
    }

    /** Expired, expiring within 90 days, and below reorder level. */
    @GetMapping("/alerts")
    public Map<String, Object> alerts() {
        LocalDate today = LocalDate.now();
        List<MedicineBatch> soon = batches.expiringBy(today.plusDays(EXPIRY_WARNING_DAYS));
        List<MedicineBatch> expired = soon.stream().filter(b -> !b.getExpiryDate().isAfter(today)).toList();
        List<MedicineBatch> expiring = soon.stream().filter(b -> b.getExpiryDate().isAfter(today)).toList();
        List<Map<String, Object>> low = new ArrayList<>();
        for (Medicine m : medicines.findAll()) {
            if (!m.isActive()) continue;
            int stock = batches.stockOf(m.getId(), today);
            if (stock <= m.getReorderLevel()) {
                low.add(Map.of("medicine", m, "stock", stock, "reorderLevel", m.getReorderLevel()));
            }
        }
        return Map.of("expired", expired, "expiringSoon", expiring, "lowStock", low,
                "total", expired.size() + expiring.size() + low.size());
    }

    // ───── Prescription processing ─────
    @GetMapping("/prescriptions")
    @PreAuthorize("hasAuthority('" + Perms.PHARMACY_READ + "')")
    public List<Prescription> pending(@RequestParam(defaultValue = "PENDING,PARTIAL") List<Enums.PrescriptionStatus> status) {
        return prescriptions.findByStatusInOrderByCreatedAtAsc(status);
    }

    /**
     * Dispenses a prescription. Without lines, dispenses everything outstanding. Stock is taken from the
     * batches that expire first (FEFO); each line is billed to the patient.
     */
    @PostMapping("/prescriptions/{id}/dispense")
    @PreAuthorize("hasAuthority('" + Perms.PHARMACY_MANAGE + "')")
    @Transactional
    public Prescription dispense(@PathVariable Long id, @RequestBody(required = false) DispenseRequest r) {
        Prescription p = prescriptions.findById(id).orElseThrow(() -> ApiException.notFound("Prescription"));
        if (p.getStatus() != Enums.PrescriptionStatus.PENDING && p.getStatus() != Enums.PrescriptionStatus.PARTIAL)
            throw ApiException.bad("This prescription is " + p.getStatus().name().toLowerCase());
        Map<Long, Integer> wanted = new HashMap<>();
        if (r == null || r.lines() == null || r.lines().isEmpty()) {
            p.getItems().forEach(i -> wanted.put(i.getId(), i.getQuantity() - i.getDispensedQty()));
        } else {
            r.lines().forEach(l -> wanted.put(l.itemId(), l.quantity()));
        }
        Long admissionId = p.getEncounter().getAdmission() == null ? null : p.getEncounter().getAdmission().getId();
        LocalDate today = LocalDate.now();
        boolean any = false;
        for (PrescriptionItem item : p.getItems()) {
            int qty = wanted.getOrDefault(item.getId(), 0);
            int outstanding = item.getQuantity() - item.getDispensedQty();
            if (qty <= 0) continue;
            if (qty > outstanding) throw ApiException.bad(item.getMedicine().getGenericName() + ": only " + outstanding + " left to dispense");
            int remaining = qty;
            for (MedicineBatch b : batches.availableForUpdate(item.getMedicine().getId(), today)) {
                if (remaining == 0) break;
                int take = Math.min(remaining, b.getQtyOnHand());
                b.setQtyOnHand(b.getQtyOnHand() - take);
                move(b, Enums.StockMovementType.DISPENSE, -take, p.getPrescriptionNo());
                remaining -= take;
            }
            if (remaining > 0) throw ApiException.bad("Not enough stock of " + item.getMedicine().getDisplayName()
                    + " (short by " + remaining + ")");
            item.setDispensedQty(item.getDispensedQty() + qty);
            billing.addCharge(p.getPatient(), admissionId, Enums.ChargeSource.PHARMACY, p.getPrescriptionNo(),
                    item.getMedicine().getDisplayName(), qty, item.getMedicine().getUnitPrice());
            any = true;
        }
        if (!any) throw ApiException.bad("Nothing to dispense");
        boolean complete = p.getItems().stream().allMatch(i -> i.getDispensedQty() >= i.getQuantity());
        p.setStatus(complete ? Enums.PrescriptionStatus.DISPENSED : Enums.PrescriptionStatus.PARTIAL);
        return p;
    }

    private void move(MedicineBatch b, Enums.StockMovementType type, int qty, String ref) {
        StockMovement m = new StockMovement();
        m.setBatch(b);
        m.setType(type);
        m.setQty(qty);
        m.setReference(ref);
        m.setDoneBy(Current.username());
        movements.save(m);
    }
}
