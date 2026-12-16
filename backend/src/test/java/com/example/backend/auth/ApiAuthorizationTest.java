package com.example.backend.auth;

import com.example.backend.category.Category;
import com.example.backend.category.CategoryController;
import com.example.backend.category.CategoryRepository;
import com.example.backend.category.CategoryService;
import com.example.backend.common.GlobalExceptionHandler;
import com.example.backend.config.JwtAuthenticationFilter;
import com.example.backend.config.JwtService;
import com.example.backend.config.SecurityConfig;
import com.example.backend.transaction.controller.TransactionController;
import com.example.backend.transaction.entity.Transaction;
import com.example.backend.transaction.repository.TransactionRepository;
import com.example.backend.transaction.service.TransactionServiceImpl;
import com.example.backend.user.CurrentUser;
import com.example.backend.user.User;
import com.example.backend.user.UserRepository;
import com.example.backend.user.UserSettings;
import com.example.backend.user.UserSettingsRepository;
import com.example.backend.user.WalletSettingsController;
import com.example.backend.user.WalletSettingsService;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.webmvc.test.autoconfigure.WebMvcTest;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.context.TestPropertySource;
import org.springframework.test.context.bean.override.mockito.MockitoBean;
import org.springframework.test.web.servlet.MockMvc;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.util.List;
import java.util.Optional;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.delete;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.jsonPath;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(controllers = {
        TransactionController.class,
        CategoryController.class,
        WalletSettingsController.class
})
@Import({
        SecurityConfig.class,
        JwtAuthenticationFilter.class,
        JwtService.class,
        CurrentUser.class,
        GlobalExceptionHandler.class,
        TransactionServiceImpl.class,
        CategoryService.class,
        WalletSettingsService.class
})
@TestPropertySource(properties = {
        "app.jwt.secret=test-jwt-secret-key-for-authorization-tests-32-bytes",
        "app.jwt.access-token-expiration-ms=900000"
})
class ApiAuthorizationTest {

    @Autowired
    private MockMvc mvc;

    @Autowired
    private JwtService jwtService;

    @MockitoBean
    private UserRepository userRepository;

    @MockitoBean
    private CategoryRepository categoryRepository;

    @MockitoBean
    private TransactionRepository transactionRepository;

    @MockitoBean
    private UserSettingsRepository userSettingsRepository;

    @MockitoBean
    private RefreshTokenRepository refreshTokenRepository;

    private User userA;
    private User userB;
    private Category categoryOfA;
    private Category categoryOfB;
    private String tokenA;

    @BeforeEach
    void setUp() {
        userA = new User("usera@example.com", "hashed-a", "User A", false);
        userA.setId(1);

        userB = new User("userb@example.com", "hashed-b", "User B", false);
        userB.setId(2);

        categoryOfA = new Category(userA, "Ăn uống A", "EXPENSE");
        categoryOfA.setId(10);

        categoryOfB = new Category(userB, "Ăn uống B", "EXPENSE");
        categoryOfB.setId(20);

        tokenA = jwtService.generateAccessToken(userA);

        when(userRepository.findByIdentifier("usera@example.com")).thenReturn(Optional.of(userA));
        when(userRepository.findByIdentifier("userb@example.com")).thenReturn(Optional.of(userB));
        when(userRepository.findById(1)).thenReturn(Optional.of(userA));
        when(userRepository.findById(2)).thenReturn(Optional.of(userB));
    }

    @Test
    @DisplayName("NFR-02/NFR-06: Gọi API protected không có JWT phải trả 401 theo chuẩn JSON")
    void unauthenticatedRequestsReturnStandardized401() throws Exception {
        mvc.perform(post("/api/v1/transactions")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"type":"EXPENSE","amount":100000,"categoryId":10,"date":"2026-11-27"}
                                """))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.error").value("Unauthorized"))
                .andExpect(jsonPath("$.message").isNotEmpty());

        mvc.perform(get("/api/v1/categories")
                        .header("Authorization", "Bearer invalid.jwt.token"))
                .andExpect(status().isUnauthorized())
                .andExpect(jsonPath("$.status").value(401))
                .andExpect(jsonPath("$.error").value("Unauthorized"));
    }

    @Test
    @DisplayName("NFR-02: User A dùng category của User B (kể cả khi giả mạo header X-User-Id) phải bị chặn 403")
    void userACannotUseUserBCategoryEvenWithSpoofedHeader() throws Exception {
        when(categoryRepository.findById(20)).thenReturn(Optional.of(categoryOfB));

        mvc.perform(post("/api/v1/transactions")
                        .header("Authorization", "Bearer " + tokenA)
                        .header("X-User-Id", "2")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"type":"EXPENSE","amount":150000,"categoryId":20,"date":"2026-11-27","note":"Mạo danh"}
                                """))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403))
                .andExpect(jsonPath("$.error").value("Forbidden"));

        verify(transactionRepository, never()).save(any(Transaction.class));
    }

    @Test
    @DisplayName("NFR-02: User A tạo giao dịch bằng category của chính mình thành công (201)")
    void userACanUseOwnCategoryToCreateTransaction() throws Exception {
        when(categoryRepository.findById(10)).thenReturn(Optional.of(categoryOfA));

        Transaction saved = new Transaction(
                userA, categoryOfA, new BigDecimal("150000.00"), LocalDate.of(2026, 11, 27), "Cà phê");
        saved.setId(101);
        when(transactionRepository.save(any(Transaction.class))).thenReturn(saved);

        mvc.perform(post("/api/v1/transactions")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"type":"EXPENSE","amount":150000.00,"categoryId":10,"date":"2026-11-27","note":"Cà phê"}
                                """))
                .andExpect(status().isCreated())
                .andExpect(jsonPath("$.id").value(101))
                .andExpect(jsonPath("$.userId").value(1))
                .andExpect(jsonPath("$.categoryId").value(10));
    }

    @Test
    @DisplayName("NFR-02: User A chỉ thấy danh mục của A và bị chặn 403 khi sửa/xóa danh mục của B")
    void userACannotAccessOrModifyUserBCategories() throws Exception {
        when(categoryRepository.findByUserIdOrderBySystemDescTypeAscNameAscIdAsc(1))
                .thenReturn(List.of(categoryOfA));
        when(categoryRepository.findForUpdateByIdAndUserId(20, 1)).thenReturn(Optional.empty());
        when(categoryRepository.existsById(20)).thenReturn(true);

        mvc.perform(get("/api/v1/categories")
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.length()").value(1))
                .andExpect(jsonPath("$[0].id").value(10))
                .andExpect(jsonPath("$[0].name").value("Ăn uống A"));

        mvc.perform(patch("/api/v1/categories/20")
                        .header("Authorization", "Bearer " + tokenA)
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("""
                                {"name":"Bị sửa lén"}
                                """))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403));

        mvc.perform(delete("/api/v1/categories/20")
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isForbidden())
                .andExpect(jsonPath("$.status").value(403));
    }

    @Test
    @DisplayName("NFR-02: GET /api/v1/me luôn trả về dữ liệu của chính chủ sở hữu JWT")
    void profileEndpointOnlyReturnsAuthenticatedUsersSettings() throws Exception {
        UserSettings settingsA = mock(UserSettings.class);
        when(settingsA.getCurrency()).thenReturn("VND");
        when(settingsA.getTimezone()).thenReturn("Asia/Saigon");
        when(settingsA.getOpeningBalance()).thenReturn(BigDecimal.ZERO);
        when(userSettingsRepository.findByUserId(1)).thenReturn(Optional.of(settingsA));

        mvc.perform(get("/api/v1/me")
                        .header("Authorization", "Bearer " + tokenA)
                        .header("X-User-Id", "2"))
                .andExpect(status().isOk())
                .andExpect(jsonPath("$.id").value(1))
                .andExpect(jsonPath("$.identifier").value("usera@example.com"));

        verify(userSettingsRepository, never()).findByUserId(2);
    }

    @Test
    @DisplayName("NFR-06: Đường dẫn không tồn tại trả về 404 chuẩn JSON thay vì 500")
    void unknownPathReturnsStandardized404() throws Exception {
        mvc.perform(get("/api/v1/does-not-exist")
                        .header("Authorization", "Bearer " + tokenA))
                .andExpect(status().isNotFound())
                .andExpect(jsonPath("$.status").value(404))
                .andExpect(jsonPath("$.error").value("Not Found"));
    }
}
