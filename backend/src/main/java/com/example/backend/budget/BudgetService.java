package com.example.backend.budget;

import com.example.backend.budget.BudgetController.CreateBudget;
import com.example.backend.budget.BudgetController.UpdateBudget;
import com.example.backend.category.Category;
import com.example.backend.category.CategoryRepository;
import com.example.backend.common.AuthException;
import org.springframework.dao.DuplicateKeyException;
import org.springframework.http.HttpStatus;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.DateTimeException;
import java.time.YearMonth;
import java.util.List;

@Service
@Transactional(readOnly = true)
public class BudgetService {
    private final BudgetRepository budgets;
    private final CategoryRepository categories;

    public BudgetService(BudgetRepository budgets, CategoryRepository categories) {
        this.budgets = budgets;
        this.categories = categories;
    }

    public List<BudgetResponse> list(Integer userId, String month) {
        return budgets.list(userId, month == null ? null : parseMonth(month));
    }

    public BudgetResponse get(Integer userId, Integer id) {
        BudgetRepository.OwnedBudget owned = budgets.findOwnedById(userId, id)
                .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Không tìm thấy ngân sách."));
        if (!owned.userId().equals(userId)) {
            throw error(HttpStatus.FORBIDDEN, "Bạn không có quyền truy cập ngân sách này.");
        }
        return owned.response();
    }

    @Transactional
    public BudgetResponse create(Integer userId, CreateBudget request) {
        YearMonth month = parseMonth(request.month());
        Category category = categories.findForUpdateByIdAndUserId(request.categoryId(), userId)
                .orElseThrow(() -> categories.existsById(request.categoryId())
                        ? error(HttpStatus.FORBIDDEN, "Bạn không có quyền sử dụng danh mục này.")
                        : error(HttpStatus.NOT_FOUND, "Không tìm thấy danh mục."));
        if (!"EXPENSE".equals(category.getType())) {
            throw error(HttpStatus.BAD_REQUEST, "Chỉ tạo ngân sách cho danh mục chi tiêu.");
        }
        if (!category.isActive()) {
            throw error(HttpStatus.BAD_REQUEST, "Danh mục đã bị vô hiệu hóa.");
        }
        try {
            Integer id = budgets.create(userId, category.getId(), month, request.limitAmount());
            return budgets.get(userId, id);
        } catch (DuplicateKeyException ex) {
            throw error(HttpStatus.CONFLICT, "Danh mục đã có ngân sách trong tháng này.");
        }
    }

    @Transactional
    public BudgetResponse update(Integer userId, Integer id, UpdateBudget request) {
        requireOwner(userId, id, true);
        budgets.update(userId, id, request.limitAmount());
        return budgets.get(userId, id);
    }

    @Transactional
    public void delete(Integer userId, Integer id) {
        requireOwner(userId, id, true);
        budgets.delete(userId, id);
    }

    private void requireOwner(Integer userId, Integer id, boolean forUpdate) {
        Integer owner = budgets.owner(id, forUpdate)
                .orElseThrow(() -> error(HttpStatus.NOT_FOUND, "Không tìm thấy ngân sách."));
        if (!owner.equals(userId)) {
            throw error(HttpStatus.FORBIDDEN, "Bạn không có quyền truy cập ngân sách này.");
        }
    }

    private YearMonth parseMonth(String value) {
        if (value != null && value.matches("[0-9]{4}-(0[1-9]|1[0-2])")) {
            try {
                YearMonth month = YearMonth.parse(value);
                if (month.getYear() >= 1) return month;
            } catch (DateTimeException ignored) {
                // Report the same validation message for every invalid month.
            }
        }
        throw error(HttpStatus.BAD_REQUEST, "Tháng phải có định dạng YYYY-MM, năm từ 0001 đến 9999.");
    }

    private AuthException error(HttpStatus status, String message) {
        return new AuthException(status, message);
    }
}
