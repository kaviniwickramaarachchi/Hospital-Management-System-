package com.hms.domain;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDateTime;

@Entity
@Table(name = "users")
@Getter
@Setter
public class User extends BaseEntity {
    @Column(nullable = false, unique = true, length = 60)
    private String username;

    @JsonIgnore
    @Column(name = "password_hash", nullable = false)
    private String passwordHash;

    @Column(name = "full_name", nullable = false)
    private String fullName;

    @ManyToOne(optional = false)
    @JoinColumn(name = "role_id")
    private Role role;

    @OneToOne
    @JoinColumn(name = "employee_id", unique = true)
    private Employee employee;

    /** Set for patient-portal logins (role PATIENT): the only patient whose records this user may see. */
    @JsonIgnore
    @OneToOne
    @JoinColumn(name = "patient_id", unique = true)
    private Patient patient;

    private boolean active = true;

    /** A patient's self-registered login, waiting for reception to approve it. */
    @Column(name = "pending_approval")
    private boolean pendingApproval = false;

    @Column(name = "must_change_password")
    private boolean mustChangePassword = false;

    @JsonIgnore
    @Column(name = "failed_login_count")
    private int failedLoginCount = 0;

    @Column(name = "locked_until")
    private LocalDateTime lockedUntil;

    @Column(name = "last_login_at")
    private LocalDateTime lastLoginAt;

    public Long getPatientId() {
        return patient == null ? null : patient.getId();
    }

    public String getPatientName() {
        return patient == null ? null : patient.getFullName() + " (" + patient.getMrn() + ")";
    }
}
