package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Csv;
import com.hms.common.Current;
import com.hms.common.Perms;
import com.hms.domain.*;
import com.hms.repo.*;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.*;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.time.*;
import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

/** Dashboard and the six report families from the specification. */
@RestController
@RequestMapping("/api")
@RequiredArgsConstructor
public class ReportController {
    private final PatientRepo patients;
    private final AppointmentRepo appointments;
    private final PaymentRepo payments;
    private final InvoiceItemRepo invoiceItems;
    private final InvoiceRepo invoices;
    private final LabOrderRepo labOrders;
    private final MedicineRepo medicines;
    private final MedicineBatchRepo batches;
    private final StockMovementRepo movements;
    private final EmployeeRepo employees;
    private final AttendanceRepo attendance;
    private final LeaveRequestRepo leaves;
    private final AdmissionRepo admissions;
    private final BedRepo beds;
    private final PharmacyController pharmacy;

    public record Report(String title, List<String> columns, List<Map<String, Object>> rows, Map<String, Object> summary) {}

    // ───── Dashboard ─────
    @GetMapping("/dashboard")
    public Map<String, Object> dashboard() {
        LocalDate today = LocalDate.now();
        LocalDateTime t0 = today.atStartOfDay(), t1 = today.plusDays(1).atStartOfDay();
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("totalPatients", patients.count());
        m.put("newPatientsToday", patients.countByCreatedAtBetween(t0, t1));
        List<Appointment> todays = appointments.search(t0, t1, null, null);
        m.put("todaysAppointments", todays.size());
        m.put("appointmentsByStatus", todays.stream().collect(Collectors.groupingBy(a -> a.getStatus().name(), TreeMap::new, Collectors.counting())));
        m.put("currentAdmissions", admissions.countByStatus(Enums.AdmissionStatus.ADMITTED));
        m.put("availableBeds", beds.countByStatus(Enums.BedStatus.AVAILABLE));
        m.put("pendingLabRequests", labOrders.countByStatusIn(List.of(Enums.LabOrderStatus.REQUESTED, Enums.LabOrderStatus.IN_PROGRESS)));
        @SuppressWarnings("unchecked")
        Map<String, Object> alerts = pharmacy.alerts();
        m.put("pharmacyAlerts", Map.of(
                "expired", ((List<?>) alerts.get("expired")).size(),
                "expiringSoon", ((List<?>) alerts.get("expiringSoon")).size(),
                "lowStock", ((List<?>) alerts.get("lowStock")).size()));
        if (Current.has(Perms.BILLING_READ) || Current.has(Perms.REPORT_REVENUE)) {
            m.put("revenueToday", payments.total(t0, t1));
            m.put("revenueThisMonth", payments.total(today.withDayOfMonth(1).atStartOfDay(), t1));
            List<Map<String, Object>> trend = new ArrayList<>();
            for (int i = 6; i >= 0; i--) {
                LocalDate d = today.minusDays(i);
                trend.add(Map.of("date", d.toString(), "amount", payments.total(d.atStartOfDay(), d.plusDays(1).atStartOfDay())));
            }
            m.put("revenueTrend", trend);
        }
        m.put("upcomingAppointments", todays.stream()
                .filter(a -> a.getStatus() == Enums.AppointmentStatus.BOOKED || a.getStatus() == Enums.AppointmentStatus.CHECKED_IN)
                .limit(8).map(a -> Map.of("id", a.getId(), "time", a.getStartAt().toLocalTime().toString(),
                        "patient", a.getPatient().getFullName(), "doctor", a.getDoctor().getName(),
                        "status", a.getStatus().name(), "token", a.getTokenNo() == null ? 0 : a.getTokenNo())).toList());
        return m;
    }

    // ───── Reports ─────
    @GetMapping("/reports/{type}")
    public ResponseEntity<?> report(@PathVariable String type,
                                    @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                                    @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                                    @RequestParam(defaultValue = "json") String format) {
        LocalDate f = from == null ? LocalDate.now().withDayOfMonth(1) : from;
        LocalDate t = to == null ? LocalDate.now() : to;
        if (t.isBefore(f)) throw ApiException.bad("'To' date is before 'from' date");
        LocalDateTime a = f.atStartOfDay(), b = t.plusDays(1).atStartOfDay();

        Report r = switch (type) {
            case "patients" -> guard(Perms.REPORT_PATIENT, () -> patientsReport(a, b));
            case "appointments" -> guard(Perms.REPORT_APPOINTMENT, () -> appointmentsReport(a, b));
            case "revenue" -> guard(Perms.REPORT_REVENUE, () -> revenueReport(a, b));
            case "pharmacy" -> guard(Perms.REPORT_PHARMACY, () -> pharmacyReport(a, b));
            case "laboratory" -> guard(Perms.REPORT_LAB, () -> labReport(a, b));
            case "staff" -> guard(Perms.REPORT_STAFF, () -> staffReport(f, t));
            default -> throw ApiException.notFound("Report type");
        };
        if ("csv".equalsIgnoreCase(format)) {
            return ResponseEntity.ok()
                    .contentType(new MediaType("text", "csv", StandardCharsets.UTF_8))
                    .header(HttpHeaders.CONTENT_DISPOSITION, "attachment; filename=" + type + "-report-" + f + "-to-" + t + ".csv")
                    .body(Csv.of(r.columns(), r.rows()));
        }
        return ResponseEntity.ok(r);
    }

    private Report guard(String perm, java.util.function.Supplier<Report> s) {
        if (!Current.has(perm)) throw new ApiException(HttpStatus.FORBIDDEN, "You do not have access to this report");
        return s.get();
    }

    private Report patientsReport(LocalDateTime a, LocalDateTime b) {
        List<Patient> list = patients.findByCreatedAtBetweenOrderByCreatedAtAsc(a, b);
        List<Map<String, Object>> rows = list.stream().map(p -> row(
                "MRN", p.getMrn(), "Name", p.getFullName(), "Gender", p.getGender(), "Age", p.getAge(),
                "Phone", p.getPhone(), "Registered", p.getCreatedAt().toLocalDate())).toList();
        Map<String, Object> s = new LinkedHashMap<>();
        s.put("New registrations", list.size());
        list.stream().collect(Collectors.groupingBy(p -> p.getGender().name(), TreeMap::new, Collectors.counting()))
                .forEach((g, c) -> s.put(cap(g), c));
        s.put("Total patients (all time)", patients.count());
        return new Report("Patient registrations", List.of("MRN", "Name", "Gender", "Age", "Phone", "Registered"), rows, s);
    }

    private Report appointmentsReport(LocalDateTime a, LocalDateTime b) {
        List<Appointment> list = appointments.search(a, b, null, null);
        List<Map<String, Object>> rows = new ArrayList<>();
        Map<String, List<Appointment>> byDoctor = list.stream().collect(Collectors.groupingBy(x -> x.getDoctor().getName(), TreeMap::new, Collectors.toList()));
        byDoctor.forEach((doc, l) -> rows.add(row("Doctor", doc, "Department", l.get(0).getDoctor().getDepartment().getName(),
                "Total", l.size(), "Completed", count(l, Enums.AppointmentStatus.COMPLETED),
                "Cancelled", count(l, Enums.AppointmentStatus.CANCELLED), "No-show", count(l, Enums.AppointmentStatus.NO_SHOW),
                "Pending", l.stream().filter(x -> x.getStatus() == Enums.AppointmentStatus.BOOKED || x.getStatus() == Enums.AppointmentStatus.CHECKED_IN).count())));
        Map<String, Object> s = new LinkedHashMap<>();
        s.put("Total appointments", list.size());
        for (Enums.AppointmentStatus st : Enums.AppointmentStatus.values()) s.put(cap(st.name()), count(list, st));
        return new Report("Appointments by doctor", List.of("Doctor", "Department", "Total", "Completed", "Cancelled", "No-show", "Pending"), rows, s);
    }

    private Report revenueReport(LocalDateTime a, LocalDateTime b) {
        List<Payment> list = payments.findByReceivedAtBetweenOrderByReceivedAtAsc(a, b);
        List<Map<String, Object>> rows = list.stream().map(p -> row(
                "Receipt", p.getReceiptNo(), "Date", p.getReceivedAt().toLocalDate(), "Invoice", p.getInvoice().getInvoiceNo(),
                "Patient", p.getInvoice().getPatient().getFullName(), "Method", p.getMethod(), "Amount", p.getAmount())).toList();
        Map<String, Object> s = new LinkedHashMap<>();
        s.put("Total collected", sum(list, Payment::getAmount));
        list.stream().collect(Collectors.groupingBy(p -> p.getMethod().name(), TreeMap::new, Collectors.toList()))
                .forEach((m, l) -> s.put("Collected by " + cap(m), sum(l, Payment::getAmount)));
        invoiceItems.findByInvoiceCreatedAtBetween(a, b).stream()
                .filter(i -> i.getInvoice().getStatus() != Enums.InvoiceStatus.CANCELLED)
                .collect(Collectors.groupingBy(i -> i.getSourceType().name(), TreeMap::new, Collectors.toList()))
                .forEach((src, l) -> s.put("Billed - " + cap(src), sum(l, InvoiceItem::getAmount)));
        BigDecimal outstanding = invoices.findByCreatedAtBetween(a, b).stream()
                .filter(i -> i.getStatus() == Enums.InvoiceStatus.ISSUED || i.getStatus() == Enums.InvoiceStatus.PARTIALLY_PAID)
                .map(Invoice::getBalance).reduce(BigDecimal.ZERO, BigDecimal::add);
        s.put("Outstanding (invoices in period)", outstanding);
        return new Report("Revenue (payments received)", List.of("Receipt", "Date", "Invoice", "Patient", "Method", "Amount"), rows, s);
    }

    private Report pharmacyReport(LocalDateTime a, LocalDateTime b) {
        LocalDate today = LocalDate.now();
        Map<Long, Integer> dispensed = new HashMap<>();
        movements.findByCreatedAtBetweenOrderByCreatedAtDesc(a, b).stream()
                .filter(m -> m.getType() == Enums.StockMovementType.DISPENSE)
                .forEach(m -> dispensed.merge(m.getBatch().getMedicine().getId(), -m.getQty(), Integer::sum));
        List<Map<String, Object>> rows = new ArrayList<>();
        BigDecimal stockValue = BigDecimal.ZERO;
        int low = 0;
        for (Medicine m : medicines.search(null)) {
            int stock = batches.stockOf(m.getId(), today);
            BigDecimal value = m.getUnitPrice().multiply(BigDecimal.valueOf(stock));
            stockValue = stockValue.add(value);
            if (stock <= m.getReorderLevel()) low++;
            rows.add(row("Code", m.getCode(), "Medicine", m.getDisplayName(), "Stock", stock, "Reorder level", m.getReorderLevel(),
                    "Dispensed in period", dispensed.getOrDefault(m.getId(), 0), "Stock value", value,
                    "Status", stock <= m.getReorderLevel() ? "LOW" : "OK"));
        }
        Map<String, Object> s = new LinkedHashMap<>();
        s.put("Medicines", rows.size());
        s.put("Stock value (selling price)", stockValue);
        s.put("Below reorder level", low);
        s.put("Batches expiring in 90 days", batches.expiringBy(today.plusDays(90)).stream().filter(x -> x.getExpiryDate().isAfter(today)).count());
        s.put("Units dispensed in period", dispensed.values().stream().mapToInt(Integer::intValue).sum());
        return new Report("Pharmacy stock and dispensing", List.of("Code", "Medicine", "Stock", "Reorder level", "Dispensed in period", "Stock value", "Status"), rows, s);
    }

    private Report labReport(LocalDateTime a, LocalDateTime b) {
        List<LabOrder> list = labOrders.findByCreatedAtBetween(a, b);
        Map<String, List<LabOrderItem>> byTest = list.stream().flatMap(o -> o.getItems().stream())
                .collect(Collectors.groupingBy(i -> i.getTest().getName(), TreeMap::new, Collectors.toList()));
        List<Map<String, Object>> rows = new ArrayList<>();
        byTest.forEach((name, l) -> rows.add(row("Test", name, "Requested", l.size(),
                "Completed", l.stream().filter(i -> i.getStatus() == Enums.LabItemStatus.VERIFIED).count(),
                "Pending", l.stream().filter(i -> i.getStatus() != Enums.LabItemStatus.VERIFIED && i.getStatus() != Enums.LabItemStatus.CANCELLED).count(),
                "Abnormal", l.stream().filter(i -> i.getFlag() != null && i.getFlag() != Enums.ResultFlag.NORMAL).count(),
                "Revenue", l.stream().filter(i -> i.getStatus() != Enums.LabItemStatus.CANCELLED).map(i -> i.getTest().getPrice()).reduce(BigDecimal.ZERO, BigDecimal::add))));
        Map<String, Object> s = new LinkedHashMap<>();
        s.put("Orders", list.size());
        s.put("Tests", byTest.values().stream().mapToInt(List::size).sum());
        for (Enums.LabOrderStatus st : Enums.LabOrderStatus.values())
            s.put("Orders " + cap(st.name()), list.stream().filter(o -> o.getStatus() == st).count());
        s.put("Urgent orders", list.stream().filter(o -> o.getPriority() == Enums.LabPriority.URGENT).count());
        return new Report("Laboratory tests", List.of("Test", "Requested", "Completed", "Pending", "Abnormal", "Revenue"), rows, s);
    }

    private Report staffReport(LocalDate f, LocalDate t) {
        List<Attendance> att = attendance.findByDateBetween(f, t);
        Map<Long, List<Attendance>> byEmp = att.stream().collect(Collectors.groupingBy(x -> x.getEmployee().getId()));
        List<LeaveRequest> lv = leaves.overlapping(f, t);
        List<Map<String, Object>> rows = new ArrayList<>();
        for (Employee e : employees.search(null, null)) {
            List<Attendance> l = byEmp.getOrDefault(e.getId(), List.of());
            rows.add(row("Employee No", e.getEmployeeNo(), "Name", e.getFullName(), "Designation", e.getDesignation(),
                    "Department", e.getDepartment() == null ? "" : e.getDepartment().getName(),
                    "Present", l.stream().filter(x -> x.getStatus() == Enums.AttendanceStatus.PRESENT).count(),
                    "Half day", l.stream().filter(x -> x.getStatus() == Enums.AttendanceStatus.HALF_DAY).count(),
                    "Absent", l.stream().filter(x -> x.getStatus() == Enums.AttendanceStatus.ABSENT).count(),
                    "Leave days", l.stream().filter(x -> x.getStatus() == Enums.AttendanceStatus.LEAVE).count(),
                    "Leave requests", lv.stream().filter(x -> x.getEmployee().getId().equals(e.getId())).count(),
                    "Status", e.getStatus()));
        }
        Map<String, Object> s = new LinkedHashMap<>();
        s.put("Employees", rows.size());
        s.put("Active", employees.countByStatus(Enums.EmployeeStatus.ACTIVE));
        s.put("Attendance records", att.size());
        s.put("Leave requests (approved)", lv.stream().filter(x -> x.getStatus() == Enums.LeaveStatus.APPROVED).count());
        s.put("Leave requests (pending)", lv.stream().filter(x -> x.getStatus() == Enums.LeaveStatus.PENDING).count());
        return new Report("Staff attendance and leave", List.of("Employee No", "Name", "Designation", "Department", "Present", "Half day", "Absent", "Leave days", "Leave requests", "Status"), rows, s);
    }

    // ───── helpers ─────
    private static Map<String, Object> row(Object... kv) {
        Map<String, Object> m = new LinkedHashMap<>();
        for (int i = 0; i < kv.length; i += 2) m.put((String) kv[i], kv[i + 1] instanceof Enum<?> e ? e.name() : kv[i + 1] == null ? "" : kv[i + 1] instanceof LocalDate d ? d.toString() : kv[i + 1]);
        return m;
    }

    private static long count(List<Appointment> l, Enums.AppointmentStatus s) {
        return l.stream().filter(x -> x.getStatus() == s).count();
    }

    private static <T> BigDecimal sum(List<T> l, Function<T, BigDecimal> f) {
        return l.stream().map(f).reduce(BigDecimal.ZERO, BigDecimal::add);
    }

    private static String cap(String s) {
        String x = s.replace('_', ' ').toLowerCase();
        return Character.toUpperCase(x.charAt(0)) + x.substring(1);
    }
}
