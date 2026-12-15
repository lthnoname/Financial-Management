# PocketBudget - Backend Service

Dịch vụ RESTful API cho ứng dụng **PocketBudget**, xây dựng bằng **Spring Boot 4.1 (Java 21)** theo kiến trúc **Modular Monolith** và sử dụng **PostgreSQL 16** cùng **Flyway**.

---

## 1. Cấu trúc module

```text
backend/src/main/java/com/example/backend/
├── auth/          # Đăng ký, xác thực OTP, đăng nhập JWT, refresh/logout, khôi phục mật khẩu
├── budget/        # Thiết lập, cập nhật, xóa và theo dõi hạn mức ngân sách theo tháng
├── category/      # Danh mục hệ thống mặc định và CRUD danh mục cá nhân
├── common/        # Ngoại lệ nghiệp vụ (AuthException, ForbiddenException, ResourceNotFoundException) và GlobalExceptionHandler
├── config/        # SecurityConfig (JWT + CORS), JwtService, JwtAuthenticationFilter, OpenApiConfiguration
├── health/        # Endpoint kiểm tra trạng thái dịch vụ (/api/v1/health)
├── report/        # Tổng hợp thu/chi 6 tháng, cơ cấu theo danh mục, xuất báo cáo CSV (UTF-8) và PDF
├── transaction/   # Ghi nhận, lọc, phân trang, chỉnh sửa và xóa mềm giao dịch
└── user/          # Quản lý hồ sơ cá nhân, đổi mật khẩu và thiết lập ví (/api/v1/me)
```

Các file migration cơ sở dữ liệu nằm tại `src/main/resources/db/migration/` (`V1` đến `V9`) và tự động chạy khi ứng dụng khởi động.

---

## 2. Cấu hình môi trường & Bảo mật

Không lưu mật khẩu, khóa JWT hoặc thông tin SMTP trong kho mã nguồn. Tạo file `.env` cục bộ từ mẫu:

```bash
cp .env.example .env
```

Các biến môi trường chính:
- `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD`: cấu hình container PostgreSQL.
- `SPRING_DATASOURCE_URL`, `SPRING_DATASOURCE_USERNAME`, `SPRING_DATASOURCE_PASSWORD`: kết nối cơ sở dữ liệu cho Spring Boot.
- `JWT_SECRET`: khóa ký HS256 (bắt buộc, tối thiểu **32 byte**).
- `GMAIL_USERNAME`, `GMAIL_APP_PASSWORD`: thông tin SMTP gửi mã OTP (tùy chọn khi chạy local nếu không gửi mail thật).

---

## 3. Chạy dịch vụ

### Bằng Docker Compose (khuyên dùng)

```bash
docker compose up -d --build --wait
```

- Health check: `http://localhost:8080/api/v1/health`
- Swagger UI: `http://localhost:8080/swagger-ui.html`

### Bằng Maven cục bộ

Cấu hình các biến môi trường `SPRING_DATASOURCE_*` (trỏ tới PostgreSQL local) và `JWT_SECRET` (tối thiểu 32 byte), sau đó chạy:

```bash
./mvnw spring-boot:run
```

---

## 4. Kiểm thử

Chạy toàn bộ unit test và integration test (sử dụng profile `test` trong `src/test/resources/application-test.properties`):

```bash
./mvnw -B test
```
