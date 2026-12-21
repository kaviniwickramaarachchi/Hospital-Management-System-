package com.hms.domain;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.math.BigDecimal;

@Entity
@Table(name = "invoice_items", indexes = @Index(name = "idx_item_source", columnList = "source_type,source_ref"))
@Getter
@Setter
public class InvoiceItem extends BaseEntity {
    @JsonIgnore
    @ManyToOne(optional = false)
    @JoinColumn(name = "invoice_id")
    private Invoice invoice;

    @Enumerated(EnumType.STRING)
    @Column(name = "source_type", length = 20, nullable = false)
    private Enums.ChargeSource sourceType;

    @Column(name = "source_ref", length = 40)
    private String sourceRef;

    @Column(nullable = false)
    private String description;

    @Column(nullable = false)
    private int qty = 1;

    @Column(name = "unit_price", nullable = false, precision = 12, scale = 2)
    private BigDecimal unitPrice;

    @Column(nullable = false, precision = 12, scale = 2)
    private BigDecimal amount;
}
