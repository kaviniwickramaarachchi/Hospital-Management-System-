package com.hms.repo;

import com.hms.domain.JobVacancy;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface JobVacancyRepo extends JpaRepository<JobVacancy, Long> {
    List<JobVacancy> findAllByOrderByCreatedAtDesc();
    List<JobVacancy> findBySectionOrderByCreatedAtDesc(String section);
}
