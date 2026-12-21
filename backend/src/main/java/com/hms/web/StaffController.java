package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.common.Perms;
import com.hms.common.Sections;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.SequenceService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.*;
import java.util.*;

/**
 * Employee registration, attendance, department assignment, leave records.
 * The Super Administrator sees everyone; a section administrator sees and manages only their own section.
 */
@RestController
@RequestMapping("/api")
@RequiredArgsConstructor
public class StaffController {
    private final EmployeeRepo employees;
    private final DepartmentRepo departments;
    private final AttendanceRepo attendance;
    private final LeaveRequestRepo leaves;
    private final UserRepo users;
    private final SequenceService seq;

    public record EmployeeRequest(@NotBlank String firstName, @NotBlank String lastName, String nic, String phone, @Email String email,
                                  @NotBlank String designation, Long departmentId, LocalDate joinDate,
                                  @DecimalMin("0") BigDecimal salary, Enums.EmployeeStatus status,
                                  String section) {}
    public record AttendanceEntry(@NotNull Long employeeId, @NotNull Enums.AttendanceStatus status, LocalTime checkIn, LocalTime checkOut) {}
    public record AttendanceRequest(@NotNull LocalDate date, @NotEmpty List<@Valid AttendanceEntry> entries) {}
    public record LeaveCreate(Long employeeId, @NotBlank String type, @NotNull LocalDate fromDate, @NotNull LocalDate toDate, String reason) {}
    public record LeaveDecision(@NotNull Enums.LeaveStatus status) {}

    @GetMapping("/employees")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_READ + "')")
    public List<Employee> list(@RequestParam(required = false) String q, @RequestParam(required = false) Long departmentId) {
        return employees.search(AdminController.blank(q), departmentId).stream().filter(this::visible).toList();
    }

    @GetMapping("/employees/{id}")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_READ + "')")
    public Employee get(@PathVariable Long id) {
        return scoped(id);
    }

    @PostMapping("/employees")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_MANAGE + "')")
    @Transactional
    public Employee create(@Valid @RequestBody EmployeeRequest r) {
        Employee e = new Employee();
        e.setEmployeeNo(seq.next("employee", "EMP-"));
        apply(e, r);
        // A section administrator always adds people to their own section
        String mine = Sections.mine();
        if (mine != null) e.setSection(mine);
        return employees.save(e);
    }

    @PutMapping("/employees/{id}")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_MANAGE + "')")
    @Transactional
    public Employee update(@PathVariable Long id, @Valid @RequestBody EmployeeRequest r) {
        Employee e = scoped(id);
        String before = e.getSection();
        apply(e, r);
        if (!Sections.superAdmin()) e.setSection(before); // only the Super Administrator moves people between sections
        return e;
    }

    private void apply(Employee e, EmployeeRequest r) {
        e.setFirstName(r.firstName().trim());
        e.setLastName(r.lastName().trim());
        e.setNic(r.nic() == null || r.nic().isBlank() ? null : r.nic().trim().toUpperCase());
        e.setPhone(r.phone());
        e.setEmail(r.email());
        e.setDesignation(r.designation());
        e.setDepartment(r.departmentId() == null ? null : departments.findById(r.departmentId()).orElseThrow(() -> ApiException.notFound("Department")));
        e.setJoinDate(r.joinDate() == null ? LocalDate.now() : r.joinDate());
        e.setSalary(r.salary());
        if (r.status() != null) e.setStatus(r.status());
        if (Sections.superAdmin()) {
            if (r.section() != null && !r.section().isBlank() && !Sections.isSection(r.section())) throw ApiException.bad("Unknown section");
            e.setSection(r.section() == null || r.section().isBlank() ? null : r.section());
        }
    }

    /** Super Administrator: everyone. Section administrator: their own section. Others: only through STAFF_READ (none today). */
    private boolean visible(Employee e) {
        if (Sections.superAdmin()) return true;
        String mine = Sections.ADMIN_OF.get(Current.principal().role());
        return mine != null && mine.equals(e.getSection());
    }

    private Employee scoped(Long id) {
        Employee e = find(id);
        if (!visible(e)) throw ApiException.forbidden("This person belongs to another section");
        return e;
    }

    // ───── Attendance ─────
    /** Attendance sheet for a date: one row per active employee, with their record if marked. */
    @GetMapping("/attendance")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_MANAGE + "')")
    public List<Map<String, Object>> sheet(@RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        LocalDate d = date == null ? LocalDate.now() : date;
        Map<Long, Attendance> marked = new HashMap<>();
        attendance.findByDate(d).forEach(a -> marked.put(a.getEmployee().getId(), a));
        Set<Long> onLeave = new HashSet<>();
        leaves.approvedOn(d).forEach(l -> onLeave.add(l.getEmployee().getId()));
        List<Map<String, Object>> rows = new ArrayList<>();
        for (Employee e : employees.findByStatus(Enums.EmployeeStatus.ACTIVE)) {
            if (!visible(e)) continue;
            Attendance a = marked.get(e.getId());
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("employee", e);
            m.put("status", a != null ? a.getStatus() : (onLeave.contains(e.getId()) ? "LEAVE" : null));
            m.put("checkIn", a == null ? null : a.getCheckIn());
            m.put("checkOut", a == null ? null : a.getCheckOut());
            m.put("onApprovedLeave", onLeave.contains(e.getId()));
            rows.add(m);
        }
        rows.sort(Comparator.comparing(m -> ((Employee) m.get("employee")).getFirstName()));
        return rows;
    }

    @PostMapping("/attendance")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_MANAGE + "')")
    @Transactional
    public Map<String, Object> mark(@Valid @RequestBody AttendanceRequest r) {
        if (r.date().isAfter(LocalDate.now())) throw ApiException.bad("Cannot mark attendance for a future date");
        for (AttendanceEntry en : r.entries()) {
            Attendance a = attendance.findByEmployeeIdAndDate(en.employeeId(), r.date()).orElseGet(() -> {
                Attendance n = new Attendance();
                n.setEmployee(scoped(en.employeeId()));
                n.setDate(r.date());
                return n;
            });
            a.setStatus(en.status());
            a.setCheckIn(en.checkIn());
            a.setCheckOut(en.checkOut());
            attendance.save(a);
        }
        return Map.of("saved", r.entries().size());
    }

    @GetMapping("/employees/{id}/attendance")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_READ + "')")
    public List<Attendance> history(@PathVariable Long id, @RequestParam(defaultValue = "30") int days) {
        scoped(id);
        return attendance.findByEmployeeIdAndDateBetweenOrderByDateDesc(id, LocalDate.now().minusDays(days), LocalDate.now());
    }

    // ───── Leave ─────
    @GetMapping("/leave-requests")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_READ + "')")
    public List<LeaveRequest> listLeaves(@RequestParam(required = false) Enums.LeaveStatus status,
                                         @RequestParam(defaultValue = "false") boolean mine) {
        if (mine || !Current.has(Perms.STAFF_MANAGE)) {
            Long emp = myEmployeeId();
            return emp == null ? List.of() : leaves.findByEmployeeIdOrderByCreatedAtDesc(emp);
        }
        return (status == null ? leaves.findAllByOrderByCreatedAtDesc() : leaves.findByStatusOrderByCreatedAtDesc(status))
                .stream().filter(l -> visible(l.getEmployee())).toList();
    }

    /** Staff apply for their own leave; managers may record leave for anyone. */
    @PostMapping("/leave-requests")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_READ + "')")
    @Transactional
    public LeaveRequest apply(@Valid @RequestBody LeaveCreate r) {
        Long empId = r.employeeId();
        if (empId == null || !Current.has(Perms.STAFF_MANAGE)) empId = myEmployeeId();
        if (empId == null) throw ApiException.bad("Your user account is not linked to an employee record");
        if (r.toDate().isBefore(r.fromDate())) throw ApiException.bad("End date is before start date");
        final Long employeeId = empId;
        boolean clash = leaves.overlapping(r.fromDate(), r.toDate()).stream()
                .anyMatch(l -> l.getEmployee().getId().equals(employeeId) && l.getStatus() != Enums.LeaveStatus.REJECTED);
        if (clash) throw ApiException.conflict("Overlaps an existing leave request");
        LeaveRequest l = new LeaveRequest();
        l.setEmployee(Current.has(Perms.STAFF_MANAGE) ? scoped(employeeId) : find(employeeId));
        l.setType(r.type());
        l.setFromDate(r.fromDate());
        l.setToDate(r.toDate());
        l.setReason(r.reason());
        return leaves.save(l);
    }

    @PatchMapping("/leave-requests/{id}/decision")
    @PreAuthorize("hasAuthority('" + Perms.STAFF_MANAGE + "')")
    @Transactional
    public LeaveRequest decide(@PathVariable Long id, @Valid @RequestBody LeaveDecision r) {
        LeaveRequest l = leaves.findById(id).orElseThrow(() -> ApiException.notFound("Leave request"));
        if (!visible(l.getEmployee())) throw ApiException.forbidden("This person belongs to another section");
        if (l.getStatus() != Enums.LeaveStatus.PENDING) throw ApiException.bad("Already decided");
        if (r.status() == Enums.LeaveStatus.PENDING) throw ApiException.bad("Choose approve or reject");
        l.setStatus(r.status());
        l.setDecidedBy(Current.username());
        l.setDecidedAt(LocalDateTime.now());
        return l;
    }

    private Long myEmployeeId() {
        return users.findById(Current.principal().id()).map(User::getEmployee).map(Employee::getId).orElse(null);
    }

    private Employee find(Long id) {
        return employees.findById(id).orElseThrow(() -> ApiException.notFound("Employee"));
    }
}
