package com.example.backend.auth;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.mail.MailException;
import org.springframework.mail.SimpleMailMessage;
import org.springframework.mail.javamail.JavaMailSender;
import org.springframework.stereotype.Component;
import org.springframework.transaction.event.TransactionalEventListener;

@Component
public class RegistrationOtpMailer {

    private static final Logger log =
            LoggerFactory.getLogger(RegistrationOtpMailer.class);

    private final JavaMailSender mailSender;
    private final String from;

    public RegistrationOtpMailer(
            JavaMailSender mailSender,
            @Value("${app.mail.from}") String from
    ) {
        this.mailSender = mailSender;
        this.from = from;
    }

    public record Requested(Integer userId, String email, String code, OtpToken.Purpose purpose) {}

    @TransactionalEventListener
    public void send(Requested event) {
        SimpleMailMessage message = new SimpleMailMessage();
        message.setFrom(from);
        message.setTo(event.email());
        String description = event.purpose() == OtpToken.Purpose.RESET_PASSWORD
                ? "Mã khôi phục mật khẩu"
                : "Mã xác thực tài khoản";
        message.setSubject(description + " PocketBudget");
        message.setText(
                description + " của bạn là " + event.code()
                + ". Mã có hiệu lực trong 10 phút."
        );

        try {
            mailSender.send(message);
        } catch (MailException error) {
            log.warn("Không gửi được OTP cho userId={}, purpose={}, loại lỗi={}",
                    event.userId(), event.purpose(), error.getClass().getSimpleName());
        }
    }
}
