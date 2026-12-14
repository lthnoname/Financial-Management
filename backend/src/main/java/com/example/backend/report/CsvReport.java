package com.example.backend.report;

import java.nio.charset.StandardCharsets;

final class CsvReport {
    private CsvReport() {}

    static byte[] write(ReportService.Details report) {
        // The BOM lets Excel identify UTF-8 when opened directly.
        StringBuilder csv = new StringBuilder("\uFEFFdate,type,category,amount,currency,note\r\n");
        for (var row : report.transactions()) {
            csv.append(row.date()).append(',')
                    .append(row.type()).append(',')
                    .append(quotedText(row.category())).append(',')
                    .append(row.amount().toPlainString()).append(',')
                    .append(report.currency()).append(',')
                    .append(quotedText(row.note())).append("\r\n");
        }
        return csv.toString().getBytes(StandardCharsets.UTF_8);
    }

    private static String quotedText(String value) {
        if (value == null || value.isEmpty()) {
            return "\"\"";
        }
        int firstVisible = 0;
        while (firstVisible < value.length() && Character.isWhitespace(value.charAt(firstVisible))) {
            firstVisible++;
        }
        // Formula-like user input is exported as text even after opening in a spreadsheet.
        if ("\t\r\n".indexOf(value.charAt(0)) >= 0
                || (firstVisible < value.length() && "=+-@＝＋－＠".indexOf(value.charAt(firstVisible)) >= 0)) {
            value = "'" + value;
        }
        return "\"" + value.replace("\"", "\"\"") + "\"";
    }
}
