---
type: system
status: unverified
site: "[[FSG02]]"
customer: "[[VietinBank]]"
group: AI Contact Center
updated: 2026-12-11
tags: [system, aiqc, ai, qc, labtest]
---
# AIQC (AI Quality Control)

AIQC là hệ thống chấm điểm chất lượng cuộc gọi bằng AI, sản phẩm của team AI Contact Center (anh Kiệt). Theo bộ SIT, luồng xử lý như sau: cuộc gọi được đưa vào, AI chuyển thành văn bản rồi chấm điểm. Nếu điểm thấp hoặc có vi phạm, hệ thống bật cảnh báo, giao coaching và đưa vào hàng chờ cho QA duyệt lại.

**Trạng thái (03/12, 10:59):** AIQC 1.0.1 **đã cài trên LAB-Test, pha L1**: Recorded Call (upload file ghi âm qua web), truy cập `http://172.23.90.107/ai-qc/` bằng IP nội bộ qua HTTP 80, tài khoản local. Đã có tài khoản Root (Đăng tạo); chưa có tenant, chưa có Gemini key. Việc tiếp theo: Đăng cấu hình nghiệp vụ và upload thử 1 file giả lập. Đích **LAB-Test** [[FSG02]] 172.23.90.0/24, Đăng xác nhận ngày 02/12. Đăng deploy, giao Claude thực hiện ([[open-questions]] #79).
- CR cấp OS: [[2026-12-02-aiqc-1.0.1-lab-vm]], duyệt 02/12 10:14, kèm rev2–rev5. **Xong 03/12.**
- CR deploy app + DB: [[2026-12-02-aiqc-1.0.1-lab-deploy]] (CR-LAB-AIQC), duyệt 03/12 08:09, kèm rev2 (09:19). **Xong 03/12 10:59.** Việc còn mở ghi trong CR.
- Rà LAB: [[2026-12-02-vsphere-LAB-aiqc-labtest]].
- Đánh giá gói release: [[2026-12-01-danh-gia-aiqc-1.0.1-labtest]].
- Kế hoạch UAT VTB [[2026-12-01-aiqc-1.0.1-vtb-uat]] (Đăng chốt 01/12) **tạm dừng**, giữ lại cho pha sau.

## Tổng quan
| Thuộc tính | Giá trị | Nguồn |
|---|---|---|
| Vai trò | QC cuộc gọi bằng AI cho 3 nguồn: file ghi âm (Recorded Call), cuộc gọi trực tiếp (Live Call qua SIPREC) và agent assist | Email anh Kiệt 30/11; Guide_Install_AIQC |
| Phiên bản | 1.0.1, gói `aiqc-1.0.1-linux-x64.tar.gz` (thực chất là source, build trên server). Bản cài ở LAB là gói Sang upload lại ngày 02/12: 20.561.978 byte, sha256 `c6aebc72…1273`, khác bản 30/11. CHANGELOG ghi là tag 1.0.1 cộng một bản vá, chưa có commit hash | Drive 30/11, 02/12; CR-LAB-AIQC "Nguồn" |
| Mô hình | Standalone gồm 1 App + 1 DB, không HA | Email anh Kiệt 30/11; Guide dòng 347 |
| OS / runtime (Guide) | Debian 12.8; .NET 10 SDK, Node.js 20.20.2, Redis 7.4.12, nginx; DB PostgreSQL 17.12 | Guide §2.1 |
| OS / runtime (LAB thực tế) | Debian 12.15, kernel 6.1.0-57. App: .NET SDK 10.0.404, Node v20.20.2, nginx 1.22.1, Redis 7.0.15 (gói Debian, không phải 7.4.12 như Guide). DB: PostgreSQL 17.12 (PGDG), data checksums on | CR-LAB-AIQC APP-7a, DB-1, DB-2 (kiểm 03/12) |
| Đường dẫn | `/opt/aiqc` (source), `/opt/aiqc-publish`, unit `aiqc.service`, BasePath `/ai-qc/`, backend 0.0.0.0:5050, log `/var/log/aiqc`, key `/var/lib/aiqc/keys`, `/var/lib/aiqc/qc-storage` | Guide dòng 428, 519, 719, 1146, 1176 |
| Đường dẫn (LAB, đã kiểm) | Như Guide. Thêm: chạy bằng user `aiqc` (uid 999); `appsettings.json` thật ở `/opt/aiqc-publish` (`aiqc:aiqc 600`); Playwright Chromium ở `/opt/aiqc-browsers`; gói, script và backup cấu hình ở `/root/aiqc-release/1.0.1/`. Log app ghi giờ **UTC** | CR-LAB-AIQC APP-7a, APP-7b, APP-11a |
| Sizing prod | App 8 vCPU / 12 GB / 80 GB + 500 GB (ghi âm); DB 4 vCPU / 6 GB / 80 GB | Sheet "AIQC Sizing Firewall Rule" |
| Sizing lab/UAT | App 4 vCPU / 6 GB; DB và đĩa ghi âm chưa chốt | Email anh Kiệt 30/11 |
| Site | **LAB-Test** 172.23.90.0/24 tại [[FSG02]]: App 172.23.90.107, DB .108 trên host LAB 172.17.203.252 / Datastore-252 (**đã tạo 02/12**). UAT VTB ([[FHN01]], VLAN 245) để pha sau | Đăng xác nhận 2026-12-02; CR-LAB-VM |
| VM LAB-Test | **App** `LAB_AIQC_App01_172.23.90.107` (hostname `lab-aiqc-app01`): 4 vCPU / 8 GB, đĩa OS 60 GB + data 100 GB ở `/var/lib/aiqc/qc-storage`. **DB** `LAB_AIQC_DB01_172.23.90.108` (`lab-aiqc-db01`): 2 vCPU / 4 GB, OS 60 GB + data 60 GB ở `/var/lib/postgresql` (PostgreSQL 17.12, database `aiqc_db`, role `aiqc_user`). Chung: folder `BASE-AI CODE`, port group `Public_172.23.90.0`, Debian 12.15, kernel 6.1.0-57, gw .254, DNS / NTP 172.23.90.12 (chrony). SSH bằng `baseuser` / mật khẩu (có sudo), root không SSH được. App có nftables (xem "Kết nối mạng"); DB không có nftables. Snapshot trên cả 2 VM: `S0-base-20261202` (OS sạch) và `S1-aiqc-deployed-20261203` (đã cài app + DB, có Root, chưa có tenant; chụp khi VM tắt) | CR-LAB-VM, CR-LAB-AIQC APP-15 (kiểm 03/12) |
| Owner / liên hệ | anh Kiệt (AI Contact Center Manager); Sang (build, HDSD); PhuongLT (test); anh Minh (SSO) | Email, Drive |
| Triển khai | Đăng cấp OS ([[2026-12-02-aiqc-1.0.1-lab-vm]]). **Đăng deploy app**, giao Claude thực hiện theo [[2026-12-02-aiqc-1.0.1-lab-deploy]] (Đăng xác nhận 02/12 17:20, #79). Xong 03/12 10:59; riêng `deploy.sh` mất khoảng 31 phút, vì Internet LAB chậm | Email 02/12 11:03; Đăng xác nhận; CR-LAB-AIQC |

## Thành phần
| Thành phần | Chạy ở | Ghi chú |
|---|---|---|
| aiqc (.NET 10) + nginx + Redis | App VM | Web `/ai-qc/`, backend cổng 5050 |
| Playwright Chromium | App VM | Dùng cho web import, đặt ở `/opt/aiqc-browsers` |
| FreeSWITCH 1.11.3 + drachtio (SIPREC) | App VM | Chỉ cần khi dùng Live Call |
| aiqc-cucm (Java 17, JTAPI) | App VM | Tuỳ chọn; health check 127.0.0.1:8091 |
| PostgreSQL 17 | DB VM | Database `aiqc_db` |

## Phụ thuộc
- **AI cloud:** nguồn chưa thống nhất, xem đánh giá mục A2.
  - Tài liệu ghi: Google Gemini (STT + chấm điểm), Azure Speech (STT realtime), OpenRouter (AI Decision).
  - Sheet firewall ghi: OpenAI, Gemini, Vertex AI, Azure OpenAI.
- **Khác:**
  - SSO Cloud 3.2.1 (tuỳ chọn);
  - SMTP (`smtp.gmail.com:587` theo sheet);
  - VGW/CUBE gửi SIPREC;
  - CUCM CTI Manager cổng 2748 (JTAPI);
  - Prometheus / Grafana lấy `/metrics`.

## Kết nối mạng
Theo sheet "AIQC Sizing Firewall Rule" và Guide, **chưa xác minh**.

| Luồng | Cổng | Ghi chú |
|---|---|---|
| App → DB | TCP 5432 | |
| VGW → App | SIP UDP 5060 (Guide) hoặc 5080 (sheet); RTP UDP 16384–32768 | Live Call |
| App → VGW | RTP UDP 8000–65000 + SIP 5060 ("PortSip") | Chưa rõ dùng làm gì |
| App ↔ SSO | TCP 443 | |
| App → CUCM CTI Manager | TCP 2748 | Chỉ khi dùng CUCM |
| Prometheus → App | TCP 5050 `/metrics` | Sheet ghi ngược chiều (App → Grafana) |
| App → Internet | TCP 443 (AI cloud), 587 (SMTP) | Danh sách lúc cài chưa có |
| Proxy → App | `/ai-qc/` qua 443 (sheet) hoặc 80 (Guide) | |

**LAB-Test, đã kiểm 03/12** (CR-LAB-AIQC APP-8, APP-9, APP-13, APP-15, DB-8):

| Luồng | Cổng | Thực tế |
|---|---|---|
| Dải LAB / VPN → App | TCP 80 (nginx, site `aiqc`) | Mở, không lọc nguồn. `/ai-qc/` = 200. Swagger = 403 vì `TrustedProxyCidrs` = `127.0.0.1/32`. Đã gỡ site `default`; `client_max_body_size 100M` |
| Ngoài → App | TCP 5050 (Kestrel), 6379 (Redis) | Bị chặn bằng nftables (`iifname != "lo"` drop). Redis chỉ nghe 127.0.0.1 / ::1 |
| App → DB | TCP 5432 | `pg_hba` chỉ cho `aiqc_db` / `aiqc_user` từ 172.23.90.107/32, scram-sha-256. DB không có nftables (rev4 CR-LAB-VM), nên cả dải tới được cổng 5432 nhưng bị `pg_hba` chặn |
| App → 172.23.90.98 (DB dev trong file cấu hình mẫu) | mọi cổng | nftables reject; counter = 0 tới 03/12 |
| App → Internet | TCP 443 | Lúc build: 9 domain ở APP-1 (deb / security.debian.org, packages.microsoft.com, deb.nodesource.com, registry.npmjs.org, api.nuget.org, cdn.playwright.dev, playwright.download.prss.microsoft.com, generativelanguage.googleapis.com). Lúc chạy: Gemini. DB cần `apt.postgresql.org` lúc cài. Đường ra chậm, khoảng 5 Mbps (#154) |
| Dải LAB → 2 VM | TCP 22 | Mở, không lọc chiều vào (rev4 CR-LAB-VM). Đăng nhập bằng mật khẩu `baseuser` |

## Tích hợp AICC
**Quyết định (Đăng, 2026-12-03):** pha tới, nối AIQC LAB với AICC trên labtest.
Guide_Install **không mô tả** phần này. Nội dung dưới đây đọc từ source 1.0.1 (`CHANGELOG.md` mục 2026-11-17/18; `Backend/Services/Qc/Realtime/Aicc`, `.../Esl`), **chưa thử trên LAB**.

| Kênh | Chiều | Cách nối | Ghi chú |
|---|---|---|---|
| Recorded Call (batch) | App → máy chứa file ghi âm AICC | Ingestion Source SFTP / FTP | CHANGELOG có nguồn SFTP `aiccrec` lấy file AICC prod (28/10). Không cần CTI |
| Media Live Call | VGW/SBC trước AICC → App | SIPREC (UDP 5060, RTP 16384–32768), như Guide mục 11 | AICC (FreeSWITCH) không tự gửi SIPREC; leg ghi âm đi từ CUBE/SBC |
| CTI cách 1: webhook | AICC → App | AICC › Integrations › Webhooks gọi `POST api/qc/realtime/aicc/events`, header `X-Aiqc-Token` (token riêng mỗi tenant, lấy ở `GET api/qc/realtime/aicc/webhook`) | Map CHANNEL_ANSWER / HOLD / HANGUP_COMPLETE thành CTI event. Tenant cần khai AICC tenant slug |
| CTI cách 2: Event Socket | App → FreeSWITCH của AICC | ESL TCP 8021 (mặc định), khoá `Qc.Realtime.Esl.Host/Port/Password`, đặt qua `PUT api/qc/realtime/esl/connection` (Root/SuperAdmin) | **Một** switch AICC cho cả hệ thống AIQC. Không dùng FreeSWITCH của System Settings (đó là media gateway của chính AIQC). Mật khẩu ESL để Đăng nhập |
| Giao diện agent | Desktop AICC → App | Trang `/qc/live-calls/auto` (tự mở live call) và Agent Assist nhúng | Domain AICC phải có trong Allowed Domains |
| SSO | | SSO Center dùng chung hợp đồng với AICC | Tuỳ chọn |

**VM AICC trên LAB** (vCenter LAB, `90-Raw/lab-vcenter-vms-public90-2026-12-02.csv`, tất cả On; vai trò chỉ suy theo tên VM):
`LAB_AICC_app01` 172.23.90.202, `LAB_AICC_CTI` 172.23.90.190, `LAB_AICC_DB01` 172.23.90.203, `LAB_VGW_C8KV` 172.23.91.67, `LAB_R&D_AS_SBC` 172.23.90.124, `LAB_Siprec` 172.23.90.99 (CHANGELOG gọi .99 là CUBE lab của dev, tenant 23 AICC + 32 CUCM).

**AICC labtest, anh Kiệt xác nhận qua chat 09/12:** App = 172.23.90.202, DB = 172.23.90.203 (PostgreSQL 5432, database `voicebot_db`, user `voicebot_user`). Máy do bên anh Khôi cài, anh Kiệt không nắm hạ tầng. Có tài khoản SuperAdmin web. Credential được gửi plaintext, **không ghi vào vault** (#156).

**Theo tài liệu AICC** (`00-Inbox/AICC-Noibo2 _ Guide_Install_AICC.docx`, `AICC_Noibo2 _ CallCenter_AdminUser_Guide .docx`; chưa nạp, chưa kiểm trên .202):
- AICC Standalone: App (nginx 80 → .NET 10 cổng 5000, Redis local) + DB (PostgreSQL 17). **FreeSWITCH cài cùng máy App** (Install §3.1). Như vậy FreeSWITCH của AICC labtest nhiều khả năng ở .202 [SL].

**Khảo sát .202 ngày 10/12** (chi tiết ở [[AICC-LAB]]):
- AICC 1.0.11; FreeSWITCH 1.11.0 chạy cùng máy .202 (đã xác minh).
- ESL 8021: ACL đã cho cả dải 172.23.90.0/24, nên **.107 đọc ESL không cần sửa ACL**, chỉ cần mật khẩu ESL.
- Từ .202 gọi tới .107:80 được (`/ai-qc/` = 200), nên webhook về AIQC đi được.
- Ghi âm AICC (web 10/12 + khảo sát 11/12): Local Storage `/mnt/data/recordings/<tenant-slug>/YYYY/MM/DD/<uuid>.mp3`, MP3 stereo. Tenant LAB `test`. Đóng #161.
- Trunk đi qua VGW 10.189.70.13 và vCUBE 172.23.90.77. Máy .77 hiện đã gửi SIPREC sang SRS lab của dev.
- **AIQC .107 mới cài pha L1, chưa có drachtio / siprec / FreeSWITCH.** Muốn Live Call thì phải cài thêm pha L2 (Guide mục 11) bằng một CR riêng.

**Chỗ lưu ghi âm trong AIQC** (source 1.0.1, `QcConstants.cs`; cả hai khai ở System Settings → AIQC Recording, dùng chung cho mọi tenant):
- `Qc.StoragePath` ("Recording storage path", mặc định `/var/lib/aiqc/qc-storage`): thư mục AIQC **tự ghi** file upload, file kéo về từ nguồn ingestion và bản đã che. Trên LAB, thư mục này là đĩa data 100 GB.
- `Qc.Realtime.FsRecordingPath` ("Recording path", mặc định `/var/lib/freeswitch/recordings`): nơi FreeSWITCH **của AIQC** ghi cuộc gọi SIPREC, theo dạng `<root>/aiqc/<slug>/<ngày>/`. Chỉ dùng ở pha L2.
- Không setting nào trỏ tới kho ghi âm của AICC. Muốn lấy file của AICC phải tạo Ingestion Source. Các loại có sẵn: `ftp`, `sftp`, `s3`, `external_recording_api`, `genesys_cloud`; không có loại riêng cho AICC. Khi tạo source phải khai host + path phía AICC (#161).
- ESL của FreeSWITCH AICC: theo tài liệu, ACL `event_socket_acl` chỉ nên cho IP App và localhost (§3.1.5, §4.5.1). **Trên LAB, ACL đã cho cả 172.23.90.0/24** (khảo sát 10/12), nên không cần sửa ACL. Ở môi trường khác thì phải thêm IP AIQC vào ACL, và đó là change trên AICC.
- SIP profile: internal 5060 (agent WebRTC, WSS 7443), external 5080 (trunk) (§4.5.4–4.5.5). Ghi âm ở `/data/recordings` (thư mục share được mount, §3.1.9, §4.5.3); bật theo máy nhánh (Admin §19.1).
- Webhook AICC: Call Management → Webhook, có Delivery Logs. Admin Guide §20.3 liệt kê event `outbound.initiated`, `inbound.connecting`, `call.talking`, `agent.answered`, `call.hangup`. Danh sách này **đã cũ**: form tạo webhook trên AICC 1.0.11 LAB (10/12) dùng đúng tên FreeSWITCH (`CHANNEL_ANSWER`, `CHANNEL_HOLD`, `CHANNEL_HANGUP_COMPLETE`, `CHANNEL_OUTGOING`…) và có thêm `RECORDING_READY`. Còn phải thử tên trường payload (#155).
- Nguồn SFTP/FTP/S3 của AIQC đọc được thư mục theo ngày `{yyyy}/{MM}/{dd}` (CHANGELOG 2026-10-20), khớp cấu trúc thư mục ghi âm AICC. Thông tin cuộc gọi (agent, số gọi…) AIQC lấy từ **file metadata `.xlsx`/`.csv`** cùng nguồn (CHANGELOG 2026-10-19). AICC không sinh file này: tên file ghi âm chỉ là UUID [SL: chưa biết AIQC có tự lấy metadata từ AICC theo UUID không].

## Vận hành
- **Backup:**
  - Theo Guide §16: cron chạy `pg_dump` từ máy App. Cần sửa `pipefail`.
  - Backup cấu hình + `/var/lib/aiqc/keys` là bắt buộc.
  - Ghi âm chưa có kế hoạch backup.
- **Backup ở LAB (03/12):**
  - DB: chạy ngay trên máy DB, không chạy từ App như Guide. Script `/usr/local/sbin/aiqc-pgdump.sh`, cron `/etc/cron.d/aiqc-pgdump` lúc 02:00, giữ 7 bản ở `/var/backups/aiqc` (đĩa OS), log `backup.log`. Bản dump có Root: `aiqc_db_20261203-105035.dump`. Restore thử đạt (DB-10), nhưng mới làm trên DB gần rỗng.
  - App: `/root/aiqc-release/1.0.1/aiqc-config-20261203-1051.tar.gz` (quyền 600) gồm `appsettings.json`, `keys/`, site nginx `aiqc`, `nftables.conf`.
  - **Chưa có bản ngoài máy** ([[risk-register]] R-008). `Encryption:Key`: Đăng tự lưu vào password manager.
- **Snapshot:** `S0-base-20261202` và `S1-aiqc-deployed-20261203` trên cả 2 VM. Xoá khi xong lab, qua change riêng.
- **Monitoring:** Prometheus `/metrics` (tuỳ chọn).
- **Runbook:** chưa có. Nguồn để viết `60-Runbooks/aiqc-install.md`: [[2026-12-02-aiqc-1.0.1-lab-deploy]].

## Rủi ro đã biết
- Không HA. Ghi âm nằm trên đĩa của App VM.
- Ghi âm / transcript được gửi ra AI cloud nước ngoài.
- Cấu hình mẫu trỏ tới DB dev 172.23.90.98 và dùng key cố định. Máy .98 là VM `LAB_ViCall` (Debian 10, Notes "kietct"), **đang chạy** trong LAB, cùng L2 với VM lab mới (xác minh live 02/12).
- Cấu hình mặc định mở quá rộng: `TrustedProxyCidrs`, backend 0.0.0.0:5050, endpoint không xác thực. Ở LAB đã thu hẹp `TrustedProxyCidrs` và chặn 5050 / 6379 bằng nftables.
- Rủi ro Đăng chấp nhận cho LAB (CR-LAB-AIQC, câu 11 và rev2):
  - tiền tố `ENC:` chỉ làm rối, vì key nằm cùng file;
  - Node 20 đã hết hỗ trợ;
  - Redis `protected-mode no` (chỉ nghe localhost);
  - App↔DB không bắt buộc TLS;
  - mật khẩu `aiqc_user` không theo quy định độ dài.

## Cần xác minh
- [[open-questions]] #48–#56 (#50 đã trả lời 02/12), #73–#76, #154–#156, #161.

## Lịch sử
- 2026-11-30: anh Kiệt gửi release 1.0.1; anh Phong giao Đăng review và triển khai labtest.
- 2026-12-01: tạo note; review gói release ([[2026-12-01-danh-gia-aiqc-1.0.1-labtest]]).
- 2026-12-01: Đăng chốt đổi đích từ LAB-Test sang UAT VTB; lập kế hoạch [[2026-12-01-aiqc-1.0.1-vtb-uat]].
- 2026-12-02: anh Phong email (08:26) nhờ Đăng cấp OS cho labtest, anh Phong tự triển khai AIQC. Đăng xác nhận quay lại **LAB-Test**, tạm dừng kế hoạch UAT VTB. Rà vCenter LAB, đề xuất host .252 / Datastore-252, template `debian12.8`, IP .107 / .108: [[2026-12-02-vsphere-LAB-aiqc-labtest]]. CR cấp OS: [[2026-12-02-aiqc-1.0.1-lab-vm]], duyệt 10:14; đã tạo 2 VM (bước 0–2). 11:03 Đăng trả lời email anh Phong: Đăng đang deploy AIQC trên labtest, sẽ báo lại sau khi deploy và test. Đăng yêu cầu SSH đăng nhập bằng mật khẩu (CR rev2). Template `debian12.8` thực chất là Debian 12.11, dựng từ VM UAT `record-fsw` (#74).
- 2026-12-03: deploy AIQC 1.0.1 lên LAB-Test, pha L1, theo [[2026-12-02-aiqc-1.0.1-lab-deploy]] (duyệt 08:09, rev2 09:19, chạy 08:26–10:59). Claude dán lệnh vào console qua VMware Workstation; Đăng tự nhập mật khẩu DB và tạo Root qua SSH tunnel. `deploy.sh` mất khoảng 31 phút, trong đó `dotnet restore` mất 15,4 phút vì Internet LAB chậm. Đã chụp S1 cho cả 2 VM. Đóng luôn [[2026-12-02-aiqc-1.0.1-lab-vm]] (bước 9).
- 2026-12-03: Đăng chốt pha tới nối AIQC LAB với AICC labtest. Ghi cách nối theo source ở mục "Tích hợp AICC".
- 2026-12-09: anh Kiệt xác nhận AICC labtest là .202 (App) và .203 (DB). Đối chiếu với tài liệu AICC trong `00-Inbox`. Mở #155 (định dạng webhook) và #156 (credential plaintext).
- 2026-12-10: khảo sát chỉ đọc AICC .202, tạo [[AICC-LAB]]; mở #161.
