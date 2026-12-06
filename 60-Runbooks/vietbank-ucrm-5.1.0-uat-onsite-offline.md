---
type: runbook
status: draft
updated: 2026-12-06
tags: [runbook, ucrm, ucrm-v5, vietbank, uat, onsite, offline, rhel9, postgresql, nginx, redis, app-ops, db-keeper]
---
# VietBank uCRM 5.1.0 UAT standalone (App01 + DB01): runbook thực thi onsite, không Internet

> **Bản mang đi onsite 07/12: [[vietbank-ucrm-uat-huong-dan-trien-khai]]** (cùng số khối K0–K20, có phiếu yêu cầu IT VietBank, lịch trình, giải thích từng lệnh). Sửa lệnh ở runbook này thì sửa cả bản hướng dẫn.
>
> **Đã diễn tập uCRM trên LAB RHEL 9.4 ngày 06/12/2026; chưa diễn tập trên RHEL 9.8 và DWH.**
> - Bản này rút gọn từ runbook nháp [[vietbank-ucrm-uat-standalone-offline]] (gọi tắt "runbook cũ") và đã sửa theo kết quả LAB ở [[2026-12-05-ucrm-5.1.0-lab-app]] (CR pha 2). VM LAB dựng ở [[2026-12-04-ucrm-5.1.0-lab-standalone]] (CR pha 1).
> - Chỉ chạy trên máy VietBank khi CR onsite (`50-Changes/<ngày>-vietbank-ucrm-uat-build.md`) đã được Đăng gõ "DUYỆT" và VietBank phê duyệt.
> - Lý do chi tiết của từng lệnh: xem mục tương ứng của runbook cũ. Bản này chỉ giữ lệnh, kết quả mong đợi và cách xử lý.

Khách hàng: [[VietBank]] · Câu hỏi mở: [[open-questions]] · Rủi ro: [[risk-register]] R-045

**Nhãn nguồn:**
- **[LAB 06/12]**: đo thật khi diễn tập (CR pha 2, mục "Kết quả thực tế" và "Lịch sử"). Lưu ý: LAB chạy RHEL 9.4, lệnh dán qua SSH (không gõ tay).
- **[runbook cũ §x]**: giữ nguyên từ runbook cũ, chưa có số đo LAB.
- **[dll]** suy ra từ chuỗi trong dll của bản build. **[build]** đọc thẳng file trong bản build. **[repo DB]** đọc từ zip repo DB nhánh `v5.1.0`.
- **[KTC]** kiến thức chung, chưa kiểm. **[SL]** suy luận.

## 0. Phạm vi

| VM | Thành phần | vCPU / RAM / Disk | OS |
|---|---|---|---|
| App01 | Nginx (TLS 443), FE uCRM (tenant, root), BE uCRM `Host` (127.0.0.1:8888), Redis | 4 / 8 GB / 80 GB | RHEL 9.8 theo sheet sizing (#81: VietBank chưa xác nhận VM thật) |
| DB01 | PostgreSQL 17.10, DB `ucrm` + DB mẫu + DB tenant | 4 / 8 GB / 100 GB | như trên |

- **Bản cài:** uCRM **5.1.0**. BE `si_ai_ucrm_be-v5.1.0` (self-contained, .NET 10.0.15), FE `si_ai_ucrm_fe-1822c0e9`, script DB gốc nhánh `v5.1.0` commit `3655b7ae` [runbook cũ §0.1].
- **Quyết định Q1–Q12 của runbook cũ §0 giữ nguyên**: không PgBouncer, NiFi, Java, keepalived, HAProxy, Patroni; TLS App → DB (`SSL Mode=Require`); một role `ucrm` có `CREATEDB`; migration tự áp khi BE start; không Chromium; 5 extension cài vào `template1` (Đăng chốt 04/12).
- **DWH không nằm trong bản này** (LAB bỏ qua DWH). Xem Phụ lục A.
- **Domain UAT:** `callcenter-uat.vietbank.com.vn`, đã cố định trong bản build FE [build]. Chưa được anh Phong xác nhận (#108). Domain khác thì phải build lại FE uCRM: không đi onsite.

## 1. Ràng buộc số 1: không Internet

### 1.1 VietBank phải cấp trước ngày onsite
| # | Hạng mục | Chi tiết | Dùng ở |
|---|---|---|---|
| V1 | 2 VM | App01, DB01 đúng sizing §0. RHEL **minor và bản `openssl-libs`** báo trước bằng văn bản (#81, #151): **phải là RHEL 9.8** (§2), vì không mang bộ gói dự phòng | K2 |
| V2 | Repo OS | Satellite/repo nội bộ, **hoặc** ISO **RHEL DVD cùng minor với VM** gắn ở ổ CD của cả 2 VM, trạng thái Connected. Installer RHEL eject đĩa khi Reboot System; phải gắn lại sau khi cài OS [LAB 05/12, CR pha 1] | K3 |
| V3 | IP, hostname, DNS | IP tĩnh 2 VM; bản ghi DNS `callcenter-uat.vietbank.com.vn` → IP App01, phân giải được từ PC người dùng | K16, K18 |
| V4 | Chứng chỉ web | IT VietBank ký CSR sinh trên App01 (K5), trả lại chứng chỉ server + CA trung gian + **file CA gốc** (để kiểm bằng `curl --cacert`). PC người dùng phải tin CA này. Thời gian ký: hỏi trước, có thể vài ngày | K5, K16 |
| V5 | NTP, DNS nội bộ | IP NTP server nội bộ. Gói `chrony` **không có sẵn** trên RHEL minimal, runbook cài từ repo OS [LAB 06/12] | K4 |
| V6 | Rule firewall mạng | Theo runbook cũ §5.1, phần uCRM: client → App01:443; App01 → DB01:5432; admin → App01, DB01:22; admin (DBA) → DB01:5432; App01, DB01 → DNS, NTP (và repo nếu dùng repo mạng); client và App01 → `cn247.basebs.com` 10.169.90.58:443 (CTI, phía BaseBS cũng cần rule qua net-warden). CTI → App01:8585 chờ #113 | K15, nghiệm thu |
| V7 | Quyền | Tài khoản sudo trên 2 VM; **console dự phòng** (vCenter/iLO) khi mất SSH; quyền nhận file (SFTP qua jump host hoặc media đã quét) | K1 |
| V8 | Snapshot | IT chụp snapshot 2 VM sau K2 (chỉ đọc), trước K1 (thay đổi đầu tiên); ghi tên và giờ vào CR (rollback toàn bộ) | §6 |
| V9 | Hardening | SELinux enforcing giữ nguyên. Có fapolicyd, CIS, FIPS không (#81)? fapolicyd chưa diễn tập: xem runbook cũ 7.5e | K2 |

### 1.2 Bộ file mang vào (bundle)
Đóng gói ở văn phòng (K0). Cấu trúc (tên ASCII, không dấu cách):
```
bundle/
├── MANIFEST.sha256
├── keys/                PGDG-RPM-GPG-KEY-RHEL, nginx_signing.key
├── rpms/pgdg/           4 RPM postgresql17{,-libs,-server,-contrib}-17.10-2PGDG.rhel9.8
├── rpms/nginx/          nginx-1.30.5-1.el9.ngx.x86_64.rpm
├── ucrm/be/             si_ai_ucrm_be-v5.1.0.zip
├── ucrm/fe/             si_ai_ucrm_fe-1822c0e9.zip
├── ucrm/db/init/        ucrm_root_V031.sql, README-khoi-tao.md
├── ucrm/db/check/       nang_cap_root_v5.0.9_len_v5.1.0.sql, nang_cap_tenant_v5.0.9_len_v5.1.0.sql
└── templates/           (tùy chọn, nếu VietBank cho mang file text: unit, conf Nginx, env mẫu không secret)
```
| File | Kích thước | sha256 | Nguồn |
|---|---|---|---|
| `si_ai_ucrm_be-v5.1.0.zip` | 89.011.209 byte | `7e7a080751af01abcad0e9e756533e8e5235fd049c5d711b88f25592588fdf51` | [LAB 06/12] khớp runbook cũ §0.1 |
| `si_ai_ucrm_fe-1822c0e9.zip` | 23.637.251 byte | `c25246291d782eaf4ebff6ac37a8fef08ddde912d97ccce73f68eab6a170d7b7` | như trên |
| `ucrm_root_V031.sql` | 129.630 byte | `2c012fa045832107b7d83cd5212bc7c3a9bb8b96fb5f3f229fc3084124c9049a` | như trên |
| 4 RPM PGDG rhel9.8 | 10.426.492 byte tổng | ghi lúc đóng gói | [LAB 06/12] A2 |
| nginx 1.30.5 | 1.085.857 byte | ghi lúc đóng gói | như trên |
| Tar bundle (14 file: 13 file + `MANIFEST.sha256`) | 124.385.280 byte (~119 MiB) | `c42086b042c1c9636e25df4dac3b15037daac65b6b2d8da098950daa25170ac4` | [LAB 06/12] A4; kiểm lại trên Stage tối 06/12 |

- Bản BE zip là bản đã gửi VietBank quét ngày 20/11 (#82). Không xóa file nào trong zip (bản deploy phải giống bản đã quét) [runbook cũ §2.3].
- `README-khoi-tao.md` chứa mật khẩu mặc định công khai của `admin@ucrm.local`. Không chép nội dung vào CR, vault, chat.
- Không mang `cap-nhat.sh` của repo DB. Không mang .NET 8 (chỉ DWH cần).

### 1.3 Xác nhận: không bước nào cần Internet
- Gói OS lấy từ repo/ISO của VietBank qua alias `dnfo` (chỉ bật repo đã khai). Không `subscription-manager register`. Thông báo "This system is not registered" của `dnf` là bình thường [LAB 06/12].
- Gói bên thứ ba cài từ file RPM trong bundle, kiểm chữ ký bằng key trong `keys/` (`rpm -K`).
- Không `pip`, `npm`, `dotnet restore`, `git clone`. BE là bản self-contained; FE là `dist` đã build.
- Mọi `curl` trong runbook chỉ gọi `127.0.0.1` hoặc domain UAT trỏ về App01 (`--resolve`).
- Tính năng cần Internet không chạy ở UAT, ghi vào CR như giới hạn: captcha Turnstile của Internet Form, OAuth hộp thư Google/Microsoft, Google Fonts trên crm-root (chỉ ảnh hưởng hiển thị) [runbook cũ §5.1].
- Kết nối ra ngoài VM duy nhất: DNS, NTP, repo nội bộ VietBank và `cn247.basebs.com` (CTI, qua đường nội bộ BaseBS, không phải Internet).

### 1.4 Checklist trước khi rời văn phòng
- [ ] CR onsite đã được Đăng gõ "DUYỆT" và VietBank phê duyệt; ngày giờ, người onsite, người standby ghi trong CR.
- [ ] VietBank đã xác nhận V1 bằng văn bản: **RHEL 9.8** và `openssl-libs` có `OPENSSL_3.5.0` (§2). Không phải 9.8 thì **chưa đi onsite**: xin VM 9.8, hoặc lập CR riêng đóng gói lại bundle (không mang bộ dự phòng, Đăng chốt 06/12).
- [ ] **Diễn tập lại trên RHEL 9.8** đã làm (G2), hoặc Đăng ghi rõ trong CR là chấp nhận rủi ro chưa diễn tập (§7).
- [ ] K0 xong: `sha256sum -c` 3 file SQL ra `OK`, `rpm -K` sạch, MANIFEST đủ dòng, sha256 file tar ghi vào CR. Bundle đã qua quét của VietBank (hoặc đã gửi kèm lịch quét).
- [ ] Password manager đã tạo sẵn (không ghi vào đâu khác):
  - role DB `ucrm` và role DBA: **chỉ chữ và số, từ 24 ký tự** (nằm trong connection string);
  - mật khẩu mới cho `admin@ucrm.local` và admin tenant: **≥ 8 ký tự, có hoa, thường, số và 1 ký tự trong `@#$%^&+=`** (quy tắc FE) [LAB 06/12, R7].
- [ ] Đã có: domain xác nhận (#108), IP 2 VM, IP NTP, subnet quản trị, lịch IT ký CSR, file CA gốc VietBank sẽ nhận ở đâu.
- [ ] Bản in hoặc PDF runbook này (onsite có thể không mở được vault).
- [ ] Câu hỏi chặn còn mở đã báo Đăng: #108, #113, #127, #151, #152.

## 2. Điều kiện OS: chỉ RHEL 9.8

Onsite chỉ mang **một bộ gói** (gọi là N98), đúng runbook cũ 2.2 #1, #2:

| Điều kiện (đo ở K2) | PostgreSQL | Nginx | Trạng thái |
|---|---|---|---|
| RHEL 9.8 và `openssl-libs` có `OPENSSL_3.5.0` | `rpms/pgdg/` `17.10-2PGDG.rhel9.8` | `rpms/nginx/` 1.30.5 nginx.org (`http2 on;`) | **Chưa diễn tập** (LAB chạy 9.4, §7) |

Vì sao phải đúng 9.8: `nginx-1.30.5-1.el9.ngx` cần `OPENSSL_3.2.0` và `3.5.0`; `postgresql17-contrib` bản rhel9.8 cần `OPENSSL_3.4.0`. RHEL 9.4 chỉ có `openssl-libs-3.0.7` nên `dnf` báo `nothing provides libssl.so.3(OPENSSL_3.5.0)` [LAB 06/12, #151]. OpenSSL 3.2 có từ RHEL 9.6, 3.5 từ 9.7 [KTC, chưa kiểm].

**Không mang bộ gói dự phòng** (PGDG `rhel9.6`, nhánh N96 mà LAB đã dùng trên 9.4): **Đăng chốt 06/12/2026**. Hệ quả:
- VM không phải 9.8 hoặc thiếu `OPENSSL_3.5.0` → **D0** ngay ở K2: dừng toàn bộ phần cài, báo Đăng. Onsite không có đường lấy gói khác.
- Hướng xử lý nằm ngoài runbook này, qua CR riêng: VietBank cấp VM 9.8; hoặc đóng gói lại bundle hợp với OpenSSL của VM ở văn phòng (cách LAB đã làm, xem Phụ lục B), gửi quét lại và diễn tập lại.
- Vì vậy V1 phải có câu trả lời bằng văn bản **trước** ngày onsite (§1.4).

## 3. Quy ước và điểm dừng

**Quy ước gõ tay** [runbook cũ §1]:
1. Đăng nhập, `sudo -i`, rồi `source /root/uat.env` (từ K3). Trước lệnh cài đầu mỗi phiên: `echo "$OSREPO"` phải ra tên repo.
2. Không gõ secret lên dòng lệnh. Mật khẩu nhập ở prompt ẩn: `read -rs`, `\password`, form web. Khóa chỉ dùng trên App01 sinh bằng `openssl rand` ghi thẳng vào file 600.
3. `vi`: `i` để gõ, `Esc` rồi `:wq` để lưu, `:q!` để thoát không lưu. `<...>` là giá trị phải thay.
4. Mỗi lần cài gói làm **hai khối tách nhau** (R2): khối xem trước `dnfo --assumeno install …` (kết thúc bằng `Operation aborted.`, là bình thường), đọc bảng; rồi khối cài `dnfo -y install …`. Không dán chung khối có lệnh `dnf` hỏi `[y/N]` với lệnh khác: dòng sau bị đọc làm câu trả lời [LAB 06/12].
5. Sau mỗi lần cài, ghi ID transaction vào CR bằng (R1):
   ```
   dnf history list 2>/dev/null | grep -E '^ *[0-9]+ ' | head -1
   ```
   `dnf history list | head -2` chỉ ra dòng thông báo subscription trên máy chưa đăng ký [LAB 06/12].
6. Một bước lỗi chỉ thử lại tối đa 2 lần, sau khi đã sửa nguyên nhân.

**Điểm dừng** (dừng, báo Đăng, ghi CR, chờ quyết định):
- **D0.** OS không phải RHEL 9.8 hoặc `openssl-libs` thiếu `OPENSSL_3.5.0` (§2, không có nhánh dự phòng onsite), hoặc `/u01` mount `noexec`, hoặc firewalld `inactive`.
- **D1.** Bảng `dnf --assumeno` có `Upgrading:`, `Downgrading:`, `Removing:`, `nothing provides`, `conflicts` hoặc `Error`. Trả lời/để `N`. Không dùng bất kỳ cờ nào của `dnf`/`rpm` để bỏ qua dependency hay chọn bản thấp hơn.
- **D2.** Repo không có module `redis:7`. Nhánh remi (runbook cũ 3b) cần mang gói từ văn phòng, chưa diễn tập.
- **D3.** BE không lên như mong đợi ở K14 (migration APPLY ở DB gốc, lệch checksum, `Từ chối khởi động`, `EnsureSchema` có `created` khác 0, `NRestarts` tăng). Không đổi `ASPNETCORE_ENVIRONMENT`, không tắt guard để né.
- **D4.** Dựng DB mẫu có lỗi ngoài 3 loại chấp nhận được, hoặc số theo loại khác 158/134/3 (K17).
- **D5.** Kết quả khác dòng "Mong đợi" mà runbook không ghi cách xử lý.
- **Chờ chứng chỉ.** K16 cần chứng chỉ IT ký; chưa có thì dừng sau K15, làm tiếp khi có.

## 4. Danh sách khối

Thời gian LAB đo khi dán lệnh qua SSH, máy RHEL 9.4; gõ tay onsite lâu hơn nhiều. Cột "Ước onsite" là [SL].

| Khối | Máy | Nội dung | LAB | Ước onsite |
|---|---|---|---|---|
| K0 | Stage (văn phòng) | Đóng gói bundle, MANIFEST, kiểm chữ ký | ~5' (chưa tính chép file) | nửa ngày, gồm quét |
| K1 | App01, DB01 | Đưa bundle vào, kiểm MANIFEST và `rpm -K` | BUN ~1'; chép qua VPN ~9,5'/VM | 30' |
| K2 | App01, DB01 | Khảo sát read-only, kiểm OS/OpenSSL (D0) | ~1' | 20' |
| K3 | App01, DB01 | Repo OS (ISO), `/root/uat.env` | ~1' | 20' |
| K4 | App01, DB01 | Baseline `/etc`, gói chung, múi giờ, NTP | ~1–2' | 30' |
| K5 | App01 | Sinh key và CSR web, gửi IT ký (ngày đầu) | <1' | 15' + thời gian IT ký |
| K6 | App01, DB01 | firewalld | ~1' | 15' |
| K7 | DB01 | Cài PostgreSQL, initdb, tham số, TLS | ~2' | 45' |
| K8 | DB01 | Role DBA, pg_hba | <1' | 20' |
| K9 | DB01 | Role `ucrm`, extension, DB `ucrm`, script khởi tạo, kiểm | ~1' (script 0,14 giây) | 30' |
| K10 | DB01 | Script backup, chạy lần đầu, cron | <1' | 20' |
| K11 | App01 | User, thư mục, gói OS, Nginx, client PG 17 | ~2' | 30' |
| K12 | App01 | Redis | <1' | 20' |
| K13 | App01 | Giải nén BE, FE; quyền; SELinux | ~1' | 30' |
| K14 | App01 → DB01 | BE uCRM: appsettings, env, unit, start, kiểm | ~3' | 60' |
| K15 | App01 | Sao lưu khóa DataProtection (R5) | — (mới) | 10' |
| K16 | App01 | SELinux boolean, cài chứng chỉ, Nginx, kiểm | ~2' | 45' |
| K17 | Trình duyệt, App01, DB01 | crm-root: đổi mật khẩu admin, Ngành nghề, Bản mẫu DB, tenant | thao tác ~10' (LAB mất nhiều giờ do tìm R6–R9) | 60' |
| K18 | Trình duyệt, App01 | Tenant: đăng nhập, record, upload, tìm kiếm, WebSocket | ~5' (upload, tìm kiếm chưa làm) | 30' |
| K19 | DB01, App01 | Backup lần 2, restore thử | **chưa diễn tập** | 45' |
| K20 | App01, DB01 | Nghiệm thu (§5) | một phần | 45' |

---

### K0. Đóng gói ở văn phòng (Stage LAB, có Internet)
Nguồn: runbook cũ 2.3, Khối ST2, ST3 của CR pha 2 [LAB 06/12].
1. Tải từ nguồn chính thức (runbook cũ 2.2): key `PGDG-RPM-GPG-KEY-RHEL`, `nginx_signing.key`; 4 RPM PGDG `17.10-2PGDG.rhel9.8`; `nginx-1.30.5-1.el9.ngx`. Không tải bộ `rhel9.6` (§2). Lệnh tải: Khối ST2 trong CR pha 2.
2. Chép 2 zip build và 3 file SQL + README theo Khối ST3 (mẫu `*/Script Kh*DB/README.md`, không gõ tên có dấu; dùng `unzip`, không mở bằng editor).
3. Kiểm:
   ```
   cd /opt/stage/bundle/ucrm/db && sha256sum -c - <<'SUM'
   2c012fa045832107b7d83cd5212bc7c3a9bb8b96fb5f3f229fc3084124c9049a  init/ucrm_root_V031.sql
   c3c3157a428e75bc26005baaf4710e57816edc5c566a8c28c9f0296d77536c57  check/nang_cap_root_v5.0.9_len_v5.1.0.sql
   e5423dfd98f380c7c39a9771d41eb84ee38fad626da49ce2dc6cadbb13464500  check/nang_cap_tenant_v5.0.9_len_v5.1.0.sql
   SUM
   cd /opt/stage/bundle
   sha256sum ucrm/be/*.zip ucrm/fe/*.zip
   rpm -q gpg-pubkey --qf '%{NAME}-%{VERSION}-%{RELEASE}\n' | sort > /root/gpg-before.txt
   rpm --import keys/*
   rpm -K rpms/*/*.rpm | grep -v 'digests signatures OK'
   rpm -qp --requires rpms/*/*.rpm | grep -o 'OPENSSL_3\.[0-9]*\.0' | sort -uV
   find . -type f ! -name MANIFEST.sha256 -print0 | sort -z | xargs -0 sha256sum > MANIFEST.sha256
   find . -type f | wc -l; wc -l < MANIFEST.sha256
   tar -C /opt/stage -cf /tmp/bundle-ucrm.tar bundle && sha256sum /tmp/bundle-ucrm.tar
   ```
**Mong đợi:** 3 dòng `OK`; 2 hash zip khớp bảng 1.2; `rpm -K` không in gì; `--requires` ra tối đa `OPENSSL_3.5.0` (ghi lại để đối chiếu K2); `find` ra 14, MANIFEST 13 dòng [LAB 06/12]. Ghi sha256 tar vào CR.
**Nếu khác:** `LOI` khi tải → tải lại tối đa 2 lần; sha256 SQL sai → dừng, lấy lại zip repo DB.

### K1. Đưa bundle vào VM (cả hai)
Cách đưa: SFTP qua jump host vào `/tmp`, hoặc IT chép media đã quét [runbook cũ §3].
```
sha256sum /tmp/bundle-ucrm.tar
tar -C /tmp -xf /tmp/bundle-ucrm.tar
mv -T /tmp/bundle /opt/bundle
rm -f /tmp/bundle-ucrm.tar
chown -R root:root /opt/bundle
chmod -R go-w /opt/bundle
restorecon -R /opt/bundle
cd /opt/bundle
sha256sum -c --quiet MANIFEST.sha256
rpm -q gpg-pubkey --qf '%{NAME}-%{VERSION}-%{RELEASE}\n' | sort > /root/gpg-before.txt
rpm --import keys/*
rpm -q gpg-pubkey --qf '%{NAME}-%{VERSION}-%{RELEASE}\n' | sort | comm -13 /root/gpg-before.txt -
rpm -K rpms/*/*.rpm | grep -v 'digests signatures OK'
cd /root
```
**Mong đợi:** sha256 tar khớp CR; `sha256sum -c` và `rpm -K` không in dòng nào; `comm` in **4** key mới: 3 của nginx (`b49f6b46`, `7bd9bf62`, `8d88a2b3`) và 1 PGDG (`08b40d20`) [LAB 06/12]. Ghi 4 key vào CR (rollback).
**Nếu khác:** dòng `FAILED` → dừng, chép lại file đó. `dnf` không kiểm chữ ký file RPM local, nên `rpm -K` là bắt buộc [KTC].

### K2. Khảo sát read-only (cả hai)
```
cat /etc/redhat-release; uname -r
rpm -q openssl-libs
rpm -q --provides openssl-libs | grep -oE 'OPENSSL_3\.[0-9]+\.0' | sort -uV | tail -1
nproc; free -g; df -hT; lsblk; findmnt /u01; findmnt /tmp
hostname -f; ip -br a; ip r; cat /etc/resolv.conf
getenforce; systemctl is-active fapolicyd firewalld chronyd
firewall-cmd --get-active-zones; update-crypto-policies --show
rpm -q chrony; blkid /dev/sr0; dnf repolist 2>/dev/null
journalctl -p err -b --no-pager | tail -20
```
**Mong đợi** (ghi vào bảng "Hiện trạng" của CR):
- `release 9.8`, dòng `--provides` ra `OPENSSL_3.5.0` [KTC]. LAB 9.4 ra `openssl-libs-3.0.7-27.el9` [LAB 06/12], tức là trường hợp phải dừng.
- `/u01` (nếu có) không `noexec`. SELinux `Enforcing` (giữ nguyên). firewalld `active`, ghi zone. Crypto `DEFAULT` (`FUTURE` thì K5 dùng `rsa:3072`).
- `rpm -q chrony` có thể ra "not installed" và `chronyd` không có: bình thường trên minimal, K4 cài [LAB 06/12].
- `blkid /dev/sr0` thấy LABEL ISO (nếu dùng ISO).
**Nếu khác:** không phải 9.8 hoặc thiếu `OPENSSL_3.5.0` → **D0**, dừng phần cài (§2). `noexec`, firewalld `inactive` → **D0**. fapolicyd `active` → báo Đăng (chưa diễn tập, runbook cũ 7.5e). Không thấy ISO → nhờ IT tick Connected cho ổ CD.

### K3. Repo OS và file biến (cả hai)
Có Satellite/repo nội bộ: ghi tên repo BaseOS, AppStream từ `dnf repolist`, bỏ phần ISO. Không có: dùng ISO.
```
mkdir -p /mnt/iso
mount -o ro /dev/sr0 /mnt/iso
vi /etc/yum.repos.d/iso.repo
```
```
[iso-baseos]
name=RHEL 9 BaseOS (ISO)
baseurl=file:///mnt/iso/BaseOS
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-redhat-release
enabled=0

[iso-appstream]
name=RHEL 9 AppStream (ISO)
baseurl=file:///mnt/iso/AppStream
gpgcheck=1
gpgkey=file:///etc/pki/rpm-gpg/RPM-GPG-KEY-redhat-release
enabled=0
```
```
vi /root/uat.env
```
```
APP01_IP=<IP App01>
DB01_IP=<IP DB01>
ADMIN_NET=<subnet quản trị, vd 10.x.x.0/24>
UAT_DOMAIN=callcenter-uat.vietbank.com.vn
FWZONE=<zone của NIC, lấy ở K2>
OSREPO=iso-baseos,iso-appstream
alias dnfo='dnf --disablerepo="*" --enablerepo=$OSREPO'
```
```
chmod 600 /root/uat.env
source /root/uat.env
echo "$OSREPO"
dnfo makecache
```
**Mong đợi:** `echo` ra tên repo; `makecache` không lỗi [LAB 06/12].
**Ghi chú:** `/mnt/iso` không vào `fstab`: sau reboot phải `mount` lại trước khi cài thêm gói [KTC; CR pha 2 Khối S1 ghi dự kiến, chưa chạy].

### K4. Baseline, gói chung, NTP (cả hai)
```
tar --selinux --xattrs --acls -czpf /root/etc-pre-ucrm.tgz /etc
chmod 600 /root/etc-pre-ucrm.tgz
dnf history list 2>/dev/null | grep -E '^ *[0-9]+ ' | head -1
dnfo --assumeno install unzip tar chrony bind-utils nmap-ncat lsof sysstat jq vim-enhanced tmux policycoreutils-python-utils glibc-langpack-en
```
Ghi ID ở dòng 3 vào CR là **mốc trước khi cài**. Đọc bảng: chỉ `Installing:` thì chạy khối sau (D1 nếu khác).
```
dnfo -y install unzip tar chrony bind-utils nmap-ncat lsof sysstat jq vim-enhanced tmux policycoreutils-python-utils glibc-langpack-en
dnf history list 2>/dev/null | grep -E '^ *[0-9]+ ' | head -1
timedatectl set-timezone Asia/Ho_Chi_Minh
cp -a /etc/chrony.conf /root/chrony.conf.rpmdefault
sed -i -E 's/^(pool|server)[[:space:]]/#&/' /etc/chrony.conf
echo 'server <IP NTP VietBank> iburst' >> /etc/chrony.conf
grep -E '^[[:space:]]*(pool|server)' /etc/chrony.conf
systemctl enable chronyd
systemctl restart chronyd
```
**Mong đợi** [LAB 06/12]: bảng chỉ `Installing:` (LAB: 8 gói + 15 dependency, `dnf` tự import 2 key Red Hat); `grep` ra đúng một dòng `server … iburst`; sau vài phút `chronyc sources` có dòng `^*`, `timedatectl` ra `+07` và `System clock synchronized: yes`; `systemctl is-enabled chronyd` ra `enabled`.
**Nếu khác:** không có `^*` sau 5 phút → kiểm rule NTP (V6), ghi lệch, làm tiếp. Giờ VM có thể nhảy lùi khi chrony đồng bộ lần đầu: bình thường, chạy trước khi cài PostgreSQL.

### K5. CSR cho chứng chỉ web (App01, làm ngay ngày đầu)
```
mkdir -p /etc/nginx/ssl && chmod 700 /etc/nginx/ssl
openssl req -new -newkey rsa:2048 -nodes -keyout /etc/nginx/ssl/uat.key -out /root/uat.csr -subj "/CN=${UAT_DOMAIN}" -addext "subjectAltName=DNS:${UAT_DOMAIN}"
chmod 600 /etc/nginx/ssl/uat.key
openssl req -in /root/uat.csr -noout -subject -text | grep -A1 'Subject Alternative'
```
**Mong đợi:** dòng `X509v3 Subject Alternative Name` và dòng dưới là `DNS:` domain UAT [LAB 06/12, A14]. Lệnh `grep` chỉ in phần SAN; CN dùng cùng biến nên cũng đúng [SL]. Gửi `/root/uat.csr` (không gửi key) cho IT VietBank. Chỉ có console, IT lấy file qua SFTP thì chép CSR (thông tin công khai) ra `/tmp`, IT lấy xong thì xóa [thêm 06/12, chưa diễn tập]:
```
install -m 644 /root/uat.csr /tmp/uat.csr
rm -f /tmp/uat.csr
```
Dòng 1 chạy trước khi IT lấy file; dòng 2 sau khi IT báo đã lấy. **Điểm dừng chờ chứng chỉ** trước K16.

### K6. firewalld (cả hai)
```
firewall-cmd --permanent --zone=$FWZONE --remove-service=cockpit --remove-service=dhcpv6-client
```
App01:
```
firewall-cmd --permanent --zone=$FWZONE --add-service=https
firewall-cmd --reload
firewall-cmd --zone=$FWZONE --list-all
```
DB01:
```
firewall-cmd --permanent --zone=$FWZONE --add-rich-rule="rule family=ipv4 source address=${APP01_IP}/32 port port=5432 protocol=tcp accept"
firewall-cmd --permanent --zone=$FWZONE --add-rich-rule="rule family=ipv4 source address=${ADMIN_NET} port port=5432 protocol=tcp accept"
firewall-cmd --reload
firewall-cmd --zone=$FWZONE --list-all
firewall-cmd --zone=$FWZONE --list-all --permanent
```
**Mong đợi** [LAB 06/12]: App01 `services: https ssh`; DB01 `services: ssh` và 2 rich rule cổng 5432 (hiển thị có dấu nháy là bình thường). Runtime và permanent giống nhau ở `services`, `ports`, `rich rules` (dòng `(active)`, `interfaces:` và thứ tự rich rule có thể khác).
**Nếu khác:** #113 chốt CTI vào cổng 8585 → làm theo runbook cũ 5.2 (port, `semanage port`, listener Nginx), qua điều chỉnh CR.

### K7. DB01: PostgreSQL cài, initdb, tham số, TLS
```
dnfo --assumeno install /opt/bundle/rpms/pgdg/*.rpm
```
Chỉ `Installing:` (4 gói PG + libicu + khoảng 57 gói perl, là dependency của client/contrib [LAB 06/12]) thì:
```
dnfo -y install /opt/bundle/rpms/pgdg/*.rpm
dnf history list 2>/dev/null | grep -E '^ *[0-9]+ ' | head -1
rpm -q postgresql17-server
PGSETUP_INITDB_OPTIONS="-E UTF8 --locale=en_US.UTF-8 -k --auth-local=peer --auth-host=scram-sha-256" /usr/pgsql-17/bin/postgresql-17-setup initdb
systemctl enable --now postgresql-17
grep -vE '^\s*(#|$)' /var/lib/pgsql/17/data/pg_hba.conf
sudo -iu postgres psql -Atc 'SHOW data_checksums'
df -h /var/lib
```
**Mong đợi** [LAB 06/12]: `postgresql17-server-17.10-…`; `active`; dòng `local` là `peer`, dòng `host` là `scram-sha-256`; `on`. Ghi ngân sách dung lượng `/var/lib` vào CR.
**Nếu khác:** `nothing provides … OPENSSL_3.4.0` (contrib) → **D1/D0**, dừng: onsite không có gói thay thế (§2). initdb lỗi → `/var/lib/pgsql/17/initdb.log`.

Tham số (4 vCPU / 8 GB) [runbook cũ 6.3, LAB đạt]:
```
sudo -u postgres cp -a /var/lib/pgsql/17/data/postgresql.auto.conf /var/lib/pgsql/17/data/postgresql.auto.conf.pre
sudo -iu postgres psql
```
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
- `random_page_cost = 1.1` cho SSD; disk HDD thì bỏ dòng này (hỏi IT).
- Câu cuối chỉ được báo `setting could not be applied` ở đúng 4 tham số cần restart: `listen_addresses`, `max_connections`, `shared_buffers`, `shared_preload_libraries` [LAB 06/12]. Lỗi khác thì sửa trước khi restart.
```
systemctl restart postgresql-17
sudo -iu postgres psql -c "SHOW shared_buffers" -c "SHOW listen_addresses"
```
**Mong đợi:** `2GB` và `localhost,<IP DB01>`. **Lùi:** chép `postgresql.auto.conf.pre` đè lại, start lại.

TLS cho kết nối App → DB (Q8). Đây là chứng chỉ của PostgreSQL, không phải chứng chỉ web; có thể tự ký trên DB01, hoặc IT VietBank ký nếu quy định đòi [runbook cũ 6.4]:
```
cd /var/lib/pgsql/17/data
openssl req -new -x509 -days 825 -nodes -subj "/CN=$(hostname -f)" -keyout server.key -out server.crt
chown postgres:postgres server.key server.crt
chmod 600 server.key
restorecon -v server.key server.crt
sudo -iu postgres psql -c "ALTER SYSTEM SET ssl = on" -c "SELECT pg_reload_conf()"
cd /root
```
Rồi chạy **lệnh riêng** (R3):
```
sudo -iu postgres psql -Atc "SHOW ssl"
```
**Mong đợi:** `on`. `SHOW ssl` trong cùng lệnh `psql` với `pg_reload_conf()` ra `off` vì phiên đó chưa nhận cấu hình mới [LAB 06/12].

### K8. DB01: role DBA và pg_hba
```
sudo -u postgres cp -a /var/lib/pgsql/17/data/pg_hba.conf /var/lib/pgsql/17/data/pg_hba.conf.pre
sudo -iu postgres psql
```
```
CREATE ROLE dba_admin NOLOGIN;
CREATE ROLE <tên DBA> LOGIN IN ROLE dba_admin, pg_monitor;
\password <tên DBA>
\q
```
- Ở `\password`, dán mật khẩu từ password manager. `\password` tự băm SCRAM ở phía client và không ghi vào history.
- **Không** tự tính SCRAM verifier rồi `ALTER ROLE … PASSWORD '<verifier>'`: LAB làm vậy thì PG coi chuỗi là mật khẩu thường, đăng nhập lỗi [LAB 06/12]. Không gõ mật khẩu rõ trong `ALTER ROLE` (lọt vào history, log).
```
vi /var/lib/pgsql/17/data/pg_hba.conf
```
Thêm vào cuối (giá trị thật, không dùng biến):
```
hostssl  all     ucrm        <IP App01>/32       scram-sha-256
hostssl  all     +dba_admin  <subnet quản trị>   scram-sha-256
```
```
sudo -iu postgres psql -c "SELECT pg_reload_conf()"
sudo -iu postgres psql -c "SELECT line_number,type,database,user_name,address,auth_method,error FROM pg_hba_file_rules"
sudo -iu postgres psql -Atc "SELECT rolname FROM pg_roles WHERE rolsuper"
```
**Mong đợi** [LAB 06/12]: 2 dòng mới, cột `error` rỗng, không có `trust`; superuser chỉ `postgres`. Role `ucrm` chưa có ở bước này: pg_hba vẫn nhận. **Lùi:** chép `pg_hba.conf.pre`, reload.

### K9. DB01: DB `ucrm` và script khởi tạo DB gốc
Bước 1 (bằng `postgres`):
```
sudo -iu postgres psql
```
```
CREATE ROLE ucrm LOGIN CREATEDB CONNECTION LIMIT 120;
\password ucrm
\c template1
SELECT current_database();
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
- `\password ucrm`: mật khẩu chữ và số, từ 24 ký tự (sẽ nằm trong connection string).
- `SELECT current_database()` phải ra `template1` trước khi tạo extension; ra `postgres` thì dừng.
- DB `ucrm` phải tạo từ `template0`: script có `COMMENT ON EXTENSION "uuid-ossp"`, đòi `ucrm` là chủ extension [repo DB].
**Mong đợi** [LAB 06/12]: `\dx` ở `template1` 6 dòng (5 extension + `plpgsql`); ở `ucrm` chỉ `plpgsql`.

Bước 2 (bằng `ucrm`, **trước** lần start đầu của BE):
```
psql -h 127.0.0.1 -U ucrm -d ucrm -X -v ON_ERROR_STOP=1 --single-transaction -f /opt/bundle/ucrm/db/init/ucrm_root_V031.sql > /root/ucrm_init.log 2>&1; echo "rc=$?"
grep -nE 'ERROR|FATAL|WARNING' /root/ucrm_init.log
```
**Mong đợi** [LAB 06/12]: `rc=0` (chạy 0,14 giây); `grep` không in gì.
**Nếu khác** [runbook cũ 6.7 bước 2]: `rc=3` lỗi SQL (đã rollback), `rc=2` lỗi kết nối/xác thực, `rc=1` không đọc được file. `must be owner of extension uuid-ossp` → DB tạo nhầm từ `template1`: kiểm chưa có DB `u02%`, `DROP DATABASE ucrm;` rồi tạo lại từ bước 1 (ghi CR). `schema "_shared" already exists` → xem `SELECT count(*) FROM _shared.schema_migrations`; ra `31` và lần trước `rc=0` thì đã xong, không chạy lại.

Kiểm trong một phiên (gõ cả dòng `SQL` cuối):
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
**Mong đợi** [LAB 06/12], đúng thứ tự: `31`; `plpgsql|postgres`, `uuid-ossp|ucrm`; `ucrm|62`; một dòng `public|auth_check_permission_by_user|ucrm`; `admin@ucrm.local|t|t`; `setting_root, public`; `\drds` 2 dòng (mức role và mức DB); `NOTICE: [nang-cap] XONG: DB gốc ucrm đã ở v5.1.0 (đủ 31 migration root, checksum khớp)`; `rc=0`.
**Nếu khác:** `ERROR: [nang-cap] …` và `rc=3` → dừng, báo anh QuangBA (bỏ qua lời khuyên "nâng lên v5.0.9").

### K10. DB01: backup UAT (Q6)
Script nguyên văn runbook cũ 6.8 [LAB 06/12: chạy đạt].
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
```
chmod 755 /usr/local/bin/pg-backup-uat.sh
sudo -iu postgres /usr/local/bin/pg-backup-uat.sh; echo "rc=$?"
ls -lh /var/lib/pgsql/backup/$(date +%F)/
echo '30 1 * * * postgres /usr/local/bin/pg-backup-uat.sh >> /var/lib/pgsql/backup/backup.log 2>&1' > /etc/cron.d/pg-backup-uat
chmod 644 /etc/cron.d/pg-backup-uat
ausearch -m AVC -ts recent
```
**Mong đợi** [LAB 06/12]: `rc=0`; `globals.sql` (~1,2 KB), `ucrm.dump` (~128 KB), `BACKUP_OK`; không AVC.
**Lưu ý:** bản dump `ucrm` **không** chứa khóa DataProtection (R5, xem K15). Restore thử ở K19.

### K11. App01: user, thư mục, gói OS, Nginx, client PG 17
```
useradd -r -m -d /home/ucrm -s /sbin/nologin ucrm
mkdir -p /u01/ucrm/logs /u01/ucrm/storage
chmod 755 /u01 /u01/ucrm
chown ucrm:ucrm /u01/ucrm/logs /u01/ucrm/storage
chmod 750 /u01/ucrm/logs /u01/ucrm/storage
```
Không tạo trước `be`, `fe-root`, `fe-tenant` (K13 dùng `mv -T`).

Gói .NET dependency, Nginx (nginx.org 1.30.5) và client PG 17 (PGDG rhel9.8):
```
dnfo --assumeno install libicu krb5-libs openssl-libs zlib libstdc++ /opt/bundle/rpms/nginx/*.rpm /opt/bundle/rpms/pgdg/postgresql17-libs-*.rpm /opt/bundle/rpms/pgdg/postgresql17-1*.rpm
```
Chỉ `Installing:` thì:
```
dnfo -y install libicu krb5-libs openssl-libs zlib libstdc++ /opt/bundle/rpms/nginx/*.rpm /opt/bundle/rpms/pgdg/postgresql17-libs-*.rpm /opt/bundle/rpms/pgdg/postgresql17-1*.rpm
dnf history list 2>/dev/null | grep -E '^ *[0-9]+ ' | head -1
nginx -v; /usr/pgsql-17/bin/pg_dump --version
```
**Mong đợi:** `nginx/1.30.5`, `pg_dump (PostgreSQL) 17.10` [SL: bộ gói rhel9.8 chưa diễn tập].
**Nếu khác:** `nothing provides libssl.so.3(OPENSSL_3.x.0)` → **D1/D0**, dừng: onsite không có gói thay thế (§2) [LAB 06/12 gặp đúng lỗi này trên 9.4].

### K12. App01: Redis
```
dnfo -y module enable redis:7
dnfo --assumeno install redis
```
Chỉ `Installing:` thì:
```
dnfo -y install redis
dnf history list 2>/dev/null | grep -E '^ *[0-9]+ ' | head -1
( umask 077; printf 'requirepass %s\n' "$(openssl rand -hex 24)" > /etc/redis/auth.conf )
chown redis:redis /etc/redis/auth.conf
chmod 640 /etc/redis/auth.conf
echo 'include /etc/redis/auth.conf' >> /etc/redis/redis.conf
restorecon -v /etc/redis/auth.conf
grep -E '^(bind|protected-mode|port)' /etc/redis/redis.conf
systemctl enable --now redis
RP=$(awk '{print $2}' /etc/redis/auth.conf)
REDISCLI_AUTH="$RP" redis-cli ping
REDISCLI_AUTH="$RP" redis-cli config get maxmemory-policy
REDISCLI_AUTH="$RP" redis-cli config get save
```
**Mong đợi** [LAB 06/12, ISO 9.4 có `redis 7`, bản `7.0.12`]: `bind 127.0.0.1 -::1`, `protected-mode yes`, `port 6379`; `PONG`; `noeviction`; `save` = `3600 1 300 100 60 10000`. Giữ `$RP` cho K14.
**Nếu khác:** không có stream `redis:7` → **D2**.

### K13. App01: giải nén BE, FE; quyền; SELinux
```
cd /opt/bundle
unzip -q ucrm/be/si_ai_ucrm_be-v5.1.0.zip -d /u01/ucrm/
ls -l /u01/ucrm/si_ai_ucrm_be-v5.1.0/Host /u01/ucrm/si_ai_ucrm_be-v5.1.0/Scripts/DefaultTemplate.sql
mv -T /u01/ucrm/si_ai_ucrm_be-v5.1.0 /u01/ucrm/be
chown -R root:ucrm /u01/ucrm/be
chmod -R u=rwX,g=rX,o= /u01/ucrm/be
chown root:root /u01/ucrm/be/appsettings.Development.json
chmod 600 /u01/ucrm/be/appsettings.Development.json
sudo -u ucrm test -x /u01/ucrm/be/Host && echo UCRM-EXEC-OK
```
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
```
chown -R root:root /u01/ucrm/fe-root /u01/ucrm/fe-tenant
chmod -R u=rwX,go=rX /u01/ucrm/fe-root /u01/ucrm/fe-tenant
semanage fcontext -a -t usr_t '/u01(/.*)?'
semanage fcontext -a -t httpd_sys_content_t '/u01/ucrm/fe-(root|tenant)(/.*)?'
semanage fcontext -a -t bin_t '/u01/ucrm/be/(Host|createdump)'
restorecon -R /u01
ls -Zd /u01 /u01/ucrm/fe-root /u01/ucrm/fe-tenant /u01/ucrm/be/Host /u01/ucrm/storage
```
**Mong đợi** [LAB 06/12]: `UCRM-EXEC-OK`; `FE-NEW-OK`; đúng một dòng `https://callcenter-uat.vietbank.com.vn/ucrm-be`; `grep bao-mat.conf` không in gì; nhãn đúng ngay lần đầu với thứ tự rule trên: `/u01`, `storage` `usr_t`; 2 thư mục FE `httpd_sys_content_t`; `Host` `bin_t`.
**Nếu khác:** domain trong FE khác → dừng (phải build lại FE, #108). Nhãn sai → runbook cũ 7.5f (xóa 3 rule, thêm rule cụ thể trước, `/u01(/.*)?` sau). fapolicyd `active` → runbook cũ 7.5e (chưa diễn tập).

### K14. App01: BE uCRM (`Host`, 127.0.0.1:8888), rồi kiểm trên DB01
Điều kiện: K9 bước 2 đạt (script khởi tạo đã chạy), K12, K13 đạt. Kiểm đường DB trước:
```
timeout 3 bash -c "</dev/tcp/${DB01_IP}/5432" && echo OK
```
**a. Xóa giá trị mẫu trong `appsettings.json`** [runbook cũ 7.6a, LAB đạt]:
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
**Mong đợi:** `JSON-OK`; `grep` không in gì; `jq -r` ra dòng trống.

**b. File env:**
```
mkdir -p /etc/ucrm && chmod 700 /etc/ucrm
( umask 077; touch /etc/ucrm/ucrm-be.env )
vi /etc/ucrm/ucrm-be.env
```
```
ASPNETCORE_ENVIRONMENT=Production
ASPNETCORE_URLS=http://127.0.0.1:8888
PATH=/usr/pgsql-17/bin:/usr/local/bin:/usr/bin
MonolithHttp__Host=http://127.0.0.1:8888
Global__CORS=https://callcenter-uat.vietbank.com.vn
Global__UrlFrontendChangePassword=https://callcenter-uat.vietbank.com.vn/ucrm-tenant/reset-password
Global__UrlFrontendRootResetPassword=https://callcenter-uat.vietbank.com.vn/ucrm-root/reset-password
ServiceKey__InteractionDomain=https://callcenter-uat.vietbank.com.vn/ucrm-be
FileManagement__StoragePath=/u01/ucrm/storage
Serilog__WriteTo__1__Args__path=/u01/ucrm/logs/log-.txt
AuditLog__TrustedProxies__0=127.0.0.1
Migrations__Enabled=true
```
`AuditLog__TrustedProxies__0` (dạng mảng, R4): dạng `AuditLog__TrustedProxies=127.0.0.1` vẫn bị BE báo `chua khai AuditLog:TrustedProxies` [LAB 06/12].

Ở `read -rs UP`, dán mật khẩu role `ucrm` rồi Enter:
```
read -rs UP; echo
[ -n "$UP" ] && [ -n "$RP" ] && [ -n "$DB01_IP" ] && echo BIEN-OK
```
Không ra `BIEN-OK` thì dừng: `source /root/uat.env`, đọc lại `RP=$(awk '{print $2}' /etc/redis/auth.conf)`, `read` lại. Có `BIEN-OK` thì:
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
unset UP RP
ls -l /etc/ucrm/ucrm-be.env
grep -c . /etc/ucrm/ucrm-be.env
awk -F= '$2=="" {print NR": "$1}' /etc/ucrm/ucrm-be.env
grep -cE '=[;,]|<' /etc/ucrm/ucrm-be.env
```
**Mong đợi** [LAB 06/12]: `-rw-------` root; `19`; `awk` không in gì; `0`.

**c. Unit systemd** (nguyên văn runbook cũ 7.6c; LAB giữ được `NoNewPrivileges=yes`):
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
**d. Chạy và kiểm:**
```
systemd-analyze verify /etc/systemd/system/ucrm-be.service
systemctl daemon-reload
systemctl enable --now ucrm-be
```
Chờ khoảng 30 giây:
```
systemctl is-active ucrm-be; systemctl show -p NRestarts ucrm-be
grep -hE '\[Migration\]|\[Shard\]|EnsureSchema|ProcGuard|SecretGuard|TrustedProxies|GioiHanDangNhap|SigningKey|AdminApi|CREATEDB' /u01/ucrm/logs/log-*.txt | tail -30
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8888/health/live
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8888/health/ready
curl -s -o /dev/null -w '%{http_code}\n' http://127.0.0.1:8888/swagger/index.html
ss -ltnp | grep -w 8888; ps -eZ | grep -w Host
ausearch -m AVC,USER_AVC -ts recent
```
**Mong đợi** [LAB 06/12, BE lên trong khoảng 1 phút]:
- `active`, `NRestarts=0`.
- Log có: `[AuthPermissionProcGuard] OK`; `[Migration] Không có migration mới (31 đã áp)`; `[Shard] Da tu dang ky shard "Mac dinh" … user="ucrm"`; `[SettingRoot] EnsureSchema: du 50 bang/index`; `[GioiHanDangNhap] … 60/00:05:00 … moi IP`.
- Không có: `KHONG co quyen CREATEDB`, `chua khai AuditLog:TrustedProxies`, `Chua khai SigningKey`, `AdminApi:Token not configured`, `Từ chối khởi động`.
- `200`, `200`, `404`; 8888 chỉ ở `127.0.0.1`; `Host` chạy trong `unconfined_service_t`; không AVC.
- Cảnh báo chấp nhận được: `[ERR]` Consul `localhost:8500` refused, lặp khoảng 5 phút một lần (LAB: 120 dòng/ngày); không có Chromium; Turnstile; Firebase; `[U36]` 4 việc tùy chọn, 0 việc bắt buộc.
**Nếu khác:** **D3**. `203/EXEC` kèm AVC `nnp_transition` → bỏ dòng `NoNewPrivileges=yes`, ghi CR (runbook cũ 7.6c). Sửa xong lỗi khởi động: `systemctl reset-failed ucrm-be` rồi start.

**e. Kiểm trên DB01** (runbook cũ 6.7 bước 3):
```
psql -h 127.0.0.1 -U ucrm -d ucrm -X -At <<'SQL'
SELECT count(*) FROM _shared.schema_migrations;
SELECT pronamespace::regnamespace, proname FROM pg_proc WHERE proname = 'auth_check_permission_by_user';
SELECT shard_name, shard_status FROM setting_root."U01_ShardsNode";
SELECT tableowner, count(*) FROM pg_tables WHERE schemaname NOT IN ('pg_catalog','information_schema') GROUP BY 1;
SQL
sudo -iu postgres psql -Atc "SELECT a.usename, a.client_addr, s.ssl, count(*) FROM pg_stat_ssl s JOIN pg_stat_activity a USING (pid) WHERE a.client_addr IS NOT NULL GROUP BY 1,2,3"
```
**Mong đợi** [LAB 06/12]: `31`; `public|auth_check_permission_by_user`; `Mac dinh|running`; `ucrm|62`; mọi kết nối từ IP App01 có `ssl` là `t`. Không chọn cột `connection_string_*` (chứa mật khẩu).

### K15. App01: sao lưu khóa DataProtection (R5, #152)
BE 5.1.0 lưu key ring ở `/home/ucrm/.aspnet/DataProtection-Keys/`, **không** ở bảng `setting_root."U01_KhoaBaoVe"` (bảng 0 dòng; log `No XML encryptor configured`, tức file key không mã hóa) [LAB 06/12]. Mất thư mục này thì token, cookie và dữ liệu mã hóa bằng DataProtection không giải được [KTC].
```
ls -ld /home/ucrm /home/ucrm/.aspnet/DataProtection-Keys
ls -l /home/ucrm/.aspnet/DataProtection-Keys/
mkdir -p /root/ucrm-dpkeys && chmod 700 /root/ucrm-dpkeys
tar -czpf /root/ucrm-dpkeys/dpkeys-$(date +%F).tgz -C /home/ucrm .aspnet/DataProtection-Keys
chmod 600 /root/ucrm-dpkeys/*.tgz
tar -tzf /root/ucrm-dpkeys/dpkeys-$(date +%F).tgz
```
**Mong đợi:** chủ `ucrm`, không ai khác đọc được [SL: `useradd -m` tạo home 700]; ít nhất một file `key-<guid>.xml` [LAB 06/12]; tar liệt kê đúng file đó.
- File key là secret: giữ như bản dump `ucrm`. Chép ra ngoài VM cùng thư mục backup DB01 nếu VietBank có chỗ.
- Lặp lại sau mỗi lần nâng cấp BE và trước mọi rollback. Lịch tự động: chờ #152 (anh QuangBA có thể có khóa cấu hình lưu key vào DB).

### K16. App01: SELinux, chứng chỉ, Nginx
Điều kiện: đã nhận chứng chỉ IT ký (V4).
```
setsebool -P httpd_can_network_connect 1
getsebool httpd_can_network_connect
vi /etc/nginx/ssl/uat.crt
vi /etc/nginx/ssl/vietbank-ca.crt
```
`uat.crt`: chứng chỉ server trước, CA trung gian sau. `vietbank-ca.crt`: CA gốc (để kiểm bằng `curl`). Chép bằng SFTP thay cho `vi` nếu được.
Nếu IT đặt file chứng chỉ vào `/tmp` (chỉ có console, không dán được), thay 2 lệnh `vi` bằng các lệnh dưới [thêm 06/12, chưa diễn tập]. Trước hết `head -1` từng file: phải ra `-----BEGIN CERTIFICATE-----` (PEM). Không ra (file `.cer` dạng DER) thì đổi sang PEM trước [KTC]:
```
head -1 /tmp/<file>
openssl x509 -inform der -in /tmp/<file>.cer -out /tmp/<file>.pem
cat /tmp/<chứng chỉ server>.pem /tmp/<CA trung gian>.pem > /etc/nginx/ssl/uat.crt
cp /tmp/<CA gốc>.pem /etc/nginx/ssl/vietbank-ca.crt
```
Không có CA trung gian thì bỏ tên file đó khỏi lệnh `cat`. Dòng `openssl x509 -inform der` chỉ dùng cho file DER.
```
restorecon -Rv /etc/nginx/ssl
openssl x509 -in /etc/nginx/ssl/uat.crt -noout -subject -enddate -ext subjectAltName
openssl verify -CAfile /etc/nginx/ssl/vietbank-ca.crt -untrusted /etc/nginx/ssl/uat.crt /etc/nginx/ssl/uat.crt
openssl x509 -in /etc/nginx/ssl/uat.crt -noout -pubkey | sha256sum; openssl pkey -in /etc/nginx/ssl/uat.key -pubout | sha256sum
```
**Mong đợi:** `httpd_can_network_connect --> on` [LAB 06/12]; subject và SAN đúng domain, hạn hợp lý; `verify` ra `OK`; 2 hash public key giống nhau (chứng chỉ khớp key sinh ở K5) [KTC].

Tắt server mặc định của gói nginx.org (nằm ở `conf.d/default.conf`) [runbook cũ 7.10]:
```
mv /etc/nginx/conf.d/default.conf /etc/nginx/conf.d/default.conf.off
```

```
vi /etc/nginx/conf.d/uat.conf
```
Nội dung (nginx 1.30 dùng 2 dòng `listen 443 ssl;` + `http2 on;` [KTC: `http2 on;` có từ 1.25.1]; LAB chạy 1.24 nên dùng cú pháp cũ, xem Phụ lục B):
```
map $http_upgrade $connection_upgrade { default upgrade; '' close; }

server {
    listen 443 ssl;
    http2 on;
    server_name callcenter-uat.vietbank.com.vn;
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

    location = /ucrm-tenant { return 301 /ucrm-tenant/; }
    location ^~ /ucrm-tenant/_nginx/ { return 404; }
    location /ucrm-tenant/ {
        alias /u01/ucrm/fe-tenant/;
        try_files $uri $uri/ /ucrm-tenant/index.html;
        include /u01/ucrm/fe-tenant/_nginx/bao-mat.conf;
        add_header Strict-Transport-Security "max-age=31536000" always;
    }

    location = /ucrm-root { return 301 /ucrm-root/; }
    location ^~ /ucrm-root/_nginx/ { return 404; }
    location /ucrm-root/ {
        alias /u01/ucrm/fe-root/;
        try_files $uri $uri/ /ucrm-root/index.html;
        include /u01/ucrm/fe-root/_nginx/bao-mat.conf;
        add_header Strict-Transport-Security "max-age=31536000" always;
    }

    location ~* ^/ucrm-be/(health|_admin|hangfire|metrics) { return 404; }
    location ~* ^/ucrm-be/(.*/)?swagger { return 404; }

    location /ucrm-be/ {
        proxy_pass http://127.0.0.1:8888/;
        proxy_read_timeout 300s;
    }

    location / { return 404; }
}
```
Lý do từng dòng (`add_header` lặp lại, chặn bằng regex `~*`, `X-Forwarded-For $remote_addr`, không đặt XFO): runbook cũ 7.10.
```
nginx -t
systemctl enable --now nginx
CA=/etc/nginx/ssl/vietbank-ca.crt
chk() { printf '%s ' "$1"; curl -s -o /dev/null -w '%{http_code}\n' --resolve ${UAT_DOMAIN}:443:127.0.0.1 --cacert $CA "https://${UAT_DOMAIN}$1"; }
for p in / /ucrm-tenant/ /ucrm-root/; do chk $p; done
for p in /ucrm-be/health/ready /ucrm-be/HEALTH/ready /ucrm-be/metrics /ucrm-be/_admin/eventbus/selftest /ucrm-be/_Admin/eventbus/selftest /ucrm-be/swagger/index.html /ucrm-tenant/_nginx/bao-mat.conf /dwh_tenant/; do chk $p; done
curl -sI --resolve ${UAT_DOMAIN}:443:127.0.0.1 --cacert $CA https://${UAT_DOMAIN}/ucrm-root/ | grep -iE '^(x-frame-options|strict-transport-security|content-security-policy-report-only):' | cut -c1-60
ss -ltnp | grep nginx
```
**Mong đợi** [LAB 06/12]: `syntax is ok`, `test is successful`; `/` `302`, 2 FE `200`; vòng thứ hai mọi đường `404`, kể cả viết hoa (health không mở qua Nginx là **đúng thiết kế**; `/dwh_tenant/` `404` vì chưa cài DWH); đủ 3 header (`x-frame-options: DENY`, `strict-transport-security`, `content-security-policy-report-only`); Nginx chỉ nghe 443, không còn 80.
**Nếu khác:** `curl` báo lỗi CA → kiểm lại `vietbank-ca.crt` với IT. **Không** bỏ qua kiểm chứng chỉ của `curl`. Từ PC admin: `Test-NetConnection <IP App01> -Port 443` phải `True`.

### K17. crm-root: tài khoản root, Ngành nghề, Bản mẫu DB, tenant
Làm trên PC trong mạng VietBank (tin CA VietBank). Không có lỗi chứng chỉ.

1. **Đăng nhập và đổi mật khẩu root** [LAB 06/12, R6, R7]:
   - Mở `https://callcenter-uat.vietbank.com.vn/ucrm-root/`, đăng nhập `admin@ucrm.local`. Mật khẩu mặc định: người thực hiện tự đọc trong `/opt/bundle/ucrm/db/init/README-khoi-tao.md`; không chép vào CR, vault, chat.
   - **Đổi mật khẩu ngay.** Menu "Đổi mật khẩu" ở góc tên admin **không hoạt động** (stub trong FE build `1822c0e9`). Đường đúng: Cài đặt → **Người dùng root** → rê chuột vào thẻ `admin@ucrm.local` → icon đỏ **ngoài cùng bên phải**, ngay sau icon xóa (cả hai ẩn tới khi rê chuột, cùng màu đỏ). **Cẩn thận không bấm nhầm icon xóa.**
   - Mật khẩu mới: ≥ 8 ký tự, có hoa, thường, số, 1 ký tự trong `@#$%^&+=`. Đổi xong mọi phiên bị đăng xuất; đăng nhập lại bằng mật khẩu mới.
   - Đăng xuất, thử mật khẩu mặc định **một** lần: phải bị từ chối [chưa diễn tập]. Kiểm trên DB01 (không đụng cột `password`):
     ```
     psql -h 127.0.0.1 -U ucrm -d ucrm -Atc 'SELECT username, wrong_password_number, block_time FROM setting_root."U01_User"'
     ```
     `block_time` phải rỗng. LAB: `admin@ucrm.local|0|` sau 2 lần sai rồi 1 lần đúng (bộ đếm về 0 khi đăng nhập đúng [SL]).
2. **Phiên bản DB:** DB gốc **Đã áp 31, Chờ 0**, "Tự áp khi khởi động: bật" [LAB 06/12]. Có migration chờ thì dừng, hỏi anh QuangBA.
3. **Ngành nghề (R8):** `setting_root."U01_Industry"` trống sau script khởi tạo, nên form Bản mẫu DB không chọn được ngành nghề. Mở `/ucrm-root/settings/industry`, tạo một ngành nghề (LAB: "Ngân hàng") [LAB 06/12].
4. **Trước khi dựng DB mẫu**, trên DB01 (ghi giờ làm mốc log):
   ```
   sudo -iu postgres psql -Atc "SELECT datname, usename, backend_type, state FROM pg_stat_activity WHERE datname IN ('template1','u02_tpl_vietbank')"
   date '+%F %T'
   ```
   Không được có phiên của `postgres` hay DBA (đóng psql/pgAdmin đang mở vào 2 DB này).
5. **Bản mẫu DB (R9):** Cài đặt → **Bản mẫu DB**: điền Mã bản mẫu `u02_tpl_vietbank` (chữ thường, ≤ 63 ký tự), Tên (LAB: `VietBank UAT`), Phiên bản `5.1.0`, Đường dẫn script DB `Scripts/DefaultTemplate.sql` (bắt buộc; đường dẫn tương đối trong thư mục BE, file kiểm ở K13) [LAB 06/12, ảnh form], Ngành nghề, bật "Kích hoạt". **Bấm "Dựng database mẫu" trước, rồi mới bấm Lưu.** Bấm Lưu trước thì BE báo "Template code does not match any template database on the running shards…" (lỗi nghiệp vụ, không hại) [LAB 06/12].
   - **Mong đợi** [LAB 06/12, dựng trong khoảng 3 giây]: FE "Mac dinh: Đã dựng xong · 3556 câu lệnh, 295 lỗi"; log BE `[TaoDatabaseMau] nap kich ban: 295/3556 cau bao loi`.
   - Đếm lỗi theo loại trên DB01:
     ```
     grep -h 'ERROR:' /var/lib/pgsql/17/data/log/postgresql-*.log | grep 'ucrm@u02_tpl_vietbank' | sed 's/.*ERROR: *//' | sort | uniq -c | sort -rn
     ```
     Đúng **158** `must be able to SET ROLE "postgres"`, **134** `role "app" does not exist`, **3** `must be owner of extension …` (`pg_stat_statements`, `pgcrypto`, `uuid-ossp`), 0 loại khác [LAB 06/12, khớp từng loại]. `grep` cộng dồn mọi lần dựng: dựng lại thì trừ số lần trước.
   - **Nếu khác:** lỗi loại khác (`relation/function/type … does not exist`, `syntax error`, `permission denied for schema`) → **D4**.
6. **Tạo tenant** từ bản mẫu: nhập luôn mật khẩu admin tenant (quy tắc mật khẩu web như bước 1). Để trống thì BE gửi email mời, mà UAT chưa có hộp thư hệ thống nên tạo tenant lỗi [runbook cũ 7.11].
   - Sau khi dựng DB mẫu, BE vẫn giữ **một phiên idle của `ucrm`** vào `u02_tpl_vietbank`. Phiên này **không** cản việc tạo tenant: BE tự xử lý, phiên mất sau khi tạo [LAB 06/12; cơ chế SL].
   - **Mong đợi** [LAB 06/12]: job `tao_tenant` "xong 4 buoc" trong khoảng 3 giây; log BE "Áp 340 migration mới" (tới V358), NOTICE `already exists, skipping` là bình thường; `DoiSoatLienKet` SACH; `OutboxDispatcher shards refreshed: 2 (root + 1 tenants)`.
   - Ghi nhận, không chặn: 1 `WRN [EventBus] Topic "ucrm_create_tenant" … KHONG co subscriber` (hỏi anh QuangBA); header crm-root hiện nhãn `LOCAL` dù BE chạy Production (hỏi dev).
   - **Nếu khác:** `being accessed by other users` → làm lại bước 4, tạo lại (tính 1 lần thử). Tenant `migration_failed` → bấm "Áp lại migration", xem log `[Migration] Tenant … migrate THẤT BẠI`.
7. **Kiểm DB tenant trên DB01** (runbook cũ 6.7 bước 4):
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
   **Mong đợi** [LAB 06/12]: `u02_tpl_vietbank|t|ucrm`, `U02_…|f|ucrm`; `echo` ra đúng một tên; 6 extension chủ `postgres`; `ucrm|279`; `XONG: DB tenant … (đủ 340 migration tenant, checksum khớp)`; `rc=0`.

### K18. Tenant: chức năng và WebSocket
1. Mở `https://callcenter-uat.vietbank.com.vn/ucrm-tenant/`, đăng nhập admin tenant [LAB 06/12: đạt].
2. Tạo và sửa một record, upload một file, tìm kiếm [**chưa diễn tập**]. File upload phải nằm dưới `/u01/ucrm/storage`:
   ```
   find /u01/ucrm/storage -type f -mmin -30 | head
   ```
3. F12 → Network:
   - API đi tới `https://<domain>/ucrm-be/...`, trả 2xx hoặc 401. Vài 401 ngay sau đăng nhập là FE gọi trước khi có token (log BE `[auth:Token] TU CHOI … khong co header Authorization`): chấp nhận [LAB 06/12].
   - 404 `/ucrm-be/ucrm-setting-root/api/thuong-hieu/theo-host`: chưa cấu hình thương hiệu theo host, FE dùng `brands/default`; không chặn [LAB 06/12].
   - **WebSocket:** FE tenant nối `…/notification-hub` bằng transport WebSockets, `skipNegotiation` (không có đường dự phòng). Xác nhận bằng **một** trong hai: F12 → lọc WS → `notification-hub` trạng thái `101`; hoặc log BE:
     ```
     grep -hE 'SignalR.Auth|connected to NotificationHub' /u01/ucrm/logs/log-*.txt | tail -5
     ```
     ra `[SignalR.Auth] CHAP NHAN … tenant=…` và `A client connected to NotificationHub` [LAB 06/12]. Access log Nginx chỉ ghi dòng `101` khi kết nối đóng, nên không thấy ngay là bình thường [SL].
   - Script CTI widget từ `cn247.basebs.com` trả `200` (cần rule V6) [chưa diễn tập]. Lỗi Google Fonts trên crm-root là bình thường khi offline.

### K19. Backup lần 2 và restore thử (chưa diễn tập ở LAB)
Trên DB01 [runbook cũ 6.8, sửa theo R5]:
```
sudo -iu postgres /usr/local/bin/pg-backup-uat.sh; echo "rc=$?"
ls -lh /var/lib/pgsql/backup/$(date +%F)/
```
**Mong đợi:** `rc=0`; có thêm `U02_….dump`. DB mẫu (template) bị bỏ qua: mất thì dựng lại từ crm-root.

Restore thử DB gốc và một tenant (tên DB thử không được có dạng `U02_<32 hex>`):
```
sudo -iu postgres
createdb -T template0 -O ucrm ucrm_restore_test
time /usr/pgsql-17/bin/pg_restore -d ucrm_restore_test --exit-on-error /var/lib/pgsql/backup/<ngày>/ucrm.dump; echo rc=$?
psql -d ucrm_restore_test -Atc 'SELECT count(*) FROM _shared.schema_migrations'
dropdb ucrm_restore_test
createdb -T template0 -O ucrm tenant_restore_test
time /usr/pgsql-17/bin/pg_restore -d tenant_restore_test --exit-on-error /var/lib/pgsql/backup/<ngày>/U02_<…>.dump; echo rc=$?
psql -d tenant_restore_test -Atc 'SELECT count(*) FROM _shared.schema_migrations'
psql -d "U02_<…>" -Atc 'SELECT count(*) FROM _shared.schema_migrations'
dropdb tenant_restore_test
exit
```
**Mong đợi [SL]:** `rc=0`; DB gốc `31`; hai số đếm tenant bằng nhau. Ghi thời gian vào CR. **Không** dùng `U01_KhoaBaoVe` làm tiêu chí (bảng rỗng, R5); khóa DataProtection kiểm ở K15.
**Nếu lỗi `must be owner of extension`** khi restore tenant (extension tenant thuộc `postgres`) → ghi lại, báo Đăng; không đổi cách cài extension onsite.

Restore thật (khi cần), các điểm phải nhớ [runbook cũ 6.8]:
- DB `ucrm` chưa có: `pg_restore --create --exit-on-error -d postgres …/ucrm.dump` (mang theo `search_path` và quyền mức DB). Đã tạo DB trước thì chạy thêm `ALTER DATABASE ucrm SET search_path = setting_root, public;` và `REVOKE CONNECT ON DATABASE ucrm FROM PUBLIC;`.
- `globals.sql` không có mật khẩu: đặt lại bằng `\password`; role `ucrm` phải đặt **đúng mật khẩu cũ** (chuỗi kết nối shard lưu mật khẩu này, #127).
- Dựng lại DB01: chạy lại phần `template1` của K9 bước 1 trước khi restore.
- Restore DB phải đi cùng **khóa DataProtection** đúng thời điểm (K15): giải `dpkeys-<ngày>.tgz` vào `/home/ucrm`, `chown -R ucrm:ucrm`, `restorecon -R /home/ucrm`, rồi start BE [SL].

## 5. Nghiệm thu

Cột "LAB" là mức đã chứng minh ngày 06/12 trên RHEL 9.4 (Đạt / Một phần / Chưa).

| # | Hạng mục | Cách kiểm | LAB |
|---|---|---|---|
| 1 | Service | App01: `systemctl is-active nginx redis ucrm-be`, `systemctl show -p NRestarts nginx redis ucrm-be`; DB01: `systemctl is-active postgresql-17`. Mọi `NRestarts=0` | Đạt (22:20, sau ~5 giờ chạy) |
| 2 | Cổng nghe | `ss -ltnp`. App01: 443, 22 ở IP ngoài; 6379 ở `127.0.0.1` và `::1`; 8888 chỉ `127.0.0.1`; không có 80. DB01: 5432 ở `127.0.0.1`, `::1`, IP DB01 | Một phần (8888, 443 đã kiểm) |
| 3 | Firewall | K6 và bảng test runbook cũ 5.3 (App01 → DB01:5432, App01 → 10.169.90.58:443, PC → App01:443) | Một phần (chỉ firewalld, không có firewall mạng) |
| 4 | uCRM | K14d, K14e, K16, K17, K18 đạt; file kiểm root và tenant in `XONG` | Đạt, trừ upload, tìm kiếm, thử lại mật khẩu mặc định |
| 5 | WebSocket | K18 bước 3 | Đạt (log BE) |
| 6 | Backup | Thư mục ngày có `BACKUP_OK`; cron có; restore thử K19 đạt; sáng hôm sau có thư mục mới, `ausearch -m AVC -ts today -c pg_dump` sạch | Một phần (chạy tay đạt; restore, chạy cron chưa) |
| 7 | Khóa DataProtection | K15: có file key, đã có bản tar 600 | Chưa (phát hiện R5, chưa có bước) |
| 8 | Secret | Lệnh `grep` secret ở K14a không ra dòng nào; `appsettings.Development.json`, `appsettings.json.orig` 600 root; `uat.key` 600; `/etc/ucrm/ucrm-be.env` 600; `/etc/redis/auth.conf` 640; `/root/ucrm-dpkeys` 700 | Một phần (env, `grep` đạt) |
| 9 | SELinux | `ausearch -m AVC,USER_AVC -ts today` không có lỗi của nginx, Host, redis, postgres | Một phần (không AVC ở các bước A11–A14) |
| 10 | DB | `SELECT rolname FROM pg_roles WHERE rolsuper` chỉ `postgres`; `pg_hba_file_rules` không có `trust`; `SELECT rolname FROM pg_authid WHERE rolcanlogin AND rolname <> 'postgres' AND (rolpassword IS NULL OR rolpassword NOT LIKE 'SCRAM-SHA-256$%');` không ra dòng nào; `ucrm` có `rolcreatedb` = `t` | Một phần (superuser, pg_hba đạt) |
| 11 | Kết nối DB | Câu `pg_stat_ssl` ở K14e: mọi dòng từ IP App01 `ssl = t`; ghi mức đỉnh `pg_stat_activity` khi test tải | Đạt (ssl) |
| 12 | Log | `grep -c -e '\[ERR\]' -e '\[FTL\]' /u01/ucrm/logs/log-$(date +%Y%m%d).txt`; trừ dòng Consul `localhost:8500` (`grep -c 8500`), đọc từng dòng còn lại | Đạt (LAB 22:20: 127 ERR = 120 Consul + 4 lỗi form bản mẫu do sai thứ tự + 3 BadRequest đăng nhập sai) |
| 13 | Gói cấu hình | Xuất rồi nhập thử Gói cấu hình tenant (Khối GOI của CR pha 2), ghi lỗi `must be owner of extension` nếu có | Chưa |

## 6. Rollback
Mọi bước rollback phải ghi trong CR. Trước khi rollback: chép bản dump DB01 và `/root/ucrm-dpkeys` ra ngoài VM.

**Toàn bộ:** IT VietBank revert snapshot V8 cả hai VM. Backup trên VM mất theo.

**Gói (theo ID ghi ở mỗi bước, mới trước cũ sau):**
- App01 `systemctl disable --now ucrm-be nginx redis`; DB01 `systemctl disable --now postgresql-17` (chỉ khi CR gỡ cả PostgreSQL).
- `dnfo history undo <ID>` từng transaction của mình, hoặc `dnfo history rollback <ID mốc K4>`. Đọc kỹ bảng trước khi trả lời `y`.
- `dnfo module reset redis`.
- `rpm -e` 4 key đã ghi ở K1 (3 nginx + 1 PGDG).

**`/etc`:** không bung toàn bộ tar vào `/`. Bung ra `/root/etc-pre`, so, trả đúng file cần (vd `chrony.conf`; bản gốc cũng có ở `/root/chrony.conf.rpmdefault`) [runbook cũ §9].

**App01 ngoài gói:**
- Xóa `/etc/systemd/system/ucrm-be.service`, `systemctl daemon-reload`.
- `semanage fcontext -d` 3 rule ở K13; `setsebool -P httpd_can_network_connect 0`.
- Nginx: xóa `conf.d/uat.conf`; đổi `default.conf.off` về `default.conf`.
- Khi CR ghi rõ (secret, dữ liệu khách hàng): `/etc/ucrm`, `/etc/redis/auth.conf`, `/etc/nginx/ssl/`, `/root/uat.csr`, `/var/lib/redis/`, `/u01/ucrm` (có file upload), `/opt/bundle` (có `appsettings.Development.json`). `userdel -r ucrm` xóa luôn `/home/ucrm/.aspnet` (khóa DataProtection): chỉ làm sau khi đã có bản K15.
- firewalld: `--remove-service=https --add-service=cockpit --add-service=dhcpv6-client`, `--reload`.

**DB01 ngoài gói:** trả `postgresql.auto.conf.pre` (restart), `pg_hba.conf.pre` (reload); xóa `/etc/cron.d/pg-backup-uat`; gỡ 2 rich rule, thêm lại `cockpit`, `dhcpv6-client`. PGDATA chỉ xóa khi CR ghi rõ.

**uCRM trên DB01** (dừng `ucrm-be` trước; bằng `postgres`): làm đúng khối `\gexec` của runbook cũ §9 (liệt kê DB của `ucrm`, chỉ được có `ucrm`, `u02_tpl_…`, `U02_…`; bỏ cờ `IS_TEMPLATE`; `DROP DATABASE … WITH (FORCE)`; `REASSIGN/DROP OWNED`; bỏ 5 extension ở `template1`; `DROP ROLE ucrm`).

## 7. Việc còn mở
- **Diễn tập lại trên RHEL 9.8** (G2 còn mở): bộ gói onsite (nginx.org 1.30.5, PGDG rhel9.8) chưa chạy lần nào; cần ISO RHEL 9.8 cho LAB (#144, CR pha 1 L2). Kết quả 9.4 không thay được 9.8 (policy SELinux, OpenSSL, module AppStream).
- **Đã chốt 06/12 (Đăng):** không mang bộ PGDG `rhel9.6` làm dự phòng (nhánh N96). VM không phải RHEL 9.8 thì dừng ở K2 (D0), xử lý qua CR riêng (§2).
- **Còn mở:** có mang gói Redis remi làm dự phòng D2 không (chưa diễn tập, có thể bị từ chối do modular).
- **#81, #151 (điều kiện đi onsite):** VietBank xác nhận bằng văn bản minor RHEL thật của VM và bản `openssl-libs` (sheet chỉ là sizing đề xuất). Không có nhánh dự phòng, nên phải có trước ngày onsite.
- **#150:** có lên PG 17.12 / Nginx 1.30.8 không (bản mới phải quét và diễn tập lại).
- **#152:** nơi lưu khóa DataProtection, có khóa cấu hình lưu vào DB không; lịch backup tự động thư mục khóa.
- **#127:** `ShardsNode:MaHoaMatKhau`, `ConfigPackage:SigningKey`, `AdminApi`, Consul `localhost:8500`, pool tenant, đổi mật khẩu role `ucrm`. `AuditLog:TrustedProxies` đã trả lời bằng LAB (mảng).
- **#75:** IP plan LAB .109–.111 (người giữ IP plan LAB chưa xác nhận).
- **#108** domain, **#113** cổng 8585 CTI, **#111** bản build sạch file Development/`.pdb`.
- **Chưa diễn tập ở LAB:** upload và tìm kiếm trên tenant; thử lại mật khẩu mặc định sau khi đổi; backup qua cron và restore thử (K19); xuất/nhập Gói cấu hình (§5 dòng 13); sao lưu khóa DataProtection (K15); nghiệm thu đầy đủ (A17); snapshot S1; fapolicyd; repo Satellite (LAB chỉ dùng ISO); phần gõ tay trên console (LAB dán qua SSH).
- **Hỏi dev/anh QuangBA:** menu "Đổi mật khẩu" stub và icon đổi mật khẩu ẩn sát icon xóa (R6); script khởi tạo không gieo Ngành nghề (R8); thứ tự "Dựng database mẫu" rồi Lưu không được form ép (R9); WRN EventBus `ucrm_create_tenant` không có subscriber; nhãn `LOCAL` trên crm-root khi chạy Production; 404 `thuong-hieu/theo-host`.
- **DWH:** Phụ lục A, chặn bởi #111, #112.

## 8. Thay đổi so với runbook cũ

| # | Phát hiện LAB 06/12 | Mục cũ | Đã sửa ở bản này |
|---|---|---|---|
| R1 | `dnf history list \| head -2` chỉ in dòng subscription | 4.3, 4.4, 6.1, 7.2 | §3 quy ước 5; K4, K7, K11, K12 dùng `dnf history list 2>/dev/null \| grep -E '^ *[0-9]+ ' \| head -1` |
| R2 | Khối có `dnf install` hỏi `[y/N]` nuốt dòng kế tiếp | 4.4, 6.1, 7.2, 7.3 | §3 quy ước 4; mọi lần cài tách `--assumeno` (dừng nếu Upgrading/Downgrading/Removing/Error) rồi `-y` ở khối riêng |
| R3 | `SHOW ssl` cùng phiên với reload ra `off` | 6.4 | K7: `SHOW ssl` thành lệnh riêng |
| R4 | `AuditLog__TrustedProxies` phải là mảng; Consul refused 5 phút/lần | 7.6b, 7.6d | K14b dùng `AuditLog__TrustedProxies__0=127.0.0.1`; K14d, §5 dòng 12 coi Consul là chấp nhận được |
| R5 | Khóa DataProtection ở `/home/ucrm/.aspnet/DataProtection-Keys/`, `U01_KhoaBaoVe` = 0 | 7.1, 6.7 ghi chú, 6.8 (restore "số khóa > 0", "dump chứa khóa") | Bỏ mọi khẳng định khóa nằm trong DB; thêm K15 (sao lưu thư mục khóa), K19 bỏ tiêu chí `U01_KhoaBaoVe`, restore phải kèm khóa; rollback nhắc `userdel -r` xóa khóa; §5 dòng 7 |
| R6 | Menu "Đổi mật khẩu" là stub; đường đúng là icon ẩn ở thẻ user root | 7.11 bước 1 | K17 bước 1 |
| R7 | Mật khẩu web: ≥ 8, hoa, thường, số, ký tự `@#$%^&+=`; "chỉ chữ và số" chỉ cho role DB | 6.6 (quy tắc chung), 7.11 | §1.4, K17 bước 1 và 6 |
| R8 | `U01_Industry` trống, form Bản mẫu DB cần Ngành nghề | 7.11 | K17 bước 3 |
| R9 | Phải "Dựng database mẫu" trước, Lưu sau; 295 = 158 + 134 + 3 đã khớp | 7.11 bước 4 (dự kiến [SL]) | K17 bước 5, kết quả mong đợi thành số đo LAB |

Thay đổi khác:
- **Điều kiện OS theo OpenSSL** (#151): thêm §2 và D0; kiểm `openssl-libs` ở K2. Onsite chỉ một bộ gói rhel9.8; không mang bộ `rhel9.6` dự phòng (Đăng chốt 06/12). Cách LAB chạy trên 9.4 ghi ở Phụ lục B.
- **chrony** không có trên minimal: K2 ghi "not installed" là bình thường; K4 thêm `systemctl enable chronyd` (L6) và sửa `chrony.conf` bằng `sed` thay `vi`.
- **4 gpg-pubkey** (không phải 2): K1 lưu danh sách trước khi import, rollback `rpm -e` cả 4.
- **Mật khẩu role:** chỉ `\password`; cảnh báo không tự tính SCRAM verifier.
- **`curl --cacert`** dùng file CA gốc VietBank (không dùng `uat.crt` như khi tự ký); thêm `openssl verify` và so public key với key K5.
- **CSR** chuyển lên ngày đầu (K5) vì chờ IT ký.
- **Phiên idle của BE** vào DB mẫu không cản tạo tenant (runbook cũ 7.11 bước 3 đòi "không ra dòng nào").
- **`/health/*` qua Nginx ra 404** là đúng thiết kế; 404 `thuong-hieu/theo-host`, WRN EventBus, nhãn `LOCAL` là ghi nhận không chặn.
- **WebSocket:** xác nhận bằng log BE hoặc F12 `101`, không dựa vào access log Nginx.
- **ISO:** installer eject CD; `/mnt/iso` không vào `fstab` (mount lại sau reboot).
- Bỏ khỏi phần onsite: DWH (Phụ lục A), mọi bước riêng của LAB (Phụ lục B).

## Phụ lục A. DWH (chưa diễn tập)
LAB bỏ qua DWH. Khi làm DWH, dùng nguyên các mục của runbook cũ và áp các sửa R1, R2, R3 (cách gõ `dnf`, `SHOW ssl`):
- Bundle: runbook cũ 2.2 #4 (ASP.NET Core 8.0.34), #8 (BE DWH, **bản build lại theo #111**), #9 (FE DWH), #10 (script DB DWH); 2.3 bước 2.
- Firewall: runbook cũ 5.1 rule 6 (App01 → MongoDB 27017, #98).
- DB01: runbook cũ 6.6 (`dwh_app`, `dwh_db`, script `V1.0.2_khoi_tao_dwh_db.sql`); thêm dòng `hostssl dwh_db dwh_app <IP App01>/32 scram-sha-256` vào pg_hba. Lưu ý: 6.6 tạo `dwh_db` **trước** khi cài extension vào `template1`; nếu làm DWH sau K9 thì tạo `dwh_db` với `TEMPLATE template0` [SL].
- App01: runbook cũ 7.1 (user `dwh`, thư mục), 7.4 (runtime .NET 8), 7.5a, 7.5b, 7.7 (env, unit `dwh-be`), khối DWH trong 7.10, phần DWH ở 7.11, §8 dòng 5, §9 phần DWH.
- Phải kiểm lại khi diễn tập: DWH có thật lưu khóa DataProtection trong DB không (runbook cũ 7.1 ghi theo dll; uCRM đã sai ở điểm này, R5); cổng, Nginx `/dwh_be`, admin đầu tiên, `Security:Keys`, `OutboundNetworkGuard` (#112).

## Phụ lục B. Khác biệt LAB và VietBank
| Mục | LAB 06/12 | VietBank onsite |
|---|---|---|
| OS | RHEL 9.4, `openssl-libs-3.0.7` | RHEL 9.8 theo sheet (#81) |
| Gói | PGDG `17.10-1PGDG.rhel9.6` (cả 4 gói chỉ cần `OPENSSL_3.0.0`) + module RHEL `nginx:1.24` (DC2 của CR pha 2). Nginx module để server mặc định trong `nginx.conf`: LAB comment dòng 37–53 (backup `nginx.conf.orig`), dùng `listen 443 ssl http2;`, rollback thêm `dnf module reset nginx` | PGDG `17.10-2PGDG.rhel9.8` + nginx.org 1.30.5 (chưa diễn tập). **Không mang bộ `rhel9.6`** (Đăng chốt 06/12). Muốn dùng cách của LAB thì phải qua CR riêng: đóng gói lại, quét lại, diễn tập lại |
| Repo | ISO 9.4 gắn ổ CD | ISO 9.8 hoặc Satellite/repo nội bộ |
| Cách chạy | Claude chạy qua khóa SSH riêng cho LAB (DC1 của CR pha 2), `bash -s` cần `shopt -s expand_aliases` | Người onsite gõ tay trên console/SSH theo runbook này |
| Mật khẩu | Sinh ngẫu nhiên trên VM, lưu file tạm trên VM, đặt bằng `\set pw` + `ALTER ROLE … PASSWORD :'pw'` | Sinh trong password manager, nhập ở `\password`, `read -rs`, form web |
| Chứng chỉ web | Tự ký CSR trên App01 (90 ngày), import vào máy trạm | IT VietBank ký CSR, PC tin CA VietBank |
| DNS | Dòng hosts trên máy trạm | Bản ghi DNS của VietBank |
| NTP | AD LAB | NTP nội bộ VietBank |
| Firewall | Chỉ firewalld; không có rule mạng, không có CTI | Firewall mạng theo V6 |
| DWH, fapolicyd | Không làm | DWH theo Phụ lục A khi có #111; fapolicyd tùy hardening |
| Đưa bundle | `scp` qua VPN, ~9,5 phút/VM | SFTP qua jump host hoặc media đã quét |

## Lịch sử
- 2026-12-06: tạo bản runbook thực thi onsite từ runbook cũ, CR pha 1, CR pha 2 (kết quả LAB 06/12) và [[open-questions]] (#75, #81, #127, #150–#152). Đã sửa R1–R9, thêm §2 chọn nhánh theo OpenSSL, K15 sao lưu khóa DataProtection, tách DWH thành Phụ lục A. Chưa chạy lệnh nào trên máy VietBank. Vai doc-scribe.
- 2026-12-06: agent chính kiểm chéo với CR pha 2: điền đường dẫn script DB `Scripts/DefaultTemplate.sql` (ảnh form Đăng gửi), `find -mmin`. Đăng chốt **không mang bộ PGDG `rhel9.6` dự phòng** → bỏ nhánh N96 khỏi phần onsite (§1.1, §1.2, §1.4, §2, D0, K0, K2, K7, K11, K16, §6); VM không phải RHEL 9.8 hoặc thiếu `OPENSSL_3.5.0` → D0 ở K2. Cách LAB chạy trên 9.4 giữ ở Phụ lục B.
