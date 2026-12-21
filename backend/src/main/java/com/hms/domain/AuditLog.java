package com.hms.domain;

import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;

import java.time.LocalDateTime;

/** Append-only. The database rejects UPDATE and DELETE on this table (see V2 migration). */
@Entity
@Table(name = "audit_logs", indexes = {
        @Index(name = "idx_audit_at", columnList = "at"),
        @Index(name = "idx_audit_entity", columnList = "entity,entity_id")})
@Getter
@Setter
public class AuditLog {
    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @Column(name = "user_id")
    private Long userId;

    @Column(length = 60)
    private String username;

    @Column(nullable = false, length = 20)
    private String action;

    @Column(nullable = false, length = 60)
    private String entity;

    @Column(name = "entity_id", length = 60)
    private String entityId;

    @Column(length = 500)
    private String details;

    @Column(length = 64)
    private String ip;

    @Column(nullable = false)
    private LocalDateTime at = LocalDateTime.now();
}
