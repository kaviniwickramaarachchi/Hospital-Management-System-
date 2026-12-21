package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity
@Table(name = "beds", uniqueConstraints = @UniqueConstraint(columnNames = {"ward_id", "bed_no"}))
@Getter
@Setter
public class Bed extends BaseEntity {
    @ManyToOne(optional = false)
    @JoinColumn(name = "ward_id")
    private Ward ward;

    @Column(name = "bed_no", nullable = false, length = 20)
    private String bedNo;

    @Enumerated(EnumType.STRING)
    @Column(length = 20, nullable = false)
    private Enums.BedStatus status = Enums.BedStatus.AVAILABLE;
}
