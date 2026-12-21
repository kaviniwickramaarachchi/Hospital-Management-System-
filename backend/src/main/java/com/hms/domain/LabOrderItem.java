package com.hms.domain;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDateTime;

@Entity
@Table(name = "lab_order_items")
@Getter
@Setter
public class LabOrderItem extends BaseEntity {
    @JsonIgnore
    @ManyToOne(optional = false)
    @JoinColumn(name = "order_id")
    private LabOrder order;

    @ManyToOne(optional = false)
    @JoinColumn(name = "test_id")
    private LabTest test;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private Enums.LabItemStatus status = Enums.LabItemStatus.REQUESTED;

    @Column(name = "sample_id", unique = true, length = 30)
    private String sampleId;

    @Column(name = "collected_at")
    private LocalDateTime collectedAt;

    @Column(name = "collected_by", length = 60)
    private String collectedBy;

    @Column(name = "result_value", length = 200)
    private String resultValue;

    @Enumerated(EnumType.STRING)
    @Column(length = 10)
    private Enums.ResultFlag flag;

    @Column(length = 500)
    private String remarks;

    /** One value per report parameter, as JSON: {"Haemoglobin": "13.2", ...}. */
    @Column(columnDefinition = "TEXT")
    private String results;

    @Column(name = "resulted_by", length = 60)
    private String resultedBy;

    @Column(name = "resulted_at")
    private LocalDateTime resultedAt;

    @Column(name = "verified_by", length = 60)
    private String verifiedBy;

    @Column(name = "verified_at")
    private LocalDateTime verifiedAt;
}
