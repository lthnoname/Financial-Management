package com.example.backend;

import com.example.backend.config.JwtService;
import com.example.backend.user.User;
import com.jayway.jsonpath.JsonPath;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.dao.DataIntegrityViolationException;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.Executors;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {"spring.flyway.enabled=true", "spring.jpa.hibernate.ddl-auto=validate"})
@AutoConfigureMockMvc
@ActiveProfiles("test")
class Sprint4BudgetIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired JwtService jwt;

    private final List<Account> accounts = new ArrayList<>();
    private Account owner;
    private Account other;

    @BeforeEach
    void setup() {
        owner = account();
        other = account();
    }

    @AfterEach
    void cleanup() {
        for (Account account : accounts) {
            jdbc.update("DELETE FROM budgets WHERE user_id = ?", account.id());
            jdbc.update("DELETE FROM transactions WHERE user_id = ?", account.id());
        }
        for (Account account : accounts) {
            jdbc.update("DELETE FROM categories WHERE user_id = ?", account.id());
            jdbc.update("DELETE FROM users WHERE id = ?", account.id());
        }
    }

    @Test
    void createsUpdatesDeletesAndRecreatesMonthlyBudgetWithoutTouchingTransactions() throws Exception {
        int category = category(owner, "Ăn uống");
        int tx = transaction(owner, category, "2026-11-01", "2500000.00", false);
        int id = createBudget(owner, category, "2026-11", "3000000");
        mvc.perform(auth(get("/api/v1/budgets/{id}", id), owner))
                .andExpect(jsonPath("$.month").value("2026-11"))
                .andExpect(jsonPath("$.categoryId").value(category))
                .andExpect(jsonPath("$.categoryName").value("Ăn uống"))
                .andExpect(jsonPath("$.spentAmount").value(2500000))
                .andExpect(jsonPath("$.remainingAmount").value(500000))
                .andExpect(jsonPath("$.usagePercentage").value(83.33))
                .andExpect(jsonPath("$.warningStatus").value("NEAR_LIMIT"));
        mvc.perform(auth(patch("/api/v1/budgets/{id}", id), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"limitAmount\":2000000}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.remainingAmount").value(-500000))
                .andExpect(jsonPath("$.usagePercentage").value(125))
                .andExpect(jsonPath("$.warningStatus").value("EXCEEDED"));
        mvc.perform(auth(delete("/api/v1/budgets/{id}", id), owner)).andExpect(status().isNoContent());
        mvc.perform(auth(get("/api/v1/budgets/{id}", id), owner)).andExpect(status().isNotFound());
        mvc.perform(auth(get("/api/v1/budgets"), owner)).andExpect(jsonPath("$.length()").value(0));
        assertEquals(1, jdbc.queryForObject("SELECT count(*) FROM transactions WHERE id = ?", Integer.class, tx));
        createBudget(owner, category, "2026-11", "4000000");
    }

    @Test
    void duplicateIsRejectedButOtherMonthCategoryAndUserAreIndependent() throws Exception {
        int category = category(owner, "Ăn uống");
        createBudget(owner, category, "2026-11", "100000");
        mvc.perform(auth(post("/api/v1/budgets"), owner).contentType(MediaType.APPLICATION_JSON)
                        .content(body(category, "2026-11", "200000")))
                .andExpect(status().isConflict()).andExpect(jsonPath("$.status").value(409));
        createBudget(owner, category, "2026-12", "100000");
        createBudget(owner, category(owner, "Di chuyển"), "2026-11", "100000");
        createBudget(other, category(other, "Ăn uống"), "2026-11", "100000");
        mvc.perform(auth(get("/api/v1/budgets"), owner)).andExpect(jsonPath("$.length()").value(3));
        mvc.perform(auth(get("/api/v1/budgets").param("month", "2026-11"), owner))
                .andExpect(jsonPath("$.length()").value(2));
        mvc.perform(auth(get("/api/v1/budgets").param("month", "2026-12"), owner))
                .andExpect(jsonPath("$[0].month").value("2026-12"));
        mvc.perform(auth(get("/api/v1/budgets").param("month", "2026-10"), owner))
                .andExpect(jsonPath("$.length()").value(0));
        assertThrows(DataIntegrityViolationException.class, () -> jdbc.update("""
                INSERT INTO budgets (user_id, category_id, amount, start_date, end_date)
                VALUES (?, ?, 1, DATE '2026-11-01', DATE '2026-11-30')
                """, owner.id(), category));
    }

    @Test
    void sumsOnlyOwnActiveExpenseTransactionsWithinTheMonthIncludingLeapDay() throws Exception {
        int category = category(owner, "Ăn uống");
        transaction(owner, category, "2024-02-01", "10.10", false);
        transaction(owner, category, "2024-02-29", "20.20", false);
        transaction(owner, category, "2024-01-31", "100", false);
        transaction(owner, category, "2024-03-01", "100", false);
        transaction(owner, category, "2024-02-15", "100", true);
        transaction(owner, category(owner, "Di chuyển"), "2024-02-15", "100", false);
        transaction(owner, category(owner, "Lương"), "2024-02-15", "100", false);
        transaction(other, category(other, "Ăn uống"), "2024-02-15", "100", false);
        // Even a legacy row with an inconsistent category owner must not inflate this user's spending.
        transaction(other, category, "2024-02-15", "100", false);
        int id = createBudget(owner, category, "2024-02", "100");
        mvc.perform(auth(get("/api/v1/budgets/{id}", id), owner))
                .andExpect(jsonPath("$.spentAmount").value(30.30))
                .andExpect(jsonPath("$.remainingAmount").value(69.70))
                .andExpect(jsonPath("$.usagePercentage").value(30.30))
                .andExpect(jsonPath("$.warningStatus").value("NORMAL"));
        assertEquals("2024-02-29", jdbc.queryForObject("SELECT end_date::text FROM budgets WHERE id = ?", String.class, id));
    }

    @Test
    void progressReflectsTransactionEditsCategoryChangesAndSoftDeletion() throws Exception {
        int category = category(owner, "Ăn uống");
        int tx = transaction(owner, category, "2026-11-15", "79.99", false);
        int id = createBudget(owner, category, "2026-11", "100");
        progress(id, "79.99", "NORMAL");
        for (String amount : List.of("80", "100", "125")) {
            mvc.perform(auth(patch("/api/v1/transactions/{id}", tx), owner)
                            .contentType(MediaType.APPLICATION_JSON).content("{\"amount\":" + amount + "}"))
                    .andExpect(status().isOk());
            progress(id, amount, amount.equals("80") ? "NEAR_LIMIT" : "EXCEEDED");
        }
        mvc.perform(auth(patch("/api/v1/transactions/{id}", tx), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"categoryId\":" + category(owner, "Di chuyển") + "}"))
                .andExpect(status().isOk());
        progress(id, "0", "NORMAL");
        mvc.perform(auth(patch("/api/v1/transactions/{id}", tx), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"categoryId\":" + category + "}"))
                .andExpect(status().isOk());
        progress(id, "125", "EXCEEDED");
        mvc.perform(auth(delete("/api/v1/transactions/{id}", tx), owner)).andExpect(status().isNoContent());
        progress(id, "0", "NORMAL");
    }

    @Test
    void requiresJwtAndPreventsCrossAccountReadsWritesAndSpoofedHeaders() throws Exception {
        int category = category(owner, "Ăn uống");
        int id = createBudget(owner, category, "2026-11", "100");
        for (var request : List.of(get("/api/v1/budgets"), get("/api/v1/budgets/{id}", id),
                post("/api/v1/budgets").contentType(MediaType.APPLICATION_JSON).content(body(category, "2026-12", "100")),
                patch("/api/v1/budgets/{id}", id).contentType(MediaType.APPLICATION_JSON).content("{\"limitAmount\":50}"),
                delete("/api/v1/budgets/{id}", id))) {
            mvc.perform(request.header("X-User-Id", owner.id())).andExpect(status().isUnauthorized());
        }
        for (var request : List.of(get("/api/v1/budgets/{id}", id),
                patch("/api/v1/budgets/{id}", id).contentType(MediaType.APPLICATION_JSON).content("{\"limitAmount\":50}"),
                delete("/api/v1/budgets/{id}", id))) {
            mvc.perform(auth(request, other).header("X-User-Id", owner.id())).andExpect(status().isForbidden());
        }
        mvc.perform(auth(post("/api/v1/budgets"), other).contentType(MediaType.APPLICATION_JSON)
                        .content(body(category, "2026-11", "100"))).andExpect(status().isForbidden());
        mvc.perform(auth(get("/api/v1/budgets"), other)).andExpect(jsonPath("$.length()").value(0));
        mvc.perform(get("/api/v1/budgets").header("Authorization", "Bearer invalid")).andExpect(status().isUnauthorized());
        for (var request : List.of(get("/api/v1/budgets/2147483647"), delete("/api/v1/budgets/2147483647"),
                patch("/api/v1/budgets/2147483647").contentType(MediaType.APPLICATION_JSON).content("{\"limitAmount\":50}"))) {
            mvc.perform(auth(request, owner)).andExpect(status().isNotFound());
        }
    }

    @Test
    void validatesAmountsMonthsAndCategoryStateWithoutLosingExistingBudget() throws Exception {
        int category = category(owner, "Ăn uống");
        for (String month : List.of("", "2026-1", "2026-13", "2026-00", "2026-01-01", "0000-01", "10000-01", "bad")) {
            mvc.perform(auth(post("/api/v1/budgets"), owner).contentType(MediaType.APPLICATION_JSON)
                            .content(body(category, month, "100"))).andExpect(status().isBadRequest());
            mvc.perform(auth(get("/api/v1/budgets").param("month", month), owner)).andExpect(status().isBadRequest());
        }
        for (String amount : List.of("0", "-1", "1.001", "10000000000000", "null")) {
            mvc.perform(auth(post("/api/v1/budgets"), owner).contentType(MediaType.APPLICATION_JSON)
                            .content(body(category, "2026-11", amount))).andExpect(status().isBadRequest());
        }
        for (int invalidCategory : List.of(0, -1, category(owner, "Lương"))) {
            mvc.perform(auth(post("/api/v1/budgets"), owner).contentType(MediaType.APPLICATION_JSON)
                            .content(body(invalidCategory, "2026-11", "100"))).andExpect(status().isBadRequest());
        }
        mvc.perform(auth(post("/api/v1/budgets"), owner).contentType(MediaType.APPLICATION_JSON)
                        .content(body(2147483647, "2026-11", "100"))).andExpect(status().isNotFound());
        int id = createBudget(owner, category, "2026-11", "100");
        for (String body : List.of("{}", "{\"limitAmount\":null}", "{\"limitAmount\":0}", "{\"limitAmount\":1.001}")) {
            mvc.perform(auth(patch("/api/v1/budgets/{id}", id), owner).contentType(MediaType.APPLICATION_JSON).content(body))
                    .andExpect(status().isBadRequest());
        }
        jdbc.update("UPDATE categories SET is_active = FALSE WHERE id = ?", category);
        mvc.perform(auth(post("/api/v1/budgets"), owner).contentType(MediaType.APPLICATION_JSON)
                        .content(body(category, "2026-12", "100"))).andExpect(status().isBadRequest());
        mvc.perform(auth(patch("/api/v1/budgets/{id}", id), owner).contentType(MediaType.APPLICATION_JSON)
                        .content("{\"limitAmount\":9999999999999.99}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.spentAmount").value(0))
                .andExpect(jsonPath("$.usagePercentage").value(0));
        mvc.perform(auth(get("/api/v1/budgets/{id}", id), owner)).andExpect(status().isOk());
        assertThrows(DataIntegrityViolationException.class, () -> jdbc.update("""
                INSERT INTO budgets (user_id, category_id, amount, start_date, end_date)
                VALUES (?, ?, 1, DATE '2026-12-02', DATE '2026-12-31')
                """, owner.id(), category));
    }

    @Test
    void concurrentCreatesCannotCreateDuplicatePeriods() throws Exception {
        int category = category(owner, "Ăn uống");
        CountDownLatch start = new CountDownLatch(1);
        try (var executor = Executors.newFixedThreadPool(2)) {
            var requests = new ArrayList<java.util.concurrent.Future<Integer>>();
            for (int i = 0; i < 2; i++) {
                requests.add(executor.submit(() -> {
                    assertTrue(start.await(5, TimeUnit.SECONDS));
                    return mvc.perform(auth(post("/api/v1/budgets"), owner).contentType(MediaType.APPLICATION_JSON)
                                    .content(body(category, "2026-11", "100")))
                            .andReturn().getResponse().getStatus();
                }));
            }
            start.countDown();
            List<Integer> statuses = new ArrayList<>();
            for (var request : requests) statuses.add(request.get(15, TimeUnit.SECONDS));
            statuses.sort(Integer::compareTo);
            assertEquals(List.of(201, 409), statuses);
        }
        assertEquals(1, jdbc.queryForObject("SELECT count(*) FROM budgets WHERE user_id = ?", Integer.class, owner.id()));
    }

    @Test
    void categoryDeletionIsBlockedUntilItsBudgetIsDeleted() throws Exception {
        int category = jdbc.queryForObject("""
                INSERT INTO categories (user_id, name, type) VALUES (?, 'Học tập', 'EXPENSE') RETURNING id
                """, Integer.class, owner.id());
        int id = createBudget(owner, category, "2026-11", "100");
        mvc.perform(auth(delete("/api/v1/categories/{id}", category), owner)).andExpect(status().isConflict());
        mvc.perform(auth(delete("/api/v1/budgets/{id}", id), owner)).andExpect(status().isNoContent());
        mvc.perform(auth(delete("/api/v1/categories/{id}", category), owner)).andExpect(status().isNoContent());
    }

    private void progress(int id, String spent, String status) throws Exception {
        mvc.perform(auth(get("/api/v1/budgets/{id}", id), owner)).andExpect(status().isOk())
                .andExpect(jsonPath("$.spentAmount").value(new BigDecimal(spent).doubleValue()))
                .andExpect(jsonPath("$.warningStatus").value(status));
    }

    private int createBudget(Account account, int category, String month, String limit) throws Exception {
        String response = mvc.perform(auth(post("/api/v1/budgets"), account).header("X-User-Id", other.id())
                        .contentType(MediaType.APPLICATION_JSON).content(body(category, month, limit)))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        return JsonPath.read(response, "$.id");
    }

    private String body(int category, String month, String limit) {
        return "{\"categoryId\":" + category + ",\"month\":\"" + month + "\",\"limitAmount\":" + limit + "}";
    }

    private Account account() {
        String identifier = "sprint4-" + UUID.randomUUID() + "@example.test";
        int id = jdbc.queryForObject("""
                INSERT INTO users (identifier, password, full_name, verification_required)
                VALUES (?, 'test-only', 'Sprint 4', FALSE) RETURNING id
                """, Integer.class, identifier);
        User user = new User(); user.setId(id); user.setIdentifier(identifier);
        Account account = new Account(id, jwt.generateAccessToken(user));
        accounts.add(account);
        return account;
    }

    private int category(Account account, String name) {
        return jdbc.queryForObject("SELECT id FROM categories WHERE user_id = ? AND name = ?", Integer.class, account.id(), name);
    }

    private int transaction(Account account, int category, String date, String amount, boolean deleted) {
        return jdbc.queryForObject("""
                INSERT INTO transactions (user_id, category_id, transaction_date, amount, is_deleted)
                VALUES (?, ?, ?::date, ?, ?) RETURNING id
                """, Integer.class, account.id(), category, date, new BigDecimal(amount), deleted);
    }

    private MockHttpServletRequestBuilder auth(MockHttpServletRequestBuilder request, Account account) {
        return request.header("Authorization", "Bearer " + account.token());
    }

    private record Account(int id, String token) {}
}
