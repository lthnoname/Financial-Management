package com.example.backend.transaction.dto;

import com.fasterxml.jackson.annotation.JsonIgnore;
import com.fasterxml.jackson.annotation.JsonSetter;
import com.fasterxml.jackson.annotation.Nulls;
import io.swagger.v3.oas.annotations.media.Schema;
import jakarta.validation.constraints.DecimalMin;
import jakarta.validation.constraints.Digits;
import jakarta.validation.constraints.PastOrPresent;
import jakarta.validation.constraints.Positive;
import jakarta.validation.constraints.Size;

import java.math.BigDecimal;
import java.time.LocalDate;

public class UpdateTransactionRequest {
    @DecimalMin("0.01")
    @Digits(integer = 13, fraction = 2)
    private BigDecimal amount;

    @Positive
    private Integer categoryId;

    @PastOrPresent
    private LocalDate date;

    @Size(max = 500)
    @Schema(description = "Bỏ qua để giữ ghi chú; gửi null hoặc chuỗi rỗng để xóa ghi chú")
    private String note;

    private boolean noteProvided;

    public BigDecimal getAmount() { return amount; }
    public Integer getCategoryId() { return categoryId; }
    public LocalDate getDate() { return date; }
    public String getNote() { return note; }

    @JsonIgnore
    public boolean isNoteProvided() { return noteProvided; }

    @JsonSetter(nulls = Nulls.FAIL)
    public void setAmount(BigDecimal amount) { this.amount = amount; }

    @JsonSetter(nulls = Nulls.FAIL)
    public void setCategoryId(Integer categoryId) { this.categoryId = categoryId; }

    @JsonSetter(nulls = Nulls.FAIL)
    public void setDate(LocalDate date) { this.date = date; }

    @JsonSetter
    public void setNote(String note) {
        this.note = note;
        this.noteProvided = true;
    }
}
