package com.example.backend.user;

import com.example.backend.auth.RefreshTokenRepository;
import com.example.backend.common.AuthException;
import com.example.backend.user.WalletSettingsController.UpdateWallet;
import com.example.backend.user.WalletSettingsController.WalletProfile;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.math.BigDecimal;
import java.time.ZoneId;
import java.util.Currency;
import java.util.Locale;

@Service
public class WalletSettingsService {

    private static final BigDecimal MAX_OPENING_BALANCE = new BigDecimal("9999999999999.99");
    private final UserSettingsRepository repository;
    private final UserRepository userRepository;
    private final PasswordEncoder passwordEncoder;
    private final RefreshTokenRepository refreshTokenRepository;

    public WalletSettingsService(
            UserSettingsRepository repository,
            UserRepository userRepository,
            PasswordEncoder passwordEncoder,
            RefreshTokenRepository refreshTokenRepository) {
        this.repository = repository;
        this.userRepository = userRepository;
        this.passwordEncoder = passwordEncoder;
        this.refreshTokenRepository = refreshTokenRepository;
    }

    @Transactional(readOnly = true)
    public WalletProfile get(User user) {
        UserSettings settings = repository.findByUserId(user.getId())
                .orElseThrow(() -> new AuthException(HttpStatus.NOT_FOUND, "Không tìm thấy thiết lập ví."));
        return WalletProfile.from(user, settings);
    }

    @Transactional
    public WalletProfile update(User user, UpdateWallet request) {
        boolean hasProfileChange = request.fullName() != null
                || request.oldPassword() != null
                || request.newPassword() != null;
        boolean hasWalletChange = request.currency() != null
                || request.timezone() != null
                || request.openingBalance() != null;

        if (!hasProfileChange && !hasWalletChange) {
            throw invalid("Cần cung cấp ít nhất một thông tin cần cập nhật.");
        }

        UserSettings settings = repository.findForUpdateByUserId(user.getId())
                .orElseThrow(() -> new AuthException(HttpStatus.NOT_FOUND, "Không tìm thấy thiết lập ví."));

        boolean userModified = false;
        if (request.fullName() != null) {
            String cleanedName = request.fullName().strip();
            if (cleanedName.isEmpty() || cleanedName.length() > 100) {
                throw invalid("Họ và tên phải từ 1 đến 100 ký tự.");
            }
            user.setFullName(cleanedName);
            userModified = true;
        }

        if (request.oldPassword() != null || request.newPassword() != null) {
            if (request.oldPassword() == null || request.oldPassword().isEmpty()) {
                throw invalid("Vui lòng nhập mật khẩu hiện tại.");
            }
            if (request.newPassword() == null || request.newPassword().length() < 6) {
                throw invalid("Mật khẩu mới phải từ 6 ký tự trở lên.");
            }
            if (!passwordEncoder.matches(request.oldPassword(), user.getPassword())) {
                throw invalid("Mật khẩu hiện tại không chính xác.");
            }
            if (passwordEncoder.matches(request.newPassword(), user.getPassword())) {
                throw invalid("Mật khẩu mới không được trùng mật khẩu hiện tại.");
            }
            user.setPassword(passwordEncoder.encode(request.newPassword()));
            userModified = true;
            refreshTokenRepository.revokeAllActiveByUserId(user.getId());
        }

        if (userModified) {
            userRepository.save(user);
        }

        if (hasWalletChange) {
            String currency = request.currency() == null ? settings.getCurrency() : currencyCode(request.currency());
            String timezone = request.timezone() == null ? settings.getTimezone() : timezoneId(request.timezone());
            BigDecimal balance = request.openingBalance() == null
                    ? settings.getOpeningBalance() : openingBalance(request.openingBalance());
            settings.update(currency, timezone, balance);
        }

        return WalletProfile.from(user, settings);
    }

    private String currencyCode(String value) {
        try {
            return Currency.getInstance(value.strip().toUpperCase(Locale.ROOT)).getCurrencyCode();
        } catch (IllegalArgumentException ex) {
            throw invalid("Tiền tệ phải là mã ISO 4217 hợp lệ, ví dụ VND.");
        }
    }

    private String timezoneId(String value) {
        String zone = value.strip();
        if (zone.length() > 50 || !ZoneId.getAvailableZoneIds().contains(zone)) {
            throw invalid("Múi giờ phải là mã IANA hợp lệ, ví dụ Asia/Saigon.");
        }
        return zone;
    }

    private BigDecimal openingBalance(BigDecimal amount) {
        if (amount.signum() < 0 || amount.compareTo(MAX_OPENING_BALANCE) > 0
                || amount.stripTrailingZeros().scale() > 2) {
            throw invalid("Số dư đầu kỳ phải từ 0 đến 9999999999999.99 và có tối đa hai chữ số thập phân.");
        }
        return amount.setScale(2);
    }

    private AuthException invalid(String message) {
        return new AuthException(HttpStatus.UNPROCESSABLE_ENTITY, message);
    }
}
