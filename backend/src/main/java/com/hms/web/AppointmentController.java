package com.hms.web;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.common.Perms;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.DoctorService;
import jakarta.validation.Valid;
import jakarta.validation.constraints.*;
import lombok.RequiredArgsConstructor;
import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.*;

import java.time.*;
import java.util.*;

import static com.hms.domain.Enums.AppointmentStatus.*;

@RestController
@RequestMapping("/api/appointments")
@RequiredArgsConstructor
public class AppointmentController {
    private final AppointmentRepo appointments;
    private final PatientRepo patients;
    private final DoctorService doctorService;
    private final DoctorScheduleRepo schedules;

    public record BookRequest(@NotNull Long patientId, @NotNull Long doctorId, @NotNull LocalDateTime startAt,
                              @Min(5) @Max(240) Integer durationMinutes, String reason) {}
    public record RescheduleRequest(@NotNull LocalDateTime startAt, Long doctorId) {}
    public record CancelRequest(@NotBlank String reason) {}
    public record StatusRequest(@NotNull Enums.AppointmentStatus status) {}

    @GetMapping
    @PreAuthorize("hasAuthority('" + Perms.APPOINTMENT_READ + "')")
    public List<Appointment> list(@RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
                                  @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
                                  @RequestParam(required = false) Long doctorId,
                                  @RequestParam(required = false) Enums.AppointmentStatus status,
                                  @RequestParam(defaultValue = "false") boolean mine) {
        LocalDate f = from == null ? LocalDate.now() : from;
        LocalDate t = to == null ? f : to;
        if (mine) doctorId = doctorService.current().map(Doctor::getId).orElse(-1L);
        return appointments.search(f.atStartOfDay(), t.plusDays(1).atStartOfDay(), doctorId, status);
    }

    @GetMapping("/{id}")
    @PreAuthorize("hasAuthority('" + Perms.APPOINTMENT_READ + "')")
    public Appointment get(@PathVariable Long id) {
        return find(id);
    }

    @PostMapping
    @PreAuthorize("hasAuthority('" + Perms.APPOINTMENT_WRITE + "')")
    @Transactional
    public Appointment book(@Valid @RequestBody BookRequest r) {
        Patient p = patients.findById(r.patientId()).orElseThrow(() -> ApiException.notFound("Patient"));
        Doctor d = doctorService.get(r.doctorId());
        if (!d.isActive()) throw ApiException.bad("This doctor is not accepting appointments");
        int minutes = slotLength(d, r.startAt(), r.durationMinutes());
        Appointment a = new Appointment();
        a.setPatient(p);
        a.setDoctor(d);
        a.setReason(r.reason());
        a.setBookedBy(Current.username());
        place(a, r.startAt(), minutes);
        return appointments.save(a);
    }

    @PatchMapping("/{id}/reschedule")
    @PreAuthorize("hasAuthority('" + Perms.APPOINTMENT_WRITE + "')")
    @Transactional
    public Appointment reschedule(@PathVariable Long id, @Valid @RequestBody RescheduleRequest r) {
        Appointment a = find(id);
        if (a.getStatus() != BOOKED && a.getStatus() != CHECKED_IN)
            throw ApiException.bad("Only booked or checked-in appointments can be rescheduled");
        if (r.doctorId() != null) a.setDoctor(doctorService.get(r.doctorId()));
        int minutes = slotLength(a.getDoctor(), r.startAt(), null);
        place(a, r.startAt(), minutes);
        a.setStatus(BOOKED);
        a.setRescheduledCount(a.getRescheduledCount() + 1);
        return a;
    }

    @PatchMapping("/{id}/cancel")
    @PreAuthorize("hasAuthority('" + Perms.APPOINTMENT_WRITE + "')")
    @Transactional
    public Appointment cancel(@PathVariable Long id, @Valid @RequestBody CancelRequest r) {
        Appointment a = find(id);
        if (a.getStatus() != BOOKED && a.getStatus() != CHECKED_IN)
            throw ApiException.bad("This appointment can no longer be cancelled");
        a.setStatus(CANCELLED);
        a.setCancelReason(r.reason());
        return a;
    }

    /** Status tracking: BOOKED → CHECKED_IN → IN_CONSULTATION → COMPLETED, or NO_SHOW. */
    @PatchMapping("/{id}/status")
    @PreAuthorize("hasAuthority('" + Perms.APPOINTMENT_WRITE + "') or hasAuthority('" + Perms.EMR_WRITE + "')")
    @Transactional
    public Appointment status(@PathVariable Long id, @Valid @RequestBody StatusRequest r) {
        Appointment a = find(id);
        Map<Enums.AppointmentStatus, Set<Enums.AppointmentStatus>> allowed = Map.of(
                BOOKED, Set.of(CHECKED_IN, NO_SHOW),
                CHECKED_IN, Set.of(IN_CONSULTATION, NO_SHOW, BOOKED),
                IN_CONSULTATION, Set.of(COMPLETED));
        if (!allowed.getOrDefault(a.getStatus(), Set.of()).contains(r.status()))
            throw ApiException.bad("Cannot change status from " + a.getStatus() + " to " + r.status());
        a.setStatus(r.status());
        return a;
    }

    private int slotLength(Doctor d, LocalDateTime start, Integer requested) {
        if (requested != null) return requested;
        return schedules.findByDoctorIdAndDayOfWeek(d.getId(), start.getDayOfWeek().getValue()).stream()
                .filter(s -> !start.toLocalTime().isBefore(s.getStartTime()) && start.toLocalTime().isBefore(s.getEndTime()))
                .map(DoctorSchedule::getSlotMinutes).findFirst().orElse(15);
    }

    private void place(Appointment a, LocalDateTime start, int minutes) {
        if (start.isBefore(LocalDateTime.now().minusMinutes(5))) throw ApiException.bad("Appointment time is in the past");
        LocalDateTime end = start.plusMinutes(minutes);
        List<DoctorSchedule> day = schedules.findByDoctorIdAndDayOfWeek(a.getDoctor().getId(), start.getDayOfWeek().getValue());
        boolean inSchedule = day.stream().anyMatch(s -> !start.toLocalTime().isBefore(s.getStartTime()) && !end.toLocalTime().isAfter(s.getEndTime()));
        if (!inSchedule) throw ApiException.bad(a.getDoctor().getName() + " is not available at that time");
        if (!appointments.overlapping(a.getDoctor().getId(), start, end, a.getId()).isEmpty())
            throw ApiException.conflict("That time slot is already booked");
        LocalDate date = start.toLocalDate();
        boolean sameDay = a.getStartAt() != null && a.getStartAt().toLocalDate().equals(date) && a.getTokenNo() != null;
        if (!sameDay) a.setTokenNo(appointments.maxToken(a.getDoctor().getId(), date.atStartOfDay(), date.plusDays(1).atStartOfDay()) + 1);
        a.setStartAt(start);
        a.setEndAt(end);
    }

    private Appointment find(Long id) {
        return appointments.findById(id).orElseThrow(() -> ApiException.notFound("Appointment"));
    }
}
