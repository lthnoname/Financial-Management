# Tài liệu Thiết kế Cơ sở Dữ liệu (Database Schema) — Financial Management

## 1. Tổng quan & Quy ước Thiết kế

- **Hệ quản trị CSDL**: PostgreSQL
- **Công cụ quản lý Migration**: Flyway (`classpath:db/migration`)
- **Chế độ Hibernate**: `spring.jpa.hibernate.ddl-auto=validate` (Mọi thay đổi bảng phải thông qua script SQL của Flyway).
- **Quy ước kiểu dữ liệu & Nghiệp vụ**:
  - **Tiền tệ (`amount`, `limit_amount`, `opening_balance`)**: Bắt buộc dùng `NUMERIC(15, 2)` để tránh sai số dấu phẩy động (`FR-08`).
  - **Cô lập dữ liệu (`NFR-02`)**: Mọi bảng dữ liệu nghiệp vụ đều gắn khóa ngoại `user_id` tham chiếu tới `users(id)`.
  - **Xóa mềm (`FR-10`)**: Bảng `transactions` dùng cột `is_deleted` (`BOOLEAN DEFAULT FALSE`) và `deleted_at` (`TIMESTAMP`), tuyệt đối không dùng lệnh `DELETE` vật lý.
  - **Danh mục mặc định & cá nhân (`FR-12`, `FR-14`)**: Mỗi tài khoản có bộ danh mục riêng. Cờ `is_system` bảo vệ danh mục mặc định và cờ `is_active` cho phép vô hiệu hóa danh mục cá nhân.

---

## 2. Sơ đồ Quan hệ Thực thể (ERD)

```mermaid
erDiagram
    users ||--o| user_settings : "1-1 (FR-26, FR-27)"
    users ||--o{ refresh_tokens : "1-N (FR-03)"
    users ||--o{ otp_tokens : "1-N (FR-02, FR-04)"
    users ||--o{ categories : "1-N (FR-12..14)"
    users ||--o{ transactions : "1-N (FR-06..11)"
    users ||--o{ budgets : "1-N (FR-15..18)"
    categories ||--o{ transactions : "1-N"
    categories ||--o{ budgets : "1-N"

    users {
        SERIAL id PK
        VARCHAR(100) identifier UK "Email hoặc SĐT"
        VARCHAR(255) password "BCrypt hash"
        VARCHAR(100) full_name
        BOOLEAN verification_required "Default TRUE"
        TIMESTAMP created_at
    }

    user_settings {
        SERIAL id PK
        INTEGER user_id FK, UK
        VARCHAR(10) currency "Default VND"
        VARCHAR(50) timezone "Default Asia/Saigon"
        NUMERIC(15_2) opening_balance "Default 0, >= 0"
        TIMESTAMP updated_at
    }

    refresh_tokens {
        SERIAL id PK
        INTEGER user_id FK
        VARCHAR(255) token UK
        BOOLEAN revoked "Default FALSE"
        TIMESTAMP expires_at
        TIMESTAMP created_at
    }

    otp_tokens {
        SERIAL id PK
        INTEGER user_id FK
        VARCHAR(10) otp_code "Mã 6 số"
        VARCHAR(20) purpose "VERIFY_ACCOUNT | RESET_PASSWORD"
        INTEGER attempt_count "Giới hạn nhập sai"
        BOOLEAN used "Default FALSE"
        TIMESTAMP expires_at
        TIMESTAMP created_at
    }

    categories {
        SERIAL id PK
        INTEGER user_id FK "Luôn thuộc một tài khoản"
        VARCHAR(100) name
        VARCHAR(20) type "INCOME | EXPENSE"
        BOOLEAN is_system "Default FALSE"
        BOOLEAN is_active "Default TRUE"
        TIMESTAMP created_at
    }

    transactions {
        BIGSERIAL id PK
        INTEGER user_id FK
        INTEGER category_id FK
        VARCHAR(20) type "INCOME | EXPENSE"
        NUMERIC(15_2) amount "CHECK > 0"
        DATE transaction_date
        TEXT note
        BOOLEAN is_deleted "Soft delete (Default FALSE)"
        TIMESTAMP deleted_at
        TIMESTAMP created_at
        TIMESTAMP updated_at
    }

    budgets {
        SERIAL id PK
        INTEGER user_id FK
        INTEGER category_id FK
        VARCHAR(7) budget_month "Format YYYY-MM"
        NUMERIC(15_2) limit_amount "CHECK > 0"
        TIMESTAMP created_at
        TIMESTAMP updated_at
    }
```

---

## 3. Đặc tả Chi tiết Các Bảng (Table Definitions)

### 3.1. Bảng `users` — Người dùng (`FR-01`, `FR-02`, `FR-05`)
Khớp với Entity `com.example.backend.user.User`.

| Cột | Kiểu dữ liệu | Ràng buộc | Mô tả |
| :--- | :--- | :--- | :--- |
| `id` | `SERIAL` (`INTEGER`) | `PRIMARY KEY` | Khóa chính tự tăng |
| `identifier` | `VARCHAR(100)` | `NOT NULL`, `UNIQUE` | Email hoặc Số điện thoại (đã chuẩn hóa chữ thường) |
| `password` | `VARCHAR(255)` | `NOT NULL` | Mật khẩu đã băm bằng BCrypt (`NFR-01`) |
| `full_name` | `VARCHAR(100)` | `NOT NULL` | Họ và tên người dùng |
| `verification_required` | `BOOLEAN` | `NOT NULL DEFAULT TRUE` | `TRUE`: Chờ xác thực OTP; `FALSE`: Đã kích hoạt |
| `created_at` | `TIMESTAMP` | `NOT NULL DEFAULT CURRENT_TIMESTAMP` | Thời điểm tạo tài khoản |

---

### 3.2. Bảng `user_settings` — Thiết lập Cá nhân & Số dư đầu kỳ (`FR-26`, `FR-27`)

| Cột | Kiểu dữ liệu | Ràng buộc | Mô tả |
| :--- | :--- | :--- | :--- |
| `id` | `SERIAL` | `PRIMARY KEY` | Khóa chính |
| `user_id` | `INTEGER` | `NOT NULL`, `UNIQUE`, `FK -> users(id) ON DELETE CASCADE` | Mỗi user có 1 bản ghi thiết lập |
| `currency` | `VARCHAR(10)` | `NOT NULL DEFAULT 'VND'` | Đơn vị tiền tệ mặc định (`VND`) |
| `timezone` | `VARCHAR(50)` | `NOT NULL DEFAULT 'Asia/Saigon'` | Múi giờ hiển thị |
| `opening_balance` | `NUMERIC(15, 2)` | `NOT NULL DEFAULT 0.00`, `CHECK (opening_balance >= 0)` | Số dư đầu kỳ (`FR-27`) |
| `updated_at` | `TIMESTAMP` | `DEFAULT CURRENT_TIMESTAMP` | Thời điểm cập nhật gần nhất |

---

### 3.3. Bảng `refresh_tokens` — Quản lý Phiên Đăng nhập (`FR-03`)

| Cột | Kiểu dữ liệu | Ràng buộc | Mô tả |
| :--- | :--- | :--- | :--- |
| `id` | `SERIAL` | `PRIMARY KEY` | Khóa chính |
| `user_id` | `INTEGER` | `NOT NULL`, `FK -> users(id) ON DELETE CASCADE` | Chủ sở hữu token |
| `token` | `VARCHAR(255)` | `NOT NULL`, `UNIQUE` | Chuỗi Refresh Token |
| `revoked` | `BOOLEAN` | `NOT NULL DEFAULT FALSE` | `TRUE` khi người dùng đăng xuất (`POST /auth/logout`) |
| `expires_at` | `TIMESTAMP` | `NOT NULL` | Thời점 hết hạn |
| `created_at` | `TIMESTAMP` | `NOT NULL DEFAULT CURRENT_TIMESTAMP` | Thời điểm cấp token |

---

### 3.4. Bảng `otp_tokens` — Mã OTP Xác thực & Khôi phục Mật khẩu (`FR-02`, `FR-04`)

| Cột | Kiểu dữ liệu | Ràng buộc | Mô tả |
| :--- | :--- | :--- | :--- |
| `id` | `SERIAL` | `PRIMARY KEY` | Khóa chính |
| `user_id` | `INTEGER` | `NOT NULL`, `FK -> users(id) ON DELETE CASCADE` | Người dùng nhận OTP |
| `otp_code` | `VARCHAR(10)` | `NOT NULL` | Mã OTP 6 chữ số |
| `purpose` | `VARCHAR(20)` | `NOT NULL` | `'VERIFY_ACCOUNT'` (`FR-02`) hoặc `'RESET_PASSWORD'` (`FR-04`) |
| `attempt_count` | `INTEGER` | `NOT NULL DEFAULT 0` | Số lần nhập sai (giới hạn tối đa 5 lần) |
| `used` | `BOOLEAN` | `NOT NULL DEFAULT FALSE` | Đánh dấu mã đã sử dụng |
| `expires_at` | `TIMESTAMP` | `NOT NULL` | Thời hạn hiệu lực của OTP (ví dụ: 5 phút) |
| `created_at` | `TIMESTAMP` | `NOT NULL DEFAULT CURRENT_TIMESTAMP` | Thời điểm tạo mã |

---

### 3.5. Bảng `categories` — Danh mục Thu/Chi (`FR-12`, `FR-13`, `FR-14`)

| Cột | Kiểu dữ liệu | Ràng buộc | Mô tả |
| :--- | :--- | :--- | :--- |
| `id` | `SERIAL` | `PRIMARY KEY` | Khóa chính |
| `user_id` | `INTEGER` | `NOT NULL`, `FK -> users(id)` | Chủ sở hữu danh mục mặc định hoặc cá nhân |
| `name` | `VARCHAR(100)` | `NOT NULL` | Tên danh mục (không trùng trong cùng `user_id` và `type`) |
| `type` | `VARCHAR(20)` | `NOT NULL`, `CHECK (type IN ('INCOME', 'EXPENSE'))` | Loại danh mục: Thu (`INCOME`) hoặc Chi (`EXPENSE`) |
| `is_system` | `BOOLEAN` | `NOT NULL DEFAULT FALSE` | `TRUE`: Danh mục mặc định không cho phép user sửa/xóa (`FR-12`) |
| `is_active` | `BOOLEAN` | `NOT NULL DEFAULT TRUE` | Dùng để ẩn/vô hiệu hóa khi danh mục đã có giao dịch (`FR-14`) |
| `created_at` | `TIMESTAMP` | `NOT NULL DEFAULT CURRENT_TIMESTAMP` | Thời điểm tạo |

- **Ràng buộc duy nhất**: `(user_id, type, lower(btrim(name)))`. Cùng tài khoản và loại thu/chi, tên không được trùng khi bỏ khoảng trắng đầu/cuối và không phân biệt hoa thường.

---

### 3.6. Bảng `transactions` — Giao dịch Thu/Chi (`FR-06` -> `FR-11`)

| Cột | Kiểu dữ liệu | Ràng buộc | Mô tả |
| :--- | :--- | :--- | :--- |
| `id` | `BIGSERIAL` | `PRIMARY KEY` | Khóa chính |
| `user_id` | `INTEGER` | `NOT NULL`, `FK -> users(id) ON DELETE CASCADE` | Chủ sở hữu giao dịch (`NFR-02`) |
| `category_id` | `INTEGER` | `NOT NULL`, `FK -> categories(id) ON DELETE RESTRICT` | Ngăn xóa cứng danh mục đang có giao dịch (`FR-14`) |
| `type` | `VARCHAR(20)` | `NOT NULL`, `CHECK (type IN ('INCOME', 'EXPENSE'))` | Loại giao dịch: Thu hoặc Chi |
| `amount` | `NUMERIC(15, 2)` | `NOT NULL`, `CHECK (amount > 0)` | Số tiền giao dịch (`> 0` theo `FR-06`, `FR-07`, `FR-08`) |
| `transaction_date` | `DATE` | `NOT NULL` | Ngày phát sinh giao dịch |
| `note` | `TEXT` | `NULLABLE` | Ghi chú giao dịch |
| `is_deleted` | `BOOLEAN` | `NOT NULL DEFAULT FALSE` | Cờ xóa mềm (`FR-10` — không tính vào báo cáo khi `TRUE`) |
| `deleted_at` | `TIMESTAMP` | `NULLABLE` | Thời điểm xóa mềm |
| `created_at` | `TIMESTAMP` | `NOT NULL DEFAULT CURRENT_TIMESTAMP` | Thời điểm tạo |
| `updated_at` | `TIMESTAMP` | `DEFAULT CURRENT_TIMESTAMP` | Thời điểm chỉnh sửa gần nhất |

---

### 3.7. Bảng `budgets` — Ngân sách theo Danh mục & Tháng (`FR-15` -> `FR-18`)

| Cột | Kiểu dữ liệu | Ràng buộc | Mô tả |
| :--- | :--- | :--- | :--- |
| `id` | `SERIAL` | `PRIMARY KEY` | Khóa chính |
| `user_id` | `INTEGER` | `NOT NULL`, `FK -> users(id) ON DELETE CASCADE` | Chủ sở hữu ngân sách |
| `category_id` | `INTEGER` | `NOT NULL`, `FK -> categories(id) ON DELETE RESTRICT` | Danh mục áp dụng ngân sách |
| `budget_month` | `VARCHAR(7)` | `NOT NULL` | Kỳ ngân sách định dạng `'YYYY-MM'` (ví dụ `'2026-11'`) |
| `limit_amount` | `NUMERIC(15, 2)` | `NOT NULL`, `CHECK (limit_amount > 0)` | Hạn mức ngân sách trong tháng (`FR-15`) |
| `created_at` | `TIMESTAMP` | `NOT NULL DEFAULT CURRENT_TIMESTAMP` | Thời điểm tạo |
| `updated_at` | `TIMESTAMP` | `DEFAULT CURRENT_TIMESTAMP` | Thời điểm chỉnh sửa |

- **Ràng buộc duy nhất**: `UNIQUE (user_id, category_id, budget_month)` — Mỗi danh mục trong 1 tháng của 1 người dùng chỉ có tối đa 1 ngân sách (`FR-15`).

---

## 4. Chiến lược Đánh Chỉ mục — Database Indexing (`NFR-04`)

API danh sách giao dịch (`GET /api/v1/transactions`) dùng các index partial được tạo ở migration V7. Cột loại thu/chi nằm trong `categories`, không nằm trong `transactions`; truy vấn lọc theo loại join sang bảng danh mục. Kiểm thử NFR-04 đo API với 10.000 giao dịch hoạt động, một trang 100 dòng và các bộ lọc phổ biến.

Các index đang có:

| Index | Cột | Phạm vi | Mục đích |
| --- | --- | --- | --- |
| `idx_transactions_category_id` | `category_id` | Full index | Foreign-key lookups and joins from category filters, including transaction-type filters. |
| `idx_transactions_user_date_active` | `user_id, transaction_date DESC, id DESC` | `is_deleted = FALSE` | Lọc theo người dùng, lọc ngày và phân trang theo thứ tự mới nhất. |
| `idx_transactions_user_category_date_active` | `user_id, category_id, transaction_date DESC, id DESC` | `is_deleted = FALSE` | Lọc theo danh mục và ngày, đồng thời giữ thứ tự phân trang. |
| `idx_transactions_budget_spending_cover` | `user_id, category_id, transaction_date`, include `amount` | `is_deleted = FALSE` | Tổng hợp chi phí theo danh mục và kỳ ngân sách. |
| `idx_transactions_monthly_spending_cover` | `user_id, transaction_date, category_id`, include `amount` | `is_deleted = FALSE` | Tổng hợp giao dịch theo tháng và danh mục. |

Các index V9 còn hỗ trợ ngân sách. Trước khi thêm index mới, kiểm tra kế hoạch thực thi của truy vấn bằng `EXPLAIN (ANALYZE, BUFFERS)` để tránh tạo index trùng với các index hiện có.

Kiểm thử tích hợp `TransactionListPerformanceIntegrationTest` xác nhận median phản hồi dưới 2 giây cho các truy vấn danh sách mặc định, theo ngày, danh mục và loại. Chạy trên PostgreSQL trong Docker Compose với một database kiểm thử riêng.

---

## 5. Quy ước Quản lý Flyway Migration

Các file SQL được đặt tại `backend/src/main/resources/db/migration/` theo chuẩn tên `V<version>__<description>.sql`:

| Phiên bản | Tên file | Nội dung |
| :--- | :--- | :--- |
| `V1` | `V1__create_core_schema.sql` | Tạo bảng người dùng, danh mục, giao dịch, refresh token và ngân sách. |
| `V2` | `V2__add_categories_and_wallet_settings.sql` | Bổ sung thiết lập ví, trạng thái danh mục và khởi tạo mặc định cho từng người dùng. |
| `V3` | `V3__create_otp_tokens.sql` | Tạo bảng và index tra cứu OTP. |
| `V4` | `V4__add_refresh_token_revocation.sql` | Bổ sung thu hồi refresh token và index token còn hiệu lực. |
| `V5` | `V5__add_email_to_users.sql` | Bổ sung email cho người dùng. |
| `V6` | `V6__create_pending_registrations.sql` | Tạo bảng đăng ký chờ OTP và index thời hạn. |
| `V7` | `V7__soft_delete_transactions.sql` | Bổ sung xóa mềm và partial index cho giao dịch hoạt động. |
| `V8` | `V8__enforce_monthly_budget_uniqueness.sql` | Ràng buộc ngân sách theo tháng dương lịch và unique index. |
| `V9` | `V9__optimize_budget_spending_queries.sql` | Thêm covering index cho truy vấn tổng hợp ngân sách. |
