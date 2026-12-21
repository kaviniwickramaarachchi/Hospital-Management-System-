package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Perms;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.AuthService;
import com.hms.service.DoctorService;
import com.hms.service.SequenceService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.time.*;
import java.util.*;

@RestController
@RequestMapping("/api/doctors")
@RequiredArgsConstructor
public class DoctorController {
    private final DoctorRepo doctors;
    private final DoctorService doctorService;
    private final DoctorScheduleRepo schedules;
    private final EmployeeRepo employees;
    private final DepartmentRepo departments;
    private final AppointmentRepo appointments;
    private final UserRepo users;
    private final RoleRepo roles;
    private final SequenceService seq;
    private final PasswordEncoder encoder;

    public record DoctorRequest(
            @NotBlank String firstName, @NotBlank String lastName, String nic, String phone, @Email String email,
            @NotNull Long departmentId, @NotBlank String specialization, @NotBlank String licenseNo,
            @NotNull @DecimalMin("0") BigDecimal consultationFee, Boolean active,
            String username, String password) {}

    public record ScheduleEntry(@Min(1) @Max(7) int dayOfWeek, @NotNull LocalTime startTime, @NotNull LocalTime endTime,
                                @Min(5) @Max(120) int slotMinutes) {}

    @GetMapping
    public List<Doctor> list(@RequestParam(required = false) Long departmentId,
                             @RequestParam(defaultValue = "false") boolean includeInactive) {
        return doctors.findAll().stream()
                .filter(d -> includeInactive || d.isActive())
                .filter(d -> departmentId == null || d.getDepartment().getId().equals(departmentId))
                .sorted(Comparator.comparing(d -> d.getEmployee().getFirstName()))
                .toList();
    }

    @GetMapping("/me")
    public Doctor me() {
        return doctorService.current().orElseThrow(() -> ApiException.notFound("Doctor profile for this user"));
    }

    @GetMapping("/{id}")
    public Doctor get(@PathVariable Long id) {
        return doctorService.get(id);
    }

    @PostMapping
    @PreAuthorize("hasAuthority('" + Perms.DOCTOR_MANAGE + "')")
    @Transactional
    public Doctor create(@Valid @RequestBody DoctorRequest r) {
        if (doctors.existsByLicenseNo(r.licenseNo().trim())) throw ApiException.conflict("License number already registered");
        Employee e = new Employee();
        e.setEmployeeNo(seq.next("employee", "EMP-"));
        e.setDesignation("Doctor");
        e.setJoinDate(LocalDate.now());
        e.setSection(com.hms.common.Sections.MEDICAL);
        Doctor d = new Doctor();
        d.setEmployee(e);
        apply(d, r);
        employees.save(e);
        doctors.save(d);

        if (r.username() != null && !r.username().isBlank()) {
            if (users.existsByUsername(r.username().trim())) throw ApiException.conflict("Username already taken");
            AuthService.checkPasswordStrength(r.password());
            User u = new User();
            u.setUsername(r.username().trim());
            u.setFullName(d.getName());
            u.setPasswordHash(encoder.encode(r.password()));
            u.setRole(roles.findByName("DOCTOR").orElseThrow());
            u.setEmployee(e);
            u.setMustChangePassword(true);
            users.save(u);
        }
        return d;
    }

    @PutMapping("/{id}")
    @PreAuthorize("hasAuthority('" + Perms.DOCTOR_MANAGE + "')")
    @Transactional
    public Doctor update(@PathVariable Long id, @Valid @RequestBody DoctorRequest r) {
        Doctor d = doctorService.get(id);
        if (!d.getLicenseNo().equals(r.licenseNo().trim()) && doctors.existsByLicenseNo(r.licenseNo().trim()))
            throw ApiException.conflict("License number already registered");
        apply(d, r);
        return d;
    }

    private void apply(Doctor d, DoctorRequest r) {
        Employee e = d.getEmployee();
        e.setFirstName(r.firstName().trim());
        e.setLastName(r.lastName().trim());
        e.setNic(r.nic() == null || r.nic().isBlank() ? null : r.nic().trim());
        e.setPhone(r.phone());
        e.setEmail(r.email());
        Department dept = departments.findById(r.departmentId()).orElseThrow(() -> ApiException.notFound("Department"));
        e.setDepartment(dept);
        d.setDepartment(dept);
        d.setSpecialization(r.specialization());
        d.setLicenseNo(r.licenseNo().trim());
        d.setConsultationFee(r.consultationFee());
        if (r.active() != null) d.setActive(r.active());
    }

    @GetMapping("/{id}/schedule")
    public List<DoctorSchedule> schedule(@PathVariable Long id) {
        return schedules.findByDoctorIdOrderByDayOfWeekAscStartTimeAsc(id);
    }

    /** Replaces the doctor's weekly schedule. */
    @PutMapping("/{id}/schedule")
    @PreAuthorize("hasAuthority('" + Perms.DOCTOR_MANAGE + "')")
    @Transactional
    public List<DoctorSchedule> setSchedule(@PathVariable Long id, @RequestBody List<@Valid ScheduleEntry> entries) {
        Doctor d = doctorService.get(id);
        for (ScheduleEntry s : entries) {
            if (!s.endTime().isAfter(s.startTime())) throw ApiException.bad("End time must be after start time");
        }
        schedules.deleteByDoctorId(id);
        schedules.flush();
        List<DoctorSchedule> out = new ArrayList<>();
        for (ScheduleEntry s : entries) {
            DoctorSchedule ds = new DoctorSchedule();
            ds.setDoctor(d);
            ds.setDayOfWeek(s.dayOfWeek());
            ds.setStartTime(s.startTime());
            ds.setEndTime(s.endTime());
            ds.setSlotMinutes(s.slotMinutes());
            out.add(schedules.save(ds));
        }
        return out;
    }

    /** Bookable time slots for a date, from the weekly schedule minus existing bookings. */
    @GetMapping("/{id}/slots")
    public List<Map<String, Object>> slots(@PathVariable Long id,
                                           @RequestParam @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate date) {
        doctorService.get(id);
        List<Appointment> booked = appointments.search(date.atStartOfDay(), date.plusDays(1).atStartOfDay(), id, null).stream()
                .filter(a -> a.getStatus() != Enums.AppointmentStatus.CANCELLED && a.getStatus() != Enums.AppointmentStatus.NO_SHOW)
                .toList();
        List<Map<String, Object>> out = new ArrayList<>();
        LocalDateTime now = LocalDateTime.now();
        for (DoctorSchedule s : schedules.findByDoctorIdAndDayOfWeek(id, date.getDayOfWeek().getValue())) {
            for (LocalTime t = s.getStartTime(); !t.plusMinutes(s.getSlotMinutes()).isAfter(s.getEndTime()); t = t.plusMinutes(s.getSlotMinutes())) {
                LocalDateTime start = date.atTime(t), end = start.plusMinutes(s.getSlotMinutes());
                boolean taken = booked.stream().anyMatch(a -> a.getStartAt().isBefore(end) && a.getEndAt().isAfter(start));
                Map<String, Object> m = new LinkedHashMap<>();
                m.put("start", start.toString());
                m.put("end", end.toString());
                m.put("available", !taken && start.isAfter(now));
                out.add(m);
                if (t.plusMinutes(s.getSlotMinutes()).isBefore(t)) break; // midnight wrap guard
            }
        }
        return out;
    }
}
