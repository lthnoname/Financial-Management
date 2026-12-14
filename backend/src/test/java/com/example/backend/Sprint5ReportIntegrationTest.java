package com.example.backend;

import com.example.backend.config.JwtService;
import com.example.backend.user.User;
import org.apache.pdfbox.Loader;
import org.apache.pdfbox.text.PDFTextStripper;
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

import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.ZoneId;
import java.util.List;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.*;

@SpringBootTest(properties = {"spring.flyway.enabled=true", "spring.jpa.hibernate.ddl-auto=validate"})
@ActiveProfiles("test")
@AutoConfigureMockMvc
@Transactional
class Sprint5ReportIntegrationTest {
    private static final String BASE = "/api/v1/reports";

    @Autowired MockMvc mvc;
    @Autowired JdbcTemplate jdbc;
    @Autowired JwtService jwt;

    private Account owner;
    private Account other;

    @BeforeEach
    void setup() {
        owner = account();
        other = account();
    }

    @Test
    void defaultRangeHasSixMonthsAndUsesOwnersTimezoneAndOpeningBalance() throws Exception {
        String timezone = "Pacific/Kiritimati";
        jdbc.update("UPDATE user_settings SET opening_balance = 1000, timezone = ? WHERE user_id = ?",
                timezone, owner.id());
        LocalDate today = LocalDate.now(ZoneId.of(timezone));
        YearMonth latest = YearMonth.from(today);
        mvc.perform(auth(get(BASE + "/summary")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.from").value(latest.minusMonths(5).atDay(1).toString()))
                .andExpect(jsonPath("$.to").value(today.toString()))
                .andExpect(jsonPath("$.currency").value("VND"))
                .andExpect(jsonPath("$.months.length()").value(6))
                .andExpect(jsonPath("$.months[5].month").value(latest.toString()))
                .andExpect(jsonPath("$.months[5].income").value(0))
                .andExpect(jsonPath("$.months[0].expense").value(0))
                .andExpect(jsonPath("$.currentBalance").value(1000));
    }

    @Test
    void filteredSummaryIncludesBoundariesAndZeroMonthsAndExcludesSoftDeletedAndOtherAccounts() throws Exception {
        int food = category(owner, "Ăn uống");
        int income = category(owner, "Lương");
        jdbc.update("UPDATE user_settings SET opening_balance = 1000 WHERE user_id = ?", owner.id());
        transaction(owner, income, "2024-02-29", "120.55", false, null);
        transaction(owner, food, "2024-04-01", "30.25", false, null);
        transaction(owner, food, "2024-02-28", "1000", false, null);
        transaction(owner, food, "2024-04-02", "1000", false, null);
        transaction(owner, food, "2024-03-01", "1000", true, null);
        transaction(other, category(other, "Ăn uống"), "2024-03-01", "1000", false, null);
        transaction(other, food, "2024-03-01", "1000", false, null);
        transaction(owner, null, "2024-03-01", "1000", false, null);
        jdbc.update("UPDATE categories SET is_active = FALSE WHERE id = ?", food);

        mvc.perform(auth(get(BASE + "/summary").param("from", "2024-02-29").param("to", "2024-04-01")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.income").value(120.55))
                .andExpect(jsonPath("$.expense").value(30.25))
                .andExpect(jsonPath("$.netCashFlow").value(90.30))
                .andExpect(jsonPath("$.openingBalance").value(1000))
                .andExpect(jsonPath("$.currentBalance").value(1090.30))
                .andExpect(jsonPath("$.months.length()").value(3))
                .andExpect(jsonPath("$.months[0].income").value(120.55))
                .andExpect(jsonPath("$.months[1].month").value("2024-03"))
                .andExpect(jsonPath("$.months[1].netCashFlow").value(0))
                .andExpect(jsonPath("$.months[2].netCashFlow").value(-30.25));
    }

    @Test
    void dividesChartTotalsByTypeAndHandlesAnEmptyRange() throws Exception {
        int food = category(owner, "Ăn uống");
        transaction(owner, food, "2024-05-01", "20", false, null);
        transaction(owner, category(owner, "Di chuyển"), "2024-05-01", "40", false, null);
        transaction(owner, category(owner, "Lương"), "2024-05-01", "100", false, null);
        mvc.perform(auth(may("/by-category")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.type").value("EXPENSE"))
                .andExpect(jsonPath("$.total").value(60))
                .andExpect(jsonPath("$.categories[0].categoryName").value("Di chuyển"))
                .andExpect(jsonPath("$.categories[0].percentage").value(66.67))
                .andExpect(jsonPath("$.categories[1].categoryId").value(food))
                .andExpect(jsonPath("$.categories[1].percentage").value(33.33));
        mvc.perform(auth(may("/by-category").param("type", "INCOME")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(100))
                .andExpect(jsonPath("$.categories[0].categoryName").value("Lương"));
        mvc.perform(auth(get(BASE + "/by-category").param("from", "2024-06-01").param("to", "2024-06-30")))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.total").value(0))
                .andExpect(jsonPath("$.categories").isEmpty());
    }

    @Test
    void csvUsesUtf8AndAppliesAllFiltersAndQuotesUserText() throws Exception {
        int food = category(owner, "Ăn uống");
        transaction(owner, food, "2024-05-01", "30.25", false, " =\"Phở\",\năn sáng");
        transaction(owner, food, "2024-04-30", "64", false, "outside");
        transaction(owner, food, "2024-05-01", "64", true, "deleted");
        transaction(owner, category(owner, "Di chuyển"), "2024-05-01", "64", false, "other category");
        transaction(other, category(other, "Ăn uống"), "2024-05-01", "64", false, "private");

        byte[] body = mvc.perform(auth(may("/export.csv").param("type", "EXPENSE").param("categoryId", "" + food)))
                .andExpect(status().isOk())
                .andExpect(content().contentType("text/csv;charset=UTF-8"))
                .andExpect(header().string("Content-Disposition",
                        "attachment; filename=\"bao-cao-2024-05-01-2024-05-31.csv\""))
                .andReturn().getResponse().getContentAsByteArray();
        assertEquals("\uFEFFdate,type,category,amount,currency,note\r\n"
                + "2024-05-01,EXPENSE,\"Ăn uống\",30.25,VND,\"' =\"\"Phở\"\",\năn sáng\"\r\n",
                new String(body, StandardCharsets.UTF_8));
    }

    @Test
    void pdfEmbedsVietnameseTextAndRepeatsHeadersWhenPaginatingFilteredRows() throws Exception {
        int food = category(owner, "Ăn uống");
        for (int i = 0; i < 42; i++) {
            transaction(owner, food, "2024-05-02", "100", false, null);
        }
        transaction(owner, category(owner, "Lương"), "2024-05-03", "1000", false, null);
        byte[] body = mvc.perform(auth(may("/export.pdf").param("type", "EXPENSE")))
                .andExpect(status().isOk())
                .andExpect(content().contentType("application/pdf"))
                .andReturn().getResponse().getContentAsByteArray();
        try (var pdf = Loader.loadPDF(body)) {
            assertEquals(2, pdf.getNumberOfPages());
            String text = new PDFTextStripper().getText(pdf);
            assertTrue(text.contains("Báo cáo thu chi"));
            assertTrue(text.contains("2024-05-01 đến 2024-05-31"));
            assertTrue(text.contains("Tổng thu: 0 VND"));
            assertTrue(text.contains("Tổng chi: 4.200 VND"));
            assertTrue(text.contains("Trang 2"));
            assertEquals(42, text.split("Ăn uống", -1).length - 1);
            assertEquals(2, text.split("Danh mục", -1).length - 1);
            assertFalse(text.contains("Lương"));
        }
    }

    @Test
    void errorsRejectBadFiltersAndAllEndpointsRequireAuthentication() throws Exception {
        for (String endpoint : List.of("/summary", "/by-category", "/export.csv", "/export.pdf")) {
            mvc.perform(get(BASE + endpoint).header("X-User-Id", owner.id()))
                    .andExpect(status().isUnauthorized());
        }
        mvc.perform(auth(get(BASE + "/summary").param("from", "2024-02-30")))
                .andExpect(status().isBadRequest());
        mvc.perform(auth(may("/by-category").param("type", "TRANSFER")))
                .andExpect(status().isBadRequest());
        mvc.perform(auth(may("/export.pdf").accept("application/pdf").param("categoryId", "0")))
                .andExpect(status().isBadRequest())
                .andExpect(content().contentType("application/json"))
                .andExpect(jsonPath("$.status").value(400));
        mvc.perform(auth(get(BASE + "/export.csv").accept("text/csv").param("from", "2024-02-30")))
                .andExpect(status().isBadRequest())
                .andExpect(content().contentType("application/json"))
                .andExpect(jsonPath("$.status").value(400));
        mvc.perform(auth(get(BASE + "/summary").param("from", "2024-05-31").param("to", "2024-05-01")))
                .andExpect(status().isBadRequest());
    }

    private MockHttpServletRequestBuilder may(String endpoint) {
        return get(BASE + endpoint).param("from", "2024-05-01").param("to", "2024-05-31");
    }

    private MockHttpServletRequestBuilder auth(MockHttpServletRequestBuilder request) {
        return request.header("Authorization", "Bearer " + owner.token());
    }

    private Account account() {
        String identifier = "sprint5-" + UUID.randomUUID() + "@example.test";
        int id = jdbc.queryForObject("""
                INSERT INTO users (identifier, password, full_name, verification_required)
                VALUES (?, 'test-only', 'Sprint 5', FALSE) RETURNING id
                """, Integer.class, identifier);
        User user = new User();
        user.setId(id);
        user.setIdentifier(identifier);
        return new Account(id, jwt.generateAccessToken(user));
    }

    private int category(Account account, String name) {
        return jdbc.queryForObject("SELECT id FROM categories WHERE user_id = ? AND name = ?",
                Integer.class, account.id(), name);
    }

    private void transaction(Account account, Integer categoryId, String date, String amount,
                             boolean deleted, String note) {
        jdbc.update("""
                INSERT INTO transactions (user_id, category_id, transaction_date, amount, is_deleted, note)
                VALUES (?, ?, ?::date, ?, ?, ?)
                """, account.id(), categoryId, date, new BigDecimal(amount), deleted, note);
    }

    private record Account(int id, String token) {}
}
