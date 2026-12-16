package com.example.backend.auth;

import java.security.SecureRandom;
import java.time.LocalDateTime;
import java.util.UUID;
import org.springframework.context.ApplicationEventPublisher;

import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.example.backend.common.AuthException;
import com.example.backend.config.JwtService;
import com.example.backend.user.User;
import com.example.backend.user.UserRepository;

@Service
public class AuthService {

    private final UserRepository userRepository;
    private final PendingRegistrationRepository pendingRegistrationRepository;
    private final OtpTokenRepository otpTokenRepository;
    private final RefreshTokenRepository refreshTokenRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtService jwtService;
    private final ApplicationEventPublisher events;
    private final long refreshTokenExpirationDays;
    private final SecureRandom secureRandom = new SecureRandom();

    private static final int MAX_OTP_ATTEMPTS = 5;
    private static final int OTP_EXPIRY_MINUTES = 10;
    private static final int OTP_RESEND_COOLDOWN_SECONDS = 60;

    public AuthService(
        UserRepository userRepository,
        PendingRegistrationRepository pendingRegistrationRepository,
        OtpTokenRepository otpTokenRepository,
        RefreshTokenRepository refreshTokenRepository,
        PasswordEncoder passwordEncoder,
        JwtService jwtService,
        ApplicationEventPublisher events,
        @org.springframework.beans.factory.annotation.Value(
                "${app.jwt.refresh-token-expiration-days:30}"
        )
        long refreshTokenExpirationDays
        ) {
        this.userRepository = userRepository;
        this.pendingRegistrationRepository = pendingRegistrationRepository;
        this.otpTokenRepository = otpTokenRepository;
        this.refreshTokenRepository = refreshTokenRepository;
        this.passwordEncoder = passwordEncoder;
        this.jwtService = jwtService;
        this.events = events;
        this.refreshTokenExpirationDays = refreshTokenExpirationDays;
        }

    @Transactional
    public RegisterResponse register(RegisterRequest request) {
        String normalizedIdentifier = normalizeIdentifier(request.getIdentifier());

        if (userRepository.existsByIdentifier(normalizedIdentifier)) {
            throw new AuthException(HttpStatus.CONFLICT, "Người dùng đã tồn tại");
        }

        LocalDateTime now = LocalDateTime.now();
        pendingRegistrationRepository.deleteAllByExpiresAtBefore(now);
        PendingRegistration pending = pendingRegistrationRepository
                .findByIdentifierForUpdate(normalizedIdentifier)
                .orElse(null);

        if (pending != null && pending.getOtpSentAt().isAfter(
                now.minusSeconds(OTP_RESEND_COOLDOWN_SECONDS)
        )) {
            return new RegisterResponse(
                    null,
                    true,
                    "Đăng ký đang chờ xác thực. Vui lòng kiểm tra email để lấy mã OTP."
            );
        }

        String otp = String.format("%06d", secureRandom.nextInt(1_000_000));
        String encodedPassword = passwordEncoder.encode(request.getPassword());
        String fullName = request.getFullName().trim();
        String email = request.getEmail().trim();
        LocalDateTime expiresAt = now.plusMinutes(OTP_EXPIRY_MINUTES);

        if (pending == null) {
            pending = new PendingRegistration(
                    normalizedIdentifier,
                    encodedPassword,
                    fullName,
                    email,
                    passwordEncoder.encode(otp),
                    now,
                    expiresAt
            );
        } else {
            pending.renew(
                    encodedPassword,
                    fullName,
                    email,
                    passwordEncoder.encode(otp),
                    now,
                    expiresAt
            );
        }
        pendingRegistrationRepository.save(pending);

        events.publishEvent(new RegistrationOtpMailer.Requested(
                email,
                otp,
                OtpToken.Purpose.VERIFY_ACCOUNT
        ));

        return new RegisterResponse(
                null,
                true,
                "Đăng ký thành công. Vui lòng xác thực mã OTP."
        );
    }

    @Transactional(noRollbackFor = AuthException.class)
    public VerifyOtpResponse verifyOtp(VerifyOtpRequest request) {
        String identifier = normalizeIdentifier(request.identifier());

        PendingRegistration pending = pendingRegistrationRepository
                .findByIdentifierForUpdate(identifier)
                .orElse(null);

        if (pending == null) {
            return verifyLegacyRegistrationOtp(identifier, request.otp());
        }

        if (pending.isExpired()) {
            pendingRegistrationRepository.delete(pending);
            throw new AuthException(HttpStatus.GONE, "Mã OTP đã hết hạn");
        }

        if (pending.getAttemptCount() >= MAX_OTP_ATTEMPTS) {
            throw new AuthException(
                    HttpStatus.BAD_REQUEST,
                    "Bạn đã nhập sai OTP quá số lần cho phép"
            );
        }

        if (!passwordEncoder.matches(request.otp(), pending.getOtpHash())) {
            pending.increaseAttempt();
            pendingRegistrationRepository.save(pending);
            throw new AuthException(HttpStatus.BAD_REQUEST, "OTP không chính xác");
        }

        if (userRepository.existsByIdentifier(identifier)) {
            pendingRegistrationRepository.delete(pending);
            throw new AuthException(HttpStatus.CONFLICT, "Người dùng đã tồn tại");
        }

        User user = new User(
                pending.getIdentifier(),
                pending.getPassword(),
                pending.getFullName(),
                false
        );
        user.setEmail(pending.getEmail());
        userRepository.save(user);
        pendingRegistrationRepository.delete(pending);

        return new VerifyOtpResponse(true, "Xác thực tài khoản thành công.");
    }

    private VerifyOtpResponse verifyLegacyRegistrationOtp(String identifier, String otp) {
        User user = userRepository.findByIdentifier(identifier)
                .filter(existing -> Boolean.TRUE.equals(existing.getVerificationRequired()))
                .orElseThrow(() -> new AuthException(
                        HttpStatus.BAD_REQUEST, "OTP không hợp lệ"
                ));

        OtpToken token = otpTokenRepository
                .findTopByUserIdentifierAndPurposeAndUsedFalseOrderByCreatedAtDesc(
                        identifier, OtpToken.Purpose.VERIFY_ACCOUNT
                )
                .orElseThrow(() -> new AuthException(
                        HttpStatus.BAD_REQUEST, "OTP không hợp lệ"
                ));

        if (token.isExpired()) {
            throw new AuthException(HttpStatus.GONE, "Mã OTP đã hết hạn");
        }
        if (token.getAttemptCount() >= MAX_OTP_ATTEMPTS) {
            throw new AuthException(
                    HttpStatus.BAD_REQUEST,
                    "Bạn đã nhập sai OTP quá số lần cho phép"
            );
        }
        if (!token.getOtpCode().equals(otp)) {
            token.increaseAttempt();
            otpTokenRepository.save(token);
            throw new AuthException(HttpStatus.BAD_REQUEST, "OTP không chính xác");
        }

        token.markUsed();
        user.setVerificationRequired(false);
        otpTokenRepository.save(token);
        userRepository.save(user);
        return new VerifyOtpResponse(true, "Xác thực tài khoản thành công.");
    }

    @Transactional
    public MessageResponse forgotPassword(ForgotPasswordRequest request) {
        String identifier = normalizeIdentifier(request.identifier());
        User user = userRepository.findByIdentifier(identifier).orElseThrow(() ->
                new AuthException(HttpStatus.NOT_FOUND, "Không tìm thấy tài khoản")
        );
        if (user.getEmail() == null || user.getEmail().isBlank()
                || Boolean.TRUE.equals(user.getVerificationRequired())) {
            throw new AuthException(HttpStatus.BAD_REQUEST, "Tài khoản chưa có email đã xác thực");
        }

        LocalDateTime cooldownTime = LocalDateTime.now()
                .minusSeconds(OTP_RESEND_COOLDOWN_SECONDS);

        if (otpTokenRepository.existsByUserIdentifierAndPurposeAndCreatedAtAfter(
                identifier, OtpToken.Purpose.RESET_PASSWORD, cooldownTime
        )) {
            throw new AuthException(
                    HttpStatus.TOO_MANY_REQUESTS,
                    "Vui lòng chờ trước khi yêu cầu mã mới"
            );
        }

        OtpToken token = createOtp(user, OtpToken.Purpose.RESET_PASSWORD);
        events.publishEvent(new RegistrationOtpMailer.Requested(
                user.getEmail(), token.getOtpCode(), OtpToken.Purpose.RESET_PASSWORD
        ));
        return new MessageResponse("Đã yêu cầu gửi mã khôi phục mật khẩu.");
    }

    @Transactional(noRollbackFor = AuthException.class)
    public MessageResponse resetPassword(ResetPasswordRequest request) {
        OtpToken token = otpTokenRepository
                .findTopByUserIdentifierAndPurposeOrderByCreatedAtDescIdDesc(
                        normalizeIdentifier(request.identifier()), OtpToken.Purpose.RESET_PASSWORD
                )
                .orElseThrow(() -> new AuthException(
                        HttpStatus.BAD_REQUEST, "Reset token không hợp lệ"
                ));

        if (token.isUsed() || token.getAttemptCount() >= MAX_OTP_ATTEMPTS) {
            throw new AuthException(HttpStatus.BAD_REQUEST, "Mã khôi phục không còn hợp lệ. Vui lòng yêu cầu mã mới");
        }
        if (token.isExpired()) {
            throw new AuthException(HttpStatus.GONE, "Reset token đã hết hạn");
        }
        if (!token.getOtpCode().equals(request.resetToken())) {
            token.increaseAttempt();
            otpTokenRepository.save(token);
            throw new AuthException(HttpStatus.BAD_REQUEST, "Mã khôi phục không chính xác");
        }

        User user = token.getUser();
        user.setPassword(passwordEncoder.encode(request.newPassword()));
        token.markUsed();
        userRepository.save(user);
        otpTokenRepository.save(token);
        refreshTokenRepository.revokeAllActiveByUserId(user.getId());

        return new MessageResponse("Đặt lại mật khẩu thành công.");
    }

    @Transactional
    public LoginResponse login(LoginRequest request) {
        String identifier = normalizeIdentifier(request.identifier());
        User user = userRepository.findByIdentifier(identifier).orElseThrow(() ->
                new AuthException(HttpStatus.UNAUTHORIZED, "Identifier hoặc mật khẩu không đúng")
        );

        if (Boolean.TRUE.equals(user.getVerificationRequired())) {
            throw new AuthException(HttpStatus.UNAUTHORIZED, "Tài khoản chưa được xác thực OTP");
        }

        if (!passwordEncoder.matches(request.password(), user.getPassword())) {
            throw new AuthException(HttpStatus.UNAUTHORIZED, "Identifier hoặc mật khẩu không đúng");
        }

        String accessToken = jwtService.generateAccessToken(user);
        String refreshTokenValue = UUID.randomUUID() + UUID.randomUUID().toString();
        refreshTokenRepository.save(new RefreshToken(
                user,
                refreshTokenValue,
                LocalDateTime.now().plusDays(refreshTokenExpirationDays)
        ));

        return new LoginResponse(
                accessToken,
                refreshTokenValue,
                new UserAuthResponse(user.getId(), user.getIdentifier(), user.getFullName())
        );
    }

    @Transactional(noRollbackFor = AuthException.class)
    public AccessTokenResponse refresh(RefreshRequest request) {
        RefreshToken refreshToken = refreshTokenRepository
                .findByTokenAndRevokedFalse(request.refreshToken())
                .orElseThrow(() -> new AuthException(
                        HttpStatus.UNAUTHORIZED, "Refresh token không hợp lệ hoặc đã bị thu hồi"
                ));

        if (refreshToken.isExpired()) {
            refreshToken.revoke();
            refreshTokenRepository.save(refreshToken);
            throw new AuthException(HttpStatus.UNAUTHORIZED, "Refresh token đã hết hạn");
        }

        return new AccessTokenResponse(jwtService.generateAccessToken(refreshToken.getUser()));
    }

    @Transactional
    public void logout(RefreshRequest request, String authenticatedIdentifier) {
        RefreshToken refreshToken = refreshTokenRepository
                .findByTokenAndRevokedFalse(request.refreshToken())
                .orElseThrow(() -> new AuthException(
                        HttpStatus.UNAUTHORIZED, "Refresh token không hợp lệ hoặc đã bị thu hồi"
                ));

        if (!refreshToken.getUser().getIdentifier().equals(authenticatedIdentifier)) {
            throw new AuthException(HttpStatus.UNAUTHORIZED, "Refresh token không thuộc tài khoản đăng nhập");
        }

        refreshToken.revoke();
        refreshTokenRepository.save(refreshToken);
    }

    private OtpToken createOtp(User user, OtpToken.Purpose purpose) {
        String otp = String.format("%06d", secureRandom.nextInt(1_000_000));
        OtpToken token = new OtpToken(
                user,
                otp,
                purpose,
                LocalDateTime.now().plusMinutes(OTP_EXPIRY_MINUTES)
        );

        return otpTokenRepository.save(token);
    }

    private String normalizeIdentifier(String identifier) {
        return identifier.trim().toLowerCase();
    }
}
