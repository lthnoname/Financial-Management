package com.example.backend.report;

import java.time.LocalDate;
import java.time.YearMonth;

record ReportFilter(LocalDate from, LocalDate to, Type type, Integer categoryId) {
    enum Type {
        INCOME, EXPENSE
    }

    ReportFilter {
        if (from.getYear() < 1 || to.getYear() > 9999 || from.isAfter(to)) {
            throw new IllegalArgumentException("Khoảng ngày không hợp lệ. Ngày bắt đầu phải trước hoặc bằng ngày kết thúc.");
        }
        if (categoryId != null && categoryId <= 0) {
            throw new IllegalArgumentException("categoryId phải lớn hơn 0.");
        }
    }

    static ReportFilter resolve(LocalDate from, LocalDate to, Type type, Integer categoryId, LocalDate today) {
        LocalDate end = to == null ? today : to;
        LocalDate start = from == null ? YearMonth.from(end).minusMonths(5).atDay(1) : from;
        return new ReportFilter(start, end, type, categoryId);
    }
}
