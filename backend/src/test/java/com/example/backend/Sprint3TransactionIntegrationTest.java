package com.example.backend;

import com.example.backend.config.JwtService;
import com.example.backend.transaction.repository.TransactionRepository;
import com.example.backend.user.User;
import com.jayway.jsonpath.JsonPath;
import jakarta.persistence.EntityManager;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.http.MediaType;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.context.ActiveProfiles;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.request.MockHttpServletRequestBuilder;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.*;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {"spring.flyway.enabled=true", "spring.jpa.hibernate.ddl-auto=validate"})
@AutoConfigureMockMvc
@ActiveProfiles("test")
class Sprint3TransactionIntegrationTest {
    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired JwtService jwt;
    @Autowired TransactionRepository transactions;
    @Autowired EntityManager entityManager;

    private final List<Account> accounts = new ArrayList<>();
    private Account owner;
    private Account other;

    @BeforeEach
    void createAccounts() {
        owner = createAccount();
        other = createAccount();
    }

    @AfterEach
    void removeAccounts() {
        for (Account account : accounts) {
            jdbc.update("DELETE FROM transactions WHERE user_id = ?", account.id());
            jdbc.update("DELETE FROM categories WHERE user_id = ?", account.id());
            jdbc.update("DELETE FROM users WHERE id = ?", account.id());
        }
    }

    @Test
    void ownerCanEditAndSoftDeleteWithoutLosingTheDatabaseRecord() throws Exception {
        int category = categoryId(owner, "Ăn uống");
        int replacement = categoryId(owner, "Di chuyển");
        int id = createTransaction(owner, category);

        mvc.perform(auth(get("/api/v1/transactions/{id}", id), owner))
                .andExpect(status().isOk()).andExpect(jsonPath("$.userId").value(owner.id()));
        mvc.perform(auth(patch("/api/v1/transactions/{id}", id), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("""
                                {"amount":75000.25,"categoryId":%d,"date":"%s","note":"Đã sửa"}
                                """.formatted(replacement, LocalDate.now().minusDays(1))))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.amount").value(75000.25))
                .andExpect(jsonPath("$.categoryId").value(replacement))
                .andExpect(jsonPath("$.type").value("EXPENSE"));
        mvc.perform(auth(patch("/api/v1/transactions/{id}", id), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"note\":null}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.note").isEmpty());
        mvc.perform(auth(get("/api/v1/transactions/{id}", id), owner))
                .andExpect(jsonPath("$.amount").value(75000.25))
                .andExpect(jsonPath("$.date").value(LocalDate.now().minusDays(1).toString()));

        mvc.perform(auth(delete("/api/v1/transactions/{id}", id), owner))
                .andExpect(status().isNoContent()).andExpect(content().string(""));
        assertEquals(1, jdbc.queryForObject("""
                SELECT count(*) FROM transactions WHERE id = ? AND is_deleted = TRUE AND deleted_at IS NOT NULL
                """, Integer.class, id));
        assertEquals(new BigDecimal("75000.25"), jdbc.queryForObject(
                "SELECT amount FROM transactions WHERE id = ?", BigDecimal.class, id));
        assertTrue(transactions.findById(id).isEmpty());
        assertFalse(transactions.existsById(id));
        BigDecimal activeTotal = entityManager.createQuery(
                        "select coalesce(sum(t.amount), 0) from Transaction t where t.user.id = :userId", BigDecimal.class)
                .setParameter("userId", owner.id()).getSingleResult();
        assertEquals(0, activeTotal.compareTo(BigDecimal.ZERO));
        mvc.perform(auth(get("/api/v1/transactions"), owner))
                .andExpect(jsonPath("$.totalElements").value(0));
        mvc.perform(auth(get("/api/v1/transactions/{id}", id), owner)).andExpect(status().isNotFound());
        mvc.perform(auth(patch("/api/v1/transactions/{id}", id), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"amount\":100}"))
                .andExpect(status().isNotFound());
        mvc.perform(auth(delete("/api/v1/transactions/{id}", id), owner)).andExpect(status().isNotFound());
    }

    @Test
    void jwtOwnershipCannotBeOverriddenByAUserIdHeader() throws Exception {
        int id = createTransaction(owner, categoryId(owner, "Ăn uống"));
        for (var request : List.of(get("/api/v1/transactions/{id}", id),
                patch("/api/v1/transactions/{id}", id).contentType(MediaType.APPLICATION_JSON).content("{\"amount\":10}"),
                delete("/api/v1/transactions/{id}", id))) {
            mvc.perform(auth(request, other).header("X-User-Id", owner.id())).andExpect(status().isForbidden());
        }
        mvc.perform(auth(post("/api/v1/transactions"), other).header("X-User-Id", owner.id())
                        .contentType(MediaType.APPLICATION_JSON).content(createBody(categoryId(owner, "Ăn uống"))))
                .andExpect(status().isForbidden());
        for (var request : List.of(get("/api/v1/transactions"), get("/api/v1/transactions/{id}", id),
                post("/api/v1/transactions").contentType(MediaType.APPLICATION_JSON).content(createBody(categoryId(owner, "Ăn uống"))),
                patch("/api/v1/transactions/{id}", id).contentType(MediaType.APPLICATION_JSON).content("{\"amount\":10}"),
                delete("/api/v1/transactions/{id}", id))) {
            mvc.perform(request.header("X-User-Id", owner.id())).andExpect(status().isUnauthorized());
        }
        mvc.perform(get("/api/v1/transactions").header("Authorization", "Bearer invalid"))
                .andExpect(status().isUnauthorized());
        mvc.perform(auth(get("/api/v1/transactions"), other)).andExpect(jsonPath("$.totalElements").value(0));
    }

    @Test
    void invalidPatchesAreRejectedWithoutPartialUpdates() throws Exception {
        int id = createTransaction(owner, categoryId(owner, "Ăn uống"));
        for (String body : List.of("{}", "{\"amount\":0}", "{\"amount\":-1}", "{\"amount\":1.001}",
                "{\"amount\":10000000000000}", "{\"amount\":null}", "{\"categoryId\":null}", "{\"date\":null}",
                "{\"categoryId\":0}", "{\"note\":\"" + "a".repeat(501) + "\"}",
                "{\"date\":\"invalid\"}", "{\"date\":\"" + LocalDate.now(ZoneId.of("Asia/Ho_Chi_Minh")).plusDays(1) + "\"}",
                "{\"amount\":100,\"categoryId\":" + categoryId(owner, "Lương") + "}")) {
            mvc.perform(auth(patch("/api/v1/transactions/{id}", id), owner)
                            .contentType(MediaType.APPLICATION_JSON).content(body))
                    .andExpect(status().isBadRequest());
        }
        mvc.perform(auth(patch("/api/v1/transactions/{id}", id), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"categoryId\":" + categoryId(other, "Ăn uống") + "}"))
                .andExpect(status().isForbidden());
        mvc.perform(auth(patch("/api/v1/transactions/{id}", id), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"categoryId\":2147483647}"))
                .andExpect(status().isNotFound());
        mvc.perform(auth(get("/api/v1/transactions/{id}", id), owner))
                .andExpect(jsonPath("$.amount").value(50000))
                .andExpect(jsonPath("$.note").value("Giao dịch kiểm thử"));
    }

    @Test
    void historyFiltersArePrivateInclusiveAndStablyPaginated() throws Exception {
        int category = categoryId(owner, "Ăn uống");
        LocalDate date = LocalDate.now().minusDays(5);
        List<Integer> ids = new ArrayList<>();
        for (int i = 0; i < 5; i++) ids.add(insertTransaction(owner, category, date));
        insertTransaction(owner, category, date.minusDays(1));
        insertTransaction(owner, categoryId(owner, "Lương"), date);
        insertTransaction(other, categoryId(other, "Ăn uống"), date);
        int deleted = insertTransaction(owner, category, date);
        mvc.perform(auth(delete("/api/v1/transactions/{id}", deleted), owner)).andExpect(status().isNoContent());

        for (int page = 0; page < 3; page++) {
            var result = mvc.perform(auth(get("/api/v1/transactions"), owner)
                            .param("from", date.toString()).param("to", date.toString())
                            .param("type", "EXPENSE").param("categoryId", "" + category)
                            .param("page", "" + page).param("size", "2"))
                    .andExpect(status().isOk()).andExpect(jsonPath("$.totalElements").value(5))
                    .andExpect(jsonPath("$.totalPages").value(3)).andExpect(jsonPath("$.page").value(page));
            for (int index = 0; index < Math.min(2, 5 - page * 2); index++) {
                result.andExpect(jsonPath("$.content[" + index + "].id").value(ids.get(4 - page * 2 - index)));
            }
        }
        mvc.perform(auth(get("/api/v1/transactions"), owner).param("type", "INCOME"))
                .andExpect(jsonPath("$.totalElements").value(1));
        mvc.perform(auth(get("/api/v1/transactions"), owner).param("categoryId", "" + categoryId(other, "Ăn uống")))
                .andExpect(status().isForbidden());
        for (String query : List.of("page=-1", "size=0", "size=101", "type=OTHER", "from=bad-date", "page=abc",
                "from=" + date + "&to=" + date.minusDays(1))) {
            mvc.perform(auth(get("/api/v1/transactions?" + query), owner)).andExpect(status().isBadRequest());
        }
    }

    @Test
    void personalCategoryCrudProtectsHistoryAndInactiveCategories() throws Exception {
        String response = mvc.perform(auth(post("/api/v1/categories"), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Học tập\",\"type\":\"EXPENSE\"}"))
                .andExpect(status().isCreated()).andReturn().getResponse().getContentAsString();
        int category = JsonPath.read(response, "$.id");
        mvc.perform(auth(patch("/api/v1/categories/{id}", category), other)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Tên khác\"}"))
                .andExpect(status().isForbidden());
        int id = createTransaction(owner, category);
        mvc.perform(auth(patch("/api/v1/categories/{id}", category), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"name\":\"Học phí\",\"isActive\":false}"))
                .andExpect(status().isOk()).andExpect(jsonPath("$.name").value("Học phí"));
        mvc.perform(auth(post("/api/v1/transactions"), owner).contentType(MediaType.APPLICATION_JSON).content(createBody(category)))
                .andExpect(status().isBadRequest());
        mvc.perform(auth(patch("/api/v1/transactions/{id}", id), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"amount\":100}"))
                .andExpect(status().isOk());
        int another = createTransaction(owner, categoryId(owner, "Ăn uống"));
        mvc.perform(auth(patch("/api/v1/transactions/{id}", another), owner)
                        .contentType(MediaType.APPLICATION_JSON).content("{\"categoryId\":" + category + "}"))
                .andExpect(status().isBadRequest());
        mvc.perform(auth(delete("/api/v1/transactions/{id}", id), owner)).andExpect(status().isNoContent());
        mvc.perform(auth(delete("/api/v1/categories/{id}", category), owner)).andExpect(status().isConflict());
        int unused = jdbc.queryForObject("""
                INSERT INTO categories (user_id, name, type) VALUES (?, 'Chưa sử dụng', 'EXPENSE') RETURNING id
                """, Integer.class, owner.id());
        mvc.perform(auth(delete("/api/v1/categories/{id}", unused), other)).andExpect(status().isForbidden());
        mvc.perform(auth(delete("/api/v1/categories/{id}", unused), owner)).andExpect(status().isNoContent());
        assertEquals(0, jdbc.queryForObject("SELECT count(*) FROM categories WHERE id = ?", Integer.class, unused));
    }

    @Test
    void browserCanPreflightPatchAndDelete() throws Exception {
        for (String method : List.of("PATCH", "DELETE")) {
            mvc.perform(options("/api/v1/transactions/1").header("Origin", "http://localhost:3000")
                            .header("Access-Control-Request-Method", method)
                            .header("Access-Control-Request-Headers", "authorization,content-type"))
                    .andExpect(status().isOk())
                    .andExpect(header().string("Access-Control-Allow-Origin", "http://localhost:3000"));
        }
    }

    private MockHttpServletRequestBuilder auth(MockHttpServletRequestBuilder request, Account account) {
        return request.header("Authorization", "Bearer " + account.token());
    }

    private Account createAccount() {
        String identifier = "sprint3-" + UUID.randomUUID() + "@example.test";
        Integer id = jdbc.queryForObject("""
                INSERT INTO users (identifier, password, full_name, verification_required)
                VALUES (?, 'test-only', 'Sprint 3', FALSE) RETURNING id
                """, Integer.class, identifier);
        User user = new User();
        user.setId(id);
        user.setIdentifier(identifier);
        Account account = new Account(id, jwt.generateAccessToken(user));
        accounts.add(account);
        return account;
    }

    private int categoryId(Account account, String name) {
        return jdbc.queryForObject("SELECT id FROM categories WHERE user_id = ? AND name = ?",
                Integer.class, account.id(), name);
    }

    private int createTransaction(Account account, int category) throws Exception {
        String response = mvc.perform(auth(post("/api/v1/transactions"), account).header("X-User-Id", other.id())
                        .contentType(MediaType.APPLICATION_JSON).content(createBody(category)))
                .andExpect(status().isCreated()).andExpect(jsonPath("$.userId").value(account.id()))
                .andReturn().getResponse().getContentAsString();
        return JsonPath.read(response, "$.id");
    }

    private String createBody(int category) {
        return """
                {"type":"EXPENSE","amount":50000,"categoryId":%d,"date":"%s","note":"Giao dịch kiểm thử"}
                """.formatted(category, LocalDate.now());
    }

    private int insertTransaction(Account account, int category, LocalDate date) {
        return jdbc.queryForObject("""
                INSERT INTO transactions (user_id, category_id, amount, transaction_date)
                VALUES (?, ?, 10000, ?) RETURNING id
                """, Integer.class, account.id(), category, date);
    }

    private record Account(int id, String token) {}
}
