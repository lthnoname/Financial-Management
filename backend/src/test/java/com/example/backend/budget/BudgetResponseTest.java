package com.example.backend.budget;

import org.junit.jupiter.api.Test;

import java.math.BigDecimal;

import static org.junit.jupiter.api.Assertions.*;

class BudgetResponseTest {
    @Test
    void percentageUsesDecimalRoundingAndKeepsNegativeRemainingAmount() {
        var budget = progress("3", "2");
        assertEquals(new BigDecimal("66.67"), budget.usagePercentage());
        assertEquals(new BigDecimal("1"), budget.remainingAmount());
        assertEquals(BudgetResponse.WarningStatus.NORMAL, budget.warningStatus());
        var exceeded = progress("3", "4");
        assertEquals(new BigDecimal("133.33"), exceeded.usagePercentage());
        assertEquals(new BigDecimal("-1"), exceeded.remainingAmount());
    }

    @Test
    void warningsUseActualAmountsRatherThanRoundedPercentage() {
        var below = progress("1000", "799.99");
        assertEquals(new BigDecimal("80.00"), below.usagePercentage());
        assertEquals(BudgetResponse.WarningStatus.NORMAL, below.warningStatus());
        assertEquals(BudgetResponse.WarningStatus.NEAR_LIMIT, progress("1000", "800").warningStatus());
        assertEquals(BudgetResponse.WarningStatus.NEAR_LIMIT, progress("1000", "999.99").warningStatus());
        assertEquals(BudgetResponse.WarningStatus.EXCEEDED, progress("1000", "1000").warningStatus());
    }

    @Test
    void zeroLimitCannotCauseDivisionByZeroForLegacyData() {
        assertEquals(new BigDecimal("0.00"), progress("0", "0").usagePercentage());
    }

    private BudgetResponse progress(String limit, String spent) {
        return BudgetResponse.from(1, "2026-12", 2, "Ăn uống", new BigDecimal(limit), new BigDecimal(spent));
    }
}
