package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDateTime;

@Entity
@Table(name = "appointments", indexes = @Index(name = "idx_appt_doctor_start", columnList = "doctor_id,start_at"))
@Getter
@Setter
public class Appointment extends BaseEntity {
    @ManyToOne(optional = false)
    @JoinColumn(name = "patient_id")
    private Patient patient;

    @ManyToOne(optional = false)
    @JoinColumn(name = "doctor_id")
    private Doctor doctor;

    @Column(name = "start_at", nullable = false)
    private LocalDateTime startAt;

    @Column(name = "end_at", nullable = false)
    private LocalDateTime endAt;

    @Column(name = "token_no")
    private Integer tokenNo;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private Enums.AppointmentStatus status = Enums.AppointmentStatus.BOOKED;

    private String reason;

    @Column(name = "cancel_reason")
    private String cancelReason;

    @Column(name = "rescheduled_count")
    private int rescheduledCount = 0;

    @Column(name = "booked_by", length = 60)
    private String bookedBy;
}
