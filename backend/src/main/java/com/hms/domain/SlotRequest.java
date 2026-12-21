package com.hms.domain;

import com.fasterxml.jackson.annotation.JsonIgnore;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDate;
import java.time.LocalDateTime;

/**
 * An appointment slot request sent from the public website ("Request a slot").
 * Status: NEW (waiting for reception), ACCEPTED (reception will call to confirm the time), REJECTED.
 */
@Entity
@Table(name = "slot_requests")
@Getter
@Setter
public class SlotRequest extends BaseEntity {
    public static final String NEW = "NEW", ACCEPTED = "ACCEPTED", REJECTED = "REJECTED";

    @Column(name = "full_name", nullable = false, length = 120)
    private String fullName;

    @Column(length = 120)
    private String email;

    @Column(nullable = false, length = 20)
    private String phone;

    @Column(length = 80)
    private String service;

    @Column(name = "preferred_date")
    private LocalDate preferredDate;

    @Column(length = 1000)
    private String message;

    @Column(nullable = false, length = 20)
    private String status = NEW;

    @Column(name = "staff_note", length = 500)
    private String staffNote;

    @Column(name = "handled_by", length = 60)
    private String handledBy;

    @Column(name = "handled_at")
    private LocalDateTime handledAt;

    @JsonIgnore
    @Column(length = 64)
    private String ip;
}