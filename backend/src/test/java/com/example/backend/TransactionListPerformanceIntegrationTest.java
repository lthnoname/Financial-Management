package com.example.backend;

import com.example.backend.config.JwtService;
import com.example.backend.user.User;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;
import org.springframework.transaction.annotation.Transactional;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.sql.Date;
import java.time.LocalDate;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;
import java.util.function.Supplier;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;

@SpringBootTest(properties = {"spring.flyway.enabled=true", "spring.jpa.hibernate.ddl-auto=validate"})
@ActiveProfiles("test")
@AutoConfigureMockMvc
@Transactional
class TransactionListPerformanceIntegrationTest {
    private static final Logger LOGGER = LoggerFactory.getLogger(TransactionListPerformanceIntegrationTest.class);
    private static final String ENDPOINT = "/api/v1/transactions";
    private static final int DATASET_SIZE = 10_000;
    private static final int PAGE_SIZE = 100;
    private static final long TARGET_NANOS = 2_000_000_000L;

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired JwtService jwt;

    private Account owner;
    private Account other;
    private int firstExpenseCategory;
    private LocalDate today;

    @BeforeEach
    void setup() {
        today = LocalDate.now();
        owner = account("transaction-perf-owner");
        other = account("transaction-perf-other");

        List<Integer> expenseCategories = categories(owner.id(), "EXPENSE");
        List<Integer> incomeCategories = categories(owner.id(), "INCOME");
        firstExpenseCategory = expenseCategories.get(0);
        seedTransactions(expenseCategories, incomeCategories);

        // Sentinels prove the measured page still excludes soft-deleted and cross-user rows.
        jdbc.update("""
                INSERT INTO transactions (user_id, category_id, transaction_date, amount, note, is_deleted)
                VALUES (?, ?, ?, 99.00, 'deleted sentinel', TRUE)
                """, owner.id(), firstExpenseCategory, Date.valueOf(today));
        jdbc.update("""
                INSERT INTO transactions (user_id, category_id, transaction_date, amount, note)
                VALUES (?, ?, ?, 99.00, 'other-user sentinel')
                """, other.id(), categories(other.id(), "EXPENSE").get(0), Date.valueOf(today));
    }

    @Test
    void transactionListQueriesStayUnderTwoSecondsWithTenThousandActiveRows() throws Exception {
        LocalDate from = today.minusDays(30);
        assertIndexPlan("", "", "idx_transactions_user_date_active", owner.id());
        assertIndexPlan("", " AND t.transaction_date BETWEEN ? AND ?", "idx_transactions_user_date_active",
                owner.id(), Date.valueOf(from), Date.valueOf(today));
        assertIndexPlan("JOIN categories c ON c.id = t.category_id", " AND c.id = ?",
                "idx_transactions_user_category_date_active", owner.id(), firstExpenseCategory);
        assertIndexPlan("JOIN categories c ON c.id = t.category_id", " AND c.type = ?",
                "idx_transactions_category_id", owner.id(), "INCOME");

        assertEquals(DATASET_SIZE, countActiveTransactions(), "Benchmark must contain exactly 10,000 active rows");
        List<Scenario> scenarios = List.of(
                new Scenario("default", () -> request(), countActiveTransactions(), null, null, null, null),
                new Scenario("date range", () -> request().param("from", from.toString()).param("to", today.toString()),
                        countInRange(from, today), null, null, from, today),
                new Scenario("category", () -> request().param("categoryId", Integer.toString(firstExpenseCategory)),
                        countForCategory(firstExpenseCategory), null, firstExpenseCategory, null, null),
                new Scenario("type", () -> request().param("type", "INCOME"), countForType("INCOME"),
                        "INCOME", null, null, null));

        for (Scenario scenario : scenarios) {
            // Warm the JDBC connection and query plan before comparing noisy local measurements.
            var warmup = call(scenario.request().get());
            assertResponse(warmup, scenario);

            List<Long> samples = new ArrayList<>(5);
            for (int run = 0; run < 5; run++) {
                samples.add(call(scenario.request().get()).elapsedNanos());
            }
            samples.sort(Comparator.naturalOrder());
            long medianNanos = samples.get(2);
            LOGGER.info("NFR-04 {} median={}ms samples={}ms", scenario.name(), medianNanos / 1_000_000,
                    samples.stream().map(nanos -> nanos / 1_000_000).toList());
            assertTrue(medianNanos < TARGET_NANOS,
                    () -> scenario.name() + " median was " + medianNanos / 1_000_000 + " ms; samples=" + samples);
        }
    }

    private MockHttpServletRequestBuilder request() {
        return get(ENDPOINT)
                .header("Authorization", "Bearer " + owner.token())
                .param("page", "0")
                .param("size", Integer.toString(PAGE_SIZE));
    }

    private TimedResponse call(MockHttpServletRequestBuilder request) throws Exception {
        long start = System.nanoTime();
        var response = mvc.perform(request).andReturn().getResponse();
        long elapsed = System.nanoTime() - start;
        assertEquals(200, response.getStatus(), new String(response.getContentAsByteArray(), StandardCharsets.UTF_8));
        return new TimedResponse(response.getContentAsByteArray(), elapsed);
    }

    private void assertResponse(TimedResponse result, Scenario scenario) throws Exception {
        String body = new String(result.body(), StandardCharsets.UTF_8);
        assertEquals(scenario.expectedElements(), ((Number) JsonPath.read(body, "$.totalElements")).longValue());
        assertEquals(0, ((Number) JsonPath.read(body, "$.page")).intValue());
        assertEquals(PAGE_SIZE, ((Number) JsonPath.read(body, "$.size")).intValue());
        List<Map<String, Object>> content = JsonPath.read(body, "$.content");
        assertEquals(Math.min(PAGE_SIZE, scenario.expectedElements()), content.size());
        assertTrue(content.size() > 1);
        for (int i = 0; i < content.size(); i++) {
            Map<String, Object> current = content.get(i);
            if (scenario.type() != null) assertEquals(scenario.type(), current.get("type"));
            if (scenario.categoryId() != null) {
                assertEquals(scenario.categoryId().intValue(), ((Number) current.get("categoryId")).intValue());
            }
            if (scenario.from() != null) {
                LocalDate date = LocalDate.parse(current.get("date").toString());
                assertTrue(!date.isBefore(scenario.from()) && !date.isAfter(scenario.to()));
            }
            if (i == 0) continue;
            Map<String, Object> previous = content.get(i - 1);
            int dateOrder = previous.get("date").toString().compareTo(current.get("date").toString());
            assertTrue(dateOrder > 0 || (dateOrder == 0
                    && ((Number) previous.get("id")).intValue() > ((Number) current.get("id")).intValue()),
                    "Transactions must remain ordered by date and id descending");
        }
    }

    private void seedTransactions(List<Integer> expenseCategories, List<Integer> incomeCategories) {
        List<Object[]> rows = new ArrayList<>(DATASET_SIZE);
        for (int sequence = 1; sequence <= DATASET_SIZE; sequence++) {
            boolean income = sequence % 5 == 0;
            List<Integer> candidates = income ? incomeCategories : expenseCategories;
            int categoryId = candidates.get((sequence - 1) % candidates.size());
            LocalDate date = today.minusDays((sequence - 1L) % 365);
            BigDecimal amount = BigDecimal.valueOf(1_000L + (sequence * 7_919L) % 500_000L, 2);
            rows.add(new Object[]{owner.id(), categoryId, Date.valueOf(date), amount, "perf-" + sequence});
        }
        jdbc.batchUpdate("""
                INSERT INTO transactions (user_id, category_id, transaction_date, amount, note)
                VALUES (?, ?, ?, ?, ?)
                """, rows);
        // Refresh planner statistics so the test exercises the same index choices as a populated database.
        jdbc.execute("ANALYZE transactions");
    }

    private void assertIndexPlan(String join, String filter, String expectedIndex, Object... parameters) {
        String query = """
                EXPLAIN (ANALYZE, BUFFERS, FORMAT TEXT)
                SELECT t.id
                FROM transactions t %s
                WHERE t.user_id = ? AND t.is_deleted = FALSE %s
                ORDER BY t.transaction_date DESC, t.id DESC
                LIMIT %d
                """.formatted(join, filter, PAGE_SIZE);
        String plan = String.join("\n", jdbc.queryForList(query, String.class, parameters));
        assertTrue(plan.contains(expectedIndex), () -> "Expected " + expectedIndex + " in query plan:\n" + plan);
    }

    private long countInRange(LocalDate from, LocalDate to) {
        return jdbc.queryForObject("""
                SELECT COUNT(*)
                FROM transactions
                WHERE user_id = ? AND is_deleted = FALSE AND transaction_date BETWEEN ? AND ?
                """, Long.class, owner.id(), Date.valueOf(from), Date.valueOf(to));
    }

    private long countActiveTransactions() {
        return jdbc.queryForObject("""
                SELECT COUNT(*) FROM transactions WHERE user_id = ? AND is_deleted = FALSE
                """, Long.class, owner.id());
    }

    private long countForCategory(int categoryId) {
        return jdbc.queryForObject("""
                SELECT COUNT(*)
                FROM transactions
                WHERE user_id = ? AND category_id = ? AND is_deleted = FALSE
                """, Long.class, owner.id(), categoryId);
    }

    private long countForType(String type) {
        return jdbc.queryForObject("""
                SELECT COUNT(*)
                FROM transactions t
                JOIN categories c ON c.id = t.category_id
                WHERE t.user_id = ? AND t.is_deleted = FALSE AND c.type = ?
                """, Long.class, owner.id(), type);
    }

    private List<Integer> categories(int userId, String type) {
        return jdbc.queryForList("SELECT id FROM categories WHERE user_id = ? AND type = ? ORDER BY id",
                Integer.class, userId, type);
    }

    private Account account(String prefix) {
        String identifier = prefix + "-" + UUID.randomUUID() + "@example.test";
        int id = jdbc.queryForObject("""
                INSERT INTO users (identifier, password, full_name, verification_required)
                VALUES (?, 'test-only', 'Performance Test', FALSE) RETURNING id
                """, Integer.class, identifier);
        User user = new User();
        user.setId(id);
        user.setIdentifier(identifier);
        return new Account(id, jwt.generateAccessToken(user));
    }

    private record Account(int id, String token) {}

    private record Scenario(String name, Supplier<MockHttpServletRequestBuilder> request, long expectedElements,
                            String type, Integer categoryId, LocalDate from, LocalDate to) {}

    private record TimedResponse(byte[] body, long elapsedNanos) {}
}
