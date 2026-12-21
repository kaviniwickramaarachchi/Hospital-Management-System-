package com.hms.domain;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity
@Table(name = "prescription_items")
@Getter
@Setter
public class PrescriptionItem extends BaseEntity {
    @JsonIgnore
    @ManyToOne(optional = false)
    @JoinColumn(name = "prescription_id")
    private Prescription prescription;

    @ManyToOne(optional = false)
    @JoinColumn(name = "medicine_id")
    private Medicine medicine;

    @Column(nullable = false, length = 50)
    private String dose;

    @Column(nullable = false, length = 30)
    private String frequency;

    @Column(name = "duration_days", nullable = false)
    private int durationDays;

    @Column(nullable = false)
    private int quantity;

    @Column(name = "dispensed_qty", nullable = false)
    private int dispensedQty = 0;

    private String instructions;
}
