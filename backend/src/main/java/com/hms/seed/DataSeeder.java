package com.hms.seed;

import com.hms.common.Perms;
import com.hms.config.HmsProperties;
import com.hms.domain.*;
import com.hms.repo.*;
import com.hms.service.BillingService;
import com.hms.service.SequenceService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.*;
import java.util.*;

import static com.hms.common.Perms.*;

/**
 * First start only (empty database): creates the 7 roles with their permissions and an admin.
 * With hms.seed-demo-data=true it also loads a realistic demo hospital and one login per role.
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class DataSeeder implements ApplicationRunner {
    public static final String DEMO_PASSWORD = "Hospital@123";

    private final RoleRepo roles;
    private final UserRepo users;
    private final DepartmentRepo departments;
    private final EmployeeRepo employees;
    private final DoctorRepo doctors;
    private final DoctorScheduleRepo schedules;
    private final PatientRepo patients;
    private final WardRepo wards;
    private final BedRepo beds;
    private final LabTestRepo labTests;
    private final LabOrderRepo labOrders;
    private final MedicineRepo medicines;
    private final MedicineBatchRepo batches;
    private final StockMovementRepo movements;
    private final AppointmentRepo appointments;
    private final EncounterRepo encounters;
    private final DiagnosisRepo diagnoses;
    private final PrescriptionRepo prescriptions;
    private final AdmissionRepo admissions;
    private final AttendanceRepo attendance;
    private final LeaveRequestRepo leaves;
    private final PaymentRepo payments;
    private final InvoiceRepo invoices;
    private final BillingService billing;
    private final SequenceService seq;
    private final PasswordEncoder encoder;
    private final HmsProperties props;

    static final Map<String, List<String>> ROLE_PERMISSIONS = new LinkedHashMap<>();
    static {
        ROLE_PERMISSIONS.put("ADMIN", Perms.ALL);
        ROLE_PERMISSIONS.put("DOCTOR", List.of(PATIENT_READ, APPOINTMENT_READ, ADMISSION_READ, ADMISSION_WRITE,
                EMR_READ, EMR_WRITE, VITALS_WRITE, LAB_ORDER, LAB_READ, PHARMACY_READ,
                REPORT_PATIENT, REPORT_APPOINTMENT, REPORT_LAB));
        ROLE_PERMISSIONS.put("NURSE", List.of(PATIENT_READ, APPOINTMENT_READ, APPOINTMENT_WRITE, ADMISSION_READ, ADMISSION_WRITE,
                EMR_READ, VITALS_WRITE, LAB_READ, PHARMACY_READ));
        ROLE_PERMISSIONS.put("RECEPTIONIST", List.of(PATIENT_READ, PATIENT_WRITE, APPOINTMENT_READ, APPOINTMENT_WRITE,
                ADMISSION_READ, ADMISSION_WRITE, LAB_ORDER, BILLING_READ, BILLING_WRITE, REPORT_PATIENT, REPORT_APPOINTMENT));
        ROLE_PERMISSIONS.put("LAB_TECHNICIAN", List.of(PATIENT_READ, LAB_READ, LAB_PROCESS, LAB_MANAGE, REPORT_LAB));
        ROLE_PERMISSIONS.put("PHARMACIST", List.of(PATIENT_READ, PHARMACY_READ, PHARMACY_MANAGE, REPORT_PHARMACY));
        ROLE_PERMISSIONS.put("ACCOUNTANT", List.of(PATIENT_READ, BILLING_READ, BILLING_WRITE,
                REPORT_REVENUE, REPORT_PHARMACY, REPORT_LAB, REPORT_PATIENT, REPORT_APPOINTMENT));
        ROLE_PERMISSIONS.put("AUDIT_ACCOUNTANT", List.of(BILLING_READ, REPORT_REVENUE, REPORT_PHARMACY, REPORT_LAB));
        // Patient records and patient activities, handled by one dedicated person
        ROLE_PERMISSIONS.put("PATIENT_MANAGER", List.of(PATIENT_READ, PATIENT_WRITE, APPOINTMENT_READ, APPOINTMENT_WRITE,
                ADMISSION_READ, REPORT_PATIENT, REPORT_APPOINTMENT));
        // Section administrators: users, staff and recruitment of their own section only (enforced in the controllers)
        for (String sa : com.hms.common.Sections.SECTION_ADMIN_ROLES)
            ROLE_PERMISSIONS.put(sa, List.of(USER_MANAGE, STAFF_READ, STAFF_MANAGE, RECRUIT_MANAGE));
        // Patient portal logins: no staff permissions at all, only their own records through /api/portal
        ROLE_PERMISSIONS.put("PATIENT", List.of());
    }

    private static final Map<String, String> ROLE_LABELS = Map.ofEntries(
            Map.entry("ADMIN", "Super Administrator (full access)"), Map.entry("DOCTOR", "Doctor"), Map.entry("NURSE", "Nurse"),
            Map.entry("RECEPTIONIST", "Receptionist"), Map.entry("LAB_TECHNICIAN", "Laboratory staff"),
            Map.entry("PHARMACIST", "Pharmacist"), Map.entry("ACCOUNTANT", "Accountant"),
            Map.entry("AUDIT_ACCOUNTANT", "Audit Accountant"), Map.entry("PATIENT_MANAGER", "Patient Manager"),
            Map.entry("IT_ADMIN", "Administrator (IT Section)"),
            Map.entry("MEDICAL_ADMIN", "Administrator (Medical and Hospital Staff Section)"),
            Map.entry("ACCOUNTS_ADMIN", "Administrator (Accounting Section)"),
            Map.entry("PATIENT", "Patient (portal)"));

    @Override
    @Transactional
    public void run(ApplicationArguments args) {
        // Seeding runs as "system"
        SecurityContextHolder.getContext().setAuthentication(new UsernamePasswordAuthenticationToken(
                new com.hms.common.Current.Principal(0L, "system", "System", "ADMIN"), null, List.of()));
        try {
            // Standard Sri Lankan lab test list (added once; later edits are kept)
            LabCatalog.apply(labTests);
            if (roles.count() > 0) {
                upgrade();
                return;
            }
            ROLE_PERMISSIONS.forEach((name, perms) -> {
                Role r = new Role();
                r.setName(name);
                r.setDescription(ROLE_LABELS.get(name));
                r.getPermissions().addAll(perms);
                roles.save(r);
            });
            if (props.seedDemoData()) {
                demo();
                demoPatientLogin();
                log.info("Demo data loaded. Demo logins use the password {}", DEMO_PASSWORD);
            } else {
                user("admin", "System Administrator", "ADMIN", null, true);
                log.info("Created user 'admin' with password {} (must be changed at first login)", DEMO_PASSWORD);
            }
        } finally {
            SecurityContextHolder.clearContext();
        }
    }

    /** Existing databases: add what newer versions need (the PATIENT role and, with demo data, a sample patient login). */
    private void upgrade() {
        if (roles.findByName("PATIENT").isEmpty()) {
            Role r = new Role();
            r.setName("PATIENT");
            r.setDescription(ROLE_LABELS.get("PATIENT"));
            roles.save(r);
            log.info("Added the PATIENT role for the patient portal");
        }
        // New roles: section administrators, audit accountant and patient manager
        ROLE_PERMISSIONS.forEach((name, perms) -> {
            if (roles.findByName(name).isPresent()) return;
            Role r = new Role();
            r.setName(name);
            r.setDescription(ROLE_LABELS.get(name));
            r.getPermissions().addAll(perms);
            roles.save(r);
            log.info("Added role {}", name);
        });
        roles.findByName("ADMIN").ifPresent(r -> {
            r.setDescription(ROLE_LABELS.get("ADMIN"));
            r.getPermissions().addAll(Perms.ALL); // the Super Administrator has every permission
        });
        for (Role r : roles.findAll()) {
            // Only the reception desk, the patient manager (and the Super Administrator) may register, update or delete patients
            if (!List.of("RECEPTIONIST", "PATIENT_MANAGER", "ADMIN").contains(r.getName()) && r.getPermissions().remove(PATIENT_WRITE))
                log.info("Removed {} from role {}", PATIENT_WRITE, r.getName());
            // Staff members are visible to administrators only (section administrators: their own section)
            boolean admin = "ADMIN".equals(r.getName()) || com.hms.common.Sections.SECTION_ADMIN_ROLES.contains(r.getName());
            if (!admin && r.getPermissions().removeAll(List.of(STAFF_READ, STAFF_MANAGE, REPORT_STAFF, RECRUIT_MANAGE)))
                log.info("Removed staff permissions from role {}", r.getName());
        }
        if (props.seedDemoData()) demoPatientLogin();
    }

    /**
     * Sample patient-portal login "patient" for the first demo patient, with one unpaid bill so online
     * payment can be tried. Runs once: skipped when the username exists or the patient already has a login.
     */
    private void demoPatientLogin() {
        if (users.existsByUsername("patient")) return;
        Patient p = patients.findAll(org.springframework.data.domain.Sort.by("id")).stream()
                .filter(x -> x.isActive() && users.findByPatientId(x.getId()).isEmpty())
                .findFirst().orElse(null);
        if (p == null) return;
        User u = new User();
        u.setUsername("patient");
        u.setFullName(p.getFullName());
        u.setPasswordHash(encoder.encode(DEMO_PASSWORD));
        u.setRole(roles.findByName("PATIENT").orElseThrow());
        u.setPatient(p);
        users.save(u);
        if (p.getEmail() == null) p.setEmail(p.getFirstName().toLowerCase() + "@example.com");
        boolean hasDue = invoices.findByPatientIdOrderByCreatedAtDesc(p.getId()).stream()
                .anyMatch(i -> i.getStatus() == Enums.InvoiceStatus.ISSUED || i.getStatus() == Enums.InvoiceStatus.PARTIALLY_PAID);
        if (!hasDue) {
            Invoice inv = billing.addCharge(p, null, Enums.ChargeSource.OTHER, "DEMO", "Annual health check package", 1, BigDecimal.valueOf(4500));
            billing.issue(inv, null);
        }
        log.info("Created sample patient login 'patient' for {} ({})", p.getFullName(), p.getMrn());
    }

    private User user(String username, String fullName, String role, Employee e, boolean mustChange) {
        User u = new User();
        u.setUsername(username);
        u.setFullName(fullName);
        u.setPasswordHash(encoder.encode(DEMO_PASSWORD));
        u.setRole(roles.findByName(role).orElseThrow());
        u.setEmployee(e);
        u.setMustChangePassword(mustChange);
        return users.save(u);
    }

    private Department dept(String code, String name, String desc) {
        Department d = new Department();
        d.setCode(code);
        d.setName(name);
        d.setDescription(desc);
        return departments.save(d);
    }

    private Employee emp(String first, String last, String designation, Department d, String phone, int salary, int yearsAgo) {
        Employee e = new Employee();
        e.setEmployeeNo(seq.next("employee", "EMP-"));
        e.setFirstName(first);
        e.setLastName(last);
        e.setDesignation(designation);
        e.setDepartment(d);
        e.setPhone(phone);
        e.setEmail((first + "." + last).toLowerCase() + "@cityhospital.lk");
        e.setJoinDate(LocalDate.now().minusYears(yearsAgo).minusDays(40));
        e.setSalary(BigDecimal.valueOf(salary));
        return employees.save(e);
    }

    private Doctor doctor(Employee e, Department d, String spec, String license, int fee) {
        Doctor doc = new Doctor();
        doc.setEmployee(e);
        doc.setDepartment(d);
        doc.setSpecialization(spec);
        doc.setLicenseNo(license);
        doc.setConsultationFee(BigDecimal.valueOf(fee));
        doctors.save(doc);
        for (int day = 1; day <= 6; day++) {
            sched(doc, day, LocalTime.of(8, 0), LocalTime.of(12, 0));
            if (day <= 5) sched(doc, day, LocalTime.of(14, 0), LocalTime.of(17, 0));
        }
        return doc;
    }

    private void sched(Doctor d, int day, LocalTime s, LocalTime e) {
        DoctorSchedule ds = new DoctorSchedule();
        ds.setDoctor(d);
        ds.setDayOfWeek(day);
        ds.setStartTime(s);
        ds.setEndTime(e);
        ds.setSlotMinutes(15);
        schedules.save(ds);
    }

    private Patient patient(String first, String last, LocalDate dob, Enums.Gender g, String nic, String phone, String blood, String allergies, String address) {
        Patient p = new Patient();
        p.setMrn(seq.next("patient", "HMS-"));
        p.setFirstName(first);
        p.setLastName(last);
        p.setDob(dob);
        p.setGender(g);
        p.setNic(nic);
        p.setPhone(phone);
        p.setBloodGroup(blood);
        p.setAllergies(allergies);
        p.setAddress(address);
        p.setEmergencyContactName("Family contact");
        p.setEmergencyContactPhone("0712345678");
        return patients.save(p);
    }


    private Medicine med(String code, String generic, String brand, String form, String strength, String price, int reorder) {
        Medicine m = new Medicine();
        m.setCode(code);
        m.setGenericName(generic);
        m.setBrandName(brand);
        m.setForm(form);
        m.setStrength(strength);
        m.setUnitPrice(new BigDecimal(price));
        m.setReorderLevel(reorder);
        return medicines.save(m);
    }

    private void batch(Medicine m, String no, LocalDate expiry, int qty, String cost) {
        MedicineBatch b = new MedicineBatch();
        b.setMedicine(m);
        b.setBatchNo(no);
        b.setExpiryDate(expiry);
        b.setQtyOnHand(qty);
        b.setCostPrice(new BigDecimal(cost));
        b.setSupplier("State Pharmaceuticals Corporation");
        batches.save(b);
        StockMovement mv = new StockMovement();
        mv.setBatch(b);
        mv.setType(Enums.StockMovementType.RECEIVE);
        mv.setQty(qty);
        mv.setReference("Opening stock");
        mv.setDoneBy("system");
        movements.save(mv);
    }

    private void demo() {
        // Departments
        Department opd = dept("OPD", "Outpatient Department", "General outpatient clinics");
        Department med = dept("MED", "General Medicine", "Internal medicine");
        Department sur = dept("SUR", "Surgery", "General surgery");
        Department ped = dept("PED", "Paediatrics", "Children's care");
        Department obg = dept("OBG", "Obstetrics & Gynaecology", "Women's health and maternity");
        Department lab = dept("LAB", "Laboratory", "Clinical laboratory");
        Department pha = dept("PHA", "Pharmacy", "Hospital pharmacy");
        Department adm = dept("ADM", "Administration", "Administration, finance and HR");

        // Staff and doctors
        Employee eAdmin = emp("Kavini", "Wickramaarachchi", "System Administrator", adm, "0771000001", 180000, 4);
        Employee eDoc1 = emp("Nuwan", "Fernando", "Doctor", med, "0771000002", 450000, 8);
        Employee eDoc2 = emp("Shalini", "Wijesinghe", "Doctor", ped, "0771000003", 420000, 6);
        Employee eDoc3 = emp("Ruwan", "Jayasuriya", "Doctor", sur, "0771000004", 500000, 10);
        Employee eDoc4 = emp("Dilani", "Gunawardena", "Doctor", obg, "0771000005", 470000, 5);
        Employee eNurse = emp("Ishara", "Silva", "Nursing Officer", med, "0771000006", 140000, 3);
        Employee eNurse2 = emp("Tharushi", "Bandara", "Nursing Officer", sur, "0771000007", 135000, 2);
        Employee eRec = emp("Malsha", "Dissanayake", "Receptionist", opd, "0771000008", 85000, 2);
        Employee eLab = emp("Chamara", "Rathnayake", "Medical Laboratory Technologist", lab, "0771000009", 130000, 4);
        Employee ePha = emp("Sanduni", "Herath", "Pharmacist", pha, "0771000010", 150000, 5);
        Employee eAcc = emp("Pradeep", "Kumara", "Accountant", adm, "0771000011", 160000, 6);
        emp("Lahiru", "Abeysekara", "Attendant", sur, "0771000012", 60000, 1);

        Doctor d1 = doctor(eDoc1, med, "Consultant Physician", "SLMC-10234", 2500);
        Doctor d2 = doctor(eDoc2, ped, "Consultant Paediatrician", "SLMC-11872", 2500);
        Doctor d3 = doctor(eDoc3, sur, "Consultant Surgeon", "SLMC-09511", 3000);
        Doctor d4 = doctor(eDoc4, obg, "Consultant Obstetrician", "SLMC-12409", 3000);

        user("admin", "Kavini Wickramaarachchi", "ADMIN", eAdmin, false);
        user("doctor", "Dr. Nuwan Fernando", "DOCTOR", eDoc1, false);
        user("doctor2", "Dr. Shalini Wijesinghe", "DOCTOR", eDoc2, false);
        user("nurse", "Ishara Silva", "NURSE", eNurse, false);
        user("reception", "Malsha Dissanayake", "RECEPTIONIST", eRec, false);
        user("lab", "Chamara Rathnayake", "LAB_TECHNICIAN", eLab, false);
        user("pharmacist", "Sanduni Herath", "PHARMACIST", ePha, false);
        user("accountant", "Pradeep Kumara", "ACCOUNTANT", eAcc, false);

        // Wards and beds
        Object[][] wardDefs = {{"Medical Ward A", "GENERAL", med, 3500, 10, "MWA"}, {"Surgical Ward B", "GENERAL", sur, 4000, 8, "SWB"},
                {"Paediatric Ward", "PAEDIATRIC", ped, 3500, 6, "PED"}, {"ICU", "ICU", med, 15000, 4, "ICU"}, {"Private Rooms", "PRIVATE", adm, 9000, 6, "PVT"}};
        List<Bed> allBeds = new ArrayList<>();
        for (Object[] w : wardDefs) {
            Ward ward = new Ward();
            ward.setName((String) w[0]);
            ward.setType((String) w[1]);
            ward.setDepartment((Department) w[2]);
            ward.setDailyRate(BigDecimal.valueOf((Integer) w[3]));
            wards.save(ward);
            for (int i = 1; i <= (Integer) w[4]; i++) {
                Bed b = new Bed();
                b.setWard(ward);
                b.setBedNo(String.format("%s-%02d", w[5], i));
                allBeds.add(beds.save(b));
            }
        }
        allBeds.get(allBeds.size() - 1).setStatus(Enums.BedStatus.MAINTENANCE);

        // Medicines and stock (one low, one expiring soon, one expired for the alerts)
        LocalDate today = LocalDate.now();
        Medicine para = med("PAR500", "Paracetamol", "Panadol", "Tablet", "500 mg", "5.00", 200);
        Medicine amox = med("AMX500", "Amoxicillin", "Amoxil", "Capsule", "500 mg", "18.00", 100);
        Medicine metf = med("MET500", "Metformin", "Glucophage", "Tablet", "500 mg", "8.50", 150);
        Medicine amlo = med("AML5", "Amlodipine", "Norvasc", "Tablet", "5 mg", "12.00", 100);
        Medicine omep = med("OME20", "Omeprazole", "Losec", "Capsule", "20 mg", "15.00", 100);
        Medicine ceti = med("CET10", "Cetirizine", "Zyrtec", "Tablet", "10 mg", "6.00", 80);
        Medicine salb = med("SAL100", "Salbutamol Inhaler", "Ventolin", "Inhaler", "100 mcg", "850.00", 10);
        Medicine ors = med("ORS", "Oral Rehydration Salts", "Jeewani", "Sachet", null, "45.00", 50);
        Medicine ibu = med("IBU400", "Ibuprofen", "Brufen", "Tablet", "400 mg", "9.00", 100);
        Medicine azi = med("AZI500", "Azithromycin", "Zithromax", "Tablet", "500 mg", "65.00", 40);
        Medicine ator = med("ATO20", "Atorvastatin", "Lipitor", "Tablet", "20 mg", "22.00", 100);
        Medicine ns = med("NS500", "Normal Saline", null, "IV Infusion", "500 ml", "320.00", 30);
        batch(para, "PA2401", today.plusMonths(18), 1500, "2.50");
        batch(para, "PA2312", today.plusDays(45), 120, "2.40");
        batch(amox, "AM2405", today.plusMonths(14), 600, "9.00");
        batch(metf, "MF2402", today.plusMonths(20), 900, "4.00");
        batch(amlo, "AL2403", today.plusMonths(16), 40, "6.00");
        batch(omep, "OM2404", today.plusMonths(12), 400, "7.50");
        batch(ceti, "CE2311", today.minusDays(10), 60, "3.00");
        batch(ceti, "CE2406", today.plusMonths(22), 300, "3.00");
        batch(salb, "SB2402", today.plusMonths(10), 35, "600.00");
        batch(ors, "OR2405", today.plusDays(70), 200, "25.00");
        batch(ibu, "IB2403", today.plusMonths(15), 500, "4.50");
        batch(azi, "AZ2404", today.plusMonths(11), 25, "40.00");
        batch(ator, "AT2402", today.plusMonths(19), 700, "11.00");
        batch(ns, "NS2405", today.plusMonths(24), 120, "200.00");

        // Patients
        Patient p1 = patient("Saman", "Kumara", LocalDate.of(1968, 3, 14), Enums.Gender.MALE, "196807401234", "0712233445", "B+", "Penicillin", "45 Temple Road, Kandy");
        Patient p2 = patient("Nadeesha", "Ranasinghe", LocalDate.of(1990, 7, 2), Enums.Gender.FEMALE, "199018402345", "0723344556", "O+", null, "12 Lake Drive, Colombo 08");
        Patient p3 = patient("Kasun", "Wickramasinghe", LocalDate.of(2016, 11, 20), Enums.Gender.MALE, null, "0774455667", "A+", null, "8 Station Road, Gampaha");
        Patient p4 = patient("Anoma", "Jayawardena", LocalDate.of(1955, 1, 9), Enums.Gender.FEMALE, "555090123V", "0765566778", "AB+", "Sulfa drugs", "3 Hill Street, Nuwara Eliya");
        Patient p5 = patient("Tharindu", "Senanayake", LocalDate.of(1985, 5, 30), Enums.Gender.MALE, "198515003456", "0756677889", "O-", null, "77 Galle Road, Moratuwa");
        Patient p6 = patient("Hiruni", "Madushani", LocalDate.of(1997, 9, 18), Enums.Gender.FEMALE, "199726104567", "0717788990", "B-", null, "21 Main Street, Negombo");
        Patient p7 = patient("Chathura", "Lakmal", LocalDate.of(1979, 12, 5), Enums.Gender.MALE, "197934005678", "0728899001", "A-", "Aspirin", "5 Park Avenue, Kurunegala");
        Patient p8 = patient("Sachini", "Nethmini", LocalDate.of(2019, 4, 11), Enums.Gender.FEMALE, null, "0779900112", "O+", null, "16 Flower Road, Colombo 07");
        Patient p10 = patient("Dulani", "Abeywardena", LocalDate.of(1993, 2, 28), Enums.Gender.FEMALE, "199305906789", "0752233445", "B+", null, "40 Beach Road, Matara");
        patient("Pasindu", "Gamage", LocalDate.of(2001, 6, 6), Enums.Gender.MALE, "200115807890", "0713344556", "O+", null, "2 School Lane, Panadura");
        patient("Nirmala", "Pathirana", LocalDate.of(1972, 10, 17), Enums.Gender.FEMALE, "197279108901", "0724455667", "AB-", "Latex", "67 Temple Road, Ratnapura");

        // Past visits (last 6 days) with diagnoses, prescriptions, lab work, invoices and payments
        Object[][] past = {
                {p1, d1, 6, "Follow-up for hypertension", "I10", "Essential hypertension", amlo, 30, Enums.PaymentMethod.CASH},
                {p2, d1, 5, "Fever and body aches for 3 days", "A90", "Dengue fever (suspected)", para, 15, Enums.PaymentMethod.CARD},
                {p3, d2, 4, "Cough and wheezing", "J45.9", "Asthma, unspecified", salb, 1, Enums.PaymentMethod.CASH},
                {p5, d1, 3, "Routine diabetes review", "E11.9", "Type 2 diabetes mellitus", metf, 60, Enums.PaymentMethod.BANK_TRANSFER},
                {p6, d4, 2, "Antenatal check-up", "Z34.0", "Supervision of normal first pregnancy", para, 10, Enums.PaymentMethod.CARD},
                {p7, d3, 1, "Abdominal pain, right lower quadrant", "K35.8", "Acute appendicitis (for review)", ibu, 10, Enums.PaymentMethod.CASH},
                {p10, d1, 1, "Sore throat", "J02.9", "Acute pharyngitis", azi, 3, Enums.PaymentMethod.CASH},
        };
        for (Object[] v : past) {
            Patient p = (Patient) v[0];
            Doctor d = (Doctor) v[1];
            LocalDateTime at = today.minusDays((Integer) v[2]).atTime(9, 0).plusMinutes(15L * ((Integer) v[2]));
            Appointment a = appt(p, d, at, Enums.AppointmentStatus.COMPLETED, (String) v[3]);
            Encounter e = new Encounter();
            e.setPatient(p);
            e.setDoctor(d);
            e.setAppointment(a);
            e.setType(Enums.EncounterType.OPD);
            e.setStatus(Enums.EncounterStatus.CLOSED);
            e.setChiefComplaint((String) v[3]);
            e.setBloodPressure("128/84");
            e.setPulse(78);
            e.setTemperature(new BigDecimal("37.2"));
            e.setWeight(new BigDecimal("68.5"));
            e.setSpo2(98);
            e.setNotes("Patient examined. Findings consistent with the diagnosis below.");
            e.setTreatmentPlan("Medication as prescribed. Review in two weeks or earlier if symptoms worsen.");
            e.setStartedAt(at);
            e.setClosedAt(at.plusMinutes(15));
            encounters.save(e);
            Diagnosis dg = new Diagnosis();
            dg.setEncounter(e);
            dg.setIcd10Code((String) v[4]);
            dg.setDescription((String) v[5]);
            dg.setPrimary(true);
            diagnoses.save(dg);
            Invoice inv = billing.addCharge(p, null, Enums.ChargeSource.CONSULTATION, "ENC-" + e.getId(), "Consultation - " + d.getName(), 1, d.getConsultationFee());

            Medicine m = (Medicine) v[6];
            int qty = (Integer) v[7];
            Prescription rx = new Prescription();
            rx.setPrescriptionNo(seq.next("prescription", "RX-"));
            rx.setEncounter(e);
            rx.setPatient(p);
            rx.setDoctor(d);
            rx.setStatus(Enums.PrescriptionStatus.DISPENSED);
            PrescriptionItem it = new PrescriptionItem();
            it.setPrescription(rx);
            it.setMedicine(m);
            it.setDose(m.getForm().equals("Inhaler") ? "2 puffs" : "1 " + m.getForm().toLowerCase());
            it.setFrequency(m.getForm().equals("Inhaler") ? "When needed" : "1-0-1");
            it.setDurationDays(Math.max(1, qty / 2));
            it.setQuantity(qty);
            it.setDispensedQty(qty);
            rx.getItems().add(it);
            prescriptions.save(rx);
            billing.addCharge(p, null, Enums.ChargeSource.PHARMACY, rx.getPrescriptionNo(), m.getDisplayName(), qty, m.getUnitPrice());
            MedicineBatch b = batches.findByMedicineIdOrderByExpiryDateAsc(m.getId()).stream().filter(x -> x.getExpiryDate().isAfter(today) && x.getQtyOnHand() >= qty).findFirst().orElseThrow();
            b.setQtyOnHand(b.getQtyOnHand() - qty);
            StockMovement mv = new StockMovement();
            mv.setBatch(b);
            mv.setType(Enums.StockMovementType.DISPENSE);
            mv.setQty(-qty);
            mv.setReference(rx.getPrescriptionNo());
            mv.setDoneBy("pharmacist");
            movements.save(mv);


            billing.issue(inv, null);
            Payment pay = billing.pay(inv, inv.getTotal(), (Enums.PaymentMethod) v[8], null);
            pay.setReceivedAt(at.plusMinutes(40));
        }

        // Today: queue for the demo doctor and others
        LocalDateTime now = LocalDateTime.now();
        LocalDate apptDay = today.getDayOfWeek() == DayOfWeek.SUNDAY ? today.plusDays(1) : today;
        LocalTime base = LocalTime.of(8, 0);
        Patient[] queue = {p4, p1, p8, p10};
        String[] reasons = {"Chest discomfort and shortness of breath", "Blood pressure review", "Fever since yesterday", "Review of throat infection"};
        for (int i = 0; i < queue.length; i++) {
            Doctor d = queue[i] == p8 ? d2 : d1;
            LocalDateTime at = apptDay.atTime(base.plusMinutes(30L * i));
            Enums.AppointmentStatus st = i == 0 && apptDay.equals(today) ? Enums.AppointmentStatus.CHECKED_IN : Enums.AppointmentStatus.BOOKED;
            appt(queue[i], d, at, st, reasons[i]);
        }
        // Afternoon/tomorrow bookings so slots look realistic
        appt(p6, d4, apptDay.plusDays(1).atTime(9, 0), Enums.AppointmentStatus.BOOKED, "Antenatal follow-up");
        appt(p3, d2, apptDay.plusDays(1).atTime(10, 0), Enums.AppointmentStatus.BOOKED, "Asthma review");
        Appointment cancelled = appt(p5, d3, apptDay.plusDays(2).atTime(9, 30), Enums.AppointmentStatus.CANCELLED, "Hernia consultation");
        cancelled.setCancelReason("Patient requested to cancel");

        // Pending prescription for the pharmacy queue, from an open encounter of patient 7's admission
        Admission ad = new Admission();
        ad.setAdmissionNo(seq.next("admission", "ADM-"));
        ad.setPatient(p7);
        ad.setDoctor(d3);
        Bed bed = allBeds.stream().filter(b -> b.getWard().getName().startsWith("Surgical")).findFirst().orElseThrow();
        bed.setStatus(Enums.BedStatus.OCCUPIED);
        ad.setBed(bed);
        ad.setAdmittedAt(now.minusDays(1));
        ad.setBedSince(ad.getAdmittedAt());
        ad.setReason("Acute appendicitis - observation and surgical review");
        admissions.save(ad);
        billing.openInvoice(p7, ad.getId());
        Encounter ipd = new Encounter();
        ipd.setPatient(p7);
        ipd.setDoctor(d3);
        ipd.setAdmission(ad);
        ipd.setType(Enums.EncounterType.IPD);
        ipd.setChiefComplaint("Ward round");
        ipd.setStartedAt(now.minusHours(3));
        ipd.setBloodPressure("122/80");
        ipd.setPulse(88);
        ipd.setTemperature(new BigDecimal("37.9"));
        encounters.save(ipd);
        Prescription rx = new Prescription();
        rx.setPrescriptionNo(seq.next("prescription", "RX-"));
        rx.setEncounter(ipd);
        rx.setPatient(p7);
        rx.setDoctor(d3);
        for (Object[] li : new Object[][]{{ns, "500 ml", "8 hourly", 2, 6}, {para, "1 tablet", "1-1-1", 3, 9}, {omep, "1 capsule", "1-0-0", 5, 5}}) {
            PrescriptionItem it = new PrescriptionItem();
            it.setPrescription(rx);
            it.setMedicine((Medicine) li[0]);
            it.setDose((String) li[1]);
            it.setFrequency((String) li[2]);
            it.setDurationDays((Integer) li[3]);
            it.setQuantity((Integer) li[4]);
            rx.getItems().add(it);
        }
        prescriptions.save(rx);

        // A second, currently admitted paediatric patient
        Admission ad2 = new Admission();
        ad2.setAdmissionNo(seq.next("admission", "ADM-"));
        ad2.setPatient(p8);
        ad2.setDoctor(d2);
        Bed bed2 = allBeds.stream().filter(b -> b.getWard().getName().startsWith("Paediatric")).findFirst().orElseThrow();
        bed2.setStatus(Enums.BedStatus.OCCUPIED);
        ad2.setBed(bed2);
        ad2.setAdmittedAt(now.minusDays(2));
        ad2.setBedSince(ad2.getAdmittedAt());
        ad2.setReason("Dehydration due to gastroenteritis");
        admissions.save(ad2);
        billing.openInvoice(p8, ad2.getId());

        // Attendance for the last 5 days and leave requests
        List<Employee> staff = employees.findByStatus(Enums.EmployeeStatus.ACTIVE);
        for (int back = 5; back >= 1; back--) {
            LocalDate d = today.minusDays(back);
            if (d.getDayOfWeek() == DayOfWeek.SUNDAY) continue;
            int i = 0;
            for (Employee e : staff) {
                Attendance a = new Attendance();
                a.setEmployee(e);
                a.setDate(d);
                Enums.AttendanceStatus st = (i++ + back) % 9 == 0 ? Enums.AttendanceStatus.ABSENT : (i + back) % 11 == 0 ? Enums.AttendanceStatus.HALF_DAY : Enums.AttendanceStatus.PRESENT;
                a.setStatus(st);
                if (st != Enums.AttendanceStatus.ABSENT) {
                    a.setCheckIn(LocalTime.of(7, 45).plusMinutes((i * 7L) % 30));
                    a.setCheckOut(st == Enums.AttendanceStatus.HALF_DAY ? LocalTime.of(12, 30) : LocalTime.of(16, 30).plusMinutes((i * 5L) % 45));
                }
                attendance.save(a);
            }
        }
        leave(eNurse2, "ANNUAL", today.plusDays(7), today.plusDays(9), "Family function", Enums.LeaveStatus.PENDING);
        leave(eRec, "CASUAL", today.plusDays(3), today.plusDays(3), "Personal matter", Enums.LeaveStatus.PENDING);
        leave(eLab, "SICK", today.minusDays(12), today.minusDays(11), "Flu", Enums.LeaveStatus.APPROVED);
    }

    private Appointment appt(Patient p, Doctor d, LocalDateTime at, Enums.AppointmentStatus st, String reason) {
        Appointment a = new Appointment();
        a.setPatient(p);
        a.setDoctor(d);
        a.setStartAt(at);
        a.setEndAt(at.plusMinutes(15));
        a.setStatus(st);
        a.setReason(reason);
        a.setBookedBy("reception");
        a.setTokenNo(appointments.maxToken(d.getId(), at.toLocalDate().atStartOfDay(), at.toLocalDate().plusDays(1).atStartOfDay()) + 1);
        return appointments.saveAndFlush(a);
    }


    private void leave(Employee e, String type, LocalDate from, LocalDate to, String reason, Enums.LeaveStatus st) {
        LeaveRequest l = new LeaveRequest();
        l.setEmployee(e);
        l.setType(type);
        l.setFromDate(from);
        l.setToDate(to);
        l.setReason(reason);
        l.setStatus(st);
        if (st != Enums.LeaveStatus.PENDING) {
            l.setDecidedBy("admin");
            l.setDecidedAt(LocalDateTime.now().minusDays(13));
        }
        leaves.save(l);
    }
}
