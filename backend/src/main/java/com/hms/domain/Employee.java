package com.hms.domain;

import com.hms.common.StaffPrivate;
import jakarta.persistence.*;
import tools.jackson.databind.annotation.JsonSerialize;
import lombok.Getter;
import lombok.Setter;

import java.math.BigDecimal;
import java.time.LocalDate;

@Entity
@Table(name = "employees")
@Getter
@Setter
public class Employee extends BaseEntity {
    @Column(name = "employee_no", nullable = false, unique = true, length = 20)
    private String employeeNo;

    @Column(name = "first_name", nullable = false)
    private String firstName;

    @Column(name = "last_name", nullable = false)
    private String lastName;

    @Column(unique = true, length = 20)
    @JsonSerialize(using = StaffPrivate.class)
    private String nic;

    @JsonSerialize(using = StaffPrivate.class)
    private String phone;
    @JsonSerialize(using = StaffPrivate.class)
    private String email;

    @Column(nullable = false)
    private String designation;

    @ManyToOne
    @JoinColumn(name = "department_id")
    private Department department;

    @Column(name = "join_date")
    @JsonSerialize(using = StaffPrivate.class)
    private LocalDate joinDate;

    @Column(precision = 12, scale = 2)
    @JsonSerialize(using = StaffPrivate.class)
    private BigDecimal salary;

    @Enumerated(EnumType.STRING)
    @Column(length = 20)
    private Enums.EmployeeStatus status = Enums.EmployeeStatus.ACTIVE;

    /** IT, MEDICAL or ACCOUNTING (see Sections); empty = managed by the Super Administrator only. */
    @Column(length = 20)
    private String section;

    public String getFullName() {
        return firstName + " " + lastName;
    }
}
