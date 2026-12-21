package com.hms.common;

import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Hospital sections and who looks after them.
 * <ul>
 *   <li>The Super Administrator (role ADMIN) has full access to everything, including all section administrators.</li>
 *   <li>Each section administrator sees and manages only the users, staff and recruitment of their own section.</li>
 *   <li>Patient records and patient activities belong to the Patient Manager, apart from the sections.</li>
 * </ul>
 */
public final class Sections {
    private Sections() {}

    public static final String IT = "IT";
    public static final String MEDICAL = "MEDICAL";
    public static final String ACCOUNTING = "ACCOUNTING";

    public static final String SUPER_ADMIN = "ADMIN";
    public static final String PATIENT_MANAGER = "PATIENT_MANAGER";

    /** Section administrator role → the section it manages. */
    public static final Map<String, String> ADMIN_OF = Map.of(
            "IT_ADMIN", IT,
            "MEDICAL_ADMIN", MEDICAL,
            "ACCOUNTS_ADMIN", ACCOUNTING);

    public static final List<String> SECTION_ADMIN_ROLES = List.of("IT_ADMIN", "MEDICAL_ADMIN", "ACCOUNTS_ADMIN");

    /** The staff roles that belong to each section, in display order. */
    public static final Map<String, List<String>> ROLES = new LinkedHashMap<>();
    public static final Map<String, String> TITLES = new LinkedHashMap<>();
    static {
        ROLES.put(IT, List.of("IT_ADMIN"));
        ROLES.put(MEDICAL, List.of("DOCTOR", "NURSE", "LAB_TECHNICIAN", "PHARMACIST", "RECEPTIONIST"));
        ROLES.put(ACCOUNTING, List.of("ACCOUNTANT", "AUDIT_ACCOUNTANT"));
        TITLES.put(IT, "Section 1 - IT Department");
        TITLES.put(MEDICAL, "Section 2 - Medical and Hospital Staff");
        TITLES.put(ACCOUNTING, "Section 3 - Accounting Department");
    }

    public static boolean isSection(String s) {
        return s != null && ROLES.containsKey(s);
    }

    public static boolean superAdmin() {
        return Current.has("ROLE_" + SUPER_ADMIN);
    }

    /** The section of the signed-in section administrator, or null for the Super Administrator (all sections). */
    public static String mine() {
        if (superAdmin()) return null;
        Current.Principal p = Current.principal();
        String s = p == null ? null : ADMIN_OF.get(p.role());
        if (s == null) throw ApiException.forbidden("Only administrators can do this");
        return s;
    }

    /** The section a staff role belongs to (null for the Super Administrator, section administrators of other sections, patients). */
    public static String ofRole(String role) {
        for (var e : ROLES.entrySet()) if (e.getValue().contains(role)) return e.getKey();
        return null;
    }

    /** Can the signed-in administrator see users with this role? */
    public static boolean canSeeRole(String role) {
        if (superAdmin()) return true;
        String mine = mine();
        return ROLES.get(mine).contains(role);
    }

    /**
     * Can the signed-in administrator create or change users with this role?
     * Section administrator accounts (and the Super Administrator) are managed by the Super Administrator only.
     */
    public static boolean canManageRole(String role) {
        if (superAdmin()) return true;
        if (SUPER_ADMIN.equals(role) || SECTION_ADMIN_ROLES.contains(role)) return false;
        return ROLES.get(mine()).contains(role);
    }

    /** Can the signed-in administrator see and manage an employee of this section? */
    public static boolean inScope(String employeeSection) {
        if (superAdmin()) return true;
        return mine().equals(employeeSection);
    }

    public static void check(String employeeSection) {
        if (!inScope(employeeSection)) throw ApiException.forbidden("This person belongs to another section; only that section's administrator or the Super Administrator can manage them");
    }
}
