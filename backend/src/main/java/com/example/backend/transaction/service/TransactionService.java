package com.example.backend.transaction.service;

import com.example.backend.transaction.dto.CreateTransactionRequest;
import com.example.backend.transaction.dto.TransactionResponse;
import com.example.backend.transaction.dto.TransactionPageResponse;
import com.example.backend.transaction.dto.UpdateTransactionRequest;

import java.time.LocalDate;

public interface TransactionService {
    TransactionResponse createTransaction(Integer currentUserId, CreateTransactionRequest request);
    TransactionResponse getTransaction(Integer currentUserId, Integer id);
    TransactionResponse updateTransaction(Integer currentUserId, Integer id, UpdateTransactionRequest request);
    void deleteTransaction(Integer currentUserId, Integer id);
    TransactionPageResponse listTransactions(Integer currentUserId, LocalDate from, LocalDate to,
            String type, Integer categoryId, int page, int size);
}
