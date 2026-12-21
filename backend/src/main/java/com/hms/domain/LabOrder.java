package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.util.ArrayList;
import java.util.List;

@Entity
@Table(name = "lab_orders")
@Getter
@Setter
public class LabOrder extends BaseEntity {
    @Column(name = "order_no", nullable = false, unique = true, length = 20)
    private String orderNo;

    @ManyToOne(optional = false)
    @JoinColumn(name = "patient_id")
    private Patient patient;

    @Column(name = "encounter_id")
    private Long encounterId;

    @ManyToOne
    @JoinColumn(name = "doctor_id")
    private Doctor doctor;

    @Column(name = "ordered_by", length = 60)
    private String orderedBy;

    @Enumerated(EnumType.STRING)
    @Column(length = 10, nullable = false)
    private Enums.LabPriority priority = Enums.LabPriority.ROUTINE;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private Enums.LabOrderStatus status = Enums.LabOrderStatus.REQUESTED;

    private String notes;

    @OneToMany(mappedBy = "order", cascade = CascadeType.ALL, orphanRemoval = true, fetch = FetchType.EAGER)
    @OrderBy("id")
    private List<LabOrderItem> items = new ArrayList<>();
}
