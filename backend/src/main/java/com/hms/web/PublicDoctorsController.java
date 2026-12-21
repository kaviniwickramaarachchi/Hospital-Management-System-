package com.hms.web;

import com.hms.domain.Doctor;
import com.hms.repo.DoctorRepo;
import com.hms.repo.DoctorScheduleRepo;
import lombok.RequiredArgsConstructor;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RestController;

import java.util.Comparator;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Doctors list for the public home page ("Find a specialist"). No login needed, so it only gives what a
 * hospital would publish anyway: name, speciality, department and clinic times. Never phone, NIC, email or pay.
 */
@RestController
@RequiredArgsConstructor
public class PublicDoctorsController {
    private final DoctorRepo doctors;
    private final DoctorScheduleRepo schedules;

    @GetMapping("/api/public/doctors")
    @Transactional(readOnly = true)
    public List<Map<String, Object>> list() {
        return doctors.findByActiveTrue().stream()
                .sorted(Comparator.comparing((Doctor d) -> d.getEmployee().getLastName()))
                .map(this::view).toList();
    }

    private Map<String, Object> view(Doctor d) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id", d.getId());
        m.put("name", "Dr. " + d.getEmployee().getFirstName() + " " + d.getEmployee().getLastName());
        m.put("specialization", d.getSpecialization());
        m.put("department", d.getDepartment() == null ? null : d.getDepartment().getName());
        m.put("clinics", schedules.findByDoctorIdOrderByDayOfWeekAscStartTimeAsc(d.getId()).stream()
                .map(s -> Map.of("day", s.getDayOfWeek(), "start", s.getStartTime().toString(), "end", s.getEndTime().toString()))
                .toList());
        return m;
    }
}