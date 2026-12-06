---
type: design
status: draft
updated: 2026-12-03
tags: [design, ucrm, ucrm-v5, vietbank, onprem, offline, plan, dwh, si-architect, pm-planner, app-ops]
---
# VietBank uCRM on-prem: phương án onsite build (không Internet)

Review tài liệu: [[2026-12-02-vietbank-ucrm-review-tai-lieu-kha]] · Khách hàng: [[VietBank]] · Skill áp dụng: `app-release`, `postgres-ops`, `change-request`

> Đây là bản nháp. Mọi lệnh trong note là **ví dụ để đưa vào CR**, chưa chạy ở đâu cả. Trên máy VietBank, chỉ làm khi CR đã được duyệt: Đăng gõ "DUYỆT" và phía VietBank phê duyệt.

## 0. Bối cảnh (đã xác minh từ nguồn)

| Mục | Thông tin | Nguồn |
|---|---|---|
| Dự án | VietBank nâng cấp phần mềm tổng đài CSKH đa kênh từ UCRM V2 lên bản mới. Sheet gọi là "UCRM V4", còn email và bản build gọi là **UCRM v5 / si_ai_ucrm 5.x**. Kèm theo là phase IVR Self-service (UCCX → Nginx → CRM → Core) để thay IBox; VietBank đang trình lãnh đạo phương án này | sheet; email 27/11, 01/12 |
| Trạng thái 02/12 | VietBank báo **quét bảo mật xong chiều 01/12**. Chưa deploy gì lên UAT; VietBank chưa từng được deploy, Kha chỉ deploy Eximbank. Dự án đang trễ. Anh Phong cần người phối hợp deploy | email anh Phong 02/12; chat Webex 02/12 |
| Mô hình | **UAT standalone, PROD HA** | anh Phong, chat Webex 02/12 |
| Sizing và firewall | UAT standalone: App 4 vCPU / 8 GB / 80 GB (FE, BE, Redis, Nginx, NiFi) + DB 4 vCPU / 8 GB / 100 GB, Redhat 9.8, PostgreSQL 17.10. Domain UAT chưa có (mẫu "crm.vietbank.com"); ô domain PROD ghi `unifycrm.eximbank.com.vn`, nghi sót từ mẫu Eximbank (#108). Không có DWH trong sizing (#110) | sheet "Vietbank-System infor - Sizing Firewall UCRM V5" (Drive, đọc 03/12) |
| DWH | Công cụ kéo dữ liệu từ CRM cũ sang v5 (VTB đã dùng). Dự kiến cài chung server UCRM, khác cổng, dùng chung DB. BE chưa có code trên GitLab, chưa gửi quét. Chi tiết ở §1.1 | email anh Phong 02/12, 17/11; chat Webex 02/12 |
| Bản build gửi quét | BE 5.1.0 + FE 5.1.0, gửi ngày 20/11 sau khi fix 68 lỗ hổng của đợt 1 | email 20/11 |
| Dự báo go-live | UCRM 19/01/2027, LCM 12/02/2027 (kịch bản 2A trong sheet) | sheet "Đánh giá tiến độ" |
| Ràng buộc onsite | Không có Internet; có thể phải dùng máy của khách hàng, khi đó không dùng được AI | email 02/12 |
| Nhân sự | Đăng, Lợi và QuangNM (HCM). QuangBA (DevOps) hỗ trợ build và chốt version. Team Vũ và anh Chiến lo phần triển khai chi tiết ứng dụng (cấu hình tenant) | email 20/11, 22/11; training 18/11 |

## 1. Kiến trúc đích (UAT standalone, PROD HA đã chốt; danh sách VM chờ [[open-questions]] #80)

**PROD: HA** (theo tài liệu V5-HA và mô hình trong training 18/11):
```
Agent/Supervisor ──HTTPS 443──► VIP App (keepalived)
   App01, App02: Nginx (TLS, FE root :8001, FE tenant :8002) + BE `Host` (:8888; .NET 10 self-contained từ bản 5.1.0)
BE ──► Redis 3 node (1 master, 2 replica) + Sentinel :26379
BE ──► VIP DB → HAProxy :5000 (rw) / :5001 (ro) → PgBouncer :6432 → PG01/02/03 (Patroni + etcd)
BE ──► NFS server "Network Share" :2049  (/unifycrm-media, dùng chung cho 2 App)
DWH (trên App, cổng riêng; xem §1.1) ──► DB CRM cũ (nguồn) / PG mới (đích)
UCCX ──HTTP──► Nginx Self-service ──HTTPS──► CRM ──HTTPS──► Core   (phase sau, chưa có tài liệu)
```
**UAT: standalone** (anh Phong chốt trong chat Webex 02/12): App01 (Nginx, FE, BE, Redis) + DB01 (PostgreSQL 17 standalone). Không cần NFS và keepalived. Vẫn nên dùng PgBouncer pool_mode transaction như PROD, để lỗi session hay prepared statement lộ ra ngay ở UAT. Nếu app chỉ kết nối Redis qua Sentinel thì vẫn phải chạy Sentinel [SL]. 03/12: bản 5.1.0 kết nối Redis bằng chuỗi thường, nên UAT không cần Sentinel [build].

Không cài Kafka, ZooKeeper, Consul, Fabio hay Elasticsearch, trừ khi DevOps yêu cầu ([[open-questions]] #85). Cần DevOps xác nhận BE chạy 2 node có cần sticky session không (#97). Nguồn dữ liệu V2 có thể đang nằm ở VDC của BaseBS (#98).

### 1.1 DWH: công cụ kéo dữ liệu từ CRM cũ

**Đã biết (có nguồn):**
- DWH dùng để **kéo dữ liệu** từ CRM cũ sang UCRM mới (email anh Phong 02/12). Ở VTB, anh Phong đã chạy thử trên labtest rồi kéo trên production từ UCRM v4 sang v4.1 (tức v5). DWH production **ghi thẳng vào DB** của UCRM mới qua cổng PG 5432, bằng user có quyền ghi (email 17/11). Sau khi kéo, VTB có khoảng 8,55 triệu bản ghi Khách hàng và 36,6 triệu Interaction. Trước khi tối ưu, một số màn hình danh sách và tìm kiếm chạy quá 30 giây. Nguyên nhân gồm PG để cấu hình mặc định, RAM nhỏ so với dữ liệu và cách phân trang của app; phải tối ưu PG và index (email 20/11, 23/11).
- Với VietBank, anh Phong muốn **cài DWH ngay trên server UCRM** (khác cổng) và **dùng chung DB** với CRM, vì không xin được tài nguyên riêng cho DWH ở VietBank và Eximbank. Theo anh Phong, việc kéo không lưu dữ liệu nên không tốn thêm disk, và phần DB dùng chung "50G là dư" (email 02/12; chat Webex 02/12).
- **DWH chưa sẵn sàng:**
  - QuangBA cho biết FE của DWH build được, nhưng **BE chưa có code trên GitLab** (chat 02/12).
  - Bộ gửi VietBank quét ngày 20/11 chỉ có BE/FE uCRM 5.1.0, **không có DWH** (email 20/11).
  - Tìm trên Drive theo từ khóa "DWH" không thấy hướng dẫn cài nào.
  - Tab mapping "Thông tin cần Replicate V3-V4" trong sheet khảo sát của VietBank còn trống.
  - Cập nhật 03/12 (chat Webex): QuangBA báo bản DWH mới nhất đã release là **1.0.7**. Repo DB `dwh/basebs-db-dwh` đã được cấp quyền để tải script khởi tạo. Pipeline BE: `create-tag` xong, `build:dwh-be-uat` đang chạy, job `pushcode-dwh-be-SI` chạy tay và đang chờ. Anh Phong xác nhận DWH **chưa từng được cài chung server UCRM**; trước đây chỉ cài riêng.
  - Máy của Đăng chưa tin cậy chứng chỉ TLS của `gitlab.smbbasebs.com` (lỗi `ERR_CERT_AUTHORITY_INVALID` ngày 03/12), nên agent chưa vào GitLab được (#105). Đăng tự tải FE, BE và DB theo [[gitlab-tai-ban-build-gui-quet-bao-mat]].
  - FE DWH build qua repo SI `si/dwh/si_dwh_fe` (nhánh `main`). Repo này chỉ chứa pipeline: clone source `dwh/basebs-fe-dwh` theo biến `version`, nhận file env qua biến File `env`, xuất `dist` (đọc `.gitlab-ci.yml` của `si/dwh/si_dwh_fe` (nhánh main, commit `57eb3005`), 03/12). Source FE gửi quét phải lấy từ `dwh/basebs-fe-dwh` (#106).
  - Đọc bản build 1.0.7 (03/12, zip trong bộ nhớ): BE DWH là **ASP.NET Core .NET 8** (`CrmSystem.Api.dll`), dùng chung runtime với BE uCRM. DWH dùng **database riêng `dwh_db`** (schema `public`, `DataWarehouse`, `control`, `hangfire`), đặt trên cùng server PG, không phải ghi chung vào DB uCRM. Có Hangfire chạy lịch, connector MongoDB/MySQL/SQL Server/SFTP, và Reverse-ETL đẩy dữ liệu từ DWH sang PostgreSQL/SQL Server ngoài (CHANGELOG). Như vậy luồng nhiều khả năng là MongoDB cũ → `dwh_db` → đẩy sang DB uCRM [SL]. Script init `V1.0.2_khoi_tao_dwh_db.sql` không cần extension, chạy bằng user app. Bản build có kèm `appsettings.Development.json` chứa secret (#111). Runbook cài: [[vietbank-ucrm-uat-standalone-offline]].
  - Env FE DWH anh QuangBA gửi 03/12: `VITE_API_URL=https://test.basebs.cloud/dwh_be`, `VITE_BASE_PATH=/dwh_tenant`, `version` = `1.0.7`. Đây là env **LAB-test**. Bản cho VietBank phải build lại với domain VietBank (#108). LAB publish DWH theo path (`/dwh_tenant` cho FE, `/dwh_be` cho BE) trên cùng domain, nên tại VietBank có thể đặt DWH sau Nginx của uCRM theo path [SL].

**Đề xuất cách đặt** (chờ DevOps xác nhận, [[open-questions]] #100):
```
UAT : App01 = Nginx + FE/BE UCRM + Redis + DWH (FE/BE, cổng riêng)    DB01 = PG (DB CRM, DWH ghi vào đây)
PROD: DWH chỉ cài trên 1 App (không cần HA), chỉ chạy trong cửa sổ kéo dữ liệu
DWH ──đọc──► DB CRM cũ (ở VDC hay tại VietBank? #98, #102)
DWH ──ghi──► PG mới (Leader), bằng role riêng
```
- DWH là công cụ chuyển dữ liệu, nên chỉ nên chạy trong cửa sổ kéo. Kéo xong thì stop và disable service, khóa role DB của DWH, gỡ rule firewall. Như vậy ngân hàng bớt một ứng dụng phải duy trì và quét [đề xuất].
- Dùng unit systemd riêng, user riêng và giới hạn tài nguyên (`MemoryMax`, `CPUQuota`) để DWH không lấn CRM [KTC]. Cổng của DWH phải thêm vào firewalld, và vào `http_port_t` nếu SELinux enforcing. UI DWH chỉ mở cho subnet quản trị.
- DWH ghi bằng role riêng, chỉ có quyền trên DB/schema đích. Không cho đi qua pool transaction mà CRM đang dùng, vì phiên ghi dài, COPY hay prepared statement có thể lỗi [KTC]. Chọn một trong hai: vào thẳng Leader, hoặc tạo pool riêng `pool_mode=session` cho user DWH trong PgBouncer. Số kết nối của DWH phải cộng vào khi tính `maxconn` của HAProxy và PgBouncer.
- **"50 GB" chưa phải là sizing DB.** Dữ liệu kéo về nằm trong bảng của CRM, nên DB CRM sẽ tăng đúng bằng lượng dữ liệu cũ, chưa kể index, WAL và repo backup. Với VTB, DB v5 khởi điểm khoảng 450 GiB khi nhận lại dữ liệu v4 ([[2026-11-24-danh-gia-trien-khai-ucrm-v5-HA]]). Cần dung lượng DB cũ của VietBank (#102) để tính disk cho DB, `pg_wal` và repo pgBackRest.
- Sau đợt kéo lớn: chạy `VACUUM ANALYZE`, tạo index và tối ưu PG theo bài học VTB. Sau đó backup full làm baseline mới, rồi test hiệu năng trước go-live.
- Ý của Vũ là dựng cấu hình tenant trên LAB theo sheet khảo sát, rồi import sang VietBank. Ở VTB, import cấu hình lỗi khi 2 môi trường khác version (email 17/11). Vì vậy LAB phải chạy **đúng bản build sẽ deploy** cho VietBank. Sheet khảo sát có dữ liệu cá nhân của nhân viên VietBank, nên phải ẩn trước khi đưa vào công cụ AI (#104).

## 2. Nguyên tắc
1. **Không đi onsite khi chưa diễn tập offline** trọn quy trình trên LAB, với cùng OS và cùng minor version như VietBank.
2. Gói ứng dụng và gói bên thứ ba (BE/FE, DWH, .NET, Redis, Nginx, PG, NiFi) chỉ mang **đúng bản đã qua quét** của VietBank. Gói OS lấy từ chính ISO hoặc repo nội bộ của VietBank (phương án A ở §4.2), không đưa bản OS mới hơn vào máy ngân hàng. Tất cả có manifest và sha256, gom vào 1 bộ media.
3. Secret **sinh mới** cho VietBank và lưu trong password manager; Đăng nhập tay khi onsite. Không dùng bất kỳ giá trị nào có trong tài liệu của Kha.
4. Mọi thao tác trên máy khách hàng đều qua `change-request`, CR UAT và CR PROD tách riêng. Trước khi cài, nhờ VietBank **snapshot VM sạch** để làm điểm rollback.
5. Khảo sát read-only trước khi làm. Bước nào cũng có lệnh verify. Bước lỗi chỉ thử lại tối đa 2 lần, sau đó dừng và báo.

## 3. Lộ trình theo cổng (D = ngày bắt đầu onsite)

| Cổng | Thời điểm | Việc | Đầu ra | Owner |
|---|---|---|---|---|
| **G0** Chốt thông tin | D-7 → D-5 | Hỏi các câu #80–#104. Lấy danh sách VM, OS, IP, domain, chứng chỉ, firewall. Chốt version. Mô hình đã chốt: UAT standalone, PROD HA. Chốt phạm vi đợt onsite: chỉ UAT? DWH đi đợt riêng (§3.1)? có Self-service? | Bảng §5 điền đủ | Đăng, anh Phong, QuangNM, IT VietBank |
| **G1** Đóng gói | D-5 → D-3 | Dựng local repo RPM theo OS của VietBank. Lấy BE/FE/DB đúng tag; FE build bằng env của VietBank. Runtime 8.0.34. NiFi bản đã vá (nếu dùng). Viết config template, script preflight/verify. Xuất tài liệu ra PDF | Bộ `vietbank-ucrm-offline-<ver>` kèm `MANIFEST.sha256` | Đăng, QuangBA (phần build) |
| **G2** Diễn tập | D-3 → D-1 | Dựng trên LAB bằng VM minimal giống VietBank (SELinux enforcing), chặn egress, **cài thật** theo runbook. Đo thời gian từng bước, sửa runbook, thử rollback và restore DB | Runbook đã chạy thật, có log thời gian | Đăng, Lợi hoặc QuangNM |
| **G3** Onsite | UAT standalone: D → D+1. PROD HA: D → D+2. Cả hai có thêm 1 ngày dự phòng | Theo §6 | CR có kết quả, UAT chạy được | Team onsite |
| **G4** Sau onsite | D+3 → D+5 | Ghi CR. Cập nhật vault. Chuyển tài liệu của Kha thành runbook chuẩn, dùng lại cho Eximbank | `60-Runbooks/ucrm-v5-offline-install.md` | Đăng |

Nếu D đến sớm hơn 3 ngày làm việc, **mức tối thiểu** là:
- G0 phải có OS và minor, danh sách VM, version bản build, env FE.
- G1 phải có bộ cài.
- G2 tối thiểu phải **cài thật** các gói từ bộ cài lên 1 VM minimal không Internet, SELinux enforcing. Chỉ chạy `--assumeno` là không đủ, vì lệnh này không kiểm chữ ký GPG và module metadata [KTC].

### 3.1 Các đợt đến go-live (ước tính, chờ [[open-questions]] #80–#104)

Ngày dưới đây chỉ là đề xuất để Đăng chốt với anh Phong. Thời gian quét lấy theo đợt trước: gửi 20/11, VietBank báo xong 01/12, khoảng 7 ngày làm việc.

| Đợt | Nội dung | Điều kiện để đi | Sớm nhất (ước tính) |
|---|---|---|---|
| 1. UAT CRM (standalone) | App01 + DB01, CRM BE/FE 5.1.0 đã quét | Trả lời G0 trước 04/12; G1–G2 trong 07–10/12 | Onsite từ 14/12: 2 ngày, cộng 1 ngày dự phòng |
| 2. DWH trên UAT | Cài DWH trên App01, kéo thử 1 object rồi kéo dữ liệu test | Đạt D1–D5 | Khoảng 22/12, nếu gửi quét DWH trước 10/12 |
| 3. PROD HA | 2 App, 3 DB Patroni, Redis Sentinel, NFS | UAT nghiệm thu; diễn tập HA và restore trên LAB | Đầu 01/2027 |
| 4. Kéo dữ liệu PROD, cutover | DWH trên 1 App PROD: kéo toàn bộ, kéo bù lúc cutover | Đạt D6; backup trước và sau | Trước go-live 19/01/2027 |

Nếu DWH đạt D1–D3 trước ngày đi đợt 1 thì có thể gộp vào đợt 1, nhưng chỉ cài và kéo thử.

**Cổng riêng cho DWH** (chưa đạt thì DWH chưa đi onsite):
- **D1.** BE DWH có code trên GitLab, có tag; FE và BE build được (QuangBA, #101). Trạng thái 03/12: đã có release 1.0.7; BE đang push sang nhánh SI.
- **D2.** Có hướng dẫn cài gồm runtime và version, cổng, file cấu hình, cách kết nối nguồn và đích, sizing CPU/RAM (QuangBA, #100).
- **D3.** VietBank quét xong bản build DWH, kèm runtime nếu khác uCRM.
- **D4.** Có mapping trường từ CRM cũ sang v5, kèm dung lượng và số bản ghi từng object (anh Phong, Vũ, QuangNM, #102).
- **D5.** Chốt cách lấy dữ liệu nguồn (#98, #102). Một là mở kết nối VDC ↔ VietBank: net-warden lập rule, VietBank duyệt. Hai là xuất dữ liệu ra media đã mã hóa, có biên bản, rồi nạp vào DB tạm on-prem để DWH kéo nội bộ.
- **D6.** Trước đợt 4: diễn tập trên LAB với lượng dữ liệu gần thật. Đo thời gian kéo, CPU/RAM của App, mức tăng của DB, WAL và repo backup.

## 4. Bộ cài offline

### 4.1 Cấu trúc
```
vietbank-ucrm-offline-<ver>-<yyyymmdd>/
├── 00-README.pdf               # thứ tự cài, bảng version, ai build, ngày quét
├── MANIFEST.sha256
├── repo/                       # local dnf repo (createrepo_c) + modules.yaml (Redis remi) + RPM-GPG-KEY-* đủ mọi nguồn
├── runtime/aspnetcore-runtime-8.0.34-linux-x64.tar.gz
├── app/be/si_ai_ucrm_be-<ver>.zip
├── app/fe/si_ai_ucrm_fe-<ver>-vietbank-uat.zip   # build bằng env VietBank; PROD build riêng
├── db/<tag>/{init,update}/ + README             # lấy từ GitLab DB project đúng tag
├── dwh/ (FE, BE, unit, nginx vhost, mapping)       # đợt DWH riêng, chỉ bản đã quét (§3.1)
├── nifi/ (bản vá + jar + flow template)             # chỉ khi DevOps xác nhận còn dùng NiFi (#86)
├── templates/                  # nginx.conf, proxy_header, app-fe.conf, ucrm-be.service + drop-in,
│                               # appsettings.template.json (KHÔNG chứa secret), redis.conf, sentinel.conf,
│                               # etcd.conf, patroni.yml, pgbouncer.ini, haproxy.cfg, keepalived (app, db), exports
├── scripts/preflight.sh (read-only), verify.sh
└── docs/                       # runbook, port matrix, tài liệu hãng dạng PDF (nginx, Patroni, Redis Sentinel, PostgreSQL)
```

### 4.2 Dựng local repo
Chạy trên máy staging có Internet, **cùng OS và minor với VietBank**.

**Phương án A (mặc định):** VietBank mount ISO của OS (BaseOS + AppStream) hoặc mở repo nội bộ trên từng VM. Bộ cài chỉ chứa gói bên thứ ba (PGDG, nginx.org, remi, .NET, app). Máy staging dùng **chính ISO đó** làm repo OS, để dependency được giải theo đúng bản OS của ngân hàng.

**Phương án B (chỉ dùng khi VietBank không có ISO/repo):** đóng gói trọn, kể cả dependency lấy từ OS. Staging phải khóa đúng minor (`subscription-manager release --set=9.x` với RHEL, hoặc dùng ISO cùng bản). Nếu không khóa, mirror sẽ trả về glibc/openssl mới hơn và dnf sẽ nâng gói OS trên máy ngân hàng [KTC]. Các gói OS trong phương án B chưa qua quét của VietBank, phải báo trước.
```bash
# staging: repo OS = ISO của VietBank; thêm PGDG (common + extras cho etcd/patroni), nginx.org, remi-modular (redis); EPEL nếu dependency cần [KTC]
dnf install -y dnf-plugins-core createrepo_c
mkdir -p /bundle/repo
dnf download --resolve --alldeps --destdir=/bundle/repo \
  nginx-1.30.5 redis-7.2.16 keepalived haproxy nfs-utils unzip tar rsync chrony \
  postgresql17-17.10 postgresql17-server-17.10 postgresql17-contrib-17.10 postgresql17-libs-17.10 \
  etcd patroni patroni-etcd pgbouncer pgbackrest \
  java-21-openjdk-headless tzdata-java \
  libicu glibc-langpack-en openssl bind-utils policycoreutils-python-utils \
  vim-enhanced tmux nmap-ncat lsof sysstat jq      # telnet/tcpdump: hỏi chính sách VietBank trước
createrepo_c /bundle/repo
```
- Version trong lệnh chỉ là ví dụ. Phải dùng đúng bảng version đã chốt ở G0.
- **Redis của remi là gói modular** (`…module_redis.7.2.el9.remi`). `createrepo_c` không tạo module metadata, nên dnf sẽ báo lỗi kiểu "No available modular metadata for modular package" [KTC]. Hai cách xử lý: thêm `modules.yaml` vào repo (`modifyrepo_c --mdtype=modules modules.yaml /bundle/repo/repodata`) rồi `dnf module enable redis:remi-7.2`, hoặc đặt `module_hotfixes=1` cho repo offline. Dùng cách nào thì cũng phải chạy được thật ở G2. **Không** chạy `dnf module disable redis`.
- **GPG:** gom đủ key mà các repo trên staging đang dùng (`grep -h gpgkey /etc/yum.repos.d/*.repo`): key OS, EPEL (nếu có), PGDG, nginx, remi (remi đổi key theo năm/bản). Ở G1, chạy `rpm -K /bundle/repo/*.rpm` trên một máy sạch chỉ import key có trong bundle. `dnf --assumeno` không kiểm chữ ký nên không thay được bước này [KTC].
- **Onsite luôn dùng một lệnh dnf cố định**, chỉ bật repo offline (thêm repo ISO nếu dùng phương án A). VM ngân hàng thường có sẵn repo Satellite/CDN không truy cập được, mà EL9 mặc định `skip_if_unavailable=False` nên mọi lệnh dnf sẽ lỗi [KTC]. Ví dụ: `alias dnfo="dnf --disablerepo='*' --enablerepo=ucrm-offline,<repo-iso>"`. **Dừng lại** nếu transaction có dòng Upgrading/Replacing gói OS.
- **.NET cài từ tarball không kéo dependency.** EL9 minimal thường thiếu `libicu`, BE sẽ dừng vì lỗi ICU [KTC]. Cần cài `libicu` (thêm `krb5-libs openssl-libs zlib libstdc++` nếu thiếu), giải nén vào `/usr/share/dotnet`, ExecStart dùng đường dẫn tuyệt đối và đặt `DOTNET_ROOT`. Nếu VietBank bật fapolicyd thì phải thêm trust cho thư mục dotnet. Nếu SELinux enforcing thì gắn nhãn `bin_t` cho file thực thi [KTC]. Phương án khác: dùng RPM `aspnetcore-runtime-8.0` của OS, nếu bản trong repo không thấp hơn bản đã quét.
- Cài trên VM khách hàng (bundle chép vào đúng `/opt/bundle`):
```bash
cat >/etc/yum.repos.d/ucrm-offline.repo <<'EOF'
[ucrm-offline]
name=uCRM offline bundle
baseurl=file:///opt/bundle/repo
enabled=1
gpgcheck=1
# liệt kê ĐỦ key có trong bundle (OS/EPEL nếu có, PGDG, nginx, remi)
gpgkey=file:///opt/bundle/repo/RPM-GPG-KEY-PGDG file:///opt/bundle/repo/RPM-GPG-KEY-nginx file:///opt/bundle/repo/RPM-GPG-KEY-remi
# module_hotfixes=1   # chỉ bật nếu KHÔNG đưa modules.yaml (Redis remi) vào repo
EOF
dnf --disablerepo='*' --enablerepo=ucrm-offline makecache
```

### 4.3 Manifest bắt buộc (điền ở G1)
| Nhóm | Gói/file | Version chốt | Nguồn | VietBank đã quét? | sha256 |
|---|---|---|---|---|---|
| OS repo | ISO hoặc gói phụ thuộc | | VietBank / staging | — | |
| Web | nginx | | nginx.org el9 | | |
| Cache | redis + sentinel | | remi el9 | | |
| VIP | keepalived | | OS/el9 | | |
| .NET | aspnetcore-runtime | 8.0.34 | Microsoft | | |
| App | BE si_ai_ucrm_be | | GitLab SI | | |
| App | FE (UAT, PROD) | | GitLab pipeline + env VietBank | | |
| DB | script init/update theo tag | | GitLab DB project | — | |
| DB | postgresql17 (+contrib, libs), etcd, patroni, pgbouncer, haproxy, pgbackrest, extension | 17.10… | PGDG el9.x | | |
| Share | nfs-utils | | OS repo | | |
| Data | DWH FE + BE (và runtime nếu khác uCRM) | | GitLab DevOps (BE chưa có code, 02/12) | Chưa gửi | |
| Data | NiFi + Java 21 + jar đã vá + flow (chỉ khi còn dùng, #86) | | DevOps | | |
| Tool | tar, unzip, rsync, jq, nc, telnet, tcpdump, sysstat, vim, tmux | | OS repo | — | |
| Cert | chain và chứng chỉ do VietBank cấp | | IT VietBank | — | |

### 4.4 Đưa media vào DC VietBank
Hỏi trước quy trình ([[open-questions]] #90): USB hay ổ cứng (phải qua quét malware), hoặc SFTP qua jump host. Sau khi chép xong, chạy `sha256sum -c MANIFEST.sha256` trên máy đích.

## 5. Thông tin phải có trước khi đi (điền ở G0)

**Thông số VietBank:**
| Mục | UAT | PROD |
|---|---|---|
| VM: hostname, IP, vCPU/RAM/disk, vai trò. `/u01` có nằm trên data disk riêng không | | |
| OS và minor; có ISO/repo nội bộ không; chính sách SELinux, fapolicyd, FIPS | | |
| Domain CRM (root, tenant); chứng chỉ (CA nội bộ? ai tạo CSR?) | | |
| VIP App, VIP DB, subnet, gateway | | |
| NTP, DNS nội bộ | | |
| Repo backup pgBackRest: VM hay NFS, dung lượng khoảng 2–3 lần DB, có bản off-site không | | |
| UCCX/Finesse/IC (origin cho CORS, popup) | | |
| DB CRM cũ (nguồn cho DWH): ở VDC của BaseBS hay tại VietBank; engine; dung lượng và số bản ghi (#98, #102) | | |
| DWH: cổng, CPU/RAM, role DB, cách vào DB đích (#100) | | |
| Email kênh CSKH: sheet khảo sát ghi dùng OWA/Exchange nội bộ. Cần FQDN, cổng 443, tài khoản dịch vụ. Không dùng Google Pub/Sub như appsettings mẫu (#86, #103) | | |
| API tra cứu khách hàng `ucrm-ibox:8080` (HTTP, Basic auth, theo sheet khảo sát): IP thật ở on-prem; còn dùng không khi Self-service thay IBox (#103) | | |
| Endpoint Core banking (Self-service, phase sau) | | |

**Secret phải sinh mới** (chỉ ghi tên; giá trị lưu trong password manager):
- Postgres: superuser, replicator, rewind, user app, user kiểm thử hoặc `auth_user` của PgBouncer. Thêm auth cho Patroni REST và trang stats của HAProxy.
- pgBackRest: `repo1-cipher-pass`; SSH key nếu repo dùng SSH.
- Redis: `requirepass` / `masterauth`, Sentinel `auth-pass`.
- keepalived: `auth_pass` cho App và DB (chỉ 8 ký tự đầu có hiệu lực).
- App: `ServiceKey.TokenSecretKey`, `RefreshTokenKey`, `ApiSecretKey`, `AdminApi.Token`, `ConfigPackage.SigningKey`. Bản 5.1.0 không còn `DB_ENCRYPTION_KEY` (#87).
  - Định dạng và độ dài theo DevOps. Nên dùng chuỗi hex/alnum để tránh lỗi escape.
  - Bản 5.1.0 mã hóa mật khẩu shard bằng DataProtection; key ring nằm trong DB root (bảng `U01_KhoaBaoVe`). Mất DB root là mất khóa, nên backup DB root là bắt buộc (#87, #127).
- NiFi: keystore, tài khoản admin.
- DWH: role DB riêng, tài khoản UI/admin, thông tin kết nối DB nguồn.
- Tích hợp: tài khoản dịch vụ email (OWA), tài khoản Basic auth của API ibox.

**Ma trận port** (viết cho HA theo tài liệu; UAT standalone thì gộp về App01 và DB01; chốt lại ở G0):
| Từ | Đến | Port | Mục đích |
|---|---|---|---|
| Agent, Supervisor | VIP App | 443/tcp | CRM web |
| Jump host / admin | Mọi VM | 22/tcp | SSH |
| Nginx (App01/02) | App01/02 | 8001, 8002, 8888/tcp | FE root, FE tenant, BE |
| App | Redis ×3 | 6379, 26379/tcp | Redis, Sentinel |
| Redis ↔ Redis | 3 node | 6379, 26379/tcp | Replication, gossip giữa các Sentinel |
| App | VIP DB | 5000/tcp (rw), 5001/tcp (ro) | HAProxy → PgBouncer. App không vào thẳng 5432 |
| DB ↔ DB | 3 node | 5432, 6432, 8008, 2379, 2380/tcp | PG, PgBouncer, Patroni REST, etcd (chỉ mở trong subnet DB) |
| DB ↔ repo pgBackRest | Repo | 22/tcp (SSH) hoặc 8432/tcp (TLS) [KTC] | Archive WAL, backup |
| Admin | DB | 7000/tcp | Stats HAProxy (giới hạn nguồn) |
| Cặp keepalived | Cặp keepalived | IP proto 112 (VRRP), 51 (AH) | VIP App, VIP DB |
| App | NFS | 2049/tcp (NFSv4.2). Nếu dùng NFSv3 thì thêm 111, 20048, statd/lockd | Media |
| DWH (trên App) | DB CRM cũ (nguồn) | Theo engine nguồn (vd 27017 nếu là MongoDB [SL]) | Kéo dữ liệu. Nếu nguồn ở VDC thì đi qua đường VDC ↔ VietBank (#98) |
| DWH (trên App) | PG đích | 5432 thẳng Leader, hoặc pool session riêng | Ghi dữ liệu kéo về. Không dùng pool transaction của CRM |
| Admin | DWH UI | Cổng DWH (chờ DevOps, #100) | Chỉ mở từ subnet quản trị |
| App (BE) | OWA/Exchange VietBank | 443/tcp | Kênh email (sheet khảo sát) |
| App (BE) | ibox | 8080/tcp | API tra cứu khách hàng (sheet khảo sát, #103) |
| Admin | NiFi | 8443/tcp | NiFi UI (chỉ khi còn dùng NiFi, #86) |
| UCCX/Finesse | VIP App | 443/tcp | Popup, CTI |
| Mọi VM | NTP/DNS VietBank | 123/udp, 53 | Đồng bộ giờ, phân giải tên |
| UCCX → Nginx Self-service; CRM → Core | — | 80 → 443 | Self-service (phase sau) |

## 6. Kịch bản onsite (viết cho HA; UAT standalone thì bỏ các bước HA)

**UAT standalone (đã chốt):**
- Bỏ bước 5, 9 và 12.
- Bước 6 thay bằng PG 17 standalone trên DB01, vẫn bật archive-push bằng pgBackRest.
- Bước 8 chỉ còn PgBouncer. Bước 11 chỉ có Redis đơn; Sentinel chỉ chạy nếu app bắt buộc.
- Bước 17 không có keepalived. Bước 21 bỏ phần failover.
- Ước tính 2 ngày, cộng 1 ngày dự phòng. Các bước HA để dành cho đợt PROD.

- Cuối mỗi ngày có một điểm **go/no-go**.
- Snapshot theo 3 checkpoint: trước khi cài, cuối ngày 1, trước bước init DB. Tên và giờ của từng snapshot ghi vào CR, VietBank xác nhận.

**Ngày 1: khảo sát và tầng DB**
| # | Việc | Verify |
|---|---|---|
| 1 | Kick-off 30 phút với IT VietBank: chốt phạm vi CR, quyền root/sudo, cửa sổ làm việc, đầu mối. Nhờ VietBank snapshot VM | Biên bản ngắn |
| 2 | Chép bộ cài vào đúng `/opt/bundle`, kiểm tra hash | `sha256sum -c MANIFEST.sha256` |
| 3 | Preflight read-only trên mọi VM. **Hệ thống:** OS, kernel, CPU/RAM/disk, mount (có `noexec`?), hostname, DNS, NTP. **Bảo mật:** SELinux, fapolicyd, FIPS/crypto-policy, `umask`, EDR/AV, CA nội bộ. **Mạng:** firewalld, NIC, route. **Repo:** `ls /etc/yum.repos.d`, `dnf -C repolist`. **Lỗi có sẵn:** `journalctl -p err -b`. **Kết nối chéo** theo ma trận port | Ghi bảng "Hiện trạng" vào CR. Test kết nối bằng `timeout 3 bash -c '</dev/tcp/IP/PORT'`: refused là đã tới được host, "No route to host" là firewalld chặn, timeout là firewall mạng chặn |
| 4 | OS baseline (theo CR). Trước khi sửa: `tar czf /root/etc-pre-ucrm.tgz /etc`, `semanage export`, ghi lại ID `dnf history`. Sau đó cấu hình: repo offline; timezone Asia/Ho_Chi_Minh; chrony; `/etc/hosts`; user service (cùng UID/GID trên mọi node); thư mục `/u01`; gói phụ thuộc (libicu, glibc-langpack-en); firewalld theo ma trận; SELinux theo chính sách VietBank | `dnf repolist`, `timedatectl`, `chronyc tracking`, `firewall-cmd --list-all` (kiểm cả runtime và `--permanent`), `getenforce` |
| 5 | etcd trên 3 node: advertise bằng IP thật, chỉ mở trong subnet DB | `etcdctl endpoint status --cluster -w table` |
| 6 | Patroni trên 3 node. Mật khẩu superuser/replicator/rewind phải có **trước** khi bootstrap. `archive_command` dùng `pgbackrest archive-push` ngay từ đầu. Bật `restapi.authentication` | `patronictl list`: 1 Leader, 2 Replica/Sync, lag 0. `pg_hba_file_rules` không còn dòng `trust` |
| 7 | pgBackRest: chạy `stanza-create` và `check` ngay khi có Leader | `pgbackrest check` thành công; `pg_stat_archiver` không có lần archive lỗi |
| 8 | PgBouncer, HAProxy, keepalived VIP DB | Dùng role kiểm thử (không dùng `postgres`): `SELECT pg_is_in_recovery()` qua cổng 5000 ra `f`, qua 5001 ra `t`. Xem trang stats HAProxy. `ip -br a` trên cả 3 node để xem VIP |
| 9 | Thử switchover/failover có kiểm soát (lúc này chưa có app nên an toàn). Thử stop haproxy trên node đang giữ VIP | Chạy probe đọc mỗi giây để đo thời gian gián đoạn. Sau đó `pgbackrest check` trên primary mới |
| 10 | Thử restore ra VM tạm | Ghi lại thời gian và dung lượng (skill `postgres-ops`, R-008) |

**Ngày 2: tầng app**
| # | Việc | Verify |
|---|---|---|
| 11 | Redis và Sentinel. `sentinel.conf` thuộc user redis, `bind` vào IP node | `INFO replication`; `SENTINEL get-master-addr-by-name mymaster`; thử `SENTINEL failover` |
| 12 | NFS server và mount trên 2 App (`vers=4.2`, `_netdev`) | `df -h`. Ghi file ở App01 rồi đọc ở App02, cả hai bằng user service |
| 13 | Khởi tạo DB **trực tiếp trên Leader** (socket hoặc 5432, không qua VIP), theo thứ tự: role → `CREATE DATABASE … OWNER` → extension → script init (root rồi tenant, theo README của tag, chạy với `PGOPTIONS='-c role=<owner>'`) → `search_path` → `RECONNECT` PgBouncer trên cả 3 node | Query kiểm owner trong skill `postgres-ops` trả rỗng; `\dx` khớp README; `SHOW search_path` bằng user app qua cổng 5000 ra đúng; lag 0; log không có ERROR |
| 14 | Backup baseline thật: pgBackRest full và `pg_dump -Fc` | `pgbackrest info`; `pg_restore -l` đọc được file dump |
| 15 | BE: giải nén runtime vào `/usr/share/dotnet`, deploy BE, cấu hình `appsettings` (secret qua EnvironmentFile), tạo unit và drop-in (`RequiresMountsFor=`), start service | `dotnet --list-runtimes` có NETCore.App và AspNetCore.App đúng bản. `systemctl is-active` và `systemctl show -p NRestarts,User ucrm-be`. `journalctl -u ucrm-be --since <giờ start>`. Gọi health endpoint (đường dẫn hỏi DevOps). Swagger phải trả 404. Nếu enforcing: `ausearch -m AVC -ts recent` |
| 16 | FE: giải nén bản build đúng domain VietBank, cấu hình `app-fe.conf` | `curl -I http://127.0.0.1:8001/` và `:8002/` |
| 17 | Nginx proxy TLS và keepalived VIP App | `nginx -t`, `keepalived -t`. `curl --cacert <CA> --resolve <domain>:443:<VIP> https://<domain>/ucrm-root/` và `openssl s_client -showcerts`. `ip -br a` trên **cả 2** node, chỉ 1 node giữ VIP. Stop nginx ở node 1 thì VIP phải chuyển; bật lại thì kiểm failback |
| 18 | Tạo tenant VietBank và tài khoản admin theo hướng dẫn DevOps. Đổi mật khẩu root mặc định | Đăng nhập được cả root và tenant |

**Ngày 3: tích hợp và nghiệm thu UAT**
| # | Việc | Verify |
|---|---|---|
| 19 | Cấu hình CORS và domain cho Finesse/UCCX. Test popup cuộc gọi nếu phía CC đã sẵn sàng | Popup hiện khi có cuộc gọi test |
| 20 | DWH: mặc định **không** làm trong đợt build UAT (§1.1, §3.1). Nếu G0 chốt đưa vào: cài theo hướng dẫn DevOps, ghi vào DB bằng role riêng và không qua pool transaction, kéo thử 1 object mẫu | Số bản ghi nguồn và đích khớp. CRM vẫn chạy bình thường trong lúc kéo: theo dõi CPU/RAM của App, dung lượng `pg_wal`, log BE |
| 21 | Smoke test: login, tạo/sửa record, upload file (NFS), tìm kiếm, phân quyền, SLA, email (nếu có). Trong lúc BE đang chạy: stop App node 1, chạy `SENTINEL failover`, `patronictl switchover` | Checklist ký nhận. Không bị mất phiên làm việc; nếu cần sticky session thì kiểm ở bước này |
| 22 | Bàn giao: bảng cấu hình (không chứa secret), sơ đồ, runbook vận hành ngắn. Ghi "Kết quả thực tế" và "Việc còn mở" vào CR | Đóng CR |
| 23 | Ngày dự phòng (D+3): xử lý việc tồn đọng | — |

**Rollback:**
- **OS baseline:** khôi phục `/etc` từ file tar, `semanage import`, `dnf history undo <ID>`.
- **Cài mới:** VietBank revert snapshot về checkpoint tương ứng. Với cụm DB, phải tắt và revert **cả 3 node cùng lúc** để etcd và timeline khớp nhau.
- **DB UAT:**
  - Dừng BE, rồi `PAUSE`/`KILL` pool trên PgBouncer, hoặc dùng `DROP DATABASE … WITH (FORCE)` (ghi rõ trong CR).
  - Chạy `REASSIGN OWNED` / `DROP OWNED` trước, sau đó mới `DROP ROLE`.
- **DB PROD:**
  - Bắt buộc có backup trước mọi migration, vì migration không có script hạ.
  - Quy trình restore cả cụm Patroni phải được diễn tập ở G2: `pause` → restore Leader → reinit replica, hoặc bootstrap lại từ pgBackRest.
- **App:** đổi tên qua lại giữa thư mục backup và thư mục mới, giữ nguyên `appsettings` (cách làm trong training 18/11 và skill `app-release`).

## 7. Rủi ro onsite và cách giảm

| Rủi ro | Cách giảm |
|---|---|
| Thiếu dependency RPM | Dùng phương án A (ISO của VietBank), cộng gói bên thứ ba kèm đủ dependency [KTC]: etcd nằm ở repo `pgdg-rhel9-extras`; pgBackRest cần libssh2 (EPEL); Patroni cần python3-psycopg2, -etcd, -dns, -ydiff, -psutil, -prettytable, -click, -dateutil, -pyyaml, -urllib3 (vài gói chỉ có ở PGDG/EPEL). Chốt danh sách bằng `rpm -qpR` cho từng RPM, rồi **cài thật** ở G2 |
| Redis của remi là gói modular, mà repo tự dựng không có module metadata | Thêm `modules.yaml` + `dnf module enable`, hoặc bật `module_hotfixes=1`. Chứng minh chạy được ở G2 |
| Thiếu GPG key khi `gpgcheck=1` | Gom đủ key của mọi nguồn, chạy `rpm -K` trên máy sạch ở G1. Không hạ xuống `gpgcheck=0` |
| OS hoặc minor của VietBank khác 9.8; dnf tự nâng gói OS | Lấy đúng minor trước G1, staging khóa minor. Onsite: dừng ngay nếu transaction nâng gói OS |
| VietBank bắt buộc SELinux enforcing | Không tắt SELinux. Gắn nhãn đúng phạm vi, không gắn cả `/u01`: thư mục FE `httpd_sys_content_t`, PG data `postgresql_db_t`, file thực thi dotnet `bin_t`. Thêm cổng 8001/8002 vào `http_port_t`. Bật `httpd_can_network_connect` và `haproxy_connect_any`. Gắn nhãn bằng `semanage fcontext` + `restorecon`, không dùng `chcon`. Start xong mỗi service thì chạy `ausearch -m AVC -ts recent`. Diễn tập ở LAB với chế độ enforcing [KTC] |
| Hardening của ngân hàng (fapolicyd, FIPS, mount `noexec`, `umask 027`, EDR) chặn dotnet cài từ tarball hoặc chặn nginx đọc FE | Kiểm ở preflight (bước 3). Với fapolicyd, thêm trust cho thư mục dotnet. Nếu biết trước chính sách thì diễn tập trên VM hardening tương tự [KTC] |
| Firewall VietBank chưa mở (UAT từng trễ khoảng 2 tuần vì firewall) | Gửi ma trận port ngay ở G0. Nhờ IT VietBank test kết nối trước ngày D |
| Bản mang vào khác bản đã quét, VietBank đòi quét lại | Chỉ mang bản đã quét và xin biên bản quét. Muốn dùng bản mới hơn thì phải quét lại trước khi đi |
| .NET 8 đã hết hỗ trợ từ 10/11/2026 [KTC] | uCRM 5.1.0 đã lên .NET 10 (03/12). Rủi ro còn ở DWH 1.0.7: dùng bản 8.0.x cuối cùng đã qua quét. Theo dõi ở R-041 (#96) |
| FE build sai domain | Build FE bằng env của VietBank ngay ở G1, thử trên LAB bằng file hosts |
| BE giữ state trong bộ nhớ khi chạy 2 node round-robin; hoặc BE đổi tenant bằng `SET search_path` qua PgBouncer transaction | Hỏi DevOps (#97). Nếu cần thì dùng sticky session (`ip_hash`) hoặc key ring/backplane chung. UAT, kể cả bản standalone, cũng dùng PgBouncer transaction giống PROD để lỗi lộ ra sớm |
| Chưa có chỗ đặt repo backup, chưa diễn tập restore; WAL archive đầy làm dừng primary | Chốt repo pgBackRest đặt ngoài 3 node ngay ở G0 (#99). Bật archive-push từ lúc bootstrap. Restore thử ở bước 10. Đặt cảnh báo dung lượng `pg_wal` (R-042) |
| Nguồn dữ liệu cũ nằm ở DC khác (vault ghi uCRM VietBank ở VDC, IP 10.169.187.51/.52); VietBank không cho server on-prem kết nối về | Xác nhận lại (#98, #102). Nếu đúng thì net-warden lập rule cho đường VDC ↔ VietBank trước khi chạy DWH. Phương án dự phòng: xuất dữ liệu ra media đã mã hóa, có biên bản, rồi nạp vào DB tạm on-prem |
| Onsite không có Internet để tra cứu hay hỏi AI | Mang theo tài liệu PDF và runbook đã diễn tập. Xin phép mang laptop BaseBS không nối vào mạng VietBank, kèm 4G để hỏi DevOps (không đưa dữ liệu khách hàng ra ngoài). QuangBA trực chat |
| Dùng lại secret mặc định | Làm theo checklist §5. Trước khi start, grep config để chắc không còn giá trị mẫu |
| Mất key ring DataProtection (bảng `U01_KhoaBaoVe` trong DB root, bản 5.1.0) | Backup DB root trước và sau mỗi change; restore thử. Định dạng khóa và cách bật mã hóa chờ #127 |
| DWH chưa sẵn sàng: BE chưa có code, chưa build, chưa quét, chưa có hướng dẫn cài, mapping còn trống | Tách DWH thành đợt riêng có cổng D1–D6 (§3.1). Gửi quét ngay khi có build. Không mang bản chưa quét vào (R-043) |
| DWH chạy chung App và DB với CRM: tranh CPU/RAM; ghi khối lớn làm WAL và repo backup tăng; phiên ghi dài lỗi khi qua PgBouncer transaction | Đo trên LAB với lượng dữ liệu gần thật. Giới hạn tài nguyên unit DWH. Kéo ngoài giờ hoặc trước go-live. Dùng role riêng, pool session riêng hoặc vào thẳng Leader. Tính disk theo dung lượng DB cũ. Kéo xong thì backup full, tối ưu PG và tắt DWH (R-044) |
| Import cấu hình tenant từ LAB bị lỗi vì khác version | LAB chạy đúng bản build sẽ deploy. Export/import thử trên LAB trước (#104) |
| Team chưa có nhiều kinh nghiệm SI | G2 là bắt buộc. 2 người onsite, DevOps trực hỗ trợ |

## 8. Checklist ngày D
- [ ] 2 bản media (USB và ổ dự phòng) kèm `MANIFEST.sha256`; biên bản quét bảo mật của bản build.
- [ ] Runbook đã diễn tập, bảng thông số §5 đã điền, ma trận port (PDF và bản in).
- [ ] Secret nằm trong password manager (không in ra giấy, không lưu file text).
- [ ] CR UAT đã được Đăng duyệt ("DUYỆT") và VietBank phê duyệt.
- [ ] Danh bạ: IT VietBank (OS, network/firewall, DB, security), anh Phong, QuangBA, QuangNM.
- [ ] Laptop BaseBS (nếu được phép); bộ SSH/WinSCP portable nếu phải dùng máy VietBank.

## 9. Email nháp (Đăng tự gửi)
**To:** anh Phong · **Cc:** QuangBA, QuangNM, Vũ, anh Chiến · **Subject:** [VietBank UCRM] Chốt thông tin trước onsite build UAT và kế hoạch DWH (môi trường không Internet)

> Dear anh Phong, anh QuangBA, QuangNM, Vũ, anh Chiến,
>
> Em đã review bộ tài liệu bàn giao của Kha (TLBG-Khatld) cho đợt onsite build UCRM tại VietBank. Bộ tài liệu đủ để nắm kiến trúc, nhưng chưa đủ để cài offline trọn vẹn. Em ghi nhận mô hình anh đã chốt: **UAT standalone, PROD HA**. Để kịp đi onsite, em cần chốt mấy điểm sau:
> 1. Danh sách VM VietBank đã cấp cho UAT (và PROD nếu đã có): hostname, IP, OS và phiên bản, cấu hình. Sheet khảo sát QuangNM gửi là khảo sát cấu hình CRM, chưa có phần hạ tầng này.
> 2. Bản build sẽ deploy là BE/FE 5.1.0 (bản VietBank quét xong 01/12) hay bản mới hơn? Nếu là bản mới hơn thì có phải gửi quét lại không?
> 3. Anh QuangBA: nhờ anh cung cấp DB script (init và update) đúng tag, build FE theo env UAT của VietBank, và xác nhận version runtime đã vá: ASP.NET Core 8.0.34, Redis, Nginx, PostgreSQL 17.10, Java/NiFi cùng các jar đã vá. Thêm nữa: DB_ENCRYPTION_KEY và các khóa token có sinh mới riêng cho VietBank được không? BE chạy 2 node có cần sticky session không, BE chọn tenant theo cách nào (DB riêng hay `search_path`), và health endpoint là gì? .NET 8 đã hết hỗ trợ từ 10/11, lộ trình lên .NET 10 thế nào?
> 4. DWH (anh QuangBA):
>    - Khi nào BE DWH có code trên GitLab và có bản build? DWH viết bằng gì (runtime, version), chạy cổng nào, cần bao nhiêu CPU/RAM khi chạy chung server UCRM?
>    - DWH ghi thẳng vào DB của CRM như ở VTB, hay đi qua API? Cần user DB quyền gì? "50G" là DB riêng của DWH hay là dung lượng dữ liệu kéo về?
>    - Có hướng dẫn cài và mapping trường từ CRM cũ sang v5 cho VietBank chưa? Tab "Thông tin cần Replicate V3-V4" trong sheet khảo sát đang trống.
>    - Bản build DWH cũng phải gửi VietBank quét. Đợt vừa rồi mất khoảng 7 ngày làm việc (20/11 → 01/12), nên cần gửi sớm.
>
>    Em đề xuất tách DWH thành đợt riêng, làm sau khi UAT CRM chạy ổn, để không chặn đợt build UAT.
> 5. Dữ liệu CRM cũ của VietBank hiện nằm ở đâu (VDC của mình hay tại VietBank), dung lượng bao nhiêu? Nếu ở VDC thì VietBank có cho server CRM on-prem kết nối về không, hay mình phải xuất dữ liệu ra media rồi mang vào?
> 6. Vũ, anh Chiến: nếu dựng cấu hình trên LAB rồi import sang VietBank thì LAB phải chạy đúng bản build sẽ deploy, vì ở VTB import bị lỗi khi 2 môi trường khác version. Sheet khảo sát có thông tin cá nhân của nhân viên VietBank, nên ẩn đi trước khi đưa vào AI.
> 7. Nhờ anh xin giúp phía VietBank:
>    - Tài liệu kiến trúc/sizing/firewall UAT mà Kha đã gửi (em không thấy trong folder bàn giao).
>    - OS và repo nội bộ hoặc ISO; quy trình mang media vào DC; có được mang laptop không.
>    - Đầu mối IT onsite; chứng chỉ SSL và domain; chỗ đặt repo backup cho DB.
>    - Tài khoản dịch vụ email (OWA) và địa chỉ API ibox mà CRM cần gọi.
> 8. Bảo mật: folder TLBG-Khatld đang chia sẻ cho cả domain, trong đó có file chứa mật khẩu dạng plaintext (SystemInforCustomer.xlsx, appsettings.json) và file export OTP. Em đề xuất anh thu hẹp quyền chia sẻ; team em sẽ lên kế hoạch đổi các mật khẩu liên quan.
>
> Kế hoạch bên em: đóng gói bộ cài offline rồi diễn tập trên LAB trước khi onsite. Sau khi có đủ thông tin, em cần khoảng 4 ngày làm việc (2 ngày đóng gói, 2 ngày diễn tập). Nếu nhận đủ thông tin trước thứ Sáu 04/12, team em có thể onsite build UAT từ thứ Hai 14/12 (2 ngày, cộng 1 ngày dự phòng).
>
> Cảm ơn anh.

## 10. Việc còn mở
- Chờ trả lời các câu [[open-questions]] #80–#104.
- DWH: theo dõi theo các cổng D1–D6 ở §3.1.
- Sau G2: chuyển §4 và §6 thành `60-Runbooks/ucrm-v5-offline-install.md`, dùng chung cho Eximbank.
- Khi đã có ngày D và thông số VM: lập CR `50-Changes/<ngày>-vietbank-ucrm-uat-build.md` theo skill `change-request`.
- Rủi ro liên quan: [[risk-register]] R-038 đến R-044.
- Sau nghiệm thu: VietBank xóa các snapshot đã tạo; dọn các bản backup tạm.

## Lịch sử
- 2026-12-03: theo bản build uCRM 5.1.0 Đăng gửi (đọc trong bộ nhớ): BE lên .NET 10 self-contained; Redis không cần Sentinel ở UAT; bỏ `DB_ENCRYPTION_KEY` (key ring DataProtection nằm trong DB root); §1, §5, §7. Chi tiết trong runbook [[vietbank-ucrm-uat-standalone-offline]].
- 2026-12-03: §1.1 ghi kết quả đọc bản build DWH 1.0.7 (BE .NET 8, DB riêng `dwh_db`, Reverse-ETL); thêm link runbook cài UAT standalone.
- 2026-12-02: tạo nháp (agent chính đóng vai si-architect/pm-planner, phần deploy theo app-ops).
- 2026-12-02: sửa theo kiểm chéo. app-ops: repo offline (Redis modular, GPG, .NET/libicu), SELinux, preflight, NFS, keepalived, rollback OS. db-keeper: thứ tự pgBackRest, restore thử, init DB trên Leader, PgBouncer/Npgsql, rollback cụm Patroni, port và secret cho backup.
- 2026-12-03: thêm sizing/firewall UAT từ sheet "Vietbank-System infor - Sizing Firewall UCRM V5" (§0); cách xử lý env FE DWH khi chưa có domain xem runbook §3.2.
- 2026-12-03: ghi nhận DWH 1.0.7 và trạng thái pipeline BE (§1.1, §3.1 D1) theo chat Webex 03/12. Thêm link runbook tải FE/BE từ GitLab (§1.1). Ghi pipeline FE SI và env FE (LAB-test) của DWH (§1.1).
- 2026-12-02: bổ sung DWH (§1.1, §3.1, §4, §5, §6 bước 20, §7, §9) và mô hình UAT standalone / PROD HA. Nguồn: chat Webex "VietBank UPDATE UCRM V5" 02/12 (ảnh Đăng gửi), email anh Phong 02/12, email VTB 17/11–23/11, email bảng build 20/11, sheet khảo sát CRM-VIETBANK.
