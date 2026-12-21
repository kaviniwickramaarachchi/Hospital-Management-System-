package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;

/** A job opening in one section. Status OPEN or CLOSED. */
@Entity
@Table(name = "job_vacancies")
@Getter
@Setter
public class JobVacancy extends BaseEntity {
    @Column(nullable = false, length = 20)
    private String section;

    @Column(nullable = false, length = 120)
    private String title;

    @ManyToOne
    @JoinColumn(name = "department_id")
    private Department department;

    @Column(nullable = false)
    private int positions = 1;

    @Column(columnDefinition = "TEXT")
    private String description;

    @Column(name = "closing_date")
    private LocalDate closingDate;

    @Column(nullable = false, length = 20)
    private String status = "OPEN";

    @Column(name = "created_by", length = 60)
    private String createdBy;
}