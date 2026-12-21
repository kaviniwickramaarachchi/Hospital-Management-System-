package com.hms.service;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.hms.domain.Enums;
import com.hms.domain.LabOrderItem;
import com.hms.domain.LabTest;
import org.springframework.stereotype.Service;
import tools.jackson.core.type.TypeReference;
import tools.jackson.databind.json.JsonMapper;

import java.util.*;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Report parameters of a lab test (units, reference ranges) and the results entered for them.
 * Values outside the range are flagged H or L, as on a Sri Lankan lab report.
 */
@Service
public class LabResults {

    /**
     * One line on the report. low/high are the adult range (lowF/highF for women when different).
     * ref replaces the printed range; normal is the expected answer of a non-numeric line (e.g. "Nil", "Negative").
     */
    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record Param(String section, String name, String unit, Double low, Double high, Double lowF, Double highF,
                        String ref, String normal) {}

    /** All parameters of a test, plus an optional interpretation note printed under it. */
    @JsonInclude(JsonInclude.Include.NON_NULL)
    public record Definition(String note, List<Param> params) {}

    private static final JsonMapper JSON = JsonMapper.builder().build();
    private static final Pattern RANGE = Pattern.compile("^\\s*([0-9.]+)\\s*-\\s*([0-9.]+)\\s*$");
    private static final Pattern BELOW = Pattern.compile("^\\s*<\\s*([0-9.]+)\\s*$");

    public Definition definition(LabTest t) {
        if (t.getParameters() != null && !t.getParameters().isBlank()) {
            try {
                return JSON.readValue(t.getParameters(), Definition.class);
            } catch (RuntimeException ignored) {
                // fall back to the single-value form below
            }
        }
        // Older single-value tests: one line with the test's own unit and range
        Double low = null, high = null;
        String r = t.getReferenceRange() == null ? "" : t.getReferenceRange();
        Matcher m = RANGE.matcher(r);
        if (m.matches()) {
            low = Double.valueOf(m.group(1));
            high = Double.valueOf(m.group(2));
        } else if ((m = BELOW.matcher(r)).matches()) {
            high = Double.valueOf(m.group(1));
        }
        return new Definition(null, List.of(new Param(null, t.getName(), t.getUnit(), low, high, null, null,
                low == null && high == null ? t.getReferenceRange() : null, null)));
    }

    public Map<String, String> values(LabOrderItem i) {
        if (i.getResults() != null && !i.getResults().isBlank()) {
            try {
                return JSON.readValue(i.getResults(), new TypeReference<LinkedHashMap<String, String>>() {});
            } catch (RuntimeException ignored) {
                // show the summary value instead
            }
        }
        Map<String, String> m = new LinkedHashMap<>();
        if (i.getResultValue() != null) m.put(definition(i.getTest()).params().get(0).name(), i.getResultValue());
        return m;
    }

    private static boolean female(Enums.Gender g) {
        return g == Enums.Gender.FEMALE;
    }

    /** The reference range printed for this patient. */
    public String refText(Param p, Enums.Gender g) {
        if (p.ref() != null && !p.ref().isBlank()) return p.ref();
        if (p.normal() != null) return p.normal();
        Double lo = female(g) && p.lowF() != null ? p.lowF() : p.low();
        Double hi = female(g) && p.highF() != null ? p.highF() : p.high();
        if (lo != null && hi != null) {
            // Same number of decimals on both sides, as printed on reports: 4.0 - 11.0, 1.005 - 1.030
            int dp = Math.max(dec(lo), dec(hi));
            if (dp == 0 && hi <= 20) dp = 1;
            return String.format("%." + dp + "f - %." + dp + "f", lo, hi);
        }
        if (hi != null) return "< " + num(hi);
        if (lo != null) return "> " + num(lo);
        return "";
    }

    /** "H", "L", "*" (not the expected answer) or "" when normal or not checkable. */
    public String flag(Param p, Enums.Gender g, String value) {
        if (value == null || value.isBlank()) return "";
        if (p.normal() != null) return value.trim().equalsIgnoreCase(p.normal()) ? "" : "*";
        Double v = parse(value);
        if (v == null) return "";
        Double lo = female(g) && p.lowF() != null ? p.lowF() : p.low();
        Double hi = female(g) && p.highF() != null ? p.highF() : p.high();
        if (lo != null && v < lo) return "L";
        if (hi != null && v > hi) return "H";
        return "";
    }

    /**
     * Stores the values entered by the lab, works out the overall flag and a one-line summary for lists.
     * A flag picked by the lab wins when it is Critical, or when nothing could be checked automatically.
     */
    public void apply(LabOrderItem i, Map<String, String> entered, Enums.ResultFlag picked, Enums.Gender g) {
        Definition def = definition(i.getTest());
        Map<String, String> clean = new LinkedHashMap<>();
        List<String> abnormal = new ArrayList<>();
        boolean high = false, low = false, odd = false;
        for (Param p : def.params()) {
            String v = entered.get(p.name());
            if (v == null || v.isBlank()) continue;
            v = v.trim();
            clean.put(p.name(), v);
            String f = flag(p, g, v);
            if (f.equals("H")) high = true;
            if (f.equals("L")) low = true;
            if (f.equals("*")) odd = true;
            if (!f.isEmpty()) abnormal.add(p.name() + " " + v + (f.equals("*") ? "" : " " + f));
        }
        if (clean.isEmpty()) throw com.hms.common.ApiException.bad("Enter at least one result");
        i.setResults(JSON.writeValueAsString(clean));

        String summary;
        if (def.params().size() == 1) {
            summary = clean.values().iterator().next();
        } else if (abnormal.isEmpty()) {
            summary = "Within reference range";
        } else {
            summary = String.join("; ", abnormal);
        }
        i.setResultValue(summary.length() > 200 ? summary.substring(0, 197) + "..." : summary);

        Enums.ResultFlag flag;
        if (picked == Enums.ResultFlag.CRITICAL) flag = picked;
        else if (high) flag = Enums.ResultFlag.HIGH;
        else if (low) flag = Enums.ResultFlag.LOW;
        else if (picked != null) flag = picked;
        else flag = Enums.ResultFlag.NORMAL;
        if (odd && flag == Enums.ResultFlag.NORMAL && picked == null) flag = Enums.ResultFlag.HIGH;
        i.setFlag(flag);
    }

    public static String toJson(Definition d) {
        return JSON.writeValueAsString(d);
    }

    private static Double parse(String s) {
        Matcher m = Pattern.compile("^[<>]?\\s*(-?[0-9]+(\\.[0-9]+)?)").matcher(s.trim().replace(",", ""));
        return m.find() ? Double.valueOf(m.group(1)) : null;
    }

    private static int dec(double d) {
        String s = java.math.BigDecimal.valueOf(d).stripTrailingZeros().toPlainString();
        return s.contains(".") ? s.length() - s.indexOf('.') - 1 : 0;
    }

    private static String num(double d) {
        return d == Math.rint(d) ? String.valueOf((long) d) : String.valueOf(d);
    }
}
