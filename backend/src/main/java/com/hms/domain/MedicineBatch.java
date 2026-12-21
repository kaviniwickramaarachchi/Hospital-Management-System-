package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.math.BigDecimal;
import java.time.LocalDate;

@Entity
@Table(name = "medicine_batches", uniqueConstraints = @UniqueConstraint(columnNames = {"medicine_id", "batch_no"}),
        indexes = @Index(name = "idx_batch_expiry", columnList = "expiry_date"))
@Getter
@Setter
public class MedicineBatch extends BaseEntity {
    @ManyToOne(optional = false)
    @JoinColumn(name = "medicine_id")
    private Medicine medicine;

    @Column(name = "batch_no", nullable = false, length = 40)
    private String batchNo;

    @Column(name = "expiry_date", nullable = false)
    private LocalDate expiryDate;

    @Column(name = "qty_on_hand", nullable = false)
    private int qtyOnHand;

    @Column(name = "cost_price", precision = 12, scale = 2)
    private BigDecimal costPrice;

    private String supplier;
}
