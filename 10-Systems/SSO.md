---
type: system
status: unverified
updated: 2026-12-11
tags: [system, sso, identityserver, iis, mongodb, heineken]
aliases: [Base Sign-On, SSO Center, IAM, Base Web Portal]
---
# SSO (Base Sign-On / Base Web Portal)

Nguồn: source tag **v3.2.2** (GitLab `sso/*`, đọc 2026-12-10/11), log và cấu hình SSO [[Heineken]] (sự cố [[2026-12-10-hnk-sso-spam-email-reset-mat-khau]], CR [[2026-12-11-hnk-sso-3.2.2-upgrade]]). Phần logic sâu trong `sso-service` **mới đọc qua lịch sử commit và tên hàm**, chưa đọc thân hàm (xem "Còn mở").

## Nghiệp vụ
- Cổng đăng nhập một lần của BaseBS: một tài khoản vào được nhiều **dịch vụ (channel)**: IC, LCM, CRM v4 / Unify CRM v4.1 / uCRM v5, Connect247 Std, WFM, AICC, AIQC, UnifyChat. Có tích hợp Azure AD, Google, LDAP (HNK tắt LDAP).
- Quản lý: **doanh nghiệp (Unit = tenant)**, user, nhóm, vai trò theo dịch vụ, gói dịch vụ / license, template doanh nghiệp, cấu hình tích hợp, blacklist IP và subdomain, 2FA, template email/SMS, chiến dịch email, nhật ký truy cập và thao tác, báo cáo, đại lý CRM.
- **Hai chế độ chạy song song** (mỗi chế độ một bộ Center + IAM + FE):
  - **Root** (`IsRootMode=true`, site `*_root`, HNK: `heineken-admin.basebs.vn`): quản trị BaseBS.
  - **Tenant** (HNK: `heineken.basebs.vn`): người dùng doanh nghiệp.
  - Center chặn user root đăng nhập site tenant và ngược lại (`IsRootModeMismatch`).

## Thành phần
| Thành phần | Công nghệ | HNK (ecs-ssoapp01-51) |
|---|---|---|
| **Center** | ASP.NET Core 8 MVC + IdentityServer4 4.1.2: trang đăng nhập, phát token, quên mật khẩu, 2FA, đổi mật khẩu lần đầu, LoginAs | `E:\SSO\Center` :6701, `Center-Root` :6700; log `E:\SSO\Logs\SSO_Center_logs`, `SSO_Center_root_logs` |
| **IAM** | ASP.NET Core 8 Web API (~30 controller, ~200 endpoint), SignalR hub `/hubs`, Hangfire | `E:\SSO\IAM` :8701, `IAM-Root` :8700; log `E:\SSO\Logs\IAM_logs` |
| **FE** | React (CRA, react-scripts), basename `/sso-fe`, cấu hình chạy ở `env.json` | `E:\SSO\FE`, `FE-Root` |
| **sso-service** | Thư viện `BaseSignOn.CoreData/Libraries/Services` (~41k dòng ở Services), build thành `DLLService` chép vào IAM + Center | — |
| Dữ liệu | MongoDB DB `SSO_Center` (từ 3.0, trước là SQL Server); Redis (cache); Elasticsearch (index `sso_portal_actionloges`) | ecs-mongodb01-51, ecs-ssoelastic-61 |
| Mail | MailKit / System.Net.Mail → `smtp.gmail.com:587` | `connect247@basebs.com` |
| Job | Hangfire **MemoryStorage** (job trong RAM), không có dashboard | — |

## Luồng đăng nhập (Center `AccountController.Login` POST)
1. Tìm user theo username → nếu là user root mà site tenant (hoặc ngược lại) thì từ chối.
2. Kiểm khoá đăng nhập (`IsLockLogin` / `TimeUnlockLogin`, tự mở khi hết hạn) → `AccountService.Login`.
3. Kết quả: cần xác thực thêm (2FA/OTP → `VerifyLogin`) | lần đầu phải đổi mật khẩu (`ChangePassFirstLogin`) | sai → ghi action log.
4. Thành công: ghi action log + access log (qua SignalR), set cookie, kiểm thiết bị (nếu `CheckDevice.Enable`), **báo đăng nhập sang các hệ thống**: IC/LCM/CRM, WFM, Connect247 Std, AICC, AIQC, UnifyChat. Lỗi khi báo thì bỏ qua.
5. Chuyển hướng: user tenant về link dịch vụ mặc định; còn lại về `returnUrl`.

## Token
- Client trong Center: `sso_center` (authorization code + PKCE; access token 8 giờ), `sso_center2` (device flow), `interactive.public` (không secret), `get_token_sso` (password grant, token 120 giây, secret là chuỗi mẫu ghi cứng trong code).
- Ký token bằng `IdentityServer\idsrv3test.pfx` (đường dẫn và mật khẩu ghi cứng). IAM kiểm token bằng **khoá đầu tiên** của `AuthenSigningKey`; **không kiểm Issuer, Audience**; không kiểm hạn chứng chỉ trong x5c; ClockSkew = 0.
- HNK: kid `4920EDDE…RS256` (chứng chỉ 2023-03 → 2024-03, đã hết hạn nhưng vẫn chạy). pfx 3.2.2: `3BD79F5A…`, hạn 2034.

## Quên mật khẩu, reset, tạo user và gửi mail
- `Center /Account/SendMailForgotPassword`: **ẩn danh, tắt chống CSRF**; tạo chuỗi ngẫu nhiên 32 ký tự gắn vào link, gọi `AccountService.SendMailForgotPass`, hết hạn theo `ForgotPass_ExpirationMinutes`. `ChangePassForgot` đổi mật khẩu.
- Gửi mail chạy nền bằng `BackgroundJob.Enqueue`: AccountService (2 chỗ), AppUserService (7), UnitService (1), UserService (1), TwoFAConfigService (1). Hangfire mặc định **retry 10 lần**, nên job lỗi *sau khi đã gửi* sẽ gửi lại mail mỗi lần retry. Đây là cơ chế sự cố 10/12; job mất khi app pool dừng (idle 20 phút).
- Tham số job `SendMailResetPassword(user, pass, …)` có **mật khẩu mới dạng rõ**, nằm trong RAM của Hangfire.
- 3.2.2 (commit sso-service `5ef21593`, 21/07): thêm `ForgotPasswordSession`, sửa phần gửi mail của AccountService/UserService.

## Đồng bộ với dịch vụ khác
- Đăng nhập/đăng xuất: gọi API từng dịch vụ (xem bước 4 ở trên).
- Tạo/sửa user, đơn vị, gói: `UserChannelSync`, `CrmUserGroups`, `PackageServiceChannelService`, `UnitService`. 3.2.2: chỉ gửi sang dịch vụ có thay đổi; giữ Nhóm CRM v4; tạo tenant CRM chờ tới 4 phút rồi tự tìm theo email; AICC từ chối thì giữ thông tin cũ (một phần dời sang 3.2.3).

## FE: các màn hình
Dashboard · Doanh nghiệp (quản lý, quyền truy cập, template) · Gói (gói, gói theo doanh nghiệp) · Dịch vụ (quản lý, phân quyền doanh nghiệp, phân quyền user) · User (quản lý, user doanh nghiệp, hồ sơ/vai trò/nhóm theo dịch vụ) · Đại lý CRM · Nhật ký (truy cập, thao tác) · Báo cáo · Hệ thống (tài khoản admin, blacklist + ngoại lệ + subdomain, danh mục, config data, chiến dịch email, tích hợp, tích hợp mặc định, phân quyền, vai trò hệ thống, template email/SMS, 2FA).

## Mongo `SSO_Center` (các collection thấy trong log)
Users, Units, RoleUsers, Roles, Menus, Categories, Channels, ConfigData, EmailTemplates, EmailTemplateSystemTypes, EmailTemplateFields, AccessLog, BaseAppAccessLog (+ ForgotPasswordSession từ 3.2.2).

## Rủi ro và phát hiện (báo dev, chưa xử lý)
1. **Khoá mã hoá cấu hình ghi cứng trong source** (`BaseSignOn.Libraries/Ultis/EncryptHelper.SecurityKey`): mọi giá trị "đã mã hoá" trong appsettings (Mongo, Redis, Gmail, ES, m2m, LDAP) giải được bằng khoá trong repo. File appsettings IAM HNK bị lộ trong chat 10/12 → coi như **lộ mật khẩu thật, phải đổi hết**.
2. IAM `api/Test/DecryptTriple` và `EncryptTriple`: chỉ cần **đăng nhập bất kỳ** là giải/mã hoá được bằng khoá server.
3. Quên mật khẩu ẩn danh, chưa thấy giới hạn tần suất ở Center → có thể bị dùng để spam mail người dùng (cần đọc `SendMailForgotPass` để chắc).
4. [SL] Cùng một pfx mẫu (mật khẩu công khai) có thể được dùng ở nhiều khách; IAM không kiểm Issuer/Audience → token của một hệ SSO khác dùng chung khoá có thể được IAM HNK chấp nhận. Cần kiểm kid các môi trường khác.
5. Client `get_token_sso` (password grant, secret mẫu), `interactive.public` không secret, `AddTestUsers` vẫn bật.
6. IAM `Monitor/GetAll` không gắn `[Authorize]` (BaseController không có attribute chung).
7. Thư viện có lỗ hổng đã biết: MailKit 4.1.0, IdentityServer4 4.1.2 (hết hỗ trợ), KubernetesClient 14.0.9.
8. Thư mục `BaseSignOn.*` trong repo IAM là **bản cũ**, không khớp DLLService (thiếu `ForgotPasswordSession`) → đọc logic phải dùng repo `sso-service`.
9. Module 55 báo NullReference khoảng 10 phút một lần từ 07/2026 (ES), chưa rõ job nào.

## Còn mở
- Đọc thân hàm trong `sso-service` v3.2.2 (`AccountService`, `AppUserService`, `UserChannelSync`, `JobScheduling`): cơ chế chống gửi lặp mới, rate limit quên mật khẩu, thứ tự đồng bộ dịch vụ. Chờ Đăng tải `sso-service-v3.2.2.zip` (đọc qua API GitLab bị công cụ chặn).
