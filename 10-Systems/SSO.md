---
type: system
status: unverified
updated: 2026-12-11
tags: [system, sso, identityserver, iis, mongodb, heineken]
aliases: [Base Sign-On, SSO Center, IAM, Base Web Portal]
---
# SSO (Base Sign-On / Base Web Portal)

Nguồn: source tag **v3.2.2** (GitLab `sso/*`, đọc 2026-12-10/11), log và cấu hình SSO [[Heineken]] (sự cố [[2026-12-10-hnk-sso-spam-email-reset-mat-khau]], CR [[2026-12-11-hnk-sso-3.2.2-upgrade]]). Logic nghiệp vụ đọc từ `sso-service-v3.2.2.zip` (Đăng tải 2026-12-11, `D:\Base\KH\HNK`).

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

## Mật khẩu, khoá, 2FA (AccountService)
- Mật khẩu lưu **BCrypt**. Tài khoản cũ từ IC có `PasswordIC` dạng MD5: đăng nhập đúng thì tự chuyển sang BCrypt.
- Sai mật khẩu: tăng `CountLoginFailed`; vượt ngưỡng ConfigData (`MaxLoginFailed`, rỗng = 0) thì khoá tới `TimeUnlockLogin` (số phút cấu hình).
- 2FA qua **email**: mã 6 chữ số, hết hạn 5 phút, gửi bằng job `SendMailVerifyCode`; có chu kỳ yêu cầu lại (`LastTime2FA`).
- User đồng bộ từ Azure AD và đơn vị tạo mới được gán **mật khẩu mặc định ghi cứng trong code**.

## Quên mật khẩu, reset, tạo user và gửi mail
- **Quên mật khẩu (người dùng tự làm):** `Center /Account/SendMailForgotPassword` **ẩn danh, tắt chống CSRF** → `SendMailForgotPass(username=email)`: user tồn tại thì enqueue `JobSendMailForgotPass` (mail chứa link có chuỗi ngẫu nhiên 32 ký tự) và lưu/ghi đè `ForgotPasswordSession` (Data = chuỗi đó, `ExpireAt`). `ChangePassForgot` so chuỗi + hạn → đổi mật khẩu, xoá session. **Không có giới hạn số lần gửi**; câu trả lời khác nhau khi user có/không tồn tại (`SendMail_ForgotPass_Success` / `NotExist_ForgotPass_Success`) → có thể dò username.
- **Admin reset mật khẩu user** (`AppUserService.ResetPassword`): sinh mật khẩu ngẫu nhiên 10 ký tự + `$`, cập nhật cả `AppUsers` và `Users` (và LDAP nếu bật), rồi enqueue `SendMailResetPassword(user, passNew, unitCode, danh sách dịch vụ của user, email của AdminUnit)`. **Mail gửi về email admin doanh nghiệp, không gửi user** — đúng thiết kế; HNK: admin là tài khoản voconhoang… (sự cố 10/12).
- `SendMailResetPassword` lặp **từng dịch vụ** của user và gửi **một mail riêng cho mỗi dịch vụ** (tiêu đề "Reset mật khẩu tài khoản LCM", "...AICC"…), template theo mã `EmailCode_ResetPassword_<dịch vụ>`.
- **Nguyên nhân gốc sự cố 10/12 (đối chiếu code 3.2.2 với stack trace 3.2.0):** bản 3.2.0 không kiểm `emailType == null`. Dịch vụ nào chưa có template trong DB thì dòng `_emailTemplateRepository.FirstOrDefault(x => x.EmailTemplateTypeId == emailType.Id …)` ném NullReference **sau khi mail các dịch vụ trước trong vòng lặp đã gửi** → job lỗi → Hangfire retry → gửi lại mail LCM. Bản 3.2.2 ghi action log `isSuccess=false` rồi `continue`, nên không còn lặp. Dịch vụ thiếu template sẽ **không có mail** — cần seed template (script `sso_script_db/v3.2.1/script_email_template_*`; cần kiểm thêm template AICC).
- Tạo user (`AddUpdateAppUserAsync`) → `SendMailAccountUnit` (thông tin tài khoản + mật khẩu); tạo user ở app tổng đài (IC/C247) → `SendMailInfoJabber`; đăng ký đơn vị → `SendMailVerifyTenant_v2`; đổi mật khẩu của tôi / bật 2FA → `SendMailVerifyCode`.
- Gửi mail chạy nền bằng `BackgroundJob.Enqueue`: AccountService (2 chỗ), AppUserService (7), UnitService (1), UserService (1), TwoFAConfigService (1). Hangfire mặc định **retry 10 lần**, nên job lỗi *sau khi đã gửi* sẽ gửi lại mail mỗi lần retry. Đây là cơ chế sự cố 10/12; job mất khi app pool dừng (idle 20 phút).
- Tham số job `SendMailResetPassword(user, pass, …)` có **mật khẩu mới dạng rõ**, nằm trong RAM của Hangfire.
- 3.2.2 (commit sso-service `5ef21593`, 21/07): thêm `ForgotPasswordSession`, sửa phần gửi mail của AccountService/UserService.

## Đồng bộ với dịch vụ khác
- Đăng nhập/đăng xuất: gọi API từng dịch vụ (xem bước 4 ở trên).
- Tạo/sửa user, đơn vị, gói: `UserChannelSync`, `CrmUserGroups`, `PackageServiceChannelService`, `UnitService`. 3.2.2: chỉ gửi sang dịch vụ có thay đổi; giữ Nhóm CRM v4; tạo tenant CRM chờ tới 4 phút rồi tự tìm theo email; AICC từ chối thì giữ thông tin cũ (một phần dời sang 3.2.3).

## FE: các màn hình
Dashboard · Doanh nghiệp (quản lý, quyền truy cập, template) · Gói (gói, gói theo doanh nghiệp) · Dịch vụ (quản lý, phân quyền doanh nghiệp, phân quyền user) · User (quản lý, user doanh nghiệp, hồ sơ/vai trò/nhóm theo dịch vụ) · Đại lý CRM · Nhật ký (truy cập, thao tác) · Báo cáo · Hệ thống (tài khoản admin, blacklist + ngoại lệ + subdomain, danh mục, config data, chiến dịch email, tích hợp, tích hợp mặc định, phân quyền, vai trò hệ thống, template email/SMS, 2FA).

## Dữ liệu: MongoDB nhiều database (đọc `BaseSignOn.CoreData/Data`)
- **DB trung tâm** (`MongoDbSettings.DatabaseName`, HNK: `SSO_Center`): Users (tài khoản web portal), Units, UnitChannels, Channels, PackageServiceChannel, Roles, RoleUsers, Menus, Categories, ConfigData, ConfigDataIntegrateDefault, ConfigSystemRole, EmailTemplates / EmailTemplateSystemTypes / EmailTemplateFields, BlackList / ExceptionBlackList / BlackListSubdomain, TwoFAConfig, Device / UserDevice, TemplateClone, AccessLog, BaseAppAccessLog, UnitChannelPathAsync, VersioningDb, ForgotPasswordSession (3.2.2).
- **Mỗi doanh nghiệp một DB riêng, tên theo `UnitCode`** (`GetDatabase(unitCode)`): AppUsers, AppUserChannels, AppUserRoleChannel, AppRoles, AppProfile, AppUserGroup.
- → **Backup phải dump toàn bộ DB của instance**, không chỉ `SSO_Center` (CR 3.2.2 chỉ ghi dump `SSO_Center`: thiếu DB doanh nghiệp).
- Mỗi user tồn tại 2 nơi: `Users` (DB trung tâm, đăng nhập) và `AppUsers` (DB doanh nghiệp, thông tin theo dịch vụ), nối bằng `UniqueId`.

## Rủi ro và phát hiện (báo dev, chưa xử lý)
1. **Khoá mã hoá cấu hình ghi cứng trong source** (`BaseSignOn.Libraries/Ultis/EncryptHelper.SecurityKey`): mọi giá trị "đã mã hoá" trong appsettings (Mongo, Redis, Gmail, ES, m2m, LDAP) giải được bằng khoá trong repo. File appsettings IAM HNK bị lộ trong chat 10/12 → coi như **lộ mật khẩu thật, phải đổi hết**.
2. IAM `api/Test/DecryptTriple` và `EncryptTriple`: chỉ cần **đăng nhập bất kỳ** là giải/mã hoá được bằng khoá server.
3. Quên mật khẩu ẩn danh, **đã xác nhận không giới hạn tần suất** (`SendMailForgotPass`) và trả lời khác nhau khi user có/không tồn tại → spam mail người dùng, dò username.
4. [SL] Cùng một pfx mẫu (mật khẩu công khai) có thể được dùng ở nhiều khách; IAM không kiểm Issuer/Audience → token của một hệ SSO khác dùng chung khoá có thể được IAM HNK chấp nhận. Cần kiểm kid các môi trường khác.
5. Client `get_token_sso` (password grant, secret mẫu), `interactive.public` không secret, `AddTestUsers` vẫn bật.
6. IAM `Monitor/GetAll` không gắn `[Authorize]` (BaseController không có attribute chung).
7. Thư viện có lỗ hổng đã biết: MailKit 4.1.0, IdentityServer4 4.1.2 (hết hỗ trợ), KubernetesClient 14.0.9.
8. Mật khẩu mới (reset, tạo user) gửi **dạng rõ qua email** cho admin doanh nghiệp và nằm trong tham số job Hangfire; mật khẩu mặc định ghi cứng cho user Azure AD / đơn vị mới.
9. Thư mục `BaseSignOn.*` trong repo IAM là **bản cũ**, không khớp DLLService (thiếu `ForgotPasswordSession`) → đọc logic phải dùng repo `sso-service`.
10. Module 55 báo NullReference khoảng 10 phút một lần từ 07/2026 (ES), chưa rõ job nào.

## Còn mở
- Đọc chi tiết `UnitService` (11k dòng: đăng ký đơn vị, gói, tạo tenant từng dịch vụ) và luồng đồng bộ AICC (`docs/AICC-Integration-Plan.md` trong sso-service).
- Kiểm DB HNK: dịch vụ nào của user thiếu template `EmailCode_ResetPassword_*`; module 55 là job gì.
