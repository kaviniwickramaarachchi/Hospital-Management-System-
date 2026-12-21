package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

/** Human-readable running numbers (MRN, invoice no, receipt no...). Row-locked on use. */
@Entity
@Table(name = "sequences")
@Getter
@Setter
public class Sequence {
    @Id
    @Column(length = 30)
    private String name;

    @Column(name = "next_value", nullable = false)
    private long nextValue = 1;
}
