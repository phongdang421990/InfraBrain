---
type: design
status: draft
updated: 2026-12-04
tags: [design, wfm, vietinbank, uat, review, app-ops]
---
# AI-WFM: review "Hướng dẫn triển khai tổng thể AI-WFM" bản 1.0 (app-ops)

Liên quan: [[WFM]] · [[2026-12-03-wfm-uat-vtb]] (CR-WFM-VM) · [[2026-12-04-wfm-uat-vtb-app]] (CR-WFM-APP) · [[VietinBank]] · [[FHN01]] · [[open-questions]] #115–#122, #134–#142.

- **Nguồn:**
  - Lúc 04/12 11:08, anh Thanh (Nguyễn Chí Thanh, Director) trả lời email Đăng gửi lúc 10:28, gửi link tài liệu trong thread "V/v triển khai WFM trên môi trường UAT VTB !". Tài liệu là một artifact trên claude.ai.
  - Đăng lưu thành file `.md`, thả vào `00-Inbox/` lúc 11:18.
  - File đã chuyển sang `90-Raw/ingested/2026-12-04/Hướng dẫn triển khai tổng thể AI-WFM.md`: 727 dòng, 47.698 byte, sha256 `9b6bfff95877bce2c188c44092ba5750cfbcb5e5d2d4b9d88aa1173ee7887927`.
  - Link trong email có khoá chia sẻ (`sk=`), nên không chép vào vault.
- **Tài liệu:**
  - Ghi "Bản 1.0 · 04/12/2026"; viết cho DevOps, đội Triển khai và IT của khách hàng; môi trường đích **Production**, kết nối PCCE 12.6 [TL L9].
  - Không có phần nào riêng cho UAT, ngoài khung Standalone ở L113–118.
  - Ảnh minh hoạ (`img/*.png`) không có trong file `.md`.
- **Phạm vi review:** ngày 04/12 (UTC+7), chỉ đọc. Ngoài tài liệu, có kiểm thêm 2 việc:
  - từ máy trạm VPN 10.69.68.8, đọc chứng chỉ TLS của Finesse UAT ở cổng 8445 và 5223 bằng `openssl s_client`;
  - đọc thread Gmail.
- **Ký hiệu:**
  - **[TL Lxxx]**: tài liệu ghi, kèm số dòng của file `.md`.
  - **[SL]**: suy luận.
  - **[KTC]**: kiến thức chung, cần xác minh.
  - **[CH]**: câu hỏi cho dev.
  - **[Live]**: đã kiểm trực tiếp.
- **Secret:**
  - Tài liệu không có mật khẩu, khoá hay token thật. Mọi giá trị là placeholder (`<pw>`, `<khoá 1>`…).
  - Có 2 chỗ hướng dẫn đưa mật khẩu lên dòng lệnh (phát hiện #6).
- **Prompt injection:** không có chỉ dẫn nào nhắm vào AI hay agent.

## 0. Tóm tắt
- **Tài liệu trả lời gần hết G1 về *cách cài*:**
  - kiến trúc;
  - biến cấu hình;
  - khởi tạo DB và migrate;
  - tài khoản root, health endpoint;
  - cổng mạng;
  - XMPP qua 5223.
- **Còn thiếu *thứ để cài*:** tag phiên bản, quyền kéo image, script tạo DB.
- **VM `uat-wfm`:** đạt gần hết yêu cầu Standalone (bảng §2).
  - Đĩa là 80 + 200 GB, tài liệu ghi 100 + 300 GB. Mức lệch này đã được chấp nhận ở CR-WFM-VM §2.
  - Swap và đường tới registry chưa kiểm; sẽ kiểm ở bước P0 của CR-WFM-APP.
- **Proxy:** tài liệu viết cho Production, có load balancer đứng trước. Standalone phải thêm một reverse proxy trên VM để làm TLS và chia đường dẫn. Compose mẫu còn publish cổng API ra mọi interface (phát hiện #4), và mẫu HAProxy thiếu luật đưa `/health` vào API (phát hiện #16).
- **Kế hoạch:** đã viết thành [[2026-12-04-wfm-uat-vtb-app]] (CR-WFM-APP rev 3, trình duyệt pha P ngày 04/12), chia 3 pha:
  - **P**, chuẩn bị nền: làm được ngay;
  - **A**, cài WFM: chờ dev;
  - **B**, nối PCCE UAT: chờ tài khoản.

## 1. Phát hiện quan trọng
| # | Mức | Phát hiện | Nguồn | Xử lý ở UAT |
|---|---|---|---|---|
| 1 | **Cao, chặn** | **Chưa có bản để cài.**<br>• Code cho Production nằm ở 3 nhánh **chưa hợp** vào `develop`: BE `chore/net10`, `chore/prod-ops`; FE `chore/prod-hardening-fe`.<br>• `develop` vẫn là .NET 8.<br>• DevOps chỉ được triển khai image có tag, hoặc theo mã commit; không theo tên nhánh. | [TL L23, L174–179] | Dev chốt tag (hoặc commit SHA) cho UAT [CH #134] |
| 2 | **Cao, chặn** | **Chưa có image để kéo** (kiểm GitLab 04/12).<br>• Tài liệu tả CI build image bằng kaniko và đẩy vào registry GitLab. CI thật (template `Template-CI/ai-wfm`) chỉ chạy trên `develop`, deploy Lab bằng systemd và file tĩnh, không build image.<br>• Container Registry của kho BE và FE trả 404, tức chưa bật.<br>• Chưa có tag nào; MR bản Production còn Draft.<br>• Tên kho FE đã rõ: `basebs-fe-ai-wfm`.<br>• Dockerfile FE mặc định `RUNTIME_CONFIG=false`, trái với ý "một image cho mọi môi trường" ở L186. | [TL L166, L183, L186, L192–195]; GitLab 04/12 | • Build image từ Dockerfile của 2 kho theo commit dev xác nhận, `docker save` kèm sha256, nạp vào VM theo A1 cách 2. FE build với `--build-arg RUNTIME_CONFIG=true`.<br>• Hoặc DevOps thêm job build image và registry (BaseBS có `registry.smbbasebs.com:5000`) [CH #135]<br>• **Chiều 04/12, Đăng chốt:** tự dựng ngay trên VM (CR-WFM-APP rev 3, P8) |
| 3 | **Cao, chặn** | **Chưa có script tạo DB.**<br>• Script tạo role và database `00_create_role_and_databases.sql` nằm ở repo DB, chưa có trong tay.<br>• Cách khác: cấp `CREATEDB` cho `wfm_app` để `migrate` tự tạo DB. Nhưng chưa biết migration có tạo extension cần quyền superuser không.<br>• GitLab 04/12: repo DB chưa có tag; script nằm ở `develop`, đồng bộ từ BE `develop`. | [TL L168, L262–272]; GitLab 04/12 | Xin file theo đúng tag, hoặc Đăng tải zip repo DB như đã làm với uCRM [CH #136] |
| 4 | **Cao** | **Compose mẫu mở cổng API ra ngoài.**<br>• Compose mẫu không có proxy, và publish API `8080:8080`, FE `80:8080` ra mọi interface.<br>• TLS và chia đường dẫn là việc của load balancer (§12), mà Standalone không có load balancer.<br>• Trên VM này, cổng publish của Docker không đi qua nftables (CR-WFM-VM, khối F).<br>• Hệ quả: 42 VM trong VLAN 245 vào thẳng được API bằng HTTP, kể cả `/health` và `/webhook`. | [TL L431–447, L461–468]; [[2026-12-03-wfm-uat-vtb]] khối F | • Thêm HAProxy theo mẫu L472–494, chỉ publish 80/443 của HAProxy.<br>• API, FE, PostgreSQL, Redis không publish |
| 5 | **Cao** | **Comment cuối dòng trong file env.**<br>• Mẫu `wfm.env` có comment cuối dòng, ví dụ `Hangfire__Server__Enabled=true   # false cho…`, `ShardSecrets__local=<pw>   # …`.<br>• Compose bỏ phần comment đó. Còn `docker run --env-file`, lệnh dùng để migrate ở L408 và L419, giữ cả đoạn comment trong giá trị [KTC].<br>• Hệ quả: cùng một file cho ra 2 giá trị khác nhau, lúc migrate và lúc chạy. | [TL L329, L352–355, L408, L419] | • File env của UAT không có comment cuối dòng.<br>• Migrate chạy bằng `docker compose run`, đọc env giống lúc chạy [CH #140] |
| 6 | TB | **Mật khẩu nằm trên dòng lệnh:**<br>• `export WFM_SEED_ROOT_PASSWORD='…'`;<br>• `curl -d '{"Password":"…"}'`.<br>Cả hai bị lưu vào lịch sử shell; lệnh `curl` còn hiện trong danh sách tiến trình. | [TL L407, L514–515] | • Đăng gõ mật khẩu root ở dấu nhắc `read -rs`.<br>• Kiểm đăng nhập root bằng trình duyệt; Đăng tự làm |
| 7 | TB | **WAL có thể làm đầy đĩa.** Bật `archive_mode = on` mà chưa có `archive_command` hay pgBackRest thì PostgreSQL giữ WAL lại chờ archive, `pg_wal` phình dần tới đầy đĩa [KTC]. | [TL L247–248] | • UAT không bật.<br>• PROD bật cùng lúc với pgBackRest |
| 8 | TB | **Tham số bộ nhớ chưa hợp Standalone.**<br>• `shared_buffers=8GB` và `effective_cache_size=20GB` là cho máy DB 32 GB chạy riêng.<br>• Standalone dùng chung RAM với API và worker (ML.NET, OR-Tools). | [TL L239–243] | UAT dùng 6 GB và 16 GB [SL] |
| 9 | TB | **Chứng chỉ của HDS và Finesse.** Mặc định ứng dụng không tin chứng chỉ tự ký của HDS và Finesse.<br>**[Live 04/12]** Finesse UAT (cổng 8445 và 5223):<br>• chứng chỉ `CN=uat-finesse.pcce3uat.com`, hết hạn 11/07/2027;<br>• do CA nội bộ **`pcce3uat-UAT-AD-CA`** cấp; CA này hết hạn 24/02/2030;<br>• fingerprint SHA-256 của CA: `A8:FC:DE:E9:62:FA:97:6C:FF:23:48:24:84:11:6D:B6:97:04:E1:A7:30:CC:F1:C1:4D:09:6E:C6:13:E7:82:99`;<br>• server gửi kèm CA trong chuỗi chứng chỉ.<br>Chứng chỉ của HDS chưa kiểm được, vì TLS của SQL Server nằm bên trong giao thức TDS. | [TL L578, L591]; `openssl s_client` 04/12 | • Cho container tin CA UAT; không bật `TrustServerCertificate` cho Finesse.<br>• Fingerprint phải được đối chiếu trên AD UAT [#141].<br>• HDS: thử ở pha B; lỗi TLS thì mới xin duyệt bật `TrustServerCertificate` |
| 10 | TB | **ForwardedHeaders ở Standalone, tài liệu nói ngược nhau.**<br>• L370: client gọi thẳng API thì đặt `ForwardedHeaders__DirectClients=true`.<br>• L688: cấm bật biến này để "cho qua" guard.<br>• Ngoài ra, nếu proxy chạy trong Docker thì IP của proxy đổi mỗi lần tạo lại container. | [TL L370, L674, L688] | • Gán IP cố định 172.19.10.10 cho HAProxy, khai báo IP này trong `KnownProxies`.<br>• Hỏi dev biến này có nhận CIDR không (L674 ghi "IP/CIDR") [CH #138] |
| 11 | TB | **SSO.**<br>• L46 ghi "Khách hàng này dùng SSO".<br>• Với IdP doanh nghiệp (AD FS…), dev còn phải làm ánh xạ claim, ước 3–5 ngày. Phần này hiện chưa có. | [TL L46, L607] | • UAT đăng nhập bằng mật khẩu trước.<br>• Đăng đã hỏi "Ở UAT có cần SSO" trong email 04/12 10:28, chưa có trả lời |
| 12 | TB | **XMPP Finesse.** Tài liệu ghi: STARTTLS ở cổng 5222, "hoặc TLS ngay từ đầu cổng 5223 với bản Finesse mới". Vậy **#116 đã có câu trả lời** từ tài liệu. | [TL L144, L582] | • Cấu hình 5223, vì Finesse UAT đóng 5222.<br>• Vẫn phải thử thật ở pha B |
| 13 | Thấp | **`docker login` lưu thông tin đăng nhập không mã hoá.** Thông tin nằm dạng base64 trong `/root/.docker/config.json` [KTC]. | [TL L218] | Dùng deploy token chỉ đọc; `docker logout` ngay sau khi pull |
| 14 | Thấp | **Mount NFS mất sau reboot.** Lệnh mount NFS không ghi vào fstab. | [TL L227–229] | Standalone dùng thư mục local `/data/wfm/config_trains`, `chown 1654` |
| 15 | Thấp | **Các mẫu chưa chạy thử.** Tài liệu tự ghi: Compose, HAProxy, Patroni và Sentinel chỉ là mẫu, chưa chạy thử trên hạ tầng của khách hàng. | [TL L428, L728] | Coi UAT là lần chạy thử đầu tiên; ghi lại mọi chỗ phải sửa |
| 16 | TB | **Mẫu HAProxy thiếu luật cho `/health`.**<br>• Bảng §12 ghi `/api/…`, `/health…` vào API.<br>• Mẫu HAProxy chỉ có `/api/`, `/hubs/` và các đường dẫn `/<module>/api/`.<br>• Chép y nguyên thì `/health` rơi vào FE: nginx trả trang SPA kèm 200, nên load balancer và giám sát luôn thấy "khoẻ" giả.<br>Phát hiện lúc kiểm chéo CR-WFM-APP rev 1 (04/12). | [TL L466, L477–478] | • Thêm `use_backend be_api if is_health`.<br>• Kiểm header `X-Trace-Id`: API gắn, FE không có [CH #140] |
| 17 | **Cao** | **Gitleaks báo có secret trong source BE.**<br>• Pipeline `develop` mới nhất (#77080) fail ở `scan-gitleak` ("Secret(s) were detected in the current source") và `scan-code`.<br>• 15 pipeline `develop` gần nhất đều fail.<br>• Nhánh `chore/prod-ops` chứa toàn bộ `develop`, nên mang theo.<br>Phát hiện lúc đọc GitLab ngày 04/12; Claude không mở log để xem secret. | GitLab `ai-wfm/basebs-be-ai-wfm` | Dev xem kết quả gitleaks. Secret thật thì gỡ khỏi source và đổi trước khi build bản UAT [CH #145] |

## 2. Yêu cầu Standalone so với VM `uat-wfm`
| Yêu cầu (tài liệu) | VM thực tế (CR-WFM-VM, kiểm 03–04/12) | Đánh giá |
|---|---|---|
| 8 vCPU / 32 GB [L115] | 8 vCPU / 32 GB | Đạt |
| 400 GB SSD: 100 GB OS + 300 GB dữ liệu [L115] | 80 + 200 GB Thin, trên RAID1 SSD local | Lệch, đã chấp nhận (CR-WFM-VM §2: datastore chỉ 439 GB, dữ liệu UAT nhỏ) |
| Ubuntu 24.04 LTS hoặc RHEL 9, cập nhật bảo mật [L116, L205] | Ubuntu 24.04.5, kernel 6.8.0-151, đã vá ngày 03/12 | Đạt |
| Docker Engine và Compose [L116, L210–217] | Docker 29.10.1, Compose v5.8.1 | Đạt |
| Giới hạn log container 50 MB × 5 file [L221] | `daemon.json` đã có từ CR-WFM-VM | Đạt |
| Docker data-root còn trống ≥ 30 GB [L206] | `/data/docker`; `/data` còn 186 GB | Đạt |
| Đồng bộ giờ về NTP của khách hàng [L152, L207] | systemd-timesyncd lấy giờ từ AD UAT .20, đã đồng bộ | Đạt (dùng timesyncd thay chrony) |
| Múi giờ UTC hoặc Asia/Ho_Chi_Minh [L152] | Asia/Ho_Chi_Minh | Đạt |
| Tắt swap hoặc `vm.swappiness=1`, vì DB chạy cùng máy [L208] | Chưa kiểm | Kiểm ở bước P0 |
| Firewall của host chỉ mở đúng cổng [L208] | nftables: SSH (22) chỉ từ 10.69.68.0/24; mở 80/443 | Đạt. Riêng cổng Docker publish không đi qua bảng này (phát hiện #4) |
| Image chỉ chạy trên linux-x64 [L197] | x86_64 | Đạt |
| Tới HDS 1433 và Finesse 8445, 5222 (hoặc 5223) [L143–144] | Bước 7 của CR-WFM-VM: `HDS_OK`, `FINESSE_REST_OK`, `FINESSE_XMPP_TLS_OK` | Cổng đạt; còn thiếu tài khoản (G4) |
| Tới registry và Git qua 443 [L146] | Chưa kiểm | Kiểm ở bước P0 |
| Tới SMTP, IdP, `fcm.googleapis.com` [L145] | VLAN 245 ra Internet trực tiếp (#58). SMTP và IdP chưa rõ | Chờ G4 |
| Tên miền và chứng chỉ TLS đủ chuỗi tin cậy [L153] | Dự kiến `uat-wfm.pcce3uat.com`; đã có CA UAT | Pha P dùng chứng chỉ tạm; pha B dùng chứng chỉ chính thức |
| Kho sao lưu ngoài máy ≥ 1 TB [L117] | Chưa có (#120) | Thiếu; rủi ro chấp nhận cho UAT |

## 3. Đề xuất cho UAT (Đăng chốt)
| # | Mục | Đề xuất | Lý do |
|---|---|---|---|
| D1 | `ASPNETCORE_ENVIRONMENT` | `Production` | L686 cấm mọi giá trị khác, vì sẽ mở Swagger. Đặt `Production` thì UAT chạy cùng guard với PROD |
| D2 | Bố trí DB | 4 database: `W01`, `W02`, `W03`, `WFM_Hangfire` | Giống PROD [L252] |
| D3 | PostgreSQL 16 | Chạy container `postgres:16` trong network nội bộ. Dữ liệu ở `/data/wfm/pgdata`, bật data checksums | L236 cho phép. Gọn trong 1 file compose, không publish cổng |
| D4 | Redis | Chạy container `redis:7`, đặt mật khẩu, `appendonly yes` | L295 khuyên vẫn chạy Redis, để danh sách token đã thu hồi không mất khi restart |
| D5 | Proxy | Container HAProxy theo mẫu L472–494, **thêm luật đưa `/health*` vào API** (mẫu thiếu, bảng §12 có; phát hiện #16):<br>• TLS ở 443; cổng 80 chuyển sang 443; chỉ publish IPv4;<br>• `/health` chỉ mở cho dải admin;<br>• chặn `/swagger`, không phân biệt hoa thường;<br>• log không ghi query string | Cấu hình giống load balancer của PROD |
| D6 | Chứng chỉ | Xin chứng chỉ từ `pcce3uat-UAT-AD-CA` cho `uat-wfm.pcce3uat.com`; CSR sinh trên VM. Trong lúc chờ: dùng chứng chỉ tự ký 90 ngày, tắt HSTS | CA UAT đã cấp chứng chỉ cho Finesse (#119) |
| D7 | Đăng nhập và tính năng phụ | Đăng nhập bằng mật khẩu. Tắt SSO, Firebase, OpenTelemetry. SMTP cấu hình sau trên giao diện | L607, L596, L368 |
| D8 | Tích hợp | `Integration__Scan__Enabled` và `Integration__AgentState__Enabled` để `false` tới pha B | L354–355 |
| D9 | Tin CA UAT | Mount bundle (CA của hệ thống + CA UAT) vào `/etc/ssl/certs/ca-certificates.crt` của container API | Không phải bật `TrustServerCertificate=true` với Finesse |
| D10 | Sao lưu | `pg_dump` hằng ngày lúc 01:30 vào `/data/backup/wfm`, giữ 14 ngày, kiểm bằng `pg_restore -l` | L290–291. Bản ngoài host chờ #120 |

## 4. Câu hỏi cho dev (qua anh Thanh)
Đã ghi vào [[open-questions]] #134–#140:
1. Dùng tag (hoặc commit SHA) nào của BE và FE cho UAT? Đề xuất BE `c0922c44` (đỉnh `chore/prod-ops`, đã chứa `develop` và `chore/net10`), FE `39542d31` (đỉnh `chore/prod-hardening-fe`). (#134) **Đăng chốt 04/12:** dùng đúng 2 commit này, không chờ tag.
2. Image (#135): CI hiện không build image, registry GitLab chưa bật. Ai build image cho UAT? **Đăng chốt 04/12:** tự dựng trên VM (CR-WFM-APP rev 3, P8).
   - Dev build từ Dockerfile theo commit ở câu 1 (FE với `--build-arg RUNTIME_CONFIG=true`), gửi file `docker save` kèm sha256; hoặc
   - DevOps thêm job build image vào CI, đẩy lên registry (`registry.smbbasebs.com:5000`?) và cấp token chỉ đọc.
3. Gửi file `00_create_role_and_databases.sql` theo đúng tag. **Đã có (04/12):** lấy từ repo DB `c71fbec3`, thư mục `Script Khởi Tạo DB/`. Migration có tạo extension cần quyền superuser không? (#136)
4. `ShardSecrets__local` có phải là mật khẩu của `wfm_app` không? (#137)
5. `ForwardedHeaders__KnownProxies` có nhận CIDR không? Với Standalone có proxy nội bộ thì nên khai báo thế nào? (#138)
6. Khi tắt SSO, Firebase và Telemetry, guard có bắt buộc biến nào khác không? Đã có Redis thì có cần `Redis__SingleInstance` không? Gửi giúp `docs/cutover/config-inventory.md` theo đúng tag. (#139)
7. Xác nhận lỗi comment cuối dòng trong mẫu `wfm.env` (phát hiện #5) và sửa tài liệu. (#140)
8. Image BE có `curl` không? `HEALTHCHECK` của image chạy bằng lệnh gì? **Đã rõ từ Dockerfile (04/12):** có `curl`; `HEALTHCHECK` gọi `curl -fsS http://localhost:8080/health/live`.
9. Mẫu HAProxy (L472–494) thiếu luật đưa `/health…` vào API như bảng §12 (L466). Nhờ sửa tài liệu (gộp vào #140).
10. Gitleaks báo có secret trong source BE `develop` (pipeline #77080). Là secret thật hay báo nhầm? Nếu thật, gỡ và đổi trước khi build bản UAT. (#145)
11. Trả lời câu hỏi trong MR FE !65: pipeline Lab deploy FE dạng file tĩnh qua nginx systemd (template `ai-wfm-fe.yml`), không qua Dockerfile. Vì vậy header bảo mật trong `docker/wfm-security-headers.inc.template` không có tác dụng trên Lab.

## 5. Ghi cho WFM PROD (#122)
- **Quy mô HA:** 7 VM, tổng 38 vCPU, 108 GB RAM, khoảng 1,3 TB SSD. Hai bản cùng tầng phải nằm trên 2 host vật lý khác nhau [L120–127].
- **Bổ sung so với tài liệu sizing** [L129–133]:
  - thư mục NFS dùng chung cho `config_trains`, ghi được bởi uid 1654;
  - không dùng PgBouncer ở chế độ transaction;
  - HDS phải dùng tên DNS chuyển được sang HDS-B.
- **Còn chưa có:**
  - kiểm thử failover cho Redis Sentinel [L303];
  - hạn lưu dữ liệu cho sự kiện cuộc gọi và trạng thái agent; tài liệu đề xuất 3 năm [L633];
  - cơ chế bù dữ liệu: trong lúc WFM ngừng, trạng thái agent bị mất [L111, L591].
- **`archive_mode`:** chỉ bật cùng pgBackRest (phát hiện #7).
- **Mạng:** port group `PCCE3-WFM` (VLAN 289) đã có sẵn ([[FHN01]]).
