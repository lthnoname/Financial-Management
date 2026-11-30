package com.example.backend.transaction.dto;

import org.springframework.data.domain.Page;

import java.util.List;

public record TransactionPageResponse(
        List<TransactionResponse> content, int page, int size, long totalElements, int totalPages) {
    public static TransactionPageResponse from(Page<TransactionResponse> result) {
        return new TransactionPageResponse(result.getContent(), result.getNumber(), result.getSize(),
                result.getTotalElements(), result.getTotalPages());
    }
}
