package com.example.backend.budget;

import com.example.backend.user.CurrentUser;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.NotNull;
import jakarta.validation.constraints.Positive;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;

import java.math.BigDecimal;
import java.security.Principal;
import java.util.List;

@RestController
@RequestMapping("/api/v1/budgets")
@Tag(name = "Budgets", description = "Ngân sách chi tiêu theo danh mục và tháng")
public class BudgetController {
    private final BudgetService service;
    private final CurrentUser currentUser;

    public BudgetController(BudgetService service, CurrentUser currentUser) {
        this.service = service;
        this.currentUser = currentUser;
    }

    @GetMapping
    @Operation(summary = "Danh sách ngân sách và tiến độ, tùy chọn lọc month=YYYY-MM")
    public List<BudgetResponse> list(Principal principal, @RequestParam(required = false) String month) {
        return service.list(currentUser.requireId(principal), month);
    }

    @GetMapping("/{id}")
    @Operation(summary = "Chi tiết và tiến độ ngân sách của tài khoản đăng nhập")
    public BudgetResponse detail(Principal principal, @PathVariable Integer id) {
        return service.get(currentUser.requireId(principal), id);
    }

    @PostMapping
    @ResponseStatus(HttpStatus.CREATED)
    @Operation(summary = "Tạo ngân sách, mỗi danh mục chỉ có một ngân sách trong tháng")
    public BudgetResponse create(Principal principal, @Valid @RequestBody CreateBudget request) {
        return service.create(currentUser.requireId(principal), request);
    }

    @PatchMapping("/{id}")
    @Operation(summary = "Thay đổi hạn mức ngân sách, tính lại tiến độ")
    public BudgetResponse update(Principal principal, @PathVariable Integer id,
            @Valid @RequestBody UpdateBudget request) {
        return service.update(currentUser.requireId(principal), id, request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Xóa ngân sách, giữ nguyên danh mục và giao dịch")
    public void delete(Principal principal, @PathVariable Integer id) {
        service.delete(currentUser.requireId(principal), id);
    }

    public record CreateBudget(
            @NotBlank(message = "Tháng không được để trống") String month,
            @NotNull(message = "Danh mục không được để trống") @Positive Integer categoryId,
            @NotNull(message = "Hạn mức không được để trống")
            @DecimalMin(value = "0.01", message = "Hạn mức phải lớn hơn 0")
            @Digits(integer = 13, fraction = 2, message = "Hạn mức có tối đa 13 chữ số nguyên và 2 chữ số thập phân")
            BigDecimal limitAmount) {}

    public record UpdateBudget(
            @NotNull(message = "Cần cung cấp hạn mức")
            @DecimalMin(value = "0.01", message = "Hạn mức phải lớn hơn 0")
            @Digits(integer = 13, fraction = 2, message = "Hạn mức có tối đa 13 chữ số nguyên và 2 chữ số thập phân")
            BigDecimal limitAmount) {}
}
