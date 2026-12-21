package com.hms.domain;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity
@Table(name = "diagnoses")
@Getter
@Setter
public class Diagnosis extends BaseEntity {
    @JsonIgnore
    @ManyToOne(optional = false)
    @JoinColumn(name = "encounter_id")
    private Encounter encounter;

    @Column(name = "icd10_code", length = 10)
    private String icd10Code;

    @Column(nullable = false, length = 500)
    private String description;

    @Column(name = "is_primary")
    private boolean primary;

    public Long getEncounterId() {
        return encounter.getId();
    }
}
