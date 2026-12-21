package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.common.Perms;
import com.hms.common.Sections;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.AuthService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.*;

/** Users, roles & permissions, departments, wards & beds, audit log. */
@RestController
@RequestMapping("/api")
@RequiredArgsConstructor
public class AdminController {
    private final UserRepo users;
    private final RoleRepo roles;
    private final EmployeeRepo employees;
    private final DepartmentRepo departments;
    private final WardRepo wards;
    private final BedRepo beds;
    private final AuditLogRepo auditLogs;
    private final RefreshTokenRepo refreshTokens;
    private final PasswordEncoder encoder;

    // ───── Users ─────
    public record UserRequest(@NotBlank @Size(min = 3, max = 60) String username, @NotBlank String fullName,
                              @NotNull Long roleId, Long employeeId, String password, Boolean active) {}
    public record ResetPasswordRequest(@NotBlank String newPassword) {}

    @GetMapping("/users")
    @PreAuthorize("hasAuthority('" + Perms.USER_MANAGE + "')")
    public List<User> listUsers() {
        // Super Administrator: everyone. Section administrators: the users of their own section only.
        return users.findAll(org.springframework.data.domain.Sort.by("username")).stream()
                .filter(u -> Sections.canSeeRole(u.getRole().getName())).toList();
    }

    /** The sections of the Admin area and which roles belong to each (only the caller's own section for a section administrator). */
    @GetMapping("/sections")
    public Map<String, Object> sections() {
        String mine = Sections.mine();
        List<Map<String, Object>> list = new ArrayList<>();
        Sections.ROLES.forEach((key, roleNames) -> {
            if (mine != null && !mine.equals(key)) return;
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("key", key);
            m.put("title", Sections.TITLES.get(key));
            m.put("roles", roleNames);
            m.put("adminRole", Sections.ADMIN_OF.entrySet().stream().filter(e -> e.getValue().equals(key)).map(Map.Entry::getKey).findFirst().orElse(null));
            list.add(m);
        });
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("mine", mine);
        out.put("superAdmin", mine == null);
        out.put("sections", list);
        out.put("sectionAdminRoles", Sections.SECTION_ADMIN_ROLES);
        out.put("patientManagerRole", Sections.PATIENT_MANAGER);
        return out;
    }

    private User scoped(Long id) {
        User u = users.findById(id).orElseThrow(() -> ApiException.notFound("User"));
        if (!Sections.canManageRole(u.getRole().getName()))
            throw ApiException.forbidden(Sections.superAdmin() ? "Not allowed" : "Only the Super Administrator can manage this account");
        return u;
    }

    @PostMapping("/users")
    @PreAuthorize("hasAuthority('" + Perms.USER_MANAGE + "')")
    @Transactional
    public User createUser(@Valid @RequestBody UserRequest r) {
        if (users.existsByUsername(r.username().trim())) throw ApiException.conflict("Username already taken");
        AuthService.checkPasswordStrength(r.password());
        User u = new User();
        u.setUsername(r.username().trim());
        u.setPasswordHash(encoder.encode(r.password()));
        u.setMustChangePassword(true);
        apply(u, r);
        return users.save(u);
    }

    @PutMapping("/users/{id}")
    @PreAuthorize("hasAuthority('" + Perms.USER_MANAGE + "')")
    @Transactional
    public User updateUser(@PathVariable Long id, @Valid @RequestBody UserRequest r) {
        User u = scoped(id);
        if (!u.getUsername().equals(r.username().trim()) && users.existsByUsername(r.username().trim()))
            throw ApiException.conflict("Username already taken");
        if (u.getId().equals(Current.principal().id()) && Boolean.FALSE.equals(r.active()))
            throw ApiException.bad("You cannot disable your own account");
        u.setUsername(r.username().trim());
        apply(u, r);
        if (!u.isActive()) refreshTokens.revokeAll(u.getId());
        return u;
    }

    private void apply(User u, UserRequest r) {
        Role role = roles.findById(r.roleId()).orElseThrow(() -> ApiException.notFound("Role"));
        if (!Sections.canManageRole(role.getName()))
            throw ApiException.forbidden("You can only give roles of your own section");
        // Patient logins belong to a patient record and are made from the patient's page, not here
        if ("PATIENT".equals(role.getName()) && u.getPatient() == null)
            throw ApiException.bad("Create patient logins from the patient's record (Patients > open patient > Portal login)");
        if (u.getPatient() != null && !"PATIENT".equals(role.getName()))
            throw ApiException.bad("This login belongs to a patient and cannot be given a staff role");
        u.setFullName(r.fullName());
        u.setRole(role);
        Employee emp = r.employeeId() == null ? null : employees.findById(r.employeeId()).orElseThrow(() -> ApiException.notFound("Employee"));
        if (emp != null) Sections.check(emp.getSection());
        u.setEmployee(emp);
        if (r.active() != null) u.setActive(r.active());
    }

    @PostMapping("/users/{id}/reset-password")
    @PreAuthorize("hasAuthority('" + Perms.USER_MANAGE + "')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void resetPassword(@PathVariable Long id, @Valid @RequestBody ResetPasswordRequest r) {
        User u = scoped(id);
        AuthService.checkPasswordStrength(r.newPassword());
        u.setPasswordHash(encoder.encode(r.newPassword()));
        u.setMustChangePassword(true);
        u.setLockedUntil(null);
        u.setFailedLoginCount(0);
        refreshTokens.revokeAll(id);
    }

    @PostMapping("/users/{id}/unlock")
    @PreAuthorize("hasAuthority('" + Perms.USER_MANAGE + "')")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Transactional
    public void unlock(@PathVariable Long id) {
        User u = scoped(id);
        u.setLockedUntil(null);
        u.setFailedLoginCount(0);
    }

    // ───── Roles ─────
    public record RolePermissionsRequest(@NotNull Set<String> permissions) {}

    @GetMapping("/roles")
    public List<Role> listRoles() {
        // Section administrators only see (and can give) the roles of their own section
        return roles.findAll(org.springframework.data.domain.Sort.by("id")).stream()
                .filter(r -> Sections.superAdmin() || Sections.canManageRole(r.getName())).toList();
    }

    @GetMapping("/roles/permissions")
    public List<String> allPermissions() {
        return Perms.ALL;
    }

    @PutMapping("/roles/{id}/permissions")
    @PreAuthorize("hasAuthority('" + Perms.USER_MANAGE + "')")
    @Transactional
    public Role setPermissions(@PathVariable Long id, @Valid @RequestBody RolePermissionsRequest r) {
        if (!Sections.superAdmin()) throw ApiException.forbidden("Only the Super Administrator can change role permissions");
        Role role = roles.findById(id).orElseThrow(() -> ApiException.notFound("Role"));
        if ("ADMIN".equals(role.getName())) throw ApiException.bad("Super Administrator permissions cannot be reduced");
        if ("PATIENT".equals(role.getName())) throw ApiException.bad("Patients only use the patient portal and cannot be given staff permissions");
        Set<String> valid = new HashSet<>(r.permissions());
        valid.retainAll(Perms.ALL);
        // Registering, updating and deleting patients belongs to the reception desk (and the administrator) only
        if (!List.of("RECEPTIONIST", Sections.PATIENT_MANAGER).contains(role.getName())) valid.remove(Perms.PATIENT_WRITE);
        // Staff members are visible to administrators only (section administrators: their own section)
        if (!Sections.SECTION_ADMIN_ROLES.contains(role.getName()))
            valid.removeAll(List.of(Perms.STAFF_READ, Perms.STAFF_MANAGE, Perms.REPORT_STAFF, Perms.RECRUIT_MANAGE));
        role.getPermissions().clear();
        role.getPermissions().addAll(valid);
        return role;
    }

    // ───── Departments ─────
    public record DepartmentRequest(@NotBlank @Size(max = 20) String code, @NotBlank String name, String description) {}

    @GetMapping("/departments")
    public List<Department> listDepartments() {
        return departments.findAllByOrderByNameAsc();
    }

    @PostMapping("/departments")
    @PreAuthorize("hasAuthority('" + Perms.DEPARTMENT_MANAGE + "')")
    public Department createDepartment(@Valid @RequestBody DepartmentRequest r) {
        Department d = new Department();
        d.setCode(r.code().trim().toUpperCase());
        d.setName(r.name());
        d.setDescription(r.description());
        return departments.save(d);
    }

    @PutMapping("/departments/{id}")
    @PreAuthorize("hasAuthority('" + Perms.DEPARTMENT_MANAGE + "')")
    @Transactional
    public Department updateDepartment(@PathVariable Long id, @Valid @RequestBody DepartmentRequest r) {
        Department d = departments.findById(id).orElseThrow(() -> ApiException.notFound("Department"));
        d.setCode(r.code().trim().toUpperCase());
        d.setName(r.name());
        d.setDescription(r.description());
        return d;
    }

    // ───── Wards & beds ─────
    public record WardRequest(@NotBlank String name, @NotBlank String type, Long departmentId,
                              @NotNull @DecimalMin("0") BigDecimal dailyRate, @Min(0) @Max(200) Integer bedCount) {}
    public record BedRequest(@NotBlank String bedNo) {}
    public record BedStatusRequest(@NotNull Enums.BedStatus status) {}

    @GetMapping("/wards")
    public List<Map<String, Object>> listWards() {
        List<Bed> all = beds.findAllByOrderByWardNameAscBedNoAsc();
        List<Map<String, Object>> out = new ArrayList<>();
        for (Ward w : wards.findAllByOrderByNameAsc()) {
            List<Bed> wb = all.stream().filter(b -> b.getWard().getId().equals(w.getId())).toList();
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", w.getId());
            m.put("name", w.getName());
            m.put("type", w.getType());
            m.put("department", w.getDepartment());
            m.put("dailyRate", w.getDailyRate());
            m.put("totalBeds", wb.size());
            m.put("availableBeds", wb.stream().filter(b -> b.getStatus() == Enums.BedStatus.AVAILABLE).count());
            out.add(m);
        }
        return out;
    }

    @PostMapping("/wards")
    @PreAuthorize("hasAuthority('" + Perms.DEPARTMENT_MANAGE + "')")
    @Transactional
    public Ward createWard(@Valid @RequestBody WardRequest r) {
        Ward w = new Ward();
        applyWard(w, r);
        wards.save(w);
        int n = r.bedCount() == null ? 0 : r.bedCount();
        for (int i = 1; i <= n; i++) {
            Bed b = new Bed();
            b.setWard(w);
            b.setBedNo(String.format("%s-%02d", w.getName().replaceAll("[^A-Za-z0-9]", "").toUpperCase().substring(0, Math.min(3, w.getName().replaceAll("[^A-Za-z0-9]", "").length())), i));
            beds.save(b);
        }
        return w;
    }

    @PutMapping("/wards/{id}")
    @PreAuthorize("hasAuthority('" + Perms.DEPARTMENT_MANAGE + "')")
    @Transactional
    public Ward updateWard(@PathVariable Long id, @Valid @RequestBody WardRequest r) {
        Ward w = wards.findById(id).orElseThrow(() -> ApiException.notFound("Ward"));
        applyWard(w, r);
        return w;
    }

    private void applyWard(Ward w, WardRequest r) {
        w.setName(r.name());
        w.setType(r.type());
        w.setDailyRate(r.dailyRate());
        w.setDepartment(r.departmentId() == null ? null : departments.findById(r.departmentId()).orElseThrow(() -> ApiException.notFound("Department")));
    }

    @GetMapping("/beds")
    @PreAuthorize("hasAuthority('" + Perms.ADMISSION_READ + "')")
    public List<Bed> listBeds(@RequestParam(required = false) Long wardId) {
        return wardId == null ? beds.findAllByOrderByWardNameAscBedNoAsc() : beds.findByWardIdOrderByBedNoAsc(wardId);
    }

    @PostMapping("/wards/{id}/beds")
    @PreAuthorize("hasAuthority('" + Perms.DEPARTMENT_MANAGE + "')")
    public Bed addBed(@PathVariable Long id, @Valid @RequestBody BedRequest r) {
        Bed b = new Bed();
        b.setWard(wards.findById(id).orElseThrow(() -> ApiException.notFound("Ward")));
        b.setBedNo(r.bedNo().trim().toUpperCase());
        return beds.save(b);
    }

    @PatchMapping("/beds/{id}/status")
    @PreAuthorize("hasAuthority('" + Perms.ADMISSION_WRITE + "')")
    @Transactional
    public Bed setBedStatus(@PathVariable Long id, @Valid @RequestBody BedStatusRequest r) {
        Bed b = beds.findById(id).orElseThrow(() -> ApiException.notFound("Bed"));
        if (b.getStatus() == Enums.BedStatus.OCCUPIED || r.status() == Enums.BedStatus.OCCUPIED)
            throw ApiException.bad("Occupied beds change only through admission, transfer or discharge");
        b.setStatus(r.status());
        return b;
    }

    // ───── Audit log ─────
    @GetMapping("/audit-logs")
    @PreAuthorize("hasAuthority('" + Perms.AUDIT_READ + "')")
    public Page<AuditLog> audit(@RequestParam(required = false) String username,
                                @RequestParam(required = false) String entity,
                                @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                                @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                                @RequestParam(defaultValue = "0") int page,
                                @RequestParam(defaultValue = "50") int size) {
        LocalDate f = from == null ? LocalDate.now().minusDays(30) : from;
        LocalDate t = to == null ? LocalDate.now() : to;
        return auditLogs.search(blank(username), blank(entity), f.atStartOfDay(), t.plusDays(1).atStartOfDay(),
                PageRequest.of(page, Math.min(size, 200)));
    }

    static String blank(String s) {
        return s == null || s.isBlank() ? null : s.trim();
    }
}
