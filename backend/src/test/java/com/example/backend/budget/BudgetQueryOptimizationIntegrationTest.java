package com.example.backend.budget;

import com.example.backend.common.AuthException;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.http.HttpStatus;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;

import java.math.BigDecimal;
import java.sql.Date;
import java.time.LocalDate;
import java.time.YearMonth;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.stream.Collectors;

import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(properties = {"spring.flyway.enabled=true", "spring.jpa.hibernate.ddl-auto=validate"})
@ActiveProfiles("test")
class BudgetQueryOptimizationIntegrationTest {

    @Autowired
    private BudgetRepository budgetRepository;

    @Autowired
    private BudgetService budgetService;

    @Autowired
    private JdbcTemplate jdbc;

    private final List<Integer> createdUserIds = new ArrayList<>();
    private Integer ownerId;
    private Integer otherId;

    @BeforeEach
    void setup() {
        ownerId = createUser("opt-owner");
        otherId = createUser("opt-other");
    }

    @AfterEach
    void cleanup() {
        for (Integer userId : createdUserIds) {
            jdbc.update("DELETE FROM budgets WHERE user_id = ?", userId);
            jdbc.update("DELETE FROM transactions WHERE user_id = ?", userId);
        }
        for (Integer userId : createdUserIds) {
            jdbc.update("DELETE FROM categories WHERE user_id = ?", userId);
            jdbc.update("DELETE FROM users WHERE id = ?", userId);
        }
        createdUserIds.clear();
    }

    @Test
    void monthlyAndSingleBudgetQueriesMatchExactRulesAcrossEdgeCases() {
        Integer foodId = createCategory(ownerId, "Opt Ăn uống", "EXPENSE");
        Integer moveId = createCategory(ownerId, "Opt Di chuyển", "EXPENSE");
        Integer emptyId = createCategory(ownerId, "Opt Giải trí", "EXPENSE");
        Integer incomeId = createCategory(ownerId, "Opt Lương", "INCOME");
        Integer otherFoodId = createCategory(otherId, "Opt Ăn uống khác", "EXPENSE");

        // Leap-year February boundaries & exclusions
        insertTransaction(ownerId, foodId, "10.15", LocalDate.of(2024, 2, 1), false);
        insertTransaction(ownerId, foodId, "20.35", LocalDate.of(2024, 2, 29), false);
        insertTransaction(ownerId, foodId, "99.00", LocalDate.of(2024, 1, 31), false);
        insertTransaction(ownerId, foodId, "99.00", LocalDate.of(2024, 3, 1), false);
        insertTransaction(ownerId, foodId, "99.00", LocalDate.of(2024, 2, 15), true); // soft-deleted
        insertTransaction(otherId, foodId, "99.00", LocalDate.of(2024, 2, 15), false); // other user
        insertTransaction(ownerId, moveId, "85.00", LocalDate.of(2024, 2, 10), false);
        insertTransaction(ownerId, incomeId, "500.00", LocalDate.of(2024, 2, 10), false);
        insertTransaction(otherId, otherFoodId, "200.00", LocalDate.of(2024, 2, 10), false);

        Integer foodBudgetId = createBudget(ownerId, foodId, YearMonth.of(2024, 2), "100.00");
        Integer moveBudgetId = createBudget(ownerId, moveId, YearMonth.of(2024, 2), "100.00");
        Integer emptyBudgetId = createBudget(ownerId, emptyId, YearMonth.of(2024, 2), "100.00");

        List<BudgetResponse> monthList = budgetRepository.list(ownerId, YearMonth.of(2024, 2));
        List<BudgetResponse> allList = budgetRepository.list(ownerId, null);

        assertEquals(3, monthList.size());
        assertEquals(allList, monthList);

        Map<Integer, BudgetResponse> byId = monthList.stream()
                .collect(Collectors.toMap(BudgetResponse::id, b -> b));

        assertEquals(0, new BigDecimal("30.50").compareTo(byId.get(foodBudgetId).spentAmount()));
        assertEquals(BudgetResponse.WarningStatus.NORMAL, byId.get(foodBudgetId).warningStatus());

        assertEquals(0, new BigDecimal("85.00").compareTo(byId.get(moveBudgetId).spentAmount()));
        assertEquals(BudgetResponse.WarningStatus.NEAR_LIMIT, byId.get(moveBudgetId).warningStatus());

        assertEquals(0, BigDecimal.ZERO.compareTo(byId.get(emptyBudgetId).spentAmount()));
        assertEquals(0, new BigDecimal("100.00").compareTo(byId.get(emptyBudgetId).remainingAmount()));

        BudgetResponse single = budgetService.get(ownerId, foodBudgetId);
        assertEquals(byId.get(foodBudgetId), single);
    }

    @Test
    void getBudgetDetailEnforcesNotFoundAndForbiddenInSingleQuery() {
        Integer foodId = createCategory(ownerId, "Opt Ăn uống detail", "EXPENSE");
        Integer budgetId = createBudget(ownerId, foodId, YearMonth.of(2026, 11), "500000.00");

        BudgetResponse detail = budgetService.get(ownerId, budgetId);
        assertEquals(budgetId, detail.id());

        AuthException forbidden = assertThrows(AuthException.class, () -> budgetService.get(otherId, budgetId));
        assertEquals(HttpStatus.FORBIDDEN, forbidden.getStatus());

        AuthException notFound = assertThrows(AuthException.class, () -> budgetService.get(ownerId, Integer.MAX_VALUE));
        assertEquals(HttpStatus.NOT_FOUND, notFound.getStatus());
    }

    @Test
    void optimizedBudgetQueriesUseCoveringIndexesAndStayFastWithTenThousandTransactions() {
        List<String> v9Indexes = jdbc.queryForList("""
                SELECT indexname
                FROM pg_indexes
                WHERE indexname IN (
                    'idx_transactions_budget_spending_cover',
                    'idx_transactions_monthly_spending_cover',
                    'idx_budgets_user_start_date'
                )
                """, String.class);
        assertEquals(3, v9Indexes.size(), "All 3 V9 covering indexes must be present");

        List<Integer> expenseCategories = new ArrayList<>();
        for (int i = 1; i <= 6; i++) {
            expenseCategories.add(createCategory(ownerId, "Chi tiêu " + i, "EXPENSE"));
        }
        Integer otherCatId = createCategory(otherId, "Chi tiêu khác", "EXPENSE");

        // Batch insert 10,000 transactions across 12 months, mixing active, soft-deleted, and other-user rows.
        List<Object[]> batch = new ArrayList<>(10_000);
        BigDecimal[] expectedPerCat = new BigDecimal[6];
        for (int i = 0; i < 6; i++) {
            expectedPerCat[i] = BigDecimal.ZERO;
        }

        LocalDate targetStart = LocalDate.of(2026, 11, 1);
        for (int i = 0; i < 10_000; i++) {
            int monthOffset = i % 12;
            LocalDate txDate = LocalDate.of(2026, 1, 1).plusMonths(monthOffset).plusDays(i % 27);
            boolean isOtherUser = (i % 10 == 0);
            boolean isDeleted = (i % 7 == 0);
            int catIdx = (i / 12) % 6;
            Integer uid = isOtherUser ? otherId : ownerId;
            Integer cid = isOtherUser ? otherCatId : expenseCategories.get(catIdx);
            BigDecimal amount = BigDecimal.valueOf(10_000L + (i % 90) * 1_000L).setScale(2);

            batch.add(new Object[]{uid, cid, amount, Date.valueOf(txDate), "seed-" + i, isDeleted});

            if (!isOtherUser && !isDeleted && YearMonth.from(txDate).equals(YearMonth.from(targetStart))) {
                expectedPerCat[catIdx] = expectedPerCat[catIdx].add(amount);
            }
        }
        jdbc.batchUpdate(
                "INSERT INTO transactions (user_id, category_id, amount, transaction_date, note, is_deleted) VALUES (?, ?, ?, ?, ?, ?)",
                batch);

        List<Integer> targetBudgetIds = new ArrayList<>();
        for (Integer catId : expenseCategories) {
            targetBudgetIds.add(createBudget(ownerId, catId, YearMonth.of(2026, 11), "50000000.00"));
        }
        createBudget(ownerId, expenseCategories.get(0), YearMonth.of(2026, 10), "50000000.00");

        jdbc.execute("ANALYZE transactions");
        jdbc.execute("ANALYZE budgets");

        YearMonth targetMonth = YearMonth.of(2026, 11);
        LocalDate targetEnd = targetMonth.atEndOfMonth();
        String monthlyPlan = String.join("\n", jdbc.queryForList(
                "EXPLAIN (ANALYZE, FORMAT TEXT) " + BudgetRepository.LIST_FOR_MONTH,
                String.class,
                ownerId, Date.valueOf(targetStart), Date.valueOf(targetEnd), ownerId, Date.valueOf(targetStart)));
        assertFalse(monthlyPlan.contains("Seq Scan on transactions"),
                "Monthly budget query must not sequentially scan transactions:\n" + monthlyPlan);
        assertTrue(monthlyPlan.contains("Index"),
                "Monthly budget query should use an index scan:\n" + monthlyPlan);

        String singlePlan = String.join("\n", jdbc.queryForList(
                "EXPLAIN (ANALYZE, FORMAT TEXT) " + BudgetRepository.FIND_OWNED_BY_ID,
                String.class,
                ownerId, targetBudgetIds.get(0)));
        assertFalse(singlePlan.contains("Seq Scan on transactions"),
                "Single budget query must not sequentially scan transactions:\n" + singlePlan);
        assertTrue(singlePlan.contains("Index"),
                "Single budget query should use an index scan:\n" + singlePlan);

        long startNs = System.nanoTime();
        List<BudgetResponse> monthlyResult = budgetService.list(ownerId, "2026-11");
        List<BudgetResponse> allMonthsResult = budgetService.list(ownerId, null);
        long elapsedMs = (System.nanoTime() - startNs) / 1_000_000;

        assertTrue(elapsedMs < 2_000, "Budget queries exceeded 2s NFR-04 threshold: " + elapsedMs + "ms");
        assertEquals(6, monthlyResult.size());
        assertEquals(7, allMonthsResult.size());

        Map<Integer, BigDecimal> actualByCategory = monthlyResult.stream()
                .collect(Collectors.toMap(BudgetResponse::categoryId, BudgetResponse::spentAmount));
        for (int i = 0; i < 6; i++) {
            assertTrue(expectedPerCat[i].signum() > 0, "Expected non-zero spending for category " + i);
            assertEquals(0, expectedPerCat[i].compareTo(actualByCategory.get(expenseCategories.get(i))),
                    "Mismatch for category index " + i);
        }
    }

    private Integer createUser(String prefix) {
        String identifier = prefix + "-" + UUID.randomUUID();
        Integer id = jdbc.queryForObject(
                "INSERT INTO users (identifier, password, full_name, verification_required) VALUES (?, 'hashed', ?, FALSE) RETURNING id",
                Integer.class,
                identifier,
                prefix);
        createdUserIds.add(id);
        return id;
    }

    private Integer createCategory(Integer userId, String name, String type) {
        return jdbc.queryForObject(
                "INSERT INTO categories (user_id, name, type, is_system, is_active) VALUES (?, ?, ?, FALSE, TRUE) RETURNING id",
                Integer.class,
                userId,
                name,
                type);
    }

    private Integer createBudget(Integer userId, Integer categoryId, YearMonth month, String limitAmount) {
        return jdbc.queryForObject(
                "INSERT INTO budgets (user_id, category_id, amount, start_date, end_date) VALUES (?, ?, ?, ?, ?) RETURNING id",
                Integer.class,
                userId,
                categoryId,
                new BigDecimal(limitAmount),
                Date.valueOf(month.atDay(1)),
                Date.valueOf(month.atEndOfMonth()));
    }

    private void insertTransaction(Integer userId, Integer categoryId, String amount, LocalDate date, boolean deleted) {
        jdbc.update(
                "INSERT INTO transactions (user_id, category_id, amount, transaction_date, note, is_deleted) VALUES (?, ?, ?, ?, 'test', ?)",
                userId,
                categoryId,
                new BigDecimal(amount),
                Date.valueOf(date),
                deleted);
    }
}
