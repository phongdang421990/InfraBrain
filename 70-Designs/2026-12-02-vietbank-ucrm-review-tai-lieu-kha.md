---
type: design
status: draft
updated: 2026-12-02
tags: [design, ucrm, ucrm-v5, vietbank, onprem, offline, review, handover, dwh, app-ops]
---
# VietBank uCRM on-prem: review tài liệu bàn giao của Kha (cài offline)

Phương án đi kèm: [[2026-12-02-vietbank-ucrm-phuong-an-onsite-offline]] · Khách hàng: [[VietBank]] · Cùng dòng sản phẩm: [[2026-11-24-danh-gia-trien-khai-ucrm-v5-HA]] (VTB)

- Ngày review: 2026-12-02 (UTC+7). Chỉ đọc qua connector Google Drive/Gmail: không SSH, không tải binary, không sửa file Drive.
- Nguồn đã đọc toàn văn:
  - Sheet `VietBank_CRM_v4_SelfService_Plan_3Weeks_AutoDates` (owner vuhq, sửa lúc 02/12 15:35): các sheet Outline, Đánh giá tiến độ, Hướng dẫn cập nhật.
  - Drive folder **TLBG-Khatld** (owner phongth, share ngày 18/11). Kha là Trần Lê Duy Kha (khatld), đã nghỉ. Đã liệt kê cây `Document/uCRMv4`, `Document/ucrmv4-mn`, `Document/PGSQL-DB/{ucrmv4-os8,ucrmv4-os9}`, `App-Deploy/uCRMv5/{vietbank-505,source_app,redis,pg-17.10-os9.8,nifi_setup_os9}`.
  - Tài liệu: `TÀI LIỆU CÀI ĐẶT UCRM V4 - STAND ALONE.docx` (rev 1.0, 03/04/2026), `TÀI LIỆU CÀI ĐẶT UCRM V4 MN - HA.docx` (1.0, 03/07), `TÀI LIỆU CÀI ĐẶT UCRM V5 - HA.docx` (1.0, 05/10, bản trong `App-Deploy/uCRMv5`), `TÀI LIỆU CÀI ĐẶT DB POSTGRESQL 17.10 HA OS9.8.docx` (1.2, 18/08).
  - Ghi chú: `AI-CRM.txt`, `note-app.txt` (ucrmv4-mn), `note-pad.txt` (pg-17.10-os9.8), `nfs.txt`, `appsettings.json` (source_app), `SystemInforCustomer.xlsx`, `NỘI BỘ - TÀI LIỆU HƯỚNG DẪN TẠO TENANT UCRM V4.docx` (phần text; ảnh chụp không đọc được).
  - Transcript ghi hình "Training đào tạo build app + Deploy App", 18/11/2026 (anh Phong, Quang bên DevOps, Đăng, anh Khôi).
  - Email: "VIETBANK - Triển khai dự án nâng cấp UCRM v5" (13–27/11), "Vietbank - Fix lỗi bảo mật ucrm v5 lần 1" (16–18/11), "V/v thực hiện bảng build UCRM v5 - DWH…" (20/11), "V/V NÂNG CẤP PHẦN MỀM TỔNG ĐÀI CSKH ĐA KÊNH" (19/11–01/12, có phía VietBank), "Cập nhật tiến độ tiếp nhận…" (22/11), "V/v triển khai dự án On-Prem - nâng cấp UCRM V5" (02/12).
- Bổ sung ngày 02/12 (DWH):
  - Ảnh chat Webex "VietBank UPDATE UCRM V5 - LCM + UCCX CheckVIP" ngày 02/12, do Đăng gửi.
  - Email: "IMPORTANT ! … replicate dữ liệu CRM Production Vietinbank" (17/11) và "VTB-UCRM PRO V5 - Kiểm tra performance sau khi kéo toàn bộ dữ liệu từ UCRM v4" (20/11, 23/11). Đọc lại "V/v thực hiện bảng build UCRM v5 - DWH…" (20/11, 9 thư) và email anh Phong 02/12.
  - Sheet `[UCRM V4] Template khảo sát thông tin hiện trạng CRM-VIETBANK` (owner quangnm, sửa lần cuối 16/11).
  - Tìm Drive theo từ khóa "DWH".
- **Chưa đọc** (chỉ biết tên file): `TÀI LIỆU CÀI ĐẶT UCRM V4 - HA`, bộ PG 17.9 SA/HA, `pgBackRest_2.59.1_*`, `TÀI LIỆU VẬN HÀNH APPLICATION UCRM4`, `TÀI LIỆU VẬN HÀNH POSTGRESQL DB`, `HƯỚNG DẪN ĐỔI PASSWORD POSTGRESQL DB … ENCRYPT`, `HƯỚNG DẪN BUILD CODE CRMv4`, các note txt của redis/consul/kafka/elastic và nội dung các file zip (BE/FE/DB/NiFi). Mọi nhận định về các file này chỉ dựa theo tên.
- Ký hiệu: **[TL]** tài liệu/email ghi · **[SL]** suy luận · **[KTC]** kiến thức chung, cần xác minh · **[CH]** câu hỏi mở (số thứ tự trong [[open-questions]]).
- **Secret:** xem §6. Vault không chép bất kỳ giá trị nào.
- **Prompt injection:** không thấy chỉ dẫn nào nhắm vào AI/agent trong các tài liệu đã đọc.

## 0. Kết luận

**Bộ tài liệu chưa đủ để đi onsite cài offline.** Đọc bộ của Kha thì hiểu được kiến trúc, và phần lớn gói cài cho EL9 đã có sẵn (PostgreSQL/Patroni, Redis, Nginx, keepalived, .NET runtime, NiFi/Java). Tuy vậy, chưa thể cài trọn từ đầu đến cuối mà không cần Internet hay người hỗ trợ. Có 6 lý do:

| # | Mức | Phát hiện | Nguồn |
|---|---|---|---|
| 1 | Cao | **Rất dễ dùng nhầm bộ tài liệu.** Sheet gọi dự án là "UPGRADE UCRM V4". Thực tế, bản build gửi VietBank quét là **si_ai_ucrm 5.x** (BE 5.0.5 rồi 5.1.0, FE 5.1.0). Kiến trúc của bản này chỉ gồm Nginx, .NET 8, Redis và PostgreSQL. Tài liệu đúng cho VietBank là **"UCRM V5 - HA"** kèm tài liệu PG 17.10 HA. Bộ "UCRM V4 - STAND ALONE/HA" là bản microservice cũ (11 service BE, Kafka/ZooKeeper/Consul/Fabio/Elasticsearch), **không dùng** cho VietBank. | [TL] bảng quét trong email 16/11; link build email 20/11; training 18/11; folder `App-Deploy/uCRMv5/vietbank-505` |
| 2 | Cao | **Drive không có phần deploy DB và app.** Script init/update DB theo version và việc build FE theo domain đều nằm trên GitLab (pipeline nhập env tenant, env root và version). Gói trong folder Kha là **v5.0.5** (06/11), cũ hơn bản 5.1.0 đã gửi quét. Email 02/12 còn báo bản build BaseBS hiện tại đã mới hơn bản gửi quét. | [TL] training 18/11; email 20/11, 02/12 |
| 3 | Cao | **Bộ cài offline chưa khép kín.** Nhiều bước vẫn cần Internet: `dnf install nginx/keepalived/nfs-utils/wget unzip`, `yum install haproxy`, `dnf install python3-pip python3-devel binutils`, `wget` NiFi và jar. Không có manifest hay sha256. Version ghi trong tài liệu lệch với file đang có (§3). Runtime trong folder **chưa phải bản đã vá** theo kết quả quét: ASP.NET Core 8.0.31 (cần 8.0.34), pgjdbc 42.7.4 (cần 42.7.12), mssql-jdbc 12.10.0 (cần 12.10.2)… Ngoài ra, .NET 8 đã hết hỗ trợ từ 10/11/2026 [KTC] (R-041). | [TL] tài liệu V5-HA, PG 17.10; note task fix bảo mật trong sheet |
| 4 | Cao | **Chưa có thông tin môi trường VietBank:** OS và phiên bản, danh sách VM/IP, mô hình standalone hay HA, domain, chứng chỉ, ma trận firewall. Sheet ghi task "Cung cấp tài liệu kiến trúc hệ thống, tài liệu sizing, rule firewall UAT" của khatld là Done (29/10), nhưng **không tìm thấy** tài liệu này trong TLBG-Khatld hay trong mailbox. | [TL] sheet Outline; tìm Drive/Gmail ngày 02/12 |
| 5 | Cao | **Mảng chuyển dữ liệu V2 sang bản mới còn trống.** Trong 68 lỗ hổng đợt quét 1 có 27 lỗ hổng nằm ở jar Bouncy Castle, Jackson, logback và driver JDBC, nhiều khả năng thuộc gói NiFi [SL]. Folder chưa có bản vá, cũng **không có NiFi flow V2→V4**. Email 22/11 và 02/12 nói có thể thay NiFi bằng DWH, nhưng DWH chưa có bản build cho SI. Cập nhật chiều 02/12: anh Phong chọn DWH để kéo dữ liệu, cài chung server UCRM. Tuy vậy, BE của DWH chưa có code trên GitLab, DWH chưa từng gửi VietBank quét, và tab mapping dữ liệu trong sheet khảo sát còn trống (§2.1). | [TL] email 16/11, 20/11, 22/11, 02/12; training 18/11; chat Webex 02/12 |
| 6 | Cao | **Có secret plaintext** trong tài liệu, trong config mẫu và trong file `SystemInforCustomer.xlsx`. Tất cả đang chia sẻ cho cả domain có link. Nếu bê nguyên config mẫu sang ngân hàng, khóa ký token, admin token và DB_ENCRYPTION_KEY sẽ giống hệt lab. | §6 |

Kết luận: phải **tự đóng gói và diễn tập offline trên lab** trước khi đi. Phương án chi tiết ở [[2026-12-02-vietbank-ucrm-phuong-an-onsite-offline]].

## 1. Bản đồ folder TLBG-Khatld (phần liên quan uCRM)

| Đường dẫn | Nội dung | Dùng cho VietBank? |
|---|---|---|
| `App-Deploy/uCRMv5/TÀI LIỆU CÀI ĐẶT UCRM V5 - HA.docx` | Redis sentinel, NFS, FE, BE, Nginx proxy, keepalived, NiFi | **Có. Đây là tài liệu chính**, nhưng phải sửa (§4) |
| `App-Deploy/uCRMv5/vietbank-505/` | `si_ai_ucrm_be-v5.0.5.zip` (53 MB), `si_ai_ucrm_fe-1822c0e9.zip` (23 MB), `basebs-db-ai-unify-crm-v5.0.5.zip` (67 KB) | Chỉ để tham khảo. Đã cũ, vì bản gửi quét ngày 20/11 là 5.1.0 |
| `App-Deploy/uCRMv5/source_app/` | `aspnetcore-runtime-8.0.31`, `nginx-1.30.5 el9`, `keepalived-2.2.8 el9`, `ucrm-be.service`, `appsettings.json` (có secret), `nfs.txt`, một file `dotnet` lẻ | Có, nhưng runtime phải nâng lên 8.0.34 |
| `App-Deploy/uCRMv5/redis/` | `redis-7.2.16 el9 (remi)`, `redis-7.4.10.zip`, note sentinel | Có. Phải chốt 1 version đã qua quét |
| `App-Deploy/uCRMv5/pg-17.10-os9.8/` | PG 17.10 (rhel9.8), patroni 4.0.5, etcd 3.5.18, haproxy 2.8.9, pgbouncer 1.24, keepalived, 6 gói python3-*, perl-IO-Tty, perl-IPC-Run, `note-pad.txt` | Có. Còn **thiếu pg-extensions cho 17.10** và các dependency lấy từ repo OS [SL] |
| `App-Deploy/uCRMv5/nifi_setup_os9/` | `nifi-2.6.0-bin.zip` (749 MB), java-21-openjdk 21.0.11 el9, tzdata-java, jar JDBC/Mongo/Informix | Chỉ dùng nếu còn giữ NiFi. Phải thay bằng jar đã vá |
| `Document/PGSQL-DB/ucrmv4-os9/TÀI LIỆU CÀI ĐẶT DB POSTGRESQL 17.10 HA OS9.8` | Tài liệu PG HA (trong App-Deploy có bản copy) | **Có** |
| `Document/PGSQL-DB/pgBackRest_2.59.1_*` | Hướng dẫn pgBackRest cho HA và standalone, repo đặt remote | Có, nhưng chưa đọc. Bộ cài **không có RPM pgBackRest** |
| `Document/uCRMv4/*`, `Document/ucrmv4-mn/*`, `ucrmv4-os8/*` | Bộ V4 microservice, bộ V4 "MN" (monolith có Elasticsearch) và gói EL8 | Không dùng. Riêng tài liệu tạo tenant và tài liệu vận hành cần đối chiếu lại với 5.x |
| `SystemInforCustomer.xlsx`, `Document/VPN-BVB/authenticator-import-OTP.txt` | **Credential plaintext và OTP seed** | Không dùng. Cần xử lý bảo mật (§6) |

## 2. Đánh giá theo thành phần

Mức: ✅ đủ dùng · ⚠️ có nhưng phải sửa hoặc bổ sung · ❌ thiếu.

| Thành phần | Hướng dẫn | Gói offline có sẵn | Thiếu hoặc sai chính | Mức |
|---|---|---|---|---|
| OS baseline (repo nội bộ, hosts, NTP, timezone, user, phân vùng `/u01`, ulimit, firewall) | Chỉ có bước tắt SELinux và add host | — | Thiếu hẳn: chưa có cấu hình local repo, NTP/DNS nội bộ hay user chạy service. Tài liệu tắt SELinux toàn bộ, trong khi ngân hàng có thể không cho phép | ❌ |
| Nginx (FE và reverse proxy TLS) | V5-HA §4, §6 | nginx 1.30.5 el9 | Cài bằng `dnf install nginx` (online). Placeholder CORS/CSP sai cú pháp (`https://https://trust-domain-name`). Có `server_name *;`, nhiều khả năng `nginx -t` sẽ báo lỗi [KTC]. Upstream trộn IP lab với cổng không đồng nhất (8002/447, 8001/446, 8000/8888). Nếu SELinux enforcing, cổng 8001/8002 không thuộc `http_port_t` nên nginx không bind được [KTC] | ⚠️ |
| .NET runtime và BE (`Host.dll`, systemd) | V5-HA §5, `ucrm-be.service` | aspnetcore-runtime 8.0.31 | Tài liệu dùng `dotnet-sdk-8.0.419` nhưng folder không có file này. Bản vá yêu cầu **8.0.34**. Ba đường dẫn khác nhau: `/u01/ucrm-be`, `/app/aiucrm/ucrm-be`, `/u01/ucrm/be-ucrm`. Unit trong docx mất dấu `#` ở các dòng comment; copy nguyên văn thì systemd bỏ qua các dòng đó và mất Restart, KillSignal, LimitNOFILE [KTC]. Service chạy `User=root`, secret nằm ngay trong unit. Cổng lệch nhau: unit 8888, `MonolithHttp` 9000 trong appsettings, upstream 8000. Cài từ tarball nên không kéo dependency: EL9 minimal thiếu `libicu` thì BE dừng ngay [KTC]. .NET 8 đã hết hỗ trợ từ 10/11/2026 [KTC] | ⚠️ |
| FE (crm-root, crm-app) | V5-HA §4; training | FE 5.0.5 (đã cũ) | FE phải **build riêng theo domain** từng khách hàng qua GitLab pipeline với 2 file env. Cần env UAT/PROD của VietBank và phải build xong trước khi đi | ⚠️ |
| Redis (1 master, 2 replica, sentinel) | V5-HA §2 | redis 7.2.16 el9, 7.4.10 (zip) | Tài liệu cài `redis-7.0.7…el8`, sai cả OS lẫn version. Đợt quét 1 có 2 lỗ hổng Redis. Cấu hình để `protected-mode no` và mật khẩu mặc định. Trên EL9, file config có thể nằm ở `/etc/redis/redis.conf` và `/etc/redis/sentinel.conf` [KTC]. Không có bước thử failover | ⚠️ |
| PostgreSQL 17.10 HA (etcd, Patroni, PgBouncer, HAProxy, keepalived) | PG 17.10 HA OS9.8 (rev 1.2) | Đủ RPM chính | Còn các bước online (`python3-pip/devel binutils`, `yum install haproxy`, `dnf install keepalived`). Không có thư mục **pg-extensions cho 17.10**. Thiếu dependency của Patroni/pgBackRest (nằm ở PGDG/EPEL) [KTC]. WAL archive ra local, chưa có backup/restore. Chi tiết ở §4.2 | ⚠️ |
| Khởi tạo DB (root và tenant), update theo version | AI-CRM.txt, note-pad.txt; training (GitLab) | `basebs-db-ai-unify-crm-v5.0.5.zip` (đã cũ) | Phải lấy script **đúng tag** của bản sẽ deploy từ GitLab (repo có README). Tên role/DB không thống nhất giữa các ghi chú: `ucrm`, `ucrmuser`, `admindb`. Tài liệu tạo tenant hiện có là của V4 (03/04), chủ yếu là ảnh chụp: đăng nhập root bằng tài khoản mặc định, khai "Sharding Database" (IP/port/user/password), tạo tenant thì sinh DB `U02_xxxxxx`. Chưa rõ 5.x còn giữ cơ chế này không [CH #83]. Tài khoản root mặc định phải đổi mật khẩu ngay sau khi khởi tạo | ❌ |
| NFS (media dùng chung cho 2 App) | V5-HA §3, nfs.txt | Không có `nfs-utils` (phải lấy từ repo OS) | Cài online. Quyền 666 (trên thư mục) hoặc 777, export subnet lab. Không có `_netdev`. NFS server là SPOF | ⚠️ |
| Keepalived VIP App | V5-HA §7 | keepalived 2.2.8 el9 | Node 1 ghi `track_script { chk_ redis }` (thừa dấu cách), node 2 khai `vrrp_script chk_ redis`, nên tracking không chạy [SL]. Script đặt tên `chk_redis` nhưng lại kiểm tra nginx. `auth_pass` để mặc định. `service iptables save` không có sẵn trên EL9 [KTC]. Tên card `ens160` phải đổi theo VM | ⚠️ |
| NiFi (replicate V2 sang bản mới; có thể bị DWH thay, #86) | V5-HA §8 | NiFi 2.6.0, Java 21, jar | Các jar thuộc diện quét chưa được vá. **Không có flow V2→V4**. Lệnh `dnf install wget unzip tzdata-java` cần online. Cert tự ký, mật khẩu keystore/admin để mặc định | ❌ |
| DWH (kéo dữ liệu từ CRM cũ; anh Phong chọn ngày 02/12) | — (không có tài liệu nào trên Drive) | — | FE build được nhưng **BE chưa có code trên GitLab** (QuangBA, chat 02/12). Chưa gửi VietBank quét (bộ gửi ngày 20/11 chỉ có uCRM). Sizing lớn; anh Phong muốn cài chung server UCRM, khác cổng, dùng chung DB. Chưa có mapping dữ liệu. Chi tiết ở §2.1 | ❌ |
| Self-service Nginx (UCCX HTTP → HTTPS CRM → Core) | — | — | Mới có proposal gửi ngày 23/11. Chưa có cấu hình hay runbook | ❌ |
| Backup (pgBackRest) | 2 tài liệu pgBackRest 2.59.1 (chưa đọc) | Không có RPM | Thiếu gói, chưa gắn vào mô hình VietBank. `archive_command` hiện chỉ chép ra local và không có bước dọn | ⚠️ |
| Elasticsearch, Kibana, Kafka, ZooKeeper, Consul, Fabio | Bộ V4 | Có (EL8/EL9) | Bản 5.x **không cần** các thành phần này [TL training]. Tuy nhiên `appsettings` vẫn còn khối `Consul` (HealthCheck=false), nên cần DevOps xác nhận để khỏi cài thừa [CH #85] | n/a |
| Verify, nghiệm thu, rollback | Training: rollback bằng cách đổi tên thư mục và giữ appsettings | — | Chưa có smoke test, health endpoint hay checklist nghiệm thu. Không có rollback DB (migration không có script hạ) | ❌ |

### 2.1 DWH và sheet khảo sát (bổ sung 02/12)

**DWH là gì.** Theo email anh Phong 02/12, DWH là công cụ **kéo dữ liệu** từ CRM cũ sang UCRM mới. Ở VTB, DWH đã kéo dữ liệu từ UCRM v4 sang v4.1 (tức v5): ghi thẳng vào DB PG của bản mới qua cổng 5432, bằng user có quyền ghi (email 17/11). Anh Phong xem bộ DWH Đăng tìm thấy, cho là giống DWH production của VTB và dùng được (chat 02/12).

**Trạng thái với VietBank:**
- Anh Phong muốn cài DWH trên server UCRM (khác cổng), dùng chung DB với CRM. Theo anh, phần DB dùng chung "50G là dư" và việc kéo không tốn disk, vì không xin được tài nguyên riêng (email 02/12; chat 02/12).
- QuangBA: FE build được, **BE chưa có code** (chat 02/12, 15:52). Chưa tự kiểm trên GitLab được, vì agent không có quyền truy cập.
- Thread "bảng build UCRM v5 - DWH" ngày 20/11 có chữ DWH ở tiêu đề, nhưng chỉ gom và gửi quét BE 5.1.0 và FE 5.1.0 của uCRM. **Không có bản build DWH nào** được gửi.
- Không có hướng dẫn cài DWH trên Drive (tìm theo từ khóa), cũng không có trong TLBG-Khatld.
- Lưu ý: dữ liệu kéo về vẫn nằm trong bảng của CRM. Vì vậy "50 GB" chưa phải là sizing DB; DB sẽ tăng theo lượng dữ liệu cũ [SL]. Ở VTB, sau khi kéo dữ liệu, một số màn hình quá 30 giây do PG để cấu hình mặc định, RAM nhỏ và cách phân trang của app (email 20/11, 23/11).

**Sheet khảo sát "[UCRM V4] Template khảo sát thông tin hiện trạng CRM-VIETBANK"** (QuangNM gửi vào chat 02/12):
- Đây là khảo sát **cấu hình chức năng CRM**: người dùng, vai trò, phân quyền, nhóm, chia sẻ, droplist, đối tượng và trường (khoảng 175 dòng), SLA, email mẫu, consolidated view, mapping user Finesse, Calabrio và IC, đồng bộ Interaction.
- **Không có thông tin hạ tầng** (VM, OS, IP, firewall), nên #80 và #81 vẫn mở.
- Tab "Thông tin cần Replicate V3-V4" (mapping trường cũ sang mới) **còn trống**. Tab này cần cho DWH.
- Có các endpoint tích hợp cần đưa vào ma trận port và firewall (#103):
  - Kênh email dùng **OWA/Exchange** nội bộ VietBank. Điều này khác appsettings mẫu đang dùng Google Pub/Sub (#86).
  - API tra cứu khách hàng tại `ucrm-ibox:8080`, dùng HTTP và Basic auth.
  - Tích hợp Finesse.
- User ID có dạng ObjectId 24 ký tự hex, nên CRM cũ nhiều khả năng dùng MongoDB [SL].
- Sheet có **dữ liệu cá nhân** của nhân viên VietBank: họ tên, email, user ID, extension. Vault không chép các dữ liệu này. Nếu đưa sheet vào AI để dựng cấu hình trên LAB (ý của Vũ) thì phải ẩn trước (#104).
- Vũ đề xuất dựng cấu hình trên LAB rồi import sang VietBank. Ở VTB, import cấu hình lỗi khi UAT và PROD khác version (email 17/11), nên LAB phải chạy đúng bản build sẽ deploy.

## 3. Bảng lệch version: tài liệu, file đang có, yêu cầu sau quét

| Thành phần | Tài liệu ghi | File trong folder | Theo đợt quét VietBank / plan / ghi chú |
|---|---|---|---|
| ASP.NET Core runtime | dotnet-sdk-8.0.419 | aspnetcore-runtime 8.0.31 (App-Deploy), 8.0.25 (os8/os9) | **8.0.34** (note fix bảo mật ngày 16/11 trong sheet). .NET 8 đã hết hỗ trợ từ 10/11/2026 [KTC] (R-041) |
| BE / FE | — | 5.0.5 / 5.0.5 (vietbank-505) | **5.1.0 / 5.1.0** gửi quét ngày 20/11. Bản mới nhất của BaseBS hiện cao hơn (02/12) [CH #82] |
| Script DB | `pgsucrm_root_blank_V006.sql` (AI-CRM.txt) | basebs-db-ai-unify-crm-v5.0.5 | Tag phải khớp với bản BE/FE sẽ deploy [CH #83] |
| Redis | 7.0.7 el8 | 7.2.16 el9 (gói modular của remi), 7.4.10 zip | Bản đã qua quét (đợt 1 có 2 lỗi) [CH #85] |
| Nginx | `dnf install nginx` | 1.30.5 el9 (App-Deploy), 1.28.2 el9 (os9) | Chưa rõ, có thể là 1.30.5 [CH #85] |
| PostgreSQL | 17.10 | 17.10-2PGDG rhel9.8 | Khớp, với điều kiện OS của VietBank là 9.8 hoặc tương thích [CH #81]. PG ra minor theo quý nên có thể đã có 17.11 [KTC] |
| etcd / Patroni | 3.5.18 / 4.0.5 | Như tài liệu | etcd 3.5.18 là bản patch cũ [KTC]. Chốt theo biên bản quét |
| PgBouncer | 1.24.0 | 1.24.0-42PGDG | Nên dùng từ **1.24.1** trở lên (CVE-2025-2291) [KTC] |
| HAProxy | `yum install haproxy` | haproxy-2.8.9-0.el9, chưa rõ nguồn (AppStream EL9 chỉ có 2.4 [KTC]) | Kiểm chữ ký và nguồn gói. 2.8.9 là bản patch cũ [KTC] |
| pgBackRest | 2.59.1 (tài liệu riêng) | Không có RPM | Phải thêm vào bộ cài (cần libssh2 từ EPEL [KTC]) |
| Java (NiFi) | 21.0.11 el9 | 21.0.11 el9 | — |
| NiFi và jar | 2.6.0; pgjdbc 42.7.4; mssql-jdbc 12.10.0 | Như tài liệu | bcprov/bcpkix > 1.82, jackson > 2.20.0, logback > 1.5.18. Plan ghi: Bouncy Castle 1.85, Jackson 2.21.7, logback 1.5.19, **pgjdbc 42.7.12, mssql-jdbc 12.10.2** |
| Elasticsearch (bộ V4) | 8.17.8 | 8.17.4 | Không dùng cho 5.x |

## 4. Lỗi cụ thể cần sửa trước khi dùng tài liệu

### 4.1 UCRM V5 - HA (phần app; app-ops đã kiểm chéo)
1. **Unit systemd mất comment.** Trong docx, các dòng comment của `ucrm-be.service` bị mất dấu `#` ("Restart policy", "Graceful shutdown cho .NET"…) và dính vào lệnh phía sau, vd `Restart policyRestart=always`. systemd coi đó là key lạ và bỏ qua. Unit vẫn chạy, nhưng mất Restart=always, KillSignal, LimitNOFILE và SyslogIdentifier [KTC]. Sửa: dùng file `ucrm-be.service` trong `source_app` hoặc viết lại unit, sau đó chạy `systemd-analyze verify`.
2. **Thống nhất đường dẫn và cổng.** Chỉ dùng **một** cây thư mục, vd `/u01/ucrm/{be,fe-root,fe-tenant}`, runtime đặt ở `/usr/share/dotnet`. Chỉ dùng **một** bộ cổng: FE root 8001, FE tenant 8002, BE 8888. Hỏi DevOps `MonolithHttp:Host` (cổng 9000) dùng để làm gì [CH #85].
3. **.NET cài bằng tarball nên không kéo dependency.** EL9 minimal thiếu `libicu` thì BE dừng ngay [KTC]. Đặt `DOTNET_ROOT`, ExecStart dùng đường dẫn tuyệt đối. Nếu VietBank bật fapolicyd hoặc SELinux enforcing: thêm trust trong fapolicyd và gắn nhãn `bin_t` cho thư mục dotnet [KTC].
4. **Secret.** Đưa secret ra khỏi unit và docx, dùng `EnvironmentFile=` (quyền 600) hoặc drop-in, sinh giá trị mới cho VietBank (§6). Nếu vẫn để trong `Environment=` thì phải viết `%` thành `%%` [KTC].
5. **User chạy service.** Không chạy BE bằng root. Tạo user `ucrm` và phân quyền thư mục log, thư mục NFS cho user này.
6. **Nginx.**
   - Thay placeholder CORS/CSP bằng domain thật, sửa chỗ `https://https://`.
   - Bỏ `server_name *`, chạy `nginx -t` để kiểm cú pháp.
   - Quyết định giữ hay bỏ `/ucrm-be_root`; tắt swagger ở production.
   - Nếu SELinux enforcing: thêm cổng 8001/8002 vào `http_port_t`, gắn nhãn `httpd_sys_content_t` cho thư mục FE [KTC].
7. **Upstream.** Mọi node dùng cùng cổng; thêm `max_fails` và `fail_timeout`. Nginx đang chia round-robin cho 2 BE. Nếu BE giữ state trong bộ nhớ (SignalR, DataProtection key ring) thì cần sticky session, hoặc dùng key ring/backplane chung [CH #97].
8. **Keepalived.**
   - Đổi `chk_ redis` thành `chk_nginx`, thêm `enable_script_security`.
   - Đổi `auth_pass` (keepalived chỉ dùng 8 ký tự đầu).
   - Dùng rich rule firewalld cho VRRP (proto 112) và AH (proto 51); bỏ `service iptables save`.
   - Nginx bind thẳng vào IP VIP thì cần `net.ipv4.ip_nonlocal_bind=1`.
   - Mạng chặn multicast thì dùng `unicast_peer` [KTC].
9. **NFS.**
   - Thư mục quyền 0770. UID/GID cố định và giống nhau trên 2 App và NFS server (hoặc dùng `all_squash,anonuid,anongid`).
   - Export đúng subnet App; mount `vers=4.2` kèm `_netdev`.
   - BE cần drop-in `RequiresMountsFor=` để không start khi NFS chưa mount. Thiếu nó, file sẽ ghi xuống disk local và dữ liệu 2 node lệch nhau [SL].
   - NFS server là SPOF.
10. **Redis.**
    - Dùng gói el9 đúng version. Gói của remi là gói modular, xem [[2026-12-02-vietbank-ucrm-phuong-an-onsite-offline]] §4.2.
    - Bật `protected-mode yes`, `bind` vào IP nội bộ, đặt mật khẩu mới. Kiểm tra đường dẫn config trên EL9.
    - `sentinel.conf` phải thuộc user redis, vì Sentinel tự ghi lại file này.
    - Thử `SENTINEL failover` cả lúc BE đang chạy.

### 4.2 PostgreSQL 17.10 HA OS9.8 (db-keeper đã kiểm chéo)
1. **Bước cài còn cần Internet:** `dnf install python3-pip python3-devel binutils`, `yum install -y haproxy`, `dnf install keepalived`. Cài Patroni bằng RPM thì không cần pip. `perl-IPC-Run`, `perl-IO-Tty`, `python3-devel` là dấu vết của gói devel/pip, PROD không cần [KTC]. Chuyển tất cả sang local repo.
2. **etcd chỉ khai local.** `etcd3: host: ${NODE_IP}:2379` chỉ trỏ etcd trên chính node. Patroni mặc định tự tìm các member còn lại qua endpoint này, nên rủi ro thật chỉ có 2 trường hợp: Patroni khởi động đúng lúc etcd local đang chết, hoặc etcd advertise bằng localhost. Sửa: khai `hosts:` đủ 3 node và advertise bằng IP thật [KTC].
3. **pg_hba.**
   - Dòng `host replication replicator <ip>/32 trust` chắc chắn bị scan bắt. Đổi sang `scram-sha-256`.
   - Patroni tự sinh pg_hba từ `postgresql.pg_hba`, sửa tay trên file sẽ bị ghi đè.
   - PG chỉ cần nhận kết nối từ PgBouncer (127.0.0.1 hoặc IP node), các node DB và jump host của DBA. App không vào 5432 mà đi qua 5000/5001, lọc bằng firewalld.
   - Verify: `pg_hba_file_rules` không còn dòng `trust`, cột `error` rỗng.
4. **Mật khẩu.** Superuser, replicator và rewind phải có mật khẩu **trước lần bootstrap đầu tiên** (để trong EnvironmentFile hoặc `patroni.yml` quyền 600); tài liệu chưa có bước này. `pgpass: /u01/.pgpass0` là file Patroni tự tạo, không phải lỗi. `userlist.txt` của PgBouncer cần SCRAM secret lấy từ `pg_authid`, hoặc dùng `auth_query` với user riêng.
5. **`archive_command cp -f %p /u01/archived/%f` nguy hiểm hơn chuyện đầy disk dần:**
   - Archive lỗi thì `pg_wal` phình ra và primary dừng.
   - `cp -f` ghi đè file và không fsync.
   - Sau failover, mỗi node archive vào disk riêng nên chuỗi WAL bị đứt, không PITR được.
   - Sửa: dùng `pgbackrest archive-push` vào repo đặt **ngoài** 3 node, cấu hình ngay từ lúc bootstrap; đặt `max_slot_wal_keep_size`; cảnh báo dung lượng `pg_wal` (R-042).
6. **Chế độ đồng bộ.**
   - Bỏ `synchronous_standby_names` khai tay, Patroni tự quản lý tham số này.
   - Cụm 3 node mà đặt `synchronous_node_count: 2` thì commit nào cũng phải chờ replica chậm nhất. Đề xuất `node_count: 1` hoặc `synchronous_mode: quorum` (Patroni 4.0+), và chốt `synchronous_mode_strict` theo RPO [KTC][CH #99].
   - Sau bootstrap, tham số DCS chỉ đổi được bằng `patronictl edit-config`.
7. **Số kết nối.**
   - HAProxy đang để `maxconn 100` (global và mỗi server), đây là giá trị demo. Npgsql mặc định `Max Pool Size=100` cho mỗi pool trong mỗi process, nên 2 App đã cần 200 kết nối [KTC].
   - Tính lại theo thứ tự: HAProxy `maxconn` ≥ tổng pool của App; PgBouncer `max_client_conn` ≥ con số đó; PG `max_connections` ≥ tổng `default_pool_size` cộng dự phòng.
   - HAProxy chỉ health check Patroni 8008, không kiểm PgBouncer. PgBouncer cần `Restart=always` và giám sát riêng cổng 6432.
8. **Tham số lỗi thời hoặc vô tác dụng.**
   - `wal_keep_segments` đã bỏ từ PG 13; Patroni tự đổi sang `wal_keep_size` [KTC].
   - `shared_preload_libraries` đang bị comment, nên các tham số `pg_stat_statements.*` và `pg_store_plans.*` không có tác dụng.
   - Đây là tham số DCS, áp cho cả 3 node. Muốn bật thì cài extension trên cả 3 node trước, rồi restart lần lượt.
9. **Thiếu extension cho 17.10.** Tài liệu chạy `dnf install /root/pg-extensions/*.rpm`, nhưng không có thư mục pg-extensions cho bản 17.10. Lấy danh sách extension bằng `grep -i "create extension"` trong script DB đúng tag. Tên "ai-unify-crm" gợi ý có thể dùng pgvector [SL] [CH #83].
10. **etcd và Patroni REST không có xác thực.** Cổng 2379/2380 và 8008 mở trần, ai vào được là sửa được DCS hoặc ép switchover. Chỉ mở trong subnet DB và bật `restapi.authentication`. Cân nhắc thêm [KTC]:
    - Watchdog (softdog).
    - `/u01` đặt trên data disk riêng (bài học VTB v4 để data trên `/`, xem [[_VTB-CRMv4-DB]]).
    - Bật `haproxy_connect_any` nếu SELinux enforcing.
11. **Lặt vặt.** Tài liệu dùng lẫn `firewall-cmd` với `iptables` + `service iptables save`. Phần "Mô hình" chỉ có ảnh, phần "Output" để trống.

### 4.3 Khởi tạo DB (AI-CRM.txt, note-pad.txt)
- Ghi chú có lệnh `DROP DATABASE ucrm;`. Khi chạy onsite phải bỏ lệnh này, hoặc kiểm tra thật kỹ trước khi chạy.
- **Chạy init thẳng trên Leader** (`sudo -u postgres psql` qua socket hoặc cổng 5432), không đi qua VIP:5000/PgBouncer, vì [KTC]:
  - PgBouncer không chuyển `PGOPTIONS` (`-c role=`, `-c lock_timeout=`) xuống PG.
  - Script dạng pg_dump có `set_config('search_path','',false)`, sẽ làm bẩn server connection dùng chung.
  - `CREATE DATABASE` và `CONCURRENTLY` không chạy được trong transaction.
  - Timeout của HAProxy/PgBouncer có thể cắt ngang script dài.
- Thứ tự chạy:
  1. Tạo role.
  2. `CREATE DATABASE … OWNER`.
  3. Tạo extension (bằng superuser).
  4. Chạy script với `PGOPTIONS='-c role=<owner>'`, `--single-transaction`, `ON_ERROR_STOP=1`.
  5. Đặt `search_path`.
  6. `RECONNECT` PgBouncer trên cả 3 node.
- Tên role/DB không thống nhất giữa các ghi chú: role `ucrm`, `ucrmuser`, `admindb`; DB `ucrm`, `ucrmdb`, `ai-ucrm-5-0-1`. Chốt theo README của DB project trên GitLab.
- `search_path` với PgBouncer transaction pooling:
  - `ALTER ROLE … SET search_path TO setting_root, public` vẫn có tác dụng, vì server connection đăng nhập đúng role. Nhưng thay đổi chỉ áp cho connection mới.
  - Nếu root và tenant nằm ở DB khác nhau thì dùng `ALTER ROLE … IN DATABASE`.
  - **Rủi ro nặng nhất:** nếu BE đổi tenant bằng `SET search_path` ở mức session, giá trị đó dính sang client khác dùng chung connection, có thể lẫn dữ liệu giữa các tenant. PG 17 không báo search_path qua ParameterStatus nên PgBouncer không theo dõi được [KTC][CH #97].
- Npgsql đi qua PgBouncer transaction [KTC][CH #97]:
  - Kiểm `max_prepared_statements` bằng `SHOW CONFIG`. Nếu bằng 0 thì đặt `Max Auto Prepare=0` phía Npgsql.
  - Đặt `No Reset On Close=true`.
  - Hỏi DevOps BE có dùng advisory lock mức session, LISTEN/NOTIFY, temp table hay `PREPARE` dạng SQL không.

## 5. Những gì dùng được ngay
- Khung tài liệu PG 17.10 HA và bộ RPM EL9.8 (etcd, Patroni, PgBouncer, HAProxy, keepalived).
- Nginx 1.30.5 el9, Redis 7.2.16 el9, keepalived 2.2.8 el9, Java 21 el9, NiFi 2.6.0.
- `appsettings.json` mẫu cho thấy app cần: Redis (qua sentinel), Postgres, `ServiceKey` (token, DB_ENCRYPTION_KEY), `Global.CORS`, `FileManagement.StoragePath` (NFS), `AdminApi`, `Swagger`, `Consul` (đã tắt health check). File còn có cấu hình Google Pub/Sub (`PubSubAudience`, `PubSubServiceAccount`). Tích hợp này cần Internet, nên phải hỏi luồng Email on-prem sẽ chạy thế nào [CH #86].
- Training 18/11 mô tả quy trình build và deploy gồm 4 bước:
  1. Cài môi trường gồm 4 thành phần.
  2. Init hoặc update DB theo tag (cả root và tenant; nâng nhiều bản thì chạy tuần tự từng bản trung gian).
  3. Tải BE theo tag; build FE bằng pipeline (nhập env, env root, version; mất khoảng 2–5 phút).
  4. Rollback bằng cách đổi tên thư mục và giữ lại `appsettings`.

## 6. Bảo mật phát hiện khi review (không chép giá trị)
Cả 3 file dưới đây đều ở chế độ **UNLISTED_TO_DOMAIN**, tức ai trong domain có link là mở được (metadata Drive ngày 02/12).

| File (Drive) | Chứa gì | Đề xuất |
|---|---|---|
| `TLBG-Khatld/SystemInforCustomer.xlsx` (sửa 12/11) | **Credential SSH/DB dạng plaintext** của AICC Test/UAT/PROD, Heineken và web portal lab BVB | Thu hẹp quyền chia sẻ ngay, chuyển vào password manager, **đổi mật khẩu** (ưu tiên DB PROD của AICC) |
| `App-Deploy/uCRMv5/source_app/appsettings.json` | Khóa ký token và refresh token, ApiSecretKey, AdminApi token, DB_ENCRYPTION_KEY, mật khẩu DB lab | Không mang sang VietBank. Sinh giá trị mới cho từng khách hàng. Hỏi DevOps có đổi được DB_ENCRYPTION_KEY trước bước init DB không [CH #87] |
| `TÀI LIỆU CÀI ĐẶT UCRM V5 - HA.docx` | DB_ENCRYPTION_KEY nằm trong unit (trùng với appsettings); mật khẩu mặc định của Redis, keepalived, NiFi | Sửa tài liệu, thay bằng placeholder |
| `Document/VPN-BVB/authenticator-import-OTP.txt` | Theo tên file thì đây là bản export OTP seed (**không mở**) | Nhờ anh Phong xóa hoặc thu quyền, sau đó enroll lại OTP |
| Các tài liệu V4 | Consul gossip key và token, mật khẩu ES/Kibana, mật khẩu NiFi | Coi như đã lộ, không dùng lại |

Liên quan [[risk-register]] R-038, R-040.

## 7. Câu hỏi mở
Xem [[open-questions]] #80–#104 (đã ghi người cần hỏi).

## Lịch sử
- 2026-12-02: tạo note. Vai app-ops, agent chính tổng hợp từ Drive TLBG-Khatld, sheet plan VietBank, email 13/11–02/12 và training 18/11.
- 2026-12-02: sửa theo kiểm chéo. app-ops: §2, §4.1 (unit systemd, libicu, SELinux, keepalived, NFS, Redis modular). db-keeper: §3, §4.2, §4.3 (pg_hba, mật khẩu trước bootstrap, archive/pgBackRest, chế độ đồng bộ, số kết nối, init DB trên Leader, search_path qua PgBouncer).
- 2026-12-02: bổ sung DWH và sheet khảo sát (§0 mục 5, §2, §2.1) từ chat Webex 02/12, email anh Phong 02/12, email VTB 17/11–23/11 và email bảng build 20/11.
