package com.example.backend.budget;

import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;
import com.example.backend.common.AuthException;
import org.springframework.http.HttpStatus;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.List;
import java.util.Optional;

@Repository
public class BudgetRepository {
    private final JdbcTemplate jdbc;

    public BudgetRepository(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    // The lateral aggregate uses the active transaction index, once per matching budget
    // in one database round trip. Never include another user's or a deleted transaction.
    private static final String WITH_PROGRESS = """
            SELECT b.id, b.start_date, b.category_id, c.name AS category_name,
                   b.amount, COALESCE(spent.total, 0) AS spent_amount
            FROM budgets b
            JOIN categories c ON c.id = b.category_id
            LEFT JOIN LATERAL (
                SELECT SUM(t.amount) AS total
                FROM transactions t
                WHERE t.user_id = b.user_id AND t.category_id = b.category_id
                  AND t.transaction_date >= b.start_date AND t.transaction_date <= b.end_date
                  AND t.is_deleted = FALSE AND c.type = 'EXPENSE'
            ) spent ON TRUE
            """;

    public List<BudgetResponse> list(Integer userId, YearMonth month) {
        String sql = WITH_PROGRESS + " WHERE b.user_id = ?";
        var parameters = new java.util.ArrayList<Object>();
        parameters.add(userId);
        if (month != null) {
            sql += " AND b.start_date = ?";
            parameters.add(month.atDay(1));
        }
        sql += " ORDER BY b.start_date DESC, c.name, b.id";
        return jdbc.query(sql, (row, index) -> BudgetResponse.from(
                row.getInt("id"), YearMonth.from(row.getObject("start_date", LocalDate.class)).toString(),
                row.getInt("category_id"), row.getString("category_name"),
                row.getBigDecimal("amount"), row.getBigDecimal("spent_amount")), parameters.toArray());
    }

    public BudgetResponse get(Integer userId, Integer id) {
        return jdbc.query(WITH_PROGRESS + " WHERE b.user_id = ? AND b.id = ?",
                (row, index) -> BudgetResponse.from(row.getInt("id"),
                        YearMonth.from(row.getObject("start_date", LocalDate.class)).toString(),
                        row.getInt("category_id"), row.getString("category_name"),
                        row.getBigDecimal("amount"), row.getBigDecimal("spent_amount")), userId, id)
                .stream().findFirst()
                .orElseThrow(() -> new AuthException(HttpStatus.NOT_FOUND, "Không tìm thấy ngân sách."));
    }

    public Optional<Integer> owner(Integer id, boolean forUpdate) {
        return jdbc.query("SELECT user_id FROM budgets WHERE id = ?" + (forUpdate ? " FOR UPDATE" : ""),
                (row, index) -> row.getInt("user_id"), id).stream().findFirst();
    }

    public Integer create(Integer userId, Integer categoryId, YearMonth month, BigDecimal amount) {
        return jdbc.queryForObject("""
                INSERT INTO budgets (user_id, category_id, amount, start_date, end_date)
                VALUES (?, ?, ?, ?, ?) RETURNING id
                """, Integer.class, userId, categoryId, amount, month.atDay(1), month.atEndOfMonth());
    }

    public void update(Integer userId, Integer id, BigDecimal amount) {
        jdbc.update("UPDATE budgets SET amount = ? WHERE id = ? AND user_id = ?", amount, id, userId);
    }

    public void delete(Integer userId, Integer id) {
        jdbc.update("DELETE FROM budgets WHERE id = ? AND user_id = ?", id, userId);
    }
}
