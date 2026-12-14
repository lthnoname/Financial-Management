package com.example.backend.report;

import com.example.backend.user.UserSettings;
import com.example.backend.user.UserSettingsRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.time.LocalDate;
import java.time.YearMonth;
import java.time.ZoneId;
import java.util.ArrayList;
import java.util.List;
import java.util.Map;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service
@Transactional(readOnly = true)
class ReportService {
    private final ReportRepository repository;
    private final UserSettingsRepository settingsRepository;

    ReportService(ReportRepository repository, UserSettingsRepository settingsRepository) {
        this.repository = repository;
        this.settingsRepository = settingsRepository;
    }

    Summary summary(Integer userId, LocalDate from, LocalDate to) {
        UserSettings settings = settings(userId);
        ReportFilter filter = filter(settings, from, to, null, null);
        Map<YearMonth, ReportRepository.MonthlyTotal> totals = repository.monthly(userId, filter).stream()
                .collect(Collectors.toMap(ReportRepository.MonthlyTotal::month, Function.identity()));
        List<Month> months = new ArrayList<>();
        BigDecimal income = BigDecimal.ZERO;
        BigDecimal expense = BigDecimal.ZERO;
        YearMonth lastMonth = YearMonth.from(filter.to());
        for (YearMonth month = YearMonth.from(filter.from()); !month.isAfter(lastMonth); month = month.plusMonths(1)) {
            var total = totals.get(month);
            BigDecimal monthIncome = total == null ? BigDecimal.ZERO : total.income();
            BigDecimal monthExpense = total == null ? BigDecimal.ZERO : total.expense();
            months.add(new Month(month.toString(), monthIncome, monthExpense, monthIncome.subtract(monthExpense)));
            income = income.add(monthIncome);
            expense = expense.add(monthExpense);
        }
        BigDecimal openingBalance = settings.getOpeningBalance();
        BigDecimal net = income.subtract(expense);
        return new Summary(filter.from(), filter.to(), settings.getCurrency(), openingBalance,
                income, expense, net, openingBalance.add(net), months);
    }

    CategoryBreakdown byCategory(Integer userId, LocalDate from, LocalDate to, ReportFilter.Type type) {
        UserSettings settings = settings(userId);
        ReportFilter filter = filter(settings, from, to, type, null);
        var categories = repository.categories(userId, filter);
        BigDecimal total = categories.stream().map(ReportRepository.CategoryTotal::amount)
                .reduce(BigDecimal.ZERO, BigDecimal::add);
        List<CategoryAmount> amounts = categories.stream()
                .map(category -> new CategoryAmount(category.id(), category.name(), category.amount(),
                        category.amount().movePointRight(2).divide(total, 2, RoundingMode.HALF_UP)))
                .toList();
        return new CategoryBreakdown(filter.from(), filter.to(), type, settings.getCurrency(), total, amounts);
    }

    Details details(Integer userId, LocalDate from, LocalDate to, ReportFilter.Type type, Integer categoryId) {
        UserSettings settings = settings(userId);
        ReportFilter filter = filter(settings, from, to, type, categoryId);
        return new Details(filter, settings.getCurrency(), repository.details(userId, filter));
    }

    private UserSettings settings(Integer userId) {
        return settingsRepository.findByUserId(userId).orElseThrow();
    }

    private ReportFilter filter(UserSettings settings, LocalDate from, LocalDate to,
                                ReportFilter.Type type, Integer categoryId) {
        return ReportFilter.resolve(from, to, type, categoryId, LocalDate.now(ZoneId.of(settings.getTimezone())));
    }

    record Month(String month, BigDecimal income, BigDecimal expense, BigDecimal netCashFlow) {}

    record Summary(LocalDate from, LocalDate to, String currency, BigDecimal openingBalance,
                   BigDecimal income, BigDecimal expense, BigDecimal netCashFlow, BigDecimal currentBalance,
                   List<Month> months) {}

    record CategoryAmount(int categoryId, String categoryName, BigDecimal amount, BigDecimal percentage) {}

    record CategoryBreakdown(LocalDate from, LocalDate to, ReportFilter.Type type, String currency,
                             BigDecimal total, List<CategoryAmount> categories) {}

    record Details(ReportFilter filter, String currency, List<ReportRepository.TransactionRow> transactions) {}
}
