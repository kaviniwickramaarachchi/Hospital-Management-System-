package com.hms.service;

import com.hms.common.ApiException;
import com.hms.common.Current;
import com.hms.domain.Doctor;
import com.hms.repo.DoctorRepo;
import com.hms.repo.UserRepo;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.Optional;

@Service
@RequiredArgsConstructor
public class DoctorService {
    private final DoctorRepo doctors;
    private final UserRepo users;

    public Doctor get(Long id) {
        return doctors.findById(id).orElseThrow(() -> ApiException.notFound("Doctor"));
    }

    /** The doctor profile of the signed-in user, if they are a doctor. */
    public Optional<Doctor> current() {
        var p = Current.principal();
        if (p == null) return Optional.empty();
        return users.findById(p.id())
                .filter(u -> u.getEmployee() != null)
                .flatMap(u -> doctors.findByEmployeeId(u.getEmployee().getId()));
    }
}
