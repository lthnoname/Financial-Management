package com.example.backend.budget;

import java.math.BigDecimal;
import java.math.RoundingMode;

public record BudgetResponse(Integer id, String month, Integer categoryId, String categoryName,
        BigDecimal limitAmount, BigDecimal spentAmount, BigDecimal remainingAmount,
        BigDecimal usagePercentage, WarningStatus warningStatus) {

    public enum WarningStatus { NORMAL, NEAR_LIMIT, EXCEEDED }

    static BudgetResponse from(Integer id, String month, Integer categoryId, String categoryName,
            BigDecimal limit, BigDecimal spent) {
        BigDecimal percentage = limit.signum() > 0
                ? spent.multiply(BigDecimal.valueOf(100)).divide(limit, 2, RoundingMode.HALF_UP)
                : BigDecimal.ZERO.setScale(2);
        WarningStatus warning = spent.compareTo(limit) >= 0 ? WarningStatus.EXCEEDED
                : spent.compareTo(limit.multiply(new BigDecimal("0.8"))) >= 0
                ? WarningStatus.NEAR_LIMIT : WarningStatus.NORMAL;
        return new BudgetResponse(id, month, categoryId, categoryName, limit, spent,
                limit.subtract(spent), percentage, warning);
    }
}
