package com.hms.domain;

/** All status and type enums in one place. Stored as strings. */
public final class Enums {
    private Enums() {}

    public enum Gender { MALE, FEMALE, OTHER }
    public enum EmployeeStatus { ACTIVE, ON_LEAVE, RESIGNED }
    public enum AttendanceStatus { PRESENT, ABSENT, HALF_DAY, LEAVE }
    public enum LeaveStatus { PENDING, APPROVED, REJECTED }
    public enum AppointmentStatus { BOOKED, CHECKED_IN, IN_CONSULTATION, COMPLETED, CANCELLED, NO_SHOW }
    public enum BedStatus { AVAILABLE, OCCUPIED, MAINTENANCE }
    public enum AdmissionStatus { ADMITTED, DISCHARGED }
    public enum EncounterType { OPD, IPD, EMERGENCY }
    public enum EncounterStatus { OPEN, CLOSED }
    public enum PrescriptionStatus { PENDING, PARTIAL, DISPENSED, CANCELLED }
    public enum LabPriority { ROUTINE, URGENT }
    public enum LabOrderStatus { REQUESTED, IN_PROGRESS, COMPLETED, CANCELLED }
    public enum LabItemStatus { REQUESTED, SAMPLE_COLLECTED, RESULTED, VERIFIED, CANCELLED }
    public enum ResultFlag { NORMAL, HIGH, LOW, CRITICAL }
    public enum StockMovementType { RECEIVE, DISPENSE, ADJUST, EXPIRE }
    public enum InvoiceStatus { OPEN, ISSUED, PARTIALLY_PAID, PAID, CANCELLED }
    public enum ChargeSource { CONSULTATION, LAB, PHARMACY, ADMISSION, OTHER }
    public enum PaymentMethod { CASH, CARD, BANK_TRANSFER, INSURANCE }
}
