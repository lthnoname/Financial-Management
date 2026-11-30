# Sprint 3 — TV5 — Lý Thế An

Phân công trong tab **Sprint 3** của bảng kế hoạch: API sửa/xóa mềm giao dịch và CRUD danh mục cá nhân.

Nền tích hợp gồm `main` tại `427e09f` và phần phân quyền của Chi tại `f7589f2` (đã bao gồm `main`).

## API giao dịch

Tất cả endpoint yêu cầu `Authorization: Bearer <accessToken>`. Chủ sở hữu lấy từ JWT; header `X-User-Id` không xác định tài khoản.

| Method | Endpoint | Kết quả |
| --- | --- | --- |
| POST | `/api/v1/transactions` | Tạo giao dịch, trả `201` |
| GET | `/api/v1/transactions/{id}` | Chi tiết giao dịch chưa xóa |
| PATCH | `/api/v1/transactions/{id}` | Sửa các trường được gửi trong body |
| DELETE | `/api/v1/transactions/{id}` | Xóa mềm, trả `204`, không có body |
| GET | `/api/v1/transactions` | Lọc, phân trang lịch sử chưa xóa |

PATCH ví dụ:

```json
{
  "amount": 75000,
  "categoryId": 3,
  "date": "2026-11-29",
  "note": "Cập nhật chi phí đi lại"
}
```

- Các trường bỏ qua giữ nguyên giá trị. Gửi `"note": null` hoặc chuỗi rỗng để xóa ghi chú.
- Số tiền phải dương, tối đa 13 chữ số phần nguyên và 2 chữ số thập phân. Ngày không được ở tương lai; ghi chú tối đa 500 ký tự.
- `amount`, `categoryId`, `date` không nhận `null`; body rỗng trả `400`.
- Danh mục mới phải thuộc cùng tài khoản, đang hoạt động và cùng loại thu/chi với giao dịch. Có thể sửa số tiền/ghi chú của giao dịch cũ dùng danh mục đã vô hiệu hóa.
- Truy cập giao dịch của tài khoản khác trả `403`. ID không tồn tại hoặc đã xóa mềm trả `404`, kể cả khi sửa/xóa lại.

Ví dụ lịch sử:

```text
GET /api/v1/transactions?from=2026-11-01&to=2026-11-30&type=EXPENSE&categoryId=3&page=0&size=20
```

Các bộ lọc đều tùy chọn. Khoảng ngày gồm cả hai đầu. `page` bắt đầu từ 0; `size` mặc định 20, từ 1 đến 100. Sắp xếp `date DESC, id DESC` giúp các giao dịch cùng ngày có thứ tự cố định giữa các trang khi dữ liệu không thay đổi. Bộ lọc danh mục không được truy cập tài khoản khác.

```json
{
  "content": [],
  "page": 0,
  "size": 20,
  "totalElements": 0,
  "totalPages": 0
}
```

## Danh mục cá nhân

Các API Sprint 2 được giữ tương thích và kiểm tra lại cho Sprint 3:

- `GET /api/v1/categories`: danh mục của tài khoản đăng nhập.
- `POST /api/v1/categories`: `{"name":"Học tập","type":"EXPENSE"}`.
- `PATCH /api/v1/categories/{id}`: đổi `name` hoặc `isActive`.
- `DELETE /api/v1/categories/{id}`: chỉ xóa danh mục cá nhân chưa có giao dịch/ngân sách.

Tên trùng trong cùng loại thu/chi và tài khoản trả `409`. Không sửa/xóa danh mục mặc định hoặc danh mục của người khác (`403`). Danh mục có giao dịch, kể cả đã xóa mềm, tiếp tục được bảo vệ (`409`); có thể vô hiệu hóa để giữ lịch sử.

## Database và tích hợp

Migration mới `V6__soft_delete_transactions.sql` bổ sung `is_deleted`, `deleted_at` và index cho lịch sử. Dữ liệu có sẵn mặc định chưa xóa. Không sửa các migration V1–V5 đã áp dụng.

Entity `Transaction` tự loại bản ghi đã xóa khỏi truy vấn ORM, kể cả tổng hợp JPQL; thao tác xóa entity cũng được chuyển thành UPDATE. Những API báo cáo/ngân sách dùng SQL thuần sau này cần thêm `is_deleted = FALSE` vào truy vấn. Module báo cáo và ngân sách chưa được triển khai trong phần việc này.

CORS cho `http://localhost:3000` hỗ trợ GET/POST/PATCH/DELETE/OPTIONS để giao diện gọi các API mới.

## Chạy và kiểm tra

1. Chạy PostgreSQL và cấu hình `SPRING_DATASOURCE_URL`, `SPRING_DATASOURCE_USERNAME`, `SPRING_DATASOURCE_PASSWORD` cho database của bạn. Khi chạy backend ngoài Docker, URL dùng `localhost` và cổng PostgreSQL thực tế; hostname `postgres-db` trong `.env.example` dành cho mạng Docker. Nếu đặt `JWT_SECRET`, dùng giá trị ít nhất 32 byte.
2. Trong thư mục `backend`, chạy `./mvnw.cmd spring-boot:run`. Flyway tự áp dụng V6.
3. Mở `http://localhost:8080/swagger-ui.html`, đăng nhập bằng tài khoản đã xác minh qua `/api/v1/auth/login`, sao chép access token vào nút **Authorize** để gọi API.
4. Lấy ID danh mục từ `/api/v1/categories`; tạo giao dịch; gọi GET chi tiết, PATCH rồi DELETE. Kiểm tra giao dịch biến mất khỏi lịch sử và GET chi tiết trả `404`.
5. Với tài khoản thứ hai, thử đọc/sửa/xóa giao dịch của tài khoản thứ nhất: phải trả `403`.

Chạy test bằng database PostgreSQL riêng để kiểm thử:

```powershell
$env:SPRING_DATASOURCE_URL = 'jdbc:postgresql://localhost:5432/financial_management_test'
$env:SPRING_DATASOURCE_USERNAME = 'postgres'
# Đặt SPRING_DATASOURCE_PASSWORD theo database kiểm thử của bạn.
./mvnw.cmd test
```

`Sprint3TransactionIntegrationTest` kiểm tra JWT thực, quyền sở hữu, PATCH/validation, xóa mềm và dữ liệu vật lý, tổng hợp ORM, lọc/phân trang, danh mục đang dùng/vô hiệu hóa, và CORS. Test tự tạo tài khoản có định danh ngẫu nhiên và dọn dữ liệu của các tài khoản này sau khi chạy.

Kết quả ngày 30/11/2026: toàn bộ 20 test backend đạt trên PostgreSQL 16.16 (0 lỗi, 0 thất bại, 0 bỏ qua). Đã kiểm tra nâng cấp schema từ V2 lên V6 và chạy V1–V6 trên database mới.
