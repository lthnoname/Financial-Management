package com.example.backend.budget;

import com.example.backend.common.AuthException;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Repository;

import java.math.BigDecimal;
import java.sql.ResultSet;
import java.sql.SQLException;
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

    // The lateral aggregate uses idx_transactions_budget_spending_cover (Index-Only Scan),
    // once per matching budget in one database round trip.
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

    // Single-round-trip detail lookup: checks ownership (b.user_id) while skipping
    // the LATERAL transaction scan whenever the requester is not the budget owner.
    static final String FIND_OWNED_BY_ID = """
            SELECT b.id, b.user_id, b.start_date, b.category_id, c.name AS category_name,
                   b.amount, COALESCE(spent.total, 0) AS spent_amount
            FROM budgets b
            JOIN categories c ON c.id = b.category_id
            LEFT JOIN LATERAL (
                SELECT SUM(t.amount) AS total
                FROM transactions t
                WHERE b.user_id = ?
                  AND t.user_id = b.user_id AND t.category_id = b.category_id
                  AND t.transaction_date >= b.start_date AND t.transaction_date <= b.end_date
                  AND t.is_deleted = FALSE AND c.type = 'EXPENSE'
            ) spent ON TRUE
            WHERE b.id = ?
            """;

    // Single-pass monthly aggregation backed by idx_transactions_monthly_spending_cover:
    // aggregates all active expenses for the requested month in one scan, then joins budgets.
    static final String LIST_FOR_MONTH = """
            WITH monthly_spending AS (
                SELECT t.category_id, SUM(t.amount) AS total
                FROM transactions t
                WHERE t.user_id = ?
                  AND t.transaction_date >= ?
                  AND t.transaction_date <= ?
                  AND t.is_deleted = FALSE
                  AND t.category_id IS NOT NULL
                GROUP BY t.category_id
            )
            SELECT b.id, b.start_date, b.category_id, c.name AS category_name,
                   b.amount,
                   CASE WHEN c.type = 'EXPENSE' THEN COALESCE(s.total, 0) ELSE 0 END AS spent_amount
            FROM budgets b
            JOIN categories c ON c.id = b.category_id
            LEFT JOIN monthly_spending s ON s.category_id = b.category_id
            WHERE b.user_id = ? AND b.start_date = ?
            ORDER BY b.start_date DESC, c.name, b.id
            """;

    record OwnedBudget(Integer userId, BudgetResponse response) {}

    public List<BudgetResponse> list(Integer userId, YearMonth month) {
        if (month != null) {
            LocalDate startDate = month.atDay(1);
            LocalDate endDate = month.atEndOfMonth();
            return jdbc.query(
                    LIST_FOR_MONTH,
                    (row, index) -> mapBudgetResponse(row),
                    userId, startDate, endDate, userId, startDate);
        }
        return jdbc.query(
                WITH_PROGRESS + " WHERE b.user_id = ? ORDER BY b.start_date DESC, c.name, b.id",
                (row, index) -> mapBudgetResponse(row),
                userId);
    }

    public BudgetResponse get(Integer userId, Integer id) {
        return jdbc.query(
                        WITH_PROGRESS + " WHERE b.user_id = ? AND b.id = ?",
                        (row, index) -> mapBudgetResponse(row),
                        userId, id)
                .stream()
                .findFirst()
                .orElseThrow(() -> new AuthException(HttpStatus.NOT_FOUND, "Không tìm thấy ngân sách."));
    }

    Optional<OwnedBudget> findOwnedById(Integer requesterUserId, Integer id) {
        return jdbc.query(
                        FIND_OWNED_BY_ID,
                        (row, index) -> new OwnedBudget(row.getInt("user_id"), mapBudgetResponse(row)),
                        requesterUserId, id)
                .stream()
                .findFirst();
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

    private static BudgetResponse mapBudgetResponse(ResultSet row) throws SQLException {
        return BudgetResponse.from(
                row.getInt("id"),
                YearMonth.from(row.getObject("start_date", LocalDate.class)).toString(),
                row.getInt("category_id"),
                row.getString("category_name"),
                row.getBigDecimal("amount"),
                row.getBigDecimal("spent_amount"));
    }
}
