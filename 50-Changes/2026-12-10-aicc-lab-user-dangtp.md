---
type: change
status: done
risk: Thấp
window: Bất kỳ lúc nào (LAB, không ảnh hưởng cuộc gọi)
systems: [AICC-LAB]
customer:
updated: 2026-12-10
tags: [change, aicc, lab, user]
---
# CR-LAB-AICC-USER: tạo user SuperAdmin `dangtp@basebs.com` trên AICC LAB

## Mục tiêu và lý do
- Đăng cần vào web AICC labtest để cấu hình nối với [[AIQC]]: xem Recording Storage (#161), tạo Webhook, lấy thông tin ESL.
- Tài khoản anh Kiệt đưa (`tayh@basebs.com`) **sai mật khẩu ngay từ đầu**: log `/var/log/aicc/callbot.log` ghi `09/12 09:47:50 Login attempt failed: Invalid password - tayh@basebs.com`. Đăng chọn không đổi mật khẩu của tayh mà tạo user riêng.

## Phạm vi ảnh hưởng
- Hệ thống: [[AICC-LAB]], DB 172.23.90.203 (`voicebot_db`), bảng `"Users"`. **Chỉ thêm 1 dòng**, không sửa và không xoá dòng nào khác.
- Gián đoạn: không. Không restart service.
- Thông báo cho: anh Kiệt (báo sau khi làm, vì user là SuperAdmin trên hệ thống dev đang dùng).

## Căn cứ (khảo sát chỉ đọc .203 lúc 10/12 10:32)
- .203 = `aicc-db01`, Debian 12, PostgreSQL 17.9. `log_statement = none`.
- Mọi hash trong bảng đều dạng `$2a$11$` (94 user); ứng dụng dùng BCrypt.Net-Next. Python 3 trên .203 có `crypt` BLOWFISH, tạo được hash `$2b$11$`; BCrypt.Net-Next kiểm được cả `$2b$`.
- SuperAdmin: `Role='SuperAdmin'`, `RoleId=1`, đều thuộc `TenantId=2` (BASEBS LAB TEST). Dòng mẫu là Id 12 (tayh).
- Unique: (`Username`, `TenantId`) và (`Email`, `TenantId`). Bảng `Users` của 1.0.11 **không có** cột `SecurityStamp`.
- Đăng nhập so theo cột `Username` (source 1.0.5 trên .202).

## Điều kiện tiên quyết
- [x] Backup: script dump bảng `"Users"` ra `/root/CR-LAB-AICC-USER-Users-<thời gian>.sql` (quyền 600) trước khi thêm dòng.
- [ ] Đăng chuẩn bị mật khẩu mới, tối thiểu 12 ký tự, lưu sẵn trong password manager.

## Cách chạy
- File chạy: `cr-aicc-user.cmd`, nằm trong scratchpad của phiên.
- Lệnh trong file: `ssh -t root@172.23.90.203 "echo <base64 của cr-aicc-user.sh> | base64 -d > /root/cr-aicc-user.sh && bash /root/cr-aicc-user.sh; rm -f /root/cr-aicc-user.sh"`.
- Ai nhập gì: Đăng tự nhập mật khẩu root .203, rồi nhập mật khẩu mới **hai lần** ở dấu nhắc ẩn. Claude không thấy và không lưu mật khẩu; hash chỉ nằm trong biến của phiên shell rồi bị xoá.

## Các bước thực hiện
| # | Lệnh (trong `cr-aicc-user.sh`) | Verify (mong đợi) | Rollback |
|---|---|---|---|
| 1 | Đếm user `dangtp@basebs.com` theo Username/Email; in dòng mẫu Id 12; đếm `UserPermissions` của Id 12 | Đếm = 0 (khác 0 thì **dừng**); mẫu là SuperAdmin / roleId 1 / tenant 2 | Không cần (chỉ đọc) |
| 2 | `pg_dump -d voicebot_db -t '"Users"'` > `/root/CR-LAB-AICC-USER-Users-*.sql` (umask 077) | File có dòng `COPY public."Users"` | Không cần |
| 3 | `python3 crypt.crypt(getpass, mksalt(METHOD_BLOWFISH, rounds=2048))` | Hash khớp `^$2b$11$` + 53 ký tự. Hai lần nhập khác nhau hoặc ngắn hơn 12 ký tự thì **dừng** | Không cần (chưa ghi gì) |
| 4 | Trong một transaction: `INSERT INTO "Users" (TenantId, Username, PasswordHash, FullName, Email, Role, RoleId, IsActive, Tier, IsSsoUser, ModuleAccess, CreatedAt, UpdatedAt) SELECT TenantId, 'dangtp@basebs.com', :'h', 'Dang Tran', 'dangtp@basebs.com', Role, RoleId, true, Tier, false, ModuleAccess, now(), now() FROM "Users" WHERE "Id"=12 AND "Role"='SuperAdmin'` | In ra `Da them: Id=<mới> dangtp@basebs.com SuperAdmin roleId=1 tenant=2` | `DELETE FROM "Users" WHERE "Id"=<mới> AND "Username"='dangtp@basebs.com';` Nếu khoá ngoại chặn (user đã sinh log) thì `UPDATE "Users" SET "IsActive"=false WHERE "Id"=<mới>;` |
| 5 | Đọc lại dòng mới (không in hash, chỉ 7 ký tự đầu và độ dài) | role SuperAdmin, roleId 1, tenant 2, active t, sso f, hash `$2b$11$`, dài 60 | Như bước 4 |
| 6 | Đăng đăng nhập http://172.23.90.202:5000/ai-callcenter/ bằng `dangtp@basebs.com` | Vào được, thấy menu SuperAdmin (System Settings, Tenants). `callbot.log` không có dòng `Login attempt failed` cho dangtp | Như bước 4 |

Lỗi ở bất kỳ bước nào: script dừng, không thử cách khác. Nếu bước 6 đăng nhập được nhưng thiếu quyền, ví dụ do `UserPermissions` riêng, thì lập rev2 để chép quyền. **Không tự chép thêm.**

## Phê duyệt
- Người duyệt: Đăng
- Thời điểm duyệt: 2026-12-10, khoảng 14:26 (Đăng gõ "DUYỆT CR-LAB-AICC-USER" sau khi xem tóm tắt CR)

## Kết quả thực tế
Chạy ở tab Terminal `c7`, 2026-12-10 14:27–14:29.
- **Lần 1 (14:27) và lần 2 (14:28):** bước 1–2 OK. Bước 3 dừng đúng thiết kế ("Mat khau phai tu 12 ky tu"), **chưa ghi gì vào DB**. Mỗi lần vẫn sinh một file backup.
- **Lần 3 (14:29):**
  - Bước 1: đếm `dangtp@basebs.com` = 0. Mẫu Id 12: SuperAdmin, roleId 1, tenant 2, tier Free, module Both, active true. `UserPermissions` của mẫu = 0, nên không cần chép quyền riêng.
  - Bước 2: `/root/CR-LAB-AICC-USER-Users-20261210-142910.sql`, quyền 600, 30510 byte, có dòng `COPY`.
  - Bước 3: hash `$2b$11$`, dài 60.
  - Bước 4: `Da them: Id=140 dangtp@basebs.com SuperAdmin roleId=1 tenant=2`.
  - Bước 5: `Id=140 role=SuperAdmin roleId=1 tenant=2 active=true sso=false hash=$2b$11$ len=60`. **Đạt.**
  - Cảnh báo `sudo: unable to resolve host aicc-db01` vô hại (đã biết từ khảo sát).
- **Rollback nếu cần:** `DELETE FROM "Users" WHERE "Id"=140 AND "Username"='dangtp@basebs.com';`
- Bước 6: Đăng đăng nhập được bằng `dangtp@basebs.com` và thấy đủ menu SuperAdmin (Đăng xác nhận 10/12). **Đạt. CR đóng.**

## Việc còn mở
- ~~Báo anh Kiệt đã tạo user~~: không cần, Đăng toàn quyền LAB (Đăng 11/12). Mật khẩu `tayh` anh Kiệt gửi không đúng (#156).
- Xoá file backup trong `/root` sau khi xác nhận xong, hoặc giữ theo quyết định của Đăng. Có **3 file**: `CR-LAB-AICC-USER-Users-20261210-142750.sql`, `-142830.sql`, `-142910.sql` (hai file đầu sinh ra từ hai lần dừng ở bước 3).
