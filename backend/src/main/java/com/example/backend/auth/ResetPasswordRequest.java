package com.example.backend.auth;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Pattern;
import jakarta.validation.constraints.Size;

public record ResetPasswordRequest(
        @NotBlank(message = "Identifier không được để trống")
        @Size(max = 100, message = "Identifier không được vượt quá 100 ký tự")
        String identifier,

        @NotBlank(message = "Reset token không được để trống")
        @Pattern(regexp = "[0-9]{6}", message = "Mã khôi phục phải có 6 chữ số")
        String resetToken,

        @NotBlank(message = "Mật khẩu mới không được để trống")
        @Size(min = 6, message = "Mật khẩu phải từ 6 ký tự trở lên")
        String newPassword
) {
}
