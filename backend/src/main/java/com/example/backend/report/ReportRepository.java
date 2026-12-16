package com.example.backend.report;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.List;

import org.springframework.jdbc.core.simple.JdbcClient;
import org.springframework.stereotype.Repository;

@Repository
class ReportRepository {
    // The deployed schema stores the transaction type on its category.
    private static final String TRANSACTIONS = """
            FROM transactions t
            JOIN categories c ON c.id = t.category_id AND c.user_id = t.user_id
            WHERE t.user_id = :userId
              AND t.is_deleted = FALSE
              AND t.transaction_date BETWEEN :fromDate AND :toDate
            """;

    private final JdbcClient jdbc;

    ReportRepository(JdbcClient jdbc) {
        this.jdbc = jdbc;
    }

    List<MonthlyTotal> monthly(Integer userId, ReportFilter filter) {
        return query("""
                SELECT date_trunc('month', t.transaction_date::timestamp)::date AS month,
                       COALESCE(SUM(t.amount) FILTER (WHERE c.type = 'INCOME'), 0) AS income,
                       COALESCE(SUM(t.amount) FILTER (WHERE c.type = 'EXPENSE'), 0) AS expense
                """, " GROUP BY 1", userId, filter)
                .query((row, index) -> new MonthlyTotal(
                        YearMonth.from(row.getObject("month", LocalDate.class)),
                        row.getBigDecimal("income"), row.getBigDecimal("expense")))
                .list();
    }

    List<CategoryTotal> categories(Integer userId, ReportFilter filter) {
        return query("""
                SELECT c.id, c.name, SUM(t.amount) AS amount
                """, " GROUP BY c.id, c.name ORDER BY amount DESC, c.id", userId, filter)
                .query((row, index) -> new CategoryTotal(row.getInt("id"), row.getString("name"),
                        row.getBigDecimal("amount")))
                .list();
    }

    List<TransactionRow> details(Integer userId, ReportFilter filter) {
        return query("""
                SELECT t.transaction_date, c.type, c.name, t.amount, t.note
                """, " ORDER BY t.transaction_date DESC, t.id DESC", userId, filter)
                .query((row, index) -> new TransactionRow(row.getObject("transaction_date", LocalDate.class),
                        ReportFilter.Type.valueOf(row.getString("type")), row.getString("name"),
                        row.getBigDecimal("amount"), row.getString("note")))
                .list();
    }

    private JdbcClient.StatementSpec query(String select, String tail, Integer userId, ReportFilter filter) {
        String typeCondition = filter.type() == null ? "" : " AND c.type = :type";
        String categoryCondition = filter.categoryId() == null ? "" : " AND c.id = :categoryId";
        var query = jdbc.sql(select + TRANSACTIONS + typeCondition + categoryCondition + tail)
                .param("userId", userId)
                .param("fromDate", filter.from())
                .param("toDate", filter.to());
        if (filter.type() != null) {
            query.param("type", filter.type().name());
        }
        if (filter.categoryId() != null) {
            query.param("categoryId", filter.categoryId());
        }
        return query;
    }

    record MonthlyTotal(YearMonth month, BigDecimal income, BigDecimal expense) {}

    record CategoryTotal(int id, String name, BigDecimal amount) {}

    record TransactionRow(LocalDate date, ReportFilter.Type type, String category, BigDecimal amount, String note) {}
}
