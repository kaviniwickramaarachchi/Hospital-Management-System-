package com.hms.domain;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

@Entity
@Table(name = "patient_documents")
@Getter
@Setter
public class PatientDocument extends BaseEntity {
    @JsonIgnore
    @ManyToOne(optional = false)
    @JoinColumn(name = "patient_id")
    private Patient patient;

    @Column(name = "file_name", nullable = false)
    private String fileName;

    @JsonIgnore
    @Column(name = "stored_name", nullable = false)
    private String storedName;

    @Column(name = "content_type", length = 100)
    private String contentType;

    private long size;

    @Column(length = 40)
    private String category;

    @Column(name = "uploaded_by", length = 60)
    private String uploadedBy;
}
