# Kết quả kiểm thử NFR-02: Phân quyền dữ liệu giữa các tài khoản

## Thông tin chung

- Ngày kiểm thử: 2026-12-04
- Hình thức: Kiểm thử thủ công qua Swagger UI
- Môi trường: Local
- Tài khoản thử nghiệm: User A, User B
- Người kiểm thử: Hoà



## Mục tiêu

Xác nhận mỗi tài khoản chỉ có thể đọc và thay đổi dữ liệu thuộc sở hữu của mình.

## Điều kiện trước khi kiểm thử

- User A và User B đăng nhập được.
- Mỗi tài khoản có ít nhất một giao dịch và danh mục riêng.
- Đã ghi lại ID giao dịch/danh mục dùng để thử.
- Không ghi access token hoặc mật khẩu vào tài liệu này.

## Kết quả từng ca kiểm thử

| ID | Thao tác | Kết quả mong đợi | Kết quả thực tế | Trạng thái |
|---|---|---|---|---|
| TV4/TV5-01 | A gọi `GET /api/v1/transactions` | Chỉ thấy giao dịch của A | [Chỉ hiện các transactions của user A] | [Đạt] |
| TV4/TV5-02 | A gọi `GET /api/v1/transactions/{id_B}` | Bị từ chối; không trả dữ liệu của B | [403] | [Đạt] |
| TV4/TV5-03 | A gọi `PATCH /api/v1/transactions/{id_B}` | Bị từ chối; dữ liệu B không đổi | [403] | [Đạt] |
| TV4/TV5-04 | A gọi `DELETE /api/v1/transactions/{id_B}` | Bị từ chối; giao dịch B vẫn còn | [403] | [Đạt] |
| TV4/TV5-05 | A tạo/sửa giao dịch bằng `categoryId` của B | Bị từ chối | [403] | [Đạt] |
| TV4/TV5-06 | Lặp lại các thao tác trên theo chiều B truy cập dữ liệu A | Bị từ chối tương tự | [403] | [Đạt] |


## Kết luận

- Kết quả: [Đạt]
- Ghi chú hoặc lỗi phát hiện: [Không có]