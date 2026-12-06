---
type: runbook
status: draft
updated: 2026-12-06
tags: [runbook, huong-dan, ucrm, ucrm-v5, vietbank, uat, onsite, offline, rhel9, postgresql, nginx, redis, app-ops, db-keeper]
---
# Hướng dẫn triển khai uCRM 5.1.0 UAT tại VietBank (onsite, không Internet)

> **Dùng cho ngày 07/12/2026.**
> - Đăng tự làm onsite, gõ lệnh trên máy của VietBank. VietBank không có Internet, onsite không dùng được AI (email anh Phong 02/12). Tài liệu này **tự đủ**: in ra hoặc mở trên điện thoại là làm được, không cần mở vault hay hỏi ai.
> - Sinh từ runbook onsite [[vietbank-ucrm-5.1.0-uat-onsite-offline]] ngày 06/12/2026. Vài đoạn chép thêm từ runbook cũ [[vietbank-ucrm-uat-standalone-offline]], có ghi nguồn.
> - **Giữ nguyên số khối K0–K20 của runbook onsite**, để CR [[2026-12-07-vietbank-ucrm-uat-build]] (CR-VB-UCRM-UAT) và runbook trỏ được. Thứ tự chạy trong ngày không theo số: xem Phần D.
> - **Đã diễn tập uCRM trên LAB RHEL 9.4 ngày 06/12** ([[2026-12-05-ucrm-5.1.0-lab-app]]). **Chưa diễn tập trên RHEL 9.8**: bộ gói Nginx 1.30.5 (nginx.org) và PostgreSQL `17.10-2PGDG.rhel9.8` chưa chạy lần nào. VM đúng 9.8 thì ngày 07/12 là lần chạy đầu.
> - Chỉ chạy khi Đăng đã gõ "DUYỆT CR-VB-UCRM-UAT" và VietBank đã phê duyệt.
> - Tài liệu không chứa mật khẩu, khóa hay token. Mật khẩu lấy từ password manager, nhập ở prompt ẩn.

Khách hàng: [[VietBank]] · CR onsite: [[2026-12-07-vietbank-ucrm-uat-build]] · Runbook onsite: [[vietbank-ucrm-5.1.0-uat-onsite-offline]] · Runbook cũ: [[vietbank-ucrm-uat-standalone-offline]] · CR LAB pha 2: [[2026-12-05-ucrm-5.1.0-lab-app]]

**Nhãn nguồn:**
- **[LAB 06/12]**: đo thật khi diễn tập (RHEL 9.4, lệnh dán qua SSH, không gõ tay).
- **[runbook cũ §x]**: chép từ runbook cũ. **[KTC]**: kiến thức chung, chưa kiểm. **[SL]**: suy luận.
- **[thêm]**: lệnh không có trong runbook onsite, nguồn ghi ngay cạnh.
- **R1–R9**: 9 lỗi của runbook cũ phát hiện ở LAB 06/12, đã sửa sẵn trong các lệnh dưới (runbook onsite §8).

**Mục lục:** A. Tóm tắt một trang · B. Việc làm tối nay · C. Phiếu yêu cầu IT VietBank · D. Lịch trình ngày onsite · E. Quy ước gõ lệnh, điểm dừng · F. Từng bước K0–K20 · G. Nghiệm thu, bàn giao, phiếu ghi kết quả · H. Gặp lỗi thì làm gì · I. Rollback · Phụ lục 1. Giá trị điền tay · Phụ lục 2. Việc còn mở

---

## Phần A. Tóm tắt một trang

**Mục tiêu ngày 07/12:** cài uCRM 5.1.0 môi trường UAT, mô hình standalone, lên 2 VM do VietBank cấp.
- **DB01:** PostgreSQL 17.10; DB gốc `ucrm` (31 migration), DB mẫu, một DB tenant thử; backup `pg_dump` hằng đêm lúc 01:30.
- **App01:** Nginx 1.30.5 (HTTPS 443), FE uCRM (`/ucrm-tenant/`, `/ucrm-root/`), BE uCRM `Host` (chỉ nghe `127.0.0.1:8888`), Redis.
- Domain `callcenter-uat.vietbank.com.vn`: đã cố định trong bản build FE, anh Phong chưa chốt chính thức (#108). Chứng chỉ web do IT VietBank ký.
- Người làm: Đăng. Standby phần ứng dụng: anh QuangBA (DevOps).

**Phạm vi**

| Có | Không (để đợt sau) |
|---|---|
| K1–K20: bundle, OS, firewalld, PostgreSQL, Redis, Nginx, BE và FE uCRM, sao lưu khóa DataProtection, đổi mật khẩu root, Bản mẫu DB, 1 tenant thử, backup và restore thử, nghiệm thu | DWH (chặn bởi #111, #112); tích hợp IC, IBOX, CTI, email, MongoDB và các rule firewall tích hợp; CTI cổng 8585 (#113); Redis nhánh remi; PgBouncer, HA, Chromium; đổi domain |

**"Xong" trông thế nào**
- **Mức 1, mục tiêu tối thiểu trong ngày (K1–K15):** DB01 `postgresql-17` active, DB `ucrm` có 31 migration, file kiểm root in `XONG`, backup đầu tiên có `BACKUP_OK`. App01 `ucrm-be` active, `NRestarts=0`, `/health/ready` ra `200` qua `127.0.0.1:8888`; khóa DataProtection đã sao lưu. CSR đã nằm ở IT VietBank.
- **Mức 2, hoàn tất (K16–K20):** từ PC VietBank mở `https://callcenter-uat.vietbank.com.vn/ucrm-root/` không lỗi chứng chỉ; mật khẩu mặc định `admin@ucrm.local` đã đổi; DB mẫu dựng với đúng 295 lỗi (158 + 134 + 3); tenant thử đăng nhập được, WebSocket nối; restore thử đạt; bảng nghiệm thu Phần G điền đủ.

**Điểm có thể làm dừng cả ngày**
1. **OS không phải RHEL 9.8**, hoặc `openssl-libs` không có `OPENSSL_3.5.0` (K2, D0). Không mang bộ gói dự phòng (Đăng chốt 06/12): dừng phần cài, xử lý bằng CR riêng.
2. **Bundle chưa quét xong, chưa vào tới `/tmp`.** Vẫn làm được K2 → K3 → K4 → K5 → K6 (các khối này không dùng `/opt/bundle`, agent chính đã kiểm), rồi làm K1 khi bundle vào tới `/tmp`, sau đó K7 trở đi.
3. **Chưa có quyền SSH hoặc console** trên 2 VM (tài khoản sudo hoặc root).
4. **Không có ISO RHEL 9.8 gắn ổ CD (Connected) và không có repo nội bộ:** không cài được gói OS (từ K3).
5. **Chưa có chứng chỉ IT ký:** dừng sau K15; K16–K20 (phần web) làm ngày khác.

**Thời lượng ước tính** (cột "Ước onsite" của runbook onsite, [SL]; LAB nhanh hơn nhiều vì dán lệnh qua SSH):
- K1–K15 khoảng 6,5 giờ gõ tay; K16–K20 khoảng 3,75 giờ; tổng khoảng 10,3 giờ, **chưa tính** thời gian chờ IT (quét bundle, snapshot, ký CSR).
- Nên tính 1,5–2 ngày: ngày 07/12 đặt mục tiêu Mức 1; Mức 2 khi có chứng chỉ.

---

## Phần B. Việc làm tối nay trước khi đi

Gate G1–G8 là điều kiện tiên quyết trong CR [[2026-12-07-vietbank-ucrm-uat-build]]: thiếu gate nào thì không bắt đầu phần cài.

- [ ] **Chép bundle về máy** (chuẩn bị cho G2; Đăng tự đăng nhập root Stage). PowerShell:
  ```
  scp root@172.23.90.111:/tmp/bundle-ucrm.tar "$HOME\Downloads\bundle-ucrm.tar"
  Get-FileHash "$HOME\Downloads\bundle-ucrm.tar" -Algorithm SHA256
  ```
  Phải ra `C42086B042C1C9636E25DF4DAC3B15037DAAC65B6B2D8DA098950DAA25170AC4`; kích thước 124.385.280 byte (xem Properties). Khác thì chép lại, tối đa 2 lần. Sau đó chép sang media theo thủ tục VietBank (hỏi ở G2).
- [ ] **Tài liệu:** xuất PDF tài liệu này, chép lên điện thoại. In giấy ít nhất Phần C (đưa IT), E, F, G3 (phiếu ghi kết quả), H, Phụ lục 1. Nếu VietBank đồng ý C10: chép thêm file `.md` này (không chứa secret) vào cùng media để quét, để copy lệnh trên máy VietBank.
- [ ] **G1. OS:** nhắn hoặc gọi IT VietBank (tối nay hoặc sáng sớm) nhờ chạy trên **cả 2 VM** và gửi lại kết quả:
  ```
  cat /etc/redhat-release; rpm -q openssl-libs
  rpm -q --provides openssl-libs | grep -oE 'OPENSSL_3\.[0-9]+\.0' | sort -uV | tail -1
  ```
  Phải ra `release 9.8` và `OPENSSL_3.5.0` (dòng 2 lấy từ K2). Không phải → chưa đi cài (D0), báo anh Phong; xử lý bằng CR riêng.
- [ ] **G2. Bundle:** hỏi IT thủ tục đưa file vào và quét: ai quét, mất bao lâu, nhận media gì, chép vào `/tmp` của 2 VM bằng cách nào. Đưa IT thông tin ở C7.
- [ ] **G3. Quyền:** tài khoản sudo hoặc root trên 2 VM, console vCenter dự phòng, SSH từ máy quản trị (rule 11).
- [ ] **G4. Rule firewall** cần cho ngày cài: 1, 5, 11, 12; thêm 2 (DBA) và 13 (repo qua mạng) nếu cần (C3).
- [ ] **G5. Snapshot:** hẹn IT chụp snapshot 2 VM sau K2, trước K1 và muộn nhất trước K3 (C8).
- [ ] **G6. Password manager** (không ghi ra giấy, vault, chat):
  - role DB `ucrm`: chỉ chữ và số, từ 24 ký tự (nằm trong connection string; có thể phải gõ tay trên console);
  - role DBA (tên do Đăng chọn, ghi ở Phụ lục 1): chỉ chữ và số, từ 24 ký tự;
  - mật khẩu web mới cho `admin@ucrm.local` và admin tenant thử: ≥ 8 ký tự, có chữ hoa, chữ thường, số và 1 ký tự trong `@#$%^&+=` (quy tắc FE, R7);
  - (tùy chọn) admin tenant thứ hai, nếu làm nghiệm thu dòng 13 (Gói cấu hình).
- [ ] **G7. CR đã duyệt:** Đăng gõ "DUYỆT CR-VB-UCRM-UAT" kèm câu chấp nhận rủi ro bộ gói rhel9.8 chưa diễn tập; VietBank phê duyệt theo quy trình của VietBank.
- [ ] **G8. Người:** đầu mối IT VietBank onsite; lịch ký CSR (C5: ký trong ngày được không, ai ký, trả file qua đâu, file CA gốc nhận ở đâu); anh QuangBA biết lịch 07/12 để standby (lỗi D3, D4, `ERROR: [nang-cap]`). Ghi tên, số điện thoại vào Phụ lục 1.
- [ ] **Giá trị cho `/root/uat.env`:** IP App01, IP DB01, subnet quản trị, IP NTP (Phụ lục 1). Thiếu thì hỏi IT sáng mai, trước K3.
- [ ] Nắm các câu hỏi còn mở: #108 (domain), #113 (CTI 8585), #127 (cấu hình uCRM), #151 (OS, OpenSSL), #152 (khóa DataProtection). Chỉ #151 chặn ngày cài.

---

## Phần C. Phiếu yêu cầu IT VietBank

*(Phần này viết để in hoặc gửi riêng cho IT VietBank.)*

- **Kính gửi:** Phòng Công nghệ thông tin, Ngân hàng VietBank
- **Từ:** BaseBS, đơn vị triển khai hệ thống uCRM
- **Về việc:** chuẩn bị hạ tầng cài đặt uCRM 5.1.0 môi trường UAT, ngày 07/12/2026

BaseBS dự kiến cài đặt uCRM 5.1.0 môi trường UAT (mô hình standalone: một máy ứng dụng App01, một máy cơ sở dữ liệu DB01) tại VietBank ngày 07/12/2026. Việc cài đặt không cần kết nối Internet. Thời gian dự kiến 1–2 ngày làm việc; phần kiểm tra trên web phụ thuộc thời gian ký chứng chỉ (C5). BaseBS kính nhờ anh/chị chuẩn bị các hạng mục dưới đây và cử một đầu mối hỗ trợ trong ngày cài đặt.

### C1. Máy ảo

| Máy | Vai trò | vCPU | RAM | Disk | Hệ điều hành |
|---|---|---|---|---|---|
| App01 | Web và ứng dụng uCRM | 4 | 8 GB | 80 GB | Red Hat Enterprise Linux 9.8 |
| DB01 | Cơ sở dữ liệu PostgreSQL | 4 | 8 GB | 100 GB | Red Hat Enterprise Linux 9.8 |

- **Hệ điều hành phải đúng RHEL 9.8**, vì gói cài đặt đã chuẩn bị cho phiên bản này. Kính nhờ anh/chị chạy lệnh sau trên cả 2 máy và gửi lại kết quả trước ngày cài đặt:
  ```
  cat /etc/redhat-release; rpm -q openssl-libs
  ```
- Hostname theo quy ước của VietBank; IP tĩnh; DNS nội bộ đã cấu hình trên máy.
- Nguồn cài gói hệ điều hành, chọn một trong hai:
  - File ISO **RHEL 9.8 DVD** (bản đầy đủ, có BaseOS và AppStream, cùng phiên bản với máy) gắn vào ổ CD/DVD của **cả 2 máy**, trạng thái **Connected**. Sau khi cài hệ điều hành, trình cài đặt thường tự tháo đĩa; nhờ anh/chị gắn lại.
  - Hoặc máy đã kết nối Satellite hoặc repo nội bộ có BaseOS và AppStream của RHEL 9.8 (cần thêm rule 13, mục C3).
- SELinux giữ chế độ **Enforcing**: BaseBS cài đặt theo chế độ này, không yêu cầu tắt.
- firewalld trên máy để chạy; BaseBS chỉ mở đúng các cổng cần thiết. Nếu chuẩn của VietBank là tắt firewalld, xin báo trước.
- Nếu có phân vùng riêng `/u01`, xin không đặt tùy chọn `noexec` (ứng dụng chạy từ `/u01`).
- Xin cho biết máy có bật fapolicyd, chế độ FIPS hoặc bộ hardening (CIS…) không.

### C2. Tài khoản và quyền truy cập
- Tài khoản có quyền sudo (hoặc root) trên cả 2 máy, dùng được trong ngày cài đặt.
- Quyền mở console qua vCenter (hoặc tương đương) để dự phòng khi mất kết nối SSH.
- Một PC trong mạng VietBank để thao tác (C9, C10).

### C3. Rule firewall mạng
Theo bảng firewall đã trao đổi (sheet "Vietbank-System infor - Sizing Firewall UCRM V5", phần UAT), bổ sung rule 11–14. Cột cuối cho biết rule nào cần mở **trước ngày cài đặt**; các rule còn lại phục vụ tích hợp ở giai đoạn sau.

| # | Nguồn | Đích | Cổng | Mục đích | Cần cho ngày cài đặt |
|---|---|---|---|---|---|
| 1 | Máy người dùng (agent, supervisor) | App01 | 443/tcp | Truy cập web uCRM | **Có** |
| 2 | Subnet quản trị (DBA) | DB01 | 5432/tcp | Quản trị cơ sở dữ liệu | **Có**, nếu DBA cần truy cập |
| 3 | Máy quản trị | IC, CTI, IBOX | 443/tcp | Cấu hình tích hợp | Sau |
| 4 | Máy người dùng | `cn247.basebs.com` (10.169.90.58) | 443/tcp | Trình duyệt tải thành phần CTI | Sau |
| 5 | App01 | DB01 | 5432/tcp | Ứng dụng kết nối cơ sở dữ liệu | **Có** |
| 6 | App01 | MongoDB của hệ thống CRM cũ | 27017/tcp | Chuyển dữ liệu | Sau, đang chờ xác nhận vị trí MongoDB |
| 7 | IC (IP IC App) | App01 | 443/tcp | Tích hợp IC | Sau |
| 8 | IBOX (IP IBOX App) | App01 | 443/tcp | Tích hợp IBOX | Sau |
| 9 | CTI 10.169.182.91, 10.169.182.92 | App01 | 8585/tcp | Tích hợp CTI | Sau, cổng đang chờ hai bên thống nhất |
| 10 | App01 | `cn247.basebs.com` (10.169.90.58) | 443/tcp | Ứng dụng gọi CTI | Sau |
| 11 | Máy quản trị, jump host | App01, DB01 | 22/tcp | SSH quản trị | **Có** |
| 12 | App01, DB01 | DNS, NTP nội bộ VietBank | 53/udp+tcp, 123/udp | Phân giải tên, đồng bộ giờ | **Có** |
| 13 | App01, DB01 | Satellite hoặc repo nội bộ | 443/tcp (hoặc 80) | Cài gói hệ điều hành | **Có**, chỉ khi dùng repo qua mạng thay cho ISO |
| 14 | App01 | Mail server VietBank | 993/tcp, 587/tcp (hoặc 443 nếu dùng OWA) | Kênh email của uCRM | Sau |

- Firewall stateful chỉ cần mở chiều từ Nguồn tới Đích.
- Rule 4 và 10 có đích ở hạ tầng BaseBS; hai bên phối hợp mở ở giai đoạn tích hợp.
- BaseBS **không** yêu cầu mở Internet. Các tính năng cần Internet sẽ không dùng ở UAT: captcha của biểu mẫu Internet Form, thêm hộp thư bằng OAuth Google/Microsoft, font Google trên trang quản trị (chỉ ảnh hưởng hiển thị).

### C4. Bản ghi DNS
- `callcenter-uat.vietbank.com.vn` → IP App01, phân giải được từ PC người dùng UAT.
- Tên miền này đã cấu hình sẵn trong bản build giao diện uCRM. Nếu VietBank cần tên miền khác, xin báo trước, vì BaseBS phải build lại giao diện.

### C5. Chứng chỉ web (HTTPS)
- Sáng ngày cài đặt, BaseBS sinh khóa riêng và file yêu cầu ký (CSR) ngay trên App01 cho tên `callcenter-uat.vietbank.com.vn`. **Khóa riêng không rời máy**; BaseBS chỉ gửi file CSR.
- Kính nhờ IT VietBank ký CSR bằng CA nội bộ và gửi lại, dạng PEM (văn bản bắt đầu bằng `-----BEGIN CERTIFICATE-----`):
  - chứng chỉ server;
  - chứng chỉ CA trung gian (nếu có);
  - chứng chỉ **CA gốc** (để kiểm tra chuỗi chứng chỉ trên máy).
- PC người dùng UAT cần tin CA này.
- Xin cho biết trước thời gian ký (ký được trong ngày hay cần vài ngày) và người phụ trách.

### C6. NTP và DNS
- IP máy chủ NTP nội bộ, để BaseBS cấu hình đồng bộ giờ trên 2 máy.
- Xác nhận DNS nội bộ đã cấu hình trên 2 máy.

### C7. Quét bảo mật và chép bộ cài vào máy
- File `bundle-ucrm.tar`, kích thước **124.385.280 byte**, SHA-256 `c42086b042c1c9636e25df4dac3b15037daac65b6b2d8da098950daa25170ac4`.
- Kính nhờ IT/Security VietBank quét file này, rồi chép vào thư mục **`/tmp`** của **cả 2 máy**, giữ nguyên tên `/tmp/bundle-ucrm.tar`, không giải nén.
- Bên trong có 14 file:

| # | Đường dẫn trong gói (`bundle/`) | Kích thước (byte) | Nội dung |
|---|---|---|---|
| 1 | `MANIFEST.sha256` | | Danh sách SHA-256 của 13 file còn lại |
| 2 | `keys/nginx_signing.key` | 11.809 | Khóa công khai ký gói của nginx.org |
| 3 | `keys/PGDG-RPM-GPG-KEY-RHEL` | 2.484 | Khóa công khai ký gói của PostgreSQL (PGDG) |
| 4 | `rpms/nginx/nginx-1.30.5-1.el9.ngx.x86_64.rpm` | 1.085.857 | Nginx 1.30.5 |
| 5 | `rpms/pgdg/postgresql17-17.10-2PGDG.rhel9.8.x86_64.rpm` | 2.007.616 | PostgreSQL 17.10, client |
| 6 | `rpms/pgdg/postgresql17-contrib-17.10-2PGDG.rhel9.8.x86_64.rpm` | 743.233 | PostgreSQL 17.10, contrib |
| 7 | `rpms/pgdg/postgresql17-libs-17.10-2PGDG.rhel9.8.x86_64.rpm` | 350.302 | PostgreSQL 17.10, thư viện |
| 8 | `rpms/pgdg/postgresql17-server-17.10-2PGDG.rhel9.8.x86_64.rpm` | 7.325.341 | PostgreSQL 17.10, server |
| 9 | `ucrm/be/si_ai_ucrm_be-v5.1.0.zip` | 89.011.209 | Ứng dụng uCRM 5.1.0, backend |
| 10 | `ucrm/fe/si_ai_ucrm_fe-1822c0e9.zip` | 23.637.251 | Ứng dụng uCRM 5.1.0, giao diện |
| 11 | `ucrm/db/init/ucrm_root_V031.sql` | 129.630 | Script khởi tạo cơ sở dữ liệu |
| 12 | `ucrm/db/init/README-khoi-tao.md` | 7.022 | Hướng dẫn của script khởi tạo |
| 13 | `ucrm/db/check/nang_cap_root_v5.0.9_len_v5.1.0.sql` | 7.119 | Script kiểm tra phiên bản cơ sở dữ liệu |
| 14 | `ucrm/db/check/nang_cap_tenant_v5.0.9_len_v5.1.0.sql` | 43.776 | Script kiểm tra phiên bản cơ sở dữ liệu |

- **Dòng 9, 10** là đúng hai gói ứng dụng BaseBS đã gửi đường link ngày 20/11/2026 (gửi anh Phục); VietBank đã báo quét xong chiều 01/12/2026. SHA-256 để đối chiếu:
  - `si_ai_ucrm_be-v5.1.0.zip`: `7e7a080751af01abcad0e9e756533e8e5235fd049c5d711b88f25592588fdf51`
  - `si_ai_ucrm_fe-1822c0e9.zip`: `c25246291d782eaf4ebff6ac37a8fef08ddde912d97ccce73f68eab6a170d7b7`
- **Các file còn lại chưa qua quét của VietBank:** gói RPM PostgreSQL 17.10 (nguồn chính thức download.postgresql.org) và Nginx 1.30.5 (nguồn chính thức nginx.org), kèm khóa công khai ký gói của hai nguồn này; script SQL khởi tạo và kiểm tra cơ sở dữ liệu uCRM; file hướng dẫn của script. SHA-256 từng file có trong `MANIFEST.sha256`.

### C8. Snapshot
- Chụp snapshot cả 2 máy trước khi BaseBS bắt đầu thay đổi cấu hình (BaseBS báo thời điểm, ngay sau bước kiểm tra ban đầu chỉ đọc). Xin báo tên và giờ snapshot, và giữ snapshot đến khi BaseBS báo hoàn tất.

### C9. PC kiểm tra web
- Một PC trong mạng VietBank có trình duyệt Chrome hoặc Edge, tin CA nội bộ (C5), phân giải được tên miền (C4), được mở công cụ nhà phát triển (F12) và PowerShell (kiểm tra kết nối cổng 443).

### C10. (Tùy chọn) Giảm thao tác gõ tay
Cài đặt có nhiều file cấu hình dài; gõ tay dễ sai. Nếu quy định cho phép, kính nhờ anh/chị một trong hai:
- Cho SSH tới 2 máy từ PC có hỗ trợ sao chép, dán (PuTTY, MobaXterm hoặc tương đương), và chuyển file nhỏ (CSR, chứng chỉ) qua SFTP; hoặc
- Cho mang thêm một file văn bản hướng dẫn cài đặt (không chứa mật khẩu), quét cùng bộ cài, để sao chép lệnh.

BaseBS xin cảm ơn sự hỗ trợ của anh/chị.

#### Mẫu email hoặc tin nhắn (bản nháp, chưa gửi; Đăng tự gửi)
```
Kính gửi anh/chị [tên], Phòng CNTT VietBank,

BaseBS dự kiến cài đặt uCRM 5.1.0 môi trường UAT tại VietBank ngày 07/12/2026, bắt đầu lúc [giờ].
BaseBS gửi kèm phiếu chuẩn bị (mục C1 đến C10). Các mục cần có trước khi bắt đầu:
1. 2 VM App01, DB01 chạy RHEL 9.8. Nhờ anh/chị chạy lệnh sau trên cả 2 VM và gửi lại kết quả:
   cat /etc/redhat-release; rpm -q openssl-libs
2. ISO RHEL 9.8 DVD gắn ổ CD (Connected) cả 2 VM, hoặc repo nội bộ RHEL 9.8.
3. Tài khoản sudo (hoặc root) trên 2 VM, console vCenter dự phòng.
4. Rule firewall 1, 5, 11, 12 (thêm 2 và 13 nếu cần) theo bảng C3.
5. Quét và chép file bundle-ucrm.tar (124.385.280 byte,
   SHA-256 c42086b042c1c9636e25df4dac3b15037daac65b6b2d8da098950daa25170ac4) vào /tmp của cả 2 VM.
6. Snapshot 2 VM trước khi BaseBS bắt đầu thay đổi cấu hình.
7. IP máy chủ NTP nội bộ; bản ghi DNS callcenter-uat.vietbank.com.vn trỏ về IP App01.
8. Ký CSR cho callcenter-uat.vietbank.com.vn trong ngày (BaseBS sinh CSR trên App01 khoảng [giờ]);
   gửi lại chứng chỉ server, CA trung gian, CA gốc dạng PEM.
Nhờ anh/chị cho biết thủ tục mang file vào, thời gian quét bộ cài và người hỗ trợ trong ngày.

Trân trọng,
Đăng - BaseBS
```

---

## Phần D. Lịch trình ngày onsite

### D1. Thứ tự và mốc giờ gợi ý [SL]

| Giờ | Khối | Máy | Ghi chú |
|---|---|---|---|
| 08:00 | Gặp đầu mối IT, kiểm Phần C và gate G2–G5, G8 | — | Thiếu quyền, thiếu ISO/repo: chưa bắt đầu |
| 08:30 | **K2** khảo sát, chỉ đọc | DB01, App01 | D0 → dừng cả ngày |
| 08:50 | IT chụp snapshot (G5) | — | Ghi tên, giờ vào phiếu G3 |
| 09:00 | **K1** bundle | DB01, App01 | Bundle chưa tới `/tmp`: xem nhánh dưới bảng |
| 09:30 | **K3** repo, `uat.env` | DB01, App01 | |
| 09:50 | **K4** gói chung, NTP | DB01, App01 | |
| 10:20 | **K5** CSR, đưa IT ký ngay | App01 | Hẹn giờ trả chứng chỉ |
| 10:35 | **K6** firewalld | DB01, App01 | |
| 10:50 | **K7** PostgreSQL | DB01 | Cần K1 xong |
| 12:00 | Nghỉ trưa | | |
| 13:00 | **K8, K9, K10** | DB01 | K9 bước 2 phải xong trước K14 |
| 14:10 | **K11, K12, K13** | App01 | |
| 15:30 | **K14** BE | App01, DB01 | |
| 16:30 | **K15** sao lưu khóa | App01 | Mốc "xong Mức 1" |
| 16:40 | Có chứng chỉ: **K16**, rồi ngay **K17 bước 1** | App01, PC | Chưa có: dừng, hẹn ngày |
| Ngày sau | **K17–K20** | PC, App01, DB01 | |

- **Thứ tự bình thường:** K2 → snapshot → K1 → K3 → K4 → K5 → K6 → DB01 (K7 → K10) → App01 (K11 → K15) → chờ chứng chỉ → K16 → K20.
- **Bundle chưa quét xong:** K2 → snapshot → K3 → K4 → K5 → K6 (không dùng `/opt/bundle`), rồi K1 khi bundle vào tới `/tmp`, sau đó K7 trở đi.
- **K2 trước K1:** dừng sớm nếu OS sai, khi chưa đụng gì vào máy.
- **Snapshot** sau K2, trước K1, muộn nhất trước K3 (gate G5).
- **K5 làm sớm** để IT có thời gian ký. K5 chỉ cần biến `UAT_DOMAIN` của K3. LAB sinh CSR sau khi đã cài Nginx; làm K5 trước K11 chưa diễn tập ([SL]: không ảnh hưởng).
- **DB01 trước App01:** K14 cần K9 bước 2 xong và DB01 nhận kết nối 5432.
- Các khối "cả hai": làm xong trên DB01 rồi làm trên App01, hoặc xen kẽ 2 cửa sổ.

### D2. Phần chờ chứng chỉ
- Dừng sau K15 là trạng thái an toàn: BE chạy nhưng chỉ nghe `127.0.0.1:8888`; Nginx chưa bật (K16 mới `enable --now`), nên web chưa mở ra ngoài [SL].
- Hôm sau: đăng nhập, `sudo -i`, `source /root/uat.env`, làm tiếp từ K16.
- **Không để qua đêm** trạng thái Nginx đã chạy (K16) mà chưa đổi mật khẩu mặc định `admin@ucrm.local` (K17 bước 1): mật khẩu mặc định là công khai [SL, theo CR LAB pha 2 mục Rủi ro].

### D3. Thời lượng từng khối
Cột LAB đo khi dán lệnh qua SSH trên RHEL 9.4; cột "Ước onsite" là ước của runbook onsite [SL].

| Khối | Máy | Nội dung | LAB | Ước onsite |
|---|---|---|---|---|
| K0 | Văn phòng | Đóng gói bundle | ~5' | đã xong |
| K1 | App01, DB01 | Đưa bundle vào, kiểm MANIFEST, `rpm -K` | ~1' (chép qua VPN ~9,5'/VM) | 30' |
| K2 | App01, DB01 | Khảo sát chỉ đọc, kiểm OS/OpenSSL (D0) | ~1' | 20' |
| K3 | App01, DB01 | Repo OS (ISO), `/root/uat.env` | ~1' | 20' |
| K4 | App01, DB01 | Baseline `/etc`, gói chung, múi giờ, NTP | ~1–2' | 30' |
| K5 | App01 | Sinh khóa và CSR web, gửi IT ký | <1' | 15' + thời gian IT ký |
| K6 | App01, DB01 | firewalld | ~1' | 15' |
| K7 | DB01 | Cài PostgreSQL, initdb, tham số, TLS | ~2' | 45' |
| K8 | DB01 | Role DBA, pg_hba | <1' | 20' |
| K9 | DB01 | Role `ucrm`, extension, DB `ucrm`, script khởi tạo, kiểm | ~1' | 30' |
| K10 | DB01 | Script backup, chạy lần đầu, cron | <1' | 20' |
| K11 | App01 | User, thư mục, gói OS, Nginx, client PG 17 | ~2' | 30' |
| K12 | App01 | Redis | <1' | 20' |
| K13 | App01 | Giải nén BE, FE; quyền; SELinux | ~1' | 30' |
| K14 | App01 → DB01 | BE: appsettings, env, unit, start, kiểm | ~3' | 60' |
| K15 | App01 | Sao lưu khóa DataProtection | (mới) | 10' |
| K16 | App01 | SELinux boolean, chứng chỉ, Nginx, kiểm | ~2' | 45' |
| K17 | PC, DB01 | crm-root: mật khẩu, Ngành nghề, Bản mẫu DB, tenant | ~10' | 60' |
| K18 | PC, App01 | Tenant: đăng nhập, record, upload, tìm kiếm, WebSocket | ~5' | 30' |
| K19 | DB01 | Backup lần 2, restore thử | chưa diễn tập | 45' |
| K20 | App01, DB01 | Nghiệm thu (Phần G) | một phần | 45' |

---

## Phần E. Quy ước khi gõ lệnh và điểm dừng

### E1. Quy ước
1. **`sudo -i`**: đăng nhập xong gõ `sudo -i` để làm bằng root cho cả phiên. Dùng `sudo` cho từng lệnh thì biến (`$DB01_IP`…) và alias `dnfo` không đi theo [runbook cũ §1].
2. **`source /root/uat.env`** (từ K3 trở đi): nạp các biến `APP01_IP`, `DB01_IP`, `ADMIN_NET`, `UAT_DOMAIN`, `FWZONE`, `OSREPO` và alias `dnfo` (dnf chỉ dùng repo đã khai). Mỗi lần mở phiên mới: `sudo -i` rồi `source /root/uat.env`. Trước lệnh cài đầu mỗi phiên, `echo "$OSREPO"` phải ra tên repo; rỗng là chưa `source`.
3. **Không gõ secret lên dòng lệnh.** Mật khẩu chỉ nhập ở prompt ẩn:
   - `read -rs UP`: dán (hoặc gõ) rồi Enter; chữ không hiện, không vào history; dùng xong `unset`.
   - `\password <role>` trong `psql`: hỏi mật khẩu hai lần, tự băm trước khi gửi.
   - `psql -h 127.0.0.1 -U ucrm …` sẽ hỏi `Password for user ucrm:`: dán mật khẩu role `ucrm`.
   - Form web.
   - Khối ghi secret chạy trong `( umask 077; … )`. Khóa chỉ dùng trên App01 sinh bằng `openssl rand`, ghi thẳng vào file 600, không hiện ra màn hình.
4. **`vi`**: `i` để gõ; xong thì `Esc` rồi `:wq` Enter để lưu; gõ sai thì `Esc` rồi `:q!` để thoát không lưu. Đọc lại bằng mắt trước khi `:wq`.
5. **`<...>` là giá trị phải thay**, không gõ dấu `<>`. Giá trị lấy ở Phụ lục 1.
6. **Cài gói làm hai khối tách nhau (R2):**
   - Khối xem trước `dnfo --assumeno install …`: in bảng rồi kết thúc bằng `Operation aborted.` (bình thường). Đọc bảng: chỉ có `Installing:` (gói và dependency) thì đi tiếp; có mục ở D1 thì dừng.
   - Khối cài `dnfo -y install …` gõ riêng.
   - Không gõ hay dán chung một lệnh `dnf` hỏi `[y/N]` với các dòng khác: dòng sau bị đọc làm câu trả lời [LAB 06/12].
7. **Ghi ID transaction sau mỗi lần cài (R1)**, để rollback:
   ```
   dnf history list 2>/dev/null | grep -E '^ *[0-9]+ ' | head -1
   ```
   Số đầu dòng là ID. `dnf history list | head -2` chỉ ra dòng thông báo subscription trên máy chưa đăng ký [LAB 06/12].
8. **Khối có `<<'SQL'`** (hoặc `<<'SUM'`): gõ hết, kể cả dòng `SQL` cuối đứng một mình. Khi chưa gõ dòng kết, shell hiện `>` chờ tiếp [KTC].
9. **Dấu nhắc `psql`:** lệnh SQL (`CREATE …`, `ALTER SYSTEM …`, `\password`, `\c`, `\q`) gõ ở dấu nhắc `postgres=#` (sau `sudo -iu postgres psql`), không gõ ở bash. `\q` để thoát.
10. **Thử lại tối đa 2 lần** cho một bước, và chỉ sau khi đã sửa nguyên nhân. Lần 3 vẫn lỗi → dừng (D5).
11. **Không** dùng cờ nào của `dnf`/`rpm` để bỏ qua dependency hay chọn bản thấp hơn; không tắt kiểm chứng chỉ của `curl`; không tắt SELinux; không đổi `ASPNETCORE_ENVIRONMENT`, không tắt guard của BE.
12. Mỗi khối có **"Phải thấy"**. Khác thì dừng, không chạy khối sau. Kết quả ghi vào dòng **"Ghi"** của khối và phiếu G3.

### E2. Điểm dừng

| Mã | Khi nào | Làm gì |
|---|---|---|
| **D0** | (K2) Không phải RHEL 9.8; hoặc `openssl-libs` thiếu `OPENSSL_3.5.0`; hoặc `/u01` mount `noexec`; hoặc firewalld `inactive` | Dừng toàn bộ phần cài: không có gói dự phòng. Không tự bật firewalld, không sửa mount. Hướng xử lý bằng CR riêng (VietBank cấp VM 9.8, hoặc đóng gói lại, quét lại, diễn tập lại) |
| **D1** | Bảng `dnf --assumeno` có `Upgrading:`, `Downgrading:`, `Removing:`, `nothing provides`, `conflicts` hoặc `Error` | Không chạy khối `-y`. Chép nguyên văn dòng lỗi vào phiếu. Onsite không có gói thay thế |
| **D2** | (K12) Repo không có module `redis:7` | Dừng phần App01 từ K12. Nhánh Redis remi không mang theo, không làm ngày mai |
| **D3** | (K14) BE không lên như mong đợi: log có migration APPLY ở DB gốc, lệch checksum, `Từ chối khởi động`, `EnsureSchema` có `created` khác 0, `NRestarts` tăng | Dừng, chép log, gọi anh QuangBA. Riêng `203/EXEC` kèm AVC `nnp_transition`: xử lý ở Phần H |
| **D4** | (K17) Dựng DB mẫu có lỗi ngoài 3 loại chấp nhận được, hoặc số theo loại khác 158/134/3 | Dừng, chưa tạo tenant, gọi anh QuangBA |
| **D5** | Kết quả khác "Phải thấy" mà tài liệu không ghi cách xử lý | Dừng, không đoán; ghi lại, cân nhắc lùi đúng bước đó (Phần I) |
| **Chờ chứng chỉ** | K16 cần chứng chỉ IT ký | Chưa có thì dừng sau K15, làm tiếp khi có |

**"Dừng" nghĩa là:** không chạy bước sau; chụp màn hình hoặc chép lệnh và kết quả vào phiếu G3; báo đầu mối IT VietBank; lỗi ứng dụng thì gọi anh QuangBA; Đăng quyết định chờ, làm tiếp hay rollback, và ghi vào CR (mục Điều chỉnh, Kết quả thực tế).

---

## Phần F. Từng bước cài (K0–K20)

Thứ tự chạy: Phần D (K2 đầu tiên). Mỗi khối gồm: máy, mục đích, lệnh (nguyên văn runbook onsite), giải thích, "Phải thấy", "Nếu khác", "Ghi".

### K0. Đóng gói bundle (đã làm sẵn ở văn phòng)
- **Không làm lại onsite.** K0 đã chạy ngày 06/12 trên Stage LAB (CR LAB A4) [LAB 06/12]: 3 file SQL `OK`; 2 hash zip khớp; `rpm -K` sạch; `find` ra 14 file, `MANIFEST.sha256` 13 dòng. Các RPM đòi tối đa `OPENSSL_3.5.0` (lý do phải là RHEL 9.8).
- Kết quả: `/tmp/bundle-ucrm.tar` trên Stage, **124.385.280 byte**, sha256 `c42086b042c1c9636e25df4dac3b15037daac65b6b2d8da098950daa25170ac4`. Tối nay Đăng chép về máy (Phần B). Danh sách 14 file: Phần C7.
- Bundle không có thư mục `templates/`: mọi file cấu hình gõ theo các khối dưới.

### K1. Đưa bundle vào VM (App01 và DB01)
**Máy:** DB01 và App01, làm trên từng máy. **Chạy sau** K2 đạt và IT đã chụp snapshot. **Cần:** IT đã chép `/tmp/bundle-ucrm.tar` vào máy (C7).

**Mục đích:** giải nén bộ cài vào `/opt/bundle`, kiểm từng file đúng như lúc đóng gói, nạp khóa ký của nginx.org và PGDG, kiểm chữ ký các file RPM.

**Lệnh.** Gõ dòng 1 trước, so sha256; khớp mới gõ tiếp:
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
**Giải thích:**
- Dòng 2–4: giải nén ra `/tmp/bundle`, chuyển sang `/opt/bundle` (`mv -T` báo lỗi nếu `/opt/bundle` đã có, không lồng thư mục), xóa file tar.
- `chown`, `chmod`, `restorecon`: chỉ root sửa được, nhãn SELinux đúng; làm trước khi kiểm để không ai sửa file sau khi đã kiểm [runbook cũ §3].
- `sha256sum -c --quiet MANIFEST.sha256`: kiểm 13 file, chỉ in dòng lỗi.
- 3 dòng `rpm -q gpg-pubkey …`, `rpm --import`: lưu danh sách khóa trước, nạp khóa trong `keys/`, in các khóa mới thêm (ghi lại để rollback).
- `rpm -K … | grep -v …`: in RPM nào chữ ký không đạt. `dnf` không kiểm chữ ký file RPM local, nên bước này bắt buộc [KTC].

**Phải thấy** [LAB 06/12]:
- Dòng 1 ra `c42086b042c1c9636e25df4dac3b15037daac65b6b2d8da098950daa25170ac4  /tmp/bundle-ucrm.tar`.
- `sha256sum -c` và `rpm -K` không in dòng nào.
- `comm` in đúng **4** khóa: `gpg-pubkey-b49f6b46-66572c16`, `gpg-pubkey-7bd9bf62-4e4e3262`, `gpg-pubkey-8d88a2b3-66573b5c` (nginx; file `nginx_signing.key` chứa 3 khóa) và `gpg-pubkey-08b40d20-6581afc1` (PGDG).

**Nếu khác:** sha256 tar khác → không giải nén, nhờ IT chép lại. Dòng `FAILED` hoặc `rpm -K` in dòng nào → dừng (D5); lùi K1 (Phần I) rồi nhờ IT chép lại.

**Ghi:** DB01 sha256 khớp ☐ 4 khóa ☐ · App01 sha256 khớp ☐ 4 khóa ☐

### K2. Khảo sát chỉ đọc (App01 và DB01), làm đầu tiên
**Máy:** DB01 và App01. Chỉ đọc, không thay đổi gì. **Chạy đầu tiên** trong ngày, trước K1.

**Mục đích:** xác nhận máy đúng RHEL 9.8 và OpenSSL đủ mới (bộ gói mang theo chỉ hợp 9.8); ghi hiện trạng (disk, mạng, SELinux, firewalld, repo) để dùng ở các khối sau.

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
**Giải thích:**
- Dòng 1–3: bản RHEL, kernel, bản `openssl-libs`, mức OpenSSL cao nhất thư viện cung cấp.
- Dòng 4: CPU, RAM, disk; `findmnt` không in gì nghĩa là không có phân vùng riêng.
- Dòng 5: hostname, IP, route, DNS.
- Dòng 6–7: SELinux; trạng thái fapolicyd, firewalld, chronyd; zone firewalld (dùng làm `FWZONE` ở K3); crypto policy.
- Dòng 8: có chrony không; ISO ở ổ CD (`blkid` in LABEL); các repo đang khai.
- Dòng 9: 20 lỗi gần nhất từ lúc boot.

**Phải thấy:**
- Dòng 1 có `release 9.8`; dòng 3 ra `OPENSSL_3.5.0` [KTC]. LAB 9.4 ra `openssl-libs-3.0.7-27.el9`, chính là trường hợp phải dừng [LAB 06/12].
- `/u01` (nếu có) không `noexec`. SELinux `Enforcing` (giữ nguyên). firewalld `active`; ghi zone (LAB: `public`). Crypto `DEFAULT`.
- `rpm -q chrony` ra "not installed" và `chronyd` không chạy: bình thường trên minimal, K4 cài [LAB 06/12].
- `blkid /dev/sr0` thấy LABEL ISO (nếu dùng ISO). `dnf repolist` không có repo nào là bình thường khi dùng ISO [LAB 06/12].
- fapolicyd `inactive` (LAB). `journalctl` ở LAB chỉ có lỗi vặt: `piix4_smbus`, `ip_set`, `kex_exchange_identification`.

**Nếu khác:**
- Không phải 9.8, hoặc dòng 3 không ra `OPENSSL_3.5.0` → **D0**: dừng toàn bộ phần cài, không có gói thay thế onsite.
- `/u01` có `noexec`, hoặc firewalld `inactive` → **D0** (không tự bật firewalld; hỏi VietBank).
- fapolicyd `active` → chưa diễn tập: Phần H mục 1; Đăng quyết làm tiếp hay dừng.
- Crypto `FUTURE` → K5 dùng `rsa:3072`.
- Không thấy ISO → nhờ IT gắn ISO 9.8 và tick Connected cho ổ CD.

**Ghi:**
- DB01: release …… openssl-libs …… OPENSSL …… zone …… crypto …… `/u01` …… fapolicyd …… ISO/repo ……
- App01: release …… openssl-libs …… OPENSSL …… zone …… crypto …… `/u01` …… fapolicyd …… ISO/repo ……

### K3. Repo OS và file biến (App01 và DB01)
**Máy:** DB01 và App01. **Chạy sau** snapshot. **Cần:** ISO RHEL 9.8 Connected (hoặc repo nội bộ); giá trị ở Phụ lục 1 (IP App01, IP DB01, subnet quản trị, zone từ K2).

**Mục đích:** khai nguồn cài gói OS và tạo file `/root/uat.env` chứa các giá trị dùng chung cho mọi khối sau, kèm alias `dnfo` (chỉ dùng đúng repo đã khai).

**Có Satellite hoặc repo nội bộ:** bỏ 3 lệnh đầu và file `iso.repo`; lấy tên repo BaseOS, AppStream từ `dnf repolist` (K2); trong `uat.env` ghi `OSREPO=<tên repo BaseOS>,<tên repo AppStream>` [runbook cũ §4.3].

**Không có repo (dùng ISO):**
```
mkdir -p /mnt/iso
mount -o ro /dev/sr0 /mnt/iso
vi /etc/yum.repos.d/iso.repo
```
Nội dung `iso.repo`:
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
Tạo file biến:
```
vi /root/uat.env
```
Nội dung (thay 4 giá trị `<…>`; các dòng khác giữ nguyên):
```
APP01_IP=<IP App01>
DB01_IP=<IP DB01>
ADMIN_NET=<subnet quản trị, vd 10.x.x.0/24>
UAT_DOMAIN=callcenter-uat.vietbank.com.vn
FWZONE=<zone của NIC, lấy ở K2>
OSREPO=iso-baseos,iso-appstream
alias dnfo='dnf --disablerepo="*" --enablerepo=$OSREPO'
```
Rồi:
```
chmod 600 /root/uat.env
source /root/uat.env
echo "$OSREPO"
dnfo makecache
```
**Giải thích:**
- `mount -o ro`: gắn ISO chỉ đọc. `iso.repo` để `enabled=0`: repo chỉ bật khi gọi qua `dnfo`.
- `dnfo` tắt mọi repo khác: VM ngân hàng thường có sẵn repo không tới được, làm `dnf` lỗi [runbook cũ §4.3, KTC].
- `chmod 600`: chỉ root đọc. `dnfo makecache`: thử đọc repo.

**Phải thấy** [LAB 06/12]: `echo` ra `iso-baseos,iso-appstream` (hoặc tên repo nội bộ); `makecache` không lỗi. Dòng "This system is not registered…" của `dnf` là bình thường.

**Nếu khác:** `mount` báo không có đĩa → nhờ IT gắn ISO, tick Connected. `makecache` lỗi → kiểm lại `iso.repo` (đường dẫn `BaseOS`, `AppStream`).

**Lưu ý:** `/mnt/iso` không ghi vào `fstab`: sau reboot phải gõ lại `mount -o ro /dev/sr0 /mnt/iso` trước khi cài thêm gói [KTC].

**Ghi:** DB01 OSREPO …… · App01 OSREPO ……

### K4. Baseline, gói chung, NTP (App01 và DB01)
**Máy:** DB01 và App01.

**Mục đích:** lưu bản sao `/etc` để rollback; cài các gói tiện ích dùng ở các khối sau (unzip, jq, chrony, semanage…); đặt múi giờ +07 và đồng bộ giờ với NTP nội bộ VietBank.

Khối 1 (lưu `/etc`, ghi ID mốc, xem trước):
```
tar --selinux --xattrs --acls -czpf /root/etc-pre-ucrm.tgz /etc
chmod 600 /root/etc-pre-ucrm.tgz
dnf history list 2>/dev/null | grep -E '^ *[0-9]+ ' | head -1
dnfo --assumeno install unzip tar chrony bind-utils nmap-ncat lsof sysstat jq vim-enhanced tmux policycoreutils-python-utils glibc-langpack-en
```
Ghi ID ở dòng 3 là **mốc trước khi cài**. Đọc bảng: chỉ có `Installing:` thì gõ khối 2 (khác → D1).

Khối 2 (cài, NTP; thay `<IP NTP VietBank>`):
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
Kiểm sau vài phút (3 lệnh ghi ở phần "Mong đợi" của runbook onsite):
```
chronyc sources
timedatectl
systemctl is-enabled chronyd
```
**Giải thích:**
- `tar … /etc`: bản sao có cả `/etc/shadow` và SSH host key, nên quyền 600 [runbook cũ §4.4]. Dòng `Removing leading '/' from member names` của `tar` là bình thường [KTC].
- `cp -a … rpmdefault`: giữ `chrony.conf` gốc của gói. `sed`: comment mọi dòng `pool`, `server` có sẵn. `echo … >>`: thêm server NTP VietBank (hai dấu `>`). `grep`: phải còn đúng một dòng.

**Phải thấy** [LAB 06/12]:
- Bảng chỉ có `Installing:` (LAB: 8 gói + 15 dependency; `tar`, `jq`, `policycoreutils-python-utils`, `glibc-langpack-en` có sẵn). Khi cài, `dnf` tự import 2 khóa Red Hat (`FD431D51`, `5A6340B3`).
- `grep` ra đúng một dòng `server <IP NTP> iburst`.
- `chronyc sources` có dòng bắt đầu `^*`; `timedatectl` ra `+07` và `System clock synchronized: yes`; `is-enabled` ra `enabled` (LAB: đã `enabled` sẵn trước lệnh enable, do preset của gói).

**Nếu khác:** bảng có mục ở D1 → **D1**. Không có `^*` sau 5 phút → kiểm rule 12 và IP NTP, ghi độ lệch vào phiếu, **làm tiếp**. Giờ VM nhảy lùi khi chrony đồng bộ lần đầu: bình thường (vì vậy làm K4 trước khi cài PostgreSQL).

**Ghi:** DB01 mốc ID …… sau cài ID …… `^*` ☐ · App01 mốc ID …… sau cài ID …… `^*` ☐

### K5. CSR cho chứng chỉ web (App01, làm sớm)
**Máy:** App01. **Cần:** K3 (biến `UAT_DOMAIN`). Làm sớm trong ngày để IT có thời gian ký.

**Mục đích:** sinh khóa riêng của web ngay trên App01 (khóa không rời máy) và file yêu cầu ký (CSR) cho `callcenter-uat.vietbank.com.vn`, rồi đưa CSR cho IT VietBank ký.

```
mkdir -p /etc/nginx/ssl && chmod 700 /etc/nginx/ssl
openssl req -new -newkey rsa:2048 -nodes -keyout /etc/nginx/ssl/uat.key -out /root/uat.csr -subj "/CN=${UAT_DOMAIN}" -addext "subjectAltName=DNS:${UAT_DOMAIN}"
chmod 600 /etc/nginx/ssl/uat.key
openssl req -in /root/uat.csr -noout -subject -text | grep -A1 'Subject Alternative'
```
Nếu K2 ra crypto `FUTURE`: ở dòng 2 thay `rsa:2048` bằng `rsa:3072` (runbook onsite K2).

**Giải thích:** dòng 1 tạo thư mục chứa khóa chỉ root vào được. Dòng 2 sinh khóa RSA không đặt passphrase (Nginx đọc khi khởi động) và CSR có CN, SAN là domain UAT. Dòng 4 in phần SAN của CSR để kiểm.

**Đưa CSR cho IT.** CSR là thông tin công khai, không chứa khóa. Hiện nội dung để copy qua SSH có copy/paste [thêm, chỉ đọc]:
```
cat /root/uat.csr
```
hoặc chuyển file `/root/uat.csr` theo cách IT chọn (SFTP). **Không** gửi `/etc/nginx/ssl/uat.key`.

Chỉ có console (không copy/paste được) và IT lấy file qua SFTP: user SFTP thường không đọc được `/root`, nên chép CSR ra `/tmp` cho IT lấy. IT lấy xong thì xóa bản ở `/tmp` [thêm, chưa diễn tập]:
```
install -m 644 /root/uat.csr /tmp/uat.csr
rm -f /tmp/uat.csr
```
Dòng 1 chạy trước khi IT lấy file; dòng 2 chạy sau khi IT báo đã lấy.

**Phải thấy:** dòng `X509v3 Subject Alternative Name` và dòng dưới `DNS:callcenter-uat.vietbank.com.vn` [LAB 06/12]. Lệnh chỉ in phần SAN; CN dùng cùng biến nên cũng đúng [SL].

**Nếu khác:** SAN rỗng → chưa `source /root/uat.env`; nạp lại rồi chạy lại dòng 2–4 (ghi đè khóa và CSR, chưa gửi thì không sao) [SL].

**Ghi:** giờ gửi CSR …… · người nhận …… · hẹn trả ……

**Điểm dừng chờ chứng chỉ** trước K16.

### K6. firewalld (App01 và DB01)
**Máy:** cả hai: lệnh đầu chạy trên cả hai, sau đó phần riêng từng máy. **Cần:** đã `source /root/uat.env` (dùng `$FWZONE`, `$APP01_IP`, `$ADMIN_NET`).

**Mục đích:** bỏ dịch vụ thừa (cockpit, dhcpv6-client); App01 mở HTTPS; DB01 chỉ cho App01 và subnet quản trị vào PostgreSQL 5432. SSH giữ nguyên.

Cả hai:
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
**Giải thích:** `--permanent` ghi cấu hình lâu dài, `--reload` áp vào runtime. Rich rule: chỉ IP App01 (`/32`) và subnet quản trị được vào 5432. `--list-all` (runtime) và `--list-all --permanent` để so.

**Phải thấy** [LAB 06/12]:
- App01: `services: https ssh` (trước đó `cockpit dhcpv6-client ssh`).
- DB01: `services: ssh` và 2 rich rule cổng 5432 (hiển thị có dấu nháy, `family="ipv4"`, là bình thường).
- Runtime và permanent giống nhau ở `services`, `ports`, `rich rules` (dòng `(active)`, `interfaces:` và thứ tự rich rule có thể khác).

**Nếu khác:** thiếu rule hoặc IP rỗng → phiên chưa `source /root/uat.env`. **Không làm ngày mai:** cổng 8585 cho CTI (#113 chưa chốt; khi chốt làm theo runbook cũ §5.2 qua điều chỉnh CR).

**Ghi:** App01 services …… · DB01 2 rich rule ☐

### K7. DB01: cài PostgreSQL, initdb, tham số, TLS
**Máy:** DB01. **Cần:** K1 (bundle), K3, K4.

**Mục đích:** cài PostgreSQL 17.10 từ RPM trong bundle (dependency lấy từ ISO); khởi tạo cluster (UTF-8, data checksum, mật khẩu SCRAM); chỉnh tham số cho 4 vCPU / 8 GB; bật TLS cho kết nối từ App01.

**a. Cài và khởi tạo.** Xem trước:
```
dnfo --assumeno install /opt/bundle/rpms/pgdg/*.rpm
```
Chỉ có `Installing:` thì gõ:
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
**Giải thích:** `PGSETUP_INITDB_OPTIONS`: UTF-8, locale `en_US.UTF-8`, `-k` bật data checksum, kết nối local qua socket dùng `peer`, kết nối qua TCP dùng `scram-sha-256`. `grep -vE …`: in pg_hba bỏ comment.

**Phải thấy** [LAB 06/12]:
- Bảng chỉ `Installing:` 4 gói PG + `libicu` + khoảng 57 gói perl (dependency của client, contrib). LAB dùng bản build rhel9.6; trên 9.8 số dependency có thể khác [SL].
- `rpm -q` ra `postgresql17-server-17.10-…`; service `active`; dòng `local` là `peer`, dòng `host` là `scram-sha-256`; `SHOW data_checksums` ra `on`. Ghi dung lượng trống `/var/lib` (LAB: 93 GB).

**Nếu khác:** `nothing provides … OPENSSL_3.4.0` (contrib) → **D1/D0**, dừng: onsite không có gói thay thế. initdb lỗi → đọc `/var/lib/pgsql/17/initdb.log`.

**b. Tham số** (4 vCPU / 8 GB) [runbook cũ 6.3, LAB đạt]:
```
sudo -u postgres cp -a /var/lib/pgsql/17/data/postgresql.auto.conf /var/lib/pgsql/17/data/postgresql.auto.conf.pre
sudo -iu postgres psql
```
Tại dấu nhắc `postgres=#` gõ (thay `<IP DB01>` bằng IP thật, giữ dấu nháy đơn):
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
- Câu `SELECT … FROM pg_file_settings …` chỉ được báo `setting could not be applied` ở đúng 4 tham số cần restart: `listen_addresses`, `max_connections`, `shared_buffers`, `shared_preload_libraries` [LAB 06/12]. Lỗi khác thì sửa trước khi restart.
```
systemctl restart postgresql-17
sudo -iu postgres psql -c "SHOW shared_buffers" -c "SHOW listen_addresses"
```
**Phải thấy:** `2GB` và `localhost,<IP DB01>`. **Lùi:** chép `postgresql.auto.conf.pre` đè lại `postgresql.auto.conf`, start lại.

**c. TLS cho kết nối App → DB.** Đây là chứng chỉ của PostgreSQL, tự ký trên DB01 (không phải chứng chỉ web); IT VietBank ký nếu quy định đòi [runbook cũ 6.4]:
```
cd /var/lib/pgsql/17/data
openssl req -new -x509 -days 825 -nodes -subj "/CN=$(hostname -f)" -keyout server.key -out server.crt
chown postgres:postgres server.key server.crt
chmod 600 server.key
restorecon -v server.key server.crt
sudo -iu postgres psql -c "ALTER SYSTEM SET ssl = on" -c "SELECT pg_reload_conf()"
cd /root
```
Rồi gõ **lệnh riêng** (R3):
```
sudo -iu postgres psql -Atc "SHOW ssl"
```
**Phải thấy:** `on`. `SHOW ssl` chạy chung lệnh với `pg_reload_conf()` sẽ ra `off`, vì phiên đó chưa nhận cấu hình mới [LAB 06/12].

**Ghi:** ID dnf …… · `/var/lib` trống …… · disk SSD/HDD …… · `ssl` on ☐

### K8. DB01: role DBA và pg_hba
**Máy:** DB01.

**Mục đích:** tạo nhóm `dba_admin` và một tài khoản DBA đăng nhập bằng mật khẩu; mở pg_hba cho App01 (role `ucrm`) và subnet quản trị (nhóm DBA), chỉ qua TLS (`hostssl`).

```
sudo -u postgres cp -a /var/lib/pgsql/17/data/pg_hba.conf /var/lib/pgsql/17/data/pg_hba.conf.pre
sudo -iu postgres psql
```
Tại `postgres=#` (thay `<tên DBA>`, ghi tên ở Phụ lục 1):
```
CREATE ROLE dba_admin NOLOGIN;
CREATE ROLE <tên DBA> LOGIN IN ROLE dba_admin, pg_monitor;
\password <tên DBA>
\q
```
- Ở `\password`, dán mật khẩu DBA từ password manager. `\password` tự băm SCRAM ở phía client và không ghi vào history.
- **Không** tự tính SCRAM verifier rồi `ALTER ROLE … PASSWORD '<verifier>'`: LAB làm vậy thì PG coi chuỗi là mật khẩu thường, đăng nhập lỗi [LAB 06/12]. Không gõ mật khẩu rõ trong `ALTER ROLE` (lọt vào history, log).
```
vi /var/lib/pgsql/17/data/pg_hba.conf
```
Thêm vào **cuối file** (giá trị thật, không dùng biến):
```
hostssl  all     ucrm        <IP App01>/32       scram-sha-256
hostssl  all     +dba_admin  <subnet quản trị>   scram-sha-256
```
```
sudo -iu postgres psql -c "SELECT pg_reload_conf()"
sudo -iu postgres psql -c "SELECT line_number,type,database,user_name,address,auth_method,error FROM pg_hba_file_rules"
sudo -iu postgres psql -Atc "SELECT rolname FROM pg_roles WHERE rolsuper"
```
**Phải thấy** [LAB 06/12]: 2 dòng mới, cột `error` rỗng, không có dòng `trust`; superuser chỉ `postgres`. Role `ucrm` chưa có ở bước này: pg_hba vẫn nhận.

**Lùi:** chép `pg_hba.conf.pre` đè lại, reload.

**Ghi:** tên DBA …… · 2 dòng pg_hba, `error` rỗng ☐

### K9. DB01: DB `ucrm` và script khởi tạo DB gốc
**Máy:** DB01. **Phải xong trước** lần start đầu của BE (K14).

**Mục đích:** tạo role ứng dụng `ucrm` (có quyền tạo DB cho tenant); cài 5 extension vào `template1` (để DB tạo sau mang theo); tạo DB `ucrm` từ `template0`; chạy script dựng DB gốc ở mức V031 (31 migration, gieo tài khoản root); rồi kiểm.

**Bước 1** (bằng `postgres`):
```
sudo -iu postgres psql
```
Tại `postgres=#`:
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
- DB `ucrm` phải tạo từ `template0`: script có `COMMENT ON EXTENSION "uuid-ossp"`, đòi `ucrm` là chủ extension.

**Phải thấy** [LAB 06/12]: `\dx` ở `template1` 6 dòng (5 extension + `plpgsql`); ở `ucrm` chỉ `plpgsql`.

**Bước 2** (bằng `ucrm` qua 127.0.0.1; `psql` hỏi `Password for user ucrm:` → dán mật khẩu role `ucrm`):
```
psql -h 127.0.0.1 -U ucrm -d ucrm -X -v ON_ERROR_STOP=1 --single-transaction -f /opt/bundle/ucrm/db/init/ucrm_root_V031.sql > /root/ucrm_init.log 2>&1; echo "rc=$?"
grep -nE 'ERROR|FATAL|WARNING' /root/ucrm_init.log
```
**Phải thấy** [LAB 06/12]: `rc=0` (chạy 0,14 giây); `grep` không in gì.

**Nếu khác** [runbook cũ 6.7 bước 2]:
- `rc=3` lỗi SQL (đã rollback hết), `rc=2` lỗi kết nối hoặc xác thực, `rc=1` không đọc được file. Xem `/root/ucrm_init.log`.
- `must be owner of extension uuid-ossp` → DB tạo nhầm từ `template1`: kiểm chưa có DB `u02%`, `DROP DATABASE ucrm;` rồi tạo lại từ bước 1 (ghi CR).
- `schema "_shared" already exists` → xem `SELECT count(*) FROM _shared.schema_migrations`; ra `31` và lần trước `rc=0` thì đã xong, không chạy lại.

**Kiểm** trong một phiên (gõ cả dòng `SQL` cuối; hỏi mật khẩu `ucrm`):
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
**Phải thấy** [LAB 06/12], đúng thứ tự:
1. `31`
2. `plpgsql|postgres`, `uuid-ossp|ucrm`
3. `ucrm|62`
4. `public|auth_check_permission_by_user|ucrm`
5. `admin@ucrm.local|t|t`
6. `setting_root, public`
7. `\drds` 2 dòng (mức role và mức DB)
8. `NOTICE: [nang-cap] XONG: DB gốc ucrm đã ở v5.1.0 (đủ 31 migration root, checksum khớp)`
9. `rc=0`

**Nếu khác:** `ERROR: [nang-cap] …` và `rc=3` → dừng, gọi anh QuangBA (bỏ qua lời khuyên "nâng lên v5.0.9" trong thông báo).

**Ghi:** rc bước 2 …… · 31 ☐ · 62 ☐ · XONG ☐

### K10. DB01: backup UAT
**Máy:** DB01.

**Mục đích:** script `pg_dump` mọi DB (trừ template) ra `/var/lib/pgsql/backup/<ngày>/`, giữ 7 ngày, bỏ qua nếu disk từ 80%; chạy thử một lần; đặt cron 01:30 hằng đêm. Script nguyên văn runbook cũ 6.8 [LAB 06/12: chạy đạt].

```
mkdir -p /var/lib/pgsql/backup && chown postgres:postgres /var/lib/pgsql/backup && chmod 700 /var/lib/pgsql/backup
vi /usr/local/bin/pg-backup-uat.sh
```
Nội dung (gõ đúng từng ký tự):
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
**Giải thích:** `--globals-only --no-role-passwords`: dump role, không kèm mật khẩu. `find … -mtime +6 … rm -rf`: xóa thư mục ngày cũ hơn 7 ngày (chỉ thư mục tên dạng `YYYY-MM-DD`). Cron chạy bằng user `postgres` lúc 01:30. `ausearch -m AVC -ts recent`: xem SELinux có chặn gì không.

**Phải thấy** [LAB 06/12]: `rc=0`; `globals.sql` (~1,2 KB), `ucrm.dump` (~128 KB), `BACKUP_OK`; không có AVC (`ausearch` in `<no matches>` [KTC]).

**Lưu ý:** bản dump `ucrm` **không** chứa khóa DataProtection (R5, xem K15). Restore thử ở K19.

**Ghi:** rc …… · cỡ `ucrm.dump` ……

### K11. App01: user, thư mục, gói OS, Nginx, client PG 17
**Máy:** App01. **Cần:** K1, K3, K4.

**Mục đích:** tạo user hệ thống `ucrm` (chạy BE), thư mục log và file upload; cài thư viện cho .NET, Nginx 1.30.5 (nginx.org) và client PostgreSQL 17 (cho `pg_dump` khi BE sao lưu tenant).

```
useradd -r -m -d /home/ucrm -s /sbin/nologin ucrm
mkdir -p /u01/ucrm/logs /u01/ucrm/storage
chmod 755 /u01 /u01/ucrm
chown ucrm:ucrm /u01/ucrm/logs /u01/ucrm/storage
chmod 750 /u01/ucrm/logs /u01/ucrm/storage
```
Không tạo trước `be`, `fe-root`, `fe-tenant` (K13 dùng `mv -T`).

Xem trước:
```
dnfo --assumeno install libicu krb5-libs openssl-libs zlib libstdc++ /opt/bundle/rpms/nginx/*.rpm /opt/bundle/rpms/pgdg/postgresql17-libs-*.rpm /opt/bundle/rpms/pgdg/postgresql17-1*.rpm
```
Chỉ `Installing:` thì:
```
dnfo -y install libicu krb5-libs openssl-libs zlib libstdc++ /opt/bundle/rpms/nginx/*.rpm /opt/bundle/rpms/pgdg/postgresql17-libs-*.rpm /opt/bundle/rpms/pgdg/postgresql17-1*.rpm
dnf history list 2>/dev/null | grep -E '^ *[0-9]+ ' | head -1
nginx -v; /usr/pgsql-17/bin/pg_dump --version
```
**Giải thích:** `postgresql17-1*.rpm` khớp gói client `postgresql17-17.10-…` (không khớp `-libs`, `-server`, `-contrib`). App01 chỉ cần client và thư viện.

**Phải thấy:** `nginx/1.30.5`, `pg_dump (PostgreSQL) 17.10` [SL: bộ gói rhel9.8 chưa diễn tập; LAB dùng Nginx 1.24 của RHEL].

**Nếu khác:** `nothing provides libssl.so.3(OPENSSL_3.x.0)` → **D1/D0**, dừng: onsite không có gói thay thế [LAB 06/12 gặp đúng lỗi này trên 9.4].

**Ghi:** ID dnf …… · nginx …… · pg_dump ……

### K12. App01: Redis
**Máy:** App01.

**Mục đích:** cài Redis 7 từ ISO (module AppStream), bật mật khẩu (sinh ngẫu nhiên, ghi thẳng vào file, không hiện ra), chỉ nghe localhost.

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
**Giải thích:**
- `module enable redis:7`: chọn luồng Redis 7 của AppStream.
- Dòng `( umask 077; printf … )`: mật khẩu Redis ngẫu nhiên ghi thẳng vào `auth.conf`; dòng `echo 'include …' >>` nạp file đó vào `redis.conf`.
- `RP=$(awk …)`: đọc mật khẩu vào biến `RP` (không in ra), dùng cho `redis-cli` và K14. **Giữ phiên này** tới K14; mất phiên thì K14 có lệnh đọc lại.

**Phải thấy** [LAB 06/12; ISO 9.4 có `redis 7`, bản `7.0.12`]: `bind 127.0.0.1 -::1`, `protected-mode yes`, `port 6379`; `PONG`; `noeviction`; `save` = `3600 1 300 100 60 10000`.

**Nếu khác:** không có stream `redis:7` → **D2**. **Không làm ngày mai:** nhánh Redis remi (không mang gói, chưa diễn tập).

**Ghi:** ID dnf …… · bản redis ……

### K13. App01: giải nén BE, FE; quyền; SELinux
**Máy:** App01.

**Mục đích:** giải nén BE vào `/u01/ucrm/be`, FE vào `/u01/ucrm/fe-tenant` và `/u01/ucrm/fe-root`; đặt quyền (BE chỉ root sửa, user `ucrm` đọc và chạy); gắn nhãn SELinux để Nginx đọc được FE và systemd chạy được `Host`.

BE:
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
FE:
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
Quyền và SELinux:
```
chown -R root:root /u01/ucrm/fe-root /u01/ucrm/fe-tenant
chmod -R u=rwX,go=rX /u01/ucrm/fe-root /u01/ucrm/fe-tenant
semanage fcontext -a -t usr_t '/u01(/.*)?'
semanage fcontext -a -t httpd_sys_content_t '/u01/ucrm/fe-(root|tenant)(/.*)?'
semanage fcontext -a -t bin_t '/u01/ucrm/be/(Host|createdump)'
restorecon -R /u01
ls -Zd /u01 /u01/ucrm/fe-root /u01/ucrm/fe-tenant /u01/ucrm/be/Host /u01/ucrm/storage
```
**Giải thích:**
- Giải nén thẳng vào đích, không chép từ `/tmp` (tránh mang nhãn SELinux tạm) [runbook cũ 7.5].
- `appsettings.Development.json` chứa connection string dev có mật khẩu: để 600 root; không xóa (bản deploy phải giống bản đã quét); Production không nạp file này.
- `find … -empty -delete` và `test -e`: dọn thư mục tạm `fe-new`.
- `grep -rhoE 'https://…/ucrm-be'`: domain API cố định trong FE. `grep … bao-mat.conf`: file Nginx đi kèm FE chỉ được có dòng `add_header`.
- `semanage fcontext`: `/u01` là `usr_t` (Nginx đi qua được), FE là `httpd_sys_content_t`, `Host` là `bin_t`. Thứ tự thêm rule có ảnh hưởng.

**Phải thấy** [LAB 06/12]: `UCRM-EXEC-OK`; `FE-NEW-OK`; đúng một dòng `https://callcenter-uat.vietbank.com.vn/ucrm-be`; `grep bao-mat.conf` không in gì; `ls -Zd`: `/u01` và `storage` là `usr_t`, 2 thư mục FE `httpd_sys_content_t`, `Host` `bin_t` (LAB đúng ngay lần đầu với thứ tự rule trên).

**Nếu khác:**
- Domain trong FE khác → dừng (phải build lại FE, #108).
- `CON-SOT` → xem trong `/u01/ucrm/fe-new` còn gì, ghi lại (D5).
- Nhãn sai → Phần H mục 2.
- fapolicyd `active` (K2) → trước K14 phải trust thư mục BE: Phần H mục 1 (chưa diễn tập).

**Ghi:** domain FE đúng ☐ · nhãn đúng ☐

### K14. App01: BE uCRM (`Host`, 127.0.0.1:8888), rồi kiểm trên DB01
**Máy:** App01 (a–d), DB01 (e). **Điều kiện:** K9 bước 2 đạt (script khởi tạo đã chạy), K12, K13 đạt.

**Mục đích:** xóa giá trị mẫu trong `appsettings.json`; đưa cấu hình và secret vào file env quyền 600; tạo unit systemd `ucrm-be`; khởi động BE, kiểm log, health, SELinux; kiểm trên DB01 là BE đã kết nối bằng TLS.

Kiểm đường DB trước:
```
timeout 3 bash -c "</dev/tcp/${DB01_IP}/5432" && echo OK
```
Phải ra `OK` (cần rule 5, firewalld DB01 ở K6, `listen_addresses` ở K7).

**a. Xóa giá trị mẫu trong `appsettings.json`** [runbook cũ 7.6a, LAB đạt]. Lệnh `jq` kéo dài 8 dòng, từ `jq '…` tới dòng có `appsettings.json.new`: gõ đủ, shell hiện `>` khi chờ dòng tiếp.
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
**Phải thấy:** `JSON-OK`; `grep` không in gì; `jq -r` ra dòng trống.

**b. File env.**
```
mkdir -p /etc/ucrm && chmod 700 /etc/ucrm
( umask 077; touch /etc/ucrm/ucrm-be.env )
vi /etc/ucrm/ucrm-be.env
```
Nội dung (12 dòng, không có secret):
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
`AuditLog__TrustedProxies__0` là dạng mảng (R4): dạng `AuditLog__TrustedProxies=127.0.0.1` vẫn bị BE báo `chua khai AuditLog:TrustedProxies` [LAB 06/12].

Ở `read -rs UP`, dán (hoặc gõ) mật khẩu role `ucrm` rồi Enter:
```
read -rs UP; echo
[ -n "$UP" ] && [ -n "$RP" ] && [ -n "$DB01_IP" ] && echo BIEN-OK
```
Không ra `BIEN-OK` thì dừng: `source /root/uat.env`, đọc lại `RP=$(awk '{print $2}' /etc/redis/auth.conf)`, `read` lại. Có `BIEN-OK` thì gõ cả khối từ dòng `(` đến dòng `)`, rồi các lệnh kiểm:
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
**Giải thích:** khối `( … )` chạy với `umask 077` và ghi thêm 7 dòng: chuỗi kết nối DB (TLS bắt buộc, pool 30), chuỗi Redis, 5 khóa sinh ngẫu nhiên bằng `openssl rand` (không hiện ra). `unset UP RP` xóa biến. 4 lệnh cuối kiểm: quyền file, số dòng, không có giá trị rỗng, không còn chuỗi lạ (`=;`, `=,`, `<`).

**Phải thấy** [LAB 06/12]: `-rw-------` chủ root; `19`; `awk` không in gì; `0`.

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
**Phải thấy** [LAB 06/12, BE lên trong khoảng 1 phút]:
- `active`, `NRestarts=0`.
- Log có: `[AuthPermissionProcGuard] OK`; `[Migration] Không có migration mới (31 đã áp)`; `[Shard] Da tu dang ky shard "Mac dinh" … user="ucrm"`; `[SettingRoot] EnsureSchema: du 50 bang/index`; `[GioiHanDangNhap] … 60/00:05:00 … moi IP`.
- Không có: `KHONG co quyen CREATEDB`, `chua khai AuditLog:TrustedProxies`, `Chua khai SigningKey`, `AdminApi:Token not configured`, `Từ chối khởi động`.
- `200`, `200`, `404`; 8888 chỉ ở `127.0.0.1`; `Host` chạy trong `unconfined_service_t`; không AVC.
- Cảnh báo chấp nhận được: `[ERR]` Consul `localhost:8500` refused, lặp khoảng 5 phút một lần (LAB: 120 dòng/ngày); không có Chromium; Turnstile; Firebase; `[U36]` 4 việc tùy chọn, 0 việc bắt buộc.

**Nếu khác:** **D3**. `203/EXEC` kèm AVC `nnp_transition` → Phần H mục 3. Sửa xong lỗi khởi động: `systemctl reset-failed ucrm-be` rồi start.

**e. Kiểm trên DB01** (runbook cũ 6.7 bước 3; lệnh đầu hỏi mật khẩu `ucrm`):
```
psql -h 127.0.0.1 -U ucrm -d ucrm -X -At <<'SQL'
SELECT count(*) FROM _shared.schema_migrations;
SELECT pronamespace::regnamespace, proname FROM pg_proc WHERE proname = 'auth_check_permission_by_user';
SELECT shard_name, shard_status FROM setting_root."U01_ShardsNode";
SELECT tableowner, count(*) FROM pg_tables WHERE schemaname NOT IN ('pg_catalog','information_schema') GROUP BY 1;
SQL
sudo -iu postgres psql -Atc "SELECT a.usename, a.client_addr, s.ssl, count(*) FROM pg_stat_ssl s JOIN pg_stat_activity a USING (pid) WHERE a.client_addr IS NOT NULL GROUP BY 1,2,3"
```
**Phải thấy** [LAB 06/12]: `31`; `public|auth_check_permission_by_user`; `Mac dinh|running`; `ucrm|62`; mọi kết nối từ IP App01 có `ssl` là `t`. Không chọn cột `connection_string_*` (chứa mật khẩu).

**Ghi:** giờ start …… · NRestarts …… · live/ready …… · `ssl=t` ☐

### K15. App01: sao lưu khóa DataProtection (R5, #152)
**Máy:** App01. **Chạy sau** K14 (BE đã chạy ít nhất một lần).

**Mục đích:** BE 5.1.0 lưu khóa DataProtection ở `/home/ucrm/.aspnet/DataProtection-Keys/`, **không** ở bảng `setting_root."U01_KhoaBaoVe"` (bảng 0 dòng; log `No XML encryptor configured`, tức file khóa không mã hóa) [LAB 06/12]. Mất thư mục này thì token, cookie và dữ liệu mã hóa bằng DataProtection không giải được [KTC]. Khối này đóng gói thư mục khóa thành file tar quyền 600.

```
ls -ld /home/ucrm /home/ucrm/.aspnet/DataProtection-Keys
ls -l /home/ucrm/.aspnet/DataProtection-Keys/
mkdir -p /root/ucrm-dpkeys && chmod 700 /root/ucrm-dpkeys
tar -czpf /root/ucrm-dpkeys/dpkeys-$(date +%F).tgz -C /home/ucrm .aspnet/DataProtection-Keys
chmod 600 /root/ucrm-dpkeys/*.tgz
tar -tzf /root/ucrm-dpkeys/dpkeys-$(date +%F).tgz
```
**Phải thấy:** chủ `ucrm`, không ai khác đọc được [SL: `useradd -m` tạo home 700]; ít nhất một file `key-<guid>.xml` [LAB 06/12]; `tar -tzf` liệt kê đúng file đó.
- File khóa là secret: giữ như bản dump `ucrm`. Chép ra ngoài VM cùng chỗ với backup DB01 nếu VietBank có chỗ.
- Lặp lại sau mỗi lần nâng cấp BE và trước mọi rollback. Lịch tự động: chờ #152.

**Ghi:** tên file key ……

**Mốc "xong Mức 1".** Chưa có chứng chỉ thì dừng ở đây (Phần D2).

### K16. App01: SELinux, chứng chỉ, Nginx
**Máy:** App01. **Điều kiện:** đã nhận chứng chỉ IT ký (C5).

**Mục đích:** cho Nginx gọi vào BE qua loopback (SELinux); cài chứng chỉ VietBank ký và kiểm chứng chỉ khớp khóa sinh ở K5; cấu hình Nginx (HTTPS 443, FE theo path, proxy `/ucrm-be/`, chặn health, swagger, admin); chạy và kiểm.

```
setsebool -P httpd_can_network_connect 1
getsebool httpd_can_network_connect
vi /etc/nginx/ssl/uat.crt
vi /etc/nginx/ssl/vietbank-ca.crt
```
- `uat.crt`: dán chứng chỉ server **trước**, CA trung gian **sau**, giữ nguyên các dòng `-----BEGIN CERTIFICATE-----` và `-----END CERTIFICATE-----`.
- `vietbank-ca.crt`: CA gốc (để kiểm bằng `curl`).
- Chép bằng SFTP thay cho `vi` nếu được (đặt đúng 2 đường dẫn trên).
- **Chỉ có console, IT đặt file chứng chỉ vào `/tmp`** (không dán được): thay 2 lệnh `vi` ở trên bằng các lệnh dưới [thêm, chưa diễn tập]. Trước hết xem dòng đầu từng file. Phải ra `-----BEGIN CERTIFICATE-----` (dạng PEM). Không ra (file `.cer` dạng nhị phân DER) thì đổi sang PEM bằng dòng 2 [KTC]:
  ```
  head -1 /tmp/<file>
  openssl x509 -inform der -in /tmp/<file>.cer -out /tmp/<file>.pem
  cat /tmp/<chứng chỉ server>.pem /tmp/<CA trung gian>.pem > /etc/nginx/ssl/uat.crt
  cp /tmp/<CA gốc>.pem /etc/nginx/ssl/vietbank-ca.crt
  ```
  Không có CA trung gian thì bỏ tên file đó khỏi lệnh `cat`. Dòng 2 chỉ dùng cho file DER. Sau đó chạy tiếp khối `restorecon …` bên dưới như bình thường.
```
restorecon -Rv /etc/nginx/ssl
openssl x509 -in /etc/nginx/ssl/uat.crt -noout -subject -enddate -ext subjectAltName
openssl verify -CAfile /etc/nginx/ssl/vietbank-ca.crt -untrusted /etc/nginx/ssl/uat.crt /etc/nginx/ssl/uat.crt
openssl x509 -in /etc/nginx/ssl/uat.crt -noout -pubkey | sha256sum; openssl pkey -in /etc/nginx/ssl/uat.key -pubout | sha256sum
```
**Phải thấy:** `httpd_can_network_connect --> on` [LAB 06/12]; subject và SAN đúng domain, ngày hết hạn hợp lý; `verify` ra `OK`; 2 hash public key giống nhau, tức chứng chỉ khớp khóa sinh ở K5 [KTC].

Tắt server mặc định của gói nginx.org (nằm ở `conf.d/default.conf`) [runbook cũ 7.10]:
```
mv /etc/nginx/conf.d/default.conf /etc/nginx/conf.d/default.conf.off
```
```
vi /etc/nginx/conf.d/uat.conf
```
Nội dung (gõ đúng từng dòng; nginx 1.30 dùng `listen 443 ssl;` cùng `http2 on;` [KTC]; LAB chạy Nginx 1.24 nên cấu hình này chưa diễn tập đúng nguyên văn):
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
Chạy và kiểm:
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
**Giải thích:** hàm `chk` gọi HTTPS tới domain UAT nhưng trỏ về `127.0.0.1` (`--resolve`), kiểm chứng chỉ bằng CA gốc VietBank (`--cacert`), rồi in mã HTTP. Vòng `for` thứ nhất: trang chính và 2 FE. Vòng thứ hai: các đường phải bị chặn. Lệnh `curl -sI … | grep`: 3 header bảo mật.

**Phải thấy** [LAB 06/12]:
- `nginx -t`: `syntax is ok`, `test is successful`.
- Vòng 1: `/` ra `302`, `/ucrm-tenant/` và `/ucrm-root/` ra `200`.
- Vòng 2: mọi đường `404`, kể cả viết hoa. Health không mở qua Nginx là **đúng thiết kế**; `/dwh_tenant/` `404` vì chưa cài DWH (**DWH không làm ngày mai**).
- Đủ 3 header: `x-frame-options: DENY`, `strict-transport-security`, `content-security-policy-report-only`.
- `ss`: Nginx chỉ nghe 443, không còn 80.

**Nếu khác:** `curl` báo lỗi CA → kiểm lại `vietbank-ca.crt` với IT. **Không** bỏ qua kiểm chứng chỉ của `curl`. Từ PC admin (PowerShell): `Test-NetConnection <IP App01> -Port 443` phải `True`.

**Làm ngay sau K16:** K17 bước 1 (đổi mật khẩu `admin@ucrm.local`), vì từ lúc này web đã mở ra mạng [SL].

**Ghi:** hạn chứng chỉ …… · verify OK ☐ · vòng 2 toàn `404` ☐

### K17. crm-root: tài khoản root, Ngành nghề, Bản mẫu DB, tenant
**Máy:** PC trong mạng VietBank (tin CA VietBank, không có lỗi chứng chỉ); DB01 cho các lệnh kiểm.

**Mục đích:** đổi ngay mật khẩu mặc định của tài khoản root; tạo ngành nghề; dựng DB mẫu; tạo một tenant thử và kiểm DB tenant.

**Bước 1. Đăng nhập và đổi mật khẩu root** [LAB 06/12, R6, R7]
- Mở `https://callcenter-uat.vietbank.com.vn/ucrm-root/`, đăng nhập `admin@ucrm.local`. Mật khẩu mặc định: đọc trong `/opt/bundle/ucrm/db/init/README-khoi-tao.md` trên máy; không chép vào CR, vault, chat. **Đổi ngay.**
- Menu "Đổi mật khẩu" ở góc tên admin **không hoạt động** (stub trong FE build `1822c0e9`). Đường đúng: Cài đặt → **Người dùng root** → rê chuột vào thẻ `admin@ucrm.local` → icon đỏ **ngoài cùng bên phải**, ngay sau icon xóa (cả hai ẩn tới khi rê chuột, cùng màu đỏ). **Cẩn thận không bấm nhầm icon xóa.**
- Mật khẩu mới (password manager): ≥ 8 ký tự, có hoa, thường, số, 1 ký tự trong `@#$%^&+=`. Đổi xong mọi phiên bị đăng xuất; đăng nhập lại bằng mật khẩu mới.
- Đăng xuất, thử mật khẩu mặc định **một** lần: phải bị từ chối [chưa diễn tập]. Kiểm trên DB01 (không đụng cột `password`; hỏi mật khẩu `ucrm`):
```
psql -h 127.0.0.1 -U ucrm -d ucrm -Atc 'SELECT username, wrong_password_number, block_time FROM setting_root."U01_User"'
```
`block_time` phải rỗng. LAB: `admin@ucrm.local|0|` sau 2 lần sai rồi 1 lần đúng (bộ đếm về 0 khi đăng nhập đúng [SL]).

**Bước 2. Phiên bản DB:** DB gốc **Đã áp 31, Chờ 0**, "Tự áp khi khởi động: bật" [LAB 06/12]. Có migration chờ thì dừng, hỏi anh QuangBA.

**Bước 3. Ngành nghề (R8):** bảng ngành nghề trống sau script khởi tạo, nên form Bản mẫu DB không chọn được ngành nghề. Mở `/ucrm-root/settings/industry`, tạo một ngành nghề (LAB: "Ngân hàng") [LAB 06/12].

**Bước 4. Trước khi dựng DB mẫu**, trên DB01 (ghi giờ làm mốc log):
```
sudo -iu postgres psql -Atc "SELECT datname, usename, backend_type, state FROM pg_stat_activity WHERE datname IN ('template1','u02_tpl_vietbank')"
date '+%F %T'
```
Không được có phiên của `postgres` hay DBA (đóng psql, pgAdmin đang mở vào 2 DB này).

**Bước 5. Bản mẫu DB (R9):** Cài đặt → **Bản mẫu DB**: Mã bản mẫu `u02_tpl_vietbank` (chữ thường, ≤ 63 ký tự), Tên (LAB: `VietBank UAT`), Phiên bản `5.1.0`, Đường dẫn script DB `Scripts/DefaultTemplate.sql` (bắt buộc; đường dẫn tương đối trong thư mục BE, file đã kiểm ở K13), Ngành nghề, bật "Kích hoạt". **Bấm "Dựng database mẫu" trước, rồi mới bấm Lưu.** Bấm Lưu trước thì BE báo "Template code does not match any template database on the running shards…" (lỗi nghiệp vụ, không hại) [LAB 06/12].
- **Phải thấy** [LAB 06/12, dựng trong khoảng 3 giây]: FE "Mac dinh: Đã dựng xong · 3556 câu lệnh, 295 lỗi"; log BE `[TaoDatabaseMau] nap kich ban: 295/3556 cau bao loi`.
- Đếm lỗi theo loại trên DB01:
```
grep -h 'ERROR:' /var/lib/pgsql/17/data/log/postgresql-*.log | grep 'ucrm@u02_tpl_vietbank' | sed 's/.*ERROR: *//' | sort | uniq -c | sort -rn
```
  Đúng **158** `must be able to SET ROLE "postgres"`, **134** `role "app" does not exist`, **3** `must be owner of extension …` (`pg_stat_statements`, `pgcrypto`, `uuid-ossp`), 0 loại khác [LAB 06/12, khớp từng loại]. `grep` cộng dồn mọi lần dựng: dựng lại thì trừ số lần trước.
- **Nếu khác:** lỗi loại khác (`relation/function/type … does not exist`, `syntax error`, `permission denied for schema`) → **D4**.

**Bước 6. Tạo tenant** từ bản mẫu: nhập luôn mật khẩu admin tenant (quy tắc như bước 1). Để trống thì BE gửi email mời, mà UAT chưa có hộp thư hệ thống nên tạo tenant lỗi [runbook cũ 7.11].
- Sau khi dựng DB mẫu, BE vẫn giữ **một phiên idle của `ucrm`** vào `u02_tpl_vietbank`. Phiên này **không** cản việc tạo tenant: BE tự xử lý, phiên mất sau khi tạo [LAB 06/12; cơ chế SL].
- **Phải thấy** [LAB 06/12]: job `tao_tenant` "xong 4 buoc" trong khoảng 3 giây; log BE "Áp 340 migration mới" (tới V358), NOTICE `already exists, skipping` là bình thường; `DoiSoatLienKet` SACH; `OutboxDispatcher shards refreshed: 2 (root + 1 tenants)`.
- Ghi nhận, không chặn: 1 `WRN [EventBus] Topic "ucrm_create_tenant" … KHONG co subscriber`; header crm-root hiện nhãn `LOCAL` dù BE chạy Production.
- **Nếu khác:** `being accessed by other users` → làm lại bước 4, tạo lại (tính 1 lần thử). Tenant `migration_failed` → bấm "Áp lại migration", xem log `[Migration] Tenant … migrate THẤT BẠI`.

**Bước 7. Kiểm DB tenant trên DB01** (runbook cũ 6.7 bước 4; mỗi lệnh `psql -U ucrm` hỏi mật khẩu `ucrm`):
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
**Phải thấy** [LAB 06/12]: `u02_tpl_vietbank|t|ucrm`, `U02_…|f|ucrm`; `echo` ra đúng một tên (ghi vào Phụ lục 1, dùng ở K19); 6 extension chủ `postgres`; `ucrm|279`; `XONG: DB tenant … (đủ 340 migration tenant, checksum khớp)`; `rc=0`.

**Ghi:** giờ dựng DB mẫu …… · 158/134/3 ☐ · tên tenant …… · DB `U02_` ……

### K18. Tenant: chức năng và WebSocket
**Máy:** PC VietBank (trình duyệt); App01 cho lệnh kiểm.

**Mục đích:** đăng nhập tenant thử, thao tác dữ liệu cơ bản, xác nhận API và WebSocket (thông báo thời gian thực) đi qua Nginx.

1. Mở `https://callcenter-uat.vietbank.com.vn/ucrm-tenant/`, đăng nhập admin tenant [LAB 06/12: đạt].
2. Tạo và sửa một record, upload một file, tìm kiếm [**chưa diễn tập**]. File upload phải nằm dưới `/u01/ucrm/storage` (App01):
```
find /u01/ucrm/storage -type f -mmin -30 | head
```
3. F12 → Network:
   - API đi tới `https://<domain>/ucrm-be/...`, trả 2xx hoặc 401. Vài 401 ngay sau đăng nhập là FE gọi trước khi có token (log BE `[auth:Token] TU CHOI … khong co header Authorization`): chấp nhận [LAB 06/12].
   - 404 `/ucrm-be/ucrm-setting-root/api/thuong-hieu/theo-host`: chưa cấu hình thương hiệu theo host, FE dùng `brands/default`; không chặn [LAB 06/12].
   - **WebSocket:** FE tenant nối `…/notification-hub` bằng transport WebSockets, `skipNegotiation` (không có đường dự phòng). Xác nhận bằng **một** trong hai: F12 → lọc WS → `notification-hub` trạng thái `101`; hoặc log BE (App01):
```
grep -hE 'SignalR.Auth|connected to NotificationHub' /u01/ucrm/logs/log-*.txt | tail -5
```
   ra `[SignalR.Auth] CHAP NHAN … tenant=…` và `A client connected to NotificationHub` [LAB 06/12]. Access log Nginx chỉ ghi dòng `101` khi kết nối đóng, nên không thấy ngay là bình thường [SL].
   - Script CTI widget từ `cn247.basebs.com` cần rule 4 (và rule phía BaseBS), để giai đoạn sau: chưa mở thì request này lỗi, ghi nhận, không chặn (LAB cũng không có CTI) [SL]. Lỗi Google Fonts trên crm-root là bình thường khi offline.

**Ghi:** đăng nhập tenant ☐ · record ☐ · upload ☐ · tìm kiếm ☐ · WebSocket ☐

### K19. Backup lần 2 và restore thử (chưa diễn tập ở LAB)
**Máy:** DB01.

**Mục đích:** chạy backup lại khi đã có tenant, rồi restore thử bản dump DB gốc và DB tenant vào DB tạm để chắc bản backup dùng được; đo thời gian.

```
sudo -iu postgres /usr/local/bin/pg-backup-uat.sh; echo "rc=$?"
ls -lh /var/lib/pgsql/backup/$(date +%F)/
```
**Phải thấy:** `rc=0`; có thêm `U02_….dump`. DB mẫu (template) bị bỏ qua: mất thì dựng lại từ crm-root.

Restore thử DB gốc và một tenant (tên DB thử không được có dạng `U02_<32 hex>`). Thay `<ngày>` bằng tên thư mục backup (dạng `2026-12-07`), `U02_<…>` bằng tên DB tenant ở K17 bước 7. `sudo -iu postgres` mở phiên của user `postgres`; `exit` để quay lại root:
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
**Phải thấy [SL]:** `rc=0`; DB gốc `31`; hai số đếm tenant bằng nhau. Ghi thời gian (dòng `real` của `time`) vào phiếu. **Không** dùng `U01_KhoaBaoVe` làm tiêu chí (bảng rỗng, R5); khóa DataProtection kiểm ở K15.

**Nếu khác:** lỗi `must be owner of extension` khi restore tenant (extension tenant thuộc `postgres`) → ghi lại; không đổi cách cài extension onsite.

Restore thật (khi cần), các điểm phải nhớ [runbook cũ 6.8]:
- DB `ucrm` chưa có: `pg_restore --create --exit-on-error -d postgres …/ucrm.dump` (mang theo `search_path` và quyền mức DB). Đã tạo DB trước thì chạy thêm `ALTER DATABASE ucrm SET search_path = setting_root, public;` và `REVOKE CONNECT ON DATABASE ucrm FROM PUBLIC;`.
- `globals.sql` không có mật khẩu: đặt lại bằng `\password`; role `ucrm` phải đặt **đúng mật khẩu cũ** (chuỗi kết nối shard lưu mật khẩu này, #127).
- Dựng lại DB01: chạy lại phần `template1` của K9 bước 1 trước khi restore.
- Restore DB phải đi cùng **khóa DataProtection** đúng thời điểm (K15): giải `dpkeys-<ngày>.tgz` vào `/home/ucrm`, `chown -R ucrm:ucrm`, `restorecon -R /home/ucrm`, rồi start BE [SL].

**Ghi:** rc …… · thời gian restore gốc …… tenant ……

### K20. Nghiệm thu (App01, DB01)
Theo Phần G1. Ghi kết quả vào phiếu G3 và CR.

---

## Phần G. Nghiệm thu, bàn giao, phiếu ghi kết quả

### G1. Nghiệm thu (K20, theo runbook onsite §5)
Ghi chú "LAB" là mức đã chứng minh ngày 06/12 trên RHEL 9.4 (Đạt / Một phần / Chưa).

**1. Service** (LAB: Đạt, sau ~5 giờ chạy). App01:
```
systemctl is-active nginx redis ucrm-be
systemctl show -p NRestarts nginx redis ucrm-be
```
DB01:
```
systemctl is-active postgresql-17
```
Phải thấy: mọi dòng `active`, mọi `NRestarts=0`.

**2. Cổng nghe** (LAB: Một phần, đã kiểm 8888, 443). Cả hai máy: `ss -ltnp`. App01: 443, 22 ở IP ngoài; 6379 ở `127.0.0.1` và `::1`; 8888 chỉ `127.0.0.1`; không có 80. DB01: 5432 ở `127.0.0.1`, `::1`, IP DB01.

**3. Firewall** (LAB: Một phần, chỉ có firewalld). K6 đạt, và bảng test [runbook cũ §5.3]. App01:
```
timeout 3 bash -c "</dev/tcp/${DB01_IP}/5432" && echo OK
timeout 3 bash -c "</dev/tcp/10.169.90.58/443" && echo OK
```
PC admin (PowerShell): `Test-NetConnection <IP App01> -Port 443` ra `True`.
- Đọc kết quả [runbook cũ §5.3]: `OK` là thông; `Connection refused` là đã tới host nhưng chưa có service nghe (coi như firewall đã mở); `No route to host` là firewalld máy đích chặn; timeout là firewall mạng chặn.
- Dòng 2 (App01 → `cn247.basebs.com`) cần rule 10, để giai đoạn sau: chưa mở thì timeout là đúng dự kiến, ghi "chưa mở".

**4. uCRM** (LAB: Đạt, trừ upload, tìm kiếm, thử lại mật khẩu mặc định): K14d, K14e, K16, K17, K18 đạt; file kiểm root và tenant in `XONG`.

**5. WebSocket** (LAB: Đạt, qua log BE): K18 bước 3.

**6. Backup** (LAB: Một phần, chạy tay đạt; restore, cron chưa): thư mục ngày có `BACKUP_OK`; cron có; restore thử K19 đạt; sáng hôm sau có thư mục mới và `ausearch -m AVC -ts today -c pg_dump` sạch.

**7. Khóa DataProtection** (LAB: Chưa): K15 có file key, có bản tar quyền 600.

**8. Secret** (LAB: Một phần): chạy lại dòng `grep -noiE …` của K14a trong `/u01/ucrm/be`, không ra dòng nào; `appsettings.Development.json`, `appsettings.json.orig` quyền 600 chủ root; `uat.key` 600; `/etc/ucrm/ucrm-be.env` 600; `/etc/redis/auth.conf` 640; `/root/ucrm-dpkeys` 700.

**9. SELinux** (LAB: Một phần): `ausearch -m AVC,USER_AVC -ts today` không có lỗi của nginx, Host, redis, postgres.

**10. DB** (LAB: Một phần, superuser và pg_hba đạt). DB01, hai lệnh của K8:
```
sudo -iu postgres psql -c "SELECT line_number,type,database,user_name,address,auth_method,error FROM pg_hba_file_rules"
sudo -iu postgres psql -Atc "SELECT rolname FROM pg_roles WHERE rolsuper"
```
Rồi `sudo -iu postgres psql`, gõ tại `postgres=#` (câu 2 lấy từ [runbook cũ §8 dòng 9], thêm dấu `;`):
```
SELECT rolname FROM pg_authid WHERE rolcanlogin AND rolname <> 'postgres' AND (rolpassword IS NULL OR rolpassword NOT LIKE 'SCRAM-SHA-256$%');
SELECT rolname, rolcreatedb FROM pg_roles WHERE rolname IN ('ucrm','dwh_app');
\q
```
Phải thấy: không có dòng `trust`; superuser chỉ `postgres`; câu `pg_authid` không ra dòng nào (mọi role đăng nhập trừ `postgres` đều có mật khẩu SCRAM); `ucrm` có `rolcreatedb` = `t` (không có `dwh_app` vì chưa cài DWH).

**11. Kết nối DB** (LAB: Đạt, ssl): câu `pg_stat_ssl` ở K14e: mọi dòng từ IP App01 có `ssl` = `t`. Mức đỉnh `pg_stat_activity` chỉ ghi khi có test tải (không làm ngày 07/12).

**12. Log** (LAB: Đạt). App01:
```
grep -c -e '\[ERR\]' -e '\[FTL\]' /u01/ucrm/logs/log-$(date +%Y%m%d).txt
```
Trừ số dòng Consul `localhost:8500` (`grep -c 8500` trên cùng file), đọc từng dòng còn lại. LAB 22:20: 127 ERR = 120 Consul + 4 lỗi form bản mẫu do sai thứ tự + 3 BadRequest đăng nhập sai.

**13. Gói cấu hình** (LAB: Chưa; ngày 07/12 chỉ làm nếu còn thời gian): xuất rồi nhập thử Gói cấu hình tenant, theo Khối GOI của CR LAB pha 2: xuất Gói cấu hình của tenant thử; tạo tenant thứ hai từ DB mẫu (nhập mật khẩu admin); nhập gói vào tenant thứ hai (không nhập vào tenant đang thử); đọc log BE xem có `must be owner of extension` hay lỗi khác, ghi nguyên văn (không có secret) vào CR.

### G2. Bàn giao cuối ngày
- Chép phiếu G3 vào CR mục "Kết quả thực tế".
- Báo đầu mối IT VietBank:
  - trạng thái (Mức 1 hay Mức 2), URL `https://callcenter-uat.vietbank.com.vn/ucrm-tenant/` và `/ucrm-root/`;
  - backup chạy 01:30 hằng đêm vào `/var/lib/pgsql/backup` trên DB01, giữ 7 ngày, nằm cùng disk với dữ liệu: nhờ VietBank chép ra chỗ khác nếu có [runbook cũ §0 Q6];
  - thư mục khóa DataProtection `/root/ucrm-dpkeys/` trên App01 là secret: chép ra ngoài VM cùng chỗ với backup DB01 nếu VietBank có chỗ (K15);
  - giới hạn UAT offline: captcha Internet Form, OAuth hộp thư Google/Microsoft, Google Fonts trên crm-root;
  - snapshot giữ đến khi hai bên thống nhất.
- Mật khẩu (role DB, admin root, admin tenant) chỉ nằm trong password manager: không ghi vào CR, vault, chat.
- Dừng giữa chừng (chờ chứng chỉ): ghi khối cuối cùng đã xong và trạng thái service vào CR.

### G3. Phiếu ghi kết quả (in một trang, điền tay)
- Ngày …… · Người thực hiện: Đăng · Đầu mối IT …… · Standby: anh QuangBA
- Snapshot DB01: tên …… giờ …… · Snapshot App01: tên …… giờ ……
- sha256 tar khớp `c42086b0…0ac4`: DB01 ☐ App01 ☐ · 4 gpg key (K1) ……

| Khối | Máy | Bắt đầu | Xong | ID dnf / số cần ghi | Đạt | Lỗi gặp, cách xử lý |
|---|---|---|---|---|---|---|
| K2 | DB01 | | | release …… OPENSSL …… | | |
| K2 | App01 | | | release …… OPENSSL …… | | |
| K1 | DB01 | | | 4 key ☐ | | |
| K1 | App01 | | | 4 key ☐ | | |
| K3 | DB01 | | | OSREPO …… | | |
| K3 | App01 | | | OSREPO …… | | |
| K4 | DB01 | | | mốc ID …… sau ID …… | | |
| K4 | App01 | | | mốc ID …… sau ID …… | | |
| K5 | App01 | | | giờ gửi CSR …… | | |
| K6 | DB01 | | | 2 rich rule ☐ | | |
| K6 | App01 | | | `https ssh` ☐ | | |
| K7 | DB01 | | | ID …… `/var/lib` trống …… | | |
| K8 | DB01 | | | tên DBA …… | | |
| K9 | DB01 | | | rc …… 31 ☐ 62 ☐ XONG ☐ | | |
| K10 | DB01 | | | rc …… | | |
| K11 | App01 | | | ID …… nginx …… pg_dump …… | | |
| K12 | App01 | | | ID …… redis …… | | |
| K13 | App01 | | | domain FE ☐ nhãn ☐ | | |
| K14 | App01 | | | start …… NRestarts …… ready 200 ☐ | | |
| K15 | App01 | | | file key …… | | |
| K16 | App01 | | | hạn chứng chỉ …… verify OK ☐ | | |
| K17 | PC, DB01 | | | 158/134/3 ☐ tenant …… | | |
| K18 | PC | | | WebSocket ☐ upload ☐ | | |
| K19 | DB01 | | | rc …… thời gian …… | | |
| K20 | Cả hai | | | 13 mục G1 ☐ | | |

---

## Phần H. Gặp lỗi thì làm gì

Bảng dành cho Đăng; R1–R9 là phát hiện LAB 06/12. Lỗi không có trong bảng → **D5**.

| Triệu chứng | Nguyên nhân | Cách xử lý |
|---|---|---|
| (K2) Không có `release 9.8`, hoặc dòng `--provides` không ra `OPENSSL_3.5.0` | Bộ gói chỉ hợp RHEL 9.8: nginx 1.30.5 cần `OPENSSL_3.2.0`, `3.5.0`; PG contrib rhel9.8 cần `3.4.0` (#151) | **D0**. Không có gói thay thế onsite |
| (K2) `rpm -q chrony` ra "not installed", `chronyd` không có | RHEL minimal không cài chrony [LAB 06/12] | Bình thường, K4 cài |
| (K2) `blkid /dev/sr0` không in gì | Ổ CD chưa gắn ISO hoặc chưa Connected; installer RHEL tháo đĩa khi reboot sau cài OS | Nhờ IT gắn ISO 9.8, tick Connected |
| (K2) fapolicyd `active` | Hardening của VietBank | Chưa diễn tập. Đăng quyết; làm tiếp thì xem mục 1 dưới bảng |
| (K2) `/u01` có `noexec`; firewalld `inactive` | Chuẩn của VietBank | **D0**. Không tự bật firewalld, không sửa mount |
| (K1) sha256 tar khác | File hỏng hoặc khác bản | Không giải nén, nhờ IT chép lại |
| (K1) `comm` in 4 key, không phải 2 | `nginx_signing.key` chứa 3 key [LAB 06/12] | Bình thường, ghi cả 4 |
| (K3+) `echo "$OSREPO"` rỗng, hoặc `dnfo: command not found` | Phiên mới chưa `source /root/uat.env` | `sudo -i`, `source /root/uat.env` |
| (K3+) `dnf` in "This system is not registered…" | Máy không đăng ký subscription | Bình thường [LAB 06/12] |
| (K3+) Sau reboot `dnfo` lỗi đọc repo ISO | `/mnt/iso` không ở `fstab` | `mount -o ro /dev/sr0 /mnt/iso` |
| (K4+) `--assumeno` kết thúc bằng `Operation aborted.` | Đúng thiết kế | Bình thường, đọc bảng |
| (K4+) Bảng có `Upgrading:`, `Downgrading:`, `Removing:`, `nothing provides`, `conflicts`, `Error` | Gói không hợp OS | **D1** |
| (K4+) Dòng sau lệnh `dnf` bị "nuốt" làm câu trả lời `[y/N]` | Dán chung khối (R2) | Luôn tách 2 khối |
| (K4+) `dnf history list \| head -2` không ra ID | Chỉ in thông báo subscription (R1) | Dùng lệnh ở E1 mục 7 |
| (K4) `dnf` tự import 2 key Red Hat | `gpgkey` trong `iso.repo` | Bình thường [LAB 06/12] |
| (K4) `tar` in `Removing leading '/' from member names` | Cách `tar` ghi đường dẫn | Bình thường [KTC] |
| (K4) `chronyc sources` không có `^*` sau 5 phút | Rule 12 chưa mở, hoặc sai IP NTP | Kiểm rule và IP, ghi lệch, làm tiếp |
| (K4) Giờ VM nhảy lùi; `chronyd` đã `enabled` trước lệnh enable | Đồng bộ lần đầu; preset của gói | Bình thường [LAB 06/12] |
| (K5) SAN rỗng | Chưa `source /root/uat.env` | Nạp lại, chạy lại dòng 2–4 của K5 [SL] |
| (K6) `--list-all` hiện rich rule có dấu nháy; runtime và permanent khác ở `(active)`, `interfaces:`, thứ tự rich rule | Cách hiển thị | Bình thường [LAB 06/12] |
| (K7) `pg_file_settings` báo `setting could not be applied` ở 4 tham số | 4 tham số cần restart | Bình thường; lỗi khác thì sửa trước khi restart |
| (K7) `SHOW ssl` ra `off` | Chạy cùng phiên với `pg_reload_conf()` (R3) | Chạy lệnh riêng, ra `on` |
| (K7, K11) `nothing provides libssl.so.3(OPENSSL_3.x.0)` | OpenSSL của OS cũ hơn bản gói cần | **D1/D0** |
| (K8) Role đăng nhập lỗi sau khi đặt mật khẩu bằng chuỗi SCRAM tự tính | PG coi chuỗi là mật khẩu thường [LAB 06/12] | Chỉ dùng `\password` |
| (K9) `rc=3` / `rc=2` / `rc=1` | Lỗi SQL (đã rollback) / kết nối, xác thực / không đọc được file | Xem `/root/ucrm_init.log`, sửa nguyên nhân |
| (K9) `must be owner of extension uuid-ossp` | DB `ucrm` tạo nhầm từ `template1` | Kiểm chưa có DB `u02%`, `DROP DATABASE ucrm;`, tạo lại từ bước 1, ghi CR |
| (K9) `schema "_shared" already exists` | Script đã chạy trước đó | `SELECT count(*) FROM _shared.schema_migrations` ra `31` và lần trước `rc=0` thì đã xong |
| (K9, K17) `ERROR: [nang-cap] …`, `rc=3` | DB lệch phiên bản hoặc checksum | Dừng, gọi anh QuangBA; bỏ qua lời khuyên "nâng lên v5.0.9" |
| (K12) Không có stream `redis:7` | ISO hoặc repo thiếu module | **D2**; không làm nhánh remi ngày mai |
| (K12) `redis-cli` không kèm `REDISCLI_AUTH` ra `NOAUTH` | Redis bật mật khẩu | Bình thường [LAB 06/12] |
| (K13) `CON-SOT` | `fe-new` còn file | Xem `/u01/ucrm/fe-new` còn gì, ghi lại (D5) |
| (K13) Domain trong FE khác `callcenter-uat.vietbank.com.vn` | Bản build FE khác | Dừng: phải build lại FE (#108) |
| (K13) Nhãn SELinux sai | Thứ tự rule `semanage fcontext` | Mục 2 dưới bảng |
| (K14) Không ra `BIEN-OK` | Biến mất do mở phiên mới | `source /root/uat.env`, `RP=$(awk '{print $2}' /etc/redis/auth.conf)`, `read` lại |
| (K14) Rớt phiên giữa khối `( umask 077; … )` | Mất kết nối khi đang ghi env | Trước khi chạy lại, xem `grep -c . /etc/ucrm/ucrm-be.env`: `12` thì chạy lại cả khối (sau `BIEN-OK`); `19` là đã xong, không chạy lại (ghi thêm sẽ trùng dòng); số khác → D5 [SL] |
| (K14) Log `chua khai AuditLog:TrustedProxies` | Khai dạng chuỗi (R4) | Dùng `AuditLog__TrustedProxies__0=127.0.0.1` |
| (K14) `[ERR]` Consul `localhost:8500` refused, khoảng 5 phút một lần | UAT không có Consul | Chấp nhận (LAB: 120 dòng/ngày) |
| (K14) Cảnh báo không có Chromium, Turnstile, Firebase, `[U36]` 4 việc tùy chọn | Tính năng không dùng ở UAT offline | Chấp nhận |
| (K14) `203/EXEC` kèm AVC `nnp_transition` | `NoNewPrivileges` chặn chuyển domain SELinux | Mục 3 dưới bảng |
| (K14) `NRestarts` tăng, `Từ chối khởi động`, migration APPLY ở DB gốc, lệch checksum | BE không lên như mong đợi | **D3** |
| (K15) `U01_KhoaBaoVe` 0 dòng | Khóa ở `/home/ucrm/.aspnet` (R5) | Bình thường; sao lưu ở K15 |
| (K16) `/ucrm-be/health/…` qua Nginx ra `404` | Đúng thiết kế; health chỉ kiểm qua `127.0.0.1:8888` | Bình thường |
| (K16) `/dwh_tenant/` ra `404` | Chưa cài DWH | Bình thường |
| (K16) `curl` báo lỗi CA | File CA gốc sai hoặc thiếu | Kiểm `vietbank-ca.crt` với IT; không bỏ kiểm chứng chỉ |
| (K16) `openssl verify` không `OK`, hoặc 2 hash public key khác nhau | Chứng chỉ không ký từ CSR của K5, hoặc thiếu CA trung gian [SL] | Nhờ IT ký lại đúng CSR, gửi đủ chain |
| (K16) `nginx -t` lỗi | Thường do gõ sai `uat.conf` | Đọc dòng lỗi, sửa, thử lại (tối đa 2 lần) |
| (K17) Menu "Đổi mật khẩu" ở góc tên admin không phản hồi | Stub trong FE build `1822c0e9` (R6) | Cài đặt → Người dùng root → icon đỏ ẩn ngoài cùng bên phải thẻ user; cẩn thận icon xóa |
| (K17) Form từ chối mật khẩu mới | Quy tắc FE (R7) | ≥ 8, hoa, thường, số, 1 ký tự trong `@#$%^&+=` |
| (K17) Đổi xong bị đăng xuất | BE thu hồi mọi phiên | Đăng nhập lại bằng mật khẩu mới |
| (K17) Form Bản mẫu DB không chọn được Ngành nghề | Bảng ngành nghề trống (R8) | Tạo ở `/ucrm-root/settings/industry` |
| (K17) Bấm Lưu báo "Template code does not match any template database on the running shards…" | Lưu trước khi dựng (R9) | "Dựng database mẫu" trước, rồi Lưu; lỗi không hại |
| (K17) "3556 câu lệnh, 295 lỗi" | 158 + 134 + 3 do `ucrm` không phải superuser | Bình thường nếu đúng từng loại; khác → **D4** |
| (K17) Còn 1 phiên idle `ucrm` vào `u02_tpl_vietbank` | Phiên pool của BE | Không cản tạo tenant [LAB 06/12] |
| (K17) `being accessed by other users` | Phiên khác vào DB nguồn | Làm lại bước 4, tạo lại (tính 1 lần thử) |
| (K17) Tenant `migration_failed` | Migration tenant lỗi | "Áp lại migration", xem log `[Migration] Tenant … migrate THẤT BẠI` |
| (K17) NOTICE `already exists, skipping`; 1 WRN EventBus `ucrm_create_tenant`; nhãn `LOCAL` | Hành vi hiện tại của bản build | Bình thường hoặc ghi nhận, hỏi anh QuangBA sau |
| (K18) Vài `401` ngay sau đăng nhập | FE gọi API trước khi có token | Chấp nhận [LAB 06/12] |
| (K18) `404` `…/thuong-hieu/theo-host` | Chưa cấu hình thương hiệu theo host | Không chặn |
| (K18) Access log Nginx không có dòng `101` | Nginx chỉ ghi khi kết nối WebSocket đóng [SL] | Xác nhận bằng F12 hoặc log BE |
| (K18) Lỗi Google Fonts; script CTI `cn247.basebs.com` lỗi | Offline; rule 4 để giai đoạn sau | Ghi nhận, không chặn [SL] |
| (K19) `must be owner of extension` khi restore tenant | Extension tenant thuộc `postgres` | Ghi lại; không đổi cách cài extension onsite |

**Xử lý chưa diễn tập (chỉ dùng khi gặp, ghi vào CR mục Điều chỉnh trước khi làm):**
1. **fapolicyd `active`** (K2): trust thư mục BE sau K13, trước K14, và trust lại sau mỗi lần nâng cấp [runbook cũ 7.5e, KTC; chép phần uCRM, bỏ dòng DWH]:
```
fapolicyd-cli --file add /u01/ucrm/be/ --trust-file ucrm
fapolicyd-cli --update
```
   Rollback: Phần I5.
2. **Nhãn SELinux sai** ở K13 [runbook cũ 7.5f]: `semanage fcontext -d` cả 3 rule của K13; thêm lại 2 rule cụ thể (FE `httpd_sys_content_t`, `Host` `bin_t`) **trước**, rule `/u01(/.*)?` **sau**; rồi `restorecon -R /u01` và kiểm lại bằng lệnh `ls -Zd` của K13. LAB đúng nhãn ngay lần đầu.
3. **`203/EXEC` kèm AVC `nnp_transition`** ở K14 [runbook cũ 7.6c]: `vi /etc/systemd/system/ucrm-be.service`, xóa dòng `NoNewPrivileges=yes`; rồi `systemctl daemon-reload`, `systemctl reset-failed ucrm-be`, `systemctl enable --now ucrm-be` (các lệnh của K14d); kiểm lại như K14d. LAB giữ được dòng này.

---

## Phần I. Rollback

### I1. Nguyên tắc
- Mọi bước rollback phải ghi trong CR; Đăng quyết định.
- Trước khi rollback: chép bản dump DB01 (`/var/lib/pgsql/backup/<ngày>/`) và `/root/ucrm-dpkeys` ra ngoài VM, nếu cần giữ.
- Lệnh `dnf` rollback cũng hỏi `[y/N]`: gõ riêng, đọc bảng trước khi trả lời `y`.

### I2. Toàn bộ
IT VietBank revert snapshot (G5) cả hai VM. Mọi thứ đã cài mất theo, kể cả backup trên VM.

### I3. Gói (theo ID ghi ở mỗi bước, mới trước cũ sau)
- App01 `systemctl disable --now ucrm-be nginx redis`; DB01 `systemctl disable --now postgresql-17` (chỉ khi CR gỡ cả PostgreSQL).
- `dnfo history undo <ID>` từng transaction của mình (ID ghi ở K4, K7, K11, K12), hoặc `dnfo history rollback <ID mốc K4>`. Đọc kỹ bảng trước khi trả lời `y`.
- `dnfo module reset redis`.
- `rpm -e` 4 key đã ghi ở K1 (3 nginx + 1 PGDG).

### I4. `/etc`
Không bung toàn bộ tar vào `/` (sẽ ghi đè `passwd`, `shadow`, `group`). Bung ra chỗ tạm, so, rồi chỉ trả đúng file cần [runbook cũ §9]:
```
mkdir /root/etc-pre && tar --selinux --xattrs -xzpf /root/etc-pre-ucrm.tgz -C /root/etc-pre
diff /root/etc-pre/etc/chrony.conf /etc/chrony.conf
tar --selinux --xattrs -xzpf /root/etc-pre-ucrm.tgz -C / etc/chrony.conf
restorecon -v /etc/chrony.conf
```
Thay `chrony.conf` bằng file cần trả. Bản `chrony.conf` gốc của gói còn ở `/root/chrony.conf.rpmdefault`.

### I5. App01, phần ngoài gói
- Xóa `/etc/systemd/system/ucrm-be.service`, rồi `systemctl daemon-reload`.
- `semanage fcontext -d` 3 rule ở K13; `setsebool -P httpd_can_network_connect 0`.
- Nginx: xóa `conf.d/uat.conf`; đổi `default.conf.off` về `default.conf`.
- firewalld [runbook cũ §9]: `firewall-cmd --permanent --zone=$FWZONE --remove-service=https --add-service=cockpit --add-service=dhcpv6-client`, rồi `firewall-cmd --reload`.
- Nếu đã trust fapolicyd (Phần H mục 1): `fapolicyd-cli --file delete` cho `/u01/ucrm/be/`, rồi `fapolicyd-cli --update` [runbook cũ §9, chưa diễn tập].
- Khi CR ghi rõ (secret, dữ liệu khách hàng): xóa `/etc/ucrm`, `/etc/redis/auth.conf`, `/etc/nginx/ssl/`, `/root/uat.csr`, `/var/lib/redis/`, `/u01/ucrm` (có file upload), `/opt/bundle` (có `appsettings.Development.json`). `userdel -r ucrm` xóa luôn `/home/ucrm/.aspnet` (khóa DataProtection): chỉ làm sau khi đã có bản K15.

### I6. DB01, phần ngoài gói
- Tham số: chép `postgresql.auto.conf.pre` đè lại, `systemctl restart postgresql-17`. pg_hba: chép `pg_hba.conf.pre` đè lại, reload.
- Xóa `/etc/cron.d/pg-backup-uat`.
- firewalld [runbook cũ §9]: `firewall-cmd --permanent --zone=$FWZONE --remove-rich-rule="…"` cho từng rule (chuỗi trong dấu nháy đúng như K6), thêm lại `--add-service=cockpit --add-service=dhcpv6-client`, rồi `--reload`.
- PGDATA và `/var/lib/pgsql` chỉ xóa khi CR ghi rõ. `/opt/bundle` trên DB01: như App01.

### I7. Gỡ uCRM trên DB01 (khối `\gexec`, runbook cũ §9)
Dừng `ucrm-be` trên App01 trước. Chỉ làm sau khi bản dump đã chép ra ngoài VM. Chạy bằng `postgres`, đứng ở DB `postgres` (`sudo -iu postgres psql`):
```
SELECT datname, datistemplate FROM pg_database WHERE datdba = 'ucrm'::regrole;
```
Chép kết quả vào CR. Chỉ được có `ucrm`, `u02_tpl_…` và các `U02_<32 hex>`; thấy DB lạ thì **dừng**. (`ucrm_restore_test`, `tenant_restore_test` còn sót do K19 dở dang là DB thử của K19: xóa bằng `dropdb` như K19 trước [SL].) Rồi:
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

---

## Phụ lục 1. Bảng giá trị điền tay

| Giá trị | Dùng ở | Điền |
|---|---|---|
| IP App01 (`APP01_IP`) | K3, K8 (pg_hba), G1 | |
| IP DB01 (`DB01_IP`) | K3, K7 (`listen_addresses`) | |
| Hostname App01 / DB01 | K2 | |
| Subnet quản trị (`ADMIN_NET`, dạng `10.x.x.0/24`) | K3, K6, K8 | |
| Zone firewalld (`FWZONE`) App01 / DB01 | K2, K3, K6 | |
| IP DNS | K2 | |
| IP NTP | K4 | |
| ISO: LABEL (`blkid`), hoặc tên repo BaseOS, AppStream (`OSREPO`) | K2, K3 | |
| Crypto policy (`DEFAULT` / `FUTURE`) | K2, K5 | |
| Disk DB01: SSD hay HDD | K7 (`random_page_cost`) | |
| fapolicyd (`active` / `inactive`) | K2 | |
| Snapshot DB01: tên, giờ | G5, Phần I | |
| Snapshot App01: tên, giờ | G5, Phần I | |
| Tên role DBA | K8 | |
| Mã bản mẫu | K17 | `u02_tpl_vietbank` |
| Tên ngành nghề | K17 | (LAB dùng "Ngân hàng") |
| Tên tenant thử | K17 | |
| Tên DB tenant `U02_…` | K17 bước 7, K19 | |
| Đầu mối IT VietBank (tên, số điện thoại) | cả ngày | |
| Người ký CSR, giờ hẹn trả chứng chỉ | K5, K16 | |
| Anh QuangBA (số điện thoại) | standby | |

## Phụ lục 2. Việc còn mở sau ngày cài
- **Diễn tập RHEL 9.8:** chưa làm ở LAB (thiếu ISO 9.8, #144). Nếu ngày 07/12 chạy trên 9.8 thì chính ngày 07/12 là lần chạy đầu: ghi đủ bảng `dnf`, thời gian từng khối, lỗi gặp vào CR để cập nhật runbook onsite.
- **DWH:** Phụ lục A của runbook onsite; chặn bởi #111 (bản build BE DWH sạch file Development, `.pdb`) và #112 (cấu hình DWH); rule 6 MongoDB (#98).
- **Tích hợp:** rule 3, 4, 7, 8, 9, 10, 14; CTI cổng 8585 (#113; chốt 8585 thì làm theo runbook cũ §5.2 qua điều chỉnh CR); email OWA/Exchange (#103); rule phía BaseBS cho `cn247.basebs.com` (net-warden, CR FortiGate riêng).
- **#127:** cấu hình uCRM cần anh QuangBA xác nhận (`ShardsNode:MaHoaMatKhau`, `ConfigPackage:SigningKey`, `AdminApi`, Consul `localhost:8500`, pool tenant, đổi mật khẩu role `ucrm`).
- **#152:** nơi lưu khóa DataProtection, có khóa cấu hình lưu vào DB không; lịch backup tự động thư mục khóa.
- **#108:** anh Phong xác nhận domain chính thức. **#150:** có lên PostgreSQL 17.12, Nginx 1.30.8 không (bản mới phải quét và diễn tập lại). **#81:** hardening (fapolicyd, CIS, FIPS). **#82:** nơi lưu biên bản quét.
- **Chưa diễn tập ở LAB** (ngày 07/12 là lần đầu): upload và tìm kiếm trên tenant; thử lại mật khẩu mặc định; restore thử (K19) và backup qua cron; Gói cấu hình (G1 mục 13); sao lưu khóa DataProtection (K15); fapolicyd; repo Satellite; gõ tay trên console; cấu hình Nginx 1.30.5 nguyên văn (`http2 on;`, `default.conf`).
- **Hỏi dev, anh QuangBA:** menu "Đổi mật khẩu" stub và icon đổi mật khẩu ẩn sát icon xóa (R6); script khởi tạo không gieo Ngành nghề (R8); form không ép thứ tự "Dựng database mẫu" rồi Lưu (R9); WRN EventBus `ucrm_create_tenant` không có subscriber; nhãn `LOCAL` trên crm-root khi chạy Production; 404 `thuong-hieu/theo-host`.
- **Redis remi** làm dự phòng D2: chưa quyết.
- Sau ngày cài: cập nhật CR (Kết quả thực tế), [[VietBank]], runbook onsite theo số đo thật.

## Lịch sử
- 2026-12-06: tạo cho ngày onsite 07/12 theo yêu cầu của Đăng ("làm cho mình cái tài liệu hướng dẫn triển khai… hướng dẫn thật chi tiết"). Nguồn: runbook onsite (K0–K20, §1–§3, §5, §6, §8), runbook cũ (§0 sizing, §1, §3, §4.3, §5.1, §5.3, 7.5e, 7.5f, 7.6c, §8 dòng 9, §9), CR LAB pha 2 (số đo A1–A14, Khối GOI), [[VietBank]], [[open-questions]], CR onsite (gate G1–G8). Thông tin bundle do agent chính xác minh tối 06/12. Phần C viết để gửi khách hàng. Chưa chạy lệnh nào trên máy VietBank. Vai doc-scribe.
- 2026-12-06 23:40: agent chính kiểm chéo lệnh hai chiều với runbook onsite và runbook cũ (các dòng không khớp nguyên văn đều là dòng thêm có chủ ý). Thêm vào K5 hai dòng `install`/`rm` đưa CSR ra qua `/tmp`, vào K16 khối nhận chứng chỉ qua `/tmp` và đổi DER sang PEM, cho trường hợp chỉ có console [chưa diễn tập]; đã đồng bộ sang runbook onsite. Xuất PDF (git bỏ qua): `90-Raw/vietbank-ucrm-uat-huong-dan-trien-khai.pdf` (toàn bộ), `90-Raw/vietbank-ucrm-uat-phieu-yeu-cau-it.pdf` (chỉ Phần C, để in hoặc gửi IT VietBank).
