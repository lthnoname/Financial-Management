package com.example.backend.auth;

import com.example.backend.common.AuthException;
import com.example.backend.config.JwtService;
import com.example.backend.user.User;
import com.example.backend.user.UserRepository;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.http.HttpStatus;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.mockito.ArgumentCaptor;

import java.util.Optional;
import java.time.LocalDateTime;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;
import static org.mockito.ArgumentMatchers.eq;

@ExtendWith(MockitoExtension.class)
class AuthServiceTest {
    @Mock UserRepository userRepository;
    @Mock PendingRegistrationRepository pendingRepository;
    @Mock OtpTokenRepository otpTokenRepository;
    @Mock RefreshTokenRepository refreshTokenRepository;
    @Mock PasswordEncoder passwordEncoder;
    @Mock JwtService jwtService;
    @Mock ApplicationEventPublisher events;

    private AuthService authService;

    private PendingRegistration pendingRegistration(
            String otpHash,
            LocalDateTime expiresAt
    ) {
        LocalDateTime now = LocalDateTime.now();

        return new PendingRegistration(
                "an@example.com",
                "encoded-password",
                "An",
                "an@example.com",
                otpHash,
                now,
                expiresAt
        );
    }

    @BeforeEach
    void setUp() {
        authService = new AuthService(
                userRepository,
                pendingRepository,
                otpTokenRepository,
                refreshTokenRepository,
                passwordEncoder,
                jwtService,
                events,
                30
        );
    }

    @Test
    void login_normalizesIdentifier_andReturnsTokens() {
        User user = new User(
                "an@example.com",
                "password-hash",
                "An",
                false
        );
        user.setId(7);

        when(userRepository.findByIdentifier("an@example.com"))
                .thenReturn(Optional.of(user));
        when(passwordEncoder.matches("secret", "password-hash"))
                .thenReturn(true);
        when(jwtService.generateAccessToken(user))
                .thenReturn("access-token");

        LoginResponse response = authService.login(
                new LoginRequest(" AN@example.com ", "secret")
        );

        assertEquals("access-token", response.accessToken());
        assertNotNull(response.refreshToken());
        assertEquals(7, response.user().id());
        assertEquals("an@example.com", response.user().identifier());

        verify(refreshTokenRepository).save(any(RefreshToken.class));
    }

    @Test
    void login_rejectsWrongPassword_andDoesNotCreateRefreshToken() {
            User user = new User(
                    "an@example.com",
                    "password-hash",
                    "An",
                    false
            );

            when(userRepository.findByIdentifier("an@example.com"))
                    .thenReturn(Optional.of(user));
            when(passwordEncoder.matches("wrong", "password-hash"))
                    .thenReturn(false);

            AuthException error = assertThrows(
                    AuthException.class,
                    () -> authService.login(
                            new LoginRequest("an@example.com", "wrong")
                    )
            );

            assertEquals(HttpStatus.UNAUTHORIZED, error.getStatus());
            verify(refreshTokenRepository, never()).save(any(RefreshToken.class));
            verify(jwtService, never()).generateAccessToken(any());
        }

        @Test
    void login_rejectsUnknownUser() {
        when(userRepository.findByIdentifier("missing@example.com"))
                .thenReturn(Optional.empty());

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.login(
                        new LoginRequest(" MISSING@example.com ", "secret")
                )
        );

        assertEquals(HttpStatus.UNAUTHORIZED, error.getStatus());
        assertEquals("Identifier hoặc mật khẩu không đúng", error.getMessage());

        verify(passwordEncoder, never()).matches(any(CharSequence.class), anyString());
        verify(refreshTokenRepository, never()).save(any(RefreshToken.class));
    }

    @Test
    void login_rejectsUnverifiedUser() {
        User user = new User(
                "an@example.com",
                "password-hash",
                "An",
                true
        );

        when(userRepository.findByIdentifier("an@example.com"))
                .thenReturn(Optional.of(user));

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.login(
                        new LoginRequest("an@example.com", "secret")
                )
        );

        assertEquals(HttpStatus.UNAUTHORIZED, error.getStatus());
        assertEquals("Tài khoản chưa được xác thực OTP", error.getMessage());

        verify(passwordEncoder, never()).matches(any(CharSequence.class), anyString());
        verify(refreshTokenRepository, never()).save(any(RefreshToken.class));
    }

    @Test
    void verifyOtp_correctCode_createsUserAndDeletesPending() {
        PendingRegistration pending = pendingRegistration(
                "otp-hash",
                LocalDateTime.now().plusMinutes(10)
        );

        when(pendingRepository.findByIdentifierForUpdate("an@example.com"))
                .thenReturn(Optional.of(pending));
        when(passwordEncoder.matches("123456", "otp-hash")).thenReturn(true);
        when(userRepository.existsByIdentifier("an@example.com")).thenReturn(false);

        VerifyOtpResponse response = authService.verifyOtp(
                new VerifyOtpRequest(" AN@example.com ", "123456")
        );

        assertTrue(response.verified());

        ArgumentCaptor<User> userCaptor = ArgumentCaptor.forClass(User.class);
        verify(userRepository).save(userCaptor.capture());

        User createdUser = userCaptor.getValue();
        assertEquals("an@example.com", createdUser.getIdentifier());
        assertEquals("encoded-password", createdUser.getPassword());
        assertEquals("An", createdUser.getFullName());
        assertEquals("an@example.com", createdUser.getEmail());

        verify(pendingRepository).delete(pending);
    }

    @Test
    void verifyOtp_wrongCode_incrementsAndSavesAttempt() {
        PendingRegistration pending = pendingRegistration(
                "otp-hash",
                LocalDateTime.now().plusMinutes(10)
        );

        when(pendingRepository.findByIdentifierForUpdate("an@example.com"))
                .thenReturn(Optional.of(pending));
        when(passwordEncoder.matches("000000", "otp-hash")).thenReturn(false);

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.verifyOtp(
                        new VerifyOtpRequest("an@example.com", "000000")
                )
        );

        assertEquals(HttpStatus.BAD_REQUEST, error.getStatus());
        assertEquals(1, pending.getAttemptCount());
        verify(pendingRepository).save(pending);
        verify(userRepository, never()).save(any(User.class));
    }

    @Test
    void verifyOtp_expiredCode_deletesPendingAndReturnsGone() {
        PendingRegistration pending = pendingRegistration(
                "otp-hash",
                LocalDateTime.now().minusMinutes(1)
        );

        when(pendingRepository.findByIdentifierForUpdate("an@example.com"))
                .thenReturn(Optional.of(pending));

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.verifyOtp(
                        new VerifyOtpRequest("an@example.com", "123456")
                )
        );

        assertEquals(HttpStatus.GONE, error.getStatus());
        verify(pendingRepository).delete(pending);
        verify(passwordEncoder, never())
                .matches(any(CharSequence.class), anyString());
        verify(userRepository, never()).save(any(User.class));
    }

    @Test
    void verifyOtp_attemptLimitReached_rejectsWithoutAnotherAttempt() {
        PendingRegistration pending = pendingRegistration(
                "otp-hash",
                LocalDateTime.now().plusMinutes(10)
        );

        for (int i = 0; i < 5; i++) {
            pending.increaseAttempt();
        }

        when(pendingRepository.findByIdentifierForUpdate("an@example.com"))
                .thenReturn(Optional.of(pending));

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.verifyOtp(
                        new VerifyOtpRequest("an@example.com", "123456")
                )
        );

        assertEquals(HttpStatus.BAD_REQUEST, error.getStatus());
        assertEquals(5, pending.getAttemptCount());
        verify(passwordEncoder, never())
                .matches(any(CharSequence.class), anyString());
        verify(pendingRepository, never()).save(any(PendingRegistration.class));
        verify(userRepository, never()).save(any(User.class));
    }

    @Test
    void verifyOtp_userAlreadyExists_deletesPendingAndReturnsConflict() {
        PendingRegistration pending = pendingRegistration(
                "otp-hash",
                LocalDateTime.now().plusMinutes(10)
        );

        when(pendingRepository.findByIdentifierForUpdate("an@example.com"))
                .thenReturn(Optional.of(pending));
        when(passwordEncoder.matches("123456", "otp-hash")).thenReturn(true);
        when(userRepository.existsByIdentifier("an@example.com")).thenReturn(true);

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.verifyOtp(
                        new VerifyOtpRequest("an@example.com", "123456")
                )
        );

        assertEquals(HttpStatus.CONFLICT, error.getStatus());
        verify(pendingRepository).delete(pending);
        verify(userRepository, never()).save(any(User.class));
    }

    @Test
    void refresh_validToken_returnsNewAccessToken() {
        User user = new User("an@example.com", "hash", "An", false);
        RefreshToken token = mock(RefreshToken.class);

        when(refreshTokenRepository.findByTokenAndRevokedFalse("refresh-123"))
                .thenReturn(Optional.of(token));
        when(token.isExpired()).thenReturn(false);
        when(token.getUser()).thenReturn(user);
        when(jwtService.generateAccessToken(user)).thenReturn("new-access-token");

        AccessTokenResponse response =
                authService.refresh(new RefreshRequest("refresh-123"));

        assertEquals("new-access-token", response.accessToken());
        verify(jwtService).generateAccessToken(user);
        verify(token, never()).revoke();
    }


    @Test
    void refresh_unknownOrRevokedToken_isRejected() {
        when(refreshTokenRepository.findByTokenAndRevokedFalse("bad-token"))
                .thenReturn(Optional.empty());

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.refresh(new RefreshRequest("bad-token"))
        );

        assertEquals(HttpStatus.UNAUTHORIZED, error.getStatus());
        verify(jwtService, never()).generateAccessToken(any(User.class));
    }

    @Test
    void refresh_expiredToken_revokesAndRejectsIt() {
        RefreshToken token = mock(RefreshToken.class);

        when(refreshTokenRepository.findByTokenAndRevokedFalse("expired-token"))
                .thenReturn(Optional.of(token));
        when(token.isExpired()).thenReturn(true);

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.refresh(new RefreshRequest("expired-token"))
        );

        assertEquals(HttpStatus.UNAUTHORIZED, error.getStatus());
        verify(token).revoke();
        verify(refreshTokenRepository).save(token);
        verify(jwtService, never()).generateAccessToken(any(User.class));
    }

    @Test
    void logout_validToken_revokesIt() {
        User user = new User("an@example.com", "hash", "An", false);
        RefreshToken token = mock(RefreshToken.class);

        when(refreshTokenRepository.findByTokenAndRevokedFalse("refresh-123"))
                .thenReturn(Optional.of(token));
        when(token.getUser()).thenReturn(user);

        authService.logout(
                new RefreshRequest("refresh-123"),
                "an@example.com"
        );

        verify(token).revoke();
        verify(refreshTokenRepository).save(token);
    }

    @Test
    void logout_tokenBelongsToAnotherUser_isRejected() {
        User owner = new User("owner@example.com", "hash", "Owner", false);
        RefreshToken token = mock(RefreshToken.class);

        when(refreshTokenRepository.findByTokenAndRevokedFalse("refresh-123"))
                .thenReturn(Optional.of(token));
        when(token.getUser()).thenReturn(owner);

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.logout(
                        new RefreshRequest("refresh-123"),
                        "attacker@example.com"
                )
        );

        assertEquals(HttpStatus.UNAUTHORIZED, error.getStatus());
        verify(token, never()).revoke();
        verify(refreshTokenRepository, never()).save(any(RefreshToken.class));
    }

    @Test
    void forgotPassword_verifiedAccount_savesOtpAndPublishesEvent() {
        User user = new User(
                "an@example.com",
                "password-hash",
                "An",
                false
        );
        user.setEmail("an@example.com");

        when(userRepository.findByIdentifier("an@example.com"))
                .thenReturn(Optional.of(user));
        when(otpTokenRepository.save(any(OtpToken.class)))
                .thenAnswer(invocation -> invocation.getArgument(0));

        MessageResponse response = authService.forgotPassword(
                new ForgotPasswordRequest(" AN@example.com ")
        );

        assertEquals(
                "Đã yêu cầu gửi mã khôi phục mật khẩu.",
                response.message()
        );

        ArgumentCaptor<OtpToken> tokenCaptor =
                ArgumentCaptor.forClass(OtpToken.class);
        verify(otpTokenRepository).save(tokenCaptor.capture());

        OtpToken savedToken = tokenCaptor.getValue();
        assertEquals(user, savedToken.getUser());
        assertTrue(savedToken.getOtpCode().matches("\\d{6}"));

        ArgumentCaptor<RegistrationOtpMailer.Requested> eventCaptor =
                ArgumentCaptor.forClass(RegistrationOtpMailer.Requested.class);
        verify(events).publishEvent(eventCaptor.capture());

        RegistrationOtpMailer.Requested event = eventCaptor.getValue();
        assertEquals("an@example.com", event.email());
        assertEquals(savedToken.getOtpCode(), event.code());
        assertEquals(OtpToken.Purpose.RESET_PASSWORD, event.purpose());
    }

    @Test
    void forgotPassword_unknownUser_returnsNotFound() {
        when(userRepository.findByIdentifier("missing@example.com"))
                .thenReturn(Optional.empty());

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.forgotPassword(
                        new ForgotPasswordRequest("missing@example.com")
                )
        );

        assertEquals(HttpStatus.NOT_FOUND, error.getStatus());
        verify(otpTokenRepository, never()).save(any(OtpToken.class));
    }

    @Test
    void forgotPassword_accountWithoutVerifiedEmail_isRejected() {
        User user = new User(
                "an@example.com",
                "password-hash",
                "An",
                false
        );
        // Email null: chưa có email xác thực được lưu.

        when(userRepository.findByIdentifier("an@example.com"))
                .thenReturn(Optional.of(user));

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.forgotPassword(
                        new ForgotPasswordRequest("an@example.com")
                )
        );

        assertEquals(HttpStatus.BAD_REQUEST, error.getStatus());
        verify(otpTokenRepository, never()).save(any(OtpToken.class));
    }

    @Test
    void forgotPassword_recentOtpRequest_returnsTooManyRequests() {
        User user = new User(
                "an@example.com",
                "password-hash",
                "An",
                false
        );
        user.setEmail("an@example.com");

        when(userRepository.findByIdentifier("an@example.com"))
                .thenReturn(Optional.of(user));
        when(otpTokenRepository
                .existsByUserIdentifierAndPurposeAndCreatedAtAfter(
                        eq("an@example.com"),
                        eq(OtpToken.Purpose.RESET_PASSWORD),
                        any(LocalDateTime.class)
                ))
                .thenReturn(true);

        AuthException error = assertThrows(
                AuthException.class,
                () -> authService.forgotPassword(
                        new ForgotPasswordRequest("an@example.com")
                )
        );

        assertEquals(HttpStatus.TOO_MANY_REQUESTS, error.getStatus());
        verify(otpTokenRepository, never()).save(any(OtpToken.class));
    }

    
}