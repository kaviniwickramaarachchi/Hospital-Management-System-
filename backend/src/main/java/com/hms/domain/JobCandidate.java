package com.hms.domain;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDateTime;

/**
 * Someone who applied for a vacancy. Status: NEW, SHORTLISTED, INTERVIEW (invited), OFFERED, HIRED, REJECTED.
 */
@Entity
@Table(name = "job_candidates")
@Getter
@Setter
public class JobCandidate extends BaseEntity {
    @ManyToOne(optional = false)
    @JoinColumn(name = "vacancy_id")
    private JobVacancy vacancy;

    @Column(name = "full_name", nullable = false, length = 120)
    private String fullName;

    @Column(length = 20)
    private String phone;

    @Column(length = 120)
    private String email;

    @Column(name = "cv_file_name")
    private String cvFileName;

    @JsonIgnore
    @Column(name = "cv_stored_name", length = 80)
    private String cvStoredName;

    @Column(name = "cv_content_type", length = 100)
    private String cvContentType;

    @Column(name = "review_notes", columnDefinition = "TEXT")
    private String reviewNotes;

    private Integer rating;

    @Column(nullable = false, length = 20)
    private String status = "NEW";

    @Column(name = "interview_at")
    private LocalDateTime interviewAt;

    @Column(name = "interview_location", length = 160)
    private String interviewLocation;

    @Column(name = "contacted_at")
    private LocalDateTime contactedAt;

    @ManyToOne
    @JoinColumn(name = "employee_id")
    private Employee employee;
}