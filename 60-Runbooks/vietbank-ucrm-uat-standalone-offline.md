---
type: runbook
status: draft
updated: 2026-12-06
tags: [runbook, ucrm, ucrm-v5, dwh, vietbank, uat, offline, rhel9, postgresql, nginx, app-ops, db-keeper, net-warden]
---
# VietBank uCRM v5 + DWH: cài UAT standalone, không Internet, gõ tay

> **Bản để chạy onsite (uCRM) là [[vietbank-ucrm-5.1.0-uat-onsite-offline]]** (06/12/2026, đã sửa theo diễn tập LAB, R1–R9). File này giữ làm tài liệu tham chiếu lý do chi tiết và phần DWH; một số khẳng định ở đây đã được LAB sửa (vd khóa DataProtection không nằm trong `U01_KhoaBaoVe`, R5).

Phương án tổng: [[2026-12-02-vietbank-ucrm-phuong-an-onsite-offline]] · Review tài liệu Kha: [[2026-12-02-vietbank-ucrm-review-tai-lieu-kha]] · Tải bản build: [[gitlab-tai-ban-build-gui-quet-bao-mat]] · Khách hàng: [[VietBank]] · Câu hỏi: [[open-questions]]

> **Bản nháp, chưa diễn tập.**
> - Chưa chạy lệnh nào trên máy VietBank.
> - Trước khi onsite, phải chạy thật toàn bộ runbook trên VM LAB RHEL 9.8 minimal, không Internet, SELinux enforcing (cổng G2 của phương án).
> - Trên máy VietBank chỉ làm khi CR `50-Changes/<ngày>-vietbank-ucrm-uat-build.md` đã được Đăng gõ "DUYỆT" và VietBank phê duyệt.
>
> **Ký hiệu:**
> - **[TL]** tài liệu ghi.
> - **[SL]** suy luận.
> - **[dll]** suy ra từ chuỗi ký tự trong file dll của bản build. Phải hỏi lại anh QuangBA.
> - **[KTC]** kiến thức chung, phải kiểm ở diễn tập.
> - **[build]** đọc thẳng từ file trong bản build Đăng gửi ngày 03/12 (đọc zip trong bộ nhớ, không giải nén, không chạy). Từ 04/12 gồm cả nội dung SQL của migration nhúng trong `Host.dll` (tách manifest resource trong bộ nhớ).
> - **[repo DB]** đọc thẳng từ zip repo DB uCRM nhánh `v5.1.0` (commit `3655b7ae`) Đăng tải ngày 04/12: README, script khởi tạo, file SQL kiểm. Đọc trong bộ nhớ, không giải nén, không chạy.

## 0. Phạm vi và quyết định áp dụng

**Máy UAT** (sheet "Vietbank-System infor - Sizing Firewall UCRM V5", tab StandAlone, đọc 03/12) [TL]:

| VM | Thành phần | vCPU / RAM / Disk | OS |
|---|---|---|---|
| App01 | Nginx (TLS 443), FE uCRM, BE uCRM, Redis, DWH FE + BE | 4 / 8 GB / 80 GB | Redhat 9.8 |
| DB01 | PostgreSQL 17.10: DB uCRM + `dwh_db` | 4 / 8 GB / 100 GB | Redhat 9.8 |

**Quyết định runbook đang áp dụng** (Đăng chốt lại):

| # | Quyết định | Lý do |
|---|---|---|
| Q1 | App kết nối thẳng PostgreSQL 5432, **không** cài PgBouncer ở UAT | Sheet firewall chỉ có App → DB 5432. Bớt một thành phần phải gõ tay. PROD tính lại |
| Q2 | **Không** cài NiFi và Java | Anh Phong chọn DWH để kéo dữ liệu (02/12). Sheet vẫn ghi NiFi trên App và rule NiFi → MongoDB v3; đổi nguồn của rule đó sang App01 (DWH) |
| Q3 | Không cài keepalived, HAProxy, Patroni, etcd, NFS | UAT standalone. File upload của uCRM để trên disk local `/u01/ucrm/storage` (`FileManagement:StoragePath`). uCRM tự `pg_dump` tenant vào `storage/backup` khi dùng tính năng sao lưu ở crm-root [build] |
| Q4 | FE uCRM, FE DWH và BE đều publish **theo path trên một domain, cổng 443** | Bản build đã cố định path: uCRM `/ucrm-tenant/`, `/ucrm-root/`, `/ucrm-be/`; DWH `/dwh_tenant/`, `/dwh_be/` [build]. Chỉ cần một chứng chỉ và một rule 443 |
| Q5 | Gói bên thứ ba cài bằng **file RPM local** qua `dnf`; dependency lấy từ repo OS của VietBank | Không phải dựng `createrepo` và module metadata, nên ít lệnh hơn |
| Q6 | Backup UAT: `pg_dump` hằng đêm ra disk local, giữ 7 ngày; không cài pgBackRest | Môi trường UAT. Bản backup nằm cùng disk, nên nhờ VietBank chép ra chỗ khác nếu có |
| Q7 | Secret do Đăng sinh trong password manager rồi gõ vào prompt ẩn (`read -rs`, `\password`). Khóa chỉ dùng trên App01 thì sinh ngay trên máy bằng `openssl rand`, ghi thẳng vào file 600, không hiện ra màn hình | Không để secret trong history, tài liệu hay vault |
| Q8 | Kết nối App → DB mã hóa TLS (`hostssl`, `SSL Mode=Require`) | Môi trường ngân hàng. Nếu Đăng chấp nhận để dạng rõ ở UAT thì bỏ bước 6.4 |
| Q9 | uCRM dùng **một** role DB `ucrm` (chủ DB, có `CREATEDB`) cho cả BE lẫn migration; chưa tách role chạy `ucrm_app` | `appsettings` mặc định dùng `ucrm`. BE tự tạo DB cho từng tenant nên role phải có `CREATEDB` [dll]. Script có sẵn chỗ cấp quyền cho `ucrm_app` nhưng chỉ chạy khi role đó tồn tại [build]. PROD tính lại (#127) |
| Q10 | Migration uCRM tự áp khi BE khởi động (`Migrations__Enabled=true`) | Migration Root V001–V031 và Tenant V001–V358 nằm sẵn trong `Host.dll` [build]. UAT chỉ một node nên không tranh nhau áp. `FailFast=true`: migration lỗi thì BE dừng, dễ thấy. PROD HA tính lại |
| Q11 | **Không** cài Chromium | Thiếu Chromium thì uCRM xuất PDF thành HTML, BE vẫn chạy [dll]. Chromium chỉ có ở EPEL, không phải repo Red Hat. VietBank cần PDF thì thêm bằng CR riêng (#127) |
| Q12 | Cài uCRM **5.1.0** (BE `si_ai_ucrm_be-v5.1.0`, FE `1822c0e9`), không lên 5.1.2. Script DB chỉ lấy phần cho 5.1.0 | Bản đã gửi VietBank quét ngày 20/11 (#82). Đăng chốt 04/12 |

**Chưa rõ, đang chặn một phần runbook:**
- **Domain UAT (#108).** Sheet vẫn ghi mẫu "crm.vietbank.com". Tuy vậy, cả hai bản build FE đều đã cố định `callcenter-uat.vietbank.com.vn` (FE uCRM build 20/11, FE DWH build 03/12) [build]. Runbook dùng domain này. Cần anh Phong xác nhận và IT VietBank cấp chứng chỉ.
- **Script khởi tạo DB gốc uCRM (#126): đã có, chờ diễn tập LAB.** Ngày 04/12 Đăng tải zip repo DB nhánh `v5.1.0` (commit `3655b7ae`, file ngày 18/11) vào `90-Raw/` [repo DB]:
  - `ucrm_root_V031.sql` dựng DB gốc ở mức V031: ghi sẵn 31 migration root vào sổ, có proc phân quyền bản thật, gieo tài khoản root `admin@ucrm.local`. Chạy **trước** lần start đầu của BE (6.7 bước 2), nên lo ngại về thứ tự `EnsureSchema` và `V005` không còn.
  - Checksum trong script và trong 2 file kiểm của `Script Update DB/` khớp từng migration nhúng trong `Host.dll` của BE 5.1.0: root 31/31, tenant 340/340 [build, repo DB]. Đúng bản đi với BE đang cài (Q12).
  - Mật khẩu mặc định của `admin@ucrm.local` ghi công khai trong README và đầu file script: đổi ngay ở lần đăng nhập đầu (7.11, mục 8).
  - Script đòi DB `ucrm` tạo từ `template0`, không phải `template1` (6.7 bước 1).
- **uCRM 5.1.0 (#127):**
  - Có bật công tắc `ShardsNode:MaHoaMatKhau` (mã hóa mật khẩu shard) cho UAT không.
  - `ConfigPackage:SigningKey` có phải trùng LAB không.
  - Định dạng `AuditLog:TrustedProxies`.
  - AdminApi dùng vào việc gì.
- DWH (#112): cổng ở LAB, cấu hình Nginx LAB cho `/dwh_be`, cách tạo admin đầu tiên ở production, định dạng khóa `Security:Keys`, bước `migrate`, quyền vào Hangfire dashboard.
- Ảnh Đăng gửi 03/12 là tab **StandAlone**, trong đó PROD cũng standalone (Proxy, App, DB). Phương án hiện ghi PROD HA. PROD đã đổi sang standalone chưa? (#114)

### 0.1 Bộ file Đăng gửi (đọc ngày 03/12 và 04/12)
Tất cả đều là **bản build**, không phải source code. Để cài đặt thì bản build là đủ. Script khởi tạo DB gốc uCRM lấy từ repo DB nhánh `v5.1.0` (dòng cuối bảng, #126).

| File (`90-Raw/`) | sha256 (16 ký tự đầu) | Nội dung [build] | Dùng được? |
|---|---|---|---|
| `si_ai_ucrm_be-v5.1.0.zip` | `7e7a080751af01ab` | BE uCRM, 670 file, 224 MB. File chạy `Host` kèm runtime **.NET 10.0.15** (self-contained). Có `Scripts/DefaultTemplate.sql` và migration nhúng trong `Host.dll` | Có. Kèm `appsettings.Development.json` và `.pdb` (#111) |
| `si_ai_ucrm_fe-1822c0e9.zip` | `c25246291d782eaf` | `dist` của crm-app (tenant) và crm-root, build 20/11 08:26, `API_URL=https://callcenter-uat.vietbank.com.vn/ucrm-be` | Có, nếu domain UAT đúng như vậy. Không có file cấu hình runtime: đổi domain (PROD) phải build lại |
| `basebs-db-ai-unify-crm-develop.zip` | `4fd99158ecaa5dfa` | Nhánh develop: README mặc định của GitLab; `Script Khởi Tạo DB/` và `Script Update DB/` rỗng | **Không**. Thay bằng zip nhánh `v5.1.0` (dòng cuối) |
| `si_dwh_fe-57eb3005.zip` | `da77c984dee43605` | `dist` FE DWH, build 03/12 08:16. Có `config.js` để đổi địa chỉ API lúc chạy; mặc định `https://callcenter-uat.vietbank.com.vn/dwh_be` | Có. #109 coi như xong |
| `si_dwh_be-v1.0.7.zip` | `0db078d86df05b5c` | Trùng bản đã đọc trong `90-Raw/dwh-1.0.7/` | Vẫn là bản chưa build lại (#111) |
| `basebs-db-dwh-v1.0.7 (1).zip`, `(2).zip` | `63b7774ded0d65ca` | Trùng bản đã đọc | Bỏ 2 bản trùng |
| `si_dwh_fe-main.zip` | `e9fa43da8ea602b9` | Bản cũ, env LAB | Không dùng |
| `basebs-db-ai-unify-crm-v5.1.0 (2).zip` (Đăng tải 04/12) | `f41a61f0649041e0` | Nhánh `v5.1.0`, commit `3655b7ae` (ghi trong zip), file ngày 18/11. `Script Khởi Tạo DB/`: README, `ucrm_root_V031.sql`. `Script Update DB/`: README, `cap-nhat.sh`, 2 file SQL chỉ kiểm sổ migration (root, tenant) [repo DB] | **Có** (6.7 bước 2). Checksum khớp BE 5.1.0: root 31/31, tenant 340/340. Không dùng `cap-nhat.sh` |

## 1. Quy ước khi gõ tay

1. Đăng nhập xong thì `sudo -i` để làm bằng root cho cả phiên, rồi `source /root/uat.env`. Nếu chỉ dùng `sudo` cho từng lệnh thì biến (`$DB01_IP`…) và alias `dnfo` không đi theo.
2. Trước lệnh cài đầu tiên của mỗi phiên, chạy `echo "$OSREPO"`. Phải ra tên repo; nếu rỗng thì chưa `source`.
3. **Không gõ secret lên dòng lệnh.**
   - Dùng `read -rs BIEN`: gõ hoặc dán rồi Enter. Chữ không hiện ra và không vào history. Dùng xong thì `unset BIEN`.
   - Khối lệnh ghi secret chạy trong `( umask 077; … )`, để umask chặt không ảnh hưởng các lệnh sau.
4. Sửa file bằng `vi`: `i` để gõ, `Esc` rồi `:wq` để lưu. Gõ sai thì `Esc` rồi `:q!` để thoát không lưu.
5. Bước nào cũng có dòng **Kiểm**.
   - Kết quả không đúng thì dừng, không chạy bước sau.
   - Một bước chỉ thử lại tối đa 2 lần, và chỉ sau khi đã sửa nguyên nhân.
6. Nên xin VietBank cho mang vào thư mục `templates/`: unit systemd, cấu hình Nginx, env mẫu không có secret. Đây là file text nên quét rất nhanh, và giảm khoảng 80% số dòng phải gõ. Nếu không được phép thì gõ theo các khối trong runbook này.
7. `<...>` là giá trị phải thay. Không gõ dấu `<>`.

## 2. Danh sách tải trước

### 2.1 Gói OS: lấy từ repo RHEL của VietBank (Satellite, repo nội bộ hoặc ISO)
Không mang gói OS từ ngoài vào. Nếu VM không có repo nào thì nhờ IT VietBank gắn ISO **RHEL 9.8 DVD** vào ổ CD của VM (bước 4.2).

| Máy | Gói |
|---|---|
| Cả hai | `unzip tar chrony bind-utils nmap-ncat lsof sysstat jq vim-enhanced tmux policycoreutils-python-utils glibc-langpack-en` |
| App01 | `libicu krb5-libs openssl-libs zlib libstdc++`: dependency của .NET. Cả runtime .NET 10 đi kèm BE uCRM lẫn runtime .NET 8 của DWH đều cần |
| DB01 | Dependency của PGDG (`libicu lz4-libs libzstd libxslt` …). `dnf` tự lấy từ repo OS khi cài file RPM |

### 2.2 Gói bên thứ ba và bản build

Cột "Ai mang":
- **B**: BaseBS đóng gói. Phải qua quét của VietBank.
- **V**: IT VietBank tự tải từ nguồn chính thức, khi VietBank không cho mang bộ cài của BaseBS vào.

| # | Thành phần | File | Version | Nguồn chính thức | Máy | Ai mang |
|---|---|---|---|---|---|---|
| 1 | PostgreSQL | `postgresql17-libs`, `postgresql17`, `postgresql17-server`, `postgresql17-contrib` (4 file `.rpm`, `x86_64`, `rhel9`) | 17.10 (folder Kha: `17.10-2PGDG`, rhel9.8) | download.postgresql.org → `pub/repos/yum/17/redhat/rhel-9-x86_64/`. Key: `pub/repos/yum/keys/PGDG-RPM-GPG-KEY-RHEL` | DB01 cài cả 4. App01 chỉ cài `postgresql17-libs` và `postgresql17` (7.2) | B hoặc V |
| 2 | Nginx | `nginx-1.30.5-1.el9.ngx.x86_64.rpm` | 1.30.5 (folder Kha) | nginx.org → `packages/rhel/9/x86_64/RPMS/`. Key: `nginx.org/keys/nginx_signing.key` | App01 | B hoặc V |
| 2b | Nginx (thay cho #2) | Module `nginx:1.24` hoặc `nginx:1.26` của RHEL AppStream | theo repo RHEL | Repo của VietBank | App01 | V |
| 3 | Redis (ưu tiên) | Module `redis:7` của RHEL AppStream [KTC: có từ RHEL 9.4] | 7.2.x của Red Hat | Repo của VietBank | App01 | V |
| 3b | Redis (thay cho #3) | `redis-7.2.16-1.el9.remi.x86_64.rpm` (folder Kha) | 7.2.16 | rpms.remirepo.net → `enterprise/9/modular/x86_64/` | App01 | B |
| 4 | ASP.NET Core runtime (**chỉ cho BE DWH**) | `aspnetcore-runtime-8.0.34-linux-x64.tar.gz` (gồm cả NETCore.App) | 8.0.34 (bản yêu cầu sau quét) | dotnet.microsoft.com → .NET 8.0 → "ASP.NET Core Runtime 8.0.34", Linux x64 Binaries. Microsoft công bố kèm SHA512 | App01 | B hoặc V |
| 4b | .NET (thay cho #4) | RPM `aspnetcore-runtime-8.0` của RHEL AppStream | phải ≥ 8.0.34 | Repo của VietBank | App01 | V |
| 5 | BE uCRM | `si_ai_ucrm_be-v5.1.0.zip` (đã có, xem 0.1). Self-contained, mang theo runtime .NET 10.0.15 | 5.1.0 (bản gửi quét 20/11, #82) | GitLab SI | App01 | B |
| 6 | FE uCRM root + tenant | `si_ai_ucrm_fe-1822c0e9.zip` (đã có): `apps/crm-app/dist` và `apps/crm-root/dist`, build với domain UAT VietBank | build 20/11 | Pipeline GitLab | App01 | B |
| 7 | Script DB gốc uCRM | `ucrm_root_V031.sql`, và 2 file chỉ kiểm `nang_cap_root_v5.0.9_len_v5.1.0.sql`, `nang_cap_tenant_v5.0.9_len_v5.1.0.sql`. Đã có trong `90-Raw/` (0.1). Phần tenant thì BE tự làm (`Scripts/DefaultTemplate.sql`, migration) | 5.1.0: nhánh `v5.1.0`, commit `3655b7ae`. Khớp BE 5.1.0 (Q12) | GitLab `ai-unify-crm/basebs-db-ai-unify-crm`, thư mục `Script Khởi Tạo DB/` và `Script Update DB/` | DB01 | B |
| 8 | BE DWH | `si_dwh_be-v1.0.7.zip` (BE .NET 8, `CrmSystem.Api.dll`), **bản build lại theo #111** | 1.0.7 | GitLab SI | App01 | B |
| 9 | FE DWH | `si_dwh_fe-57eb3005.zip` (đã có): `dist` kèm `config.js`, mặc định gọi `https://callcenter-uat.vietbank.com.vn/dwh_be` | build 03/12 | Pipeline `si/dwh/si_dwh_fe` | App01 | B |
| 10 | Script DB DWH | `V1.0.2_khoi_tao_dwh_db.sql` (trong `basebs-db-dwh-v1.0.7.zip`; README ghi DB 1.0.7 giống hệt 1.0.2) | 1.0.7 | GitLab `dwh/basebs-db-dwh` | DB01 | B |
| 11 | Chứng chỉ TLS domain UAT | `uat.crt` (kèm chain). Private key **sinh trên App01** (bước 7.9), không mang từ ngoài vào | — | IT VietBank ký CSR | App01 | V |
| 12 | Chromium (tùy chọn, Q11) | `chromium` của EPEL 9 kèm dependency | — | EPEL | App01 | V |

**Lưu ý khi chọn nguồn:**
- **.NET:**
  - BE uCRM 5.1.0 là bản self-contained: `Host.runtimeconfig.json` ghi `includedFrameworks` .NET **10.0.15**, CHANGELOG 5.1.0 ghi "Nâng cấp lên .Net 10 từ .Net8" [build]. BE uCRM không dùng runtime cài trên máy. Muốn vá runtime của uCRM thì phải có bản build BE mới.
  - Chỉ BE DWH (`net8.0`) cần runtime 8.0.34 cài riêng. File `CrmSystem.Api.runtimeconfig.json` ghi `Microsoft.AspNetCore.App 8.0.0`.
  - .NET 8 hết hỗ trợ từ 10/11/2026 [KTC], nên R-041 giờ chỉ còn ở DWH.
- **Redis:** gói của remi là gói modular. `dnf` có thể từ chối cài, kể cả từ file local, với lỗi "No available modular metadata" [KTC]. Vì vậy ưu tiên module `redis:7` trong repo RHEL của VietBank. Bản cuối cùng phải là bản đã qua quét.
- **Không cài:** NiFi, Java, keepalived, HAProxy, Patroni, etcd, PgBouncer, pgBackRest, NFS (Q1–Q3, Q6).

### 2.3 Đóng gói trên VM LAB (phần B)
Làm trên VM LAB RHEL 9.8 (máy staging), không làm trên máy VietBank.
1. Đổi mọi tên file và thư mục sang **ASCII, không có dấu cách**. Ví dụ `Script Khởi Tạo DB/` đổi thành `dwh/db/init/`. Gõ tiếng Việt có dấu trên console Linux rất dễ sai.
2. **BE DWH (#111).** Bản `si_dwh_be-v1.0.7.zip` hiện có các vấn đề sau:
   - Kèm `appsettings.Development.json`, trong đó có mật khẩu DB và khóa mã hóa dạng plaintext của môi trường dev.
   - Trong `appsettings.json`, `JwtSettings.Secret` và `EmailSettings.SmtpPassword` đang có giá trị.
   - Kèm các file `.pdb`.

   Nhờ anh QuangBA build lại bản không còn những thứ trên, rồi **gửi quét bản đó**. Không tự xóa file trong bản đã quét, vì như vậy bản deploy sẽ khác bản đã quét.

   **BE uCRM 5.1.0** cũng có vấn đề tương tự, nhưng nhẹ hơn [build]:
   - Kèm `appsettings.Development.json`: connection string dev có mật khẩu.
   - Kèm 74 file `.pdb`.
   - `appsettings.json` có giá trị mẫu cho `ServiceKey.ApiSecretKey`, `TokenSecretKey`, `RefreshTokenKey`, và mật khẩu trong `Postgres.DefaultConnection`.

   Bản này đã gửi VietBank quét ngày 20/11 (#82), nên deploy nguyên bản:
   - Chạy với `ASPNETCORE_ENVIRONMENT=Production` thì file Development không được nạp [dll].
   - Các giá trị mẫu được xóa khỏi `appsettings.json` và thay bằng env (7.6).
   - Báo anh QuangBA loại các file này ở bản build sau (#111).
3. Cấu trúc:
   ```
   bundle/
   ├── MANIFEST.sha256
   ├── keys/      PGDG-RPM-GPG-KEY-RHEL, nginx_signing.key
   ├── rpms/pgdg/ rpms/nginx/ (rpms/redis/ nếu dùng remi)
   ├── runtime/   aspnetcore-runtime-8.0.34-linux-x64.tar.gz (chỉ cho DWH)
   ├── ucrm/be/   si_ai_ucrm_be-v5.1.0.zip
   ├── ucrm/fe/   si_ai_ucrm_fe-1822c0e9.zip
   ├── ucrm/db/init/  ucrm_root_V031.sql, README-khoi-tao.md
   ├── ucrm/db/check/ nang_cap_root_v5.0.9_len_v5.1.0.sql, nang_cap_tenant_v5.0.9_len_v5.1.0.sql
   ├── dwh/be/ dwh/fe/ dwh/db/init/
   └── templates/ (nếu VietBank cho phép)
   ```
   Không mang `cap-nhat.sh` của repo DB uCRM: bản cài mới không cần, và 2 file kiểm chạy thẳng bằng `psql` (6.7).

   Chép 3 file SQL của repo DB bằng `unzip` hoặc `cp`, không mở bằng editor: file kiểm root có một byte UTF-8 lỗi trong comment, editor có thể tự "sửa" làm đổi checksum. Rồi so với bản đã đọc và so checksum với BE ngày 04/12 (dán nguyên khối):
   ```
   cd bundle/ucrm/db && sha256sum -c - <<'SUM'
   2c012fa045832107b7d83cd5212bc7c3a9bb8b96fb5f3f229fc3084124c9049a  init/ucrm_root_V031.sql
   c3c3157a428e75bc26005baaf4710e57816edc5c566a8c28c9f0296d77536c57  check/nang_cap_root_v5.0.9_len_v5.1.0.sql
   e5423dfd98f380c7c39a9771d41eb84ee38fad626da49ce2dc6cadbb13464500  check/nang_cap_tenant_v5.0.9_len_v5.1.0.sql
   SUM
   cd -
   ```
   **Kiểm:** ra 3 dòng `OK`.
4. Tạo manifest trên LAB. Làm trên Linux để tránh lỗi xuống dòng CRLF:
   ```
   cd bundle && find . -type f ! -name MANIFEST.sha256 -print0 | sort -z | xargs -0 sha256sum > MANIFEST.sha256
   ```
5. Kiểm chữ ký RPM trên một máy sạch, chỉ import các key có trong `keys/`:
   ```
   rpm --import keys/*
   rpm -K rpms/*/*.rpm | grep -v 'digests signatures OK'
   ```
   **Kiểm:** lệnh thứ hai không in ra gì.

## 3. Đưa file vào VM

Có 3 cách:
- **Cách 1:** SFTP hoặc WinSCP qua jump host của VietBank vào `/tmp/bundle`, sau đó `mv /tmp/bundle /opt/bundle`.
- **Cách 2:** IT VietBank chép media (USB hoặc ổ cứng đã quét malware) vào `/opt/bundle`.
- **Cách 3** (phần V): IT VietBank tải từ nguồn chính thức ở bảng 2.2 vào cùng cấu trúc thư mục. Kiểm RPM bằng `rpm -K`, tarball .NET bằng `sha512sum` so với giá trị Microsoft công bố. Bản build của BaseBS luôn đi theo cách 1 hoặc 2.

Trên **cả hai** VM, chuyển quyền về root trước khi kiểm (để user SFTP không sửa được file sau khi đã kiểm):
```
chown -R root:root /opt/bundle
chmod -R go-w /opt/bundle
restorecon -R /opt/bundle
cd /opt/bundle
sha256sum -c --quiet MANIFEST.sha256
rpm --import keys/*
rpm -K rpms/*/*.rpm | grep -v 'digests signatures OK'
cd /root
```
**Kiểm:** hai lệnh `sha256sum` và `rpm -K` không in ra dòng nào. Có dòng `FAILED` thì dừng và chép lại file đó.

`dnf` mặc định không kiểm chữ ký khi cài từ file RPM local (`localpkg_gpgcheck=False`) [KTC], nên bắt buộc phải có bước `rpm -K` này.

## 4. Chuẩn bị chung (App01 và DB01)

### 4.1 Khảo sát read-only
Ghi kết quả vào bảng "Hiện trạng" của CR.
```
cat /etc/redhat-release; uname -r
nproc; free -g; df -hT; lsblk; df -h /var/lib
findmnt /u01; findmnt /tmp
hostname -f; ip -br a; ip r
getenforce; systemctl is-active fapolicyd firewalld chronyd
firewall-cmd --get-active-zones
update-crypto-policies --show
cat /etc/resolv.conf; chronyc sources
dnf repolist
journalctl -p err -b --no-pager | tail -20
```
**Kiểm và cách xử lý:**
- **OS:** phải là RHEL 9.8. Khác minor thì dừng và báo, vì gói PGDG và nginx đã chọn theo 9.8.
- **`/u01`** (nếu có): không được mount `noexec`.
- **SELinux và fapolicyd:** ghi lại `getenforce` và trạng thái fapolicyd. Đang enforcing thì giữ nguyên, không tắt.
- **firewalld:** nếu `inactive` thì dừng và hỏi VietBank (có thể họ chỉ dùng firewall mạng). Không tự bật firewalld. Ghi lại zone đang gắn với NIC; các lệnh ở 5.2 dùng đúng zone này.
- **Crypto policy:** nếu ra `FUTURE` thì ở bước 7.9 dùng `rsa:3072` thay cho `rsa:2048`.

### 4.2 Repo OS
**Có repo** (Satellite hoặc repo nội bộ): ghi lại tên các repo BaseOS và AppStream trong `dnf repolist`.

**Không có repo:** nhờ IT gắn ISO RHEL 9.8 vào VM, rồi:
```
mkdir -p /mnt/iso
mount -o ro /dev/sr0 /mnt/iso
vi /etc/yum.repos.d/iso.repo
```
Nội dung:
```
[iso-baseos]
name=RHEL 9.8 BaseOS (ISO)
baseurl=file:///mnt/iso/BaseOS
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-redhat-release
enabled=0

[iso-appstream]
name=RHEL 9.8 AppStream (ISO)
baseurl=file:///mnt/iso/AppStream
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-redhat-release
enabled=0
```

### 4.3 File biến
```
vi /root/uat.env
```
```
APP01_IP=<IP App01>
DB01_IP=<IP DB01>
ADMIN_NET=<subnet quản trị, vd 10.x.x.0/24>
UAT_DOMAIN=<domain UAT; bản build FE đang dùng callcenter-uat.vietbank.com.vn>
FWZONE=<zone của NIC, lấy ở 4.1>
OSREPO=<tên repo BaseOS>,<tên repo AppStream>
alias dnfo='dnf --disablerepo="*" --enablerepo=$OSREPO'
```
- Không có repo thì dòng `OSREPO` là `OSREPO=iso-baseos,iso-appstream`.
- Alias nằm trong file này, nên mỗi lần `source` là có lại.
```
chmod 600 /root/uat.env
source /root/uat.env
echo "$OSREPO"
dnfo makecache
```
**Kiểm:** `echo` ra tên repo; `makecache` không lỗi.

Mọi lệnh cài trong runbook đều dùng `dnfo`. VM ngân hàng thường có sẵn repo không truy cập được, mà EL9 mặc định `skip_if_unavailable=False`, nên `dnf` thường sẽ lỗi [KTC].

> **Dừng lại** nếu bảng transaction của `dnfo` có mục `Upgrading:` hoặc `Downgrading:` gói OS: trả lời `N` và báo.
>
> Sau **mỗi** lần `dnfo install`, ghi ID transaction (`dnf history list | head -2`) vào CR để rollback.

### 4.4 Baseline OS
Trước khi sửa, lưu lại để rollback:
```
tar --selinux --xattrs --acls -czpf /root/etc-pre-ucrm.tgz /etc
chmod 600 /root/etc-pre-ucrm.tgz
dnf history list | head -3
```
- Ghi ID transaction mới nhất vào CR. Đây là mốc **trước khi cài**.
- File tar có chứa `/etc/shadow` và SSH host key, nên phải để quyền 600.

Sau đó:
```
dnfo install unzip tar chrony bind-utils nmap-ncat lsof sysstat jq vim-enhanced tmux policycoreutils-python-utils glibc-langpack-en
timedatectl set-timezone Asia/Ho_Chi_Minh
vi /etc/chrony.conf
```
Thay các dòng `pool`/`server` bằng `server <NTP VietBank> iburst`.
```
systemctl restart chronyd
```
**Kiểm:**
- `timedatectl`: đúng giờ, múi giờ +07.
- `chronyc tracking`: có `Reference ID`, độ lệch nhỏ.

## 5. Firewall

### 5.1 Rule mạng (IT VietBank mở theo sheet, đã đối chiếu)
Gốc: sheet "Vietbank-System infor - Sizing Firewall UCRM V5", tab Firewall-StandAlone, phần UAT [TL]. Cột "Ghi chú" là phần mình sửa hoặc thêm.

| # | Nguồn | Đích | Port | Chiều | Mục đích | Ghi chú |
|---|---|---|---|---|---|---|
| 1 | Client (agent, supervisor) | App01 | 443/tcp | 1 | Web uCRM | Theo sheet |
| 2 | Admin (DBA) | DB01 | 5432/tcp | 1 | DBA | Theo sheet. Chỉ mở cho subnet quản trị |
| 3 | Admin | IC, CTI, IBOX (IP proxy/domain) | 443/tcp | 1 | Cấu hình tích hợp | Theo sheet |
| 4 | Client | `cn247.basebs.com` (10.169.90.58, proxy CTI của BaseBS) | 443/tcp | 1 | Client gọi CTI | Theo sheet. Đích nằm ở DC BaseBS, nên phía BaseBS cũng phải có rule (net-warden lập CR riêng trên FortiGate). FE uCRM tải script `https://cn247.basebs.com/base-connector-wg/basebs-cti-widget-plugin.js` [build], nên PC agent phải phân giải được tên này |
| 5 | App01 | DB01 | 5432/tcp | 1 | App và DWH gọi DB | Sheet ghi "2 chiều". Firewall stateful chỉ cần 1 chiều App → DB |
| 6 | **App01 (DWH)** | MongoDB v3 (CRM cũ) | 27017/tcp | 1 | Kéo dữ liệu | Sheet ghi nguồn là NiFi, nhưng NiFi không cài (Q2). MongoDB nằm ở đâu? (#98) |
| 7 | IC (IP IC App) | App01 (domain UAT) | 443/tcp | 2 | Tích hợp IC | Theo sheet |
| 8 | IBOX (IP IBOX App) | App01 (domain UAT) | 443/tcp | 2 | Tích hợp IBOX | Theo sheet |
| 9 | CTI 10.169.182.91, .92 | App01 (domain UAT) | **8585/tcp** | 1 | Tích hợp CTI | Sheet ghi 8585 cho UAT, nhưng PROD lại ghi 443. Nginx trong runbook chỉ nghe 443. Cần xác nhận (#113) |
| 10 | App01 | `cn247.basebs.com` 10.169.90.58 | 443/tcp | 1 | uCRM gọi CTI | Theo sheet. Phía BaseBS cũng cần rule |
| 11 | Admin (jump host) | App01, DB01 | 22/tcp | 1 | SSH | **Thêm.** Sheet không có |
| 12 | App01, DB01 | DNS, NTP VietBank | 53/udp+tcp, 123/udp | 1 | Phân giải tên, đồng bộ giờ | **Thêm** |
| 13 | App01, DB01 | Satellite hoặc repo nội bộ VietBank | 443/tcp (hoặc 80) | 1 | Cài gói OS | **Thêm**, chỉ khi dùng repo mạng (4.2) |
| 14 | App01 | Mail server VietBank | 993/tcp, 587/tcp (hoặc 443 nếu dùng OWA) | 1 | Kênh email uCRM; email của DWH nếu bật SMTP | **Thêm.** Tab HA có rule này, tab StandAlone thiếu (#103). uCRM dùng MailKit (IMAP/SMTP); email cảnh báo tích hợp có khóa riêng `Integration:CanhBao:SmtpHost/Port` [dll] |

Các tính năng sau cần Internet, nên **không chạy** ở UAT offline. Không xin rule ra Internet; ghi vào CR như giới hạn của UAT [build]:
- Biểu mẫu Internet Form: captcha Cloudflare Turnstile.
- Thêm hộp thư bằng OAuth Google/Microsoft.
- Font Google trên crm-root: chỉ ảnh hưởng hiển thị.
- `pdfobject` tải từ cdnjs trên FE DWH.

Các rule đi chéo sang DC BaseBS (rule 4, 10, và rule 6 nếu MongoDB ở VDC) cần net-warden lập CR riêng cho FortiGate phía BaseBS, theo [[VietBank]] (object `VietBank-Svr`, `VietBank_FPT`, `VietBank_VNPT`, `VietBank-VPN`).

### 5.2 firewalld trên VM
Chỉ làm khi 4.1 thấy firewalld `active`. Biến `$FWZONE` lấy từ `/root/uat.env`.

**Cả hai VM:** gỡ dịch vụ thừa trong zone mặc định của RHEL 9:
```
firewall-cmd --permanent --zone=$FWZONE --remove-service=cockpit --remove-service=dhcpv6-client
```
Muốn giới hạn SSH chỉ cho `ADMIN_NET` thì phải có console dự phòng, và ghi rõ trong CR. Runbook chưa làm bước này.

**App01:**
```
firewall-cmd --permanent --zone=$FWZONE --add-service=https
firewall-cmd --reload
firewall-cmd --zone=$FWZONE --list-all
```
Nếu #113 chốt CTI gọi vào cổng 8585:
- Mở port: `firewall-cmd --permanent --zone=$FWZONE --add-port=8585/tcp`.
- Xem nhãn SELinux của cổng: `semanage port -l | grep -w 8585`. Nếu chưa có thì `semanage port -a -t http_port_t -p tcp 8585`.
- Thêm listener 8585 trong Nginx.

**DB01:**
```
firewall-cmd --permanent --zone=$FWZONE --add-rich-rule="rule family=ipv4 source address=${APP01_IP}/32 port port=5432 protocol=tcp accept"
firewall-cmd --permanent --zone=$FWZONE --add-rich-rule="rule family=ipv4 source address=${ADMIN_NET} port port=5432 protocol=tcp accept"
firewall-cmd --reload
firewall-cmd --zone=$FWZONE --query-rich-rule="rule family=ipv4 source address=${APP01_IP}/32 port port=5432 protocol=tcp accept"
firewall-cmd --zone=$FWZONE --list-all
```
**Kiểm:**
- `--query-rich-rule` ra `yes`.
- `--list-all` hiện rule ở dạng có dấu nháy (`family="ipv4"`). Đó là cách hiển thị, không phải lỗi.
- App01 có `https` trong `services`. DB01 có 2 rich rule và **không** có `postgresql` trong `services`.
- Chạy thêm `firewall-cmd --zone=$FWZONE --list-all --permanent` để so: runtime và permanent phải giống nhau.

### 5.3 Test kết nối
Trên Linux: `timeout 3 bash -c "</dev/tcp/<IP>/<PORT>" && echo OK`. Đọc kết quả:
- `OK`: thông.
- `Connection refused`: đã tới được host nhưng chưa có service nghe. Coi như firewall đã mở.
- `No route to host`: firewalld trên máy đích chặn.
- Timeout: firewall mạng chặn.

| Từ | Lệnh | Khi nào |
|---|---|---|
| App01 | `timeout 3 bash -c "</dev/tcp/${DB01_IP}/5432" && echo OK` | Sau bước 6.3 |
| App01 | `timeout 3 bash -c "</dev/tcp/10.169.90.58/443" && echo OK` | Bất kỳ lúc nào |
| App01 | `timeout 3 bash -c "</dev/tcp/<IP MongoDB>/27017" && echo OK` | Trước khi chạy DWH |
| PC admin (PowerShell) | `Test-NetConnection <IP App01> -Port 443` | Sau bước 7.10 |

## 6. DB01: PostgreSQL 17.10

### 6.1 Cài
```
rpm --import /opt/bundle/keys/PGDG-RPM-GPG-KEY-RHEL
rpm -K /opt/bundle/rpms/pgdg/*.rpm | grep -v 'digests signatures OK'
dnfo install /opt/bundle/rpms/pgdg/*.rpm
dnf history list | head -2
```
- `rpm -K` **không in ra gì** thì mới cài. Lý do: `dnf` mặc định không kiểm chữ ký của file RPM local (`localpkg_gpgcheck=False`) [KTC].
- Ghi ID transaction vừa cài vào CR, để rollback.

**Kiểm:** `rpm -q postgresql17-server` ra đúng 17.10, và transaction không nâng gói OS nào.

### 6.2 Khởi tạo cluster
Data để ở mặc định `/var/lib/pgsql/17/data` (VM chỉ có 1 disk 100 GB).
- Trước khi làm, xem `df -h /var/lib` (đã chạy ở 4.1). PGDATA, WAL (tới 4 GB) và 8 bản dump đều nằm trên filesystem này. Ghi ngân sách dung lượng vào CR.
- Nếu IT cấp data disk riêng thì phải đổi `PGDATA` bằng drop-in và gắn nhãn SELinux `postgresql_db_t`. Phần này chưa viết trong runbook.
```
PGSETUP_INITDB_OPTIONS="-E UTF8 --locale=en_US.UTF-8 -k --auth-local=peer --auth-host=scram-sha-256" /usr/pgsql-17/bin/postgresql-17-setup initdb
systemctl enable --now postgresql-17
grep -vE '^\s*(#|$)' /var/lib/pgsql/17/data/pg_hba.conf
sudo -iu postgres psql -Atc 'SHOW data_checksums'
```
- `-k` bật data checksum.
- Script PGDG tự thêm `--auth='ident'` rồi mới nối `PGSETUP_INITDB_OPTIONS` vào sau. initdb đọc cờ theo thứ tự nên `--auth-local`/`--auth-host` ghi đè được [KTC]. Muốn chắc thì xem `grep -n initdbcmd /usr/pgsql-17/bin/postgresql-17-setup`.
- initdb lỗi thì xem `/var/lib/pgsql/17/initdb.log`.

**Kiểm:**
- `systemctl is-active postgresql-17` ra `active`.
- Trong `pg_hba.conf`, các dòng `host` là `scram-sha-256`, dòng `local` là `peer`.
- `data_checksums` ra `on`.

### 6.3 Tham số (cho 4 vCPU / 8 GB)
Lưu bản cũ để lùi, và kiểm thư viện sắp nạp có tồn tại không:
```
sudo -u postgres cp -a /var/lib/pgsql/17/data/postgresql.auto.conf /var/lib/pgsql/17/data/postgresql.auto.conf.pre
ls /usr/pgsql-17/lib/pg_stat_statements.so
sudo -iu postgres psql
```
Gõ trong psql:
```
ALTER SYSTEM SET listen_addresses = 'localhost,<IP DB01>';
ALTER SYSTEM SET max_connections = 200;
ALTER SYSTEM SET shared_buffers = '2GB';
ALTER SYSTEM SET effective_cache_size = '6GB';
ALTER SYSTEM SET maintenance_work_mem = '512MB';
ALTER SYSTEM SET autovacuum_work_mem = '256MB';
ALTER SYSTEM SET work_mem = '16MB';
ALTER SYSTEM SET max_wal_size = '4GB';
ALTER SYSTEM SET wal_compression = 'lz4';
ALTER SYSTEM SET random_page_cost = 1.1;
ALTER SYSTEM SET timezone = 'Asia/Ho_Chi_Minh';
ALTER SYSTEM SET idle_in_transaction_session_timeout = '10min';
ALTER SYSTEM SET log_min_duration_statement = '2s';
ALTER SYSTEM SET log_parameter_max_length = 0;
ALTER SYSTEM SET log_lock_waits = on;
ALTER SYSTEM SET log_line_prefix = '%m [%p] %u@%d %h ';
ALTER SYSTEM SET shared_preload_libraries = 'pg_stat_statements';
SELECT pg_reload_conf();
SELECT name, setting, error FROM pg_file_settings WHERE error IS NOT NULL;
\q
```
- `log_parameter_max_length = 0`: câu SQL chậm vẫn được ghi log, nhưng không kèm giá trị tham số. Nếu không có dòng này, dữ liệu khách hàng sẽ nằm trong log PG.
- `random_page_cost = 1.1` là cho disk SSD. Hỏi IT VietBank: nếu là HDD thì bỏ dòng này.
- Câu `SELECT … pg_file_settings` chỉ được ra lỗi `setting could not be applied` ở 4 tham số cần restart: `listen_addresses`, `max_connections`, `shared_buffers`, `shared_preload_libraries`. Có lỗi khác (gõ sai tên hoặc giá trị) thì sửa trước, chưa restart.
```
systemctl restart postgresql-17
systemctl is-active postgresql-17
journalctl -u postgresql-17 -n 20 --no-pager
sudo -iu postgres psql -c "SHOW shared_buffers" -c "SHOW listen_addresses"
```
**Kiểm:** `active`, ra `2GB` và đúng IP.

**Lùi nếu PG không lên:** `sudo -u postgres cp -a /var/lib/pgsql/17/data/postgresql.auto.conf.pre /var/lib/pgsql/17/data/postgresql.auto.conf && systemctl start postgresql-17`.

`max_connections = 200` chia theo role bằng `CONNECTION LIMIT`. Npgsql mặc định 100 kết nối cho mỗi pool, và gom pool theo **chuỗi kết nối giống hệt nhau** [KTC].

| Role | Giới hạn | Pool phía app | Ghi chú |
|---|---|---|---|
| `dwh_app` | 60 (6.6) | 1 pool, `Maximum Pool Size=30` (7.7b). 4 khóa connection string giống hệt nhau nên dùng chung pool | DWH có Hangfire (mặc định tới 20 worker trên 4 vCPU [KTC]) và từng có sự cố pool (nhánh `hotfix/pool-incident-20261117` trong README DB) |
| `ucrm` | 120 (6.7) | Pool DB root `ucrm` tối đa 30 (7.6b), cộng **một pool cho mỗi DB tenant** `U02_…` [dll] | App không tự đặt `Maximum Pool Size`. Pool tenant theo chuỗi kết nối của shard; chuỗi không có thì theo mặc định 100 của Npgsql [dll, suy luận]. Như vậy chỉ một tenant đã có thể vượt 120 |
| DBA, backup, dự phòng | khoảng 20 | — | Gồm 3 kết nối `superuser_reserved_connections` |

- **Quy tắc cho `ucrm`:** pool root + số tenant × pool tenant ≤ 120. DB 4 vCPU chỉ chạy hiệu quả khoảng 10–20 câu cùng lúc, nên pool root 30 là đủ.
- Sau 7.6 (ở LAB trước), xem pool và SSL của chuỗi shard. Câu dưới chỉ in hai khóa đó, không in mật khẩu:
  ```
  psql -h 127.0.0.1 -U ucrm -d ucrm -Atc "SELECT shard_name, substring(connection_string_master from '(?i)max(?:imum)? ?pool ?size=[0-9]+'), substring(connection_string_master from '(?i)ssl ?mode=[a-z-]+') FROM setting_root.\"U01_ShardsNode\""
  ```
  Không thấy `Maximum Pool Size` thì pool tenant là 100. Khi đó hỏi anh QuangBA cách khai pool cho shard trên crm-root, hoặc nâng `CONNECTION LIMIT` qua CR (#127). Cách đo khác: câu ở mục 8, dòng 10.
- Gặp lỗi `too many connections for role …` thì nâng `CONNECTION LIMIT` qua CR.
- Hỏi anh QuangBA con số khuyến nghị: #112 cho DWH, #127 cho uCRM.

### 6.4 TLS cho kết nối App → DB (Q8)
Môi trường ngân hàng: dữ liệu giữa App01 và DB01 nên được mã hóa. SCRAM chỉ bảo vệ mật khẩu. Npgsql mặc định `SSL Mode=Prefer`, nên khi server không bật SSL thì dữ liệu đi dạng rõ [KTC].

Chứng chỉ tự ký trên DB01, hoặc nhờ IT VietBank ký:
```
cd /var/lib/pgsql/17/data
openssl req -new -x509 -days 825 -nodes -subj "/CN=$(hostname -f)" -keyout server.key -out server.crt
chown postgres:postgres server.key server.crt
chmod 600 server.key
restorecon -v server.key server.crt
sudo -iu postgres psql -c "ALTER SYSTEM SET ssl = on" -c "SELECT pg_reload_conf()" -c "SHOW ssl"
cd /root
```
**Kiểm:** `SHOW ssl` ra `on`.

Connection string của App dùng `SSL Mode=Require` (bước 7.6b và 7.7b). Với Npgsql 8, `Require` chỉ mã hóa, không kiểm chứng chỉ; muốn kiểm thì dùng `VerifyFull` kèm `Root Certificate` [KTC, kiểm ở diễn tập]. Nếu Đăng chấp nhận dữ liệu đi dạng rõ ở UAT thì bỏ bước này, đổi `hostssl` thành `host` ở 6.5, và ghi quyết định vào bảng Q.

### 6.5 Role, pg_hba
```
sudo -u postgres cp -a /var/lib/pgsql/17/data/pg_hba.conf /var/lib/pgsql/17/data/pg_hba.conf.pre
sudo -iu postgres psql
```
Role DBA đăng nhập từ máy quản trị (không cấp SUPERUSER; việc cần superuser thì SSH vào rồi `sudo -iu postgres`):
```
CREATE ROLE dba_admin NOLOGIN;
CREATE ROLE <tên DBA> LOGIN IN ROLE dba_admin, pg_monitor;
\password <tên DBA>
\q
```
```
vi /var/lib/pgsql/17/data/pg_hba.conf
```
Thêm vào **cuối** file (thay IP và subnet bằng giá trị thật, không dùng biến):
```
hostssl  dwh_db  dwh_app     <IP App01>/32       scram-sha-256
hostssl  all     ucrm        <IP App01>/32       scram-sha-256
hostssl  all     +dba_admin  <subnet quản trị>   scram-sha-256
```
- Dòng `ucrm` để database là `all`: BE tự tạo DB mẫu `u02_tpl_…` và DB tenant `U02_<32 hex>` lúc chạy, rồi kết nối vào các DB đó [dll].
- Role `ucrm` chưa có ở bước này (tạo ở 6.7). pg_hba vẫn nhận dòng cho role chưa tồn tại, không báo lỗi [KTC].
- Script mẫu của 5.1.0 có chỗ cho role chạy app quyền hẹp `ucrm_app`: chỉ GRANT khi role đó tồn tại [build]. UAT dùng một role `ucrm` (Q9); PROD xem lại (#127).
```
sudo -iu postgres psql -c "SELECT pg_reload_conf()"
sudo -iu postgres psql -c "SELECT line_number,type,database,user_name,address,auth_method,error FROM pg_hba_file_rules"
sudo -iu postgres psql -Atc "SELECT rolname FROM pg_roles WHERE rolsuper"
```
**Kiểm:**
- 3 dòng mới có cột `error` rỗng; không có dòng nào `trust`.
- Superuser chỉ có `postgres`.

**Lùi:** chép `pg_hba.conf.pre` đè lại rồi `SELECT pg_reload_conf()`.

### 6.6 DB DWH (`dwh_db`)
Theo `Script Khởi Tạo DB/README.md` của `basebs-db-dwh` 1.0.7 [TL]:
- Script dựng schema DWH trên một DB **trống**, gồm 37 migration (28 public + 9 control).
- Phải chạy bằng **chính user API dùng để kết nối**, để user đó làm chủ các bảng.
- Không cần extension.
- Schema `hangfire` và tài khoản đăng nhập do API tự tạo ở lần khởi động đầu.
```
sudo -iu postgres psql
```
```
CREATE ROLE dwh_app LOGIN CONNECTION LIMIT 60;
\password dwh_app
CREATE DATABASE dwh_db OWNER dwh_app ENCODING 'UTF8';
REVOKE CONNECT ON DATABASE dwh_db FROM PUBLIC;
\q
```
Ở `\password`, dán mật khẩu `dwh_app` lấy từ password manager. `\password` băm mật khẩu ở phía client và không ghi vào history. Mật khẩu chỉ dùng chữ và số, dài từ 24 ký tự, vì sẽ nằm trong connection string: không có `; ' " \ $ %`.
```
psql -h 127.0.0.1 -U dwh_app -d dwh_db -v ON_ERROR_STOP=1 -f /opt/bundle/dwh/db/init/V1.0.2_khoi_tao_dwh_db.sql > /root/dwh_init.log 2>&1; echo "rc=$?"
grep -nE 'ERROR|FATAL|OK: DB' /root/dwh_init.log
tail -6 /root/dwh_init.log
```
- psql vẫn hỏi mật khẩu trên màn hình dù output đã chuyển vào file.
- **Không** thêm `--single-transaction`. Script tự bọc 37 khối `START TRANSACTION`/`COMMIT`; bọc thêm một lớp ngoài sẽ làm sai.

**Kiểm:**
- `rc=0`.
- `grep` thấy `OK: DB da o muc V1.0.2 (du 37 migration: 28 public + 9 control)` và không có dòng `ERROR`.
- Owner của bảng: chạy lệnh dưới, mọi dòng phải là `dwh_app`. Schema `public` hiện owner `pg_database_owner` là bình thường; ngoài `DataWarehouse` và `control` còn có `retired_20261023`, `retired_20261112` do script tạo.
  ```
  psql -h 127.0.0.1 -U dwh_app -d dwh_db -Atc "SELECT schemaname, tableowner, count(*) FROM pg_tables WHERE schemaname NOT IN ('pg_catalog','information_schema') GROUP BY 1,2"
  ```

Lệnh `psql -h 127.0.0.1` dùng dòng `host all all 127.0.0.1/32 scram-sha-256` do bước 6.2 tạo. Báo lỗi xác thực thì xem lại `pg_hba_file_rules`.

Ghi chú gửi anh QuangBA: vì app là owner của bảng nên app có thể gỡ trigger append-only của `AuditEvents` (migration `AuditEventsBypassOwnerOnly`). Nếu ngân hàng có yêu cầu audit thì cần tách owner và user chạy app.

### 6.7 DB uCRM (`ucrm`)
Mô hình DB của uCRM 5.1.0, đọc từ bản build [dll, build]:
- **DB root `ucrm`:** schema `setting_root`, các bảng `U01_*` (tenant, shard, user root, job, migration).
- **DB tenant:**
  - Mỗi tenant một DB `U02_<32 hex>`, tạo bằng `CREATE DATABASE … TEMPLATE <DB mẫu>`.
  - DB mẫu (vd `u02_tpl_vietbank`: chữ thường, tối đa 63 ký tự) do BE dựng từ `Scripts/DefaultTemplate.sql` khi bấm tạo trên crm-root, rồi đánh dấu `IS_TEMPLATE`.
  - Vì vậy role của BE phải có `CREATEDB`. BE tự kiểm; thiếu quyền thì log báo `[Shard] Tai khoan … KHONG co quyen CREATEDB`.
- **Migration:** nằm sẵn trong dll, 31 bản cho root và 340 bản cho tenant (tới V358). Sổ ghi là bảng `_shared.schema_migrations` trong từng DB.
- **Khóa DataProtection** của BE nằm trong bảng `setting_root."U01_KhoaBaoVe"`, không nằm ở home của user `ucrm` [dll].
- **Schema gốc của DB root:**
  - Lúc start, BE so bảng và index của `setting_root` với model. Thiếu thì BE tự sinh script tạo (EF `GenerateCreateScript`) rồi chạy, log `[SettingRoot] EnsureSchema: … created=… skipped=… failed=…` [dll].
  - Proc của `setting_root` do migration Root nhúng trong `Host.dll` cài. Nội dung SQL đọc ngày 04/12 [build]:
    - `V003` chuyển từ `db/init/manual/15_seed_setting_root_procs.sql`: `get_all_industry`, `get_all_user` bản thật và 2 proc stub rỗng.
    - `V004` chuyển từ `db/init/manual/17_seed_setting_root_auth_proc.sql`: bản thật của `public.auth_check_permission_by_user`, dùng `CREATE OR REPLACE`. Trong các migration nhúng, chỉ `V004` tạo proc này.
    - `V022` gieo module, đối tượng quyền và 4 hồ sơ mẫu: Quản trị root, Vận hành, Kinh doanh, Chỉ xem.
  - Ở Production, `[AuthPermissionProcGuard]` đọc `prosrc` của proc `auth_check_permission_by_user` (lấy bản có `oid` nhỏ nhất) [dll].
    - Proc chưa phải bản thật (bản STUB dev luôn trả true) thì BE **từ chối khởi động**, và báo cài `db/init/manual/17_seed_setting_root_auth_proc.sql`.
    - Script khởi tạo (bước 2) đã tạo bản thật, giống hệt `V004` [repo DB], nên guard phải báo OK ngay lần start đầu.
  - **Không** migration nào tạo tài khoản root đầu tiên [build]. Script khởi tạo gieo sẵn tài khoản này (bước 2).
- **Script khởi tạo DB gốc** (repo DB nhánh `v5.1.0`, commit `3655b7ae`) [repo DB, TL]:
  - `ucrm_root_V031.sql` là bản `pg_dump` 17 (`--no-owner`) của một DB gốc đã ở V031: 14 schema, 62 bảng, 1 view, 9 proc và function. Dữ liệu tối thiểu: gói ứng dụng mặc định `Standard` (thiếu thì tạo tenant lỗi `DefaultAppPackageNotExists`), 14 đuôi file, quyền và 5 hồ sơ (4 hồ sơ của `V022` và "Bảo trì CSDL"), tài khoản root `admin@ucrm.local`.
  - Không có shard, tenant, khóa tích hợp: BE tự đăng ký shard lúc start, phần còn lại nhập trên crm-root.
  - Script ghi sẵn 31 migration root vào `_shared.schema_migrations`, checksum khớp từng file nhúng trong `Host.dll` (so 31/31 ngày 04/12) [build]. Chạy script **trước** lần start đầu thì BE thấy đủ 31 bản và không áp lại. Thứ tự `EnsureSchema` và `V005` không còn là vấn đề.
  - README ghi đã thử ngày 18/11 trên PG 17, với role không phải superuser có `CREATEDB`: script chạy hết, BE 5.1.0 healthy, đăng nhập admin và tạo tenant được (340 migration tenant) [TL].
  - Cuối script đặt `search_path = setting_root, public` cho DB `ucrm` và cho role `ucrm`. Mức role áp cho mọi DB mà `ucrm` kết nối, kể cả tenant [KTC]; README đã thử tạo tenant với cấu hình này. Role `ucrm_app`, `ucrm_provisioner` không có ở UAT (Q9) nên script bỏ qua.
  - `Script Update DB/` chỉ dùng khi nâng từ 5.0.9. Hai file SQL trong đó chỉ đọc sổ migration và so checksum, không sửa gì [repo DB]; runbook dùng chúng làm bước kiểm (bước 2 và 4). **Không** chạy `cap-nhat.sh`.

**Bước 1. Role, extension, DB** (bằng `postgres`):
```
sudo -iu postgres psql
```
```
CREATE ROLE ucrm LOGIN CREATEDB CONNECTION LIMIT 120;
\password ucrm
\c template1
CREATE EXTENSION IF NOT EXISTS pg_stat_statements WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS pg_trgm WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS pgcrypto WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS unaccent WITH SCHEMA public;
CREATE EXTENSION IF NOT EXISTS "uuid-ossp" WITH SCHEMA public;
\dx
\c postgres
CREATE DATABASE ucrm OWNER ucrm TEMPLATE template0 ENCODING 'UTF8';
REVOKE CONNECT ON DATABASE ucrm FROM PUBLIC;
\c ucrm
\dx
\q
```
- Sau `\c template1`, dấu nhắc phải đổi thành `template1=#` rồi mới gõ 5 lệnh `CREATE EXTENSION`. Nếu vẫn là `postgres=#` (lệnh `\c` lỗi) thì dừng: extension sẽ vào nhầm DB `postgres`.
- `WITH SCHEMA public`: extension luôn vào schema `public`, dù `search_path` lúc đó là gì. `DefaultTemplate.sql` cũng tạo cả 5 extension `WITH SCHEMA public` và gọi hàm của chúng kèm tiền tố `public.`, ví dụ `public.uuid_generate_v4` (đọc 04/12) [build].
- Mật khẩu `ucrm` lấy từ password manager, theo quy tắc ở 6.6.
- **Vì sao cài extension vào `template1`:**
  - `DefaultTemplate.sql` chạy `CREATE EXTENSION IF NOT EXISTS` cho 5 extension trên [build].
  - `pg_stat_statements` không phải extension "trusted", nên `ucrm` không tự tạo được [KTC].
  - BE **bỏ qua lỗi** khi nạp script mẫu [dll]. Nếu chưa cài sẵn thì DB mẫu chỉ thiếu `pg_stat_statements`. 4 extension còn lại là loại trusted, `ucrm` tự tạo được; README ghi tenant mới vẫn có đủ 4 extension này [TL].
  - **Đăng chốt giữ cách này (04/12, §10).** Hệ quả chấp nhận: extension lấy từ `template1` thì chủ là `postgres`, nên `ucrm` không chạy được `COMMENT`, `ALTER EXTENSION … UPDATE` hay `DROP EXTENSION` trên DB mẫu và tenant [KTC]. Diễn tập LAB phải thử xuất và nhập Gói cấu hình tenant (§10).
  - Cài vào `template1` thì DB mẫu và tenant tạo sau đều có sẵn. `dwh_db` đã tạo ở 6.6, trước bước này, nên không bị ảnh hưởng.
- **Vì sao DB `ucrm` tạo từ `template0`:**
  - Script khởi tạo (bước 2) chạy `CREATE EXTENSION IF NOT EXISTS "uuid-ossp"` rồi `COMMENT ON EXTENSION "uuid-ossp"` (dòng 154) [repo DB]. Câu `COMMENT` đòi `ucrm` là chủ extension [KTC].
  - Tạo từ `template1` thì `uuid-ossp` đã có sẵn, chủ là `postgres`. Script sẽ lỗi `must be owner of extension uuid-ossp` và dừng.
  - Tạo từ `template0` thì script tự tạo `uuid-ossp` bằng `ucrm`. Extension này là loại trusted, nằm trong gói `postgresql17-contrib` [KTC]. DB gốc chỉ cần extension này, giống bản dump [repo DB].
  - README dùng `createdb -O ucrm ucrm`, tức là tạo từ `template1`. Lệnh đó chạy được ở máy test của họ, chắc vì `template1` ở đó chưa có `uuid-ossp` [SL].
- `CREATEDB` chỉ cho `ucrm` tạo DB mới, không cho đọc DB của role khác. Ghi quyết định vào CR (Q9).

**Kiểm:**
- `\dx` ở `template1` ra 6 dòng: 5 extension trên và `plpgsql`.
- `\dx` ở `ucrm` chỉ ra `plpgsql`.

**Bước 2. Script khởi tạo DB gốc** (bằng `ucrm`, **trước** lần start đầu của BE ở 7.6) [repo DB, TL]:
- File `/opt/bundle/ucrm/db/init/ucrm_root_V031.sql`, lấy từ `Script Khởi Tạo DB/` của repo DB nhánh `v5.1.0`. File đã qua kiểm `MANIFEST.sha256` ở mục 3; lúc đóng gói đã so sha256 với bản đã đọc (2.3).
- Mật khẩu mặc định của `admin@ucrm.local` ghi công khai trong README và trong đầu file script. Không chép vào vault hay CR. Đổi ngay ở lần đăng nhập đầu (7.11).
- Đã soát script ngày 04/12 [repo DB]:
  - Không có `DROP`, `OWNER TO`, `GRANT`, `CREATE ROLE`, `CREATE DATABASE`, `CONCURRENTLY`, `VACUUM`, cũng không có `BEGIN`/`COMMIT` ngoài thân hàm.
  - Các câu cần quyền đều chạy được bằng `ucrm` [KTC]:
    - `CREATE EXTENSION IF NOT EXISTS "uuid-ossp"`, cần DB tạo từ `template0` (bước 1).
    - `ALTER DATABASE … SET search_path`: `ucrm` là chủ DB.
    - `ALTER ROLE ucrm SET search_path`: role tự đặt cho chính mình được.
  - Vì vậy lệnh dưới thêm `--single-transaction` so với README. Lỗi giữa chừng thì không để lại nửa schema (skill `postgres-ops`).
  - Script có `SET transaction_timeout` (dòng 36), nên chỉ chạy được trên PG 17 trở lên [repo DB, KTC]. LAB cũng phải là PG 17.
- **Không** chạy tay file `V…__*.sql` nào, và không chạy `cap-nhat.sh`. BE tự áp migration và so checksum với sổ [dll].

```
psql -h 127.0.0.1 -U ucrm -d ucrm -X -v ON_ERROR_STOP=1 --single-transaction -f /opt/bundle/ucrm/db/init/ucrm_root_V031.sql > /root/ucrm_init.log 2>&1; echo "rc=$?"
grep -nE 'ERROR|FATAL|WARNING' /root/ucrm_init.log
```
- Đạt khi `rc=0` và `grep` không ra dòng nào.
- `WARNING: Không đủ quyền đặt search_path cho role …`: đang có role `ucrm_app` hoặc `ucrm_provisioner`, mà UAT không tạo hai role này (Q9). Dừng và kiểm.
- `rc` khác 0 thì DB `ucrm` chưa bị đổi gì [KTC]:
  - `rc=3`: lỗi SQL, transaction đã rollback.
  - `rc=2`: lỗi kết nối hoặc xác thực.
  - `rc=1`: không đọc được file.

  Đọc dòng `ERROR` đầu tiên, sửa nguyên nhân rồi chạy lại. Thử lại tối đa 2 lần.
  - `must be owner of extension uuid-ossp`: DB `ucrm` đã tạo từ `template1`. Xóa và tạo lại DB (dưới).
  - Lỗi không mở được file control của `uuid-ossp`: chưa cài `postgresql17-contrib` (6.1) [KTC].
  - `schema "_shared" already exists` (câu đầu tiên của script): DB không còn trống. Chạy `psql -h 127.0.0.1 -U ucrm -d ucrm -XAtc 'SELECT count(*) FROM _shared.schema_migrations'`.
    - Ra `31` và lần chạy trước đã `rc=0`: bước 2 đã xong, **không chạy lại**.
    - BE đã lỡ start trước bước 2: dừng `ucrm-be`, rồi xóa và tạo lại DB.
- **Xóa và tạo lại DB `ucrm`** phải có trong CR.
  - Trước khi xóa, kiểm chưa có DB mẫu hay tenant nào: `sudo -iu postgres psql -Atc "SELECT datname FROM pg_database WHERE datname ILIKE 'u02%'"` không ra dòng nào.
  - Chạy bằng `postgres`: `DROP DATABASE ucrm;`, rồi làm lại các câu từ `CREATE DATABASE` tới `\dx` ở bước 1.

Kiểm kết quả trong một phiên `psql`, để chỉ phải nhập mật khẩu một lần. Gõ nguyên khối, kể cả dòng `SQL` cuối:
```
psql -h 127.0.0.1 -U ucrm -d ucrm -X -At <<'SQL'
SELECT count(*) FROM _shared.schema_migrations;
SELECT extname, pg_get_userbyid(extowner) FROM pg_extension ORDER BY 1;
SELECT tableowner, count(*) FROM pg_tables WHERE schemaname NOT IN ('pg_catalog','information_schema') GROUP BY 1;
SELECT pronamespace::regnamespace, proname, pg_get_userbyid(proowner) FROM pg_proc WHERE proname = 'auth_check_permission_by_user';
SELECT username, is_administrator, is_active FROM setting_root."U01_User";
SHOW search_path;
\drds
\i /opt/bundle/ucrm/db/check/nang_cap_root_v5.0.9_len_v5.1.0.sql
SQL
echo "rc=$?"
```
**Kiểm:**
- Lần lượt ra:
  - `31`.
  - `plpgsql|postgres` và `uuid-ossp|ucrm`.
  - Một dòng `ucrm|62`.
  - Đúng một dòng `public|auth_check_permission_by_user|ucrm`. Có thêm dòng ở schema khác thì dừng, vì guard chỉ đọc bản có `oid` nhỏ nhất [dll].
  - Một dòng `admin@ucrm.local|t|t`.
  - `setting_root, public`.
  - Trong kết quả `\drds` có hai dòng:
    - `ucrm||search_path=setting_root, public` (mức role).
    - `|ucrm|search_path=setting_root, public` (mức DB). Mục 6.8 dựa vào cả hai mức.
- Không chọn cột `password` của `U01_User`.
- Lệnh `\i` chạy file kiểm root. File này chỉ đọc sổ migration và so 31 checksum [repo DB].
  - Đạt khi có dòng chứa `XONG: DB gốc ucrm đã ở v5.1.0 (đủ 31 migration root, checksum khớp)` và `rc=0`. Đầu dòng có tiền tố `psql:<file>:<dòng>: NOTICE:` do psql in.
  - Ra `ERROR:  [nang-cap] …` và `rc=3` thì dừng và báo anh QuangBA. Bỏ qua lời khuyên "nâng lên v5.0.9" trong câu báo, vì đây là bản cài mới.
  - Tên file có "nang_cap" vì repo dùng nó cho nâng cấp từ 5.0.9.

**Bước 3. Sau lần start đầu của BE (7.6d):**
```
psql -h 127.0.0.1 -U ucrm -d ucrm -X -At <<'SQL'
SELECT count(*) FROM _shared.schema_migrations;
SELECT pronamespace::regnamespace, proname FROM pg_proc WHERE proname = 'auth_check_permission_by_user';
SELECT shard_name, shard_status FROM setting_root."U01_ShardsNode";
SELECT tableowner, count(*) FROM pg_tables WHERE schemaname NOT IN ('pg_catalog','information_schema') GROUP BY 1;
SQL
```
**Kiểm:**
- Vẫn ra `31`, khớp log `[Migration] Không có migration mới (31 đã áp)` [TL]. Ghi số vào CR.
- Proc phân quyền vẫn ra đúng một dòng `public|auth_check_permission_by_user`, do script ở bước 2 tạo.
- Có đúng một shard, trạng thái `running`. BE chỉ hỗ trợ một shard [dll].
- Vẫn một dòng `ucrm|62`. README ghi schema DB gốc không đổi sau khi BE chạy [TL].
- Không chọn 3 cột `connection_string_*` của `U01_ShardsNode`, vì có thể chứa mật khẩu của `ucrm`.

**Bước 4. Sau khi tạo DB mẫu và tenant (7.11):**
```
psql -h 127.0.0.1 -U ucrm -d ucrm -Atc "SELECT datname, datistemplate, pg_get_userbyid(datdba) FROM pg_database WHERE datname ILIKE 'u02%'"
T=$(psql -h 127.0.0.1 -U ucrm -d ucrm -XAtc "SELECT 'U02_' || replace(id::text, '-', '') FROM setting_root.\"U01_Tenant\" WHERE is_active = true ORDER BY 1")
echo "$T"
psql -h 127.0.0.1 -U ucrm -d "$T" -X -At <<'SQL'
SELECT extname, pg_get_userbyid(extowner) FROM pg_extension ORDER BY 1;
SELECT tableowner, count(*) FROM pg_tables WHERE schemaname NOT IN ('pg_catalog','information_schema') GROUP BY 1;
\i /opt/bundle/ucrm/db/check/nang_cap_tenant_v5.0.9_len_v5.1.0.sql
SQL
echo "rc=$?"
```
- Câu `T=$(…)` lấy tên DB tenant theo đúng công thức trong `cap-nhat.sh` [repo DB], để khỏi gõ tay 36 ký tự. `echo` phải ra đúng **một** tên. Ra nhiều tên thì gán tay `T=<tên>`.

**Kiểm:**
- DB mẫu `u02_tpl_vietbank` có `datistemplate` là `t`, DB tenant `U02_…` là `f`. Owner đều là `ucrm`.
- Tenant có đủ 6 extension, chủ đều là `postgres` vì lấy từ `template1` (Đăng chốt giữ cách cài này ngày 04/12, §10).
- Bảng do `ucrm` sở hữu. Các câu `OWNER TO postgres`/`app` trong script mẫu bị lỗi và bị bỏ qua, nên owner vẫn là `ucrm` [suy luận từ script].
- File kiểm tenant chỉ đọc sổ migration và so 340 checksum [repo DB].
  - Đạt khi có dòng chứa `XONG: DB tenant`, `(đủ 340 migration tenant, checksum khớp)`, và `rc=0`.
  - Ra `ERROR:  [nang-cap] …` và `rc=3` thì dừng và báo anh QuangBA.

Ghi chú:
- **`ShardsNode:MaHoaMatKhau`** [dll] là **công tắc** mã hóa mật khẩu shard lưu trong `U01_ShardsNode`, không phải khóa bí mật:
  - Bật thì mật khẩu được mã hóa bằng DataProtection (tiền tố `dp1:`). Tắt thì giải về bản rõ.
  - `DB_ENCRYPTION_KEY` trong tài liệu Kha (#87) không còn dùng ở 5.1.0.
  - Lần start đầu để mặc định, xem log `[P7-A2]`, rồi hỏi anh QuangBA có bật cho UAT không (#127). Bản này đọc được cả hai dạng, nên bật sau vẫn được.
- Khóa DataProtection nằm trong DB root, nên bản dump `ucrm` chứa luôn khóa giải mã. Giữ bản dump như secret (6.8).
- DB tenant do BE tạo không được `REVOKE CONNECT` như `ucrm` và `dwh_db`, nên PUBLIC vẫn có quyền CONNECT [KTC]. pg_hba đã giới hạn đường vào. PROD xem lại.
- Xóa tenant trên crm-root sẽ chạy `DROP DATABASE … WITH (FORCE)` [dll]: ngắt mọi kết nối và xóa hẳn DB. Ghi vào CR.
  - Không xóa tenant lúc backup đang chạy (01:30). Lệnh chạy bằng `ucrm` nên không ngắt được phiên `pg_dump` của `postgres`, và việc xóa DB sẽ lỗi [KTC].
  - Khi đó BE báo tenant đã gỡ khỏi DB root nhưng DB phải xóa tay ("must be dropped manually") [dll].
- BE tự sao lưu tenant bằng `pg_dump` vào `/u01/ucrm/storage/backup` (`TenantVongDoi`) [build]. Đó là bản phụ, không thay cho 6.8.

### 6.8 Backup UAT (Q6)
```
mkdir -p /var/lib/pgsql/backup && chown postgres:postgres /var/lib/pgsql/backup && chmod 700 /var/lib/pgsql/backup
vi /usr/local/bin/pg-backup-uat.sh
```
```
#!/bin/bash
set -euo pipefail
umask 077
cd /var/lib/pgsql
B=/var/lib/pgsql/backup
D=$B/$(date +%F)
USE=$(df --output=pcent /var/lib/pgsql | tail -1 | tr -dc 0-9)
[ "$USE" -lt 80 ] || { echo "disk ${USE}% >= 80%, bo qua backup"; exit 1; }
DBS=$(/usr/pgsql-17/bin/psql -XAtc "SELECT datname FROM pg_database WHERE NOT datistemplate AND datname <> 'postgres'")
[ -n "$DBS" ] || { echo "khong co DB"; exit 1; }
mkdir -p "$D"
/usr/pgsql-17/bin/pg_dumpall --globals-only --no-role-passwords > "$D/globals.sql"
for db in $DBS; do /usr/pgsql-17/bin/pg_dump -Fc -f "$D/$db.dump" "$db"; done
touch "$D/BACKUP_OK"
find "$B" -mindepth 1 -maxdepth 1 -type d -regextype posix-extended -regex '.*/[0-9]{4}-[0-9]{2}-[0-9]{2}' -mtime +6 -exec rm -rf {} +
```
- Chỉ xóa thư mục có tên dạng ngày (`YYYY-MM-DD`) cũ hơn 7 ngày. Bản dump "trước change" phải để ở thư mục có tên khác.
- Dừng nếu disk đã dùng từ 80%, vì dump làm đầy disk thì PG sẽ dừng do không ghi được WAL.
```
chmod 755 /usr/local/bin/pg-backup-uat.sh
sudo -iu postgres /usr/local/bin/pg-backup-uat.sh; echo "rc=$?"
ls -lh /var/lib/pgsql/backup/$(date +%F)/
echo '30 1 * * * postgres /usr/local/bin/pg-backup-uat.sh >> /var/lib/pgsql/backup/backup.log 2>&1' > /etc/cron.d/pg-backup-uat
chmod 644 /etc/cron.d/pg-backup-uat
```
Dùng `/etc/cron.d` thay cho `crontab -u postgres`, vì máy harden theo CIS có thể chỉ cho root dùng crontab. Muốn bỏ lịch thì xóa đúng file này.

**Kiểm:**
- `rc=0`; có `dwh_db.dump`, `globals.sql` và `BACKUP_OK`.
- Sau 6.7 có thêm `ucrm.dump`. Sau 7.11 có thêm một `U02_….dump` cho mỗi tenant.
- DB mẫu `u02_tpl_…` là template nên script bỏ qua. Mất thì dựng lại từ crm-root.
- **Restore thử** (ghi thời gian và kết quả vào CR):
  ```
  sudo -iu postgres
  createdb -T template0 -O dwh_app dwh_restore_test
  time /usr/pgsql-17/bin/pg_restore -d dwh_restore_test --exit-on-error /var/lib/pgsql/backup/<ngày>/dwh_db.dump; echo rc=$?
  psql -d dwh_restore_test -Atc 'SELECT count(*) FROM public."__EFMigrationsHistory"'
  dropdb dwh_restore_test
  exit
  ```
  Kết quả mong đợi: `rc=0` và `28`. Dùng `-T template0` để DB thử không mang sẵn extension của `template1` (6.7), giống DB gốc lúc dump.

  Sau 7.11, restore thử một tenant. Tên DB thử **không** được có dạng `U02_<32 hex>`, để không lẫn với DB tenant thật:
  ```
  sudo -iu postgres
  createdb -T template0 -O ucrm tenant_restore_test
  time /usr/pgsql-17/bin/pg_restore -d tenant_restore_test --exit-on-error /var/lib/pgsql/backup/<ngày>/U02_<…>.dump; echo rc=$?
  psql -d tenant_restore_test -Atc 'SELECT count(*) FROM _shared.schema_migrations'
  psql -d "U02_<…>" -Atc 'SELECT count(*) FROM _shared.schema_migrations'
  dropdb tenant_restore_test
  exit
  ```
  Kết quả mong đợi: `rc=0`; hai số đếm bằng nhau.

  Restore thử cả DB gốc, vì DB này chứa khóa DataProtection, sổ tenant và chuỗi kết nối shard:
  ```
  sudo -iu postgres
  createdb -T template0 -O ucrm ucrm_restore_test
  time /usr/pgsql-17/bin/pg_restore -d ucrm_restore_test --exit-on-error /var/lib/pgsql/backup/<ngày>/ucrm.dump; echo rc=$?
  psql -d ucrm_restore_test -Atc 'SELECT count(*) FROM _shared.schema_migrations'
  psql -d ucrm_restore_test -Atc 'SELECT count(*) FROM setting_root."U01_KhoaBaoVe"'
  dropdb ucrm_restore_test
  exit
  ```
  Kết quả mong đợi: `rc=0`, `31`, và số khóa lớn hơn 0 nếu BE đã start ít nhất một lần [SL].
- Sáng hôm sau: `ls /var/lib/pgsql/backup/` có thư mục ngày mới, kèm `BACKUP_OK`. Nếu SELinux enforcing thì chạy `ausearch -m AVC -ts today -c pg_dump`, không được có lỗi.

Giới hạn cần ghi vào CR và [[risk-register]]:
- Backup nằm cùng disk và cùng VM với data; RPO 24 giờ.
- IT revert snapshot thì bản backup cũng mất theo. Nhờ VietBank chép thư mục backup ra chỗ khác nếu có.
- Restore `globals.sql` xong phải đặt lại mật khẩu các role (`\password`), vì dump dùng `--no-role-passwords`.
  - `ucrm` phải đặt **đúng mật khẩu cũ** trong password manager, vì chuỗi kết nối shard trong `U01_ShardsNode` lưu mật khẩu này. Muốn đổi mật khẩu thì hỏi anh QuangBA cách cập nhật shard (#127).
- Extension cài ở `template1` (6.7 bước 1) không nằm trong bản dump nào. Dựng lại DB01 thì chạy lại phần `template1` của 6.7 bước 1 trước khi restore, và trước khi dựng lại DB mẫu.
- DB `ucrm` có hai thuộc tính mức DB: `search_path` (script khởi tạo đặt ở 6.7 bước 2) và `REVOKE CONNECT … FROM PUBLIC` (6.7 bước 1). `pg_restore` chỉ mang thuộc tính mức DB khi dùng `--create` [KTC]. `search_path` mức role `ucrm` thì nằm trong `globals.sql`. Thiếu `search_path` thì BE không thấy bảng root [repo DB].
  - Khôi phục thật khi DB `ucrm` chưa có, bằng `postgres`: `pg_restore --create --exit-on-error -d postgres /var/lib/pgsql/backup/<ngày>/ucrm.dump`.
  - Nếu đã tạo DB trước (`createdb -T template0 -O ucrm ucrm`): restore xong chạy thêm `ALTER DATABASE ucrm SET search_path = setting_root, public;` và `REVOKE CONNECT ON DATABASE ucrm FROM PUBLIC;`.
- `ucrm.dump` chứa khóa DataProtection (bảng `U01_KhoaBaoVe`) và chuỗi kết nối shard, nên phải giữ như secret. Thư mục backup đã để quyền 700.

## 7. App01

### 7.1 User và thư mục
```
useradd -r -m -d /home/ucrm -s /sbin/nologin ucrm
useradd -r -m -d /home/dwh -s /sbin/nologin dwh
mkdir -p /u01/ucrm/logs /u01/ucrm/storage /u01/dwh/logs /u01/dwh/uploads
chmod 755 /u01 /u01/ucrm /u01/dwh
chown ucrm:ucrm /u01/ucrm/logs /u01/ucrm/storage
chown dwh:dwh /u01/dwh/logs /u01/dwh/uploads
chmod 750 /u01/ucrm/logs /u01/ucrm/storage /u01/dwh/logs /u01/dwh/uploads
```
- **Không** tạo trước `be`, `fe`, `fe-root`, `fe-tenant`. Bước 7.5 dùng `mv` để đổi tên thư mục giải nén thành các tên này; nếu đích đã có, `mv` sẽ chuyển vào **bên trong** đích.
- Cả hai BE lưu key ring DataProtection trong DB [dll], nên không cần backup `~/.aspnet` của hai user:
  - uCRM: bảng `setting_root."U01_KhoaBaoVe"`.
  - DWH 1.0.7: `AddSharedDataProtectionKeys`, migration `AddDataProtectionKeys`.
- `/u01/ucrm/storage` chứa file người dùng upload, và bản sao lưu tenant do BE tự tạo (`storage/backup`). Bản build mặc định để `/tmp/ucrm-storage`. Với `PrivateTmp=yes` của systemd, thư mục đó mất sau mỗi lần restart, nên phải đổi ở 7.6b [build].

### 7.2 Gói OS và Nginx
```
rpm --import /opt/bundle/keys/PGDG-RPM-GPG-KEY-RHEL
rpm -K /opt/bundle/rpms/pgdg/postgresql17-libs-*.rpm /opt/bundle/rpms/pgdg/postgresql17-1*.rpm | grep -v 'digests signatures OK'
dnfo install libicu krb5-libs openssl-libs zlib libstdc++ /opt/bundle/rpms/nginx/*.rpm /opt/bundle/rpms/pgdg/postgresql17-libs-*.rpm /opt/bundle/rpms/pgdg/postgresql17-1*.rpm
dnf history list | head -2
/usr/pgsql-17/bin/pg_dump --version
```
**Kiểm:** `rpm -K` không in ra gì; `nginx -v` chạy được; `pg_dump` ra `17.10`.

- App01 chỉ cần client PostgreSQL 17 (`postgresql17` và `postgresql17-libs`), không cài server. BE uCRM gọi `pg_dump`/`pg_restore` để sao lưu và nhân bản tenant, có dùng `--exclude-extension` (chỉ có từ PG 17). Thiếu client thì log báo `THIEU_PG_DUMP` [dll].
- Mẫu `postgresql17-1*.rpm` khớp gói `postgresql17-17.10-…`, không khớp `-libs`, `-server`, `-contrib`.
- `jq` (dùng ở 7.6a) đã cài ở 4.4.

**Nếu dùng Nginx của RHEL (2b):** cài bằng `dnfo module enable nginx:1.24` rồi `dnfo install nginx`. Bản này khác bản nginx.org ở 3 chỗ:
- Không có `conf.d/default.conf`. Server mặc định nằm trong `/etc/nginx/nginx.conf` và nghe cổng 80: phải comment khối `server { listen 80 … }` đó.
- Ở 7.10, dùng `listen 443 ssl http2;` thay cho `http2 on;`. Cú pháp `http2 on` cần Nginx từ 1.25.1 trở lên [KTC].
- Bỏ lệnh `mv default.conf` ở 7.10.

### 7.3 Redis
**Cách ưu tiên (repo RHEL):**
```
dnfo module enable redis:7
dnfo install redis
dnf module list redis
```
**Kiểm:** stream `7` có dấu `[e]`; `rpm -q redis` ra bản 7.x.

**Nếu dùng remi (3b):** `dnfo install /opt/bundle/rpms/redis/*.rpm`. Nếu lệnh báo lỗi modular thì dừng và báo; không tắt kiểm tra module.

Sinh mật khẩu ngay trên máy, ghi vào file, không hiện ra màn hình:
```
( umask 077; printf 'requirepass %s\n' "$(openssl rand -hex 24)" > /etc/redis/auth.conf )
chown redis:redis /etc/redis/auth.conf
chmod 640 /etc/redis/auth.conf
echo 'include /etc/redis/auth.conf' >> /etc/redis/redis.conf
restorecon -v /etc/redis/auth.conf
grep -E '^(bind|protected-mode|port)' /etc/redis/redis.conf
systemctl enable --now redis
RP=$(awk '{print $2}' /etc/redis/auth.conf)
REDISCLI_AUTH="$RP" redis-cli ping
```
**Kiểm:**
- `bind 127.0.0.1 -::1`, `protected-mode yes`, `port 6379`.
- `ping` trả `PONG`.

Giữ biến `$RP` cho bước 7.6 và 7.7b; xong thì `unset RP`. Lỡ thoát phiên thì đọc lại bằng lệnh `RP=$(awk …)` ở trên.

BE uCRM 5.1.0 kết nối Redis bằng chuỗi `Redis:ConnectionString` thường, **không dùng Sentinel** [build]. Redis giữ hàng đợi Hangfire, backplane SignalR, cache và khóa lease của job (bản 5.0.9 chuyển từ advisory lock của PG sang Redis) [build, dll]. Kiểm chính sách bộ nhớ và lưu đĩa:
```
REDISCLI_AUTH="$RP" redis-cli config get maxmemory-policy
REDISCLI_AUTH="$RP" redis-cli config get save
REDISCLI_AUTH="$RP" redis-cli config get appendonly
```
**Kiểm:**
- `maxmemory-policy` là `noeviction` (mặc định). Không đổi sang `allkeys-lru`: khi đầy bộ nhớ, Redis sẽ xóa key và làm mất job Hangfire cùng khóa lease.
- `save` không rỗng (mặc định `3600 1 300 100 60 10000`), để job còn lại sau khi Redis restart.
- `appendonly` để mặc định `no` ở UAT.

### 7.4 ASP.NET Core runtime 8.0.34 (chỉ cho DWH)
BE uCRM 5.1.0 mang theo runtime .NET 10.0.15 trong thư mục app (self-contained) [build], nên không dùng runtime này.
```
mkdir -p /usr/share/dotnet
chmod 755 /usr/share/dotnet
tar --no-same-owner -xzf /opt/bundle/runtime/aspnetcore-runtime-8.0.34-linux-x64.tar.gz -C /usr/share/dotnet
ln -s /usr/share/dotnet/dotnet /usr/bin/dotnet
semanage fcontext -a -t bin_t '/usr/share/dotnet/dotnet'
restorecon -v /usr/share/dotnet/dotnet
```
`--no-same-owner`: file giải nén thuộc root, không giữ uid/gid ghi trong file tar.

Nếu fapolicyd đang `active` thì phải trust **trước** khi chạy `dotnet` [KTC]:
```
fapolicyd-cli --file add /usr/share/dotnet/ --trust-file dotnet
fapolicyd-cli --update
```
```
dotnet --list-runtimes
```
**Kiểm:** có `Microsoft.AspNetCore.App 8.0.34` và `Microsoft.NETCore.App 8.0.34`.

**Nếu dùng RPM `aspnetcore-runtime-8.0` của RHEL (4b):** bỏ bước này. ExecStart dùng `/usr/bin/dotnet` và bỏ dòng `DOTNET_ROOT`.

### 7.5 Triển khai file ứng dụng
Giải nén thẳng vào đích. Không chép từ `/tmp`, vì `cp -a` giữ nguyên nhãn SELinux `user_tmp_t` và mode của thư mục tạm. Làm lần lượt a → f; bước f (SELinux) phải xong trước 7.6. Các lệnh `mv` có `-T`: khi làm lại mà thư mục đích đã có, `mv` báo lỗi thay vì lồng thư mục mới vào bên trong.

**a. BE DWH:**
```
cd /opt/bundle
unzip -q dwh/be/si_dwh_be-v1.0.7.zip -d /u01/dwh/
ls /u01/dwh/si_dwh_be-v1.0.7/CrmSystem.Api.dll
mv -T /u01/dwh/si_dwh_be-v1.0.7 /u01/dwh/be
ls /u01/dwh/be/appsettings*.json
```
**Kiểm:** chỉ có `appsettings.json`.
- Nếu còn `appsettings.Development.json` thì bản build chưa được sửa (#111): dừng và báo, không tự xóa.
- Bản `si_dwh_be-v1.0.7.zip` hiện có (03/12) **vẫn còn** file này.
```
mkdir -p /u01/dwh/be/emails
chown -R root:dwh /u01/dwh/be
chmod -R u=rwX,g=rX,o= /u01/dwh/be
chown dwh:dwh /u01/dwh/be/emails
chmod 750 /u01/dwh/be/emails
sudo -u dwh test -r /u01/dwh/be/CrmSystem.Api.dll && echo DWH-READ-OK
```
**Kiểm:** có `DWH-READ-OK`.

**b. FE DWH** (`si_dwh_fe-57eb3005.zip`; mọi file nằm trong `basebs-fe-dwh/dist/`) [build]:
```
unzip -q dwh/fe/si_dwh_fe-57eb3005.zip -d /u01/dwh/fe-new
mv -T /u01/dwh/fe-new/basebs-fe-dwh/dist /u01/dwh/fe
rmdir /u01/dwh/fe-new/basebs-fe-dwh /u01/dwh/fe-new
ls /u01/dwh/fe/index.html /u01/dwh/fe/config.js
grep -rhoE 'https://[a-z0-9.-]+/dwh_be' /u01/dwh/fe/assets | sort -u
```
**Kiểm:** có `index.html` và `config.js`; `grep` ra đúng một dòng `https://callcenter-uat.vietbank.com.vn/dwh_be` [build].

Nếu domain UAT khác thì **không cần build lại FE DWH**. Thêm dòng dưới vào cuối `/u01/dwh/fe/config.js` rồi tải lại trang (Nginx trả file này với `Cache-Control: no-store`, 7.10):
```
window.__DWH_CONFIG__.apiUrl = "https://<domain UAT>/dwh_be";
```

**c. BE uCRM** (`si_ai_ucrm_be-v5.1.0.zip`; self-contained, file chạy là `Host`) [build]:
```
unzip -q ucrm/be/si_ai_ucrm_be-v5.1.0.zip -d /u01/ucrm/
ls -l /u01/ucrm/si_ai_ucrm_be-v5.1.0/Host /u01/ucrm/si_ai_ucrm_be-v5.1.0/Scripts/DefaultTemplate.sql
mv -T /u01/ucrm/si_ai_ucrm_be-v5.1.0 /u01/ucrm/be
chown -R root:ucrm /u01/ucrm/be
chmod -R u=rwX,g=rX,o= /u01/ucrm/be
chown root:root /u01/ucrm/be/appsettings.Development.json
chmod 600 /u01/ucrm/be/appsettings.Development.json
sudo -u ucrm test -x /u01/ucrm/be/Host && echo UCRM-EXEC-OK
```
- `Host` và `createdump` trong zip có mode 755, nên `chmod` với `X` giữ được quyền chạy.
- `Scripts/DefaultTemplate.sql` phải nằm cạnh `Host`, vì BE đọc file này khi dựng DB mẫu [dll].
- `appsettings.Development.json` chứa connection string dev kèm mật khẩu.
  - Ở Production file này không được nạp [dll].
  - Để quyền 600 cho root, nên user `ucrm` cũng không đọc được.
  - Không xóa, vì đây là bản đã gửi quét (2.3).

**Kiểm:** có `UCRM-EXEC-OK`.

**d. FE uCRM** (`si_ai_ucrm_fe-1822c0e9.zip`): `apps/crm-app/dist` là FE tenant, `apps/crm-root/dist` là FE root [build].
```
unzip -q ucrm/fe/si_ai_ucrm_fe-1822c0e9.zip -d /u01/ucrm/fe-new
mv -T /u01/ucrm/fe-new/basebs-fe-ai-unify-crm/apps/crm-app/dist /u01/ucrm/fe-tenant
mv -T /u01/ucrm/fe-new/basebs-fe-ai-unify-crm/apps/crm-root/dist /u01/ucrm/fe-root
find /u01/ucrm/fe-new -depth -type d -empty -delete
test -e /u01/ucrm/fe-new && echo CON-SOT || echo FE-NEW-OK
grep -rhoE 'https://[a-z0-9.-]+/ucrm-be' /u01/ucrm/fe-tenant /u01/ucrm/fe-root | sort -u
grep -hvE '^[[:space:]]*(#|add_header |$)' /u01/ucrm/fe-tenant/_nginx/bao-mat.conf /u01/ucrm/fe-root/_nginx/bao-mat.conf
cd /root
```
**Kiểm:**
- Ra `FE-NEW-OK`. Nếu ra `CON-SOT` thì xem trong `/u01/ucrm/fe-new` còn gì, rồi báo.
- `grep` thứ nhất ra đúng một dòng `https://<domain UAT>/ucrm-be`.
  - FE uCRM **không có** file cấu hình lúc chạy.
  - Nếu domain khác thì phải build lại FE (#108): dừng và báo.
- `grep` thứ hai **không in ra gì**.
  - Nginx sẽ `include` file `bao-mat.conf` đi theo bản build (7.10), nên file chỉ được chứa dòng `add_header`.
  - Mỗi lần nâng cấp FE phải chạy lại lệnh này.

**e. fapolicyd** (chỉ khi `active`). Trust thư mục app **trước** khi chạy, và trust lại sau mỗi lần nâng cấp [KTC]:
```
fapolicyd-cli --file add /u01/dwh/be/ --trust-file dwh
fapolicyd-cli --file add /u01/ucrm/be/ --trust-file ucrm
fapolicyd-cli --update
```
BE DWH có thư viện native (`runtimes/linux-x64/native/*.so`). BE uCRM mang theo cả runtime .NET (`Host`, `libcoreclr.so`…).

**f. Quyền FE và SELinux** (trước 7.6, vì systemd cần nhãn đúng mới chạy được `Host`):
```
chown -R root:root /u01/dwh/fe /u01/ucrm/fe-root /u01/ucrm/fe-tenant
chmod -R u=rwX,go=rX /u01/dwh/fe /u01/ucrm/fe-root /u01/ucrm/fe-tenant
semanage fcontext -a -t usr_t '/u01(/.*)?'
semanage fcontext -a -t httpd_sys_content_t '/u01/dwh/fe(/.*)?'
semanage fcontext -a -t httpd_sys_content_t '/u01/ucrm/fe-(root|tenant)(/.*)?'
semanage fcontext -a -t bin_t '/u01/ucrm/be/(Host|createdump)'
restorecon -R /u01
ls -Zd /u01 /u01/dwh/fe /u01/ucrm/fe-root /u01/ucrm/fe-tenant /u01/ucrm/be/Host /u01/ucrm/storage
```
- `/u01` gắn nhãn `usr_t` để Nginx đi qua được (mặc định là `default_t`).
- Khi nhiều rule local cùng khớp, rule nào thắng phụ thuộc thứ tự thêm, không theo độ cụ thể [KTC, kiểm ở LAB]. Vì vậy thêm `/u01(/.*)?` trước 3 rule cụ thể.
  - Nếu `ls -Zd` ra sai nhãn: `semanage fcontext -d` cả 4 rule, thêm lại 3 rule cụ thể **trước**, `/u01(/.*)?` sau, rồi `restorecon -R /u01` và kiểm lại.
  - Ghi thứ tự đúng vào runbook sau khi diễn tập ở LAB.
- `Host` gắn `bin_t` để systemd chạy được và chuyển sang domain `unconfined_service_t` [KTC, kiểm ở diễn tập].
- BE DWH chạy qua `/usr/share/dotnet/dotnet`, đã gắn `bin_t` ở 7.4.

**Kiểm:**
- `/u01` và `/u01/ucrm/storage` là `usr_t`.
- 3 thư mục FE là `httpd_sys_content_t`.
- `Host` là `bin_t`.

### 7.6 BE uCRM (`Host`, cổng 8888)
**Điều kiện:** đã xong 6.7 bước 1 và 2, 7.3 (Redis) và 7.5 (file, fapolicyd, SELinux). Script khởi tạo DB gốc (6.7 bước 2) phải chạy **trước** lần start đầu của BE. README không ghi thẳng câu này, nhưng hãng đã thử "nạp vào DB trống", và đầu script ghi "tạo một database rỗng rồi chạy tệp này" [TL, SL]. Chưa chạy bước 2 thì chưa start BE: trên DB trống, thứ tự `EnsureSchema` và migration chưa được diễn tập, và chưa có tài khoản root.

Cổng 8888 lấy theo tài liệu Kha. Bản build không cố định cổng; `ASPNETCORE_URLS` quyết định [build].

**a. Xóa giá trị mẫu trong `appsettings.json`:**
```
cd /u01/ucrm/be
cp -a appsettings.json appsettings.json.orig
chmod 600 appsettings.json.orig
jq '.ServiceKey.ApiSecretKey = ""
  | .ServiceKey.TokenSecretKey = ""
  | .ServiceKey.RefreshTokenKey = ""
  | .Postgres.DefaultConnection = ""
  | .InternetForm.Turnstile.SiteKey = ""
  | .InternetForm.Turnstile.SecretKey = ""
  | .Integration.ChotDiaChi.HostChoPhepHttp = ""
  | .Integration.ChotDiaChi.HostChoPhepMangNoiBo = ""' appsettings.json.orig > appsettings.json.new
jq -e . appsettings.json.new > /dev/null && echo JSON-OK
mv appsettings.json.new appsettings.json
chown root:ucrm appsettings.json
chmod 640 appsettings.json
restorecon -v appsettings.json
grep -noiE '"[A-Za-z]*(password|secret|key)"[[:space:]]*:[[:space:]]*"[^"]+"' appsettings.json | grep -viE '"(Url|//|_comment)'
jq -r '.Postgres.DefaultConnection' appsettings.json
cd /root
```
**Kiểm:** ra `JSON-OK`; `grep` không in ra dòng nào; `jq -r` ra một dòng trống.

- Ba khóa `ServiceKey` và mật khẩu trong `Postgres.DefaultConnection` là giá trị dev có sẵn trong bản build.
  - Xóa đi để khi env thiếu thì BE báo lỗi, thay vì âm thầm dùng khóa ai cũng biết.
  - Từ 5.0.6, BE báo lỗi khi thiếu khóa ký [build].
- Hai khóa Turnstile là khóa thử công khai của Cloudflare, không phải secret. Internet Form không chạy khi offline (5.1), nên xóa luôn cho sạch.
- Hai khóa `Integration.ChotDiaChi.HostChoPhep…` mặc định là `stub-doitac;ucrm-fakeapi` [build]. Đây là host giả chỉ có trên máy dev, nhưng vẫn được miễn chặn `http` và IP nội bộ. Xóa đi, để chỉ còn host khai ở bước b. Kiểm ở LAB rằng BE nhận chuỗi rỗng.
- Các giá trị còn lại được ghi đè bằng env (bước b). Không khóa nào cần sửa là mảng.
- Bộ lọc `grep -viE '"(Url|//|_comment)'` bỏ qua các khóa URL đặt lại mật khẩu và các dòng chú thích.

**b. File env:**
```
mkdir -p /etc/ucrm && chmod 700 /etc/ucrm
( umask 077; touch /etc/ucrm/ucrm-be.env )
vi /etc/ucrm/ucrm-be.env
```
Nội dung (thay `<domain UAT>`):
```
ASPNETCORE_ENVIRONMENT=Production
ASPNETCORE_URLS=http://127.0.0.1:8888
PATH=/usr/pgsql-17/bin:/usr/local/bin:/usr/bin
MonolithHttp__Host=http://127.0.0.1:8888
Global__CORS=https://<domain UAT>
Global__UrlFrontendChangePassword=https://<domain UAT>/ucrm-tenant/reset-password
Global__UrlFrontendRootResetPassword=https://<domain UAT>/ucrm-root/reset-password
ServiceKey__InteractionDomain=https://<domain UAT>/ucrm-be
FileManagement__StoragePath=/u01/ucrm/storage
Serilog__WriteTo__1__Args__path=/u01/ucrm/logs/log-.txt
AuditLog__TrustedProxies=127.0.0.1
Migrations__Enabled=true
```
Ý nghĩa [build, dll]:
- `MonolithHttp__Host`: địa chỉ BE gọi vòng lại chính nó. Mặc định `localhost:8080` là sai cổng.
- `PATH`: để BE tìm thấy `pg_dump` 17 (7.2).
- Hai dòng `Url…`: link trong email quên mật khẩu, đi theo đường `/ucrm-tenant/` và `/ucrm-root/` của Nginx. Tên trang `reset-password` lấy theo giá trị mặc định `http://localhost:5173/reset-password` và `http://localhost:5174/reset-password` [build].
- `ServiceKey__InteractionDomain`: gốc tuyệt đối của BE nhìn từ ngoài, không kèm tiền tố module. Dùng làm `redirect_uri` cho OAuth hộp thư; tính năng này không chạy khi offline.
- `Serilog__WriteTo__1`: phần tử thứ hai của mảng `WriteTo` là sink File. Phần tử thứ nhất là Console (JSON), đi vào journald.
- `AuditLog__TrustedProxies`: IP của Nginx. Thiếu dòng này thì không giới hạn được số lần đăng nhập sai, vì BE không biết IP thật của client.
- `Migrations__Enabled=true`: tự áp migration lúc start (Q10). Không khai `Migrations:ConnectionString` thì migration dùng `Postgres:DefaultConnection`.

Thêm secret (không hiện ra màn hình). Ở `read -rs UP`, dán mật khẩu `ucrm` (giống 6.7) rồi Enter. Dòng thứ hai phải ra `BIEN-OK`:
```
read -rs UP; echo
[ -n "$UP" ] && [ -n "$RP" ] && [ -n "$DB01_IP" ] && echo BIEN-OK
```
Không ra `BIEN-OK` thì **dừng**, chưa ghi gì vào file: chạy `source /root/uat.env`, đọc lại `RP` (lệnh `RP=$(awk …)` ở 7.3), rồi `read` lại. Có `BIEN-OK` thì gõ tiếp:
```
(
umask 077
F=/etc/ucrm/ucrm-be.env
printf 'Postgres__DefaultConnection=Host=%s;Port=5432;Database=ucrm;Username=ucrm;Password=%s;SSL Mode=Require;Maximum Pool Size=30\n' "$DB01_IP" "$UP" >> $F
printf 'Redis__ConnectionString=127.0.0.1:6379,password=%s,abortConnect=false\n' "$RP" >> $F
printf 'ServiceKey__TokenSecretKey=%s\n' "$(openssl rand -base64 48)" >> $F
printf 'ServiceKey__RefreshTokenKey=%s\n' "$(openssl rand -base64 48)" >> $F
printf 'ServiceKey__ApiSecretKey=%s\n' "$(openssl rand -hex 32)" >> $F
printf 'ConfigPackage__SigningKey=%s\n' "$(openssl rand -base64 48)" >> $F
printf 'AdminApi__Token=%s\n' "$(openssl rand -hex 32)" >> $F
)
unset UP
ls -l /etc/ucrm/ucrm-be.env
grep -c . /etc/ucrm/ucrm-be.env
awk -F= '$2=="" {print NR": "$1}' /etc/ucrm/ucrm-be.env
grep -cE '=[;,]|<' /etc/ucrm/ucrm-be.env
```
**Kiểm:** quyền `-rw-------`, chủ `root root`; `grep -c` ra `19`; `awk` không in ra gì; `grep -cE` ra `0`.
- `awk` bắt dòng có giá trị trống (`KHOA=`).
- `grep -cE` bắt giá trị trống nằm giữa chuỗi kết nối (`Host=;`, `Password=;`, `password=,`), và chỗ `<domain UAT>` chưa thay.

Ghi chú:
- `ServiceKey__ApiSecretKey` là khóa dịch vụ (`API_SECRET_KEY`). Nếu hệ thống ngoài (IC, IBOX, CTI) gọi API uCRM bằng khóa này thì chuyển qua password manager, không gửi qua chat hay email.
- `ConfigPackage__SigningKey` dùng để ký gói cấu hình. Muốn nhập gói cấu hình làm trên LAB thì có thể phải dùng đúng khóa của LAB (#127).
- `AdminApi__Token` bảo vệ các route `/_admin/…`. Nginx vẫn chặn các route này từ ngoài (7.10).
- Không thêm `ShardsNode__MaHoaMatKhau` ở lần start đầu (xem ghi chú 6.7).
- **Tích hợp gọi ra** (node Gọi API của workflow, đồng bộ theo lịch) mặc định **chặn** IP nội bộ và `http` [build].
  - Khi có danh sách host IC, IBOX (#103) thì thêm hai dòng dưới. Giá trị là **một chuỗi** phân cách bằng `;`, không phải mảng:
    ```
    Integration__ChotDiaChi__HostChoPhepMangNoiBo=<host1>;<host2>
    Integration__ChotDiaChi__HostChoPhepHttp=<host chỉ có http>
    ```
  - Lần thử tích hợp đầu có thể bật `Integration__ChotDiaChi__ChiCanhBao=true` để đọc vi phạm từ log, rồi tắt. Ghi vào CR.
- Hệ thống nội bộ dùng chứng chỉ tự ký thì cần `Tls__ChapNhanChungChiTuKy=true`, vì mặc định BE kiểm chứng chỉ [build]. Chỉ bật khi thật cần, và ghi vào CR.

**c. Unit systemd:**
```
vi /etc/systemd/system/ucrm-be.service
```
```
[Unit]
Description=uCRM BE 5.1.0 (Host, .NET 10 self-contained)
After=network-online.target redis.service
Wants=network-online.target redis.service
StartLimitIntervalSec=600
StartLimitBurst=5

[Service]
Type=simple
User=ucrm
Group=ucrm
WorkingDirectory=/u01/ucrm/be
EnvironmentFile=/etc/ucrm/ucrm-be.env
ExecStart=/u01/ucrm/be/Host
Restart=always
RestartSec=10
KillSignal=SIGINT
TimeoutStopSec=30
LimitNOFILE=65535
MemoryMax=4G
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=full
SyslogIdentifier=ucrm-be

[Install]
WantedBy=multi-user.target
```
- `WorkingDirectory` phải là thư mục chứa `appsettings.json` và `Scripts/` [KTC].
- `MemoryMax=4G`: .NET tự giới hạn heap theo cgroup, mặc định 75% của `MemoryMax` [KTC]. Bản build bật Server GC [build].
- Không đặt `CPUQuota` cho uCRM, vì đây là dịch vụ chính trên máy.
- `StartLimitIntervalSec=600`, `StartLimitBurst=5`: lỗi 5 lần trong 10 phút thì systemd dừng hẳn. Không có hai dòng này thì BE chạy lại migration mỗi 10 giây mãi mãi (`Migrations:FailFast` đang bật). Sửa xong lỗi thì `systemctl reset-failed ucrm-be` rồi start lại.
- `NoNewPrivileges=yes`: systemd chuyển `init_t` sang `unconfined_service_t` cần quyền `nnp_transition` trong policy [KTC, kiểm ở LAB]. Nếu start lỗi `203/EXEC` kèm AVC `nnp_transition` thì bỏ dòng này và ghi vào CR.

**d. Chạy và kiểm:**
```
systemd-analyze verify /etc/systemd/system/ucrm-be.service
systemctl daemon-reload
systemctl enable --now ucrm-be
```
Chờ khoảng 30 giây, rồi:
```
journalctl -u ucrm-be --since "-3min" --no-pager | tail -30
grep -hE '\[Migration\]|\[Shard\]|\[P7-A2\]|EnsureSchema|ProcGuard|SecretGuard|TrustedProxies|SigningKey|AdminAuth|CREATEDB|Chromium|RendererPath' /u01/ucrm/logs/log-*.txt | tail -40
```
**Kiểm:**
- `systemctl is-active ucrm-be` ra `active`; `systemctl show -p NRestarts ucrm-be` ra `NRestarts=0`.
- Log có `[Migration] Không có migration mới (31 đã áp)` [TL: README repo DB], và **không** có `Áp migration lúc startup THẤT BẠI` hay `ĐÃ áp nhưng checksum KHÁC` [dll].
  - Thấy `[Migration] APPLY V…` ở DB gốc, hoặc báo lệch checksum: script ở 6.7 bước 2 chưa chạy, hoặc không khớp BE.
  - Khi đó dừng lại, ghi lỗi vào CR và hỏi anh QuangBA. Không tự đổi cấu hình để né.
- Lần start đầu, log có `[Shard] Da tu dang ky shard … user="ucrm"` [dll]. Sink File in tham số chuỗi trong dấu nháy kép [build]. Sau đó làm 6.7 bước 3.
- Log có `[SettingRoot] EnsureSchema: du … bo qua sinh script` [dll]; README gọi là "đủ bảng/index" [TL].
  - Thấy `EnsureSchema: thieu … -> chay script day du`, hoặc `created=…` khác 0: schema của script khác model của BE [dll]. Ghi vào CR và báo.
  - `failed` khác 0 thì xem các dòng `DDL stmt failed` và báo.
- Log có dòng `[AuthPermissionProcGuard] OK — … là bản thật` [dll].
- **Không** có `Từ chối khởi động` của `AuthPermissionProcGuard` hay `SecretGuard` [dll].
  - `AuthPermissionProcGuard`: proc phân quyền còn là STUB dev, hoặc chưa có. Script ở 6.7 bước 2 đã tạo bản thật. Vậy lỗi này nghĩa là script chưa chạy, hoặc còn một bản STUB ở schema khác có `oid` nhỏ hơn. Chạy câu kiểm proc ở 6.7 bước 3, rồi báo anh QuangBA. **Không** đổi `ASPNETCORE_ENVIRONMENT` để né lỗi này: guard xét theo môi trường [dll], mà proc STUB thì cho mọi kiểm tra quyền đều qua.
  - `SecretGuard`: có khóa quá ngắn; dòng log ghi tên khóa và độ dài tối thiểu. Khóa sinh ở 7.6b dài 64 ký tự.
- Không có các dòng `KHONG co quyen CREATEDB`, `chua khai AuditLog:TrustedProxies`, `Chua khai SigningKey`, `AdminApi:Token not configured`.
  - Nếu vẫn có `chua khai AuditLog:TrustedProxies` thì có thể khóa này là mảng. Đổi dòng trong env thành `AuditLog__TrustedProxies__0=127.0.0.1`, restart rồi kiểm lại (#127).
- Cảnh báo chấp nhận được ở UAT:
  - Lỗi không kết nối được Consul `localhost:8500`: README repo DB ghi lỗi này cũng có ở máy test, vì không dùng Consul [TL]. Vẫn hỏi anh QuangBA có nên đổi `Consul:AddressDiscovery` không (#127).
  - Không tìm thấy Chromium: PDF chuyển sang HTML (Q11).
  - `RendererPath` rỗng: không phục vụ mã nhúng Internet Form.
- Health:
  ```
  curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8888/health/live
  curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8888/health/ready
  ```
  Cả hai ra `200`. `/health/ready` kiểm cả schema DB [build]; ra `503` thì xem log, thường do thiếu bước ở 6.7.
- `ss -ltnp | grep -w 8888` chỉ thấy `127.0.0.1:8888`.
- `ps -eZ | grep -w Host` thấy `unconfined_service_t`.
- `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8888/swagger/index.html` nên ra `404`. Ra `200` thì ghi vào CR; Nginx vẫn chặn đường này từ ngoài (7.10).
- Nếu SELinux enforcing hoặc fapolicyd đang bật: `ausearch -m AVC,USER_AVC,FANOTIFY -ts recent` không có lỗi mới.

### 7.7 BE DWH (`CrmSystem.Api`)
Giá trị đề xuất, chờ anh QuangBA xác nhận (#112):
- Cổng `8890`.
- `CrmConnection` cũng trỏ `dwh_db`, giống `appsettings.json` mẫu.

**a. Sửa `appsettings.json` (sửa xong thì file không còn secret):**
```
cp -a /u01/dwh/be/appsettings.json /u01/dwh/be/appsettings.json.orig
chmod 600 /u01/dwh/be/appsettings.json.orig
vi /u01/dwh/be/appsettings.json
```
Sửa 4 chỗ:
- Khối `Cors.AllowedOrigins`: thay cả danh sách bằng `[ "https://<domain UAT>" ]`. Bản mẫu đang có localhost và IP LAB `172.23.90.188`.
- Khối `SecurityHeaders.ConnectSources`: thay bằng `[ "https://<domain UAT>" ]`.
- `JwtSettings.Secret`: đổi giá trị thành `""`. Giá trị thật sẽ lấy từ env.
- `EmailSettings.SmtpPassword`: đổi giá trị thành `""`.

```
python3 -m json.tool /u01/dwh/be/appsettings.json > /dev/null && echo JSON-OK
grep -noiE '"[A-Za-z]*(password|secret|key)"[[:space:]]*:[[:space:]]*"[^"]+"' /u01/dwh/be/appsettings.json
```
**Kiểm:** ra `JSON-OK`; lệnh `grep` không in ra dòng nào.

Phải sửa trực tiếp trong file, vì biến môi trường chỉ ghi đè được **từng phần tử mảng theo chỉ số** (`__0`). Các phần tử còn lại trong file mẫu vẫn có hiệu lực [KTC].

**b. File env:**
```
mkdir -p /etc/dwh && chmod 700 /etc/dwh
( umask 077; touch /etc/dwh/dwh-be.env )
vi /etc/dwh/dwh-be.env
```
Nội dung (thay `<domain UAT>`):
```
ASPNETCORE_ENVIRONMENT=Production
ASPNETCORE_URLS=http://127.0.0.1:8890
DOTNET_ROOT=/usr/share/dotnet
App__PublicBaseUrl=https://<domain UAT>/dwh_tenant
Webhook__PublicBaseUrl=https://<domain UAT>/dwh_be
FileImport__UploadRoot=/u01/dwh/uploads
Serilog__WriteTo__1__Args__path=/u01/dwh/logs/dwh-.log
```
Thêm secret (không hiện ra màn hình). Ở `read -rs DP`, dán mật khẩu `dwh_app` (giống bước 6.6) rồi Enter. Dòng thứ hai phải ra `BIEN-OK`; không ra thì xử lý như 7.6b:
```
read -rs DP; echo
[ -n "$DP" ] && [ -n "$RP" ] && [ -n "$DB01_IP" ] && echo BIEN-OK
```
```
(
umask 077
CS="Host=${DB01_IP};Port=5432;Database=dwh_db;Username=dwh_app;Password=${DP};SSL Mode=Require;Maximum Pool Size=30"
for k in DefaultConnection DataWarehouse CrmConnection DwhConnection; do printf 'ConnectionStrings__%s=%s\n' "$k" "$CS" >> /etc/dwh/dwh-be.env; done
printf 'ConnectionStrings__Redis=127.0.0.1:6379,password=%s,abortConnect=false\n' "$RP" >> /etc/dwh/dwh-be.env
printf 'JwtSettings__Secret=%s\n' "$(openssl rand -base64 48)" >> /etc/dwh/dwh-be.env
printf 'Security__CurrentKeyId=uat1\n' >> /etc/dwh/dwh-be.env
printf 'Security__Keys__uat1=%s\n' "$(openssl rand -base64 32)" >> /etc/dwh/dwh-be.env
)
unset DP
ls -l /etc/dwh/dwh-be.env
grep -c '^ConnectionStrings__' /etc/dwh/dwh-be.env
awk -F= '$2=="" {print NR": "$1}' /etc/dwh/dwh-be.env
grep -cE '=[;,]|<' /etc/dwh/dwh-be.env
```
**Kiểm:** quyền `-rw-------`, chủ `root root`; `grep -c` ra `5`; `awk` không in ra gì; `grep -cE` ra `0`.

Ghi chú:
- File env chỉ cần root đọc, vì systemd (PID 1) đọc `EnvironmentFile` bằng quyền root rồi mới chuyển sang user `dwh`.
- **Khóa mã hóa** [dll]: bản 1.0.7 dùng keyring `Security:CurrentKeyId` + `Security:Keys:<id>` (32 byte ngẫu nhiên, Base64). `Security:EncryptionKey` là khóa cũ (legacy). Khóa này mã hóa mật khẩu nguồn/đích mà người dùng khai trong DWH.
  - Mất khóa thì phải khai lại các mật khẩu đó. Với UAT thì chấp nhận được; với PROD phải lưu khóa vào password manager.
  - Định dạng khóa cần anh QuangBA xác nhận (#112).
- `openssl rand -base64 48` cho ra đúng 64 ký tự trên một dòng. **Không** tăng số byte, vì openssl sẽ xuống dòng và làm hỏng file env.
- `ConnectionStrings__Redis`: DWH đang để `Cache:UseRedis=false`, nhưng có cấu hình SignalR Redis backplane [dll]. Đặt sẵn mật khẩu để không gặp lỗi `NOAUTH`.
- `EmailSettings.Provider=FileBased`: email đặt lại mật khẩu và email báo cáo chỉ được ghi ra thư mục `emails/`, không gửi thật. Ghi rõ điều này vào CR.
- DWH có cơ chế `OutboundNetworkGuard` [dll], có thể chặn kết nối ra IP private (MongoDB 10.x). Nếu bị chặn thì hỏi anh QuangBA cách khai ngoại lệ (#112).

**c. Unit systemd:**
```
vi /etc/systemd/system/dwh-be.service
```
```
[Unit]
Description=DWH BE CrmSystem.Api 1.0.7
After=network-online.target
Wants=network-online.target
StartLimitIntervalSec=600
StartLimitBurst=5

[Service]
Type=simple
User=dwh
Group=dwh
WorkingDirectory=/u01/dwh/be
EnvironmentFile=/etc/dwh/dwh-be.env
ExecStart=/usr/share/dotnet/dotnet /u01/dwh/be/CrmSystem.Api.dll
Restart=always
RestartSec=10
KillSignal=SIGINT
TimeoutStopSec=30
LimitNOFILE=65535
MemoryMax=2G
CPUQuota=150%
NoNewPrivileges=yes
PrivateTmp=yes
ProtectSystem=full
SyslogIdentifier=dwh-be

[Install]
WantedBy=multi-user.target
```
- `WorkingDirectory` phải là thư mục chứa `appsettings.json`, vì ASP.NET Core đọc config theo thư mục hiện tại [KTC].
- `MemoryMax` và `CPUQuota` để DWH không lấn BE uCRM trên máy 8 GB.
- `StartLimit…` và `NoNewPrivileges`: như ghi chú ở 7.6c (`systemctl reset-failed dwh-be` khi cần).

```
systemd-analyze verify /etc/systemd/system/dwh-be.service
systemctl daemon-reload
systemctl enable --now dwh-be
journalctl -u dwh-be --since "-3min" --no-pager | tail -30
```
**Kiểm:**
- `systemctl is-active dwh-be` ra `active`.
- `systemctl show -p NRestarts dwh-be` ra `NRestarts=0`.
- Log có `Identity database is up to date`, `DWH database is up to date` và `Control plane database is up to date` (README Script Update DB) [TL].
- `curl -s http://127.0.0.1:8890/health/ready; echo` báo ready [dll].
  - Nếu báo chưa ready vì còn migration, log sẽ gợi ý `dotnet CrmSystem.Api.dll migrate` [dll]. Hỏi anh QuangBA trước khi chạy lệnh đó (#112).
- `curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8890/swagger/index.html` nên ra `404`.
  - Ra `200` tức là Swagger đang bật ở Production. Ghi vào CR và nhờ anh QuangBA tắt.
  - Nginx vẫn chặn đường này từ ngoài (7.10).
- Nếu SELinux enforcing hoặc fapolicyd đang bật: `ausearch -m AVC,USER_AVC,FANOTIFY -ts recent` không có lỗi mới.

**Hangfire** [dll, SL]:
- Hangfire bật theo mặc định trong code (ghi chú trong `appsettings.Development.json`), và chạy bù các lịch đã lỡ ngay khi API start. DB mới chưa có lịch nào nên lần đầu không sao. Khi đã khai lịch kéo dữ liệu thì tránh restart DWH trong giờ cao điểm.
- Dashboard `/hangfire` mặc định chỉ cho request "local". Sau Nginx thì mọi request đều đến từ 127.0.0.1, tức là đều bị coi là local. Vì vậy Nginx phải chặn đường này (7.10).

### 7.8 SELinux cho Nginx gọi vào BE
Nhãn file đã làm ở 7.5f. Bước này chỉ cho Nginx kết nối tới hai BE trên loopback (8888 và 8890):
```
setsebool -P httpd_can_network_connect 1
getsebool httpd_can_network_connect
```
Cách hẹp hơn là gắn cổng 8888 và 8890 vào `http_port_t`, thay cho boolean:
- Với từng cổng, xem trước `semanage port -l | grep -w <cổng>`.
- Chưa có thì `semanage port -a -t http_port_t -p tcp <cổng>`. Nếu cổng đã thuộc type khác thì dùng `-m` thay cho `-a`.
- Chọn cách nào thì kiểm ở diễn tập.

**Kiểm:** ra `httpd_can_network_connect --> on`.

### 7.9 Chứng chỉ TLS
Sinh private key **trên App01** (key không rời máy), rồi gửi CSR cho IT VietBank ký. Nếu 4.1 thấy crypto policy `FUTURE` thì dùng `rsa:3072`.
```
mkdir -p /etc/nginx/ssl && chmod 700 /etc/nginx/ssl
openssl req -new -newkey rsa:2048 -nodes -keyout /etc/nginx/ssl/uat.key -out /root/uat.csr -subj "/CN=${UAT_DOMAIN}" -addext "subjectAltName=DNS:${UAT_DOMAIN}"
chmod 600 /etc/nginx/ssl/uat.key
```
> **Điểm dừng.** Gửi `/root/uat.csr` cho IT, rồi chờ IT ký (có thể mất vài ngày). Bước 7.10 cần chứng chỉ: chưa có thì `nginx -t` sẽ lỗi. Nên làm bước 7.9 ngay ngày đầu onsite, hoặc nhờ IT tạo VM xong là làm luôn.

Nhận lại chứng chỉ kèm chain thì ghép thành một file `/etc/nginx/ssl/uat.crt`: chứng chỉ server trước, CA trung gian sau. Rồi:
```
restorecon -Rv /etc/nginx/ssl
openssl x509 -in /etc/nginx/ssl/uat.crt -noout -subject -enddate -ext subjectAltName
```
**Kiểm:** subject và SAN đúng domain UAT; ngày hết hạn hợp lý.

### 7.10 Nginx
```
mv /etc/nginx/conf.d/default.conf /etc/nginx/conf.d/default.conf.off
vi /etc/nginx/conf.d/uat.conf
```
```
map $http_upgrade $connection_upgrade { default upgrade; '' close; }

server {
    listen 443 ssl;
    http2 on;
    server_name <domain UAT>;
    ssl_certificate     /etc/nginx/ssl/uat.crt;
    ssl_certificate_key /etc/nginx/ssl/uat.key;
    ssl_protocols TLSv1.2 TLSv1.3;
    server_tokens off;
    client_max_body_size 50m;
    gzip_static on;
    add_header Strict-Transport-Security "max-age=31536000" always;
    add_header X-Content-Type-Options nosniff always;

    proxy_http_version 1.1;
    proxy_set_header Host $host;
    proxy_set_header X-Real-IP $remote_addr;
    proxy_set_header X-Forwarded-For $remote_addr;
    proxy_set_header X-Forwarded-Proto $scheme;
    proxy_set_header X-Forwarded-Host $host;
    proxy_set_header Upgrade $http_upgrade;
    proxy_set_header Connection $connection_upgrade;

    location = / { return 302 /ucrm-tenant/; }

    # uCRM FE tenant (crm-app, base /ucrm-tenant/)
    location = /ucrm-tenant { return 301 /ucrm-tenant/; }
    location ^~ /ucrm-tenant/_nginx/ { return 404; }
    location /ucrm-tenant/ {
        alias /u01/ucrm/fe-tenant/;
        try_files $uri $uri/ /ucrm-tenant/index.html;
        include /u01/ucrm/fe-tenant/_nginx/bao-mat.conf;
        add_header Strict-Transport-Security "max-age=31536000" always;
    }

    # uCRM FE root (crm-root, base /ucrm-root/)
    location = /ucrm-root { return 301 /ucrm-root/; }
    location ^~ /ucrm-root/_nginx/ { return 404; }
    location /ucrm-root/ {
        alias /u01/ucrm/fe-root/;
        try_files $uri $uri/ /ucrm-root/index.html;
        include /u01/ucrm/fe-root/_nginx/bao-mat.conf;
        add_header Strict-Transport-Security "max-age=31536000" always;
    }

    # uCRM BE: không mở health, admin, Hangfire, metrics, Swagger ra ngoài
    location ~* ^/ucrm-be/(health|_admin|hangfire|metrics) { return 404; }
    location ~* ^/ucrm-be/(.*/)?swagger { return 404; }

    # uCRM BE: bỏ tiền tố /ucrm-be khi chuyển vào BE; có WebSocket (SignalR)
    location /ucrm-be/ {
        proxy_pass http://127.0.0.1:8888/;
        proxy_read_timeout 300s;
    }

    # DWH FE (VITE_BASE_PATH=/dwh_tenant)
    location = /dwh_tenant { return 301 /dwh_tenant/; }
    location = /dwh_tenant/config.js {
        alias /u01/dwh/fe/config.js;
        add_header Cache-Control "no-store" always;
        add_header Strict-Transport-Security "max-age=31536000" always;
        add_header X-Content-Type-Options nosniff always;
    }
    location /dwh_tenant/ {
        alias /u01/dwh/fe/;
        try_files $uri $uri/ /dwh_tenant/index.html;
    }

    # DWH BE: không mở health, Hangfire, metrics, Swagger ra ngoài
    location ~* ^/dwh_be/(health|hangfire|metrics) { return 404; }
    location ~* ^/dwh_be/(.*/)?swagger { return 404; }

    # DWH BE: bỏ tiền tố /dwh_be khi chuyển vào BE (chờ xác nhận theo LAB, #112)
    location /dwh_be/ {
        proxy_pass http://127.0.0.1:8890/;
        proxy_read_timeout 1800s;
    }

    location / { return 404; }
}
```
Ghi chú về cấu hình [KTC, build]:
- **`add_header`:** một `location` có `add_header` riêng thì **không** nhận `add_header` ở mức server.
  - Ba location có header riêng (2 FE uCRM và `config.js`), nên phải lặp lại HSTS ở đó.
  - `bao-mat.conf` đã có `X-Content-Type-Options`, nên không lặp lại dòng đó.
- **`proxy_set_header`:** cũng theo quy tắc trên. Chỉ khai ở mức server; không location nào được có `proxy_set_header` riêng, nếu không sẽ mất cả nhóm header ở trên.
- **Đường chặn dùng regex `~*`:** location tiền tố của Nginx phân biệt hoa thường, còn ASP.NET Core thì không. Chặn bằng tiền tố thì `/ucrm-be/HEALTH/ready` hay `/dwh_be/Swagger/` vẫn lọt vào BE.
  - Regex được xét vì `/ucrm-be/` và `/dwh_be/` là tiền tố thường, không có `^~`.
  - FE không gọi các đường bị chặn. FE DWH gọi health qua `/dwh_be/dwh/relay/flows/…/health`, không bắt đầu bằng `/dwh_be/health` [build].
  - BE uCRM có `/metrics` của prometheus-net [dll]. `_admin` vẫn còn token chặn, nhưng không cần mở ra ngoài.
- **`X-Forwarded-For $remote_addr`:** Nginx là điểm vào đầu tiên, nên không giữ XFF do client tự gửi. Nếu giữ (`$proxy_add_x_forwarded_for`), client có thể giả IP để né giới hạn đăng nhập sai và làm sai IP trong AuditLog. Sau này có LB hoặc WAF đứng trước thì phải xem lại dòng này.
- **`X-Frame-Options`:** crm-root tự đặt `DENY`. crm-app chỉ có CSP ở chế độ Report-Only (`frame-ancestors 'self'`), nên vẫn nhúng được trong Finesse. Không đặt XFO ở mức server.
- **CTI widget:** CSP Report-Only của crm-app có `script-src 'self'`. Script CTI widget từ `cn247.basebs.com` vì vậy chỉ gây cảnh báo trên console, không bị chặn. Khi BaseBS bật CSP thật thì phải thêm domain này.
- **`gzip_static on`:** FE uCRM có sẵn bản nén `.gz`/`.br` cho asset, Nginx trả luôn bản `.gz`. Module này có trong gói nginx.org và gói RHEL.
- **Tùy chọn hạn chế crm-root:** chỉ cho mạng quản trị vào bằng `allow <subnet quản trị>; deny all;` trong `location /ucrm-root/`. Phía API cần biết đường crm-root gọi (dự đoán `/ucrm-be/ucrm-setting-root/`); kiểm ở LAB trước khi chặn.

```
nginx -t
systemctl enable --now nginx
chk() { printf '%s ' "$1"; curl -s -o /dev/null -w '%{http_code}\n' --resolve ${UAT_DOMAIN}:443:127.0.0.1 --cacert /etc/nginx/ssl/uat.crt "https://${UAT_DOMAIN}$1"; }
for p in / /ucrm-tenant/ /ucrm-root/ /dwh_tenant/; do chk $p; done
for p in /ucrm-be/health/ready /ucrm-be/HEALTH/ready /ucrm-be/metrics /ucrm-be/_admin/eventbus/selftest /ucrm-be/_Admin/eventbus/selftest /ucrm-be/swagger/index.html /ucrm-tenant/_nginx/bao-mat.conf; do chk $p; done
for p in /dwh_be/hangfire /dwh_be/HANGFIRE /dwh_be/health/ready /dwh_be/swagger/index.html /dwh_be/Swagger/index.html; do chk $p; done
curl -sI --resolve ${UAT_DOMAIN}:443:127.0.0.1 --cacert /etc/nginx/ssl/uat.crt https://${UAT_DOMAIN}/ucrm-root/ | grep -iE '^(x-frame-options|strict-transport-security|content-security-policy-report-only):' | cut -c1-60
curl -sI --resolve ${UAT_DOMAIN}:443:127.0.0.1 --cacert /etc/nginx/ssl/uat.crt https://${UAT_DOMAIN}/dwh_tenant/config.js | grep -i '^cache-control'
```
Nginx đã chạy từ trước thì dùng `systemctl reload nginx` thay cho `enable --now`.

**Kiểm:**
- `nginx -t` ra `syntax is ok` và `test is successful`.
- Vòng `for` thứ nhất: `/` ra `302`; ba đường FE ra `200`.
  - Nếu `curl` báo lỗi CA thì dùng file CA gốc của VietBank cho `--cacert`. **Không** dùng `-k`.
- Vòng `for` thứ hai và thứ ba: mọi đường đều ra `404`, kể cả khi viết hoa.
- `/ucrm-root/` có đủ 3 header: `X-Frame-Options: DENY`, `Strict-Transport-Security`, `Content-Security-Policy-Report-Only`.
- `config.js` có `Cache-Control: no-store`.

### 7.11 Kiểm từ trình duyệt
Làm từ PC trong mạng VietBank. Mọi trang phải tải được, không có lỗi chứng chỉ.

**uCRM:**
1. Mở `https://<domain UAT>/ucrm-root/`. Đăng nhập bằng `admin@ucrm.local`, do script ở 6.7 bước 2 gieo sẵn. Mật khẩu mặc định ghi trong `/opt/bundle/ucrm/db/init/README-khoi-tao.md`, tức `Script Khởi Tạo DB/README.md` của repo DB [TL].
   - **Đổi mật khẩu ngay**, trước khi đưa đường dẫn cho ai khác. Mật khẩu mới sinh trong password manager.
   - Không thấy cột nào trong `U01_User` buộc đổi mật khẩu ở lần đăng nhập đầu [repo DB], nên phải tự đổi.
   - Đăng xuất, rồi thử mật khẩu mặc định đúng **một** lần: phải bị từ chối. `U01_User` có cột đếm lần sai và thời điểm khóa, nên thử nhiều lần có thể khóa tài khoản [repo DB].
   - Kiểm trên DB01 mà không đụng cột `password`: `psql -h 127.0.0.1 -U ucrm -d ucrm -Atc 'SELECT username, wrong_password_number, block_time FROM setting_root."U01_User"'`. Cột `block_time` phải rỗng. Ý nghĩa chính xác của bộ đếm thì kiểm ở LAB.
2. Vào **Phiên bản DB**: root ở V031, không còn migration chờ, vì script đã ghi sổ (6.7 bước 2). Bản 5.1.0 không có migration root mới [TL]. Còn migration chờ thì dừng và hỏi anh QuangBA, chưa bấm "Áp migration".
3. Trước khi tạo DB mẫu, và trước mỗi lần tạo tenant, kiểm trên DB01 không còn phiên nào ở DB nguồn:
   ```
   sudo -iu postgres psql -Atc "SELECT datname, usename, backend_type FROM pg_stat_activity WHERE datname IN ('template1','u02_tpl_vietbank')"
   ```
   - Phải không ra dòng nào. `CREATE DATABASE` lỗi nếu DB nguồn còn phiên khác [KTC]; BE chỉ ngắt được phiên của chính `ucrm` [dll].
   - Không mở psql hay pgAdmin vào `template1` và `u02_tpl_vietbank`. Phiên autovacuum thì PG tự ngắt [KTC].
4. Tạo DB mẫu `u02_tpl_vietbank`. Xong thì xem log BE trên App01, và log PG trên DB01:
   ```
   grep -h 'TaoDatabaseMau' /u01/ucrm/logs/log-*.txt | tail -5
   ```
   ```
   grep -h 'ERROR:' /var/lib/pgsql/17/data/log/postgresql-*.log | grep 'ucrm@u02_tpl_vietbank' | sed 's/.*ERROR: *//' | sort | uniq -c | sort -rn
   ```
   - Ghi số lỗi theo từng loại vào CR, và so với LAB. LAB cũng phải cài 5 extension vào `template1` như 6.7 thì số mới so được.
   - Log BE có dòng `[TaoDatabaseMau] nap kich ban: N/3556 cau bao loi`. README repo DB ghi `294/3556` ở máy test của họ, nơi `template1` chưa có extension [TL]. Với cách cài extension Đăng đã chốt (giữ ở `template1`), ở đây dự kiến khoảng 295 (158 + 134 + 3, theo danh sách dưới) [SL]. Lệch so với 294 của README là do khác cách cài extension; đối chiếu theo từng loại lỗi, không so tổng.
   - `grep` log PG cộng dồn mọi lần dựng DB mẫu. Ghi giờ bấm tạo; phải dựng lại thì trừ đi số của lần trước.
   - Lỗi chấp nhận được, vì `ucrm` không phải superuser và BE bỏ qua lỗi [đếm trong script, chưa chạy thử]:
     - `must be able to SET ROLE "postgres"`: các câu `OWNER TO postgres` (158 câu trong script).
     - `role "app" does not exist`: các câu `OWNER TO app` (134 câu).
     - `must be owner of extension …`: 3 câu `COMMENT ON EXTENSION` (`pg_stat_statements`, `pgcrypto`, `uuid-ossp`).
   - Lỗi khác (`relation/function/type … does not exist`, `syntax error`, `permission denied for schema`) thì dừng và báo.
5. Tạo tenant từ DB mẫu, chờ tới trạng thái sẵn sàng.
   - Nhập luôn mật khẩu cho admin của tenant (sinh trong password manager). Để trống thì BE gửi email mời. UAT chưa cấu hình hộp thư hệ thống (khóa `system_email_*`), nên bước tạo tenant sẽ lỗi [TL].
   - Nếu báo `being accessed by other users` thì làm lại bước 3, rồi tạo lại. Tính là một lần thử.
   - Nếu tenant báo `migration_failed` thì bấm "Áp lại migration", và xem log `[Migration] Tenant … migrate THẤT BẠI`.
6. Làm 6.7 bước 4 trên DB01.
7. Mở `https://<domain UAT>/ucrm-tenant/`, đăng nhập tenant. Tạo và sửa record, upload một file, tìm kiếm. File upload phải nằm trong `/u01/ucrm/storage`.
8. Mở DevTools (F12), tab Network:
   - Request API đi tới `https://<domain UAT>/ucrm-be/...` và trả 2xx/401.
   - Có kết nối WebSocket (SignalR) với trạng thái `101`.
   - Script CTI widget từ `cn247.basebs.com` trả `200` (cần rule 4 ở 5.1).
   - Lỗi tải Google Fonts trên crm-root là bình thường khi offline.

**DWH:**
1. Mở `https://<domain UAT>/dwh_tenant/`.
2. Mở DevTools (F12), tab Network. Request API phải đi tới `https://<domain UAT>/dwh_be/...` và trả 2xx/401. Nếu đi chỗ khác thì xem lại `config.js` (7.5b).
3. Đăng nhập bằng tài khoản admin đầu tiên. Ở production chưa rõ cách lấy tài khoản này (#112).
4. Chỉ khai nguồn MongoDB và đích (DB uCRM) trong DWH sau khi đã có mapping dữ liệu (#102). Đích cần một role ghi riêng trên DB uCRM, tạo theo CR riêng.

## 8. Nghiệm thu UAT
| # | Hạng mục | Cách kiểm |
|---|---|---|
| 1 | Service | `systemctl is-active nginx redis dwh-be ucrm-be` và `systemctl show -p NRestarts nginx redis dwh-be ucrm-be` (App01); `systemctl is-active postgresql-17` (DB01). Mọi `NRestarts=0` |
| 2 | Cổng nghe | `ss -ltnp`. App01: 443 và 22 nghe ở IP ngoài; 6379 (Redis nghe cả `127.0.0.1` và `::1`, là bình thường), 8888 (BE uCRM) và 8890 (BE DWH) chỉ nghe `127.0.0.1`. DB01: 5432 chỉ trên `127.0.0.1`, `::1` và IP DB01 |
| 3 | Firewall | Chạy bảng test ở 5.3 |
| 4 | uCRM | `http://127.0.0.1:8888/health/ready` ra `200`. Làm các bước uCRM ở 7.11. Từ ngoài, `/ucrm-be/health/…`, `/ucrm-be/_admin/…`, `/ucrm-be/metrics`, `/ucrm-be/swagger/…` ra `404`, kể cả khi viết hoa (7.10). File upload nằm trong `/u01/ucrm/storage`. 6.7 bước 2, 3 và 4 đạt; file kiểm root và tenant in `XONG`. Mật khẩu mặc định của `admin@ucrm.local` đã đổi, thử lại bị từ chối (7.11) |
| 5 | DWH | `/health/ready` báo ready; làm các bước ở 7.11. Từ ngoài, `/dwh_be/hangfire`, `/dwh_be/health/…`, `/dwh_be/swagger/…` ra `404`, kể cả khi viết hoa (7.10) |
| 6 | Backup | Có thư mục ngày hôm nay kèm `BACKUP_OK`; đã restore thử (6.8) |
| 7 | Secret | Chạy lại lệnh `grep` kiểm secret ở 7.6a (cho `/u01/ucrm/be/appsettings.json`) và 7.7a (cho `/u01/dwh/be/appsettings.json`): không ra dòng nào. Của uCRM: `appsettings.Development.json` và `appsettings.json.orig` quyền 600, chủ root. Của DWH: `appsettings.json.orig` quyền 600. `/etc/nginx/ssl/uat.key` quyền 600. `/etc/dwh/dwh-be.env` và `/etc/ucrm/ucrm-be.env` quyền 600; `/etc/redis/auth.conf` quyền 640 |
| 8 | SELinux, fapolicyd | `ausearch -m AVC,USER_AVC,FANOTIFY -ts today` không có lỗi liên quan nginx, Host, dotnet, redis, postgres |
| 9 | DB | `SELECT rolname FROM pg_roles WHERE rolsuper` chỉ ra `postgres`. `pg_hba_file_rules` không có dòng `trust`. `SELECT rolname FROM pg_authid WHERE rolcanlogin AND rolname <> 'postgres' AND (rolpassword IS NULL OR rolpassword NOT LIKE 'SCRAM-SHA-256$%');` không ra dòng nào: mọi role đăng nhập (trừ `postgres`) đều có mật khẩu SCRAM. `SELECT rolname, rolcreatedb FROM pg_roles WHERE rolname IN ('ucrm','dwh_app')`: `ucrm` là `t`, `dwh_app` là `f` |
| 10 | Kết nối DB | Lúc test tải, chạy `SELECT usename, datname, state, count(*) FROM pg_stat_activity GROUP BY 1,2,3 ORDER BY 4 DESC;` và ghi mức đỉnh vào CR. Kiểm thêm `SELECT a.usename, a.client_addr, s.ssl, count(*) FROM pg_stat_ssl s JOIN pg_stat_activity a USING (pid) WHERE a.client_addr IS NOT NULL GROUP BY 1,2,3;`: mọi dòng từ IP App01 có `ssl` là `t` |
| 11 | Log | `grep -c -e '\[ERR\]' -e '\[FTL\]' /u01/ucrm/logs/log-$(date +%Y%m%d).txt /u01/dwh/logs/dwh-$(date +%Y%m%d).log`: ghi số vào CR, đọc từng dòng lỗi. Sink File của cả hai BE in mức log dạng `[ERR]` [build] |

## 9. Rollback
Mọi bước rollback đều phải có trong CR.

**Cả VM:** nhờ IT VietBank revert snapshot đã chụp trước khi cài. Tên và giờ của snapshot ghi trong CR. Bản backup nằm trên VM sẽ mất theo, nên chép ra ngoài trước khi revert.

**Gói cài:**
- Trước hết dừng dịch vụ: `systemctl disable --now ucrm-be dwh-be nginx redis` (App01); `systemctl disable --now postgresql-17` (DB01, khi CR gỡ cả PostgreSQL).
- `dnfo history undo <ID>` cho từng transaction **của mình**, tức các ID đã ghi sau mỗi lần `dnfo install`. Làm theo thứ tự mới trước, cũ sau.
- Hoặc `dnfo history rollback <ID mốc ở 4.4>` để đưa về mốc trước khi cài.
- Xem kỹ bảng transaction trước khi trả lời `y`.
- Xong thì `dnfo module reset nginx redis`, nếu đã `module enable` ở 7.2 và 7.3.

**`/etc`:** **không** giải nén toàn bộ file tar vào `/`, vì sẽ ghi đè `passwd`, `shadow` và `group`. Bung ra chỗ tạm, so sánh, rồi chỉ trả lại đúng file cần:
```
mkdir /root/etc-pre && tar --selinux --xattrs -xzpf /root/etc-pre-ucrm.tgz -C /root/etc-pre
diff /root/etc-pre/etc/chrony.conf /etc/chrony.conf
tar --selinux --xattrs -xzpf /root/etc-pre-ucrm.tgz -C / etc/chrony.conf
restorecon -v /etc/chrony.conf
```
Thay `chrony.conf` bằng file cần trả lại.

**Thay đổi ngoài gói** (dnf không gỡ những thứ này):
- **App01:**
  - `systemctl disable --now ucrm-be dwh-be`, xóa 2 unit rồi `systemctl daemon-reload`.
  - `rm -rf /usr/share/dotnet /usr/bin/dotnet`.
  - `semanage fcontext -d` cho các rule đã thêm ở 7.4 và 7.5f.
  - `setsebool -P httpd_can_network_connect 0` (7.8).
  - `fapolicyd-cli --file delete /usr/share/dotnet/` rồi `fapolicyd-cli --update`. Làm tương tự cho `/u01/dwh/be/` và `/u01/ucrm/be/`.
  - Khi CR ghi rõ, xóa những thứ dnf không gỡ (chép ra ngoài trước nếu cần giữ):
    - `/etc/ucrm`, `/etc/dwh`, `/etc/redis/auth.conf`: chứa secret.
    - `/etc/nginx/conf.d/uat.conf`, `/etc/nginx/ssl/` (private key), `/root/uat.csr`.
    - `/var/lib/redis/`.
    - `/u01/ucrm`, `/u01/dwh`: có `storage` (file upload, bản `pg_dump` tenant), tức dữ liệu khách hàng.
    - `/opt/bundle`: có `appsettings.Development.json` kèm mật khẩu dev.
  - Firewalld về như cũ: `firewall-cmd --permanent --zone=$FWZONE --remove-service=https --add-service=cockpit --add-service=dhcpv6-client`, rồi `firewall-cmd --reload`. Nếu đã mở 8585 (5.2) thì thêm `--remove-port=8585/tcp`.
  - Nếu đã gắn cổng vào `http_port_t`: `semanage port -d -t http_port_t -p tcp 8585` (5.2), và 8888, 8890 nếu chọn cách hẹp ở 7.8.
  - `userdel -r dwh` và `userdel -r ucrm`.
- **DB01:**
  - Tham số: chép `postgresql.auto.conf.pre` đè lại, rồi `systemctl restart postgresql-17`.
  - pg_hba: chép `pg_hba.conf.pre` đè lại.
  - Xóa `/etc/cron.d/pg-backup-uat`.
  - `firewall-cmd --permanent --zone=$FWZONE --remove-rich-rule="…"` cho từng rule, thêm lại `--add-service=cockpit --add-service=dhcpv6-client` (5.2), rồi `--reload`.
  - PGDATA và `/var/lib/pgsql` không bị gỡ cùng gói: chỉ xóa khi CR ghi rõ.

**DWH trên DB01:** chỉ làm sau khi bản dump đã được chép ra ngoài VM.
```
DROP DATABASE dwh_db WITH (FORCE);
```
Nếu `dwh_app` còn quyền trong DB khác thì trong từng DB đó chạy `REASSIGN OWNED BY dwh_app TO postgres; DROP OWNED BY dwh_app;`. Sau đó mới `DROP ROLE dwh_app;`.

**uCRM trên DB01:** dừng `ucrm-be` trên App01 trước. Chỉ làm sau khi bản dump đã được chép ra ngoài VM. Chạy bằng `postgres`, đứng ở DB `postgres` (`sudo -iu postgres psql`):
```
SELECT datname, datistemplate FROM pg_database WHERE datdba = 'ucrm'::regrole;
```
Chép kết quả vào CR. Chỉ được có `ucrm`, `u02_tpl_…` và các `U02_<32 hex>`; thấy DB lạ thì **dừng**. Rồi:
```
SELECT format('ALTER DATABASE %I WITH IS_TEMPLATE false', datname) FROM pg_database WHERE datdba = 'ucrm'::regrole AND datistemplate \gexec
SELECT format('DROP DATABASE %I WITH (FORCE)', datname) FROM pg_database WHERE datdba = 'ucrm'::regrole \gexec
REASSIGN OWNED BY ucrm TO postgres;
DROP OWNED BY ucrm;
\c template1
REASSIGN OWNED BY ucrm TO postgres;
DROP OWNED BY ucrm;
DROP EXTENSION IF EXISTS pg_stat_statements, pg_trgm, pgcrypto, unaccent, "uuid-ossp";
\c postgres
DROP ROLE ucrm;
```
- `\gexec` chạy từng câu mà `SELECT` sinh ra, nên không phải gõ tên từng DB tenant.
- Không xóa được DB đang là template, nên phải bỏ cờ `IS_TEMPLATE` trước.
- `REASSIGN OWNED` và `DROP OWNED` gỡ quyền còn sót của `ucrm` ở từng DB, để `DROP ROLE` không lỗi.
- Bỏ extension ở `template1` để các DB tạo sau không còn mang theo. DB đã tạo trước đó không bị ảnh hưởng.

**App:** đổi tên qua lại giữa thư mục mới và thư mục backup, giữ nguyên file env (skill `app-release`). Rồi `restorecon -R /u01/ucrm/be` (hoặc `/u01/dwh/be`), và trust lại fapolicyd: `fapolicyd-cli --file update /u01/ucrm/be/ --trust-file ucrm` rồi `fapolicyd-cli --update` [KTC].

## 10. Việc còn mở
- **uCRM, script DB gốc (#126): đã có, chờ diễn tập LAB.**
  - Zip repo DB nhánh `v5.1.0` (commit `3655b7ae`) Đăng tải 04/12. Checksum khớp BE 5.1.0: root 31/31, tenant 340/340 [build, repo DB]. Đã điền 6.7 bước 1–4, 7.6, 7.11.
  - Còn phải chạy thật ở LAB (danh sách dưới), và báo anh QuangBA vài lỗi nhỏ của repo (#126 trong [[open-questions]]).
- **Đăng chốt 04/12: giữ 5 extension trong `template1`** (6.7 bước 1), không theo phương án C mà db-keeper đề xuất (bỏ cài). Đã thêm `WITH SCHEMA public` và câu nhắc kiểm dấu nhắc `template1=#`. Hệ quả chấp nhận, phải kiểm ở LAB:
  - Extension trong DB mẫu và tenant thuộc `postgres`. PostgreSQL không có lệnh đổi chủ extension; muốn đổi về sau thì phải drop rồi tạo lại [KTC].
  - Gói cấu hình của BE xuất bằng `pg_dump` và nhập bằng tài khoản ứng dụng [dll]. Gặp extension thuộc `postgres` thì có thể lỗi `must be owner of extension` [SL]. LAB phải xuất rồi nhập thử một Gói cấu hình tenant.
  - Log dựng DB mẫu dự kiến khoảng 295 lỗi, không phải `294/3556` như README (7.11 bước 4).
- **Đang chặn phần DWH:** bản BE DWH build lại, không kèm file Development (#111). Zip hiện có (03/12) chưa đổi.
- Câu hỏi đang chờ:
  - #108: domain UAT. Cả hai bản FE đã build với `callcenter-uat.vietbank.com.vn`. Cần anh Phong xác nhận, và IT VietBank ký chứng chỉ đúng tên này.
  - #111: BE DWH (như trên). BE uCRM cũng kèm `appsettings.Development.json` và `.pdb`; nhờ loại ở bản build sau.
  - #112: cổng và cấu hình DWH ở LAB, admin đầu tiên, `Security:Keys`, `migrate`, Hangfire, `OutboundNetworkGuard`, pool.
  - #113: CTI gọi vào cổng 8585.
  - #114: PROD standalone hay HA.
  - #127: cấu hình uCRM 5.1.0 cần anh QuangBA xác nhận (chi tiết trong [[open-questions]]).
  - #98, #102: vị trí MongoDB, mapping dữ liệu.
  - Đã xong: #109. FE DWH bản 57eb3005 có `config.js`, đổi được địa chỉ API lúc chạy.
- Diễn tập trên VM LAB RHEL 9.8 minimal, SELinux enforcing, không Internet. CR dựng máy (pha 1, Đăng duyệt 04/12): [[2026-12-04-ucrm-5.1.0-lab-standalone]], chỉ uCRM, DWH tạm bỏ.
  - **LAB không có ISO RHEL 9.8. Ngày 05/12 Đăng chọn dùng tạm RHEL 9.4** (điều chỉnh DC1 của CR). Lần chạy này là diễn tập sơ bộ, **chưa qua G2**.
  - Trước onsite phải kiểm lại trên 9.8 các phần phụ thuộc gói OS: đóng gói 2.3, §4, §5, §6, §7.
  - Lỗi do gói đời mới (PGDG, Nginx) đòi thư viện mới hơn bản 9.4 có thì ghi riêng, không sửa runbook theo lỗi đó.

  Những điểm phải kiểm thật:
  - Redis `redis:7` và `jq` có trong repo hay không.
  - Rich rule viết không có dấu nháy.
  - `find` trong script backup, cron và AVC.
  - `/u01` gắn `usr_t`; `Host` gắn `bin_t` chạy được dưới systemd và fapolicyd.
  - Npgsql với `SSL Mode=Require`.
  - Unit có `ProtectSystem=full`, `NoNewPrivileges=yes` (`nnp_transition`) và `StartLimit…`.
  - Thứ tự rule `semanage fcontext` (7.5f).
  - BE nhận chuỗi rỗng cho `Integration.ChotDiaChi.HostChoPhep…` (7.6a).
  - uCRM:
    - DB `ucrm` tạo từ `template0`; `ucrm_root_V031.sql` chạy với `--single-transaction` ra `rc=0`, không có `WARNING`.
    - Lần start đầu sau script: `Không có migration mới (31 đã áp)`, guard OK, `EnsureSchema` "du".
    - File kiểm root và tenant in `XONG`.
    - Đổi mật khẩu `admin@ucrm.local`.
    - Dựng DB mẫu: đếm lỗi theo loại, dự kiến khoảng 295 (README `294/3556` là trên `template1` trống).
    - Xuất rồi nhập thử một Gói cấu hình tenant: có lỗi `must be owner of extension` không (extension của tenant thuộc `postgres`).
    - Tạo tenant có nhập mật khẩu admin, sao lưu tenant bằng `pg_dump` 17.
    - SignalR qua Nginx, `AuditLog:TrustedProxies`.
  - Nginx: các đường bị chặn ra `404` cả khi viết hoa.
  - Đo thời gian từng bước và sửa runbook theo kết quả.
- Đã đưa vào [[risk-register]] (R-045): backup UAT nằm cùng disk và cùng VM với data, RPO 24 giờ, bản dump chứa khóa DataProtection.
- Khi đã có ngày onsite: lập CR theo skill `change-request`.

## Lịch sử
- 2026-12-03: tạo nháp. Nguồn:
  - Sheet "Vietbank-System infor - Sizing Firewall UCRM V5", tab StandAlone và Firewall-StandAlone.
  - Zip `si_dwh_be-v1.0.7` và `basebs-db-dwh-v1.0.7`, đọc trong bộ nhớ: `appsettings.json`, `runtimeconfig.json`, `CHANGELOG.md`, README, chuỗi ký tự trong dll.
  - Phương án onsite và review tài liệu Kha.

  Vai app-ops (agent chính).
- 2026-12-03: sửa theo kiểm chéo.
  - **app-ops:**
    - umask, quyền và nhãn SELinux khi triển khai.
    - Thứ tự trust fapolicyd.
    - Keyring `Security:Keys`, health/ready, chặn Hangfire và Swagger.
    - Secret trong appsettings.
    - Rollback `/etc` và gói, firewalld zone.
    - Nginx RHEL, module Redis.
  - **db-keeper:**
    - Kiểm `rc` của psql.
    - Lùi tham số PG, TLS App → DB.
    - Role DBA và `hostssl`, `CONNECTION LIMIT`, `log_parameter_max_length`.
    - Script backup (`cd`, disk, `BACKUP_OK`, `/etc/cron.d`), restore thử.
    - Rollback DWH.
- 2026-12-03: điền phần uCRM theo bộ file Đăng gửi cùng ngày (đọc zip trong bộ nhớ, không giải nén, không chạy).
  - Nguồn:
    - `si_ai_ucrm_be-v5.1.0.zip`: `appsettings.json`, `Host.runtimeconfig.json`, `CHANGELOG.md`, `Scripts/DefaultTemplate.sql`, chuỗi ký tự trong dll.
    - `si_ai_ucrm_fe-1822c0e9.zip` và `si_dwh_fe-57eb3005.zip`: `index.html`, `_nginx/bao-mat.conf`, `config.js`, địa chỉ API trong asset.
    - `basebs-db-ai-unify-crm-develop.zip`: chỉ có README mặc định (#126).
  - Thay đổi chính:
    - BE uCRM là .NET 10 self-contained.
    - Role `ucrm` có `CREATEDB`; extension cài vào `template1`; client PG 17 trên App01.
    - Chuyển SELinux lên 7.5f; thêm Nginx cho `/ucrm-*`.
    - Redis không dùng Sentinel.
    - `ShardsNode:MaHoaMatKhau` là công tắc, không phải khóa.
    - Sửa kết quả mong đợi của câu kiểm `pg_authid` ở mục 8.
- 2026-12-03: gộp kiểm chéo lần 2 (app-ops, db-keeper) và đọc thêm dll.
  - **app-ops:**
    - Nginx chặn bằng regex không phân biệt hoa thường, chặn thêm `/metrics` và health của DWH; `X-Forwarded-For $remote_addr`.
    - Kiểm biến trước khi ghi env (`BIEN-OK`, `grep -cE`); `mv -T`; `tar --no-same-owner`.
    - `StartLimit…` cho 2 unit, lưu ý `NoNewPrivileges`; xóa host dev trong `ChotDiaChi`.
    - Rollback App01 đủ hơn (dịch vụ, firewalld, module, file dnf không gỡ). Mục 8 thêm log `[ERR]` và quyền `uat.key`.
  - **db-keeper:**
    - Pool root 30 và quy tắc pool tenant; `--single-transaction` có điều kiện.
    - Restore thử từ `template0`, thêm restore thử tenant; giữ đúng mật khẩu `ucrm`; extension ở `template1` không có trong dump.
    - 7.11: kiểm phiên trước khi tạo DB mẫu và tenant, liệt kê lỗi chấp nhận được.
    - Mục 8 dòng 9, 10; rollback uCRM bằng `\gexec`.
  - **Đọc thêm dll:** BE tự tạo bảng `setting_root` (`EnsureSchema`), nhưng từ chối khởi động nếu proc phân quyền chưa phải bản thật (`AuthPermissionProcGuard`). Sửa #126 theo đó.

  Vai app-ops (agent chính).
- 2026-12-04: Đăng gửi link repo DB uCRM nhánh `v5.1.2`. Trình duyệt trong app vẫn báo `ERR_CERT_AUTHORITY_INVALID` (#105), nên chưa đọc được repo. Không bỏ qua cảnh báo chứng chỉ.
  - Đọc nội dung SQL của 31 migration Root nhúng trong `Host.dll`: tách manifest resource trong bộ nhớ, không giải nén, không chạy.
    - `V003` và `V004` là bản chuyển từ `manual/15` và `manual/17`, nên BE tự cài proc phân quyền thật.
    - Không migration nào tạo tài khoản root đầu tiên.
    - `V005` không kiểm bảng có chưa.
  - Sửa nhận định ngày 03/12 ("thiếu script thì BE không chạy"). #126 còn lại: tài khoản root đầu tiên, thứ tự khởi tạo trên DB trống, và lấy đúng phần script cho 5.1.0 trong repo.
  - Đăng chốt cùng ngày: VietBank chỉ cài uCRM 5.1.0, không lên 5.1.2. Thêm Q12.
  - Sửa các mục 0, 0.1, 2.2, 2.3, 6.7, 7.6, 7.6d, 7.11, 10.

  Vai db-keeper và app-ops (agent chính).
- 2026-12-04: Đăng tải zip repo DB uCRM nhánh `v5.1.0` (`basebs-db-ai-unify-crm-v5.1.0 (2).zip`, commit `3655b7ae`) vào `90-Raw/`. Đọc trong bộ nhớ, không giải nén, không chạy, không chạy `cap-nhat.sh`.
  - Đã đọc: README của 2 thư mục, `ucrm_root_V031.sql`, 2 file SQL kiểm trong `Script Update DB/`.
  - Checksum trong script và file kiểm khớp migration nhúng trong BE 5.1.0: root 31/31, tenant 340/340.
  - Mật khẩu `admin@ucrm.local` trong script không phải bản rõ. Không ghi mật khẩu mặc định vào runbook.
  - Thay đổi:
    - DB `ucrm` tạo từ `template0`, vì `COMMENT ON EXTENSION "uuid-ossp"` đòi `ucrm` là chủ extension.
    - Điền 6.7 bước 2 (lệnh, kiểm, file kiểm root). Bước 3 và 4 thêm file kiểm tenant.
    - 7.6: chạy script trước lần start đầu. 7.6d: log mong đợi.
    - 7.11: tài khoản `admin@ucrm.local`, đổi mật khẩu, nhập mật khẩu admin khi tạo tenant.
    - Sửa mục 0, 0.1, 2.2, 2.3, 8, 10. Bỏ ký hiệu ⟪chờ script gốc⟫, thêm [repo DB].
  - Gộp kiểm chéo của db-keeper (agent con, chỉ đọc). Các kết quả mong đợi ở 6.7 bước 2 đều được xác nhận. Đã sửa:
    - 2.3: so sha256 của 3 file SQL lúc đóng gói.
    - 6.7 bước 2: cách xử lý khi DB không còn trống; ý nghĩa `rc`; cần PG 17.
    - 6.7 bước 2–4: gộp câu kiểm vào một phiên `psql`; thêm `\drds`; câu báo của file kiểm theo đúng cách psql in ra; lấy tên DB tenant bằng câu truy vấn.
    - 6.8: restore thử DB gốc; `pg_restore --create`.
    - 7.11: kiểm khóa tài khoản; `grep` log cộng dồn.
    - 5 hồ sơ, không phải 4.
  - Đưa quyết định cài extension vào `template1` lên mục 10, chờ Đăng chốt.

  Vai db-keeper và app-ops (agent chính).
- 2026-12-04: Đăng chốt **giữ** 5 extension trong `template1` (không theo phương án C).
  - 6.7 bước 1: thêm `WITH SCHEMA public` cho 5 lệnh `CREATE EXTENSION` (`DefaultTemplate.sql` cũng tạo như vậy, đọc lại cùng ngày) và câu nhắc kiểm dấu nhắc `template1=#`.
  - Sửa 6.7 (lý do, kiểm bước 4), 7.11 bước 4 (khoảng 295 lỗi là bình thường), §10 (bỏ mục chờ chốt; thêm việc xuất và nhập thử Gói cấu hình ở LAB).
  - Đăng yêu cầu dựng bộ uCRM standalone trên LAB, DWH tạm bỏ. Soạn CR pha 1 [[2026-12-04-ucrm-5.1.0-lab-standalone]] (3 VM RHEL 9.8: App01, DB01, Stage), chờ duyệt.

  Vai db-keeper, infra-sentinel và app-ops (agent chính).
