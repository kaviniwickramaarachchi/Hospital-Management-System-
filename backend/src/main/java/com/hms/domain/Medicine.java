package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.math.BigDecimal;

@Entity
@Table(name = "medicines")
@Getter
@Setter
public class Medicine extends BaseEntity {
    @Column(nullable = false, unique = true, length = 20)
    private String code;

    @Column(name = "generic_name", nullable = false)
    private String genericName;

    @Column(name = "brand_name")
    private String brandName;

    @Column(nullable = false, length = 30)
    private String form;

    @Column(length = 30)
    private String strength;

    @Column(name = "unit_price", nullable = false, precision = 12, scale = 2)
    private BigDecimal unitPrice;

    @Column(name = "reorder_level", nullable = false)
    private int reorderLevel = 0;

    private boolean active = true;

    /** Filled in by the service from non-expired batches; not stored. */
    @Transient
    private Integer stockOnHand;

    public String getDisplayName() {
        return genericName + (strength != null ? " " + strength : "") + " (" + form + ")";
    }
}
