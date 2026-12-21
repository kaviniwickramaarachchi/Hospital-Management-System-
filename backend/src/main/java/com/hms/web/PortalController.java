package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.DoctorService;
import com.hms.service.PayHereService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.*;
import java.util.*;

import static com.hms.domain.Enums.AppointmentStatus.*;

/**
 * Patient portal. Every endpoint works only on the signed-in patient's own record: the patient is taken
 * from the login, never from the request, so one patient can never reach another patient's data.
 * Responses are small views built here, so staff details (salaries, NICs, internal notes) never leave.
 */
@RestController
@RequestMapping("/api/portal")
@PreAuthorize("hasRole('PATIENT')")
@RequiredArgsConstructor
public class PortalController {
    private final UserRepo users;
    private final PatientRepo patients;
    private final AppointmentRepo appointments;
    private final DoctorRepo doctors;
    private final DoctorService doctorService;
    private final DoctorScheduleRepo schedules;
    private final DoctorController doctorController;
    private final LabOrderRepo labOrders;
    private final PrescriptionRepo prescriptions;
    private final InvoiceRepo invoices;
    private final PaymentRepo payments;
    private final OnlinePaymentRepo onlinePayments;
    private final PayHereService payHere;
    private final com.hms.service.BillingService billing;

    public record ProfileRequest(@NotBlank @Size(max = 20) String phone, @Email String email, String address,
                                 String emergencyContactName, @Size(max = 20) String emergencyContactPhone) {}
    public record BookRequest(@NotNull Long doctorId, @NotNull LocalDateTime startAt, @Size(max = 255) String reason) {}
    public record CancelRequest(@Size(max = 255) String reason) {}

    // ───── Profile ─────
    @GetMapping("/me")
    public Map<String, Object> me() {
        return profile(patient());
    }

    @PutMapping("/me")
    @Transactional
    public Map<String, Object> updateMe(@Valid @RequestBody ProfileRequest r) {
        Patient p = patient();
        p.setPhone(r.phone().trim());
        p.setEmail(blank(r.email()));
        p.setAddress(blank(r.address()));
        p.setEmergencyContactName(blank(r.emergencyContactName()));
        p.setEmergencyContactPhone(blank(r.emergencyContactPhone()));
        return profile(p);
    }

    // ───── Home ─────
    @GetMapping("/summary")
    public Map<String, Object> summary() {
        Patient p = patient();
        LocalDateTime now = LocalDateTime.now();
        List<Appointment> mine = appointments.findByPatientIdOrderByStartAtDesc(p.getId());
        List<Map<String, Object>> upcoming = mine.stream()
                .filter(a -> (a.getStatus() == BOOKED || a.getStatus() == CHECKED_IN) && a.getEndAt().isAfter(now))
                .sorted(Comparator.comparing(Appointment::getStartAt)).limit(3).map(this::appt).toList();
        BigDecimal due = invoices.findByPatientIdOrderByCreatedAtDesc(p.getId()).stream()
                .filter(i -> i.getStatus() == Enums.InvoiceStatus.ISSUED || i.getStatus() == Enums.InvoiceStatus.PARTIALLY_PAID)
                .map(Invoice::getBalance).reduce(BigDecimal.ZERO, BigDecimal::add);
        long reportsReady = labOrders.findByPatientIdOrderByCreatedAtDesc(p.getId()).stream()
                .filter(o -> o.getItems().stream().anyMatch(i -> i.getStatus() == Enums.LabItemStatus.VERIFIED)).count();
        long activeRx = prescriptions.findByPatientIdOrderByCreatedAtDesc(p.getId()).stream()
                .filter(x -> x.getStatus() != Enums.PrescriptionStatus.CANCELLED).count();
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("patient", profile(p));
        m.put("upcomingAppointments", upcoming);
        m.put("upcomingCount", mine.stream().filter(a -> (a.getStatus() == BOOKED || a.getStatus() == CHECKED_IN) && a.getEndAt().isAfter(now)).count());
        m.put("amountDue", due);
        m.put("labReportsReady", reportsReady);
        m.put("prescriptions", activeRx);
        m.put("onlinePayments", payHere.enabled());
        return m;
    }

    // ───── Appointments ─────
    @GetMapping("/appointments")
    public List<Map<String, Object>> myAppointments() {
        return appointments.findByPatientIdOrderByStartAtDesc(patient().getId()).stream().map(this::appt).toList();
    }

    @GetMapping("/doctors")
    public List<Map<String, Object>> doctors() {
        return doctors.findAll().stream().filter(Doctor::isActive)
                .sorted(Comparator.comparing(Doctor::getName))
                .map(d -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", d.getId());
                    m.put("name", d.getName());
                    m.put("specialization", d.getSpecialization());
                    m.put("department", d.getDepartment().getName());
                    m.put("fee", d.getConsultationFee());
                    return m;
                }).toList();
    }

    @GetMapping("/doctors/{id}/slots")
    public List<Map<String, Object>> slots(@PathVariable Long id, @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        if (!doctorService.get(id).isActive()) throw ApiException.notFound("Doctor");
        if (date.isBefore(LocalDate.now()) || date.isAfter(LocalDate.now().plusDays(60)))
            throw ApiException.bad("Choose a date within the next 60 days");
        return doctorController.slots(id, date);
    }

    @PostMapping("/appointments")
    @ResponseStatus(HttpStatus.CREATED)
    @Transactional
    public Map<String, Object> book(@Valid @RequestBody BookRequest r) {
        Patient p = patient();
        Doctor d = doctorService.get(r.doctorId());
        if (!d.isActive()) throw ApiException.bad("This doctor is not accepting appointments");
        LocalDateTime start = r.startAt();
        if (!start.isAfter(LocalDateTime.now())) throw ApiException.bad("Please choose a time in the future");
        if (start.isAfter(LocalDateTime.now().plusDays(60))) throw ApiException.bad("Appointments can be booked up to 60 days ahead");
        long open = appointments.findByPatientIdOrderByStartAtDesc(p.getId()).stream()
                .filter(a -> a.getStatus() == BOOKED && a.getStartAt().isAfter(LocalDateTime.now())).count();
        if (open >= 5) throw ApiException.bad("You already have 5 upcoming appointments. Please cancel one first.");
        DoctorSchedule slot = schedules.findByDoctorIdAndDayOfWeek(d.getId(), start.getDayOfWeek().getValue()).stream()
                .filter(s -> !start.toLocalTime().isBefore(s.getStartTime())
                        && !start.toLocalTime().plusMinutes(s.getSlotMinutes()).isAfter(s.getEndTime()))
                .findFirst().orElseThrow(() -> ApiException.bad(d.getName() + " is not available at that time"));
        LocalDateTime end = start.plusMinutes(slot.getSlotMinutes());
        if (!appointments.overlapping(d.getId(), start, end, null).isEmpty())
            throw ApiException.conflict("Sorry, that time was just taken. Please pick another time.");
        LocalDate day = start.toLocalDate();
        Appointment a = new Appointment();
        a.setPatient(p);
        a.setDoctor(d);
        a.setStartAt(start);
        a.setEndAt(end);
        a.setTokenNo(appointments.maxToken(d.getId(), day.atStartOfDay(), day.plusDays(1).atStartOfDay()) + 1);
        a.setReason(blank(r.reason()));
        a.setBookedBy(Current.username() + " (online)");
        return appt(appointments.save(a));
    }

    /** Pay the consultation fee for an upcoming appointment in advance. The doctor's visit then does not charge it again. */
    @PostMapping("/appointments/{id}/pay")
    @Transactional
    public Map<String, Object> payFee(@PathVariable Long id) {
        Patient p = patient();
        Appointment a = appointments.findById(id).filter(x -> x.getPatient().getId().equals(p.getId()))
                .orElseThrow(() -> ApiException.notFound("Appointment"));
        if (a.getStatus() != BOOKED && a.getStatus() != CHECKED_IN) throw ApiException.bad("The fee can be paid for upcoming appointments only");
        BigDecimal fee = a.getDoctor().getConsultationFee();
        if (fee == null || fee.signum() <= 0) throw ApiException.bad("There is no consultation fee for this appointment");
        String ref = "APT-" + a.getId();
        Invoice inv = invoices.findByItemsSourceRef(ref).stream()
                .filter(i -> i.getStatus() != Enums.InvoiceStatus.CANCELLED).findFirst().orElse(null);
        if (inv != null && inv.getStatus() == Enums.InvoiceStatus.PAID) throw ApiException.bad("The fee for this appointment is already paid");
        if (inv == null)
            inv = billing.standaloneInvoice(p, Enums.ChargeSource.CONSULTATION, ref,
                    "Consultation fee - " + a.getDoctor().getName() + " (" + a.getStartAt().toLocalDate() + ")", 1, fee);
        return payHere.start(inv, p, Current.username(), "portal");
    }

    @PatchMapping("/appointments/{id}/cancel")
    @Transactional
    public Map<String, Object> cancel(@PathVariable Long id, @Valid @RequestBody(required = false) CancelRequest r) {
        Appointment a = appointments.findById(id).filter(x -> x.getPatient().getId().equals(patient().getId()))
                .orElseThrow(() -> ApiException.notFound("Appointment"));
        if (a.getStatus() != BOOKED) throw ApiException.bad("This appointment can no longer be cancelled online. Please call the hospital.");
        if (!a.getStartAt().isAfter(LocalDateTime.now())) throw ApiException.bad("This appointment has already started");
        a.setStatus(CANCELLED);
        a.setCancelReason(r == null || r.reason() == null || r.reason().isBlank() ? "Cancelled by patient online" : r.reason().trim());
        return appt(a);
    }

    // ───── Medical records ─────
    @GetMapping("/lab-results")
    public List<Map<String, Object>> labResults() {
        return labOrders.findByPatientIdOrderByCreatedAtDesc(patient().getId()).stream()
                .filter(o -> o.getStatus() != Enums.LabOrderStatus.CANCELLED)
                .map(o -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", o.getId());
                    m.put("orderNo", o.getOrderNo());
                    m.put("date", o.getCreatedAt());
                    m.put("doctor", o.getDoctor() == null ? null : o.getDoctor().getName());
                    m.put("status", o.getStatus().name());
                    m.put("items", o.getItems().stream().filter(i -> i.getStatus() != Enums.LabItemStatus.CANCELLED).map(i -> {
                        boolean ready = i.getStatus() == Enums.LabItemStatus.VERIFIED;
                        Map<String, Object> t = new LinkedHashMap<>();
                        t.put("test", i.getTest().getName());
                        t.put("ready", ready);
                        // Results are shown only after a senior has verified them
                        if (ready) {
                            t.put("result", i.getResultValue());
                            t.put("unit", i.getTest().getUnit());
                            t.put("referenceRange", i.getTest().getReferenceRange());
                            t.put("flag", i.getFlag() == null ? null : i.getFlag().name());
                            t.put("remarks", i.getRemarks());
                            t.put("verifiedAt", i.getVerifiedAt());
                        }
                        return t;
                    }).toList());
                    return m;
                }).toList();
    }

    @GetMapping("/prescriptions")
    public List<Map<String, Object>> myPrescriptions() {
        return prescriptions.findByPatientIdOrderByCreatedAtDesc(patient().getId()).stream()
                .filter(x -> x.getStatus() != Enums.PrescriptionStatus.CANCELLED)
                .map(x -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id", x.getId());
                    m.put("prescriptionNo", x.getPrescriptionNo());
                    m.put("date", x.getCreatedAt());
                    m.put("doctor", x.getDoctor().getName());
                    m.put("status", x.getStatus().name());
                    m.put("items", x.getItems().stream().map(i -> {
                        Map<String, Object> t = new LinkedHashMap<>();
                        Medicine med = i.getMedicine();
                        t.put("medicine", med.getGenericName() + (med.getStrength() == null ? "" : " " + med.getStrength()));
                        t.put("form", med.getForm());
                        t.put("dose", i.getDose());
                        t.put("frequency", i.getFrequency());
                        t.put("days", i.getDurationDays());
                        t.put("quantity", i.getQuantity());
                        t.put("instructions", i.getInstructions());
                        return t;
                    }).toList());
                    return m;
                }).toList();
    }

    // ───── Bills & payments ─────
    @GetMapping("/invoices")
    public List<Map<String, Object>> myInvoices() {
        return invoices.findByPatientIdOrderByCreatedAtDesc(patient().getId()).stream()
                .filter(i -> i.getStatus() != Enums.InvoiceStatus.CANCELLED)
                .filter(i -> !(i.getStatus() == Enums.InvoiceStatus.OPEN && i.getItems().isEmpty()))
                .map(this::invoice).toList();
    }

    @PostMapping("/invoices/{id}/pay")
    public Map<String, Object> pay(@PathVariable Long id) {
        Patient p = patient();
        Invoice inv = invoices.findById(id).filter(i -> i.getPatient().getId().equals(p.getId()))
                .orElseThrow(() -> ApiException.notFound("Bill"));
        return payHere.start(inv, p, Current.username());
    }

    @GetMapping("/payments")
    public Map<String, Object> myPayments() {
        Patient p = patient();
        List<Map<String, Object>> receipts = new ArrayList<>();
        for (Invoice inv : invoices.findByPatientIdOrderByCreatedAtDesc(p.getId())) {
            for (Payment pay : payments.findByInvoiceIdOrderByReceivedAtAsc(inv.getId())) {
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("receiptNo", pay.getReceiptNo());
                m.put("invoiceNo", inv.getInvoiceNo());
                m.put("amount", pay.getAmount());
                m.put("method", pay.getMethod().name());
                m.put("date", pay.getReceivedAt());
                receipts.add(m);
            }
        }
        receipts.sort(Comparator.comparing((Map<String, Object> m) -> (LocalDateTime) m.get("date")).reversed());
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("receipts", receipts);
        out.put("online", onlinePayments.findByPatientIdOrderByCreatedAtDesc(p.getId()));
        out.put("onlineEnabled", payHere.enabled());
        out.put("sandbox", payHere.sandbox());
        out.put("mode", payHere.mode());
        return out;
    }

    @GetMapping("/payments/{orderId}")
    public OnlinePayment paymentStatus(@PathVariable String orderId) {
        return onlinePayments.findByOrderId(orderId).filter(o -> o.getPatient().getId().equals(patient().getId()))
                .orElseThrow(() -> ApiException.notFound("Payment"));
    }

    // ───── helpers ─────
    private Patient patient() {
        Current.Principal me = Current.principal();
        if (me == null) throw new ApiException(HttpStatus.UNAUTHORIZED, "Please sign in again");
        return users.findById(me.id()).map(User::getPatient)
                .orElseThrow(() -> new ApiException(HttpStatus.FORBIDDEN, "This login is not linked to a patient record"));
    }

    private Map<String, Object> profile(Patient p) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("mrn", p.getMrn());
        m.put("firstName", p.getFirstName());
        m.put("lastName", p.getLastName());
        m.put("fullName", p.getFullName());
        m.put("dob", p.getDob());
        m.put("age", p.getAge());
        m.put("gender", p.getGender().name());
        m.put("nic", p.getNic());
        m.put("phone", p.getPhone());
        m.put("email", p.getEmail());
        m.put("address", p.getAddress());
        m.put("bloodGroup", p.getBloodGroup());
        m.put("allergies", p.getAllergies());
        m.put("emergencyContactName", p.getEmergencyContactName());
        m.put("emergencyContactPhone", p.getEmergencyContactPhone());
        return m;
    }

    private Map<String, Object> appt(Appointment a) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", a.getId());
        m.put("startAt", a.getStartAt());
        m.put("endAt", a.getEndAt());
        m.put("token", a.getTokenNo());
        m.put("status", a.getStatus().name());
        m.put("reason", a.getReason());
        m.put("doctor", a.getDoctor().getName());
        m.put("specialization", a.getDoctor().getSpecialization());
        m.put("department", a.getDoctor().getDepartment().getName());
        m.put("canCancel", a.getStatus() == BOOKED && a.getStartAt().isAfter(LocalDateTime.now()));
        // Consultation fee: can be paid online before the visit
        BigDecimal fee = a.getDoctor().getConsultationFee();
        boolean upcoming = a.getStatus() == BOOKED || a.getStatus() == CHECKED_IN;
        String feeStatus = null;
        if (fee != null && fee.signum() > 0) {
            var fi = invoices.findByItemsSourceRef("APT-" + a.getId()).stream()
                    .filter(i -> i.getStatus() != Enums.InvoiceStatus.CANCELLED).findFirst();
            if (fi.isPresent()) feeStatus = fi.get().getStatus() == Enums.InvoiceStatus.PAID ? "PAID" : "DUE";
            else if (upcoming) feeStatus = "DUE";
        }
        m.put("fee", fee);
        m.put("feeStatus", feeStatus);
        m.put("canPayFee", upcoming && "DUE".equals(feeStatus));
        return m;
    }

    private Map<String, Object> invoice(Invoice i) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", i.getId());
        m.put("invoiceNo", i.getInvoiceNo());
        m.put("status", i.getStatus().name());
        m.put("date", i.getIssuedAt() == null ? i.getCreatedAt() : i.getIssuedAt());
        m.put("subtotal", i.getSubtotal());
        m.put("discount", i.getDiscount());
        m.put("total", i.getTotal());
        m.put("paid", i.getPaidAmount());
        m.put("balance", i.getBalance());
        boolean openOutpatient = i.getStatus() == Enums.InvoiceStatus.OPEN && i.getAdmissionId() == null
                && !i.getItems().isEmpty() && i.getSubtotal().signum() > 0;
        m.put("canPay", openOutpatient || ((i.getStatus() == Enums.InvoiceStatus.ISSUED || i.getStatus() == Enums.InvoiceStatus.PARTIALLY_PAID)
                && i.getBalance().signum() > 0));
        m.put("items", i.getItems().stream().map(it -> {
            Map<String, Object> t = new LinkedHashMap<>();
            t.put("description", it.getDescription());
            t.put("qty", it.getQty());
            t.put("amount", it.getAmount());
            return t;
        }).toList());
        return m;
    }

    private static String blank(String s) {
        return s == null || s.isBlank() ? null : s.trim();
    }
}
