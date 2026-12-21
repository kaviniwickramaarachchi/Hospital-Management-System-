package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.math.BigDecimal;

@Entity
@Table(name = "lab_tests")
@Getter
@Setter
public class LabTest extends BaseEntity {
    @Column(nullable = false, unique = true, length = 20)
    private String code;

    @Column(nullable = false)
    private String name;

    @Column(name = "sample_type", nullable = false, length = 30)
    private String sampleType;

    @Column(length = 20)
    private String unit;

    @Column(name = "reference_range", length = 60)
    private String referenceRange;

    @Column(nullable = false, precision = 12, scale = 2)
    private BigDecimal price;

    private boolean active = true;

    /** Report parameters with units and reference ranges, as JSON (see LabResults.Definition). */
    @Column(columnDefinition = "TEXT")
    private String parameters;
}
