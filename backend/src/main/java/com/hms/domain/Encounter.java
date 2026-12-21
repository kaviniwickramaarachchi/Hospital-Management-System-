package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.math.BigDecimal;
import java.time.LocalDateTime;

/** One clinical visit: an OPD consultation, an inpatient round or an emergency visit. */
@Entity
@Table(name = "encounters", indexes = @Index(name = "idx_enc_patient", columnList = "patient_id,started_at"))
@Getter
@Setter
public class Encounter extends BaseEntity {
    @ManyToOne(optional = false)
    @JoinColumn(name = "patient_id")
    private Patient patient;

    @ManyToOne(optional = false)
    @JoinColumn(name = "doctor_id")
    private Doctor doctor;

    @OneToOne
    @JoinColumn(name = "appointment_id", unique = true)
    private Appointment appointment;

    @ManyToOne
    @JoinColumn(name = "admission_id")
    private Admission admission;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private Enums.EncounterType type;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private Enums.EncounterStatus status = Enums.EncounterStatus.OPEN;

    @Column(name = "chief_complaint", length = 500)
    private String chiefComplaint;

    // Vitals
    @Column(name = "blood_pressure", length = 15)
    private String bloodPressure;
    private Integer pulse;
    @Column(precision = 4, scale = 1)
    private BigDecimal temperature;
    @Column(precision = 5, scale = 1)
    private BigDecimal weight;
    private Integer spo2;

    @Column(length = 4000)
    private String notes;

    @Column(name = "treatment_plan", length = 2000)
    private String treatmentPlan;

    @Column(name = "started_at", nullable = false)
    private LocalDateTime startedAt;

    @Column(name = "closed_at")
    private LocalDateTime closedAt;
}
