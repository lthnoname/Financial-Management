package com.example.backend.transaction.service;

import com.example.backend.category.Category;
import com.example.backend.category.CategoryRepository;
import com.example.backend.common.exception.ForbiddenException;
import com.example.backend.common.exception.ResourceNotFoundException;
import com.example.backend.transaction.dto.CreateTransactionRequest;
import com.example.backend.transaction.dto.TransactionPageResponse;
import com.example.backend.transaction.dto.TransactionResponse;
import com.example.backend.transaction.dto.UpdateTransactionRequest;
import com.example.backend.transaction.entity.Transaction;
import com.example.backend.transaction.repository.TransactionRepository;
import com.example.backend.user.User;
import com.example.backend.user.UserRepository;
import com.example.backend.user.UserSettings;
import com.example.backend.user.UserSettingsRepository;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Sort;
import org.springframework.data.jpa.domain.Specification;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.DateTimeException;
import java.time.LocalDate;
import java.time.ZoneId;

@Service
@Transactional(readOnly = true)
public class TransactionServiceImpl implements TransactionService {
    private static final ZoneId DEFAULT_USER_ZONE = ZoneId.of("Asia/Ho_Chi_Minh");

    private final TransactionRepository transactionRepository;
    private final CategoryRepository categoryRepository;
    private final UserRepository userRepository;
    private final UserSettingsRepository userSettingsRepository;

    public TransactionServiceImpl(TransactionRepository transactionRepository,
            CategoryRepository categoryRepository, UserRepository userRepository,
            UserSettingsRepository userSettingsRepository) {
        this.transactionRepository = transactionRepository;
        this.categoryRepository = categoryRepository;
        this.userRepository = userRepository;
        this.userSettingsRepository = userSettingsRepository;
    }

    @Override
    @Transactional
    public TransactionResponse createTransaction(Integer currentUserId, CreateTransactionRequest request) {
        User owner = userRepository.findById(currentUserId)
                .orElseThrow(() -> new ResourceNotFoundException("Người dùng không tồn tại"));
        requireNotFutureDate(currentUserId, request.getDate());
        Category category = requireCategory(currentUserId, request.getCategoryId());
        requireActiveCategory(category);
        requireMatchingType(category, request.getType());
        return response(transactionRepository.save(new Transaction(
                owner, category, request.getAmount(), request.getDate(), request.getNote())));
    }

    @Override
    public TransactionResponse getTransaction(Integer currentUserId, Integer id) {
        return response(requireTransaction(currentUserId, id, false));
    }

    @Override
    @Transactional
    public TransactionResponse updateTransaction(Integer currentUserId, Integer id, UpdateTransactionRequest request) {
        Transaction transaction = requireTransaction(currentUserId, id, true);
        if (request.getAmount() == null && request.getCategoryId() == null
                && request.getDate() == null && !request.isNoteProvided()) {
            throw new IllegalArgumentException("Cần cung cấp ít nhất một trường để sửa giao dịch");
        }
        if (request.getCategoryId() != null) {
            Category category = requireCategory(currentUserId, request.getCategoryId());
            if (transaction.getCategory() == null
                    || !category.getId().equals(transaction.getCategory().getId())) {
                requireActiveCategory(category);
            }
            if (transaction.getCategory() != null) {
                requireMatchingType(category, transaction.getCategory().getType());
            }
            transaction.setCategory(category);
        }
        if (request.getAmount() != null) transaction.setAmount(request.getAmount());
        if (request.getDate() != null) {
            requireNotFutureDate(currentUserId, request.getDate());
            transaction.setTransactionDate(request.getDate());
        }
        if (request.isNoteProvided()) transaction.setNote(request.getNote());
        return response(transactionRepository.save(transaction));
    }

    @Override
    @Transactional
    public void deleteTransaction(Integer currentUserId, Integer id) {
        Transaction transaction = requireTransaction(currentUserId, id, true);
        transaction.markDeleted();
        transactionRepository.save(transaction);
    }

    @Override
    public TransactionPageResponse listTransactions(Integer currentUserId, LocalDate from, LocalDate to,
            String type, Integer categoryId, int page, int size) {
        if (page < 0 || size < 1 || size > 100) {
            throw new IllegalArgumentException("page phải >= 0 và size phải từ 1 đến 100");
        }
        if (from != null && to != null && from.isAfter(to)) {
            throw new IllegalArgumentException("Ngày bắt đầu không được sau ngày kết thúc");
        }
        if (type != null && !type.equals("INCOME") && !type.equals("EXPENSE")) {
            throw new IllegalArgumentException("Loại giao dịch phải là INCOME hoặc EXPENSE");
        }
        if (categoryId != null) {
            if (categoryId < 1) throw new IllegalArgumentException("categoryId phải lớn hơn 0");
            requireCategory(currentUserId, categoryId);
        }

        Specification<Transaction> filter = (root, query, cb) -> cb.equal(root.get("user").get("id"), currentUserId);
        if (from != null) filter = filter.and((root, query, cb) -> cb.greaterThanOrEqualTo(root.get("transactionDate"), from));
        if (to != null) filter = filter.and((root, query, cb) -> cb.lessThanOrEqualTo(root.get("transactionDate"), to));
        if (type != null) filter = filter.and((root, query, cb) -> cb.equal(root.get("category").get("type"), type));
        if (categoryId != null) filter = filter.and((root, query, cb) -> cb.equal(root.get("category").get("id"), categoryId));

        var pageable = PageRequest.of(page, size, Sort.by(Sort.Direction.DESC, "transactionDate", "id"));
        return TransactionPageResponse.from(transactionRepository.findAll(filter, pageable).map(this::response));
    }

    private Transaction requireTransaction(Integer userId, Integer id, boolean forUpdate) {
        var transaction = forUpdate
                ? transactionRepository.findForUpdateByIdAndUserId(id, userId)
                : transactionRepository.findByIdAndUserId(id, userId);
        return transaction.orElseThrow(() -> transactionRepository.existsById(id)
                ? new ForbiddenException("Bạn không có quyền truy cập giao dịch này")
                : new ResourceNotFoundException("Giao dịch không tồn tại hoặc đã bị xóa"));
    }

    private Category requireCategory(Integer userId, Integer categoryId) {
        Category category = categoryRepository.findById(categoryId)
                .orElseThrow(() -> new ResourceNotFoundException("Danh mục không tồn tại"));
        if (category.getUser() == null || !category.getUser().getId().equals(userId)) {
            throw new ForbiddenException("Bạn không có quyền sử dụng danh mục này");
        }
        return category;
    }

    private void requireActiveCategory(Category category) {
        if (!category.isActive()) {
            throw new IllegalArgumentException("Danh mục đã bị vô hiệu hóa");
        }
    }

    private void requireNotFutureDate(Integer userId, LocalDate date) {
        if (date == null) return;
        ZoneId userZone = DEFAULT_USER_ZONE;
        if (userSettingsRepository != null) {
            userZone = userSettingsRepository.findByUserId(userId)
                    .map(UserSettings::getTimezone)
                    .map(tz -> {
                        try {
                            return ZoneId.of(tz);
                        } catch (DateTimeException ex) {
                            return DEFAULT_USER_ZONE;
                        }
                    })
                    .orElse(DEFAULT_USER_ZONE);
        }
        if (date.isAfter(LocalDate.now(userZone))) {
            throw new IllegalArgumentException("Ngày giao dịch không được vượt quá ngày hiện tại");
        }
    }

    private void requireMatchingType(Category category, String type) {
        if (!category.getType().equalsIgnoreCase(type)) {
            throw new IllegalArgumentException("Loại danh mục không khớp với loại giao dịch");
        }
    }

    private TransactionResponse response(Transaction transaction) {
        Category category = transaction.getCategory();
        return new TransactionResponse(transaction.getId(), transaction.getUser().getId(),
                category == null ? null : category.getId(), category == null ? null : category.getName(),
                category == null ? null : category.getType(), transaction.getAmount(),
                transaction.getTransactionDate(), transaction.getNote(), transaction.getCreatedAt());
    }
}
