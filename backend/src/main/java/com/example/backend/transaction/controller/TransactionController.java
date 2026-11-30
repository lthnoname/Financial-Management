package com.example.backend.transaction.controller;

import com.example.backend.transaction.dto.CreateTransactionRequest;
import com.example.backend.transaction.dto.TransactionResponse;
import com.example.backend.transaction.dto.TransactionPageResponse;
import com.example.backend.transaction.dto.UpdateTransactionRequest;
import com.example.backend.transaction.service.TransactionService;
import com.example.backend.user.CurrentUser;
import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.responses.ApiResponse;
import io.swagger.v3.oas.annotations.responses.ApiResponses;
import io.swagger.v3.oas.annotations.tags.Tag;
import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.format.annotation.DateTimeFormat;

import java.security.Principal;
import java.time.LocalDate;

@RestController
@RequestMapping("/api/v1/transactions")
@Tag(name = "Transaction", description = "Các API quản lý giao dịch thu và chi")
public class TransactionController {

    private final TransactionService transactionService;
    private final CurrentUser currentUser;

    public TransactionController(TransactionService transactionService, CurrentUser currentUser) {
        this.transactionService = transactionService;
        this.currentUser = currentUser;
    }

    @PostMapping
    @Operation(summary = "Tạo mới một khoản thu/chi")
    @ApiResponses({
            @ApiResponse(responseCode = "201", description = "Tạo giao dịch thành công"),
            @ApiResponse(responseCode = "400", description = "Dữ liệu đầu vào không hợp lệ hoặc sai loại danh mục"),
            @ApiResponse(responseCode = "401", description = "Chưa xác thực danh tính"),
            @ApiResponse(responseCode = "403", description = "Không có quyền sử dụng danh mục của tài khoản khác"),
            @ApiResponse(responseCode = "404", description = "Không tìm thấy danh mục hoặc người dùng")
    })
    public ResponseEntity<TransactionResponse> createTransaction(
            Principal principal,
            @Valid @RequestBody CreateTransactionRequest request
    ) {
        TransactionResponse response = transactionService.createTransaction(currentUser.requireId(principal), request);
        return ResponseEntity.status(HttpStatus.CREATED).body(response);
    }

    @GetMapping
    @Operation(summary = "Lịch sử giao dịch chưa xóa, lọc và phân trang từ mới đến cũ")
    public TransactionPageResponse list(
            Principal principal,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate from,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate to,
            @RequestParam(required = false) String type,
            @RequestParam(required = false) Integer categoryId,
            @RequestParam(defaultValue = "0") int page,
            @RequestParam(defaultValue = "20") int size) {
        return transactionService.listTransactions(currentUser.requireId(principal), from, to,
                type, categoryId, page, size);
    }

    @GetMapping("/{id}")
    @Operation(summary = "Xem chi tiết giao dịch của tài khoản đăng nhập")
    public TransactionResponse detail(Principal principal, @PathVariable Integer id) {
        return transactionService.getTransaction(currentUser.requireId(principal), id);
    }

    @PatchMapping("/{id}")
    @Operation(summary = "Sửa số tiền, danh mục, ngày hoặc ghi chú của giao dịch")
    public TransactionResponse update(Principal principal, @PathVariable Integer id,
            @Valid @RequestBody UpdateTransactionRequest request) {
        return transactionService.updateTransaction(currentUser.requireId(principal), id, request);
    }

    @DeleteMapping("/{id}")
    @ResponseStatus(HttpStatus.NO_CONTENT)
    @Operation(summary = "Xóa mềm giao dịch, giữ bản ghi để truy vết")
    public void delete(Principal principal, @PathVariable Integer id) {
        transactionService.deleteTransaction(currentUser.requireId(principal), id);
    }
}
