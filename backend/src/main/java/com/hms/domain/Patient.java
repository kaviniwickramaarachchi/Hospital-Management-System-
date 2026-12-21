package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;

@Entity
@Table(name = "patients", indexes = {
        @Index(name = "idx_patient_name", columnList = "last_name,first_name"),
        @Index(name = "idx_patient_phone", columnList = "phone")})
@Getter
@Setter
public class Patient extends BaseEntity {
    @Column(nullable = false, unique = true, length = 20)
    private String mrn;

    @Column(name = "first_name", nullable = false)
    private String firstName;

    @Column(name = "last_name", nullable = false)
    private String lastName;

    @Column(nullable = false)
    private LocalDate dob;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 10)
    private Enums.Gender gender;

    @Column(unique = true, length = 20)
    private String nic;

    @Column(nullable = false, length = 20)
    private String phone;

    private String email;
    private String address;

    @Column(name = "blood_group", length = 5)
    private String bloodGroup;

    @Column(length = 500)
    private String allergies;

    @Column(name = "emergency_contact_name")
    private String emergencyContactName;

    @Column(name = "emergency_contact_phone", length = 20)
    private String emergencyContactPhone;

    private boolean active = true;

    public String getFullName() {
        return firstName + " " + lastName;
    }

    public int getAge() {
        return dob == null ? 0 : java.time.Period.between(dob, LocalDate.now()).getYears();
    }
}
