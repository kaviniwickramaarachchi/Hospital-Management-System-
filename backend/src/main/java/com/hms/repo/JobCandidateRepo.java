package com.hms.repo;

import com.hms.domain.JobCandidate;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;

public interface JobCandidateRepo extends JpaRepository<JobCandidate, Long> {
    List<JobCandidate> findByVacancyIdOrderByCreatedAtDesc(Long vacancyId);
    List<JobCandidate> findAllByOrderByCreatedAtDesc();
}
