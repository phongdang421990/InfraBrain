---
type: system
status: unverified
site: "[[FHN01]]"
customer: "[[VietinBank]]"
group: Contact Center
updated: 2026-12-11
tags: [system, wfm, pcce, contact-center, vietinbank, uat]
---
# AI-WFM (Workforce Management)

AI-WFM là hệ thống quản lý nhân lực cho contact center, gồm các chức năng:
- dự báo khối lượng cuộc gọi;
- tính số agent cần;
- xếp lịch làm việc;
- xử lý yêu cầu của agent (nghỉ, đổi ca, làm thêm giờ);
- theo dõi tuân thủ lịch theo thời gian thực;
- báo cáo.

WFM **không nằm trên luồng thoại**, chỉ đọc dữ liệu từ PCCE: lịch sử cuộc gọi từ HDS, trạng thái agent từ Finesse.

**Trạng thái ngày 05/12:** đang triển khai UAT cho VTB.
- VM `uat-wfm` đã xong, theo CR-WFM-VM ([[2026-12-03-wfm-uat-vtb]]).
- Ứng dụng chạy từ 05/12 11:36 (A4: `api` healthy, `web` up; 1 shard `local`, chưa có tenant). CR-WFM-APP rev 3 ([[2026-12-04-wfm-uat-vtb-app]]): pha P duyệt 04/12 ~17:12, đã chạy xong 04–05/12 (PostgreSQL, Redis, HAProxy và image WFM), xong cả P4b lúc 05/12 10:22 (CA UAT cho container `api`). Pha A: Đăng duyệt 05/12 ~10:33 (rev 3.1 sửa A1 duyệt ~11:20; rev 3.2 thêm A5a duyệt ~12:10), **xong 05/12 14:23** (A6 sao lưu hằng ngày 01:30 vào `/data/backup/wfm`; A7 reboot, stack tự lên đủ); A0 xong 10:36 (snapshot `S1-pre-app-20261205`, nằm dưới S0); A1–A4 đạt tới 11:37; A5 phần máy trạm đạt 11:38. Cảnh báo DataProtection: [[open-questions]] #147. A5 trên VM (11:53) chưa đạt: FE không đăng nhập được vì script `40-wfm-runtime-env.sh` trong image FE không điền cấu hình (BusyBox `grep` không có `--include`; `sed -i` không ghi được trong thư mục của root), bundle còn nguyên placeholder `__BASEBS_APP_*__` ([[open-questions]] #148). Rev 3.2 thêm A5a: mount bản script đã sửa (`/opt/wfm/web/40-wfm-runtime-env.sh`), tạo lại riêng `web`; Đăng duyệt ~12:10, đạt 12:11. Đăng nhập root đạt 12:20. Trang `/root/login` gọi một API BE không có → 502 vô hại ([[open-questions]] #149).
- Chứng chỉ HTTPS (B1, 06/12 18:01): `CN = uat-wfm.pcce3uat.com`, SAN cùng tên, do `pcce3uat-UAT-AD-CA` (thumbprint `3469BBA7…D56A`) cấp, template Web Server, hết hạn **05/12/2028**, SHA-256 `F0:9F:DB:E7…94:0B`; khoá giữ nguyên từ P4a. Bản tự ký cũ ở `/opt/wfm/certs/wfm.pem.selfsigned.bak`. CDP/AIA chỉ dạng LDAP. Còn một chứng chỉ template User cấp nhầm từ cùng khoá (UPN Administrator, serial `5300…002A`), chờ thu hồi ([[2026-12-04-wfm-uat-vtb-app]] Việc còn mở). Đăng xác nhận 06/12: chỉ nối PCCE UAT, không nối PCCE3 PROD (G0 đóng); Đăng tự làm phần Triển khai (#142); người dùng UAT là khách hàng VTB (#121). DNS (B2, 06/12 18:44): `uat-wfm.pcce3uat.com` A `172.31.245.120` và PTR trên DNS UAT `uat-ad` (TTL 3600); máy dùng DNS UAT không cần sửa file hosts.
- Review tài liệu triển khai: [[2026-12-04-wfm-review-huong-dan-trien-khai]].
- **Mô hình triển khai đã chốt (#146):** anh QuangBA (chat 04/12 14:37–14:41) muốn Đăng chỉ cấp VM, anh tự deploy code từ Git như Lab. Chiều 04/12, Đăng chốt tự cài theo tài liệu (Docker Standalone), lấy đúng commit tài liệu nêu, tự dựng image trên VM. Đăng sẽ báo anh QuangBA để tránh deploy chồng.

## Tổng quan
| Thuộc tính | Giá trị | Nguồn |
|---|---|---|
| Kiến trúc | **BE:** .NET 10, modular monolith 9 module. Cùng 1 image chạy 3 vai: API, worker Hangfire, lệnh `migrate`.<br>**FE:** React build thành file tĩnh, nginx phục vụ.<br>**Dữ liệu:** PostgreSQL 16.<br>**Cache:** Redis 7 hoặc Valkey, dùng cho cache, thu hồi token, khoá, SignalR backplane | HD §2 |
| Kho mã | GitLab `gitlab.smbbasebs.com`, group `ai-wfm`:<br>• `basebs-be-ai-wfm` (BE: API, worker, lệnh `migrate`)<br>• `basebs-fe-ai-wfm` (FE; project ID 1024, private). HD chỉ ghi "kho FE cùng nhóm", nhưng lệnh mẫu L194 và L443 dùng đúng tên này<br>• `basebs-db-ai-wfm` (script SQL)<br>Thành viên group: `quangba` (Owner; khớp tên anh QuangBA, DevOps), `thanhnc` (Developer; suy luận là anh Thanh), `gitlab-runner` (Developer). Kho FE không có thành viên riêng<br>CI: template `Template-CI/ai-wfm` (`ai-wfm-be.yml`, `ai-wfm-fe.yml`). Mọi job chỉ chạy trên `develop` và deploy Lab; cấu hình Lab ở repo `config/ai-wfm/ai-wfm-be`, `config/ai-wfm/ai-wfm-fe` (nhánh `lab-test`) | HD §5; ảnh GitLab Admin Đăng gửi 04/12; GitLab 04/12 |
| Phiên bản | Bản Production cần các nhánh BE `chore/net10`, `chore/prod-ops` và FE `chore/prod-hardening-fe`. Tính đến 04/12 các nhánh này chưa hợp vào `develop` (`develop` vẫn là .NET 8). Chưa có tag phát hành; Ngân xác nhận chưa có bản release chính thức (chat 04/12 14:22).<br>**GitLab 04/12:** cả 3 kho chưa có tag; MR bản Production còn Draft (BE !65, !66; FE !65; của `thanhnc`). Đỉnh nhánh: BE `chore/prod-ops` = `c0922c44` (chứa toàn bộ `develop` và `chore/net10`); FE `chore/prod-hardening-fe` = `39542d31`<br>**Bản dùng cho UAT (Đăng chốt 04/12):** BE `c0922c44b069c3c559639510271d411da8957dcb`, FE `39542d31503b94b920414378cb85628d40b4c701`; script DB lấy từ repo DB `c71fbec31d5d24a695ffc68a6b3bed886f8bc2cd` | HD L23, §5.1; chat nội bộ 04/12; GitLab 04/12 |
| Image | • Chỉ chạy trên linux-x64 (ML.NET, OR-Tools)<br>• Chạy bằng uid 1654, cổng 8080<br>• `HEALTHCHECK` gọi `/health/live`<br>• FE: 1 image dùng cho mọi môi trường, cấu hình nạp lúc khởi động. Riêng Dockerfile FE mặc định `RUNTIME_CONFIG=false`, nên phải build với `--build-arg RUNTIME_CONFIG=true`<br>• Dockerfile BE: `dotnet/aspnet:10.0`, có `curl`; `HEALTHCHECK` gọi `curl -fsS http://localhost:8080/health/live`<br>• **Image UAT (dựng 05/12):** CI chỉ deploy Lab bằng systemd và file tĩnh, Container Registry chưa bật (#135), nên UAT tự dựng image trên `uat-wfm` từ source đúng commit (CR-WFM-APP P8b):<br>  – BE `localhost/ai-wfm/basebs-be-ai-wfm:uat-20261204`: ID `c85f4999…`, 470 MB, user `app` (uid 1654);<br>  – FE `localhost/ai-wfm/basebs-fe-ai-wfm:uat-20261204`: ID `370a5ec8…`, 55 MB, user 101;<br>  – mỗi image có label `org.opencontainers.image.revision` bằng commit<br>• Nguồn tải khi build: Docker Hub, MCR, NuGet, npm (`package-lock.json` chỉ trỏ `registry.npmjs.org`), apt. Repo không có `nuget.config`, `.npmrc` | HD §5.2–5.3; Dockerfile và CI trên GitLab 04/12; CR-WFM-APP P8b 05/12 |
| Mô hình | • **Standalone** (UAT, đào tạo, PoC): 1 VM 8 vCPU / 32 GB / 400 GB<br>• **HA** (PROD): 7 VM, tổng 38 vCPU / 108 GB / khoảng 1,3 TB | HD §4 |
| Dữ liệu | • 4 database: `W01` (root), `W02` (tenant), `W03` (thông báo), `WFM_Hangfire`<br>• Role ứng dụng `wfm_app`, không phải superuser<br>• Schema tạo bằng lệnh `migrate`, API không tự migrate | HD §2, §7, §10 |
| Đăng nhập | • Tenant: `/login`<br>• Root: `/root/login` (`root@wfm.local`, tạo bằng `migrate --bootstrap`)<br>• SSO qua OIDC là tuỳ chọn; IdP doanh nghiệp cần dev làm ánh xạ claim | HD §1, §14, §16 |
| Health | • `/health/live`: tiến trình còn chạy<br>• `/health/ready`: W01 và Redis trả lời<br>• `/health`: kiểm tất cả | HD §13 |
| Tích hợp | • HDS: SQL 1433, SQL login chỉ đọc<br>• Finesse: REST 8445; XMPP 5222 (STARTTLS) hoặc 5223 (TLS); cần tài khoản supervisor riêng<br>• SMTP 587/25<br>• IdP 443<br>• FCM 443 | HD §4, §15 |
| Liên hệ | • Anh Phong (Trần Hồng Phong, Head of Service Delivery): giao việc UAT ngày 02/12<br>• Anh Thanh (Nguyễn Chí Thanh, Director): gửi tài liệu triển khai ngày 04/12<br>• Anh QuangBA (`quangba`, DevOps): Owner group GitLab `ai-wfm`. Ngày 04/12: lúc 14:09 trả lời chưa biết source WFM là gì; lúc 14:37–14:41 nói Đăng chỉ cần cấp VM, anh deploy code từ Git, nhánh SI chỉ dùng khi on-premise<br>• Dev WFM: tài khoản GitLab `thanhnc`, tác giả các commit và MR bản Production (GitLab 04/12); suy luận là anh Thanh | Thread email "V/v triển khai WFM trên môi trường UAT VTB !"; ảnh GitLab Admin 04/12 |

"HD" ở cột Nguồn là "Hướng dẫn triển khai tổng thể AI-WFM" bản 1.0 (04/12/2026), file `90-Raw/ingested/2026-12-04/`.

## Instance
| Môi trường | Máy | Trạng thái |
|---|---|---|
| UAT VTB | VM `UAT_WFM_172.31.245.120` (hostname `uat-wfm`)<br>• [[FHN01]], host .26, VLAN 245<br>• Ubuntu 24.04.5, Docker 29.10.1 | • VM xong ngày 03–04/12.<br>• Pha P của CR-WFM-APP (04–05/12): PostgreSQL 16.16, Redis 7, HAProxy 3.2 chạy bằng Docker Compose ở `/opt/wfm`; đã dựng image WFM.<br>• Ứng dụng chưa chạy, chờ pha A |
| UAT VTB (bản 2, OL 8.10) | `UAT_WFM_App01_172.31.245.121` (`uat-wfm-app01`, 8 vCPU / 16 GB / 100 GB, host .26) và `UAT_WFM_DB01_172.31.245.122` (`uat-wfm-db01`, 8 vCPU / 32 GB / 100 + 400 GB, host .25)<br>• [[FHN01]], VLAN 245<br>• Oracle Linux 8.10 từ template | • Cấp xong 11/12 theo CR-WFM-UAT2-VM [[2026-12-11-wfm-uat-ol8-vm]], sizing theo tài liệu anh Thanh.<br>• Bàn giao anh QuangBA tự cài (PostgreSQL/Redis/.NET/nginx, mount đĩa 400 GB).<br>• Luồng từ app-01 tới GitLab, HDS, Finesse, db-01 đạt (11/12 15:55) |
| PROD VTB | Chưa có. Port group `PCCE3-WFM` (VLAN 289) đã dành sẵn. **Đăng chốt 11/12: mô hình B HA-ready** (pha 1 `db-01` .22 + `app-01` .24 trên SSD local; pha 2 thêm `db-02`, `app-02`, `witness-01`), [[2026-12-11-wfm-prod-ha-vs-standalone-duytan]] | [[open-questions]] #122, #166, #167 |

## Phụ thuộc (UAT)
- **PCCE UAT:**
  - HDS `uat-awds.pcce3uat.com` (.53), cổng 1433;
  - Finesse `uat-finesse.pcce3uat.com` (.56), cổng 8445 và 5223. Chứng chỉ của Finesse do `pcce3uat-UAT-AD-CA` cấp, kiểm ngày 04/12. CA này đã đối chiếu với bản gốc trên `uat-ad` ngày 05/12 (thumbprint `3469BBA7…D56A`).
  - Tích hợp đang chạy từ 08/12 (CR-WFM-APP B4–B5): PCCE đọc HDS `pcce_hds` bằng SQL login `wfmuser2`, quét 15 phút, `TrustServerCertificate=true` tạm thời; Finesse XMPP 5223 TLS bằng supervisor `svc_wfm_sup` (Agent ID `4260519`, giám sát team `5000`, `5001`, `5005`). **Ô tài khoản Finesse phải điền Login ID:** dùng tên thì REST đạt nhưng XMPP báo `not-authorized` (đã xác minh 08/12).
- 08/12/2026 (CR-WFM-APP B5c-U): kết nối Finesse dùng supervisor `80090` `ucrmv4_sup01` (team UCRMV4); 31 user team UCRMV4 trong nhóm `UCRMV4`, máy lẻ = Login ID. Mẫu nhập Excel của WFM không có cột máy lẻ và mật khẩu: máy lẻ phải sửa từng user; WFM tự sinh mật khẩu tạm, chỉ hiện 1 lần.
- 08/12/2026 (CR-WFM-APP B5c-V): ca tạo qua Cài đặt › Ca luôn lưu `IsActive=false` (form không có ô bật); lưới Lịch làm việc chỉ lấy ca `IsActive && !IsOvertime`, nên không gán được ca ("Không có ca hoặc ngày nghỉ nào có tên tắt này", mã `SD_20`). Lưu nhiều lần khi form còn giá trị mặc định sinh thêm biến thể con không tên. Mã trạng thái Finesse trong Tuân thủ có dạng `STATE` hoặc `STATE_reasoncode` (vd `NOT_READY_50002`) [SL]. Popover/dropdown của antd trên trang lịch và nhóm ca hiện lệch ra ngoài màn hình (toạ độ ~11000px) trên Chrome máy trạm.
- **AD UAT .20:** DNS và NTP. CA `pcce3uat-UAT-AD-CA` (fingerprint SHA-256 `A8:FC:…:82:99`) có thể đặt trên máy `UAT-AD`: suy luận từ tên mặc định của AD CS, chưa xác minh.
- **Nguồn image:**
  - image WFM: tự dựng trên VM từ source GitLab (CR-WFM-APP rev 3, P8). Lúc build cần Docker Hub, MCR, NuGet, npm, apt;
  - Docker Hub, cho `postgres`, `redis`, `haproxy`.

## Kết nối mạng (UAT, theo CR-WFM-APP)
| Từ → đến | Cổng | Ghi chú |
|---|---|---|
| Người dùng → .120 | 443 (80 chuyển sang 443) | Qua HAProxy. Chưa có policy cho người dùng (#121) |
| Admin VPN 10.69.68.0/24 → .120 | 22; đường dẫn `/health` | Chặn bằng nftables (SSH) và ACL của HAProxy (`/health`) |
| .120 → HDS .53 | 1433 | Cùng VLAN, không qua FortiGate |
| .120 → Finesse .56 | 8445, 5223 | Cùng VLAN, không qua FortiGate |

## Rủi ro đã biết
- **Trạng thái agent:** bị mất trong lúc WFM ngừng; chưa có cơ chế bù lại từ HDS (HD L111, L591). Vì vậy PROD nên chạy HA.
- **HDS:** mỗi tenant chỉ cấu hình được 1 máy chủ HDS (HD L133).
- **Mẫu trong tài liệu:** compose publish cổng API ra mọi interface; file env có comment cuối dòng; mẫu HAProxy thiếu luật đưa `/health` vào API. Xem review, phát hiện #4, #5 và #16.
- **Image tự dựng; gitleaks báo secret:** CI không build image, registry chưa bật (#135), nên UAT dùng image tự dựng trên VM. Gitleaks báo có secret trong source BE `develop`, nhánh Production mang theo (#145); image BE và các file source trên VM, trên máy trạm cũng mang theo phần này. Xem review, phát hiện #2 và #17.

## Cần xác minh
- [[open-questions]] #136–#142: script DB (extension), `ShardSecrets`, `KnownProxies`, guard, file env, CA UAT, ai làm phần Triển khai; #145: secret trong source BE. #134, #135, #146 đã trả lời ngày 04/12.

## Lịch sử
- 2026-12-04: tạo note từ tài liệu triển khai bản 1.0 (anh Thanh gửi) và CR-WFM-VM.
- 2026-12-04: đọc GitLab group `ai-wfm` qua Chrome của Đăng (nhánh, MR, tag, pipeline, registry, Dockerfile, CI), chỉ đọc.
- 2026-12-04: Đăng chốt tự cài theo tài liệu, ghim commit BE/FE/DB, tự dựng image trên VM (CR-WFM-APP rev 3).
- 2026-12-05: pha P của CR-WFM-APP. Ngày 04/12 dựng nền PostgreSQL 16.16, Redis 7, HAProxy 3.2 trên `uat-wfm`; ngày 05/12 dựng image BE, FE đúng commit (G1 đạt) và kiểm luật `/health` của HAProxy (P7 đạt). Đối chiếu CA UAT trên `uat-ad` (P-1) rồi tạo `ca-bundle.crt` cho container `api` (P4b, 10:22): pha P xong.
- 2026-12-11: đánh giá PROD HA vs standalone theo tài nguyên Duy Tân: [[2026-12-11-wfm-prod-ha-vs-standalone-duytan]] (khuyến nghị HA-ready, DB trên SSD local).
- 2026-12-11: cấp 2 VM UAT bản 2 (app-01 .121, db-01 .122, Oracle Linux 8.10) cho anh QuangBA: [[2026-12-11-wfm-uat-ol8-vm]].
