package com.hms.common;

import java.util.List;

/** Permission codes. Endpoints check these with @PreAuthorize("hasAuthority(...)"). */
public final class Perms {
    private Perms() {}

    public static final String USER_MANAGE = "user:manage";
    public static final String AUDIT_READ = "audit:read";
    public static final String DEPARTMENT_MANAGE = "department:manage";
    public static final String PATIENT_READ = "patient:read";
    public static final String PATIENT_WRITE = "patient:write";
    public static final String DOCTOR_MANAGE = "doctor:manage";
    public static final String APPOINTMENT_READ = "appointment:read";
    public static final String APPOINTMENT_WRITE = "appointment:write";
    public static final String ADMISSION_READ = "admission:read";
    public static final String ADMISSION_WRITE = "admission:write";
    public static final String EMR_READ = "emr:read";
    public static final String EMR_WRITE = "emr:write";
    public static final String VITALS_WRITE = "vitals:write";
    public static final String LAB_ORDER = "lab:order";
    public static final String LAB_READ = "lab:read";
    public static final String LAB_PROCESS = "lab:process";
    public static final String LAB_MANAGE = "lab:manage";
    public static final String PHARMACY_READ = "pharmacy:read";
    public static final String PHARMACY_MANAGE = "pharmacy:manage";
    public static final String BILLING_READ = "billing:read";
    public static final String BILLING_WRITE = "billing:write";
    public static final String STAFF_READ = "staff:read";
    public static final String STAFF_MANAGE = "staff:manage";
    public static final String REPORT_PATIENT = "report:patient";
    public static final String REPORT_APPOINTMENT = "report:appointment";
    public static final String REPORT_REVENUE = "report:revenue";
    public static final String REPORT_PHARMACY = "report:pharmacy";
    public static final String REPORT_LAB = "report:lab";
    public static final String REPORT_STAFF = "report:staff";
    /** Job vacancies, CVs, interviews and hiring (section administrators, for their own section). */
    public static final String RECRUIT_MANAGE = "recruit:manage";

    public static final List<String> ALL = List.of(USER_MANAGE, AUDIT_READ, DEPARTMENT_MANAGE, PATIENT_READ, PATIENT_WRITE,
            DOCTOR_MANAGE, APPOINTMENT_READ, APPOINTMENT_WRITE, ADMISSION_READ, ADMISSION_WRITE, EMR_READ, EMR_WRITE,
            VITALS_WRITE, LAB_ORDER, LAB_READ, LAB_PROCESS, LAB_MANAGE, PHARMACY_READ, PHARMACY_MANAGE, BILLING_READ,
            BILLING_WRITE, STAFF_READ, STAFF_MANAGE, REPORT_PATIENT, REPORT_APPOINTMENT, REPORT_REVENUE,
            REPORT_PHARMACY, REPORT_LAB, REPORT_STAFF, RECRUIT_MANAGE);
}
