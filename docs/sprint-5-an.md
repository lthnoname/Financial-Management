# Sprint 5 · TV6 Lý Thế An

## Chạy dự án trên Windows

1. Mở Docker Desktop. Mở PowerShell tại thư mục dự án, rồi chạy `cd backend`.
2. Tạo `backend/.env` bằng `Copy-Item .env.example .env` nếu file chưa có. Sửa `POSTGRES_PASSWORD` và `SPRING_DATASOURCE_PASSWORD` thành cùng một mật khẩu. Giữ đường dẫn DB qua `postgres-db:5432` khi backend chạy trong Docker. Đặt `JWT_SECRET` riêng có ít nhất 32 byte. Nếu đăng ký tài khoản mới để demo, điền cấu hình Gmail SMTP để nhận OTP. Giữ `.env` ngoài Git.
3. Build và chờ hai dịch vụ chạy tốt.

   ```powershell
   docker compose up -d --build --wait
   docker compose ps
   Invoke-RestMethod http://localhost:8080/api/v1/health
   ```

   Nếu backend dừng, xem `docker compose logs --tail 100 backend-app`. Các bản Sprint 4 cũ có thể đã áp dụng V6/V7 theo thứ tự khác với `main`; nếu Flyway báo lỗi checksum trên DB cũ, giữ lại volume và tạo bản sao lưu trước khi xử lý. DB demo mới có thể chạy toàn bộ migration từ đầu.
4. Nếu cần chạy Flutter, mở cửa sổ PowerShell khác tại thư mục `mobile`. Repo yêu cầu Dart tương thích với ràng buộc trong `mobile/pubspec.yaml`. Cổng 3000 khớp CORS của backend.

   ```powershell
   flutter pub get
   flutter run -d chrome --web-hostname=localhost --web-port=3000 --dart-define=API_BASE_URL=http://localhost:8080
   ```

## Kiểm tra API báo cáo

Mở [Swagger](http://localhost:8080/swagger-ui.html). Gọi `POST /api/v1/auth/login` với tài khoản ứng dụng, rồi dán `accessToken` vào nút **Authorize**.

| Endpoint | Kiểm tra |
| --- | --- |
| `GET /api/v1/reports/summary` | Có đúng 6 tháng tính tới hôm nay theo múi giờ của ví. Tháng trống có thu, chi và dòng tiền bằng 0. |
| `GET /api/v1/reports/summary?from=2026-12-01&to=2026-12-14` | Kiểm tra tổng tiền và mảng `months` trong kỳ, tính cả hai ngày biên. |
| `GET /api/v1/reports/by-category?from=2026-12-01&to=2026-12-14&type=EXPENSE` | Có tổng chi và tỷ lệ phần trăm theo từng danh mục, lớn nhất đứng trước. Kỳ trống trả mảng rỗng. |
| `GET /api/v1/reports/export.csv` | Tải CSV UTF-8 với tiêu đề cột, ngày, loại, danh mục, số tiền, đơn vị và ghi chú. |
| `GET /api/v1/reports/export.pdf` | Tải PDF có kỳ báo cáo, tổng thu, tổng chi và bảng chi tiết có tiêu đề lặp ở mỗi trang. |

Ví dụ nếu ví có số dư đầu kỳ 1.000.000 VND, trong kỳ thu 5.000.000 VND và chi 2.000.000 VND, API trả dòng tiền ròng 3.000.000 VND và số dư theo kỳ 4.000.000 VND. Để kiểm tra lọc, dùng cùng `from` và `to` cho cả bốn API. Thử thêm `type=EXPENSE` và `categoryId` của một danh mục vào hai URL xuất file. Xóa mềm một giao dịch rồi gọi lại các API để đối chiếu tổng tiền.

Hai API xuất file dùng bộ lọc giống nhau. CSV giữ nguyên Unicode. PDF nhúng Noto Sans để hiển thị tiếng Việt. Ký tự nằm ngoài bộ glyph của font, chẳng hạn một số emoji trong tên danh mục, hiển thị thành `?` trong PDF. [Nguồn Noto Sans và giấy phép SIL OFL](https://github.com/notofonts/noto-fonts/tree/ffebf8c1ee449e544955a7e813c54f9b73848eac).

## Seed dữ liệu demo và kiểm tra NFR-04

Chạy từ thư mục `backend` sau khi PostgreSQL trong Docker Compose đã sẵn sàng. Khi tạo volume PostgreSQL lần đầu, Compose cài một marker phía database để nhận diện môi trường local. Script từ chối chạy nếu marker này không tồn tại, database đích không khớp hoặc thiếu xác nhận rõ ràng; script chỉ xóa giao dịch có marker do chính nó tạo cho tài khoản demo.

Khai báo thông tin database local trong PowerShell:

```powershell
$dbUser = 'admin'
$dbName = 'finance_db'
```

Nếu volume PostgreSQL đã tồn tại trước khi thêm marker, cài marker một lần bằng lệnh sau trước khi chạy seed:

```powershell
Get-Content -Raw .\scripts\mark-local-database.sql | docker compose exec -T postgres-db psql -U $dbUser -d $dbName -v ON_ERROR_STOP=1
```

Trên Linux, chạy từ thư mục `backend`. Lệnh bên dưới đọc thông tin database đã cấu hình trong Compose và gửi file SQL từ máy host vào `psql`; không cần dựa vào đường dẫn mount bên trong container:

```bash
docker compose exec -T postgres-db sh -c \
  'psql -v ON_ERROR_STOP=1 -U "$POSTGRES_USER" -d "$POSTGRES_DB"' \
  < scripts/mark-local-database.sql
```

Xác nhận marker trước khi seed. Cột thứ ba phải là `local`:

```bash
printf '%s\n' "SELECT current_database(), current_user, current_setting('pocketbudget.environment', true);" |
  docker compose exec -T postgres-db sh -c \
  'psql -U "$POSTGRES_USER" -d "$POSTGRES_DB" -AtF " | "'
```

Tên container như `finance-postgres` không phải tên database hay tên role. Nếu lệnh seed báo marker không khớp hoặc `unrecognized value ":seed_allowed"`, kiểm tra marker ở trên; marker bị thiếu làm điều kiện an toàn không nhận được giá trị hợp lệ. Không chạy seed cho đến khi marker là `local`.

Chạy seed script:

```powershell
Get-Content -Raw .\scripts\seed-demo.sql | docker compose exec -T postgres-db psql -v ON_ERROR_STOP=1 -v seed_demo_confirm=LOCAL_ONLY -v seed_demo_db=$dbName -U $dbUser -d $dbName
```

Tài khoản đăng nhập demo là `demo@pocketbudget.local` với mật khẩu `PocketBudget-Demo-2026!`. Chỉ dùng dữ liệu đăng nhập này trên môi trường local/demo.

Kiểm tra độ trễ trên database riêng để không dùng chung dữ liệu trình diễn. Tạo database kiểm thử một lần, rồi chạy test với chính sách và giá trị `POSTGRES_USER`/`POSTGRES_PASSWORD` trong `.env`:

```powershell
docker compose exec -T postgres-db createdb -U $dbUser financial_management_perf_test
$env:SPRING_DATASOURCE_URL = 'jdbc:postgresql://127.0.0.1:5433/financial_management_perf_test'
$env:SPRING_DATASOURCE_USERNAME = $dbUser
$env:SPRING_DATASOURCE_PASSWORD = '<POSTGRES_PASSWORD from .env>'
.\mvnw.cmd -Dtest=TransactionListPerformanceIntegrationTest test
```

Trên Linux, chạy từ thư mục `backend`. Tạo database kiểm thử một lần; nếu database đã tồn tại thì bỏ qua lệnh `createdb`:

```bash
docker compose exec -T postgres-db sh -c \
  'createdb -U "$POSTGRES_USER" financial_management_perf_test'
```

Chạy test bằng các giá trị hiện có trong `.env`. Khối lệnh chạy trong subshell, nên không sửa file `.env` hay giữ các biến tạm trong terminal sau khi kết thúc:

```bash
(
  set -a
  . ./.env
  set +a

  SPRING_DATASOURCE_URL='jdbc:postgresql://127.0.0.1:5433/financial_management_perf_test' \
  SPRING_DATASOURCE_USERNAME="$POSTGRES_USER" \
  SPRING_DATASOURCE_PASSWORD="$POSTGRES_PASSWORD" \
  sh ./mvnw -Dtest=TransactionListPerformanceIntegrationTest test
)
```

Test tạo 10.000 giao dịch đang hoạt động trong transaction kiểm thử riêng, làm nóng từng truy vấn một lần, rồi đo năm lần cho mỗi trường hợp mặc định, ngày, danh mục và loại. Median của từng trường hợp phải dưới 2 giây. Bộ dữ liệu kiểm thử rollback khi test kết thúc.

## Sao lưu và kiểm tra khôi phục PostgreSQL

Chạy trong thư mục `backend` khi dịch vụ `postgres-db` đang hoạt động. Đổi giá trị `$dbUser` và `$dbName` cho khớp `.env`.

```powershell
$dbUser = 'admin'
$dbName = 'finance_db'
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$backup = Join-Path $env:USERPROFILE "finance-$stamp.dump"
$containerDump = "/tmp/finance-$stamp.dump"
docker compose exec -T postgres-db pg_dump -U $dbUser -d $dbName -Fc --no-owner --no-privileges -f $containerDump
if ($LASTEXITCODE -ne 0) { throw 'pg_dump thất bại' }
docker compose cp "postgres-db:${containerDump}" "$backup"
if ($LASTEXITCODE -ne 0) { throw 'Không chép được file backup' }
Get-Item -LiteralPath $backup
```

Khôi phục vào **DB mới** trong cùng container và kiểm tra số giao dịch. File dump chứa dữ liệu tài khoản, vì vậy lưu ở nơi riêng tư.

```powershell
$restoreDb = "finance_restore_$(Get-Date -Format 'yyyyMMddHHmmss')"
$restoreDump = "/tmp/$restoreDb.dump"
docker compose cp "$backup" "postgres-db:${restoreDump}"
if ($LASTEXITCODE -ne 0) { throw 'Không chép được file để phục hồi' }
docker compose exec -T postgres-db createdb -U $dbUser $restoreDb
if ($LASTEXITCODE -ne 0) { throw 'Không tạo được DB trống' }
docker compose exec -T postgres-db pg_restore -U $dbUser -d $restoreDb --exit-on-error --single-transaction --no-owner --no-privileges $restoreDump
if ($LASTEXITCODE -ne 0) { throw 'pg_restore thất bại' }
docker compose exec -T postgres-db psql -U $dbUser -d $restoreDb -c 'SELECT count(*) FROM transactions;'
docker compose exec -T postgres-db rm -f $containerDump $restoreDump
```

Muốn mở ứng dụng trên DB phục hồi, cập nhật `SPRING_DATASOURCE_URL` trong `.env` sang tên DB mới rồi chạy `docker compose up -d --wait backend-app`. Dùng `docker compose down` để tắt dự án và giữ dữ liệu. [Tài liệu PostgreSQL về pg_dump và pg_restore](https://www.postgresql.org/docs/16/app-pgrestore.html).
