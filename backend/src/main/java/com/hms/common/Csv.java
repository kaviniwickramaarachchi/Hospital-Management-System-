package com.hms.common;

import java.util.List;
import java.util.Map;
import java.util.stream.Collectors;

public final class Csv {
    private Csv() {}

    public static String of(List<String> columns, List<Map<String, Object>> rows) {
        StringBuilder sb = new StringBuilder();
        sb.append(columns.stream().map(Csv::cell).collect(Collectors.joining(","))).append("\r\n");
        for (Map<String, Object> r : rows) {
            sb.append(columns.stream().map(c -> cell(r.get(c))).collect(Collectors.joining(","))).append("\r\n");
        }
        return sb.toString();
    }

    private static String cell(Object v) {
        if (v == null) return "";
        String s = v.toString();
        // Neutralise spreadsheet formula injection
        if (!s.isEmpty() && "=+-@".indexOf(s.charAt(0)) >= 0 && !s.matches("-?\\d+(\\.\\d+)?")) s = "'" + s;
        if (s.contains(",") || s.contains("\"") || s.contains("\n")) s = "\"" + s.replace("\"", "\"\"") + "\"";
        return s;
    }
}
