---
type: incident
status: resolved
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
| 2 | ecs-ssoapp01-51 192.168.182.51 (Win 2019) | Log IIS + log app quanh 10:28–10:34: request forgot/reset, IP nguồn, tenant, user; cấu hình SMTP và template |
| 3 | ecs-ssoelastic-61 192.168.182.61 | Log SSO đã đẩy vào ES (việc Kiệt xin root) |
| 4 | ecs-mongodb01-51 192.168.90.51 | Mongo: user HNK có email trùng email admin / thiếu email; Redis: job mail tồn đọng/retry |
| 5 | ecs-lcmapp01-51 192.168.188.51 | LCM có gọi SSO reset lặp không |
| 6 | pfSense (GUI :8443) | Luồng SMTP ra từ .182.51; chỗ chặn tạm nếu cần (phải qua [[change-request]]) |

- Bỏ qua log mail connect247 (Đăng 11:25: mail gửi thật nên khách mới nhận).
- Cửa sổ điều tra: 10:25–10:40 UTC+7 = **03:25–03:40 UTC** (log IIS ghi giờ UTC).
- Từ devmasterpc (shell Claude) không tới được 192.168.x CMC (test TCP 3389/443/22/9200/8443 đều fail 11:25) → Đăng/Kiệt tự chạy lệnh read-only.

- 2026-12-10 ~11:35: Đăng vào VPN HNK (OpenVPN GUI). Trình duyệt trong app Claude tới được `http://192.168.182.61:9200`: ES **bật security**, trả 401 (Basic/ApiKey) → cần account ES, root không phải điều kiện. `:5601` (Kibana) không mở được. Shell Linux của Claude không đi qua VPN.

- 11:49: Đăng RDP vào ecs-ssoapp01-51 bằng Administrator. IIS có 4 site `sso_center_root`, `sso_iam_root`, `sso_center`, `sso_iam` (E:\SSO\*). Không có file log IIS `u_ex261210*`, không có scheduled task gửi mail, không có kết nối 25/465/587 lúc kiểm.
- **12:49 Kiệt (group): nguyên nhân là job của SSO khi reset pass user gửi liên tục → hướng xử lý: upgrade SSO lên 3.2.2.** Khôi 12:50: tạo user mới cũng gửi liên tục. Kiệt nhờ Quang upgrade; Khôi 13:08 hỏi downtime và team nào làm (Đăng hay Quang). Đăng 14:19: Kiệt đã fix phần kia.
- Drive (14:2x): chưa thấy release note / hướng dẫn nâng cấp SSO 3.2.2.

## Lệnh check (read-only)
SSO App / LCM App (PowerShell, Admin):
```powershell
Import-Module WebAdministration
Get-Website | select name,physicalPath,@{n='log';e={$_.logFile.directory}}
$f = Get-ChildItem C:\inetpub\logs\LogFiles\W3SVC* -Filter u_ex261210*.log
Select-String -Path $f.FullName -Pattern 'forgot|reset|password' | ? { $_.Line -match ' 03:[2-4]\d:' } | select -Expand Line
Select-String -Path $f.FullName -Pattern 'forgot|reset' | % { $c=$_.Line -split ' '; "$($c[4]) $($c[8])" } | group | sort Count -desc
Get-ChildItem <physicalPath> -Recurse -Include *.log,*.txt | ? LastWriteTime -gt (Get-Date).Date | select FullName,LastWriteTime
Get-ScheduledTask | ? State -ne Disabled | ? TaskPath -notlike '\Microsoft*'
Get-NetTCPConnection -RemotePort 25,465,587 -EA 0
```
ES (từ SSO App hoặc SSH 182.61): `_cat/indices?v`, rồi `_search` lọc `@timestamp` 03:25–03:40Z + `reset OR forgot OR mail`. Nếu 9200 mở trong mạng 192.168.182.x thì không cần root.
Mongo/Redis (SSH 90.51): list collection khớp `user|mail|email|reset|token|job|queue`; đếm user HNK theo email (email trùng email admin / rỗng); `redis-cli info keyspace`, `--scan --pattern '*mail*'`, `LLEN` các queue. Không copy dữ liệu người dùng vào vault.
pfSense: Diagnostics → States lọc 192.168.182.51 port 25/465/587; Status → System Logs → Firewall.
Hỏi nhanh: nội dung 1 email (che link/mật khẩu) có ghi tên user được reset không; admin làm gì lúc 10:28–10:34.

## GitLab SSO (đọc 2026-12-10 ~15:35, Chrome của Đăng, chỉ đọc)
- Group `gitlab.smbbasebs.com/sso`: `be-sso-iam` (IAM), `be-sso-center` (Center), `sso-service` (logic chung, build thành DLLService chép vào IAM/Center), `basebs-web-portal-fe` (FE), `sso_script_db` (script Mongo), `be-sso-customer-register`.
- Bản Cloud: tag **v3.2.2** ngày 2026-12-01 trên IAM/Center/Service/FE; MR Release→PROD 2026-12-08. Đang làm 3.2.3 (nhánh `3.2.3_pending`). Bản VTB là nhánh riêng (2.4.x).
- CHANGELOG 3.2.2 (IAM/Center): lưu user không mất Nhóm CRM v4.0/v4.1; role admin đúng khối; tạo tenant CRM chờ 4 phút; sửa user chỉ gửi dịch vụ có đổi. Center thêm: **thay chứng thư ký token `idsrv3test.pfx` (bản cũ hết hạn; server dùng khoá riêng thì phải cập nhật `AuthenSigningKey` của IAM)** → khả năng đây là "Cert" Quang nhắc.
- **Không thấy sửa lỗi gửi mail/job trong diff 3.2.1→3.2.2** (sso-service, IAM, Center: không dòng nào về mail/job/reset/smtp). Source IAM/Center gần như chỉ đổi DLLService + pfx + CHANGELOG. → Chưa chứng minh 3.2.2 hết spam; phụ thuộc bản HNK đang chạy (chưa biết).
- Nhánh `sso-cloud-dev` (sso-service) có commit 2026-11-18 "fix action log noise: AICC no-channel log, expire job errors" — chưa rõ có trong 3.2.2.
- Script DB: 3.2.2 không cần script (commit dd3a5100). Nếu HNK < 3.2.1 thì phải chạy 5 script `v3.2.1/` (email template AIQC/CRM v5/UnifyChat, role nhật ký, UnifyChat). Từ 3.0.0 SSO dùng MongoDB.
- CI dùng template `Template-CI/SSO` (template-iam.yml / template-center.yml) — tool chặn đọc vì có secret, chưa biết CI có deploy tự động không.

## Bản SSO HNK đang chạy (Đăng chạy lệnh 15:34, ảnh RDP)
- `E:\SSO\FE\version.json`, `E:\SSO\FE-Root\version.json`: 2026-07-14 14:51. DLL `BaseSignOn.CoreData/Libraries/Services.dll` (FileVersion 1.0.0.0, không dùng được): một bộ 2026-07-15 13:26, một bộ 2026-07-14 14:59. → **[SL] build 3.2.0 bản đầu (CHANGELOG 3.2.0 ngày 2026-07-14)**, chưa đọc nội dung version.json.
- sso_center_root bind `*:6700`. Trên màn RDP có mở một file log có stack trace EntityFrameworkCore (chưa đọc).
- GitLab sso-service: commit **5ef21593 (2026-07-21, quandh) "fix bug forgot password"** — thêm entity `ForgotPasswordSession` (collection Mongo mới), sửa `AccountService` + `UserService` phần gửi mail. Commit này **sau** build HNK và **có trong tag v3.2.2** → khớp với nhận định của Kiệt. Commit `ad2dc452` "expire job errors" (nhánh sso-cloud-dev) **không** nằm trong tag nào.
- Đi từ 3.2.0 lên 3.2.2 phải qua 3.2.1 → chạy 5 script Mongo `sso_script_db/v3.2.1/` + thay `idsrv3test.pfx` / `AuthenSigningKey`.

## Nguyên nhân (log IAM Đăng dán 15:46, đoạn 10:30–10:51) — đã thấy trong log
- Hangfire job `de0fa013-…` chạy `AccountService.SendMailResetPassword(user, pass, unitCode, lstSendMailChannelCode, email)`. Mỗi lần chạy: đọc `EmailTemplateSystemTypes` / `EmailTemplates` / `EmailTemplateFields` (10:31:08, 10:34:08, 10:41:08) → khoảng 4–6 giây sau (gửi SMTP) → `Repository.FirstOrDefault` tại `AccountService.cs:2407` ném **NullReferenceException** (tham số LINQ null) → job fail → Hangfire **retry 10 lần** (attempt 4: 10:31:14, 5: 10:34:12, 6: 10:41:13, attempt 7 hẹn +11:10).
- → **Mail đã gửi xong rồi mới lỗi, nên mỗi lần retry lại gửi thêm 1 mail.** Khớp giờ mail khách nhận (10:31, 10:34). Mỗi lần reset có thể ra tới ~11 mail kéo dài vài giờ. Tạo user mới chắc cùng cơ chế.
- 10:51:37 Hangfire server dừng ("caught stopping signal / Application is shutting down"), 20 phút sau request cuối (10:31:25) → [SL] **IIS app pool idle timeout 20 phút**. Job retry còn trong storage sẽ chạy tiếp khi app được đánh thức → mail đến từng đợt, khó đoán.
- [SL] Giá trị null có thể do dữ liệu bị thiếu sau script xoá DB hôm 09/12 (Kiệt đã sửa dữ liệu). Bản sửa code là commit 5ef21593 (có trong 3.2.2).
- Bảo mật: job Hangfire nhận tham số `pass` → **mật khẩu mới nằm dạng rõ trong storage Hangfire** (Mongo/Redis) suốt thời gian retry. Báo dev.
- Log có email người dùng Heineken: không chép vào vault.

## Hangfire trên SSO HNK (Đăng chạy lệnh 16:07)
- DLL: IAM / IAM-Root có `Hangfire.Core` + `Hangfire.MemoryStorage` + `Hangfire.SqlServer` (2022); Center / Center-Root có `Hangfire.MemoryStorage.Core` (2021). **Không có Hangfire.Mongo / Hangfire.Redis.**
- `/hangfire` trả 404 trên cả 4 port (6700 center_root, 8700 iam_root, 6701 center, 8701 iam) → không bật dashboard.
- appsettings.Production (IAM, Center và bản Root) có các key `ConnectionStrings` (CenterDbConnection, PartialDbConnection), `MongoDbSettings`, `ContextOptionRedis`, `ConfigGmail`, `ConfigJobScheduling`, `Email`, `ListEmailEndUser`.
- [SL] Nhiều khả năng job lưu **trong RAM (MemoryStorage)**: log lúc dừng ghi "reported itself as stopped in 0,216 ms" (không có thao tác DB). Nếu đúng: job retry **mất khi app pool dừng/recycle** → job `de0fa013` đã mất lúc 10:51:37; mail lặp sau đó chỉ do lần reset/tạo user mới. Đính chính dòng "job sẽ chạy tiếp khi app được đánh thức" ở trên (chỉ đúng nếu storage là SQL Server). Cần xác nhận DLL nào được nạp trong process.

## Xác nhận 16:09 (Đăng chạy lệnh)
- **Đã xác minh:** cả 4 w3wp nạp `Hangfire.MemoryStorage` (IAM: PID sso_iam, sso_iam_root) / `Hangfire.MemoryStorage.Core` (Center); **không nạp Hangfire.SqlServer** → job Hangfire chỉ nằm trong RAM. Job retry mất khi app pool dừng/recycle.
- App pool sso_center, sso_center_root, sso_iam, sso_iam_root: startMode OnDemand, **idleTimeout 20 phút**, recycle định kỳ 29 giờ (mặc định) → khớp lần dừng 10:51:37.
- IAM: log Serilog `E:\SSO\Logs\IAM_logs\log*.txt` (rolling theo ngày); gửi mail qua `smtp.gmail.com:587` bằng `connect247@basebs.com`; `ConfigJobScheduling.Enable = false`; LDAP tắt; ES `http://192.168.182.61:9200` user elastic.
- `AuthenSigningKey` của IAM: khoá đang dùng có chứng chỉ x5c hiệu lực 2023-03-12 → 2024-03-12 (đã hết hạn); bên trên có một khoá cũ bị comment (chứng chỉ 2024-02-01 → 2034-03-01). Khi lên 3.2.2 (Center thay `idsrv3test.pfx`) phải cập nhật `AuthenSigningKey` cho khớp, không thì lỗi đăng nhập.
- `appsettings.Production.json` của IAM không phải JSON chuẩn (dấu phẩy thừa trong AllowedCorsOrigins, có comment `//`) — .NET đọc được, PowerShell ConvertFrom-Json thì không.

## Sự cố bảo mật phụ (16:09)
- Lệnh ConvertFrom-Json do Claude đưa ra bị lỗi, PowerShell in **toàn bộ** `E:\SSO\IAM\appsettings.Production.json` ra màn hình; Đăng dán vào chat Claude. Lộ: chuỗi đã mã hoá của Mongo/Redis/Gmail/ES/m2m client/LDAP, và **2 JWT token gọi API CRM (TokenCreate/TokenUpdate) ở dạng dùng được ngay**. Không ghi giá trị nào vào vault.
- Việc cần làm: thu hồi/tạo lại 2 token CRM; hỏi dev khoá giải mã có dùng chung các môi trường không — nếu có thì đổi luôn app password Gmail connect247, mật khẩu elastic, Redis, Mongo, secret m2m.client.

## Timeline job lỗi hôm nay (log IAM, Đăng chạy 16:18) — đã xác minh
| Job | Lần chạy lỗi (giờ VN) | Kết thúc |
|---|---|---|
| fc0e8059 | 09:55:08, 09:55:40, 09:56:10, 09:57:10, 09:58:55, 10:05:10 (attempt 1→6) | attempt 7 hẹn 10:17:44 không chạy → app pool đã dừng |
| de0fa013 | 10:28:04, 10:28:42, 10:29:42, 10:31:14, 10:34:12, 10:41:13 (attempt 1→6) | app pool dừng 10:51:37, job mất |
- 5 lần đầu của de0fa013 **trùng đúng giờ 5 mail trong ảnh khách** (10:28, 10:28, 10:29, 10:31, 10:34) → xác nhận cơ chế "gửi mail xong mới lỗi → retry gửi lại".
- Hôm nay 2 lần reset → khoảng 12 mail. Sau 10:41:13 không còn job lỗi → **hiện không còn spam, không cần recycle**.
- Lặp lại mỗi khi reset/tạo user gặp dữ liệu thiếu, cho tới khi sửa dữ liệu (Kiệt) và lên 3.2.2.

## ES SSO (đọc 2026-12-11 08:1x, user `elastic`, Chrome của Đăng, chỉ đọc)
- Chỉ có 2 index: `sso_portal_actionloges` (~4.1k doc, 1.8 MB — nhật ký thao tác) và `sso_portal_asyncuserlogmodel` (1 doc). Health yellow vì 1 node mà replica = 1 (bình thường với 1 node). **Log ứng dụng (Serilog) không đẩy vào ES** → nguồn chính vẫn là file `E:\SSO\Logs\IAM_logs`.
- Trường `createdDateT` lưu **giờ VN nhưng không kèm múi giờ** (ES hiểu là UTC) → khi lọc theo giờ VN thì ghi giờ VN, không thêm `+07:00`.
- Lỗi có sẵn, **không liên quan spam**: module 55 báo `Object reference not set to an instance of an object` khoảng mỗi 10 phút, có từ 2026-07-10, vẫn còn tới 2026-12-11 08:10. [SL] job định kỳ (cron 10 phút). Ghi làm baseline trước upgrade, báo Kiệt.
- 10/12 11:28 và 12:52: đăng nhập AICC bị `ABORT: unit not found for user.UnitId=` (UnitId rỗng) với userId=2 → còn user thiếu đơn vị sau vụ xoá dữ liệu 09/12; khớp loại lỗi null của job gửi mail.
- Action 61 / module 85 "Gửi mail thành công" ngày 10/12: 08:44, 09:25, 10:30, 11:33, 11:34.

## Nguyên nhân gốc (đọc code sso-service v3.2.2, 2026-12-11) — đã xác minh bằng code + stack trace
- Admin reset mật khẩu user → `AppUserService.ResetPassword` enqueue `SendMailResetPassword(..., email AdminUnit)` → **mail gửi về admin doanh nghiệp theo thiết kế**, mỗi dịch vụ của user một mail.
- Bản 3.2.0: dịch vụ không có `EmailTemplateSystemTypes` tương ứng → `emailType` null → NullReference ở truy vấn template (stack `AccountService.cs:2407`) **sau khi mail LCM đã gửi** → Hangfire retry → mail LCM lặp.
- 3.2.2 bỏ qua dịch vụ thiếu template (ghi action log) → hết lặp. Đã lên 3.2.2 ngày 11/12 (Đăng: "đã làm xong").
- Việc còn lại: seed template còn thiếu để dịch vụ đó có mail; dữ liệu user thiếu UnitId (Kiệt).

1. Ngay: nếu là MemoryStorage → **recycle app pool IAM** là xoá hết job đang retry (change, qua CR). Nếu là SQL Server → xoá job trong DB Hangfire (CR).
2. Ngắn hạn: dữ liệu đã sửa (Kiệt) → test reset 1 user, xem log không còn `Failed to process the job`.
3. Dứt điểm: upgrade SSO 3.2.0 → 3.2.2 (CR riêng).

## Đường vào / quyền còn thiếu
- Account SSH/RDP các máy trên, "cert" Quang nhắc, đường VPN vào 192.168.x của CMC: vault chưa có ([[Heineken]] §Cần xác minh). Credential x09 bị che.
- Root HNK đã chuyển cho anh Phong chưa (Khôi hỏi Quang) — chờ.
- Không dán mật khẩu vào group Webex; chuyển qua password manager.

## Việc còn mở
- [ ] Có đường vào + account
- [ ] Kiểm mục 2–6, chốt giả thuyết
- [ ] Nếu cần chặn tạm (tắt job/chặn SMTP) → CR, chờ DUYỆT
