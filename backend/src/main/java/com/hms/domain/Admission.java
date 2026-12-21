package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDateTime;

@Entity
@Table(name = "admissions")
@Getter
@Setter
public class Admission extends BaseEntity {
    @Column(name = "admission_no", nullable = false, unique = true, length = 20)
    private String admissionNo;

    @ManyToOne(optional = false)
    @JoinColumn(name = "patient_id")
    private Patient patient;

    @ManyToOne(optional = false)
    @JoinColumn(name = "doctor_id")
    private Doctor doctor;

    @ManyToOne(optional = false)
    @JoinColumn(name = "bed_id")
    private Bed bed;

    @Column(name = "admitted_at", nullable = false)
    private LocalDateTime admittedAt;

    /** Start of the stay in the current bed; bed charges are billed per bed segment. */
    @Column(name = "bed_since", nullable = false)
    private LocalDateTime bedSince;

    @Column(name = "discharged_at")
    private LocalDateTime dischargedAt;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private Enums.AdmissionStatus status = Enums.AdmissionStatus.ADMITTED;

    @Column(length = 500)
    private String reason;

    @Column(name = "discharge_summary", length = 2000)
    private String dischargeSummary;
}
