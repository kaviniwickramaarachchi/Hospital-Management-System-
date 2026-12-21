package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "prescriptions")
@Getter
@Setter
public class Prescription extends BaseEntity {
    @Column(name = "prescription_no", nullable = false, unique = true, length = 20)
    private String prescriptionNo;

    @com.fasterxml.jackson.annotation.JsonIgnoreProperties({"patient", "doctor", "appointment", "admission", "notes", "treatmentPlan"})
    @ManyToOne(optional = false)
    @JoinColumn(name = "encounter_id")
    private Encounter encounter;

    @ManyToOne(optional = false)
    @JoinColumn(name = "patient_id")
    private Patient patient;

    @ManyToOne(optional = false)
    @JoinColumn(name = "doctor_id")
    private Doctor doctor;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private Enums.PrescriptionStatus status = Enums.PrescriptionStatus.PENDING;

    @OneToMany(mappedBy = "prescription", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @OrderBy("id")
    private List<PrescriptionItem> items = new ArrayList<>();
}
