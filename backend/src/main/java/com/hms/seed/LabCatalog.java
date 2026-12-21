package com.hms.seed;

import com.hms.domain.LabTest;
import com.hms.repo.LabTestRepo;
import com.hms.service.LabResults;
import com.hms.service.LabResults.Definition;
import com.hms.service.LabResults.Param;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;

/**
 * Standard test list as used by clinical laboratories in Sri Lanka: units and adult reference ranges
 * as printed on routine reports. The hospital's consultant pathologist should confirm the ranges
 * for the analysers in use; they can differ slightly between laboratories.
 *
 * Added once: a test that already has parameters is left as it is, so later edits are kept.
 */
final class LabCatalog {
    private LabCatalog() {}

    private record T(String code, String name, String sample, int price, Definition def) {}

    private static Param n(String name, String unit, Double low, Double high) {
        return new Param(null, name, unit, low, high, null, null, null, null);
    }

    private static Param n(String name, String unit, Double low, Double high, Double lowF, Double highF) {
        return new Param(null, name, unit, low, high, lowF, highF, null, null);
    }

    private static Param s(String section, Param p) {
        return new Param(section, p.name(), p.unit(), p.low(), p.high(), p.lowF(), p.highF(), p.ref(), p.normal());
    }

    private static Param q(String name, String normal) {
        return new Param(null, name, null, null, null, null, null, null, normal);
    }

    private static Param text(String name, String unit, String ref) {
        return new Param(null, name, unit, null, null, null, null, ref, null);
    }

    private static Param r(String name, String unit, Double low, Double high, String ref) {
        return new Param(null, name, unit, low, high, null, null, ref, null);
    }

    private static Definition d(String note, Param... p) {
        return new Definition(note, List.of(p));
    }

    private static List<T> tests() {
        List<T> l = new ArrayList<>();
        l.add(new T("FBC", "Full Blood Count", "Blood (EDTA)", 1200, d(null,
                n("White Blood Cells (WBC)", "×10³/µL", 4.0, 11.0),
                s("DIFFERENTIAL COUNT", n("Neutrophils", "%", 40.0, 75.0)),
                s("DIFFERENTIAL COUNT", n("Lymphocytes", "%", 20.0, 45.0)),
                s("DIFFERENTIAL COUNT", n("Monocytes", "%", 2.0, 10.0)),
                s("DIFFERENTIAL COUNT", n("Eosinophils", "%", 1.0, 6.0)),
                s("DIFFERENTIAL COUNT", n("Basophils", "%", 0.0, 1.0)),
                s("RED CELLS", n("Red Blood Cells (RBC)", "million/µL", 4.5, 5.5, 3.8, 4.8)),
                s("RED CELLS", n("Haemoglobin (Hb)", "g/dL", 13.0, 17.0, 12.0, 15.0)),
                s("RED CELLS", n("Packed Cell Volume (PCV)", "%", 40.0, 50.0, 36.0, 46.0)),
                s("RED CELLS", n("MCV", "fL", 80.0, 100.0)),
                s("RED CELLS", n("MCH", "pg", 27.0, 32.0)),
                s("RED CELLS", n("MCHC", "g/dL", 32.0, 36.0)),
                s("RED CELLS", n("RDW-CV", "%", 11.5, 14.5)),
                s("PLATELETS", n("Platelet Count", "×10³/µL", 150.0, 450.0)))));
        l.add(new T("ESR", "Erythrocyte Sedimentation Rate (ESR)", "Blood (Citrate)", 400, d(null,
                n("ESR", "mm/1st hr", 0.0, 15.0, 0.0, 20.0))));
        l.add(new T("CRP", "C-Reactive Protein (CRP)", "Serum", 1500, d(null,
                r("CRP", "mg/L", null, 6.0, "< 6.0"))));
        l.add(new T("FBS", "Fasting Blood Sugar (FBS)", "Plasma (Fluoride)", 400, d(
                "Fasting plasma glucose: 100 - 125 mg/dL impaired fasting glucose; 126 mg/dL or above suggests diabetes mellitus (repeat to confirm).",
                n("Fasting Plasma Glucose", "mg/dL", 70.0, 100.0))));
        l.add(new T("PPBS", "Post Prandial Blood Sugar (2 hrs)", "Plasma (Fluoride)", 400, d(
                "2 hours after meal: 140 - 199 mg/dL impaired glucose tolerance; 200 mg/dL or above suggests diabetes mellitus.",
                r("Plasma Glucose (2 hrs after meal)", "mg/dL", null, 140.0, "< 140"))));
        l.add(new T("RBS", "Random Blood Sugar (RBS)", "Plasma (Fluoride)", 400, d(null,
                n("Random Plasma Glucose", "mg/dL", 70.0, 140.0))));
        l.add(new T("HBA1C", "Glycated Haemoglobin (HbA1c)", "Blood (EDTA)", 2200, d(
                "HbA1c: below 5.7% non-diabetic; 5.7 - 6.4% pre-diabetes; 6.5% or above diabetes. Treatment target for most diabetics: below 7.0%.",
                n("HbA1c", "%", 4.0, 5.6))));
        l.add(new T("LIPID", "Lipid Profile", "Serum (12 hrs fasting)", 2500, d(
                "Desirable levels for adults (NCEP ATP III). LDL target is lower (below 100 or 70 mg/dL) for diabetics and heart patients.",
                r("Total Cholesterol", "mg/dL", null, 200.0, "< 200"),
                r("Triglycerides", "mg/dL", null, 150.0, "< 150"),
                r("HDL Cholesterol", "mg/dL", 40.0, null, "> 40"),
                r("LDL Cholesterol", "mg/dL", null, 130.0, "< 130"),
                n("VLDL Cholesterol", "mg/dL", 10.0, 40.0),
                r("Total Cholesterol / HDL Ratio", "", null, 5.0, "< 5.0"))));
        l.add(new T("SCR", "Serum Creatinine", "Serum", 800, d(null,
                n("Serum Creatinine", "mg/dL", 0.7, 1.3, 0.6, 1.1),
                r("eGFR (CKD-EPI)", "mL/min/1.73m²", 90.0, null, "> 90"))));
        l.add(new T("BU", "Blood Urea", "Serum", 700, d(null,
                n("Blood Urea", "mg/dL", 15.0, 45.0))));
        l.add(new T("ELEC", "Serum Electrolytes", "Serum", 1600, d(null,
                n("Sodium (Na+)", "mmol/L", 135.0, 145.0),
                n("Potassium (K+)", "mmol/L", 3.5, 5.1),
                n("Chloride (Cl-)", "mmol/L", 98.0, 107.0))));
        l.add(new T("LFT", "Liver Function Tests", "Serum", 3000, d(null,
                n("SGOT (AST)", "U/L", 0.0, 40.0, 0.0, 32.0),
                n("SGPT (ALT)", "U/L", 0.0, 41.0, 0.0, 33.0),
                n("Alkaline Phosphatase (ALP)", "U/L", 40.0, 129.0, 35.0, 104.0),
                n("Gamma GT (GGT)", "U/L", 10.0, 71.0, 6.0, 42.0),
                n("Total Bilirubin", "mg/dL", 0.3, 1.2),
                n("Direct Bilirubin", "mg/dL", 0.0, 0.3),
                n("Total Protein", "g/dL", 6.4, 8.3),
                n("Albumin", "g/dL", 3.5, 5.2),
                n("Globulin", "g/dL", 2.0, 3.5))));
        l.add(new T("TSH", "Thyroid Stimulating Hormone (TSH)", "Serum", 2800, d(null,
                n("TSH", "µIU/mL", 0.27, 4.2))));
        l.add(new T("FT4", "Free Thyroxine (FT4)", "Serum", 2800, d(null,
                n("Free T4", "ng/dL", 0.93, 1.7))));
        l.add(new T("UA", "Serum Uric Acid", "Serum", 800, d(null,
                n("Uric Acid", "mg/dL", 3.4, 7.0, 2.4, 5.7))));
        l.add(new T("CA", "Serum Calcium (Total)", "Serum", 900, d(null,
                n("Total Calcium", "mg/dL", 8.6, 10.2))));
        l.add(new T("UFR", "Urine Full Report (UFR)", "Urine (mid-stream)", 500, d(null,
                s("PHYSICAL EXAMINATION", text("Colour", "", "Pale yellow")),
                s("PHYSICAL EXAMINATION", text("Appearance", "", "Clear")),
                s("PHYSICAL EXAMINATION", n("Specific Gravity", "", 1.005, 1.030)),
                s("CHEMICAL EXAMINATION", n("pH", "", 4.5, 8.0)),
                s("CHEMICAL EXAMINATION", q("Protein (Albumin)", "Nil")),
                s("CHEMICAL EXAMINATION", q("Sugar", "Nil")),
                s("CHEMICAL EXAMINATION", q("Ketone Bodies", "Nil")),
                s("CHEMICAL EXAMINATION", q("Bile Pigments (Bilirubin)", "Nil")),
                s("CHEMICAL EXAMINATION", text("Urobilinogen", "", "Normal amount")),
                s("MICROSCOPIC EXAMINATION", n("Pus Cells", "/HPF", 0.0, 5.0)),
                s("MICROSCOPIC EXAMINATION", n("Red Cells", "/HPF", 0.0, 2.0)),
                s("MICROSCOPIC EXAMINATION", text("Epithelial Cells", "/HPF", "Few")),
                s("MICROSCOPIC EXAMINATION", q("Casts", "Nil")),
                s("MICROSCOPIC EXAMINATION", q("Crystals", "Nil")),
                s("MICROSCOPIC EXAMINATION", q("Organisms", "Nil")))));
        l.add(new T("NS1", "Dengue NS1 Antigen", "Serum", 2000, d(
                "A negative NS1 result does not exclude dengue. Correlate with platelet count and clinical findings.",
                q("Dengue NS1 Antigen", "Negative"))));
        l.add(new T("DENAB", "Dengue Antibody (IgM / IgG)", "Serum", 2500, d(null,
                q("Dengue IgM", "Negative"),
                q("Dengue IgG", "Negative"))));
        l.add(new T("BGRP", "Blood Group and Rh Type", "Blood (EDTA)", 500, d(null,
                text("ABO Group", "", ""),
                text("Rh (D) Type", "", ""))));
        return l;
    }

    /** Adds missing tests and fills in the parameters of tests that do not have them yet. */
    static void apply(LabTestRepo repo) {
        for (T t : tests()) {
            LabTest e = repo.findAll().stream().filter(x -> x.getCode().equalsIgnoreCase(t.code())).findFirst().orElse(null);
            if (e != null && e.getParameters() != null && !e.getParameters().isBlank()) continue;
            if (e == null) {
                e = new LabTest();
                e.setCode(t.code());
                e.setPrice(BigDecimal.valueOf(t.price()));
            }
            e.setName(t.name());
            e.setSampleType(t.sample());
            if (t.def().params().size() == 1) {
                Param p = t.def().params().get(0);
                e.setUnit(p.unit());
                e.setReferenceRange(new LabResults().refText(p, null));
            } else {
                e.setUnit("");
                e.setReferenceRange("See report");
            }
            e.setParameters(LabResults.toJson(t.def()));
            repo.save(e);
        }
    }
}
