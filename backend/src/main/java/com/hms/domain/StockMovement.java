package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity
@Table(name = "stock_movements")
@Getter
@Setter
public class StockMovement extends BaseEntity {
    @ManyToOne(optional = false)
    @JoinColumn(name = "batch_id")
    private MedicineBatch batch;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private Enums.StockMovementType type;

    /** Signed: positive in, negative out. */
    @Column(nullable = false)
    private int qty;

    private String reference;

    @Column(name = "done_by", length = 60)
    private String doneBy;
}
