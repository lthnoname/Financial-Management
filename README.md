<p align="center">
  <br>
  <img src="docs/image/Logo-khoa-mem.png" alt="Khoa Công nghệ Phần mềm - UIT" height="60">
  <br><br>
</p>

<h1 align="center">PocketBudget - Phần mềm Quản lý Chi tiêu Cá nhân Thông minh trên Di động</h1>

<p align="center">
  <strong>Đồ án môn học: Công nghệ Phần mềm Chuyên sâu (SE214.R11)</strong><br>
  Giảng viên hướng dẫn: ThS Trần Anh Dũng
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Flutter-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" height="28">&nbsp;
  <img src="https://img.shields.io/badge/Dart-0175C2?style=for-the-badge&logo=dart&logoColor=white" alt="Dart" height="28">&nbsp;
  <img src="https://img.shields.io/badge/Spring_Boot-6DB33F?style=for-the-badge&logo=springboot&logoColor=white" alt="Spring Boot" height="28">&nbsp;
  <img src="https://img.shields.io/badge/Java_21-ED8B00?style=for-the-badge&logo=openjdk&logoColor=white" alt="Java 21" height="28">&nbsp;
  <img src="https://img.shields.io/badge/PostgreSQL_16-316192?style=for-the-badge&logo=postgresql&logoColor=white" alt="PostgreSQL 16" height="28">&nbsp;
  <img src="https://img.shields.io/badge/Flyway-CC0200?style=for-the-badge&logo=flyway&logoColor=white" alt="Flyway" height="28">&nbsp;
  <img src="https://img.shields.io/badge/Docker-2496ED?style=for-the-badge&logo=docker&logoColor=white" alt="Docker" height="28">&nbsp;
  <img src="https://img.shields.io/badge/GitHub_Actions-2088FF?style=for-the-badge&logo=githubactions&logoColor=white" alt="GitHub Actions" height="28">
</p>

<details open>
  <summary><b>Mục lục</b></summary>
  <ol>
    <li><a href="#1-thành-viên-nhóm">Thành viên nhóm</a></li>
    <li><a href="#2-giới-thiệu-dự-án">Giới thiệu dự án</a></li>
    <li><a href="#3-kiến-trúc-hệ-thống">Kiến trúc hệ thống</a></li>
    <li><a href="#4-tính-năng-chính">Tính năng chính</a></li>
    <li><a href="#5-tech-stack">Tech Stack</a></li>
    <li><a href="#6-cấu-trúc-thư-mục">Cấu trúc thư mục</a></li>
    <li><a href="#7-bảo-mật--quản-lý-biến-môi-trường">Bảo mật & Quản lý biến môi trường</a></li>
    <li><a href="#8-hướng-dẫn-cài-đặt">Hướng dẫn cài đặt</a></li>
    <li><a href="#9-kiểm-thử--cicd">Kiểm thử & CI/CD</a></li>
    <li><a href="#10-tài-liệu-liên-quan">Tài liệu liên quan</a></li>
  </ol>
</details>

---

## 1. Thành viên nhóm

| STT | MSSV     | Họ và tên            | GitHub                                                  |
|:---:|:--------:|:---------------------|:--------------------------------------------------------|
| 1   | 24520521 | Lê Thành Hoà         | [@lthnoname](https://github.com/lthnoname)              |
| 2   | 24520001 | Lý Thế An            | [@lythean2508](https://github.com/lythean2508)          |
| 3   | 24520215 | Nghiêm Đặng Linh Chi | [@diphylleiairis](https://github.com/diphylleiairis)    |
| 4   | 24520248 | Trần Thanh Dân       | [@danttse](https://github.com/danttse)                  |
| 5   | 24520256 | Nguyễn Mạnh Đăng     | [@LifeOnlyCat](https://github.com/LifeOnlyCat)          |
| 6   | 24520842 | Trần Lê Anh Khoa     | [@harutopia0](https://github.com/harutopia0)            |

---

## 2. Giới thiệu dự án

**PocketBudget** là phần mềm quản lý chi tiêu cá nhân trên di động, hướng tới sinh viên và người dùng cá nhân có nhu cầu ghi nhận thu nhập, chi tiêu hằng ngày, phân loại theo danh mục, kiểm soát ngân sách theo tháng và theo dõi báo cáo tài chính.

Trong phạm vi sản phẩm khả dụng tối thiểu (MVP), mỗi người dùng quản lý độc lập dữ liệu tài chính thuộc tài khoản của mình. Dữ liệu thu chi được người dùng ghi nhận trực tiếp; hệ thống **không** quản lý tài chính tập thể, **không** liên kết tài khoản ngân hàng và **không** thực hiện giao dịch thanh toán trực tuyến.

---

## 3. Kiến trúc hệ thống

Hệ thống được xây dựng theo kiến trúc **Modular Monolith** 3 tầng, tách biệt rõ giữa ứng dụng di động, dịch vụ nghiệp vụ Backend và cơ sở dữ liệu quan hệ:

```mermaid
flowchart TB
    subgraph Mobile["Tầng Trình diễn — Mobile App (Flutter / Dart)"]
        M1["Auth & OTP UI"]
        M2["Dashboard & Profile UI"]
        M3["Transactions UI"]
        M4["Categories UI"]
        M5["Core (Network, Routing, Theme)"]
    end

    subgraph Backend["Tầng Dịch vụ & Nghiệp vụ — Backend (Spring Boot Modular Monolith)"]
        B0["SecurityConfig · JwtAuthenticationFilter · GlobalExceptionHandler"]
        B1["auth"]
        B2["user"]
        B3["category"]
        B4["transaction"]
        B5["budget"]
        B6["report"]
        B7["health"]
    end

    subgraph Data["Tầng Dữ liệu — PostgreSQL 16 + Flyway (V1–V9)"]
        D1["users · pending_registrations · otp_tokens · refresh_tokens"]
        D2["categories · transactions · budgets"]
    end

    Mobile -- "REST API (JSON / CSV / PDF) + JWT Bearer" --> B0
    B0 --> B1 & B2 & B3 & B4 & B5 & B6 & B7
    B1 & B2 & B3 & B4 & B5 & B6 --> Data
```

### Nguyên tắc tổ chức mã nguồn (NFR-10)
- **Backend (`backend/`)**: Tổ chức theo module nghiệp vụ (`auth`, `user`, `category`, `transaction`, `budget`, `report`, `health`) kết hợp các gói nền (`config`, `common`), phân lớp rõ ràng `Controller → Service → Repository → Entity`. Lược đồ cơ sở dữ liệu được quản lý tuần tự qua **Flyway migrations** (`V1`–`V9`), đảm bảo có thể khởi tạo từ cơ sở dữ liệu rỗng (NFR-03).
- **Mobile (`mobile/`)**: Tổ chức theo tính năng (`features/<feature>/{data, logic, presentation}` hoặc `{screens, widgets}`), tách riêng tầng dùng chung (`core/network`, `core/routing`, `core/theme`) và bộ thành phần tái sử dụng (`shared/widgets`).
- **Tài liệu theo module**: Xem thêm [backend/README.md](backend/README.md) và [mobile/README.md](mobile/README.md).

---

## 4. Tính năng chính

Các chức năng được xây dựng bám sát đặc tả yêu cầu hệ thống (FR-01 đến FR-28):

- **Xác thực & Quản lý tài khoản (FR-01 – FR-05):**
  - Đăng ký tài khoản và xác thực quyền sở hữu email qua mã **OTP** (có thời hạn hiệu lực và giới hạn số lần nhập sai).
  - Đăng nhập cấp **JWT Access Token** và **Refresh Token**; làm mới phiên đăng nhập; đăng xuất thu hồi Refresh Token.
  - Khôi phục mật khẩu qua OTP, đổi mật khẩu (yêu cầu xác nhận mật khẩu hiện tại) và cập nhật thông tin cá nhân (họ tên, ảnh đại diện).
- **Quản lý giao dịch thu/chi (FR-06 – FR-11):**
  - Ghi nhận giao dịch thu nhập (`INCOME`) và chi tiêu (`EXPENSE`) với số tiền kiểu `NUMERIC > 0`, danh mục, ngày giao dịch và ghi chú tùy chọn.
  - Chỉnh sửa thông tin giao dịch, xóa mềm (`is_deleted = TRUE`) giúp loại khỏi thống kê/ngân sách nhưng vẫn bảo toàn bản ghi vật lý.
  - Tra cứu lịch sử giao dịch với bộ lọc theo tháng/khoảng ngày, loại giao dịch, danh mục, tìm kiếm và phân trang ổn định.
- **Quản lý danh mục (FR-12 – FR-14):**
  - Tự động khởi tạo bộ danh mục mặc định cho từng tài khoản mới; bảo vệ không cho sửa/xóa trực tiếp danh mục hệ thống.
  - Thêm danh mục cá nhân theo loại thu nhập hoặc chi tiêu (kiểm tra không trùng tên trong cùng tài khoản và loại), sửa tên, vô hiệu hóa/mở lại trạng thái hoạt động, và xóa vật lý đối với danh mục chưa có giao dịch hoặc ngân sách tham chiếu.
- **Quản lý và kiểm soát ngân sách (FR-15 – FR-18):**
  - Backend REST API hỗ trợ thiết lập hạn mức ngân sách theo danh mục chi tiêu và tháng (mỗi danh mục tối đa một ngân sách trong tháng), chỉnh sửa và xóa ngân sách.
  - Tính toán tự động số tiền đã chi, số tiền còn lại, tỷ lệ sử dụng và trạng thái cảnh báo (`NORMAL` < 80%, `NEAR_LIMIT` 80%=<100%, `EXCEEDED` >= 100%).
- **Thống kê & Xuất báo cáo tài chính (FR-19 – FR-25):**
  - Backend REST API tổng hợp thu nhập, chi tiêu, dòng tiền ròng và số dư theo kỳ (mặc định 6 tháng gần nhất), phân tích cơ cấu chi tiêu theo danh mục và lọc theo khoảng thời gian.
  - Hỗ trợ xuất báo cáo định dạng **CSV (UTF-8)** và **PDF** (nhúng font Noto Sans hỗ trợ tiếng Việt).
- **Thiết lập cá nhân & Trải nghiệm người dùng (FR-26 – FR-28):**
  - Thiết lập đơn vị tiền tệ (mặc định `VND`), múi giờ (mặc định `Asia/Ho_Chi_Minh`) và số dư đầu kỳ (`>= 0`).
  - Xử lý nhất quán các trạng thái tải dữ liệu (`loading`), dữ liệu rỗng (`empty`) và thông báo lỗi thân thiện không làm lộ chi tiết nội bộ hệ thống.

---

## 5. Tech Stack

### Ứng dụng Di động (`mobile/`)
- **Ngôn ngữ & Framework:** Dart (`^3.13.4`), Flutter.
- **Giao diện:** `material_ui`, `cupertino_icons`.
- **Giao tiếp mạng:** `http` (`^1.6.0`) gọi REST API.
- **Kiểm thử & Chất lượng mã nguồn:** `flutter_test`, `flutter_lints` (`^6.0.0`).

### Backend (`backend/`)
- **Ngôn ngữ & Framework:** Java 21, Spring Boot `4.1.1` (Web MVC, Data JPA, Security, Validation, Mail).
- **Cơ sở dữ liệu & Migration:** PostgreSQL 16, Flyway (`flyway-database-postgresql`).
- **Bảo mật & Xác thực:** Spring Security (Stateless), BCrypt, JJWT (`0.11.5`).
- **Tài liệu API & Xuất tệp:** SpringDoc OpenAPI / Swagger UI (`3.2.0`), Apache PDFBox (`3.0.8`).
- **Đóng gói & CI/CD:** Docker, Docker Compose, GitHub Actions.

---

## 6. Cấu trúc thư mục

```text
Financial-Management/
├── .github/
│   └── workflows/
│       └── ci.yml                       # CI tự động chạy Flutter analyze/test và Backend test
├── backend/                             # Dịch vụ REST API (Spring Boot Modular Monolith)
│   ├── README.md                        # Tài liệu kiến trúc và vận hành module Backend
│   ├── Dockerfile                       # Multi-stage build (Maven + Temurin JRE 21, non-root user)
│   ├── docker-compose.yml               # Khởi chạy PostgreSQL 16 và Backend
│   ├── .env.example                     # Mẫu cấu hình biến môi trường (không chứa secret thật)
│   ├── pom.xml                          # Khai báo phụ thuộc Maven
│   └── src/
│       ├── main/
│       │   ├── java/com/example/backend/
│       │   │   ├── auth/                # Đăng ký, OTP, JWT login/refresh/logout, khôi phục mật khẩu
│       │   │   ├── budget/              # Quản lý ngân sách tháng và tính mức sử dụng
│       │   │   ├── category/            # Danh mục mặc định và CRUD danh mục cá nhân
│       │   │   ├── common/              # Ngoại lệ dùng chung và GlobalExceptionHandler
│       │   │   ├── config/              # SecurityConfig, JwtService, JwtAuthenticationFilter, OpenAPI
│       │   │   ├── health/              # Health check endpoint (/api/v1/health)
│       │   │   ├── report/              # Thống kê 6 tháng, cơ cấu chi tiêu, xuất CSV/PDF
│       │   │   ├── transaction/         # CRUD, lọc, phân trang và xóa mềm giao dịch
│       │   │   └── user/                # Hồ sơ cá nhân và thiết lập ví (/api/v1/me)
│       │   └── resources/
│       │       ├── application.properties
│       │       └── db/migration/        # Flyway SQL migrations (V1–V9)
│       └── test/                        # Unit tests và Integration tests (Spring Boot + PostgreSQL)
├── mobile/                              # Ứng dụng di động (Flutter)
│   ├── README.md                        # Tài liệu kiến trúc và hướng dẫn phát triển Mobile
│   ├── pubspec.yaml
│   ├── lib/
│   │   ├── main.dart                    # Entry point ứng dụng
│   │   ├── app.dart                     # Cấu hình MaterialApp, Theme và AppRouter
│   │   ├── core/                        # Thành phần dùng chung (network, routing, theme)
│   │   ├── features/                    # Module theo tính năng (auth, categories, common, dashboard, profile, transactions)
│   │   └── shared/widgets/              # Bộ UI components tái sử dụng
│   └── test/                            # Widget tests và smoke tests
└── docs/                                # Đặc tả API, schema DB, kết quả kiểm thử và tài liệu Sprint
    ├── image/
    │   └── Logo-khoa-mem.png            # Logo Khoa Công nghệ Phần mềm - UIT
    ├── api-spec.md
    ├── database-schema.md
    ├── git-workflow.md
    ├── sprint-3-an.md
    ├── sprint-4-an.md
    ├── sprint-5-an.md
    └── test-results/NFR-02.md
```

---

## 7. Bảo mật & Quản lý biến môi trường

Hệ thống tuân thủ các tiêu chí bảo mật **NFR-01**, **NFR-02** và **NFR-10**:

- **Không lưu trữ secret trong kho mã nguồn:** Các tệp `.env`, khóa bí mật (`*.key`, `*.pem`, `*.keystore`) được loại trừ khỏi Git qua `.gitignore`. Cấu hình chạy thực tế trong `backend/src/main/resources/application.properties` đọc hoàn toàn từ biến môi trường (`SPRING_DATASOURCE_*`, `JWT_SECRET`, `SMTP_*`), không nhúng mật khẩu hay khóa JWT mặc định.
- **Bảo vệ mật khẩu & OTP:** Mật khẩu tài khoản và mã OTP đăng ký được băm bằng **BCrypt** trước khi lưu vào cơ sở dữ liệu; không ghi mã OTP ra log.
- **Xác thực & Cô lập dữ liệu:** Tất cả API nghiệp vụ yêu cầu `Authorization: Bearer <accessToken>` (HS256, khóa bí mật tối thiểu 32 byte) ở chế độ `STATELESS`. Chủ sở hữu dữ liệu được xác định từ JWT `Principal` trên Backend; mọi truy cập trái phép hoặc truy cập chéo dữ liệu giữa các tài khoản bị từ chối với mã `401` hoặc `403`.
- **An toàn phản hồi lỗi:** `GlobalExceptionHandler` chuẩn hóa phản hồi JSON và ẩn hoàn toàn stack trace hoặc chi tiết lỗi nội bộ khi xảy ra sự cố hệ thống (`500`).

---

## 8. Hướng dẫn cài đặt

### Bước 1: Khởi chạy Backend & PostgreSQL (Docker Compose)

**Yêu cầu:** [Docker Desktop](https://www.docker.com/products/docker-desktop/) (hỗ trợ `docker compose`).

```bash
# 1. Sao chép mã nguồn
git clone https://github.com/lthnoname/Financial-Management.git
cd Financial-Management/backend

# 2. Tạo file .env từ file mẫu và điền thông tin của bạn
cp .env.example .env
```

Mở `backend/.env` và cập nhật các giá trị bắt buộc (giữ file `.env` ngoài Git):
- `POSTGRES_PASSWORD` và `SPRING_DATASOURCE_PASSWORD`: đặt cùng một mật khẩu PostgreSQL.
- `JWT_SECRET`: chuỗi bí mật ngẫu nhiên dài **tối thiểu 32 byte**.
- `GMAIL_USERNAME` và `GMAIL_APP_PASSWORD`: tài khoản Gmail và App Password 16 ký tự (nếu muốn gửi OTP qua email thật).

Sau đó khởi chạy toàn bộ dịch vụ:

```bash
docker compose up -d --build --wait
```

Kiểm tra dịch vụ đã sẵn sàng:
- Health check: `http://localhost:8080/api/v1/health`
- Tài liệu API (Swagger UI): `http://localhost:8080/swagger-ui.html`

> **Sao lưu & khôi phục PostgreSQL (NFR-08):** Xem hướng dẫn chi tiết từng lệnh `pg_dump` và `pg_restore` tại [docs/sprint-5-an.md](docs/sprint-5-an.md#sao-lưu-và-kiểm-tra-khôi-phục-postgresql).

---

### Bước 2: Cài đặt & Chạy Ứng dụng Di động

#### Cách 1: Cài đặt trực tiếp bằng file APK (Trải nghiệm nhanh)

1. Tải tệp `app-release.apk` mới nhất tại mục [Releases](https://github.com/lthnoname/Financial-Management/releases).
2. Chuyển tệp vào thiết bị Android và tiến hành cài đặt (cho phép cài đặt ứng dụng từ nguồn không xác định nếu thiết bị yêu cầu).
3. Mở ứng dụng **PocketBudget**, đảm bảo thiết bị có thể kết nối tới địa chỉ máy chủ Backend đang chạy, sau đó đăng ký hoặc đăng nhập để sử dụng.

#### Cách 2: Khởi chạy từ mã nguồn (Dành cho nhà phát triển)

**Yêu cầu:** [Flutter SDK](https://docs.flutter.dev/get-started/install) tương thích Dart `^3.13.4` và Android Studio / VS Code.

```bash
cd Financial-Management/mobile
flutter pub get
```

Tùy thiết bị chạy thử, chọn lệnh phù hợp để ứng dụng kết nối tới Backend cục bộ ở cổng `8080`:

- **Điện thoại Android thật cắm qua USB (khuyên dùng):**
  ```bash
  adb reverse tcp:8080 tcp:8080
  flutter run
  ```
- **Máy ảo Android Emulator:**
  ```bash
  flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
  ```
- **Trình duyệt Chrome (khớp cấu hình CORS `http://localhost:3000` của Backend):**
  ```bash
  flutter run -d chrome --web-hostname=localhost --web-port=3000 --dart-define=API_BASE_URL=http://localhost:8080
  ```

---

## 9. Kiểm thử & CI/CD

### Kiểm thử cục bộ
- **Mobile (Flutter):**
  ```bash
  cd mobile
  flutter analyze
  flutter test
  ```
- **Backend (Spring Boot + PostgreSQL):**
  ```bash
  cd backend
  ./mvnw -B test
  ```
  *(Yêu cầu PostgreSQL cục bộ cho database `financial_management_test` hoặc cấu hình biến môi trường `SPRING_DATASOURCE_*` tương ứng.)*

### Tích hợp liên tục (GitHub Actions)
Workflow [.github/workflows/ci.yml](.github/workflows/ci.yml) tự động chạy 2 job trên mỗi lần `push` và `pull_request` vào `main`/`develop`:
1. **Flutter Analyze and Test**: `flutter pub get`, `flutter analyze`, `flutter test`.
2. **Backend Test**: khởi tạo dịch vụ `postgres:16` và chạy `./mvnw -B test` với profile `test`.

---


