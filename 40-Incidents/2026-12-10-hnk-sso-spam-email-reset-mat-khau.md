---
type: incident
status: open
updated: 2026-12-10
customer: Heineken
systems: [ecs-ssoapp01-51 192.168.182.51, ecs-ssoelastic-61 192.168.182.61, ecs-mongodb01-51 192.168.90.51, ecs-lcmapp01-51 192.168.188.51]
tags: [incident, heineken, sso, lcm, email]
---
# HNK: tenant admin bị "spam" email Đặt lại mật khẩu (SSO)

Khách [[Heineken]] (CMC Cloud). Nguồn: ảnh group Webex HNK Đăng gửi 2026-12-10 11:18. Chưa kiểm trên server.

## Đã thấy
- Khách (tag Trọng Khôi, Vũ Phương Mai - Rosie) báo 10:36: "tình trạng spam email vẫn xảy ra khi reset mật khẩu cho user" → chữ **"vẫn"**: đã bị trước đó.
- Ảnh hộp thư: nhiều email từ `connect247@basebs.com`, tiêu đề "Reset mật khẩu tài khoản LCM", nhãn Contact Center, nội dung "ĐẶT LẠI MẬT KHẨU…", lúc 10:28, 10:28, 10:29, 10:31, 10:34 (cách nhau 0–3 phút).
- Người nhận: **email tenant admin** (Kiệt hỏi "voconhoang…", Khôi xác nhận "đúng").
- Hôm 09/12 trong group: Quân từng chạy script xoá trong DB, dữ liệu bị "thiếu nên mới ra cái lỗi này"; Kiệt đã sửa lại dữ liệu qua DB. Chưa rõ có liên quan.
- Kiệt xin root SSO để xem log ES. Khôi không có root; Quang: "User Pass mặc định. Mà không thay cái Cert đâu có vào được" (chưa rõ "cert" là key SSH/key pair CMC hay chứng chỉ khác).

## Giả thuyết (chưa kiểm)
1. Email reset của user bị gửi về email tenant admin (user thiếu email / email = email admin / fallback) — khớp với "thiếu dữ liệu" hôm 09/12.
2. Job/queue gửi mail (Redis) retry lặp vì trạng thái không được ghi.
3. Có client gọi lặp API forgot/reset password (LCM hoặc bên ngoài).

## Cần vào để check
| # | Chỗ | Xem gì |
|---|---|---|
| 1 | Log mail của `connect247@basebs.com` (Admin console / hộp Sent) | Số email, người nhận, thời điểm → phân biệt 1 vs 2/3 |
| 2 | ecs-ssoapp01-51 192.168.182.51 (Win 2019) | Log IIS + log app quanh 10:28–10:34: request forgot/reset, IP nguồn, tenant, user; cấu hình SMTP và template |
| 3 | ecs-ssoelastic-61 192.168.182.61 | Log SSO đã đẩy vào ES (việc Kiệt xin root) |
| 4 | ecs-mongodb01-51 192.168.90.51 | Mongo: user HNK có email trùng email admin / thiếu email; Redis: job mail tồn đọng/retry |
| 5 | ecs-lcmapp01-51 192.168.188.51 | LCM có gọi SSO reset lặp không |
| 6 | pfSense (GUI :8443) | Luồng SMTP ra từ .182.51; chỗ chặn tạm nếu cần (phải qua [[change-request]]) |

## Đường vào / quyền còn thiếu
- Account SSH/RDP các máy trên, "cert" Quang nhắc, đường VPN vào 192.168.x của CMC: vault chưa có ([[Heineken]] §Cần xác minh). Credential x09 bị che.
- Root HNK đã chuyển cho anh Phong chưa (Khôi hỏi Quang) — chờ.
- Không dán mật khẩu vào group Webex; chuyển qua password manager.

## Việc còn mở
- [ ] Có đường vào + account
- [ ] Kiểm mục 1–5, chốt giả thuyết
- [ ] Nếu cần chặn tạm (tắt job/chặn SMTP) → CR, chờ DUYỆT
