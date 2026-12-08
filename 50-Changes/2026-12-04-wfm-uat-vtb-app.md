---
type: change
status: approved   # rev 3.2: pha P duyệt 04/12 ~17:12, chạy xong toàn bộ 04–05/12 (P-1 đạt ~10:13, bước cuối P4b lúc 05/12 10:22). G1 đạt 05/12. Pha A duyệt 05/12 ~10:33 (rev 3), đang chạy: A0 đạt 10:36; A1 lần 1 dừng do lỗi template trong CR, rev 3.1 sửa A1, Đăng duyệt 05/12 ~11:20; A1 lần 2 đạt ~11:22; A2 đạt ~11:29 (lần 2, lần 1 lỗi dán); A3 đạt 11:33; A4 đạt 11:37; A5 phần máy trạm đạt 11:38; A5 trên VM 11:53 chưa đạt (không đăng nhập được: script điền cấu hình FE không chạy), rev 3.2 thêm A5a, Đăng duyệt 05/12 ~12:10, A5a đạt 12:11; A5 đạt 12:21 (đăng nhập root 200, `access_token` 0/0; mục IP dời sang B3; Đăng đã đổi mật khẩu root); A6 đạt 12:24; A7 đạt 14:23 (reboot, stack tự lên đủ). **Pha A xong 05/12 14:23**; pha B chờ G0, G4, G6
risk: TB
window: "Giờ hành chính. VM mới, chưa có người dùng, không gián đoạn hệ thống nào khác"
systems: [WFM UAT uat-wfm 172.31.245.120, ESXi 10.179.110.26, UAT HDS 172.31.245.53, UAT Finesse 172.31.245.56, AD UAT 172.31.245.20]
customer: "[[VietinBank]]"
updated: 2026-12-08
tags: [change, wfm, vietinbank, uat, fhn01, docker, postgresql, redis, haproxy]
---
# CR 2026-12-04: Cài AI-WFM lên VM UAT `uat-wfm` (CR-WFM-APP)

- **Mã duyệt.** Duyệt riêng từng pha:
  - pha P: **"DUYỆT CR-WFM-APP-P"**;
  - pha A: **"DUYỆT CR-WFM-APP-A"** (rev 3); bản sửa A1 ở rev 3.1: **"DUYỆT CR-WFM-APP-A rev 3.1"**; bước thêm A5a ở rev 3.2: **"DUYỆT CR-WFM-APP-A rev 3.2"**;
  - pha B: **"DUYỆT CR-WFM-APP-B"**; riêng B1–B2 tách ở rev 3.3: **"DUYỆT CR-WFM-APP-B1-B2"**.

  Các câu "OK", "được", "làm đi", hay lời duyệt cho CR khác đều không tính.
- **Ai soạn:** agent chính, vai app-ops, kèm skill `app-release`, `postgres-ops`, `change-request`. Soạn ngày 04/12, theo [[2026-12-04-wfm-review-huong-dan-trien-khai]].
  - Rev 1 đã được app-ops kiểm chéo độc lập ngày 04/12: 1 lỗi chặn, 9 mục nên sửa, 14 mục nhỏ. Rev 2 xử lý cả 24 mục. Rev 3 thêm bước dựng image (P8) theo quyết định của Đăng. Rev 3.1 (05/12) chỉ sửa template kiểm image ở A1. Rev 3.2 (05/12) thêm A5a: sửa script điền cấu hình FE. Rev 3.3 (05/12) viết chi tiết B1–B2 để chạy trước phần còn lại của pha B. Chi tiết ở Lịch sử sửa.
- **Nối tiếp từ:** [[2026-12-03-wfm-uat-vtb]] (CR-WFM-VM). VM, OS và Docker đã xong ở CR đó. Mục 5 của CR cũ được thay bằng file này.
- **Bản cài (rev 3):** chưa có tag phát hành, nên ghim theo mã commit [TL L179], đúng các nhánh tài liệu nêu [TL L23, L176–177]. Chiều 04/12, Đăng chốt tự cài theo tài liệu, không chờ tag. Image dựng ngay trên VM ở P8 (xem §2).
- **Tài liệu gốc:** "Hướng dẫn triển khai tổng thể AI-WFM" bản 1.0. File nằm ở `90-Raw/ingested/2026-12-04/`, sha256 `9b6bfff9…7927`. Ký hiệu **[TL Lxxx]** là số dòng trong file đó.
- **Ký hiệu khác:** [SL] suy luận; [KTC] kiến thức chung, cần xác minh.
- **Secret:**
  - CR không chứa secret. Mọi mật khẩu và khoá đều sinh trên VM, nằm trong file chỉ root đọc được.
  - Claude không đọc, không in các file này.
  - Đăng tự đọc mật khẩu và lưu vào password manager (xem cuối P3).

## 1. Mục tiêu và phạm vi
- **Mục tiêu:** cài AI-WFM bản Standalone lên VM `uat-wfm`, theo tài liệu §6–§13, rồi nối với PCCE UAT theo §15 để làm UAT cho VTB.
- **Pha P, chuẩn bị nền:**
  - thư mục;
  - secret và file env;
  - chứng chỉ tạm (P4a);
  - PostgreSQL 16, Redis 7, HAProxy (container);
  - kiểm từ ngoài vào;
  - dựng image BE, FE từ source đúng commit (P8);
  - CA UAT (P4b): chỉ chạy khi P-1 đạt, phải xong trước pha A.

  Trừ P4b, mọi khối chạy được ngay sau khi duyệt. Riêng P8 cần Đăng tải source trước (P8a).
- **Pha A, cài WFM** (chờ G1 và P4b):
  - kiểm image đã dựng ở P8;
  - tạo role và DB;
  - migrate `--bootstrap`;
  - chạy API, worker và FE;
  - kiểm health;
  - Đăng đăng nhập root;
  - bật sao lưu;
  - thử khởi động lại VM.
- **Pha B, tích hợp** (chờ G0, G4, G6):
  - chứng chỉ chính thức;
  - tenant;
  - HDS;
  - Finesse.
- **Không làm trong CR này:**
  - Policy FortiGate cho người dùng: làm CR riêng của net-warden khi biết ai dùng (#121).
  - Bản ghi DNS trên AD UAT: làm change trên AD.
  - Cấp chứng chỉ trên CA UAT: Đăng hoặc admin AD làm.
  - SSO, SMTP, Firebase, giám sát (OpenTelemetry), backup ngoài host (#120).
  - Cấu hình nghiệp vụ của tenant (người dùng, tổ chức, ca), theo tài liệu §15.5.

## 2. Thiết kế trên VM
| Thành phần | Image | Network | Publish | Dữ liệu / cấu hình |
|---|---|---|---|---|
| `proxy` (HAProxy) | `haproxy:3.2` | `front`, IP cố định **172.19.10.10** | `0.0.0.0:80:8080`, `0.0.0.0:443:8443` (chỉ IPv4) | `/opt/wfm/haproxy/haproxy.cfg`, `/opt/wfm/certs/wfm.pem` |
| `web` (FE, nginx) | `localhost/ai-wfm/basebs-fe-ai-wfm:uat-20261204` (dựng ở P8) | `front` | Không | `/opt/wfm/web.env` |
| `api` (API + worker Hangfire) | `localhost/ai-wfm/basebs-be-ai-wfm:uat-20261204` (dựng ở P8) | `front`, `back` | Không | `/opt/wfm/wfm.env`; `/data/wfm/config_trains`; bundle CA |
| `postgres` | `postgres:16` | `back` (internal) | Không | `/data/wfm/pgdata`; mật khẩu superuser lấy từ secret file |
| `redis` | `redis:7` | `back` (internal) | Không | `/data/wfm/redis`; `/opt/wfm/redis/redis.conf` |

- **Dải mạng:** `front` 172.19.10.0/24; `back` 172.19.11.0/24, `internal: true`, nên không ra ngoài được.
  - `front` ghim gateway 172.19.10.1 và chỉ cấp IP động trong 172.19.10.128/25, nên IP cố định .10 của proxy không bị container khác chiếm.
  - G2 (03/12) đã xác nhận không có route 172.19.x trên FortiGate và ExtSW.
  - 2 dải này không trùng docker0 (172.19.0.1/24) và không nằm trong pool mặc định 172.19.128.0/17.
- **Chia đường dẫn:** theo bảng §12 của tài liệu [TL L466]. Các đường dẫn `/<module>/api/`, `/api/`, `/hubs/`, `/health*` vào `api:8080`; còn lại vào `web:8080`.
  - Mẫu HAProxy của tài liệu [TL L477–478] thiếu luật đưa `/health*` vào API. Chép y nguyên thì `/health` rơi vào FE: nginx trả trang SPA kèm mã 200, nên kiểm health luôn "đạt" giả.
  - `/health*` chỉ mở cho 10.69.68.0/24 và cho chính host. Kết nối từ host tới 127.0.0.1 đi qua docker-proxy nên mang IP gateway 172.19.10.1.
  - `/swagger*` trả 403.
  - Cả 2 luật so khớp không phân biệt hoa thường, vì ASP.NET định tuyến không phân biệt hoa thường. Đây là bài học từ runbook UAT VietBank.
  - Đường dẫn có `/./`, `/../` hoặc `%2e` trả 400. Lý do: ACL so trên đường dẫn thô, còn Kestrel chuẩn hoá `..`, nên `/api/../health` sẽ lọt qua luật `/health` [KTC].
  - Log HAProxy chỉ ghi method và path, không ghi query string. Client SignalR gửi JWT qua `?access_token=` [KTC], nên không được để JWT vào log.
- **Tách 2 file compose:**
  - `docker-compose.yml` chứa `postgres`, `redis`, `proxy`, chạy từ pha P.
  - `docker-compose.app.yml` chứa `api`, `web`, thêm vào ở pha A qua `COMPOSE_FILE` trong `/opt/wfm/.env`.
  - Nhờ vậy, sau pha A mọi lệnh vẫn chỉ là `docker compose …`.
- **Image tự dựng (rev 3).** Chưa có tag, CI không build image, registry chưa bật (#134, #135). Vì vậy P8 dựng 2 image ngay trên VM, từ source tải theo đúng commit. Đọc GitLab ngày 04/12:
  - BE `c0922c44b069c3c559639510271d411da8957dcb`: tip `chore/prod-ops` (commit 26/11), đã chứa toàn bộ `chore/net10` và `develop`;
  - FE `39542d31503b94b920414378cb85628d40b4c701`: tip `chore/prod-hardening-fe` (26/11), đã chứa toàn bộ `develop`;
  - DB `c71fbec31d5d24a695ffc68a6b3bed886f8bc2cd`: tip `develop` của repo DB (25/11; `main` nằm trong `develop`). Chỉ dùng file `00_create_role_and_databases.sql` ở A2.

  Đặt tên và kiểm:
  - Tên image có tiền tố `localhost/`, nên một lệnh `docker pull` lỡ tay sẽ báo lỗi, không kéo nhầm image trùng tên trên Docker Hub. Compose đặt `pull_policy: never` cho `api` và `web`.
  - Mỗi image gắn label `org.opencontainers.image.revision=<commit>`; A1 kiểm label này trước khi chạy.
  - FE build với `--build-arg RUNTIME_CONFIG=true`. Dockerfile FE mặc định `false`: khi đó cấu hình nằm cứng trong bundle và `web.env` không có tác dụng.

  Nguồn tải trong lúc build (P0 kiểm trước):
  - Docker Hub: `docker/dockerfile:1`, `node:24-alpine`, `nginxinc/nginx-unprivileged:1.27-alpine`;
  - MCR: `dotnet/sdk:10.0`, `dotnet/aspnet:10.0`;
  - NuGet và npm: repo không có `nuget.config` hay `.npmrc`; `package-lock.json` có 901 gói, gói nào cũng trỏ `registry.npmjs.org`, không gói nào trỏ Nexus nội bộ;
  - apt của image `aspnet:10.0`, để cài `curl` và `libgomp1`.
- **Biến môi trường:** theo D1–D10 ở [[2026-12-04-wfm-review-huong-dan-trien-khai]] §3.
  - `ASPNETCORE_ENVIRONMENT=Production`.
  - 4 database.
  - SSO, Firebase, Telemetry tắt.
  - 2 cờ tích hợp `Integration__Scan__Enabled`, `Integration__AgentState__Enabled` để `false` tới pha B.
- **Làm khác tài liệu, có lý do:**
  - `pg_hba`: dùng mặc định của image (`host all all all scram-sha-256`), không giới hạn `wfm_app` theo IP như [TL L272]. Chấp nhận được vì network `back` là internal, chỉ `api` tới được `postgres`.
  - `fs.file-max` [TL L208]: không chỉnh. Ubuntu 24.04 mặc định đã rất lớn [KTC]; P0 in giá trị thật.
  - Redis có thể cảnh báo về `vm.overcommit_memory`: chấp nhận ở UAT, không đổi tham số kernel, vì Redis ở đây chứa ít dữ liệu.
  - `archive_mode` không bật; tham số bộ nhớ PostgreSQL hạ xuống (review, phát hiện #7 và #8).
  - Image dựng trên VM, không qua CI kaniko và registry như [TL L183, L193–194]: CI chưa build image, registry chưa bật (#135). Image không có tag phát hành, chỉ có label commit.

### Quy tắc khi gõ lệnh trên VM
1. **Cách chạy:** như CR-WFM-VM. Mỗi khối ghi vào `/root/cr-wfm-app/<khối>.sh` bằng heredoc `CRBLOCK`. Chạy `sha256sum -c` so với sha256 tính trên máy trạm từ chính CR này; khớp mới chạy bằng `bash /root/cr-wfm-app/<khối>.sh`.
   - Mỗi phiên shell root, trước khối đầu tiên: `set +H; install -d -m 700 /root/cr-wfm-app`. `set +H` tắt history expansion, vì `haproxy.cfg` có `!from_admin`. Thư mục phải có trước P0, không đợi tới P2.
   - Đăng tự đăng nhập (SSH hoặc console) và tự gõ mọi mật khẩu.
   - **Từ A5 trên VM (05/12 11:53), theo đề nghị của Đăng:** Claude mở tab Terminal mới trong app cho mỗi khối. Script trên máy trạm kiểm sha256 của khối, `scp` khối và `cr-run.sh` lên home `baseuser`, rồi `ssh -t baseuser@172.31.245.120 sudo -i bash /home/baseuser/cr-run.sh <khối> <sha256>`. `cr-run.sh` chép khối vào `/root/cr-wfm-app/` (root, 600), xoá bản ở home, kiểm sha256 lần nữa rồi mới chạy. Đăng gõ mật khẩu sudo trong tab; Claude đọc output trong tab. Nội dung khối vẫn lấy đúng từ CR.
   - Khối chỉ dùng ASCII, vì console không gõ được tiếng Việt.
   - Rev 3 đã điền hết chỗ trống trong các khối: `TAG=uat-20261204`, `REGISTRY=localhost`, `FE_REPO=basebs-fe-ai-wfm`. Tên snapshot S1 (`<YYYYMMDD>`) gõ trên vCenter, không nằm trong khối.
2. **Không in secret.** Không chạy:
   - `cat` file trong `/opt/wfm/secrets`, `wfm.env`, `redis.conf`, `certs/*.key`;
   - `docker compose config` mà thiếu `-q`;
   - `docker inspect` mà không có `--format`;
   - `env` hoặc `printenv` trong container `api`.
3. **File bind-mount:**
   - Sửa tại chỗ (`cat > file`) rồi `docker compose restart <svc>`.
   - Không dùng `mv` hay `sed -i` lên file đang được mount: inode đổi thì container vẫn thấy file cũ.
   - `wfm.env` và `web.env` thì khác: 2 file này được đọc lúc tạo container, nên sửa xong chạy `docker compose up -d <svc>`.
4. Mọi file env **không có comment cuối dòng** (phát hiện #5 của review).

## 3. Gate
| Gate | Điều kiện | Ai | Trạng thái 04/12 |
|---|---|---|---|
| P-1 | Đối chiếu fingerprint của CA `pcce3uat-UAT-AD-CA` với bản gốc trên AD UAT. Chỉ chặn khối P4b (container tin CA), tức chặn pha A; không chặn phần còn lại của pha P<br>• Lấy từ chuỗi chứng chỉ của Finesse ngày 04/12:<br>  – SHA-256 `A8:FC:DE:E9:62:FA:97:6C:FF:23:48:24:84:11:6D:B6:97:04:E1:A7:30:CC:F1:C1:4D:09:6E:C6:13:E7:82:99`;<br>  – SHA-1 `34:69:BB:A7:F2:9F:C6:30:D7:99:96:EF:F7:06:9C:47:46:EA:D5:6A`.<br>• Cách 1: trên máy đã join domain `pcce3uat.com`, mở `certlm.msc` → Trusted Root Certification Authorities → `pcce3uat-UAT-AD-CA` → Details → Thumbprint. Windows hiện thumbprint bằng SHA-1, nên so với giá trị SHA-1.<br>• Cách 2: trên máy CA chạy `certutil -ca.cert ca.cer` rồi `certutil -hashfile ca.cer SHA256`, so với giá trị SHA-256<br>• 05/12 (Claude, chỉ đọc): máy trạm thuộc WORKGROUP, không join `pcce3uat.com`, nên không làm Cách 1 trên máy trạm được. Lấy lại chuỗi chứng chỉ Finesse từ máy trạm: CA vẫn ra đúng 2 giá trị trên. Đây vẫn là nguồn Finesse, chưa thay được bản gốc trên AD. Chứng chỉ Finesse chỉ có AIA và CDP dạng LDAP, không có link HTTP để tải CA. CDP cho thấy CA đặt trên máy `uat-ad` (.20).<br>• CDP có hậu tố `(1)`, tức CA đã gia hạn khoá ít nhất một lần. Vì vậy kho Root có thể có 2 chứng chỉ cùng tên; chỉ cần một cái khớp SHA-1 trên (suy luận)<br>• 05/12 [Live, hỏi DNS .20 qua TCP 53]: `pcce3uat.com` chỉ có **1 domain controller** là `uat-ad.pcce3uat.com` 172.31.245.20; SRV `_ldap._tcp.dc._msdcs`, SOA và PTR đều chỉ về máy này. Đó là VM `UAT_AD_172.31.245.20` ở [[FHN01]], cũng là máy chạy CA (theo CDP). Đừng nhầm với AD lab `pdc.basebs.vn` 172.17.203.20 (domain `basebs.vn`, vCenter lab): Đăng đã thử lệnh ở máy đó ngày 05/12, không có CA này<br>• **05/12 ~10:13, kết quả.** Claude điều khiển VMware Workstation trên máy Đăng, mở console VM `UAT_AD_172.31.245.20` (Đăng đã đăng nhập sẵn), chạy lệnh chỉ đọc trong PowerShell. `hostname` ra `uat-ad`, domain ra `pcce3uat.com`; trên màn hình đang mở console Certification Authority `pcce3uat-UAT-AD-CA`. Kho `LocalMachine\Root` có 2 chứng chỉ cùng tên, mỗi cái hiện 2 lần vì kho này gộp nhiều kho con:<br>  – `3469BBA7F29FC630D79996EFF7069C4746EAD56A`, 24/02/2025–24/02/2030: **khớp** SHA-1 lấy từ Finesse;<br>  – `FB124797A12D6A1183258735AE9F80EDD8777591`, 13/12/2022–13/12/2027: CA cũ, trước lần gia hạn khoá. Suy luận về việc gia hạn khoá ở trên là đúng | Đăng | **Đạt** 05/12 ~10:13 |
| P-2 | VM ra được Docker Hub (P6, P8) và MCR, NuGet, npm, apt của image nền (P8). Kiểm ở P0 | — | **Đạt** 04/12 ~17:16 (P0): Docker Hub ra `401`; MCR, NuGet, npm, `archive.ubuntu.com`, `security.ubuntu.com`, `deb.debian.org` đều ra `200` |
| G0 | Chỉ nối **PCCE UAT**, không nối PCCE3 PROD | Anh Phong / anh Thanh | **Đóng 06/12 ~18:50:** Đăng xác nhận trong chat: WFM chỉ nối PCCE UAT (HDS .53, Finesse .56), không nối PCCE3 PROD, chỉ dùng dữ liệu UAT |
| G1 | Có image BE, FE và script `00_create_role_and_databases.sql` đúng commit đã chốt. Từ rev 3:<br>• commit: Đăng chốt 04/12 theo tài liệu (#134);<br>• image: tự dựng ở P8 (#135);<br>• script: lấy từ repo DB, P8 tách ra (#136) | Đăng | **Đạt** 05/12 (P8b): 2 image mang label đúng commit đã chốt; file SQL sha256 `8071b0b6…9b98`, khớp source DB |
| G4 | Có đủ:<br>• SQL login chỉ đọc trên HDS UAT, tên database HDS;<br>• tài khoản supervisor Finesse riêng cho WFM, danh sách team ID | Đăng (Đăng trả lời 08/12: tự tạo) | **Đóng 08/12.** SQL login `wfmuser2` đạt (B4a); ID team `5000`, `5001`, `5005`; supervisor Finesse `svc_wfm_sup` (Agent ID `4260519`) đạt, Verify Finesse API thấy role Supervisor và 3 team (B5a) |
| G6 | Chứng chỉ `uat-wfm.pcce3uat.com` do CA UAT cấp; bản ghi A/PTR trên AD UAT | Đăng / admin AD UAT | **Đóng 06/12 18:44.** Chứng chỉ đạt 18:01 (B1c); A/PTR đạt 18:44 (B2) |

---

## 4. Pha P: chuẩn bị nền
**Rủi ro:** Thấp. Chỉ chạm VM `uat-wfm`. P8 tải vài GB từ Internet và dùng nhiều CPU trong lúc build, khoảng 10–30 phút [SL]; VM chưa phục vụ ai nên không ảnh hưởng. Rollback bằng `docker compose down` và đổi tên thư mục, hoặc revert về snapshot S0.

**Thứ tự:** P0 → P1 (nếu có swap) → P2 → P3 → P4a → P5 → P6 → P7 → P8. P4b chạy khi P-1 đạt, trước A1. P8 chỉ cần P0 (nguồn build tới được) và P2 (thư mục `release`).

### P0. Kiểm trước, chỉ đọc
```bash
swapon --show; free -g | head -2; sysctl vm.swappiness fs.file-max vm.overcommit_memory
df -h / /data | sed 1d
docker info --format '{{.DockerRootDir}} {{.Driver}} {{.ServerVersion}}'
ss -ltnp | grep -E ':(80|443|5432|6379|8080|8443) ' || echo NO_LISTEN
getent hosts uat-finesse.pcce3uat.com uat-awds.pcce3uat.com
getent hosts uat-wfm.pcce3uat.com || echo NO_DNS_UAT_WFM
curl -s -o /dev/null -w 'dockerhub %{http_code}\n' --max-time 10 https://registry-1.docker.io/v2/
getent hosts gitlab.smbbasebs.com || echo NO_DNS_GITLAB
curl -sk -o /dev/null -w 'gitlab %{http_code}\n' --max-time 10 https://gitlab.smbbasebs.com/ || echo GITLAB_FAIL
nc -vz -w 5 10.189.120.23 443 2>&1 | tail -1
for u in https://mcr.microsoft.com/v2/ https://api.nuget.org/v3/index.json https://registry.npmjs.org/ http://archive.ubuntu.com/ubuntu/dists/noble/Release http://security.ubuntu.com/ubuntu/dists/noble-security/Release http://deb.debian.org/debian/dists/trixie/Release; do
  curl -s -o /dev/null -w "%{http_code} $u\n" --max-time 10 "$u"
done
docker buildx version; python3 -V
```
**Mong đợi:**
- `dockerhub 401`: tới được registry, vì registry đòi xác thực.
- Nguồn build: mỗi dòng ra một mã HTTP, thường là `200`; `000` là không tới được. Cần `mcr.microsoft.com`, `api.nuget.org`, `registry.npmjs.org`, `archive.ubuntu.com`, `security.ubuntu.com`: image `aspnet:10.0` của .NET 10 dựa trên Ubuntu 24.04 [KTC]. Dòng `deb.debian.org` để dự phòng; log P8 cho biết chắc image nền là gì.
- `docker buildx version` in ra phiên bản: Dockerfile cần BuildKit vì có `COPY --chmod`. `python3 -V` ra 3.x: P8 dùng để đọc commit ID trong file source.
- Không có tiến trình nào nghe ở các cổng trên (`NO_LISTEN`).
- `/data` còn ≥ 150 GB.
- Ghi lại `fs.file-max` và `vm.overcommit_memory` (xem §2, phần làm khác tài liệu).

**Quyết định theo kết quả:**
- Có swap thì chạy P1. Không có swap thì bỏ P1.
- Docker Hub không ra 401 thì dừng, báo lại. Không mở firewall trong CR này.
- Nguồn build nào ra `000` (trừ dòng `deb.debian.org`) thì chưa chạy P8, báo lại; P1–P7 vẫn chạy được. Không mở firewall trong CR này.
- Kết quả của GitLab chỉ để ghi nhận. Rev 3 không cần VM tới GitLab: source tải trên máy trạm rồi chép lên (P8a).

### P1. `vm.swappiness=1` (chỉ khi P0 thấy có swap) [TL L208]
```bash
printf 'vm.swappiness = 1\n' > /etc/sysctl.d/60-wfm.conf && sysctl -p /etc/sysctl.d/60-wfm.conf
```
- **Verify:** `sysctl vm.swappiness` ra `= 1`.
- **Rollback:** `rm /etc/sysctl.d/60-wfm.conf && sysctl -w vm.swappiness=60`.

### P2. Thư mục
```bash
install -d -m 750 /opt/wfm /opt/wfm/haproxy /opt/wfm/ca /opt/wfm/redis
install -d -m 700 /opt/wfm/secrets /opt/wfm/certs /root/cr-wfm-app
install -d -m 700 /data/wfm/pgdata /data/wfm/redis /data/backup/wfm
install -d -m 750 -o 1654 -g 1654 /data/wfm/config_trains
install -d -m 750 -o baseuser -g baseuser /data/wfm/release /data/wfm/release/uat-20261204
ls -ldn /opt/wfm /opt/wfm/* /data/wfm/* /data/wfm/release/* /data/backup/wfm; id -u baseuser
```
- **Verify:** các quyền và chủ sở hữu đúng như lệnh; `config_trains` thuộc `1654 1654`; `release` và `release/uat-20261204` thuộc uid của `baseuser`, để Đăng chép source bằng scp ở P8a.
- **Rollback:** xem mục Rollback pha P ở cuối mục 4.

### P3. Secret và file env (sinh trên VM, không in ra)
```bash
#!/bin/bash
set -euo pipefail
umask 077
S=/opt/wfm/secrets
if [ -e /opt/wfm/wfm.env ]; then echo "WFM_ENV_EXISTS - STOP"; exit 1; fi
for f in pg_super pg_wfm_app redis; do
  [ -s "$S/$f.txt" ] || openssl rand -hex 24 | tr -d '\n' > "$S/$f.txt"
done
PG_APP=$(cat "$S/pg_wfm_app.txt"); REDIS_PW=$(cat "$S/redis.txt")
k() { openssl rand -base64 48 | tr -d '\n'; }
cat > /opt/wfm/wfm.env <<EOF
ASPNETCORE_ENVIRONMENT=Production
ConnectionStrings__Root=Host=postgres;Port=5432;Username=wfm_app;Password=${PG_APP};Maximum Pool Size=30
ConnectionStrings__Hangfire=Host=postgres;Port=5432;Database=WFM_Hangfire;Username=wfm_app;Password=${PG_APP};Maximum Pool Size=10
ShardSecrets__local=${PG_APP}
Redis__ConnectionString=redis:6379,password=${REDIS_PW},abortConnect=false
Jwt__SigningKey=$(k)
Jwt__RefreshSigningKey=$(k)
Jwt__Root__SigningKey=$(k)
Jwt__Root__RefreshSigningKey=$(k)
ForwardedHeaders__KnownProxies__0=172.19.10.10
Integration__Webhook__Secret=$(openssl rand -hex 32)
Secrets__EncryptionKey=$(k)
Identity__RehashLegacyPasswords=true
Hangfire__Enabled=true
Hangfire__Server__Enabled=true
Outbox__Enabled=true
Integration__Scan__Enabled=false
Integration__AgentState__Enabled=false
Forecasting__ConfigTrainPath=/app/wwwroot/config_trains
EOF
printf 'appendonly yes\nrequirepass %s\n' "$REDIS_PW" > /opt/wfm/redis/redis.conf
chown 999:999 /opt/wfm/redis/redis.conf; chmod 600 /opt/wfm/redis/redis.conf
umask 022
cat > /opt/wfm/web.env <<'EOF'
BASEBS_APP_API_URL=https://uat-wfm.pcce3uat.com
BASEBS_APP_HUB_URL=
BASEBS_APP_KEY_TENANT=wfm_tenant
BASEBS_APP_KEY_PROFILE=wfm_profile
BASEBS_APP_KEY_TOKEN=wfm_token
BASEBS_APP_KEY_REFRESH_TOKEN=wfm_refresh_token
BASEBS_APP_USE_SSO=false
BASEBS_APP_FCM_API_KEY=
BASEBS_APP_FCM_PRODUCT_ID=
WFM_CSP_CONNECT_SRC=https: wss:
WFM_CSP_FRAME_SRC=https:
WFM_HSTS=max-age=0
EOF
printf 'COMPOSE_FILE=docker-compose.yml\n' > /opt/wfm/.env
# kiem: chi in so dong, ten bien va quyen; KHONG in gia tri
wc -l /opt/wfm/wfm.env /opt/wfm/web.env
cut -d= -f1 /opt/wfm/wfm.env | tr '\n' ' '; echo
ls -ln /opt/wfm/wfm.env /opt/wfm/web.env /opt/wfm/.env /opt/wfm/redis/redis.conf "$S"
awk -F= '/^Jwt__/{print $2}' /opt/wfm/wfm.env | sort -u | wc -l
grep -c ' #' /opt/wfm/wfm.env /opt/wfm/web.env || true
```
**Mong đợi:**
- `wfm.env` 19 dòng, quyền 600 root; `web.env` 12 dòng.
- Đủ 19 tên biến.
- 3 file secret, mỗi file 48 byte, quyền 600.
- `redis.conf` 600, chủ `999:999`.
- Lệnh đếm khoá JWT ra `4`, tức 4 khoá khác nhau.
- `grep -c ' #'` ra `0` cho cả 2 file.

**Ghi chú:**
- **`WFM_HSTS=max-age=0`:** HSTS bật mà chứng chỉ không được tin thì trình duyệt không cho bấm qua cảnh báo. Lúc này chứng chỉ là tự ký, và máy người dùng có thể chưa tin CA UAT. Chỉ bật HSTS khi người dùng đã tin chứng chỉ (bước B1).
- **`ShardSecrets__local`:** tạm đặt bằng mật khẩu của `wfm_app` [SL], chờ dev xác nhận (#137).

**Đăng tự làm sau P3**, trong phiên riêng mà Claude không xem: lưu `Secrets__EncryptionKey` (trong `wfm.env`) và 3 mật khẩu trong `/opt/wfm/secrets/` vào password manager. Xong thì báo "đã lưu" để ghi vào Kết quả. Nên làm sớm nhưng không chặn bước sau; trên VM còn bản sao trong `opt-wfm.tgz` của A6.

**Rollback:** `rm -f /opt/wfm/wfm.env /opt/wfm/web.env /opt/wfm/.env /opt/wfm/redis/redis.conf /opt/wfm/secrets/*.txt`. Chỉ dùng **trước P6**: từ P6, pgdata và Redis đã khởi tạo bằng các mật khẩu này, nên phải dùng Rollback pha P. Sau pha A, khoá JWT và `Secrets__EncryptionKey` phải được giữ nguyên.

### P4a. Chứng chỉ tạm (khoá sinh trên VM, không in ra)
```bash
#!/bin/bash
set -euo pipefail
C=/opt/wfm/certs
umask 077
[ -e $C/wfm.key ] || openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 -out $C/wfm.key
openssl req -new -key $C/wfm.key -out $C/wfm.csr -subj "/C=VN/O=Basebs/OU=VTB/CN=uat-wfm.pcce3uat.com" -addext "subjectAltName=DNS:uat-wfm.pcce3uat.com"
openssl req -x509 -new -key $C/wfm.key -days 90 -subj "/CN=uat-wfm.pcce3uat.com" -addext "subjectAltName=DNS:uat-wfm.pcce3uat.com" -out $C/wfm-selfsigned.crt
if [ -d $C/wfm.pem ]; then echo "WFM_PEM_IS_DIR - STOP"; exit 1; fi
cat $C/wfm-selfsigned.crt $C/wfm.key > $C/wfm.pem
chown root:99 $C/wfm.pem; chmod 640 $C/wfm.pem
openssl x509 -in $C/wfm-selfsigned.crt -noout -subject -enddate -ext subjectAltName
openssl req -in $C/wfm.csr -noout -subject -verify
ls -ln $C
```
**Mong đợi:**
- Chứng chỉ tạm có CN và SAN `uat-wfm.pcce3uat.com`, hạn 90 ngày.
- CSR `verify OK`.
- `wfm.key` 600 root; `wfm.pem` 640 `root:99` (uid 99 là user `haproxy` trong image).

**Lưu ý:**
- Hạn 90 ngày, vì các gate G0, G1, G4, G6 còn mở và có thể kéo quá 30 ngày.
- File CSR là công khai. Đăng lấy file này để xin chứng chỉ từ CA UAT (bước B1).
- Chạy lại P4a thì dùng lại khoá cũ và ghi đè `wfm.pem` tại chỗ (giữ inode), sau đó `docker compose restart proxy`.

**Rollback:** `rm -f /opt/wfm/certs/*`. Chỉ dùng **trước P6**. Sau P6 mà xoá `wfm.pem` thì ở lần tạo lại container kế tiếp, Docker tạo một *thư mục* tên `wfm.pem` và HAProxy không chạy được. Khi đó dùng Rollback pha P.

### P4b. CA UAT cho container `api` (chỉ chạy khi P-1 đạt; phải xong trước A1)
```bash
#!/bin/bash
set -euo pipefail
A=/opt/wfm/ca
CA_FP='A8:FC:DE:E9:62:FA:97:6C:FF:23:48:24:84:11:6D:B6:97:04:E1:A7:30:CC:F1:C1:4D:09:6E:C6:13:E7:82:99'
timeout 20 openssl s_client -connect uat-finesse.pcce3uat.com:8445 -servername uat-finesse.pcce3uat.com -showcerts </dev/null >$A/finesse-chain.txt 2>/dev/null || true
awk '/BEGIN CERTIFICATE/{n++} n==2{print} /END CERTIFICATE/{if(n==2)n=99}' $A/finesse-chain.txt > $A/pcce3uat-UAT-AD-CA.crt
FP=$(openssl x509 -in $A/pcce3uat-UAT-AD-CA.crt -noout -fingerprint -sha256 2>/dev/null || true)
case "$FP" in
  *"$CA_FP") cat /etc/ssl/certs/ca-certificates.crt $A/pcce3uat-UAT-AD-CA.crt > $A/ca-bundle.crt
             chmod 644 $A/pcce3uat-UAT-AD-CA.crt $A/ca-bundle.crt; echo CA_OK ;;
  *) echo "CA_MISMATCH_OR_NO_CERT - STOP"; rm -f $A/pcce3uat-UAT-AD-CA.crt; exit 1 ;;
esac
timeout 20 openssl s_client -connect uat-finesse.pcce3uat.com:5223 -servername uat-finesse.pcce3uat.com -CAfile $A/ca-bundle.crt -verify_return_error </dev/null 2>/dev/null | grep 'Verify return code' || echo FINESSE_5223_VERIFY_FAIL
openssl x509 -in $A/pcce3uat-UAT-AD-CA.crt -noout -subject -enddate
ls -ln $A
```
**Mong đợi:**
- `CA_OK`.
- `Verify return code: 0 (ok)` khi kiểm Finesse cổng 5223 bằng bundle.
- CA `pcce3uat-UAT-AD-CA`, hạn 24/02/2030.

**Lưu ý:**
- Không lấy được chuỗi chứng chỉ (Finesse không trả lời, DNS lỗi) thì khối báo `CA_MISMATCH_OR_NO_CERT - STOP`, không dừng im lặng.
- Chuỗi chứng chỉ được ghi ra file trước rồi mới tách. Nếu đọc qua pipe mà `awk` thoát sớm, `openssl` có thể dính SIGPIPE; khi đó `pipefail` làm khối dừng mà không báo gì [KTC].

**Rollback:** `rm -f /opt/wfm/ca/*`. Chỉ dùng trước A3, khi chưa có container nào mount `ca-bundle.crt`. Lý do giống Rollback P4a.

### P5. File compose và HAProxy
```bash
#!/bin/bash
set -euo pipefail
cat > /opt/wfm/docker-compose.yml <<'EOF'
name: wfm
services:
  postgres:
    image: postgres:16
    restart: unless-stopped
    shm_size: 1g
    environment:
      POSTGRES_PASSWORD_FILE: /run/secrets/pg_super
      POSTGRES_INITDB_ARGS: --data-checksums
    secrets: [pg_super]
    command: ["postgres", "-c", "shared_buffers=6GB", "-c", "effective_cache_size=16GB",
              "-c", "max_connections=300", "-c", "tcp_keepalives_idle=30",
              "-c", "maintenance_work_mem=512MB"]
    volumes:
      - /data/wfm/pgdata:/var/lib/postgresql/data
    networks: [back]
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres -d postgres -q"]
      interval: 10s
      timeout: 5s
      retries: 6
    stop_grace_period: 60s
  redis:
    image: redis:7
    restart: unless-stopped
    command: ["redis-server", "/usr/local/etc/redis/redis.conf"]
    volumes:
      - /opt/wfm/redis/redis.conf:/usr/local/etc/redis/redis.conf:ro
      - /data/wfm/redis:/data
    networks: [back]
    healthcheck:
      test: ["CMD-SHELL", "redis-cli ping 2>&1 | grep -qE 'PONG|NOAUTH'"]
      interval: 10s
      timeout: 5s
      retries: 6
  proxy:
    image: haproxy:3.2
    restart: unless-stopped
    ports: ["0.0.0.0:80:8080", "0.0.0.0:443:8443"]
    volumes:
      - /opt/wfm/haproxy/haproxy.cfg:/usr/local/etc/haproxy/haproxy.cfg:ro
      - /opt/wfm/certs/wfm.pem:/usr/local/etc/haproxy/certs/wfm.pem:ro
    networks:
      front:
        ipv4_address: 172.19.10.10
secrets:
  pg_super:
    file: /opt/wfm/secrets/pg_super.txt
networks:
  front:
    ipam:
      config:
        - subnet: 172.19.10.0/24
          ip_range: 172.19.10.128/25
          gateway: 172.19.10.1
  back:
    internal: true
    ipam:
      config:
        - subnet: 172.19.11.0/24
EOF
cat > /opt/wfm/docker-compose.app.yml <<'EOF'
services:
  api:
    image: ${WFM_REGISTRY}/ai-wfm/basebs-be-ai-wfm:${WFM_TAG}
    pull_policy: never
    restart: unless-stopped
    env_file: /opt/wfm/wfm.env
    volumes:
      - /data/wfm/config_trains:/app/wwwroot/config_trains
      - /opt/wfm/ca/ca-bundle.crt:/etc/ssl/certs/ca-certificates.crt:ro
    networks: [front, back]
    depends_on:
      postgres:
        condition: service_healthy
      redis:
        condition: service_healthy
    stop_grace_period: 60s
  web:
    image: ${WFM_REGISTRY}/ai-wfm/${WFM_FE_REPO}:${WFM_TAG}
    pull_policy: never
    restart: unless-stopped
    env_file: /opt/wfm/web.env
    networks: [front]
EOF
cat > /opt/wfm/haproxy/haproxy.cfg <<'EOF'
global
    log stdout format raw local0
    maxconn 4096
    ssl-default-bind-options ssl-min-ver TLSv1.2 no-tls-tickets

defaults
    mode http
    log global
    log-format "%ci:%cp [%tr] %ft %b/%s %TR/%Tw/%Tc/%Tr/%Ta %ST %B %tsc %ac/%fc/%bc/%sc/%rc %sq/%bq %{+Q}[capture.req.method] %{+Q}[var(txn.p)]"
    option dontlognull
    timeout connect 5s
    timeout http-request 15s
    timeout client 330s
    timeout server 330s
    timeout tunnel 1h
    default-server init-addr last,libc,none resolvers docker

resolvers docker
    nameserver dns1 127.0.0.11:53
    hold valid 10s

frontend http_in
    bind :8080
    http-request redirect scheme https code 301

frontend https_in
    bind :8443 ssl crt /usr/local/etc/haproxy/certs/wfm.pem
    http-request set-var(txn.p) path
    http-request del-header X-Forwarded-For
    http-request del-header X-Forwarded-Host
    http-request del-header Forwarded
    http-request set-header X-Forwarded-Proto https
    option forwardfor
    acl from_admin src 10.69.68.0/24 172.19.10.1
    acl bad_path path_reg -i '(/[.][.]?(/|$)|%2e)'
    acl is_health path_beg -i /health
    acl is_swagger path_beg -i /swagger
    http-request deny deny_status 400 if bad_path
    http-request deny deny_status 403 if is_swagger
    http-request deny deny_status 403 if is_health !from_admin
    acl is_api path_reg ^/(setting|setting-root|schedule|request-management|forecast|report|notification|background|webhook)/api/
    acl is_api path_beg /api/ /hubs/
    use_backend be_api if is_health
    use_backend be_api if is_api
    default_backend be_web

backend be_api
    balance leastconn
    option httpchk GET /health/ready
    http-check expect status 200
    server api api:8080 check inter 5s fall 2 rise 2

backend be_web
    option httpchk GET /
    server web web:8080 check inter 5s fall 2 rise 2
EOF
chmod 640 /opt/wfm/docker-compose.yml /opt/wfm/docker-compose.app.yml
chmod 644 /opt/wfm/haproxy/haproxy.cfg
cd /opt/wfm && docker compose config -q && echo COMPOSE_OK
```
**Mong đợi:** `COMPOSE_OK`.

**Lưu ý:**
- `X-Forwarded-For` của client bị xoá rồi ghi lại, nên client không giả được IP. `X-Forwarded-Host` và `Forwarded` của client cũng bị xoá. Sau này nếu có proxy UAT .75 đứng trước (#121) thì phải sửa lại chỗ này.
- Luật `use_backend be_api if is_health` là phần thêm so với mẫu của tài liệu (xem §2).
- Cổng publish ghi rõ `0.0.0.0`. Bỏ trống thì Docker nghe cả `[::]:80/443` qua docker-proxy: client IPv6 trong VLAN (link-local) sẽ hiện thành 172.19.10.1, lọt luật `/health` và mất IP thật. Bảng `inet wfm_host` của CR-WFM-VM cho 80/443 qua với cả IPv6.
- Tag `haproxy:3.2` là bản LTS [KTC]. Digest được ghim ở P6.
- `pull_policy: never` cho `api`, `web`: image chỉ có trên VM (dựng ở P8). Compose không kéo 2 image này từ đâu cả; thiếu image thì `up` báo lỗi [KTC].
- Chạy lại P5 sau P6 sẽ ghi đè `docker-compose.yml`, mất digest đã ghim. Khi đó chạy lại cả vòng ghim digest của P6.

**Rollback:** `rm -f /opt/wfm/docker-compose*.yml /opt/wfm/haproxy/haproxy.cfg`. Chỉ dùng trước P6; sau P6 dùng Rollback pha P.

### P6. Kéo image nền, ghim digest, rồi chạy
```bash
cd /opt/wfm
for f in certs/wfm.pem haproxy/haproxy.cfg redis/redis.conf secrets/pg_super.txt; do [ -f "$f" ] || { echo "MISSING $f - STOP"; exit 1; }; done
docker compose pull 2>&1 | tail -5
for i in postgres:16 redis:7 haproxy:3.2; do
  d=$(docker image inspect --format '{{index .RepoDigests 0}}' "$i" 2>/dev/null | cut -d@ -f2)
  case "$d" in
    sha256:*) sed -i "s#^\(    image: \)$i\$#\1$i@$d#" docker-compose.yml ;;
    *) echo "NO_DIGEST $i - STOP"; exit 1 ;;
  esac
done
grep -n 'image:' docker-compose.yml
docker run --rm -v /opt/wfm/haproxy/haproxy.cfg:/usr/local/etc/haproxy/haproxy.cfg:ro \
  -v /opt/wfm/certs/wfm.pem:/usr/local/etc/haproxy/certs/wfm.pem:ro \
  "$(sed -n 's/^    image: \(haproxy:.*\)$/\1/p' docker-compose.yml)" haproxy -c -f /usr/local/etc/haproxy/haproxy.cfg
docker compose config -q && docker compose up -d
sleep 30
docker compose ps
docker image ls --digests --format '{{.Repository}}:{{.Tag}} {{.Digest}}' | grep -E '^(postgres|redis|haproxy):'
docker compose exec -T postgres psql -U postgres -Atc "select version();" -c "show data_checksums;" -c "show shared_buffers;" -c "show max_connections;"
docker compose exec -T redis redis-cli ping
docker compose exec -T redis sh -c 'REDISCLI_AUTH=$(sed -n "s/^requirepass //p" /usr/local/etc/redis/redis.conf) redis-cli ping'
docker compose exec -T redis sh -c 'REDISCLI_AUTH=$(sed -n "s/^requirepass //p" /usr/local/etc/redis/redis.conf) redis-cli config get appendonly'
ls -ldn /data/wfm/pgdata /data/wfm/redis
ss -ltnp | grep -E ':(80|443|5432|6379|8080) '
docker compose logs --tail=10 proxy
```
**Mong đợi:**
- 3 dòng `image:` đều có dạng `<tag>@sha256:…`.
- HAProxy kiểm cấu hình ra `Configuration file is valid`. *Đính chính 05/12: HAProxy 3.2 không in dòng này. Tiêu chí đúng là mã thoát 0 và không có ALERT; xem Kết quả P6.*
- `postgres` và `redis` ở trạng thái `healthy`; `proxy` ở trạng thái `running`.
- PostgreSQL 16.x; `data_checksums` = `on`; `shared_buffers` = `6GB`; `max_connections` = `300`.
- Redis: lệnh `ping` không kèm mật khẩu ra `NOAUTH …`; kèm mật khẩu ra `PONG`; `appendonly` = `yes`.
- `pgdata` thuộc uid 999, quyền 700.
- Trên host chỉ `docker-proxy` nghe ở `0.0.0.0:80` và `0.0.0.0:443`; không có `[::]:80` hay `[::]:443`. Không có gì nghe ở 5432 hay 6379.

**Ghi vào CR:** digest của 3 image (lấy từ `grep -n 'image:'`).

**Lưu ý:**
- Ghim digest ngay sau khi pull, nên về sau compose không tự kéo bản khác.
- Kiểm cấu hình HAProxy bằng `docker run` thường, không dùng `docker compose run`. Lý do: `compose run` gắn cùng IP cố định 172.19.10.10, sẽ trùng IP khi proxy đang chạy.
- Dòng đầu kiểm đủ 4 file. Thiếu file nào thì dừng (`MISSING … - STOP`); nếu để Docker tự mount, nó tạo *thư mục* thay cho file còn thiếu.
- Pull lỗi hoặc không đọc được digest thì dừng (`NO_DIGEST … - STOP`), không ghi dòng `image:` hỏng vào compose.

### P7. Kiểm từ ngoài và kiểm luật `/health`
Từ máy trạm 10.69.68.8 (Claude chạy, chỉ đọc):
```bash
openssl s_client -connect 172.31.245.120:443 -servername uat-wfm.pcce3uat.com </dev/null 2>/dev/null | openssl x509 -noout -subject -enddate
curl -sk -o /dev/null -w '%{http_code}\n' --resolve uat-wfm.pcce3uat.com:443:172.31.245.120 https://uat-wfm.pcce3uat.com/
curl -s -o /dev/null -w '%{http_code} %{redirect_url}\n' http://172.31.245.120/
for p in 5432 6379 8080 8443; do timeout 4 bash -c "</dev/tcp/172.31.245.120/$p" && echo "$p OPEN" || echo "$p closed"; done
R='--resolve uat-wfm.pcce3uat.com:443:172.31.245.120'
curl -sk $R -o /dev/null -w 'health %{http_code}\n' https://uat-wfm.pcce3uat.com/health/live
curl -sk $R -o /dev/null -w 'swagger %{http_code}\n' https://uat-wfm.pcce3uat.com/Swagger/index.html
curl -sk $R --path-as-is -o /dev/null -w 'dotdot %{http_code}\n' https://uat-wfm.pcce3uat.com/api/../health/live
```
Trên VM (Đăng chạy, chỉ đọc):
```bash
curl -sk -o /dev/null -w 'lo %{http_code}\n' https://127.0.0.1/health/live
PX=$(docker inspect --format '{{.State.Pid}}' wfm-proxy-1)
nsenter -t "$PX" -n curl -sk -o /dev/null -w 'netns %{http_code}\n' https://172.19.10.10:8443/health/live
cd /opt/wfm && docker compose logs --tail=10 proxy
```
**Mong đợi:**
- Chứng chỉ tạm `CN=uat-wfm.pcce3uat.com`.
- `/` trả `503`, vì chưa có FE.
- HTTP trả `301` sang `https://…`.
- Cả 4 cổng 5432, 6379, 8080, 8443 đều `closed`.
- Từ máy trạm: `health 503` (qua được luật, nhưng chưa có API), `swagger 403`, `dotdot 400`.
- Trên VM:
  - `lo 503`: đi qua docker-proxy, nguồn 172.19.10.1, qua được luật [SL];
  - `netns 403`: lệnh chạy trong network namespace của proxy, nguồn 172.19.10.10, nằm ngoài dải admin. Đây là phép thử cho thấy luật `/health` chặn được nguồn lạ.
- Log proxy:
  - các lệnh từ máy trạm hiện client `10.69.68.8`. Nếu chỉ thấy 172.19.10.1 thì IP nguồn không được giữ: dừng lại, vì khi đó luật `/health` mất tác dụng;
  - mỗi dòng chỉ có method và path, không có query string.

### P8. Dựng image BE, FE từ source đúng commit
Chưa có tag và chưa có image (#134, #135), nên dựng ngay trên VM, từ source tải theo mã commit [TL L179]. Commit và nguồn tải: xem §2, phần Image tự dựng.

**P8a. Tải source, chép lên VM (Đăng làm trên máy trạm).**
1. Đăng nhập GitLab trên máy trạm, mở 3 link dưới để tải; Chrome mặc định lưu vào `Downloads`. Không chép vào vault, vì gitleaks báo source BE có secret (#145).
   - BE: `https://gitlab.smbbasebs.com/ai-wfm/basebs-be-ai-wfm/-/archive/c0922c44b069c3c559639510271d411da8957dcb/basebs-be-ai-wfm-c0922c44b069c3c559639510271d411da8957dcb.tar.gz`
   - FE: `https://gitlab.smbbasebs.com/ai-wfm/basebs-fe-ai-wfm/-/archive/39542d31503b94b920414378cb85628d40b4c701/basebs-fe-ai-wfm-39542d31503b94b920414378cb85628d40b4c701.tar.gz`
   - DB: `https://gitlab.smbbasebs.com/ai-wfm/basebs-db-ai-wfm/-/archive/c71fbec31d5d24a695ffc68a6b3bed886f8bc2cd/basebs-db-ai-wfm-c71fbec31d5d24a695ffc68a6b3bed886f8bc2cd.tar.gz`
2. Claude kiểm trên máy trạm, chỉ đọc: commit ID ghi trong mỗi file phải khớp commit đã chốt. Sau đó tính sha256, ghi file `SHA256SUMS` (xuống dòng kiểu LF) cạnh 3 file, và ghi sha256 vào bảng Kết quả.
3. Đăng chép 4 file lên VM bằng `baseuser`:

```powershell
cd "$env:USERPROFILE\Downloads"
scp basebs-be-ai-wfm-c0922c44b069c3c559639510271d411da8957dcb.tar.gz basebs-fe-ai-wfm-39542d31503b94b920414378cb85628d40b4c701.tar.gz basebs-db-ai-wfm-c71fbec31d5d24a695ffc68a6b3bed886f8bc2cd.tar.gz SHA256SUMS baseuser@172.31.245.120:/data/wfm/release/uat-20261204/
```

**P8b. Dựng image (Đăng chạy trên VM, quyền root).** Chạy mất khoảng 10–30 phút [SL].
```bash
#!/bin/bash
set -euo pipefail
TAG=uat-20261204
R=/data/wfm/release/$TAG
B=/data/wfm/build
L=/root/cr-wfm-app
BE_SHA=c0922c44b069c3c559639510271d411da8957dcb
FE_SHA=39542d31503b94b920414378cb85628d40b4c701
DB_SHA=c71fbec31d5d24a695ffc68a6b3bed886f8bc2cd
cd "$R"
sha256sum -c SHA256SUMS
cid() { python3 -c 'import sys,tarfile; print(tarfile.open(sys.argv[1]).pax_headers.get("comment",""))' "$1"; }
for x in be:$BE_SHA fe:$FE_SHA db:$DB_SHA; do
  n=${x%%:*}; s=${x#*:}
  if [ "$(cid basebs-$n-ai-wfm-$s.tar.gz)" = "$s" ]; then echo "COMMIT_OK $n"; else echo "COMMIT_MISMATCH $n - STOP"; exit 1; fi
done
[ ! -e "$B" ] || { echo "BUILD_DIR_EXISTS $B - STOP"; exit 1; }
A=$(df -BG --output=avail "$(docker info --format '{{.DockerRootDir}}')" | tail -1 | tr -dc 0-9)
echo "FREE_DOCKER_ROOT ${A}G"
[ "$A" -ge 30 ] || { echo "LOW_DISK - STOP"; exit 1; }
install -d -m 700 "$B" "$B/be" "$B/fe"
tar -xzf basebs-be-ai-wfm-$BE_SHA.tar.gz -C "$B/be" --strip-components=1 --no-same-owner
tar -xzf basebs-fe-ai-wfm-$FE_SHA.tar.gz -C "$B/fe" --strip-components=1 --no-same-owner
tar -xOzf basebs-db-ai-wfm-$DB_SHA.tar.gz --wildcards '*/00_create_role_and_databases.sql' > "$R/00_create_role_and_databases.sql"
echo "SQL_CREATE_DB $(grep -c '^CREATE DATABASE' "$R/00_create_role_and_databases.sql")"
cd "$B/be"
if docker build --pull --progress=plain -t localhost/ai-wfm/basebs-be-ai-wfm:$TAG --label org.opencontainers.image.revision=$BE_SHA --label org.opencontainers.image.version=$TAG . > $L/P8-build-be.log 2>&1; then echo BE_BUILD_OK; else echo "BE_BUILD_FAIL - STOP"; exit 1; fi
cd "$B/fe"
if docker build --pull --progress=plain --build-arg RUNTIME_CONFIG=true -t localhost/ai-wfm/basebs-fe-ai-wfm:$TAG --label org.opencontainers.image.revision=$FE_SHA --label org.opencontainers.image.version=$TAG . > $L/P8-build-fe.log 2>&1; then echo FE_BUILD_OK; else echo "FE_BUILD_FAIL - STOP"; exit 1; fi
for i in basebs-be-ai-wfm basebs-fe-ai-wfm; do
  echo -n "$i "; docker image inspect --format '{{.Id}} {{.Os}}/{{.Architecture}} user={{.Config.User}} rev={{index .Config.Labels "org.opencontainers.image.revision"}} size={{.Size}}' localhost/ai-wfm/$i:$TAG
done
docker run --rm --network none --entrypoint id localhost/ai-wfm/basebs-be-ai-wfm:$TAG
docker run --rm --network none --entrypoint sh localhost/ai-wfm/basebs-fe-ai-wfm:$TAG -c 'echo "placeholder_files $(grep -rl __BASEBS_APP_ /usr/share/nginx/html | wc -l)"; ls /docker-entrypoint.d/'
grep -hoE 'FROM [^ ]+@sha256:[0-9a-f]{64}' $L/P8-build-be.log $L/P8-build-fe.log | sort -u || true
sha256sum "$R/00_create_role_and_databases.sql"
df -h /data | sed 1d
```
**Mong đợi:**
- 3 dòng `….tar.gz: OK` (so với `SHA256SUMS`), rồi `COMMIT_OK` cho `be`, `fe`, `db`.
- `FREE_DOCKER_ROOT` từ 30G trở lên [TL L206]; `SQL_CREATE_DB 4`.
- `BE_BUILD_OK`, `FE_BUILD_OK`.
- BE: `linux/amd64 user=app rev=c0922c44…`; FE: `linux/amd64 user=101 rev=39542d31…` (101 là user nginx của image nền [KTC]).
- `uid=1654(app) gid=1654(app) …`: khớp chủ của `config_trains` (P2).
- `placeholder_files` từ 1 trở lên: bundle FE có chỗ trống `__BASEBS_APP_*__` để điền lúc khởi động. Danh sách `/docker-entrypoint.d/` có `40-wfm-runtime-env.sh`.

**Ghi vào CR:** sha256 của file SQL; ID và kích thước 2 image; digest các image nền (các dòng `FROM …@sha256:…`).

**Lưu ý:**
- Nên chạy khối trong `tmux` (Ubuntu Server thường có sẵn [KTC]): gõ `tmux new -s p8`, rồi chạy như mọi khối. Mất SSH hay VPN thì build vẫn chạy; vào lại bằng `tmux attach -t p8`.
- Build lỗi thì dừng. Đăng gửi Claude 50 dòng cuối của log: `tail -50 /root/cr-wfm-app/P8-build-be.log` (hoặc `P8-build-fe.log`). Log build không chứa giá trị nào của P3, vì build không đọc `wfm.env` hay `/opt/wfm/secrets`.
- Chạy lại P8: trước hết chạy Rollback P8, vì khối dừng ở `BUILD_DIR_EXISTS` nếu còn thư mục cũ. Mỗi lần chạy lại tính là 1 lần thử lại; tối đa 2 lần.
- Docker Hub giới hạn số lần kéo của người dùng ẩn danh [KTC]. P6 và P8 kéo khoảng 6 image. Gặp lỗi `toomanyrequests` thì đợi khoảng 1 giờ rồi chạy lại.
- CI hiện chỉ deploy Lab bằng systemd, chưa thấy job nào build Dockerfile, nên đây có thể là lần đầu Dockerfile được build trên hạ tầng BaseBS [SL].
- Image BE không có driver ODBC của Informix (Dockerfile ghi rõ). Driver này chỉ cần khi nguồn là CCX chạy Informix; VTB dùng HDS (SQL Server) nên không cần.
- `--pull` kéo bản mới nhất của image nền lúc build. Các digest ghi lại cho biết chính xác đã dùng bản nào.

**Rollback P8:**
```bash
docker image rm localhost/ai-wfm/basebs-be-ai-wfm:uat-20261204 localhost/ai-wfm/basebs-fe-ai-wfm:uat-20261204
mv /data/wfm/build /data/wfm/build.rb-$(date +%Y%m%d-%H%M)
```
Build cache và image nền dùng để build được giữ lại, dọn sau qua change (§7).

### Rollback pha P
```bash
cd /opt/wfm && docker compose down
TS=$(date +%Y%m%d-%H%M)
mv /opt/wfm /opt/wfm.rb-$TS
mv /data/wfm/pgdata /data/wfm/pgdata.rb-$TS; mv /data/wfm/redis /data/wfm/redis.rb-$TS
docker image rm localhost/ai-wfm/basebs-be-ai-wfm:uat-20261204 localhost/ai-wfm/basebs-fe-ai-wfm:uat-20261204
[ ! -e /data/wfm/build ] || mv /data/wfm/build /data/wfm/build.rb-$TS
rm -f /etc/sysctl.d/60-wfm.conf; sysctl -w vm.swappiness=60
```
- Không dùng `docker compose down -v` hay `rm -rf`. Thư mục đổi tên sẽ xoá sau, khi Đăng duyệt. Riêng 2 image của P8 thì xoá luôn, vì dựng lại được từ source.
- Cách khác: revert về snapshot S0. VM sẽ tắt khi revert, vì S0 không có memory.

---

## 5. Pha A: cài WFM (chờ G1 và P4b)
**Rủi ro:** TB. Lần chạy đầu của image và migrate trên hạ tầng thật. Tài liệu tự ghi là compose mẫu chưa chạy thử [TL L428, L728].

### A0. Snapshot `S1-pre-app-<YYYYMMDD>`
- Chụp trên vCenter: không memory, không quiesce. Ghi lại task Completed.
- Lúc đó VM có 2 snapshot (S0, S1).
- Rollback A0: xoá S1, sau khi CR xong và chạy ổn 7 ngày; việc xoá này đi qua change.

### A1. Kiểm image đã dựng ở P8, bật file compose app
```bash
#!/bin/bash
set -euo pipefail
[ -f /opt/wfm/ca/ca-bundle.crt ] || { echo "MISSING ca/ca-bundle.crt - STOP (chua chay P4b)"; exit 1; }
chk() {
  i=localhost/ai-wfm/$1:uat-20261204
  docker image inspect --format '{{.ID}} {{.Os}}/{{.Architecture}} user={{.Config.User}} hc={{with .Config.Healthcheck}}{{json .Test}}{{end}}' "$i"
  r=$(docker image inspect --format '{{index .Config.Labels "org.opencontainers.image.revision"}}' "$i")
  if [ "$r" = "$2" ]; then echo "REV_OK $1"; else echo "REV_MISMATCH $1 $r - STOP"; exit 1; fi
}
chk basebs-be-ai-wfm c0922c44b069c3c559639510271d411da8957dcb
chk basebs-fe-ai-wfm 39542d31503b94b920414378cb85628d40b4c701
printf 'COMPOSE_FILE=docker-compose.yml:docker-compose.app.yml\nWFM_REGISTRY=localhost\nWFM_FE_REPO=basebs-fe-ai-wfm\nWFM_TAG=uat-20261204\n' > /opt/wfm/.env
cd /opt/wfm && docker compose config -q && echo COMPOSE_OK
grep -c 'pull_policy: never' docker-compose.app.yml
```
**Mong đợi:**
- 2 dòng `linux/amd64`, mỗi dòng có `REV_OK` theo sau.
- BE `user=app` (uid 1654, đã kiểm ở P8 [TL L197]); `hc=` là lệnh `curl -fsS http://localhost:8080/health/live`.
- FE `user=101`; `hc=` rỗng [KTC].
- `COMPOSE_OK`; dòng cuối ra `2`.

**Lưu ý:**
- Dòng đầu dừng nếu chưa có `ca-bundle.crt` (chưa chạy P4b). Từ A3, container `api` mount file này; thiếu file thì Docker tạo thư mục thay vào.
- Label commit sai thì khối dừng trước khi ghi `.env`, nên compose vẫn chỉ chạy phần nền.
- Rev 3.1: template dùng `{{.ID}}`, đúng tên trường trong struct của Docker CLI. Rev 3 dùng `{{.Id}}` (tên key trong JSON): template không chạy được trên struct, nên Docker chuyển sang đọc JSON thô với `missingkey=error`. Image FE không có HEALTHCHECK, JSON không có key `Healthcheck`, nên lệnh lỗi và khối dừng (A1 lần 1). Đã tái hiện lỗi và thử bản sửa trên Docker 29.7.2 ở máy trạm ngày 05/12: chạy được cả khi image không có HEALTHCHECK hay không có `User`. VM dùng Docker 29.10.1.

**Rollback:** đưa `.env` về `COMPOSE_FILE=docker-compose.yml`. Image giữ nguyên; muốn xoá thì dùng Rollback P8.

### A2. Tạo role và 4 database
Dùng file `Script Khởi Tạo DB/00_create_role_and_databases.sql` của repo DB, commit `c71fbec3` [TL L257, L265]. P8 đã tách file này ra `/data/wfm/release/uat-20261204/`, tên không dấu. Nội dung (đọc trên GitLab 04/12): `CREATE ROLE wfm_app LOGIN;` không kèm mật khẩu, và 4 lệnh `CREATE DATABASE … OWNER wfm_app`. File không chứa mật khẩu.
```bash
cd /opt/wfm
docker compose exec -T postgres psql -U postgres -v ON_ERROR_STOP=1 -f - < /data/wfm/release/uat-20261204/00_create_role_and_databases.sql; echo "SQL_RC=$?"
docker compose exec -T postgres psql -U postgres -Atc "select rolname, rolsuper, rolcreatedb from pg_roles where rolname='wfm_app';"
if [ "$(docker compose exec -T postgres psql -U postgres -Atc "select count(*) from pg_roles where rolname='wfm_app' and rolcanlogin and not rolsuper;")" = 1 ]; then
  printf "ALTER ROLE wfm_app WITH PASSWORD '%s';\n" "$(cat /opt/wfm/secrets/pg_wfm_app.txt)" | docker compose exec -T postgres psql -U postgres -v ON_ERROR_STOP=1 -q && echo PW_SET
else
  echo "ROLE_MISSING - STOP"
fi
docker compose exec -T postgres psql -U postgres -Atc "select datname, pg_get_userbyid(datdba) from pg_database where datname in ('W01','W02','W03','WFM_Hangfire') order by 1;"
```
**Mong đợi:**
- `SQL_RC=0`.
- `wfm_app|f|f`: role có tồn tại, không phải superuser, không có `CREATEDB`.
- `PW_SET`.
- 4 dòng `W01|wfm_app`, `W02|wfm_app`, `W03|wfm_app`, `WFM_Hangfire|wfm_app`.

**Lưu ý:**
- Mật khẩu đi qua stdin, không nằm trên dòng lệnh.
- Câu `ALTER ROLE` mà lỗi thì PostgreSQL ghi cả câu lệnh, kèm mật khẩu, vào log của container. Vì vậy khối chỉ chạy `ALTER ROLE` khi đếm được đúng 1 role `wfm_app` có quyền login và không phải superuser. Nếu vẫn lỗi: đổi mật khẩu khác, và không chép log ra ngoài.
- DB thuộc owner khác `wfm_app` thì dừng, hỏi dev (#136). Từ PostgreSQL 15, PUBLIC không còn quyền CREATE trên schema `public`; DB không thuộc `wfm_app` thì `migrate` (chạy bằng `wfm_app`) sẽ lỗi `permission denied for schema public` [KTC].
- Nếu dev chọn cách không dùng script (cấp `CREATEDB` để `migrate` tự tạo DB) thì phải bổ sung CR.

**Rollback:**
```bash
docker compose exec -T postgres psql -U postgres -c 'DROP DATABASE "W01"'   # lam tuong tu cho W02, W03, WFM_Hangfire
```
Chỉ chạy khi chưa có dữ liệu, và Đăng phải duyệt riêng lệnh xoá này. Cách khác: revert về S1.

### A3. Migrate lần đầu [TL §10.1]
```bash
cd /opt/wfm
umask 077
read -rs -p 'WFM root password (Dang go): ' P1; echo
read -rs -p 'Nhap lai: ' P2; echo
if [ -z "$P1" ] || [ "$P1" != "$P2" ]; then echo "PW_EMPTY_OR_MISMATCH - STOP"; unset P1 P2; exit 1; fi
export WFM_SEED_ROOT_PASSWORD="$P1"; unset P1 P2
docker compose run --rm -T -e WFM_SEED_ROOT_PASSWORD api migrate --bootstrap > /root/cr-wfm-app/A3-migrate.log 2>&1; echo "MIGRATE_RC=$?"
unset WFM_SEED_ROOT_PASSWORD
ls -ln /root/cr-wfm-app/A3-migrate.log
grep -ciE 'error|exception|fail' /root/cr-wfm-app/A3-migrate.log; tail -25 /root/cr-wfm-app/A3-migrate.log
```
**Mong đợi:**
- `MIGRATE_RC=0`.
- File log quyền 600.
- Log có các dòng áp dụng migration cho W01, W02, W03 và Hangfire, có tạo `root@wfm.local` và shard `local` [TL L412–414].

**Lưu ý:**
- Đăng gõ mật khẩu root 2 lần ở dấu nhắc; mật khẩu không hiện ra, không vào lịch sử shell.
- Để trống hoặc 2 lần gõ khác nhau thì khối dừng. Lý do: để trống thì app tự sinh mật khẩu và in ra một lần [TL L407], tức là in vào file log và lên màn hình qua `tail`.
- `-T`: không cấp TTY, nên log không lẫn ký tự điều khiển.
- Migrate chạy bằng `docker compose run`, nên đọc `wfm.env` giống hệt lúc chạy.
- Lỗi `database "W01" does not exist` hoặc lỗi thiếu `ShardSecrets__local`: dừng, xem [TL L424].

**Rollback:** revert về S1 (cách sạch nhất). Hoặc `DROP` 4 database rồi chạy lại A2; lệnh xoá này phải được duyệt riêng.

### A4. Chạy API, worker, FE
```bash
cd /opt/wfm
for f in ca/ca-bundle.crt wfm.env web.env; do [ -f "$f" ] || { echo "MISSING $f - STOP"; exit 1; }; done
docker compose config -q && docker compose up -d
sleep 60
docker compose ps
docker compose logs --since 5m api 2>&1 | grep -E 'Hangfire role of this replica|Unsafe Production configuration|Now listening' | head
docker compose logs --since 5m api 2>&1 | grep -ciE '(^|[^[:alpha:]])(fail|crit|err|error|ftl|fatal)([^[:alpha:]]|$)'
docker compose logs --since 5m --no-log-prefix api 2>&1 | head -20
P=$(docker inspect --format '{{.State.Pid}}' wfm-api-1)
for t in 172.31.245.53/1433 172.31.245.56/8445 172.31.245.56/5223; do
  nsenter -t "$P" -n timeout 3 bash -c "</dev/tcp/$t" && echo "API_EGRESS_OK $t" || echo "API_EGRESS_FAIL $t"
done
```
**Mong đợi:**
- Cả 5 container `running`; `api` `healthy` (nếu image có HEALTHCHECK).
- Log có `Hangfire role of this replica: ClientAndServer`.
- Log **không** có `Unsafe Production configuration` [TL L451, L454].
- Lệnh đếm lỗi ra `0`. 20 dòng log đầu cho biết app ghi log theo kiểu nào (console .NET dùng `fail:`, `crit:`; Serilog dùng `[ERR]`, `[FTL]`). Lệnh đếm không hợp với kiểu đó thì sửa ở rev sau.
- `API_EGRESS_OK` cho cả 3 đích: container `api` tới được HDS 1433, Finesse 8445 và 5223 trước khi sang pha B.

**Lưu ý:**
- Thiếu `ca-bundle.crt` (chưa chạy P4b) thì khối dừng. Nếu để Docker tự mount, nó tạo thư mục thay cho file, và `api` không chạy được.
- Lệnh `docker compose up -d` chỉ tạo thêm `api` và `web`. 3 container nền giữ nguyên, vì image đã được ghim từ P6.

**Rollback:** `docker compose stop api web`.

### A5. Kiểm health và đăng nhập
Từ máy trạm (Claude chạy, chỉ đọc):
```bash
R='--resolve uat-wfm.pcce3uat.com:443:172.31.245.120'
curl -sk $R -o /dev/null -w 'live %{http_code}\n'  https://uat-wfm.pcce3uat.com/health/live
curl -sk $R -o /dev/null -w 'ready %{http_code}\n' https://uat-wfm.pcce3uat.com/health/ready
curl -sk $R -o /dev/null -w 'HEALTH %{http_code}\n' https://uat-wfm.pcce3uat.com/HEALTH/ready
curl -sk $R -o /dev/null -w 'fe %{http_code}\n' https://uat-wfm.pcce3uat.com/
curl -sk $R -o /dev/null -w 'root %{http_code}\n' https://uat-wfm.pcce3uat.com/root/login
curl -sk $R -o /dev/null -w 'swagger %{http_code}\n' https://uat-wfm.pcce3uat.com/Swagger/index.html
curl -sk $R -D - -o /dev/null https://uat-wfm.pcce3uat.com/health/live | grep -ic '^x-trace-id'
curl -sk $R -D - -o /dev/null https://uat-wfm.pcce3uat.com/health/ready | grep -ic '^x-trace-id'
```
**Mong đợi:**
- `live`, `ready` và `HEALTH` đều `200`, vì máy trạm nằm trong dải admin.
- `fe` và `root` `200`; `swagger` `403`.
- 2 lệnh đếm `X-Trace-Id` đều ra `1`. Header này do API gắn, nginx của FE không có. Ra `0` nghĩa là `/health` đang rơi vào FE: dừng, xem lại luật `is_health` của HAProxy.

**Đăng tự làm:**
1. Thêm dòng `172.31.245.120 uat-wfm.pcce3uat.com` vào file hosts của máy trạm. Chỉ cần làm nếu chưa có bản ghi DNS.
2. Mở `https://uat-wfm.pcce3uat.com/root/login`, đăng nhập `root@wfm.local`.
3. **Đổi mật khẩu root ngay**, lưu vào password manager [TL L526].

**Trên VM:**
```bash
cd /opt/wfm && docker compose logs --since 10m api 2>&1 | grep -iE 'login' | tail -3
docker compose logs api 2>&1 | grep -c access_token; docker compose logs proxy 2>&1 | grep -c access_token
```
**Mong đợi:**
- IP của người đăng nhập là 10.69.68.8, không phải 172.19.10.10. Như vậy là `KnownProxies` đúng.
- 2 lệnh đếm `access_token` (chỉ đếm, không in dòng log) đều ra `0`. Log proxy không ghi query string nên phải ra `0`. Log API ra lớn hơn 0 nghĩa là app ghi JWT vào log: báo dev, không chép log ra ngoài.

### A5a. Sửa script điền cấu hình FE lúc khởi động (rev 3.2)
**Vì sao có bước này.** A5 trên VM (05/12 11:53) chưa đạt: Đăng không đăng nhập được `/root/login`. 3 lần kiểm chỉ đọc (dòng A5 ở Kết quả) cho thấy:
- FE gửi `POST /root/__BASEBS_APP_KONG_URL__/__BASEBS_APP_SERVICE_SETTING_ROOT__/api/auth/login`. Đường dẫn này không khớp luật `is_api`, nên rơi vào `be_web` và nginx trả `405`. Request không tới `api`.
- Trong container `web` còn nguyên 37 placeholder `__BASEBS_APP_*__`, giống hệt image gốc, kể cả `__BASEBS_APP_API_URL__`. Log khởi động có dòng chạy `40-wfm-runtime-env.sh` nhưng thiếu dòng `wfm-runtime-env: injected …`, tức script thoát sớm ở chỗ "không có file".
- **Lỗi 1 (đã xác minh trên VM):** image chạy trên `nginx-unprivileged:1.27-alpine`, `grep` là BusyBox và không có `--include`. Lệnh `grep -rlE … --include='*.js' --include='*.html'` báo lỗi (`rc=2`), lỗi bị nuốt bởi `2>/dev/null || true`, nên danh sách file rỗng. Bỏ `--include` thì tìm được 2 file: `assets/index-*.js`, `firebase-messaging-sw.js`.
- **Lỗi 2 (tái hiện trên máy trạm, nginx:alpine):** sửa được lỗi 1 thì `sed -i` lại hỏng ở `firebase-messaging-sw.js`. Thư mục `/usr/share/nginx/html` thuộc root (755), container chạy uid 101, nên `sed -i` không tạo được file tạm (`can't create temp file … Permission denied`). Script có `set -eu` nên sẽ thoát lỗi, và entrypoint nginx dừng container.
- `web.env` **không thiếu biến**: theo `src/shared/config/env.ts` (FE `39542d31`), `KONG_URL` và `SERVICE_*` để trống thì FE dùng `${API_URL}/<prefix>`, ví dụ `https://uat-wfm.pcce3uat.com/setting-root/api/auth/login`. Đường dẫn này khớp `is_api` của HAProxy.
- Trên Lab, FE chạy dạng file tĩnh qua nginx systemd, không qua image này, nên lỗi chưa lộ ra (xem [[2026-12-04-wfm-review-huong-dan-trien-khai]], câu 11).

**Cách sửa:** mount một bản `40-wfm-runtime-env.sh` đã sửa đè lên script trong image. Image giữ nguyên. Bản sửa:
- tìm file bằng `find … -name '*.js' -o -name '*.html'` rồi `grep -l`;
- gom các lệnh thay vào 1 file sed, ghi kết quả ra file tạm trong `/tmp`, rồi `cat` đè nội dung file gốc (file thuộc uid 101 nên ghi được; không cần quyền trên thư mục);
- in số biến, số file, số file còn placeholder; còn placeholder thì thoát lỗi;
- chạy lần 2 (container restart, không tạo lại) thì báo "no placeholder left" và thoát 0.

Đã thử trên Docker 29.7.2 ở máy trạm, image `nginx:alpine` (BusyBox), cây thư mục giống image WFM (thư mục gốc của root, file thuộc 101, chạy bằng uid 101): bản gốc thoát 0 mà không thay gì; bản gốc bỏ `--include` lỗi `sed -i`; bản sửa thay hết (còn 0), chạy lần 2 vẫn 0, giá trị có `|`, `&`, `\` giữ đúng. sha256 bản sửa: `e1af31fb58a13066df35982da693d87f796778a3199cab1ddd1f3b63d3b54a1c`.

**Impact:** chỉ tạo lại container `web` (`--no-deps`), FE gián đoạn vài giây. `api`, `postgres`, `redis`, `proxy` không đổi. UAT chưa có người dùng.

```bash
set -euo pipefail
cd /opt/wfm
W=/opt/wfm/web/40-wfm-runtime-env.sh
M='      - /opt/wfm/web/40-wfm-runtime-env.sh:/docker-entrypoint.d/40-wfm-runtime-env.sh:ro'
echo '--- kiem truoc ---'
if [ -e "$W" ]; then echo "STOP: da co $W"; exit 1; fi
if [ "$(grep -c '^    env_file: /opt/wfm/web.env$' docker-compose.app.yml)" != 1 ]; then echo 'STOP: dong env_file cua web khong dung 1'; exit 1; fi
if grep -q '40-wfm-runtime-env' docker-compose.app.yml; then echo 'STOP: compose da co mount'; exit 1; fi
docker compose exec -T web sh -c 'find /usr/share/nginx/html -type f -exec grep -lE "__BASEBS_APP_[A-Z0-9_]+__" {} + | xargs ls -ln'
echo '--- ghi script sua ---'
install -d -m 755 /opt/wfm/web
cat > "$W" <<'WFMRTENV'
#!/bin/sh
# Ban sua tam cho UAT VTB (CR-WFM-APP rev 3.2), mount de len /docker-entrypoint.d/40-wfm-runtime-env.sh.
# Ban goc: docker/40-wfm-runtime-env.sh o FE commit 39542d31. Hai loi cua ban goc tren image alpine:
#  1. grep cua BusyBox khong co --include -> grep bao loi, bi nuot boi 2>/dev/null || true -> khong thay gi.
#  2. /usr/share/nginx/html thuoc root (755), container chay uid 101 -> sed -i khong tao duoc file tam
#     canh firebase-messaging-sw.js. Ban nay ghi de noi dung (cat > file) thay vi sed -i.
# Thay __BASEBS_APP_<NAME>__ bang gia tri bien moi truong BASEBS_APP_<NAME> (chuoi rong neu khong dat).
set -eu

HTML_DIR="${HTML_DIR:-/usr/share/nginx/html}"
PAT='__BASEBS_APP_[A-Z0-9_]+__'

escape() {
  printf '%s' "$1" | sed -e 's/[\\|&]/\\&/g'
}

files=$(find "$HTML_DIR" -type f \( -name '*.js' -o -name '*.html' \) -exec grep -lE "$PAT" {} +) || true
if [ -z "$files" ]; then
  echo "wfm-runtime-env: no placeholder left (already injected or image built without RUNTIME_CONFIG)"
  exit 0
fi

names=$(grep -hoE "$PAT" $files | sort -u | sed -e 's/^__//' -e 's/__$//')
sedf=$(mktemp)
tmp=$(mktemp)
trap 'rm -f "$sedf" "$tmp"' EXIT

for name in $names; do
  value=$(printenv "$name" || true)
  printf 's|__%s__|%s|g\n' "$name" "$(escape "$value")" >> "$sedf"
done

for file in $files; do
  sed -f "$sedf" "$file" > "$tmp"
  cat "$tmp" > "$file"
done

left=$(grep -lE "$PAT" $files | wc -l)
echo "wfm-runtime-env: injected $(echo "$names" | wc -w) variable(s) into $(echo "$files" | wc -w) file(s); files with placeholder left: $left"
[ "$left" -eq 0 ]
WFMRTENV
chmod 755 "$W"
echo "e1af31fb58a13066df35982da693d87f796778a3199cab1ddd1f3b63d3b54a1c  $W" | sha256sum -c
echo '--- them mount vao web ---'
cp -p docker-compose.app.yml docker-compose.app.yml.bak-rev32
sed -i 's|^    env_file: /opt/wfm/web.env$|&\n    volumes:\n      - /opt/wfm/web/40-wfm-runtime-env.sh:/docker-entrypoint.d/40-wfm-runtime-env.sh:ro|' docker-compose.app.yml
diff docker-compose.app.yml.bak-rev32 docker-compose.app.yml || true
if [ "$(grep -cxF -- "$M" docker-compose.app.yml)" != 1 ]; then echo 'STOP: them mount khong dung, chay Rollback A5a'; exit 1; fi
docker compose config -q && echo COMPOSE_OK
echo '--- tao lai rieng web ---'
docker compose up -d --no-deps web
sleep 15
docker compose ps web
docker compose logs --since 2m --no-log-prefix web 2>&1 | grep -E 'wfm-runtime-env' || echo NO_RUNTIME_ENV_LOG
echo "placeholder_left $(docker compose exec -T web sh -c 'grep -rhoE "__BASEBS_APP_[A-Z0-9_]+__" /usr/share/nginx/html | wc -l')"
echo "api_url_files $(docker compose exec -T web sh -c 'grep -rl "https://uat-wfm.pcce3uat.com" /usr/share/nginx/html | wc -l')"
```
**Mong đợi:**
- Không có dòng `STOP`. `ls -ln` liệt kê 2 file (`assets/index-*.js`, `firebase-messaging-sw.js`) thuộc uid 101.
- `40-wfm-runtime-env.sh: OK`. `diff` chỉ có 2 dòng thêm (`volumes:` và dòng mount). `COMPOSE_OK`.
- `docker compose ps web`: `Up`, không phải `Restarting`.
- Log `web`: `wfm-runtime-env: injected 37 variable(s) into 2 file(s); files with placeholder left: 0`.
- `placeholder_left 0`; `api_url_files` từ `1` trở lên.

**Sau đó:** Đăng tải lại trang `https://uat-wfm.pcce3uat.com/root/login` (Ctrl+F5), đăng nhập, đổi mật khẩu root; rồi chạy lại khối "Trên VM" của A5. Claude kiểm thêm log `proxy` (chỉ đọc): `POST /setting-root/api/auth/login` phải vào `be_api/api`.

**Lưu ý:**
- Đây là bản vá phía vận hành cho UAT. Lỗi gốc nằm trong `docker/40-wfm-runtime-env.sh` của FE: báo dev sửa ([[open-questions]] #148). Khi đổi image FE: dev đã sửa thì bỏ mount (qua change); chưa sửa thì so lại script trong image mới với bản này.
- `firebase-messaging-sw.js` nhận giá trị FCM rỗng, đúng như `web.env` (chưa dùng thông báo đẩy).

**Rollback A5a:**
```bash
cd /opt/wfm && cp -p docker-compose.app.yml.bak-rev32 docker-compose.app.yml && docker compose config -q && docker compose up -d --no-deps web && rm -f /opt/wfm/web/40-wfm-runtime-env.sh && docker compose ps web
```
Rollback đưa `web` về đúng trạng thái trước A5a (FE còn placeholder, chưa đăng nhập được).

### A6. Sao lưu hằng ngày [TL §7.4]
```bash
#!/bin/bash
set -euo pipefail
cat > /usr/local/sbin/wfm-pgdump <<'EOF'
#!/bin/bash
set -euo pipefail
umask 077
D=/data/backup/wfm/$(date +%Y%m%d-%H%M)
mkdir -p "$D"
cd /opt/wfm
docker compose exec -T postgres pg_dumpall -U postgres --globals-only > "$D/globals.sql"
for db in W01 W02 W03 WFM_Hangfire; do
  docker compose exec -T postgres pg_dump -U postgres -Fc -d "$db" > "$D/$db.dump"
  docker compose exec -T postgres pg_restore -l < "$D/$db.dump" > /dev/null
done
tar -C /opt -czf "$D/opt-wfm.tgz" wfm
( cd "$D" && sha256sum -- * > SHA256SUMS )
find /data/backup/wfm -mindepth 1 -maxdepth 1 -type d -name '20*' -mtime +14 -exec rm -rf {} +
echo "WFM_BACKUP_OK $D"
EOF
chmod 700 /usr/local/sbin/wfm-pgdump
cat > /etc/systemd/system/wfm-pgdump.service <<'EOF'
[Unit]
Description=WFM UAT pg_dump
Requires=docker.service
After=docker.service
[Service]
Type=oneshot
ExecStart=/usr/local/sbin/wfm-pgdump
EOF
cat > /etc/systemd/system/wfm-pgdump.timer <<'EOF'
[Unit]
Description=WFM UAT pg_dump daily
[Timer]
OnCalendar=*-*-* 01:30:00
Persistent=true
[Install]
WantedBy=timers.target
EOF
systemd-analyze verify /etc/systemd/system/wfm-pgdump.service /etc/systemd/system/wfm-pgdump.timer
systemctl daemon-reload && systemctl enable --now wfm-pgdump.timer
systemctl start wfm-pgdump.service || echo PGDUMP_START_FAIL; systemctl is-failed wfm-pgdump.service || true
journalctl -u wfm-pgdump.service -n 3 --no-pager; systemctl list-timers wfm-pgdump.timer --no-pager
ls -ln /data/backup/wfm/*/
```
**Mong đợi:**
- Journal có `WFM_BACKUP_OK /data/backup/wfm/<TS>`.
- Thư mục có 6 file (`globals.sql`, 4 file dump, `opt-wfm.tgz`) và `SHA256SUMS`, quyền 600.
- Timer chạy lúc 01:30 hằng ngày.

**Lưu ý:**
- Bản sao lưu nằm cùng host với dữ liệu. Bản ngoài host chờ #120. Thử restore ghi ở mục Việc còn mở.
- `opt-wfm.tgz` chứa cấu hình và secret (`wfm.env`, `secrets/`, `certs/wfm.key`). Thiếu file này thì dữ liệu khôi phục từ dump vẫn dùng được, nhưng mất `Secrets__EncryptionKey` thì phải nhập lại các mật khẩu đã lưu trong WFM [TL L319]. Khi làm bản ngoài host (#120), file này phải được mã hoá.

**Rollback:**
```bash
systemctl disable --now wfm-pgdump.timer
rm /etc/systemd/system/wfm-pgdump.* /usr/local/sbin/wfm-pgdump
systemctl daemon-reload
```

### A7. Thử khởi động lại VM
Mục đích: lúc boot, Docker không theo `depends_on`, nên `api` có thể lên trước `postgres`. Cần biết cả stack có tự lên lại đủ không.
```bash
systemctl reboot
```
Sau khi VM lên lại, Đăng đăng nhập lại và gõ `set +H`:
```bash
cd /opt/wfm && sleep 120 && docker compose ps
docker compose logs --since 5m api 2>&1 | grep -ciE '(^|[^[:alpha:]])(fail|crit|err|error|ftl|fatal)([^[:alpha:]]|$)'
systemctl list-timers wfm-pgdump.timer --no-pager
```
Từ máy trạm: chạy lại 3 lệnh `live`, `ready`, `HEALTH` của A5.

**Mong đợi:**
- Cả 5 container `running`; `postgres` và `redis` `healthy`.
- 3 lệnh health ra `200`.
- Timer `wfm-pgdump` vẫn có lịch chạy lúc 01:30.
- Sau 5 phút mà `api` vẫn khởi động lại liên tục thì dừng, báo lại.

**Rollback:** bước này không đổi cấu hình. Nếu stack không tự lên đủ: `cd /opt/wfm && docker compose up -d`, rồi ghi vào Việc còn mở để sửa thứ tự khởi động.

---

## 6. Pha B: tích hợp (chờ G0, G4, G6)
**Rủi ro:** TB. Phần đọc HDS có thể làm nặng AW/HDS UAT, nên lượt quét đầu chạy ngoài giờ test của team PCCE.

| # | Việc | Người làm | Verify | Rollback |
|---|---|---|---|---|
| B1 | **Chứng chỉ chính thức:**<br>• Đăng hoặc admin AD dùng `wfm.csr` (từ P4) để xin chứng chỉ template Web Server từ `pcce3uat-UAT-AD-CA`, rồi chép `wfm.crt` vào `/opt/wfm/certs/`.<br>• Kiểm chứng chỉ: `openssl verify -CAfile /opt/wfm/ca/pcce3uat-UAT-AD-CA.crt wfm.crt`.<br>• Kiểm khớp khoá: so `openssl x509 -noout -pubkey -in wfm.crt \| sha256sum` với `openssl pkey -in wfm.key -pubout \| sha256sum`.<br>• Ghi tại chỗ: `cat wfm.crt ../ca/pcce3uat-UAT-AD-CA.crt wfm.key > wfm.pem`, rồi `docker compose restart proxy`.<br>• Khi máy người dùng đã tin CA UAT: đặt `WFM_HSTS=max-age=31536000; includeSubDomains`, rồi `docker compose up -d web` | Đăng / admin AD; Claude gõ lệnh | `openssl s_client` thấy issuer là CA UAT, `Verify return code: 0` (dùng CA UAT) | Ghi lại `wfm.pem` từ chứng chỉ tạm. Chứng chỉ tạm đã hết hạn thì chạy lại P4a (dùng lại khoá cũ), rồi `docker compose restart proxy` |
| B2 | **Bản ghi A/PTR** `uat-wfm.pcce3uat.com` → 172.31.245.120 trên AD UAT .20 | Đăng / admin AD (change trên AD) | `nslookup uat-wfm.pcce3uat.com 172.31.245.20` | Xoá bản ghi |
| B3 | **Tạo tenant VTB UAT** theo §14.2: số agent theo hợp đồng, shard `local`, tài khoản quản trị. Múi giờ `Asia/Ho_Chi_Minh` (§15.1). Lệnh chi tiết: mục rev 3.4 bên dưới | Đăng (Đăng xác nhận 06/12 tự làm phần Triển khai, #142) | Đăng nhập tenant `/login` được | Khoá tenant trên `/root` |
| B4 | **HDS** (§15.2):<br>• Trên giao diện: máy chủ `uat-awds.pcce3uat.com`, cổng 1433, tên CSDL, SQL login chỉ đọc. Người giữ tài khoản tự nhập.<br>• Trên VM: `sed -i 's/^Integration__Scan__Enabled=false$/Integration__Scan__Enabled=true/' /opt/wfm/wfm.env && docker compose up -d api`.<br>• Gặp lỗi TLS: dừng, xin duyệt riêng cho `Integration__Sources__TrustServerCertificate=true` [TL L578]. **Rev 3.4 thay bằng B4a–B4d bên dưới** | Đăng (SQL login, giao diện) + Claude (VM) | Nút kiểm kết nối đạt; tab Lịch chạy và Nhật ký có lượt quét thành công; số cuộc gọi khớp CUIC | Đặt lại `false`, `docker compose up -d api`; tắt quét trên giao diện |
| B5 | **Finesse** (§15.3):<br>• Trên giao diện: máy chủ `uat-finesse.pcce3uat.com`, REST 8445, XMPP **5223 TLS**, tài khoản supervisor riêng, team ID.<br>• Trên VM: `Integration__AgentState__Enabled=true`, cách làm như B4. **Rev 3.4 thay bằng B5a–B5c bên dưới** | Đăng (AD, PCCE, giao diện) + Claude (VM) | Đổi trạng thái 1 agent test, màn Tuân thủ thấy trong vài giây [TL L585] | Như B4 |
| B6 | **Người dùng vào web.** Đăng xác nhận 06/12: người dùng là khách hàng VTB (UAT). Còn thiếu: dải mạng phía VTB, đường vào (FG FHN1 hay reverse proxy UAT .75), DNS và việc máy VTB tin CA `pcce3uat-UAT-AD-CA` | net-warden, CR riêng (#121) | — | — |

### Pha B1–B2 (rev 3.3): chứng chỉ chính thức và bản ghi DNS
Tách khỏi pha B theo đề nghị của Đăng (05/12 ~14:30), vì B1, B2 chỉ cần Đăng hoặc admin AD UAT, không cần G0, G4. Mã duyệt riêng: **"DUYỆT CR-WFM-APP-B1-B2"**, chỉ có hiệu lực **sau khi** mục này được trình.

**Mục tiêu:**
- B2: `uat-wfm.pcce3uat.com` phân giải ra 172.31.245.120 trên DNS UAT (A và PTR), để người dùng UAT không phải sửa file hosts.
- B1: HAProxy dùng chứng chỉ do `pcce3uat-UAT-AD-CA` cấp, thay chứng chỉ tự ký (P4a). Khoá giữ nguyên, CSR đã sinh ở P4a. Đóng G6.

**Impact:**
- B2: thêm 1 bản ghi A, 1 bản ghi PTR vào DNS tích hợp AD của domain UAT `pcce3uat.com` (1 DC `uat-ad`). Không đụng bản ghi khác. PCCE3 PROD không dùng domain này.
- B1: CA UAT cấp 1 chứng chỉ template Web Server. Trên VM: ghi đè `wfm.pem` tại chỗ và `docker compose restart proxy`, FE và API gián đoạn vài giây. UAT chưa có người dùng.
- Không bật HSTS ở bước này: máy người dùng chưa chắc tin CA UAT (giữ `WFM_HSTS=max-age=0`).

**Đường đi đã kiểm (05/12 14:3x, Claude, chỉ đọc từ máy trạm):** tới 172.31.245.20 cổng 445, 5985, 80 mở; 3389 đóng. `http://172.31.245.20/certsrv/` trả `401` với `Negotiate`, `NTLM` (IIS 10): có Certificate Web Enrollment. Nên B1 dùng certsrv từ trình duyệt máy trạm, không phải chép file qua console.

#### B2. Bản ghi A và PTR (trên console `uat-ad`, PowerShell quyền admin)
Kiểm trước (chỉ đọc):
```powershell
Resolve-DnsName uat-wfm.pcce3uat.com -Server 127.0.0.1 -ErrorAction SilentlyContinue
Get-DnsServerZone | Where-Object { $_.ZoneName -eq 'pcce3uat.com' -or $_.IsReverseLookupZone } | Format-Table ZoneName,ZoneType,IsDsIntegrated,IsReverseLookupZone
Resolve-DnsName 172.31.245.120 -Server 127.0.0.1 -ErrorAction SilentlyContinue
```
Mong đợi: chưa có bản ghi `uat-wfm`, chưa có PTR cho .120; có zone `pcce3uat.com` và 1 zone ngược chứa 172.31.245.x (`.20` đã có PTR). Không có zone ngược thì bỏ `-CreatePtr`, ghi PTR vào Việc còn mở, **không tạo zone**.

Thực hiện:
```powershell
Add-DnsServerResourceRecordA -ZoneName pcce3uat.com -Name uat-wfm -IPv4Address 172.31.245.120 -CreatePtr -PassThru
Resolve-DnsName uat-wfm.pcce3uat.com -Server 127.0.0.1
Resolve-DnsName 172.31.245.120 -Server 127.0.0.1
```
Verify (Claude, từ máy trạm, chỉ đọc): `Resolve-DnsName uat-wfm.pcce3uat.com -Server 172.31.245.20 -TcpOnly` ra 172.31.245.120; PTR .120 ra `uat-wfm.pcce3uat.com`.

Rollback B2:
```powershell
Remove-DnsServerResourceRecord -ZoneName pcce3uat.com -RRType A -Name uat-wfm -RecordData 172.31.245.120 -Force
$f = '120.245.31.172.in-addr.arpa'
$z = Get-DnsServerZone | Where-Object { $_.IsReverseLookupZone -and $f.EndsWith('.' + $_.ZoneName) } | Sort-Object { $_.ZoneName.Length } -Descending | Select-Object -First 1
Remove-DnsServerResourceRecord -ZoneName $z.ZoneName -RRType Ptr -Name $f.Substring(0, $f.Length - $z.ZoneName.Length - 1) -Force
```

Ai gõ: Claude gõ qua VMware Workstation console `UAT_AD_172.31.245.20` (Đăng đăng nhập sẵn, như P-1), hoặc Đăng tự gõ. Khối chỉ ASCII.

#### B1. Chứng chỉ chính thức
**B1a (VM, chỉ đọc): lấy CSR.**
```bash
C=/opt/wfm/certs
openssl req -in $C/wfm.csr -noout -subject -verify
echo "csr_pub  $(openssl req -in $C/wfm.csr -noout -pubkey | sha256sum | cut -c1-64)"
echo "key_pub  $(openssl pkey -in $C/wfm.key -pubout | sha256sum | cut -c1-64)"
cat $C/wfm.csr
```
Mong đợi: `verify OK`; `csr_pub` = `key_pub` (CSR khớp khoá đang dùng); in ra khối `BEGIN CERTIFICATE REQUEST`. CSR là dữ liệu công khai, chép ra được.

**B1b (Đăng, trình duyệt máy trạm): xin chứng chỉ qua certsrv.**
1. Mở `http://172.31.245.20/certsrv/`, đăng nhập tài khoản domain `pcce3uat.com` có quyền Enroll template Web Server (Đăng tự gõ mật khẩu). Trang dùng HTTP, xác thực Negotiate/NTLM: mật khẩu không gửi dạng rõ, nhưng nội dung trang không mã hoá [KTC]; chỉ làm qua VPN.
2. Request a certificate → advanced certificate request → dán toàn bộ CSR (từ B1a) → Certificate Template: **Web Server** → Submit.
3. Chọn **Base 64 encoded** → Download certificate (lưu vào `Downloads`, tên mặc định `certnew.cer`). Không tải certificate chain.
4. Trang báo "pending" (CA cần duyệt tay) thì dừng, báo lại, không tự duyệt.

**B1c (VM): lắp chứng chỉ.** Claude đọc `certnew.cer` (chỉ đọc), kiểm subject/issuer/SAN ở máy trạm, điền nội dung PEM vào chỗ `<…>` của khối dưới, gửi Đăng khối đầy đủ kèm sha256 trước khi chạy. Ngoài nội dung PEM, khối giữ đúng như đã duyệt.
```bash
set -euo pipefail
C=/opt/wfm/certs
CA=/opt/wfm/ca/pcce3uat-UAT-AD-CA.crt
cat > $C/wfm.crt <<'WFMCRT'
<noi dung PEM chung chi CA UAT cap o B1b, Claude dien sau khi Dang tai ve>
WFMCRT
chmod 600 $C/wfm.crt
openssl x509 -in $C/wfm.crt -noout -subject -issuer -enddate -ext subjectAltName
openssl verify -CAfile $CA $C/wfm.crt
a=$(openssl x509 -in $C/wfm.crt -noout -pubkey | sha256sum); b=$(openssl pkey -in $C/wfm.key -pubout | sha256sum)
if [ "$a" != "$b" ]; then echo 'KEY_MISMATCH - STOP'; exit 1; fi; echo KEY_MATCH
if [ -e $C/wfm.pem.selfsigned.bak ]; then echo 'STOP: da co ban backup'; exit 1; fi
cp -p $C/wfm.pem $C/wfm.pem.selfsigned.bak
cat $C/wfm.crt $CA $C/wfm.key > $C/wfm.pem
ls -ln $C/wfm.pem $C/wfm.pem.selfsigned.bak
cd /opt/wfm && docker compose restart proxy && sleep 5 && docker compose ps proxy
echo | openssl s_client -connect 127.0.0.1:443 -servername uat-wfm.pcce3uat.com -CAfile $CA 2>/dev/null | grep -E '^subject=|^issuer=|Verify return code'
```
**Mong đợi:**
- Subject `CN = uat-wfm.pcce3uat.com`, SAN `DNS:uat-wfm.pcce3uat.com`; issuer `pcce3uat-UAT-AD-CA`.
- `wfm.crt: OK` (openssl verify), `KEY_MATCH`.
- `wfm.pem` giữ `0:99` `640` (ghi đè tại chỗ); có `wfm.pem.selfsigned.bak`.
- `proxy` Up; `s_client`: issuer là CA UAT, `Verify return code: 0 (ok)`.
- Máy trạm (Claude, chỉ đọc): `curl --cacert` CA UAT tới `https://uat-wfm.pcce3uat.com/health/live` ra `200` không cần `-k`; health, `/root/login` vẫn `200`.

**Lưu ý:**
- `openssl verify` sai hoặc khoá không khớp thì khối dừng trước khi đụng `wfm.pem`.
- Ghi `wfm.pem` bằng `cat >` để giữ inode (Quy tắc 3); container `proxy` thấy file mới sau restart.
- Sau B1: xoá chứng chỉ tạm và bản `.bak` sau 7 ngày, qua change (đã có ở Việc còn mở).

**Rollback B1:**
```bash
C=/opt/wfm/certs; cat $C/wfm.pem.selfsigned.bak > $C/wfm.pem && cd /opt/wfm && docker compose restart proxy && docker compose ps proxy
```
Thu hồi chứng chỉ trên CA (`certutil -revoke <serial> 4`) chỉ khi cần, qua change riêng.

**Thứ tự:** B2 → B1a → B1b → B1c. B2 và B1 độc lập; B2 lỗi thì B1 vẫn làm được (vẫn dùng file hosts).

### Pha B3–B5 (rev 3.4): tenant, HDS, Finesse
Đủ điều kiện từ 08/12: G0 đóng và #142 đóng (Đăng xác nhận 06/12); G4 chuyển sang Đăng tự làm (Đăng trả lời 08/12: "Anh tự tạo" SQL login HDS và tài khoản supervisor Finesse). Mã duyệt riêng: **"DUYỆT CR-WFM-APP-B3-B5"**, chỉ có hiệu lực **sau khi** mục này được trình. Mã này áp dụng cho B3, B4a–B4d, B5a–B5c và rollback viết dưới đây. B6 không thuộc mã này.

**Mục tiêu:**
- B3: có tenant VTB UAT, đăng nhập `/login` được.
- B4: WFM quét lịch sử cuộc gọi từ HDS UAT bằng một SQL login chỉ đọc.
- B5: WFM nhận trạng thái agent từ Finesse UAT bằng một supervisor riêng.

**Impact:**
- B3: chỉ trong WFM (database W01–W03 trên VM).
- B4a, trên `uat-awds` (.53, AW-HDS-DDS của PCCE UAT): thêm 1 SQL login và 1 user trong database HDS, quyền `db_datareader`.
  - Không đổi chế độ xác thực của SQL Server, không restart dịch vụ.
  - Lượt quét đầu đọc nhiều: chạy ngoài giờ test của team PCCE.
- B5a, trên AD UAT và PCCE UAT:
  - thêm 1 user AD trong `pcce3uat.com`;
  - thêm 1 agent có cờ Supervisor, không skill group, không thiết bị;
  - gán agent đó làm supervisor của các team cần theo dõi.
  - Không đổi agent, skill group, routing đang có. Agent mới chiếm 1 chỗ trong số agent cấu hình của PCCE UAT [SL].
- B4b, B4d, B5b, trên VM: sửa 1 dòng `wfm.env`, rồi `docker compose up -d api` tạo lại container `api`.
  - API ngừng khoảng 10–30 giây.
  - Khoá DataProtection nằm trong container nên mất (#147); người đang đăng nhập có thể phải đăng nhập lại [SL].
- Không đụng PCCE3 PROD (G0).

**Đã kiểm từ trước (chỉ đọc):**
- A4: container `api` tới được HDS 1433, Finesse 8445 và 5223.
- P4b: Finesse cổng 8445 gửi CA UAT mới (`3469BBA7…D56A`); cổng 5223 kiểm bằng bundle của container ra `Verify return code: 0`. Vậy phía Finesse không vướng CA cũ `FB124797…`. Phía HDS chưa biết: SQL Server thường dùng chứng chỉ tự sinh; phần kiểm trước của B4a cho biết.

**Ai làm:**
- Đăng làm B3, B4a, B4c, B5a, B5c (giao diện, SSMS, AD) và tự gõ mọi mật khẩu. Mật khẩu lưu vào password manager, không ghi vào vault.
- Claude chạy khối trên VM (B4b, B4d, B5b) qua tab Terminal như Quy tắc 1, chạy khối `Bv` (chỉ đọc), và ghi kết quả.

**Thứ tự:** B3 → B4a → B4b → B4c (→ B4d chỉ khi B4c báo lỗi chứng chỉ) → B5a → B5b → B5c. Bước nào không đạt thì dừng, báo lại, không sang bước sau.

**Tên:** SQL login `wfmuser2` (Đăng chốt 08/12: "tạo user mới đi: đặt wfmuser2 cho tiện"; login `wfmuser` có sẵn trên HDS UAT, không đụng); user AD `svc_wfm_sup` (đề xuất, Đăng đổi được).

#### B3. Tạo tenant (Đăng, trình duyệt) [TL §14]
1. Mở `https://uat-wfm.pcce3uat.com/root/login`, đăng nhập `root@wfm.local`. Nếu chưa đổi mật khẩu root ở A5 thì đổi ngay [TL L526].
2. **Tenant → Tạo tenant**:
   - **Thông tin liên hệ:** tên tenant (đề xuất `VTB UAT`), email quản trị (cũng là tên đăng nhập), điện thoại;
   - **Giấy phép:** loại **Dùng thử**, số agent theo phạm vi UAT (Đăng điền; vault chưa có số này);
   - **Hạ tầng:** Shard **Tự chọn shard còn chỗ** (chỉ có `local`), bật **Cho phép đăng nhập**;
   - **Tài khoản quản trị:** Đăng đặt mật khẩu.
3. Chờ vài chục giây cho hệ thống cấp tenant. Mở `https://uat-wfm.pcce3uat.com/login`, đăng nhập bằng tài khoản quản trị tenant.
4. **Cài đặt › Cấu hình chung:** múi giờ `Asia/Ho_Chi_Minh` [TL §15.1].

**Verify:**
- Tenant có trong danh sách ở `/root`; đăng nhập `/login` được; múi giờ đã lưu.
- Khối `Bv` (Claude, chỉ đọc): log `api` có dòng cấp tenant, không có lỗi. Dòng đăng nhập ghi IP máy của Đăng (10.69.68.8), không phải 172.19.10.10, tức `KnownProxies` đúng (đóng việc mở "Kiểm `KnownProxies`").

**Rollback B3:** trên `/root`, tắt **Cho phép đăng nhập** của tenant. Xoá tenant không thuộc CR này.

#### B4a. SQL login chỉ đọc trên HDS UAT (Đăng, trên `uat-awds`)
Kiểm trước (chỉ đọc), PowerShell quyền admin:
```powershell
Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Microsoft SQL Server\MSSQL*.MSSQLSERVER\MSSQLServer\SuperSocketNetLib' | Select-Object PSPath,Certificate,ForceEncryption
```
Kiểm trước (chỉ đọc), SSMS đăng nhập Windows:
```sql
SELECT SERVERPROPERTY('ProductVersion') AS ver, SERVERPROPERTY('IsIntegratedSecurityOnly') AS win_only;
SELECT name, state_desc FROM sys.databases WHERE name LIKE '%[_]hds' OR name LIKE '%[_]awdb';
SELECT name, type_desc, is_disabled FROM sys.server_principals WHERE name LIKE '%wfm%';
```
**Mong đợi:**
- `win_only = 0`, tức SQL Server cho đăng nhập bằng SQL login. Ra `1` thì **dừng**: muốn bật chế độ hỗn hợp phải restart SQL Server, việc đó là change riêng, hỏi team PCCE trước.
- Đúng 1 database `pcce_hds`, `ONLINE` (ảnh SSMS Đăng gửi 08/12: SQL Server 15.0.2000.5, có `pcceInventory`, `pcce_awdb`, `pcce_hds`).
- Chỉ có login `wfmuser` (có sẵn từ trước, kiểm 08/12; không đụng), chưa có `wfmuser2`.
- `Certificate` rỗng nghĩa là SQL Server dùng chứng chỉ tự sinh, khi đó B4c gần như chắc báo lỗi chứng chỉ (dự kiến phải sang B4d) [SL]. Có thumbprint thì ghi lại để xem CA nào cấp.

Thực hiện (SSMS). Đăng gõ mật khẩu ngay trong cửa sổ truy vấn. Không lưu file `.sql`, đóng cửa sổ không lưu.
```sql
USE [master];
CREATE LOGIN [wfmuser2] WITH PASSWORD = N'<Dang go>', DEFAULT_DATABASE = [pcce_hds], CHECK_POLICY = ON, CHECK_EXPIRATION = OFF;
USE [pcce_hds];
CREATE USER [wfmuser2] FOR LOGIN [wfmuser2];
ALTER ROLE [db_datareader] ADD MEMBER [wfmuser2];
```
Verify (SSMS, chỉ đọc):
```sql
USE [pcce_hds];
SELECT dp.name AS member, r.name AS role_name FROM sys.database_role_members m JOIN sys.database_principals r ON r.principal_id = m.role_principal_id JOIN sys.database_principals dp ON dp.principal_id = m.member_principal_id WHERE dp.name = 'wfmuser2';
EXECUTE AS LOGIN = 'wfmuser2';
SELECT HAS_PERMS_BY_NAME(DB_NAME(), 'DATABASE', 'INSERT') AS can_insert;
SELECT TOP 1 1 AS can_read FROM dbo.t_Termination_Call_Detail;
REVERT;
SELECT AgentTeamID, EnterpriseName FROM pcce_awdb.dbo.t_Agent_Team WHERE EnterpriseName LIKE 'VTB%' ORDER BY AgentTeamID;
```
**Mong đợi:**
- Chỉ 1 dòng: `wfmuser2`, `db_datareader`.
- `can_insert = 0`.
- `can_read = 1` (hoặc không báo lỗi quyền): login đọc được bảng cuộc gọi của HDS.
- Dòng cuối chạy bằng quyền admin, sau `REVERT`: danh sách team VTB trong `pcce_awdb` (kiểm 08/12: bảng team trong `pcce_hds` không ra team VTB nào). Đây là bảng cấu hình, không phải dữ liệu khách hàng; Đăng chọn team cần theo dõi cho B5a và ghi lại `AgentTeamID`.

**Lưu ý:**
- Quyền `db_datareader` cho đọc mọi bảng của database HDS, không cho ghi. Tài liệu không nêu WFM đọc những bảng nào, nên chưa thu hẹp hơn được; muốn thu hẹp thì hỏi dev danh sách bảng (Việc còn mở).
- `CHECK_EXPIRATION = OFF`: mật khẩu tài khoản dịch vụ không tự hết hạn, tránh feed tự ngừng. Đăng tự đặt lịch đổi.

**Rollback B4a:**
```sql
USE [pcce_hds]; DROP USER [wfmuser2];
USE [master]; DROP LOGIN [wfmuser2];
```

#### B4b. Bật cờ quét HDS (VM, khối `B4b`)
```bash
#!/bin/bash
set -euo pipefail
cd /opt/wfm
n=$(grep -c '^Integration__Scan__Enabled=false$' wfm.env || true)
if [ "$n" != "1" ]; then echo "STOP: khong thay dong Scan=false (n=$n)"; exit 1; fi
sed -i 's/^Integration__Scan__Enabled=false$/Integration__Scan__Enabled=true/' wfm.env
grep -E '^Integration__(Scan|AgentState)__Enabled=' wfm.env
stat -c '%U:%G %a %s' wfm.env
docker compose config -q
docker compose up -d api
sleep 45
docker compose ps api
docker compose logs --since 2m api 2>&1 | grep -ciE '(^|[^[:alpha:]])(fail|crit|err|error|ftl|fatal)([^[:alpha:]]|$)' || true
```
**Mong đợi:**
- `Integration__Scan__Enabled=true`, `Integration__AgentState__Enabled=false`.
- `wfm.env` vẫn `root:root 600`, ngắn hơn trước 1 byte (`false` thành `true`).
- `api` Up (healthy). Lệnh đếm lỗi ra `0`.
- Máy trạm (Claude, chỉ đọc): `/health/live`, `/health/ready` ra `200`.

**Lưu ý:** `grep -E` chỉ in 2 dòng cờ, không in secret (Quy tắc 2). `wfm.env` không phải file bind-mount, nên dùng `sed -i` được (Quy tắc 3).

**Rollback B4b:**
```bash
cd /opt/wfm && sed -i 's/^Integration__Scan__Enabled=true$/Integration__Scan__Enabled=false/' wfm.env && docker compose up -d api && docker compose ps api
```

#### B4c. Khai HDS trên giao diện (Đăng) [TL §15.2]
1. Đăng nhập tenant, vào **Cài đặt › Tích hợp và hệ thống › Kết nối tổng đài › PCCE › Kết nối**.
2. Máy chủ `uat-awds.pcce3uat.com`, cổng `1433`, tên CSDL `pcce_hds`, tài khoản `wfmuser2`; Đăng gõ mật khẩu.
3. Bấm nút kiểm kết nối.
4. Đạt thì bật quét. Lượt quét đầu chạy ngoài giờ test của team PCCE.

**Verify:**
- Nút kiểm kết nối đạt; tab **Lịch chạy** và **Nhật ký** có lượt quét thành công.
- Số cuộc gọi của 1 ngày, 1 hàng đợi khớp báo cáo CUIC (Đăng so).
- Khối `Bv` (Claude, chỉ đọc): log `api` không có lỗi kết nối HDS.

**Báo lỗi chứng chỉ** (thông báo có `certificate`, `SSL` hoặc `The certificate chain was issued by an authority that is not trusted`): dừng, sang B4d. Lỗi khác (đăng nhập sai, timeout): dừng, báo lại, không sang B4d.

**Rollback B4c:** tắt quét trên giao diện, xoá thông tin kết nối.

#### B4d. Bỏ kiểm chứng chỉ SQL Server của HDS (VM, khối `B4d`; chỉ chạy khi B4c báo lỗi chứng chỉ)
Cách tạm mà tài liệu cho phép [TL L578].
- **Đánh đổi:** bỏ kiểm chứng chỉ thì máy nào trong VLAN 245 giả được HDS cũng nhận được mật khẩu SQL login của WFM [SL]. Chấp nhận được ở UAT, vì login chỉ đọc dữ liệu UAT.
- **Cách đúng, làm sau:** cấp cho SQL Server của HDS một chứng chỉ do CA UAT cấp. Việc đó cần restart SQL Server, là change riêng với team PCCE (Việc còn mở).
```bash
#!/bin/bash
set -euo pipefail
cd /opt/wfm
if grep -q '^Integration__Sources__TrustServerCertificate=' wfm.env; then echo 'STOP: da co bien TrustServerCertificate'; exit 1; fi
[ -z "$(tail -c1 wfm.env)" ] || echo >> wfm.env
echo 'Integration__Sources__TrustServerCertificate=true' >> wfm.env
grep -E '^Integration__' wfm.env | grep -vi secret
stat -c '%U:%G %a %s' wfm.env
docker compose config -q
docker compose up -d api
sleep 45
docker compose ps api
```
**Mong đợi:**
- In ra 3 dòng: `Integration__Scan__Enabled=true`, `Integration__AgentState__Enabled=false` và `Integration__Sources__TrustServerCertificate=true`. `grep -vi secret` loại dòng `Integration__Webhook__Secret`.
- `wfm.env` vẫn `root:root 600`; `api` Up.
- Sau đó Đăng bấm lại nút kiểm kết nối ở B4c. Kiểm lại phần Verify của B4c.

**Rollback B4d:**
```bash
cd /opt/wfm && sed -i '/^Integration__Sources__TrustServerCertificate=true$/d' wfm.env && docker compose up -d api && docker compose ps api
```

#### B5a. Supervisor riêng cho WFM (Đăng, trên AD UAT và PCCE UAT)
**Claude xem cceadmin 08/12 (chỉ đọc, `https://172.31.245.53/cceadmin`, phiên `uat pcceadmin` của Đăng; chỉ mở xem, bấm Cancel, không lưu):**
- Form agent PCCE 12 (mở xem `vtb.sup01`): Username dạng `<tên>@pcce3uat.com`, First/Last Name, Agent ID (hệ thống cấp), Description, Department, Site, Desk Settings, Team; bên phải có **Is Supervisor**, **Enable SSO**, **Login Enabled**, **Change Password** (mật khẩu lưu trên CCE). Tab **Supervised Teams** có nút `+` để gán team: gán team cho supervisor làm ngay trên form agent.
- Có sẵn 8 supervisor, đều không bật SSO, có ô mật khẩu CCE. Vì vậy supervisor ở PCCE UAT nhiều khả năng đăng nhập Finesse bằng mật khẩu CCE, **không cần user AD** [SL]. Chưa kiểm user AD của các supervisor có sẵn; Đăng kiểm bằng lệnh chỉ đọc dưới đây trước bước 1.
- Team liên quan VTB: `VTB_UAT` (9 agent, 5 supervisor), `VTB_UAT02` (16 agent, 5 supervisor), `VTB_UAT03` (0 agent, 1 supervisor). Danh sách không hiện ID; lấy ID ở phần Verify của B4a.
- **Kiểm 08/12:** `vtb.sup01` **có** user AD (`OU=PCCE_User`), nên giữ bước 1, đặt user ở `OU=PCCE_User,DC=pcce3uat,DC=com`. Đăng nhập Finesse dùng mật khẩu AD hay mật khẩu CCE: chưa rõ [KTC], kiểm ở phần Verify.
- **Sửa bước:** bước 1 (user AD) làm như viết. Bước 2 làm theo form trên: Username `svc_wfm_sup@pcce3uat.com`, tích Is Supervisor, không tích Enable SSO, tích Login Enabled, Change Password (Đăng gõ), Desk Settings như supervisor VTB đang có, Team để trống hoặc `VTB_UAT03`; bước 3 gán team trong tab Supervised Teams của chính agent này.

Kiểm user AD của supervisor có sẵn (chỉ đọc, PowerShell trên máy join domain `pcce3uat.com`, ví dụ `uat-awds`):
```powershell
([adsisearcher]'(|(sAMAccountName=vtb.sup01)(userPrincipalName=vtb.sup01@pcce3uat.com))').FindAll() | ForEach-Object { $_.Path }
```
Không ra dòng nào: supervisor không cần user AD, bỏ bước 1.

Kiểm trước (chỉ đọc), PowerShell admin trên `uat-ad`:
```powershell
Get-ADUser -Filter "SamAccountName -like '*wfm*'" | Format-Table SamAccountName,Enabled,DistinguishedName
```
Mong đợi: chưa có user nào. Đăng chọn OU (cùng OU với tài khoản dịch vụ hoặc supervisor UAT khác, nếu có).

1. **User AD** (`uat-ad`, PowerShell admin; Đăng thay `<OU>` và gõ mật khẩu ở dấu nhắc):
```powershell
New-ADUser -Name svc_wfm_sup -SamAccountName svc_wfm_sup -UserPrincipalName svc_wfm_sup@pcce3uat.com -Path '<OU>' -AccountPassword (Read-Host -AsSecureString 'Mat khau svc_wfm_sup') -Enabled $true -PasswordNeverExpires $true -Description 'AI-WFM UAT Finesse supervisor (CR-WFM-APP B5a)'
Get-ADUser svc_wfm_sup -Properties PasswordNeverExpires | Format-List SamAccountName,UserPrincipalName,Enabled,PasswordNeverExpires,DistinguishedName
```
2. **Agent Supervisor**, trên Unified CCE Administration của PCCE UAT (thường ở AW `uat-awds`, đường dẫn `/cceadmin`) [KTC]:
   - **Users › Agents › New**: tạo agent mới, tích **Supervisor**, gắn với tài khoản domain `svc_wfm_sup@pcce3uat.com`;
   - không gán skill group, không gán thiết bị hay extension;
   - ghi lại **Agent ID** do hệ thống cấp. Tên các ô có thể khác trên PCCE 12 [KTC].
3. **Teams:** mở từng team cần theo dõi (ID lấy ở B4a), thêm `svc_wfm_sup` vào danh sách **Supervisors**. Không đổi danh sách agent của team.

**Verify** (Đăng, trình duyệt, chỉ đọc):
- Mở `https://uat-finesse.pcce3uat.com:8445/finesse/api/User/<Agent ID>`, đăng nhập bằng `svc_wfm_sup` khi trình duyệt hỏi.
- XML trả về có `<role>Supervisor</role>` trong `<roles>`, và `<teams>` liệt kê đúng các team đã gán.
- Cấu hình mới có thể mất vài phút mới sang Finesse. Báo `401` hoặc không có role Supervisor sau 10 phút thì dừng, báo lại.

**Rollback B5a:**
- gỡ `svc_wfm_sup` khỏi danh sách Supervisors của từng team;
- xoá agent trên Unified CCE Administration;
- `Disable-ADAccount svc_wfm_sup` (xoá user AD thì đi change riêng).

#### B5b. Bật cờ trạng thái agent (VM, khối `B5b`)
```bash
#!/bin/bash
set -euo pipefail
cd /opt/wfm
n=$(grep -c '^Integration__AgentState__Enabled=false$' wfm.env || true)
if [ "$n" != "1" ]; then echo "STOP: khong thay dong AgentState=false (n=$n)"; exit 1; fi
sed -i 's/^Integration__AgentState__Enabled=false$/Integration__AgentState__Enabled=true/' wfm.env
grep -E '^Integration__' wfm.env | grep -vi secret
stat -c '%U:%G %a %s' wfm.env
docker compose config -q
docker compose up -d api
sleep 45
docker compose ps api
docker compose logs --since 2m api 2>&1 | grep -ciE '(^|[^[:alpha:]])(fail|crit|err|error|ftl|fatal)([^[:alpha:]]|$)' || true
```
**Mong đợi:**
- `Integration__Scan__Enabled=true`, `Integration__AgentState__Enabled=true`; có thêm dòng `TrustServerCertificate` nếu đã chạy B4d.
- `wfm.env` vẫn `root:root 600`; `api` Up; lệnh đếm lỗi ra `0`.

**Rollback B5b:**
```bash
cd /opt/wfm && sed -i 's/^Integration__AgentState__Enabled=true$/Integration__AgentState__Enabled=false/' wfm.env && docker compose up -d api && docker compose ps api
```

#### B5c. Khai Finesse trên giao diện (Đăng) [TL §15.3]
1. **Cài đặt › Tích hợp và hệ thống › Kết nối tổng đài › Finesse › Kết nối:**
   - Máy chủ Finesse `uat-finesse.pcce3uat.com`. Máy chủ dự phòng để trống, vì UAT chỉ có 1 node.
   - XMPP cổng **5223**, chọn TLS ngay từ đầu. Cổng 5222 đang đóng.
   - REST cổng `8445`.
2. Tài khoản `svc_wfm_sup`, Đăng gõ mật khẩu; ID các team đã gán ở B5a.
3. Bật **Bật nhận trạng thái Agent**.

**Verify:**
- Đăng đổi trạng thái 1 agent test trên Finesse Desktop UAT. Màn **Tuân thủ** thấy trạng thái mới trong vài giây [TL L585].
- Khối `Bv` (Claude, chỉ đọc): log `api` có kết nối Finesse, không có lỗi XMPP hay chứng chỉ.
- Lỗi chứng chỉ Finesse: dừng, báo lại. Không tự đặt `Integration__AgentState__TrustServerCertificate`, vì P4b đã cho thấy container tin chứng chỉ Finesse.

**Rollback B5c:** tắt **Bật nhận trạng thái Agent**, xoá thông tin kết nối.

#### Bv. Đọc log `api` (VM, chỉ đọc; dùng sau B3, B4c, B4d, B5c)
```bash
#!/bin/bash
cd /opt/wfm
docker compose ps api
docker compose logs --since 30m --no-log-prefix api 2>&1 | grep -iE 'tenant|provision|login|pcce|hds|scan|finesse|xmpp|agentstate|certificate|ssl|tls' | sed -E 's/(password|pwd|secret|token)=[^; ]*/\1=***/Ig' | tail -40
docker compose logs api 2>&1 | grep -c access_token
```
**Mong đợi:** như phần Verify của từng bước. Lệnh cuối ra `0` (log không ghi JWT, như A5). `sed` che mọi chuỗi dạng `password=`, `secret=`, `token=` nếu app có ghi.

---

## 7. Việc còn mở
- [x] Kiểm chéo rev 1 (app-ops, độc lập, 04/12): 24 mục, đã sửa hết trong rev 2.
- [x] Chốt mô hình triển khai (#146): chiều 04/12, Đăng chốt tự cài theo tài liệu (Docker Standalone), lấy đúng commit tài liệu nêu, tự dựng image (rev 3).
- [ ] Đăng báo anh QuangBA: VM `uat-wfm` đang được cài bằng Docker theo CR này, để anh không deploy chồng lên VM.
- [x] Đăng duyệt pha P rev 3 ("DUYỆT CR-WFM-APP-P"), 04/12 ~17:12.
- [x] Đăng tải 3 file source (P8a), 17:08–17:09; Claude kiểm commit ID và sha256 (~17:30), ghi `SHA256SUMS`. Việc scp lên VM theo dõi ở bảng Kết quả.
- [ ] Đăng lưu `Secrets__EncryptionKey` và 3 mật khẩu vào password manager, sau P3.
- [x] Đối chiếu fingerprint CA UAT trên AD (P-1, #141): đạt 05/12 ~10:13 trên console `uat-ad`, thumbprint `3469BBA7…D56A` khớp.
- [ ] **Ưu tiên: thu hồi chứng chỉ template User cấp nhầm ở B1b lần 1** (06/12 17:15, serial `530000002AAF70FC77533C93EB00010000002A`, `UPN:Administrator@pcce3uat.com`, EKU Client Authentication). Khoá riêng của nó là `wfm.key` trên `uat-wfm`, cũng là khoá HAProxy dùng: ai đọc được khoá này (root trên VM, bản sao lưu `/data/backup/wfm`, `opt-wfm.tgz`) có thể đăng nhập domain UAT bằng chứng chỉ với quyền Administrator, nếu domain cho phép đăng nhập bằng chứng chỉ (PKINIT) [SL]. Thu hồi trên CA (`certutil -revoke 530000002AAF70FC77533C93EB00010000002A 4` rồi `certutil -crl`) qua change riêng trên `uat-ad`, không thuộc CR này. Đăng quyết định 06/12 ~18:02: **để thu hồi sau**.
- [ ] Trước pha B: CA còn chứng chỉ cũ `FB124797…7591` (hạn 13/12/2027), còn P4b chỉ đưa CA mới vào container `api`. Đích nào ở pha B dùng chứng chỉ do CA cũ cấp thì container sẽ không tin. Kiểm chuỗi chứng chỉ của từng đích (HDS .53, Finesse) trước pha B. **08/12:** Finesse đạt (P4b: 8445 gửi CA mới, 5223 `Verify return code: 0`). HDS: xem phần kiểm trước của B4a và kết quả B4c.
- [ ] Nếu phải chạy B4d: cấp cho SQL Server của HDS UAT chứng chỉ do CA UAT cấp (change riêng với team PCCE, cần restart SQL Server), rồi bỏ `Integration__Sources__TrustServerCertificate=true`.
- [ ] Hỏi dev danh sách bảng HDS mà WFM đọc, để thu hẹp quyền của `wfmuser2` (hiện là `db_datareader` cả database).
- [ ] Login `wfmuser` có sẵn trên HDS UAT (thấy 08/12): chưa rõ ai tạo, quyền gì, còn dùng không. Hỏi team PCCE/dev; không đụng trong CR này.
- [ ] Báo dev: form tenant lưu ngày hết hạn lệch 1 ngày (chọn 30/06/2027, lưu 29/06/2027), nghi đổi theo UTC (B3, 08/12).
- [ ] Tạo hàng đợi trong tenant VTB UAT (Cài đặt › Hàng đợi) và gán PQ VTB, rồi so số theo hàng đợi với CUIC `Precision Queue Interval All Fields` (B4c, 08/12). Cần Đăng chốt danh sách PQ của VTB.
- [x] Tạo người dùng agent trong tenant VTB UAT: xong 08/12 (B5c-U), 31 user team UCRMV4, máy lẻ = Login ID, kết nối Finesse dùng supervisor `80090`.
- [ ] Verify Tuân thủ cho team UCRMV4: mã trạng thái, quy tắc, ánh xạ, ca HC đã cấu hình 08/12 (B5c-V). **Bị chặn:** ca HC `IsActive=false`, form Ca không có ô bật, lưới lịch không nhận ca. Cần Đăng chọn: (a) báo dev sửa form/bật ca; (b) change riêng sửa `IsActive` qua API hoặc DB. Sau đó xếp lịch HC cho 31 user (09–11, 14–18, 21–25, 28–31/12), Công bố lịch, đổi Ready/Not Ready agent `80091` trong giờ ca và xem tab Theo dõi có mã nào "chưa khai báo" không.
- [ ] Dọn 4 biến thể không tên của ca HC (`326dcf31`, `4f3b5e50`, `da9a28b0`, `b5ec9752`) và quyết giữ hay bỏ Nhóm ca `UCRMV4 Hành chính` (đang gán cho 80092) (B5c-V). Xoá là change, chờ Đăng.
  - Reason code trên PCCE UAT (cceadmin API `reasoncode`, chỉ đọc, 08/12 23:0x): 37 mã. User-defined: `101` Personal, `102` Breaktime, `103` Call out for Campaign, `104` Call out for IB, `105` CallBack, `106` CC Activities/Meet, `107` Coaching, `108` Contact, `109` Channel-Email, `110` Channel-IC, `10000` Meeting, `10001` Break, `10002` Lunch, `10003` Call Out, 2 mã không có số (Not Interested, Sale Made: mã wrap-up). System-defined: `32767` Call Not Answered (RONA), `50002` Connection Failure, `50003` Device Error, `50004` Inactivity Timeout, `20003` Agent Logout Request, `999` Supervisor Initiated, cùng các mã hệ thống khác.
  - Gán cho team UCRMV4 (cceadmin › Teams › UCRMV4 › Team Resources, chỉ xem, 08/12): **Not Ready 10 mã** `101`–`110` (bộ đánh số "1. Call out for IB" … "9. CC Activities/Meet" và `110` Channel-IC); Sign Out Reasons trống; Wrap-Up Reasons trống. Bộ `10000`–`10003` (Meeting, Break, Lunch, Call Out) không gán cho UCRMV4. Desk Settings `VTB_UAT_Agent_Desk_Settings`: `idleReasonRequired false`, `logoutReasonRequired false`, `agentStateAfterRONA notReady`, `workModeTimer 15`; nên agent có thể Not Ready không kèm mã, và RONA sinh `NOT_READY_32767`.
  - Đăng xác nhận 08/12: đúng script `Callflow_TestCTI`; có thể VGW cắt số test thành DN khác, Đăng kiểm 09/12.
- [ ] Kiểm DN `2873020208` có trong Target dialed numbers của node DN trong `Callflow_TestCTI` không (Call Type Manager hoặc Call Tracer); nếu không, cuộc gọi vào số test bị Release (B5c-U).
- [ ] Mật khẩu tạm của 31 user WFM (nhập 08/12): Đăng tải danh sách hoặc đặt lại sau; báo team PCCE nếu agent cần đăng nhập WFM.
- [ ] Báo anh Phong / team PCCE: trên PCCE UAT có thêm SQL login `wfmuser2` và supervisor `svc_wfm_sup` cho WFM (sau B4a, B5a).
- [x] Đăng duyệt pha A ("DUYỆT CR-WFM-APP-A"), 05/12 ~10:33.
- [x] Đăng duyệt rev 3.1 (sửa template A1), 05/12 ~11:20, bằng câu "DUYỆT" (xem Phê duyệt).
- [x] Đăng duyệt rev 3.2 (thêm A5a): "DUYỆT CR-WFM-APP-A rev 3.2", 05/12 ~12:10.
- [x] Kiểm `KnownProxies` (mong đợi A5): **đạt 08/12 11:39** (B3, IP `10.69.68.8`). Sau B3, đăng nhập 1 user tenant, đọc IP trong login log của tenant: phải là IP máy người dùng, không phải 172.19.10.10.
- [ ] Báo dev: trang đăng nhập root gọi `/setting-root/api/auth/password-reset/status`, BE không có, rơi vào YARP `*.legacy.invalid` → 502 kèm stack trace WRN ([[open-questions]] #149).
- [ ] Báo dev FE sửa `docker/40-wfm-runtime-env.sh` ([[open-questions]] #148). Khi dev sửa: bỏ mount A5a qua change, rồi kiểm lại placeholder.
- [x] Đủ G1: P8b xong 05/12, image và script đúng commit đã chốt.
- [ ] DataProtection của `api` ([[open-questions]] #147): log A4 báo khoá nằm trong container (`/home/app/.aspnet/DataProtection-Keys`), không mã hoá, mất khi tạo lại container. Hỏi dev app dùng khoá này vào việc gì và cấu hình lưu khoá ra ngoài ra sao. Cần thì bổ sung CR để mount volume. Ở PROD, 2 replica phải dùng chung khoá.
- [ ] Dev trả lời #137–#140. Báo dev sửa mẫu HAProxy trong tài liệu: thiếu luật đưa `/health` vào API (#140).
- [x] Nguồn image cho pha A (#135): tự dựng ở P8 từ source đúng commit (rev 3).
- [ ] Khi dev gắn tag phát hành: so commit của tag với commit đã dựng. Khác thì dựng lại theo tag (lên rev hoặc CR mới).
- [ ] Gitleaks báo có secret trong source BE (#145). Đăng chốt dựng image không chờ dev (04/12). Image chỉ nằm trên VM UAT, không đẩy lên registry nào; source tải về để ngoài vault. Chờ dev xác nhận: nếu là secret thật thì dev thu hồi hoặc đổi.
- [x] Ai làm phần Triển khai, tức tenant và cấu hình tích hợp trên giao diện (#142): Đăng tự làm (06/12); Đăng tự tạo SQL login HDS và supervisor Finesse (08/12).
- [ ] Thử restore bản `pg_dump` lên một database tạm, ghi lại thời gian; làm sau khi có dữ liệu thật.
- [ ] Mỗi lần gói `ca-certificates` của Ubuntu được cập nhật, phải tạo lại `ca-bundle.crt`.
- [ ] Sau B1: xoá chứng chỉ tạm. Xoá thư mục `*.rb-*` nếu có rollback.
- [ ] Sau khi chạy ổn 7 ngày, qua change: xoá `/data/wfm/build`, build cache (`docker builder prune`), image chỉ dùng để build (`dotnet/sdk`, `node`), 3 file source trên máy trạm.
- [ ] Xoá snapshot S0 và S1 sau khi xong và chạy ổn 7 ngày; việc xoá đi qua change.
- [ ] Hạn lưu dữ liệu và kỳ vọng RTO/RPO: hỏi khách hàng khi bàn PROD [TL L633].

## Lịch sử sửa
- **Rev 1 (04/12):** viết theo tài liệu triển khai bản 1.0 (anh Thanh gửi 04/12 11:08) và VM thực tế. Thay khung A0–A9 ở CR cũ.
- **Rev 2 (04/12):** sửa theo kiểm chéo độc lập của app-ops (24 mục). Agent chính đã đối chiếu từng mục với CR và tài liệu.
  - **Lỗi chặn:** `/health*` chưa được đưa vào API. Mẫu HAProxy của tài liệu cũng thiếu luật này [TL L466 so với L477–478]. Đã thêm `use_backend be_api if is_health`; A5 kiểm header `X-Trace-Id`.
  - **P4 tách đôi:** P4a (chứng chỉ tạm, chạy ngay) và P4b (CA UAT, chờ P-1). P-1 thêm thumbprint SHA-1 để so trên `certlm.msc`.
  - **Không để lỗi im lặng:**
    - P6, A1, A4 kiểm đủ file trước khi mount;
    - P6 dừng khi không đọc được digest;
    - P4b ghi chuỗi chứng chỉ ra file trước khi tách, tránh SIGPIPE.
  - **HAProxy:**
    - chỉ publish IPv4 (`0.0.0.0`);
    - log không ghi query string;
    - trả 400 cho đường dẫn có `..` hoặc `%2e`. Dùng luật chặn thay cho `normalize-uri`, vì chưa chắc lệnh này ở 3.2 còn phải bật `expose-experimental-directives` hay không;
    - xoá `X-Forwarded-Host` và `Forwarded` của client;
    - network `front` ghim gateway, cấp IP động trong 172.19.10.128/25.
  - **Secret:**
    - A2 chỉ đặt mật khẩu khi đã có role `wfm_app`;
    - A3 bắt gõ mật khẩu 2 lần, không cho để trống, log quyền 600;
    - sao lưu thêm `opt-wfm.tgz`;
    - Đăng lưu `Secrets__EncryptionKey` vào password manager.
  - **Kiểm thêm:**
    - owner của 4 DB (A2);
    - không nghe IPv6 (P6);
    - `/health` từ nguồn ngoài dải admin, thử bằng `nsenter` vào netns của proxy; thử đường dẫn có `..` (P7);
    - container `api` tới HDS và Finesse (A4);
    - khởi động lại VM (A7).
  - **Nhỏ:**
    - chứng chỉ tạm 90 ngày;
    - `set +H` và tạo `/root/cr-wfm-app` trước P0;
    - thư mục `release` cho `baseuser`;
    - healthcheck Redis đọc cả stderr;
    - template `docker image inspect` không lỗi khi image không có HEALTHCHECK (**chưa đúng**: `with` chỉ đỡ được khi template chạy trên struct; sửa ở rev 3.1);
    - lệnh đếm lỗi trong log bắt thêm `[ERR]`, `[FTL]`;
    - ghi rõ rollback P3, P4a, P5 chỉ dùng trước P6;
    - ghi lý do những chỗ làm khác tài liệu (`pg_hba`, `fs.file-max`, `vm.overcommit_memory`; không đổi tham số kernel cho Redis).
- **Rev 3 (04/12 chiều):** Đăng chốt tự cài theo đúng tài liệu (Docker Standalone), lấy đúng commit tài liệu nêu, không chờ tag (#134, #146).
  - **Đọc GitLab 04/12, chỉ đọc:**
    - BE `c0922c44b069…` vẫn là tip `chore/prod-ops`, chứa toàn bộ `chore/net10` và `develop`;
    - FE `39542d31503b…` vẫn là tip `chore/prod-hardening-fe`, chứa toàn bộ `develop`;
    - repo DB: tip `develop` là `c71fbec31d5d…`, `main` nằm trong `develop`; `SOURCE.txt` ghi `BE HEAD@18c0b5d`, tức bản `develop` cũ của BE;
    - cả 3 kho chưa có tag. Repo không có `nuget.config`, `.npmrc`; `package-lock.json` chỉ trỏ `registry.npmjs.org`; `.gitattributes` không có `export-ignore` hay LFS.
  - **Thêm P8:** Đăng tải source theo commit trên máy trạm rồi scp lên. Khối kiểm sha256 và commit ID trong file, dựng 2 image trên VM, gắn label commit; FE build với `RUNTIME_CONFIG=true`. Tách `00_create_role_and_databases.sql` từ source DB.
  - **Điền chỗ trống:** `TAG=uat-20261204`, `REGISTRY=localhost`, `FE_REPO=basebs-fe-ai-wfm`. Compose thêm `pull_policy: never`.
  - **P0** kiểm thêm nguồn build (MCR, NuGet, npm, apt), `buildx`, `python3`. **P2** tạo `release/uat-20261204`.
  - **A1** viết lại: kiểm image và label, thay cho kéo hoặc nạp image. `.Config.User` của BE là `app` (uid 1654), không phải số `1654` như rev 2 ghi.
  - **A2** lấy script từ `Script Khởi Tạo DB/` của repo DB. Script chỉ tạo role `wfm_app` (không mật khẩu) và 4 DB.
  - **Gate:** G1 đổi nội dung (commit đã chốt, image dựng ở P8); P-2 mở rộng sang nguồn build.
- **Rev 3.1 (05/12 ~10:55):** chỉ sửa A1, sau khi A1 lần 1 dừng (xem Kết quả).
  - Template kiểm image: `{{.Id}}` đổi thành `{{.ID}}`. Lý do ở mục Lưu ý của A1.
  - Đã kiểm trên Docker 29.7.2 ở máy trạm, chỉ đọc, với image có sẵn trong máy: template rev 3 lỗi giống hệt VM (cột 73, thiếu key `Healthcheck`) ở cả 4 image có `User` mà không có HEALTHCHECK; template rev 3.1 chạy được (rc=0) với cả 5 image thử, kể cả image không có `User` hay HEALTHCHECK.
  - Phần còn lại của A1 (kiểm label, ghi `.env`, `compose config`) và A2–A7 giữ nguyên. P8b cũng dùng `{{.Id}}` mà vẫn chạy được, vì 2 image đều có đủ các key template đó đọc.
- **Rev 3.2 (05/12 ~12:05):** thêm **A5a** sau khi A5 trên VM chưa đạt (không đăng nhập được). Nguyên nhân và cách sửa ở mục A5a; bằng chứng ở 4 dòng A5 của Kết quả.
  - Bản `40-wfm-runtime-env.sh` sửa (sha256 `e1af31fb…4a1c`) đã thử trên Docker máy trạm với `nginx:alpine`. A1–A5 không đổi; A6, A7 giữ nguyên.
  - Ghi cách chạy mới (tab Terminal + `cr-run.sh`) vào Quy tắc 1.
- **Rev 3.3 (05/12 ~14:40):** tách B1 (chứng chỉ chính thức) và B2 (A/PTR) khỏi pha B, viết lệnh, mong đợi, rollback. B1 xin chứng chỉ qua certsrv của `uat-ad` (máy trạm vào được cổng 80), không chép file qua console. Phần còn lại của pha B giữ nguyên, vẫn chờ G0, G4, #142.
- **Rev 3.4 (08/12):** viết B3–B5 thành các bước chính xác, sau khi G0, #142 đóng (06/12) và Đăng nhận tự tạo tài khoản của G4 (08/12).
  - **B4 tách thành 4 bước:** B4a SQL login `db_datareader` trên HDS UAT (Đăng); B4b bật cờ quét trên VM; B4c khai trên giao diện; B4d bỏ kiểm chứng chỉ SQL Server, chỉ chạy khi B4c báo lỗi chứng chỉ (rev 3.3 ghi phải xin duyệt riêng; rev 3.4 đưa vào cùng mã duyệt, có điều kiện).
  - **B5 tách thành 3 bước:** B5a user AD và agent Supervisor trên PCCE UAT (Đăng); B5b bật cờ trên VM; B5c khai trên giao diện.
  - Thêm khối `Bv` đọc log `api` (chỉ đọc, che chuỗi password/secret/token). B6 giữ nguyên, CR riêng.

## Phê duyệt
- Pha P: trình ngày 04/12 (rev 2); tạm giữ chiều 04/12 vì chưa chốt mô hình triển khai (#146). Đăng chốt cùng chiều. Trình lại rev 3 ngày 04/12.
  - **Đã duyệt: 2026-12-04 ~17:12 (UTC+7).** Đăng gõ "DUYỆT CR-WFM-APP-P" trong chat, áp dụng cho **rev 3**.
  - Lúc duyệt: P-1 còn mở, nên chưa chạy được P4b; P-2 chưa kiểm (kiểm ở P0); source cho P8a chưa tải.
- Pha A: trình 05/12, sau khi pha P xong (trừ P4b). Chờ Đăng gõ "DUYỆT CR-WFM-APP-A". Có duyệt rồi vẫn chỉ bắt đầu A0 khi P4b đạt; A1 cũng tự dừng nếu chưa có `ca-bundle.crt`. **P4b đạt 05/12 10:22**, nên duyệt xong là bắt đầu được A0.
  - **Đã duyệt: 2026-12-05 ~10:33 (UTC+7).** Đăng gõ "DUYỆT CR-WFM-APP-A" trong chat, áp dụng cho **rev 3**. Lúc duyệt: pha P xong toàn bộ, G1 đạt, P4b đạt.
  - Rà lại ngày 05/12 theo thực tế pha P: tên image khớp `docker-compose.app.yml`; file SQL đặt tên DB trong ngoặc kép (`"W01"`…), khớp lệnh kiểm A2; secret dạng hex nên `ALTER ROLE` không vướng dấu nháy; chuỗi kết nối giống mẫu tài liệu [TL L327–329]. Không phải sửa khối nào.
  - **Rev 3.1 (chỉ sửa A1):** trình 05/12 ~10:55, sau khi A1 lần 1 dừng vì lỗi template trong CR (trên VM chưa đổi gì). Chờ Đăng gõ "DUYỆT CR-WFM-APP-A rev 3.1". A2–A7 giữ nguyên như rev 3 đã duyệt. Duyệt xong mới chạy lại A1; đây là lần thử lại thứ 1 (CLAUDE.md §4.9 cho tối đa 2 lần).
    - Trước khi duyệt đã thử template mới trên VM bằng lệnh chỉ đọc: đạt, và `.env` chưa đổi (dòng "A1 (kiểm, chỉ đọc)" ở Kết quả).
    - **Đã duyệt: 2026-12-05 ~11:20 (UTC+7).** Đăng gõ "DUYỆT" trong chat, trả lời thẳng câu hỏi duyệt rev 3.1. Câu này thiếu phần mã, nhưng lúc đó chỉ có đúng change này đang chờ, nên ghi nhận là duyệt rev 3.1 (CLAUDE.md §4.2: gõ "DUYỆT" cho đúng change). Pha B và các change sau vẫn dùng mã đầy đủ.
  - **Rev 3.2 (thêm A5a):** trình 05/12 ~12:05. Chờ Đăng gõ "DUYỆT CR-WFM-APP-A rev 3.2". Đây là change mới (sửa cấu hình container `web`), không phải lần thử lại của bước nào. A6, A7 giữ nguyên như rev 3; chạy sau khi A5 đạt.
    - **Đã duyệt: 2026-12-05 ~12:10 (UTC+7).** Đăng gõ "DUYỆT CR-WFM-APP-A rev 3.2" trong chat, đúng mã.
- Pha B: chưa trình.
  - 05/12 ~14:27: Đăng gõ "DUYỆT CR-WFM-APP-B" ngay sau khi pha A xong. **Chưa áp dụng, chưa chạy gì:** pha B mới có bảng B1–B6, chưa có khối lệnh chính xác, rollback và verify cho từng bước; và CR tự ghi G0, G4 chặn pha B, G6 chặn B1, cả 3 gate còn mở (#115, #118, #119, #141, #142). Khi đủ gate (hoặc Đăng tách phần chạy được trước) thì trình pha B đầy đủ và xin duyệt lại bằng cùng mã.
  - 05/12 ~14:30: Đăng gõ "DUYỆT CR-WFM-APP-B1-B2" **trước khi** B1–B2 được viết ra. Ghi nhận là Đăng chọn tách B1–B2; **không** tính là duyệt nội dung. Rev 3.3 viết B1–B2, trình 05/12 ~14:40, chờ Đăng gõ lại "DUYỆT CR-WFM-APP-B1-B2".
    - **Đã duyệt: 2026-12-06 ~16:57 (UTC+7).** Đăng gõ "DUYỆT CR-WFM-APP-B1-B2" trong chat, sau khi nội dung rev 3.3 đã được trình. Chỉ áp dụng cho B2, B1a, B1b, B1c và rollback đã viết; B3–B6 chưa duyệt. Vì cách ngày trình gần 1 ngày, trước mỗi bước vẫn chạy phần kiểm trước (chỉ đọc) như đã viết.
  - **Pha B3–B5 (rev 3.4):** trình 08/12. **Đã duyệt: 2026-12-08 ~11:25 (UTC+7).** Đăng gõ "DUYỆT CR-WFM-APP-B3-B5" trong chat, sau khi rev 3.4 (kèm sửa B5a theo cceadmin và đổi tên login thành `wfmuser2`) đã được trình. Áp dụng cho B3, B4a–B4d (B4d có điều kiện), B5a–B5c và rollback đã viết. B6 không thuộc.

## Kết quả thực tế
| Bước | Thời gian | Kết quả | Đạt? |
|---|---|---|---|
| P0 | 04/12 ~17:16 | Đăng SSH từ PowerShell (`baseuser`, 17:15), `sudo -i`, chạy `set +H; install -d -m 700 /root/cr-wfm-app`. Khối P0: sha256 `cad481a4…9ef5` **OK** (CR dòng 150–163). Chỉ đọc.<br>• **Có swap:** `/swap.img` 8G (file), đang dùng 0B; `vm.swappiness = 60`. Theo CR thì chạy P1.<br>• RAM 31 GB, trống 30 GB. `fs.file-max = 9223372036854775807` (mặc định Ubuntu, không chỉnh); `vm.overcommit_memory = 0` (Redis có thể cảnh báo, chấp nhận theo §2).<br>• `/` 77G, còn 61G. `/data` 196G, **còn 186G**, đạt mức ≥ 150 GB. Docker: `/data/docker overlay2 29.10.1`.<br>• `NO_LISTEN`.<br>• DNS: `uat-finesse` → .56, `uat-awds` → .53. `NO_DNS_UAT_WFM` là đúng, vì bản ghi tạo ở B2.<br>• `dockerhub 401`.<br>• GitLab: `NO_DNS_GITLAB`, `gitlab 000`, nhưng TCP tới 10.189.120.23:443 (IP GitLab ở FSG02) **thông**. Tức VM tới được GitLab theo IP, còn DNS UAT không phân giải `gitlab.smbbasebs.com`. Chỉ ghi nhận: rev 3 không cần VM tới GitLab.<br>• Nguồn build: MCR, NuGet, npm, `archive.ubuntu.com`, `security.ubuntu.com`, `deb.debian.org` đều `200`.<br>• `buildx v0.39.1`; Python 3.12.3. | **Đạt.** P-2 đạt; chạy P1 |
| P1 | 04/12 ~17:25 | sha256 `5caa72e9…ae83` OK. `vm.swappiness = 1`, ghi ở `/etc/sysctl.d/60-wfm.conf` | **Đạt** |
| P2 | 04/12 17:25 | sha256 `6fed7f41…3981` OK. Quyền và chủ đúng như lệnh:<br>• `/opt/wfm`, `haproxy`, `ca`, `redis` 750 root; `secrets`, `certs` 700 root;<br>• `/data/wfm/pgdata`, `/data/wfm/redis`, `/data/backup/wfm` 700 root;<br>• `config_trains` 750 `1654 1654`;<br>• `release`, `release/uat-20261204` 750 `1000 1000`; `id -u baseuser` = 1000 | **Đạt** |
| P3 | 04/12 17:26 | sha256 `3dc54bf6…9056` OK. Khối không in giá trị nào.<br>• `wfm.env` 19 dòng, 600 root, 1.348 byte; đủ 19 tên biến, đúng thứ tự.<br>• `web.env` 12 dòng, 644; `.env` 32 byte.<br>• `redis.conf` 600, chủ `999:999`, 76 byte.<br>• 3 file trong `secrets/`, mỗi file 48 byte, 600 root.<br>• 4 khoá JWT khác nhau; `grep -c ' #'` ra 0 ở cả 2 file env.<br>• Ghi chú: trên terminal, phần lệnh dán bị vỡ ở cuối khối P3 và P5 (terminal vẽ lại dòng dài). Nội dung file vẫn khớp CR: `sha256sum -c` ra OK, đoạn cuối hash nhìn thấy khớp, và output có đủ các biến nằm trong đoạn bị vỡ. | **Đạt** |
| P4a | 04/12 17:26 | sha256 `492013b9…48d7` OK.<br>• Chứng chỉ tạm: `CN = uat-wfm.pcce3uat.com`, SAN `DNS:uat-wfm.pcce3uat.com`, hết hạn `Mar 4 10:26:11 2027 GMT` (90 ngày).<br>• CSR: `Certificate request self-signature verify OK`, subject `C = VN, O = Basebs, OU = VTB, CN = uat-wfm.pcce3uat.com`.<br>• `wfm.key` 600 root, 1.704 byte; `wfm.pem` 640 `0:99`, 2.892 byte (bằng crt 1.188 + key 1.704); `wfm.csr`, `wfm-selfsigned.crt` 600 | **Đạt** |
| P5 | 04/12 ~17:27 | sha256 `b6745c38…bc0a` OK. `COMPOSE_OK` | **Đạt** |
| P8a (kiểm) | 04/12 ~17:30 | Đăng tải 3 file vào `Downloads` lúc 17:08–17:09, tên file đúng. Claude kiểm trên máy trạm, chỉ đọc (`python -I`, đọc header tar, không giải nén):<br>• BE: 2.667.918 byte, sha256 `382b848f8f7f6fa3e05574dd078bb08884e13b6ab712f4dd4356ee45ab0092b0`. Commit trong file khớp `c0922c44…`. 1.388 file; có `Dockerfile`, `.dockerignore` ở gốc.<br>• FE: 4.251.086 byte, sha256 `15ca3b39092457d0e210abc51d609812d8e93c9cf2d24496846c9e990057afe4`. Commit khớp `39542d31…`. 1.740 file; có `Dockerfile`, `.dockerignore`, `package.json`, `package-lock.json`.<br>• DB: 111.503 byte, sha256 `33aa60ccad51f9e0a3abc36eb549d7a0364077d6c5a7154a105e2d274d5631e1`. Commit khớp `c71fbec3…`. Đúng 1 file khớp `*/00_create_role_and_databases.sql` (thư mục `Script Khởi Tạo DB/`): 1.500 byte, sha256 `8071b0b60fe915b151c8145c536061c44e4ee8194af29b8b3a559b50e52b9b98`, 4 dòng `CREATE DATABASE`. Chữ "password" chỉ có trong 2 dòng comment (hướng dẫn dùng `\password`), không có mật khẩu.<br>• Cả 3 file: không có đường dẫn tuyệt đối hay `..`, không có link, mọi mục nằm trong thư mục gốc.<br>• Ghi `Downloads\SHA256SUMS` (LF, 3 dòng, 393 byte); `sha256sum -c` trên máy trạm ra 3 OK. | **Đạt.** Chờ Đăng scp lên VM |
| P6 | 04/12 ~17:32–17:33 | sha256 `b4974891…388f` OK.<br>• Digest đã ghim vào các dòng `image:` của `docker-compose.yml`:<br>  – `postgres:16@sha256:ce81150802644ddfac1db4da9e63be6f2a3818aa6ee98a7a28838aeea65dc37a`;<br>  – `redis:7@sha256:6b645a37f49b0546582468706b32e71a8b7fbb5ba4583d0f9e27a8004716b738`;<br>  – `haproxy:3.2@sha256:1333a4043a1ede2a5573958dc4cd640248c14f67d046b4db25b7d089ab0dc30f`.<br>• Kiểm cấu hình HAProxy: chỉ ra 2 dòng NOTICE "could not resolve address 'api'/'web', disabling server". Đây là đúng thiết kế (`init-addr none`), vì `api`, `web` chạy ở pha A. Không có ALERT hay WARNING, nhưng **không thấy dòng `Configuration file is valid`** như mục Mong đợi ghi. Container proxy thật vẫn nạp xong cấu hình (`Loading success`) và P7 ra đúng. Mã thoát của lệnh kiểm sẽ xem lại ở P7, bằng một lệnh chỉ đọc.<br>• **Bổ sung 05/12 09:13:** Đăng chạy lại lệnh kiểm, gọi thẳng `haproxy` (`--entrypoint haproxy`), cùng 2 file mount và cùng digest. Vẫn chỉ có 2 dòng NOTICE trên, và **`HAPROXY_CHECK_RC=0`**: cấu hình hợp lệ. Bỏ entrypoint mà vẫn không có dòng `Configuration file is valid`, nên việc thiếu dòng đó không do entrypoint. Suy luận trước đó trong chat (do cờ `-W -db` của entrypoint) là sai.<br>• `docker compose ps`: postgres và redis `healthy`; proxy `Up`, publish `0.0.0.0:80->8080`, `0.0.0.0:443->8443`.<br>• PostgreSQL 16.16 (Debian 16.16-1.pgdg13+1); `data_checksums` on; `shared_buffers` 6GB; `max_connections` 300.<br>• Redis: không mật khẩu ra `NOAUTH Authentication required.`; có mật khẩu ra `PONG`; `appendonly yes`.<br>• `pgdata` và `/data/wfm/redis` quyền 700, uid 999.<br>• Trên host chỉ `docker-proxy` nghe, ở `0.0.0.0:80` và `0.0.0.0:443`. Không có `[::]`, không có 5432, 6379, 8080. | **Đạt.** Lệch nhỏ đã giải 05/12: mã thoát kiểm cấu hình là 0 |
| P8a (scp) | 04/12, trước 17:39 | Đăng báo trong chat "đã upload" 4 file lên `/data/wfm/release/uat-20261204/`. Đầu khối P8b sẽ kiểm lại (`sha256sum -c SHA256SUMS`, commit ID).<br>• 05/12, đầu khối P8b: 3 dòng `.tar.gz: OK` so với `SHA256SUMS`; `COMMIT_OK` cho cả 3 file. | **Đạt** |
| P7 (máy trạm) | 04/12 17:39; 05/12 08:58 | Claude chạy từ 10.69.68.8, chỉ đọc:<br>• Chứng chỉ: `subject=CN=uat-wfm.pcce3uat.com`, `notAfter=Mar 4 10:26:11 2027 GMT`.<br>• `/` ra `503` (chưa có FE); HTTP ra `301 https://172.31.245.120/`.<br>• 5432, 6379, 8080, 8443 đều `closed`.<br>• `health 503`, `swagger 403`, `dotdot 400`.<br>• 05/12 08:58 chạy lại để log proxy có request mới trước khi chạy phần trên VM: kết quả y hệt. | **Đạt.** Phần trên VM: xem dòng P7 (VM) |
| P8b | 05/12 ~08:46–08:56 | Chạy trong shell mới, đã `set +H`. Khối P8b: sha256 `0f9cc451…cc1c` OK.<br>• 3 file `.tar.gz: OK`; `COMMIT_OK` be, fe, db. `FREE_DOCKER_ROOT 186G`; `SQL_CREATE_DB 4`.<br>• `BE_BUILD_OK`, `FE_BUILD_OK`. Chữ `c` dính trước `BE_BUILD_OK` là phím Đăng gõ lúc khối đang chạy, terminal in ra; không ảnh hưởng.<br>• Image BE `localhost/ai-wfm/basebs-be-ai-wfm:uat-20261204`: ID `sha256:c85f499997d7522a62c70e332f09b633274bfa94c75f47c23d6d335d767806ea`, `linux/amd64`, `user=app`, `rev=c0922c44b069c3c559639510271d411da8957dcb`, 470.029.596 byte.<br>• Image FE `localhost/ai-wfm/basebs-fe-ai-wfm:uat-20261204`: ID `sha256:370a5ec800953d07c524c6fa997093124d062bfc5fd7fe1557d87a84d13a63d9`, `linux/amd64`, `user=101`, `rev=39542d31503b94b920414378cb85628d40b4c701`, 55.031.585 byte.<br>• Chạy `id` trong image BE: `uid=1654(app) gid=1654(app) groups=1654(app)`, khớp chủ của `config_trains`.<br>• FE: `placeholder_files 2`; `/docker-entrypoint.d/` có `10-listen-on-ipv6-by-default.sh`, `15-local-resolvers.envsh`, `20-envsubst-on-templates.sh`, `30-tune-worker-processes.sh`, `40-wfm-runtime-env.sh`.<br>• Image nền đã dùng:<br>  – `docker.io/library/node:24-alpine@sha256:c20202e30389495313c0525dea9595a486ff2b09dda6bdf40bf95706e2498a54`;<br>  – `docker.io/nginxinc/nginx-unprivileged:1.27-alpine@sha256:65e3e85dbaed8ba248841d9d58a899b6197106c23cb0ff1a132b7bfe0547e4c0`;<br>  – `mcr.microsoft.com/dotnet/aspnet:10.0@sha256:446dbac5f41166b69462c29c109999b5bfc893993c4fe112cfe4a25e953272c5`;<br>  – `mcr.microsoft.com/dotnet/sdk:10.0@sha256:cf3f65c82e25016f002204a1940137934f5a368b4fa7084b6b744b08a4832eff`.<br>• File SQL `/data/wfm/release/uat-20261204/00_create_role_and_databases.sql`: sha256 `8071b0b60fe915b151c8145c536061c44e4ee8194af29b8b3a559b50e52b9b98`, khớp số Claude tính trên máy trạm ở P8a.<br>• `/data` dùng 5,3G, còn 181G.<br>• Thời gian, theo `stat` (mtime) Đăng chạy lúc 09:13: thư mục `/data/wfm/build` tạo lúc 08:46:26; log build BE ghi xong 08:53:50; log build FE ghi xong 08:55:52. Dựng 2 image mất khoảng 9,5 phút (BE ~7,5 phút, FE ~2 phút). | **Đạt.** G1 đạt |
| P7 (VM) | 05/12 09:13 | Đăng chạy, chỉ đọc: khối P7 trên VM (sha256 `cf2c30ec…3c9c`), rồi 2 lệnh chỉ đọc (kiểm lại cấu hình HAProxy; `stat` giờ build P8b).<br>• Phần Đăng dán bắt đầu từ log proxy, không có dòng `P7.sh: OK`, `lo …`, `netns …`. Log có đủ 2 request lúc 09:13:17, nên khối đã chạy, tức sha256 đã khớp (suy luận: khối chỉ chạy khi `sha256sum -c` ra OK).<br>• Log proxy (giờ trong log là UTC, ở đây đã cộng 7 giờ):<br>  – 08:58:17–08:58:34: 5 request từ máy trạm đều mang client `10.69.68.8`: `/` 503 (`be_web`), HTTP 301, `/health/live` 503 (`be_api`), Swagger 403, `/api/../health/live` 400. IP nguồn được giữ nguyên, nên luật `/health` có tác dụng;<br>  – 09:13:17: `172.19.10.1` → `be_api` 503 (lệnh `lo`, qua được luật); `172.19.10.10` → 403 `PR--` (lệnh `netns`: nguồn ngoài dải admin bị chặn);<br>  – 08:45:34: một dòng `172.19.10.10` → 403, nhiều khả năng của một lần chạy P7 trước đó mà Đăng chưa gửi output (suy luận).<br>• Mỗi dòng chỉ có method và path, không có query string. Dòng `http_in` có path rỗng vì biến `txn.p` chỉ được gán ở frontend `https_in`.<br>• Kiểm lại cấu hình HAProxy: `HAPROXY_CHECK_RC=0` (chi tiết ở dòng P6). | **Đạt.** Pha P xong, trừ P4b (chờ P-1) |
| P4b | 05/12 10:22 | Đăng chạy trong phiên root mới (`sudo -i`). Khối P4b: sha256 `82b8f7df…3f21` OK. Trong ảnh không thấy dòng `set +H`, nhưng sha256 khớp nên file trên VM đúng như CR.<br>• `CA_OK`: chứng chỉ thứ 2 trong chuỗi Finesse cổng 8445 có SHA-256 đúng `A8:FC…82:99`. Cùng chứng chỉ này có SHA-1 `3469BBA7…D56A`, đã khớp bản gốc trên `uat-ad` ở P-1.<br>• Kiểm Finesse cổng 5223 bằng bundle mới: `Verify return code: 0 (ok)`.<br>• CA: `subject=DC = com, DC = pcce3uat, CN = pcce3uat-UAT-AD-CA`, `notAfter=Feb 24 02:51:30 2030 GMT`.<br>• `/opt/wfm/ca`: `ca-bundle.crt` 169.435 byte, `finesse-chain.txt` 7.245 byte, `pcce3uat-UAT-AD-CA.crt` 2.004 byte; cả 3 quyền 644, chủ root. | **Đạt.** Pha P xong toàn bộ |
| A0 | 05/12 10:36:52–10:36:53 | Claude chụp trên vCenter `vcsa.ccxbasebs.com` bằng phiên `tinn` (Claude in Chrome), VM `UAT_WFM_172.31.245.120` (vm-1091, host 10.179.110.26).<br>• Tên `S1-pre-app-20261205`, mô tả ghi "CR-WFM-APP A0". Trước khi bấm OK đã đọc trong DOM: ô memory và ô quiesce đều không tick.<br>• Recent Tasks: `Create virtual machine snapshot` **Completed**, bắt đầu 10:36:52, xong 10:36:53, initiator `CCXBASEBS\tinn`.<br>• Manage Snapshots: `S0-OS-baseline-2026-12-04` → `S1-pre-app-20261205` → "You are here". S1: memory No, quiesce No, disk usage 6,24 GB (nhiều khả năng là phần ghi thêm từ S0 đến S1, tức của pha P: suy luận). | **Đạt.** |
| A1 (lần 1) | 05/12 10:47 | Đăng chạy trong phiên root, đã gõ `set +H`. sha256 `d5976d64…e42c` OK.<br>• BE: `sha256:c85f4999…06ea linux/amd64 user=app`; `hc=` là lệnh `curl -fsS http://localhost:8080/health/live` (kèm `exit 1` khi lỗi); rồi `REV_OK basebs-be-ai-wfm`. Đúng mong đợi.<br>• FE: `template parsing error: template: :1:73: executing "" at <.Config.Healthcheck>: map has no entry for key "Healthcheck"`. Khối dừng ở đây (`set -e`): không có dòng `REV_*` của FE, không có `COMPOSE_OK`, không có dòng đếm. Vì vậy chưa ghi `.env`; đã xác minh bằng `stat`, `cat` (dòng dưới).<br>• Nguyên nhân là lỗi template trong CR, không phải lỗi image: xem Lưu ý của A1 và Lịch sử sửa rev 3.1. | **Không đạt.** Dừng. Không có gì phải rollback. Chờ duyệt rev 3.1 rồi chạy lại |
| A1 (kiểm, chỉ đọc) | 05/12 10:56–10:58 | Đăng chạy 2 lệnh chỉ đọc, ngoài khối:<br>• `/opt/wfm/.env`: sửa lần cuối 2026-12-04 17:26:04 (lúc chạy P3), 32 byte, nội dung `COMPOSE_FILE=docker-compose.yml`. Như vậy A1 lần 1 không ghi gì vào `.env`.<br>• `/root/cr-wfm-app/A1.sh`: 922 byte, ghi lúc 05/12 10:47:00, tức giờ chạy A1 lần 1. Cỡ file khớp khối rev 3 (922 byte).<br>• Template rev 3.1 (`{{.ID}}`) chạy trên VM: BE `sha256:c85f4999…06ea linux/amd64 user=app`, `hc=` là lệnh `curl -fsS http://localhost:8080/health/live` (kèm `exit 1` khi lỗi); FE `sha256:370a5ec8…63d9 linux/amd64 user=101 hc=` (rỗng), không lỗi. ID của 2 image trùng P8b. | **Đạt.** Bản sửa rev 3.1 chạy đúng trên VM. Chờ duyệt rev 3.1 |
| A1 (lần 2, rev 3.1) | 05/12 ~11:22 | Đăng chạy trong cùng phiên root, sau khi duyệt rev 3.1. sha256 `d3a9851e…5dbc` OK.<br>• BE: `sha256:c85f4999…06ea linux/amd64 user=app`, `hc=` là lệnh `curl -fsS http://localhost:8080/health/live` (kèm `exit 1` khi lỗi); `REV_OK basebs-be-ai-wfm`.<br>• FE: `sha256:370a5ec8…63d9 linux/amd64 user=101 hc=` (rỗng); `REV_OK basebs-fe-ai-wfm`.<br>• `COMPOSE_OK`; dòng đếm `pull_policy: never` ra `2`.<br>• `.env` đã ghi 4 dòng, `COMPOSE_FILE` gồm cả `docker-compose.app.yml`. Chưa tạo container mới. | **Đạt.** Lần thử lại thứ 1 đạt |
| A2 (lần 1) | 05/12 11:24:59 | **Lỗi dán, khối không chạy.** Terminal chèn `[200~` (dấu bắt đầu bracketed paste mà readline không nhận ra) vào đầu dòng đầu, nên bash báo `[200~cat: command not found`. Các dòng sau được hiện với dấu nhắc `> ` và bị đọc làm thân heredoc, không lệnh nào chạy.<br>• Bash mở `A2.sh` để ghi trước khi báo không thấy lệnh, nên file bị tạo ra rỗng. Dòng kiểm sha256 chạy riêng (cuối dòng dính thêm `~`), báo `FAILED`, nên `bash` không chạy.<br>• Đã tái hiện trên Git Bash 5.3 ở máy trạm: output giống từng dòng, `A2.sh` 0 byte, thân khối không chạy.<br>• Trên DB chưa có gì thay đổi: đã xác minh bằng lệnh kiểm chỉ đọc (dòng dưới). Cổng sha256 đã chặn đúng như thiết kế. | **Không chạy.** Không có gì phải rollback. Kiểm chỉ đọc rồi dán lại |
| A2 (kiểm, chỉ đọc) | 05/12 ~11:28 | Đăng chạy 2 lệnh chỉ đọc:<br>• `/root/cr-wfm-app/A2.sh`: 0 byte, tạo lúc 11:24:59. Khớp với cách giải thích lần 1.<br>• Đếm role `wfm_app` và 4 DB: `0\|0`, tức chưa có gì. | **Đạt.** Chưa có thay đổi nào từ lần 1 |
| A2 (lần 2) | 05/12 ~11:29 | Đăng dán lại khối A2 trong cùng phiên root; lần này dán bình thường, không có `[200~`. sha256 `15cc2b95…c763` OK. Trước đó Claude đã kiểm lại file SQL trên máy trạm: sha256 `8071b0b6…9b98` khớp G1, không BOM, xuống dòng LF, chỉ có `CREATE ROLE wfm_app LOGIN;` và 4 lệnh `CREATE DATABASE … OWNER wfm_app`.<br>• `CREATE ROLE`, 4 dòng `CREATE DATABASE`, `SQL_RC=0`.<br>• `wfm_app\|f\|f`: không phải superuser, không có `CREATEDB`.<br>• `PW_SET`; không có dòng `ERROR` nào.<br>• Owner: `W01\|wfm_app`, `W02\|wfm_app`, `W03\|wfm_app`, `WFM_Hangfire\|wfm_app`. | **Đạt.** Lần thử lại thứ 1 đạt |
| A3 | 05/12 11:32:54–11:33:08 | Đăng chạy trong cùng phiên root, tự gõ mật khẩu `root@wfm.local` 2 lần (không hiện lên màn hình). sha256 `fba8e9ac…d85f` OK.<br>• `MIGRATE_RC=0`. Log `A3-migrate.log` 4.392 byte, quyền 600, chủ root.<br>• Theo log (giờ trong log là UTC, ở đây đã cộng 7 giờ): W01 (`RootDbContext`) áp 6 migration; bootstrap W01 tạo root user, 7 root permission objects, 8 default modules, 71 permission objects, shard `local`; W02 (`TenantDbContext`) áp 46 migration; W03 (`NotificationDbContext`) áp 8 migration; `Hangfire schema hangfire installed/upgraded` trên `WFM_Hangfire`; cuối cùng là `migrate finished`.<br>• Dòng đếm error/exception/fail ra `3`. Trong đó 2 dòng `ERR Failed executing DbCommand` là lúc đọc `__EFMigrationsHistory` của W01, khi bảng này chưa có trên DB mới; EF Core ghi lỗi rồi tự tạo bảng và chạy tiếp [KTC]; kết quả đã được xác nhận bằng số dòng trong `__EFMigrationsHistory` (dòng dưới). Dòng còn lại khớp vì tên migration `LoginFailureLog`.<br>• 6 dòng `WRN` dạng "No instantiatable types implementing `IEntityTypeConfiguration`" ở 6 assembly module: chỉ báo assembly không có cấu hình EF, vô hại [KTC].<br>• 25 dòng cuối không có dòng nào in mật khẩu. | **Đạt.** |
| A3 (kiểm, chỉ đọc) | 05/12 ~11:35 | Đăng chạy 1 lệnh chỉ đọc, ngoài khối: đếm dòng trong `__EFMigrationsHistory` của từng DB và tìm schema `hangfire`.<br>• `W01 6`, `W02 46`, `W03 8`: khớp đúng số migration log A3 đã in cho từng DB.<br>• `hangfire_schema 1`.<br>• Như vậy 2 dòng `ERR` ở A3 không làm hỏng migrate: bảng lịch sử đã được tạo và ghi đủ. | **Đạt.** |
| A4 | 05/12 11:36:21–~11:37:25 | Đăng chạy trong cùng phiên root, sau lệnh kiểm A3. sha256 `e7e5b5b1…4c26` OK.<br>• `up 5/5`: `proxy` Running; `postgres`, `redis` Healthy, không bị tạo lại (vẫn "Up 18 hours"); `api`, `web` Started.<br>• `docker compose ps` sau 60 giây: `api` Up (healthy); `web` Up (image FE không có HEALTHCHECK); `postgres`, `redis` healthy; `proxy` publish `0.0.0.0:80->8080`, `0.0.0.0:443->8443`. Image `localhost/ai-wfm/…:uat-20261204`; 3 image nền đúng digest đã ghim.<br>• Log `api` (giờ UTC, ở đây đã cộng 7 giờ): `Hangfire role of this replica: ClientAndServer` lúc 11:36:21; `Now listening on: http://[::]:8080` lúc 11:36:25; không có `Unsafe Production configuration`; đếm lỗi ra `0`.<br>• 20 dòng log đầu: `Shard registry loaded: 1 shards, 0 tenants`; `Hosting environment: Production`; `/health/live` và `/health/ready` trả 200; feed trạng thái agent (Finesse, AICC) và lượt quét lịch sử đang tắt, đúng vì chưa tới pha B; 6 dòng WRN `IEntityTypeConfiguration` như A3.<br>• 2 cảnh báo DataProtection: khoá lưu ở `/home/app/.aspnet/DataProtection-Keys` trong container, mất khi tạo lại container; "No XML encryptor configured", tức khoá không được mã hoá. Đã ghi [[open-questions]] #147 và §7.<br>• Egress từ netns của `api`: `API_EGRESS_OK` cho `172.31.245.53/1433`, `172.31.245.56/8445`, `172.31.245.56/5223`. | **Đạt.** |
| A5 (máy trạm) | 05/12 11:38:52 | Claude chạy từ máy trạm 10.69.68.8, chỉ đọc, `curl --resolve` tới 172.31.245.120:<br>• `live 200`, `ready 200`, `HEALTH 200`.<br>• `fe 200`, `root 200`, `swagger 403`.<br>• Đếm `X-Trace-Id` ở `/health/live` và `/health/ready`: `1`, `1`, tức `/health` đi vào API, không rơi vào FE.<br>• DNS máy trạm (`basedc01.basebs.com`, 10.169.120.20) trả NXDOMAIN cho `uat-wfm.pcce3uat.com`; file hosts chưa có dòng này. Vì vậy Đăng phải thêm dòng hosts (bước 1 phần Đăng tự làm). | **Đạt.** Chờ Đăng đăng nhập, đổi mật khẩu root và chạy phần kiểm trên VM |
| A5 (VM, lần 1) | 05/12 11:53:09 | Từ bước này đổi cách chạy (xem Quy tắc 1): Claude mở tab Terminal mới, script trên máy trạm kiểm sha256, `scp` khối lên home `baseuser`, rồi `ssh -t … sudo -i bash cr-run.sh`; Đăng gõ mật khẩu sudo. sha256 `5da27165…b9b8d` OK.<br>• Không có dòng nào chứa `login` trong 10 phút log `api`.<br>• Đếm `access_token`: `0`, `0`. `rc=1` là do `grep -c` trả 1 khi đếm ra 0.<br>• Đăng báo đăng nhập `/root/login` không được dù gõ đúng mật khẩu. | **Chưa đạt.** Chưa đăng nhập được |
| A5 (kiểm log, chỉ đọc) | 05/12 11:55:34 | Log 30 phút của `proxy` và `api` (đã cắt query string, che token/password):<br>• `proxy`: 4 lần `POST "/root/__BASEBS_APP_KONG_URL__/__BASEBS_APP_SERVICE_SETTING_ROOT__/api/auth/login"` từ 10.69.68.8 (11:54:07–11:54:58) vào `be_web/web`, trả `405`. Trước đó `GET` `.../__BASEBS_APP_SERVICE_SETTING__/api/auth/password-reset/status` cũng vào `be_web`.<br>• `api`: không có dòng login; chỉ 2 cảnh báo DataProtection (#147) và dòng `Integration:Scan:Enabled=false`.<br>• Cả 5 container `Up`; `api`, `postgres`, `redis` healthy. | Tìm ra: request đăng nhập không tới `api` |
| A5 (kiểm FE, chỉ đọc) | 05/12 11:58:55 | • `/docker-entrypoint.d/` có `40-wfm-runtime-env.sh` (1109 byte); nội dung khớp `docker/40-wfm-runtime-env.sh` của FE `39542d31`.<br>• Placeholder còn lại: **37 tên**, giống hệt trong image gốc (kể cả `API_URL`, `KEY_*`, `USE_SSO`), tức script không thay gì.<br>• Log khởi động `web` có `Launching /docker-entrypoint.d/40-wfm-runtime-env.sh`, không có dòng `wfm-runtime-env: injected …`.<br>• Tên biến trong container `web` khớp `web.env` (9 biến `BASEBS_APP_*`, cộng `WFM_*`); chỉ in tên. | Script điền cấu hình thoát sớm |
| A5 (kiểm grep, chỉ đọc) | 05/12 12:00:57 | Chạy trong container tạm (`--rm --network none`) từ image `web`:<br>• `grep` là BusyBox; `grep -rlE … --include=…` in hướng dẫn dùng, `rc=2`.<br>• Bỏ `--include`: 2 file `assets/index-VFarfsTP.js`, `firebase-messaging-sw.js`, `rc=0`.<br>• Chạy bằng uid 101; `/usr/share/nginx/html` thuộc root (755), `assets/` thuộc nginx.<br>• Container `web` đang chạy: `user=101 ro=false`. | Xác nhận lỗi 1 của A5a. Không đạt A5 → soạn rev 3.2 |
| A5a (rev 3.2) | 05/12 12:11:41–12:11:58 | Chạy qua tab Terminal + `cr-run.sh`, Đăng gõ sudo. sha256 `50d5d6ea…e75a` OK.<br>• Kiểm trước: không có `STOP`; 2 file `assets/index-VFarfsTP.js` (1433065 byte), `firebase-messaging-sw.js` thuộc 101.<br>• `40-wfm-runtime-env.sh: OK` (sha256 `e1af31fb…4a1c`); `diff` chỉ thêm 2 dòng `volumes:` và mount; `COMPOSE_OK`.<br>• `up -d --no-deps web`: tạo lại `wfm-web-1`; sau 15 giây `Up`.<br>• Log `web`: `wfm-runtime-env: injected 37 variable(s) into 2 file(s); files with placeholder left: 0`; `placeholder_left 0`; `api_url_files 1`.<br>• Từ máy trạm (Claude, chỉ đọc, ~12:13): `/root/login` 200; bundle `index-VFarfsTP.js` còn 0 placeholder, có `https://uat-wfm.pcce3uat.com`. Riêng `GET /setting-root/api/auth/password-reset/status` trả **502**: xem dòng dưới. | **Đạt** (đúng mong đợi của A5a) |
| A5 (kiểm 502, chỉ đọc) | 05/12 12:15:03 | Log 10 phút của `proxy` và `api` (che token/password):<br>• `proxy`: `GET /setting-root/api/auth/password-reset/status` vào `be_api/api`, trả `502` (12:14:01, request thử của Claude).<br>• `api`: YARP chuyển request sang `setting-root.legacy.invalid:8080` → `Name or service not known` → `502`.<br>• Đọc source BE `c0922c44` trên máy trạm: `appsettings.json` có route YARP dự phòng (Order 1000) cho mỗi prefix cũ, đích `*.legacy.invalid`. `password-reset/status` chỉ có ở `/setting/api/auth`, không có ở `/setting-root`. Còn `POST /setting-root/api/auth/login` có thật (`TenancyEndpoints`, "Root Authentication").<br>• Như vậy 502 chỉ ở API phụ của trang đăng nhập root, không chặn đăng nhập. Ghi [[open-questions]] #149.<br>• 5 container `Up`; `web` Up 3 phút. | Không chặn A5. Tiếp tục: Đăng đăng nhập |
| A5 (VM, lần 2) | 05/12 12:21:52 | Đăng tắt bộ gõ, Ctrl+F5, đăng nhập `root@wfm.local` lúc 12:20:38; rồi chạy trong tab `c6` khối `A5post` = đúng 2 dòng "Trên VM" của A5 + 1 lệnh đọc log `proxy` (chỉ đọc). sha256 `a4222e8f…3b59` OK.<br>• Log `api`: `HTTP POST /setting-root/api/auth/login responded 200 in 248.6 ms` (12:20:38). Dòng này không có IP.<br>• Đếm `access_token`: `0`, `0`.<br>• `proxy`: `POST /setting-root/api/auth/login` → `be_api/api` `200`, nguồn 10.69.68.8; sau đó `module/get-all`, `permission/get-list-by-user`, `tenant/get-all`, `shards-node/get-all`, `user/get-all`, `profile/get-all` đều `200`.<br>• **Mục IP (KnownProxies) chưa kiểm được:** đọc source BE, đăng nhập root thành công không ghi IP ở đâu (log request không có IP; `RootLoginFailureLog` chỉ ghi khi sai). IP được ghi ở `LoginLog` của đăng nhập tenant (`RemoteIpAddress`), nên dời sang sau B3. Cấu hình khớp: `KnownProxies__0=172.19.10.10` = IP cố định của `proxy`. | **Đạt** phần đăng nhập và `access_token`; mục IP dời sang B3. Đăng xác nhận đã đổi mật khẩu root (05/12 ~12:24) |
| A6 | 05/12 12:24:21–12:24:23 | Đăng chạy trong tab `c6` (runner + `cr-run.sh`). sha256 `ba56b2d0…97d7` OK.<br>• Tạo symlink `timers.target.wants/wfm-pgdump.timer`; `systemd-analyze verify` không báo gì.<br>• `systemctl is-failed`: `inactive` (không failed); journal: `Finished wfm-pgdump.service`, `Deactivated successfully`, 1.124 s CPU.<br>• Timer: lần chạy tới `Sun 2026-12-06 01:30:00 +07`.<br>• `/data/backup/wfm/<TS>/`: `globals.sql` 938 B, `W01.dump` 45718, `W02.dump` 191944, `W03.dump` 20795, `WFM_Hangfire.dump` 27801, `opt-wfm.tgz` 111888, `SHA256SUMS` 465; tất cả `root:root` `600`.<br>• Dòng `WFM_BACKUP_OK` không nằm trong 3 dòng journal cuối (lệnh chỉ lấy `-n 3`). Script chạy với `set -euo pipefail` và kết thúc thành công, nên đã tới lệnh `echo` cuối [SL]; sẽ đọc lại dòng này ở bước kiểm A7 (đã thấy, xem A7). | **Đạt** |
| A7 | 05/12 14:18:35 | Đăng chạy trong tab `c6`. sha256 `239b5e84…5d9d` OK. `The system will reboot now!`, SSH đóng. VM boot lúc 14:18:39 (`uptime -s`). | **Đạt** |
| A7 (kiểm sau reboot) | 05/12 14:19:35 (máy trạm), 14:20:39–14:22:40 (VM), 14:23:09 (máy trạm) | • Máy trạm (Claude, chỉ đọc), 1 phút sau reboot: `live`, `ready`, `HEALTH` đều `200`, `/root/login` `200`.<br>• VM, khối `A7chk` = 3 dòng kiểm của A7 + 4 lệnh chỉ đọc, sha256 `ba61e243…92a1` OK. Sau `sleep 120`: cả 5 container `Up 3 minutes`, không bị tạo lại (CREATED giữ nguyên); `api`, `postgres`, `redis` `healthy`; `proxy` publish 80/443.<br>• Đếm lỗi trong 5 phút log `api`: `0`.<br>• Timer: lần tới CN 06/12 01:30 (cột NEXT bị cắt, còn ~11h). Cột LAST hiện `Sat 2026-12-05 1…` (bị cắt); không có bản sao lưu mới ở lúc boot (dòng `WFM_BACKUP_OK` cuối vẫn là `20261205-1224`).<br>• Journal: `WFM_BACKUP_OK /data/backup/wfm/20261205-1224`, xác nhận A6.<br>• `web`: `wfm-runtime-env: no placeholder left …`, placeholder còn `0`: bản sửa A5a vẫn đúng sau restart.<br>• Máy trạm 14:23:09: `live`, `ready`, `HEALTH` `200`; `X-Trace-Id` `1`. | **Đạt.** Pha A xong |
| B2 (kiểm trước, máy trạm) | 06/12 ~16:58 | Claude, chỉ đọc, hỏi DNS 172.31.245.20 qua TCP: `uat-wfm.pcce3uat.com` không tồn tại; PTR `120.245.31.172.in-addr.arpa` không tồn tại; PTR .20 ra `uat-ad.pcce3uat.com` (có zone ngược). Cổng 443 của VM mở. | **Đạt** (như mong đợi) |
| B1a | 06/12 17:18:40 | Đăng gõ sudo trong tab `c7` (runner + `cr-run.sh`). sha256 `228fbd0c…cb79` OK, rc=0.<br>• `Certificate request self-signature verify OK`; subject `C = VN, O = Basebs, OU = VTB, CN = uat-wfm.pcce3uat.com`.<br>• `csr_pub` = `key_pub` = `64e7bc8f…bef8`: CSR khớp khoá đang dùng.<br>• In ra khối CSR (dữ liệu công khai). | **Đạt** |
| B2 (Claude gõ qua console, lần 1) | 06/12 17:22–17:23 | Console `UAT_AD_172.31.245.20` (Đăng đăng nhập, PowerShell Administrator). Công cụ gõ của Claude chỉ dán qua clipboard; console VM qua vCenter không nhận dán: 2 lần gõ lệnh kiểm trước (chỉ đọc) không hiện gì, dấu nhắc vẫn trống. **Chưa có lệnh nào chạy trên uat-ad.** Không thử cách khác; chuyển sang Đăng tự gõ (CR cho phép).<br>• Thấy trên màn hình (Đăng đã chạy trước đó): kho Root của uat-ad có 2 chứng chỉ `pcce3uat-UAT-AD-CA`: `FB124797…7591` (2022–2027) và `3469BBA7…D56A` (2025–2030, bản VM đang dùng). | Chưa chạy |
| B1b (lần 1) + kiểm chứng chỉ (Claude, chỉ đọc) | 06/12 17:26 (tải về), ~17:30 (kiểm) | Đăng tải `Downloads\certnew.cer` (2598 B, PEM) lúc 17:26. Claude chép sang thư mục riêng và đọc bằng `openssl x509`:<br>• Subject `DC=com, DC=pcce3uat, CN=Users, CN=Administrator`; SAN `othername: UPN:Administrator@pcce3uat.com`; EKU `TLS Web Client Authentication, E-mail Protection, Microsoft Encrypted File System`. Đây là chứng chỉ template **User** cấp cho tài khoản `Administrator`, không phải Web Server cho `uat-wfm`.<br>• ~~Khoá công khai `62073592…0705` ≠ `64e7bc8f…bef8`~~ **Claude kết luận sai, đã sửa ~18:00:** `openssl` trên máy trạm (Git Bash, Windows) in khoá với CRLF nên hash khác. Bỏ CR thì khoá của chứng chỉ này **trùng** CSR (`cmp` giống hệt): chứng chỉ được cấp **từ đúng CSR của WFM**, nhưng theo template User, nên CA thay subject/SAN bằng thông tin tài khoản gửi yêu cầu (`Administrator`). **Khoá riêng của nó chính là `/opt/wfm/certs/wfm.key` trên VM.**<br>• Issuer `pcce3uat-UAT-AD-CA`, serial `530000002AAF70FC77533C93EB00010000002A`, hiệu lực từ 06/12 17:15:55 (UTC+7), **trước** lúc B1a in CSR (17:18:40), tới 06/12/2027.<br>• Kho `CurrentUser\My` và `REQUEST` của máy trạm không có chứng chỉ nào của `pcce3uat` (khớp với việc khoá nằm trên VM).<br>• **Không dùng; B1c không chạy; trên VM không đổi gì.** | **Không đạt** (lần 1) |
| B1b (lần 2, thử lại 1) + kiểm (Claude, chỉ đọc) | 06/12 17:19:58 (CA cấp), 17:58 (tải về), ~18:02 (kiểm) | Đăng làm lại certsrv, tải `Downloads\certnew (2).cer` (2330 B). Claude chép sang thư mục riêng, đọc bằng `openssl`:<br>• Subject `C=VN, O=Basebs, OU=VTB, CN=uat-wfm.pcce3uat.com`; SAN `DNS:uat-wfm.pcce3uat.com`; EKU `TLS Web Server Authentication`; Key Usage `Digital Signature, Key Encipherment`.<br>• Issuer `pcce3uat-UAT-AD-CA`, AKI `5F:B1:0F:72…7D:67`; serial `530000002BB42641089915F4EA00010000002B`; hiệu lực 06/12/2026 17:19:58 → 05/12/2028 17:19:58 (UTC+7); SHA-256 `F0:9F:DB:E7…94:0B`.<br>• Khoá (bỏ CR): `64e7bc8f…bef8` = CSR = `wfm.key` (B1a).<br>• Chưa kiểm chuỗi với CA ở máy trạm (không có bản CA tại máy); B1c tự chạy `openssl verify` với `/opt/wfm/ca/pcce3uat-UAT-AD-CA.crt` trước khi đụng `wfm.pem`.<br>• Khối B1c điền PEM: sha256 `46118f3c…d57e`, `bash -n` OK, chỉ ASCII, LF; ngoài phần PEM giống hệt khối đã duyệt (so bằng script). | **Đạt** |
| B1c | 06/12 18:01:30–18:01:36 | Đăng gõ sudo trong tab `c8`. sha256 `46118f3c…d57e` OK, rc=0.<br>• `wfm.crt`: subject `CN = uat-wfm.pcce3uat.com`, issuer `pcce3uat-UAT-AD-CA`, hết hạn 05/12/2028 17:19:58 (UTC+7), SAN `DNS:uat-wfm.pcce3uat.com`.<br>• `openssl verify`: `wfm.crt: OK`; `KEY_MATCH`.<br>• `wfm.pem` `0:99` `640`, 6001 B, 18:01 (ghi đè tại chỗ); `wfm.pem.selfsigned.bak` `0:99` `640`, 2892 B (giữ giờ 04/12 17:26).<br>• `proxy` restart, `Up 5 seconds`, publish 80/443.<br>• `s_client` trên VM: subject/issuer như trên, `Verify return code: 0 (ok)`. | **Đạt** |
| B1c (kiểm từ máy trạm) | 06/12 ~18:03 | Claude, chỉ đọc. `openssl s_client -showcerts` tới 172.31.245.120:443 (SNI `uat-wfm.pcce3uat.com`): proxy gửi 2 chứng chỉ, lá SHA-256 `F0:9F:DB:E7…94:0B` (đúng `certnew (2).cer`), CA SHA-1 `34:69:BB:A7…D5:6A` (đúng thumbprint CA gốc trên `uat-ad`); `openssl verify` lá với CA: OK.<br>• `curl --cacert` CA UAT + `--resolve` (chưa có DNS): `/health/live`, `/health/ready`, `/root/login` đều `200`, không cần `-k`. Không có header HSTS (đúng, chưa bật).<br>• curl của Git Bash dùng Schannel báo `revocation status is unknown` nếu không có `--ssl-no-revoke`: chứng chỉ chỉ có CDP và AIA dạng `ldap:///` (CA doanh nghiệp), máy ngoài domain hoặc container không kiểm thu hồi được. Trình duyệt thường không chặn vì việc này; ứng dụng kiểm thu hồi chặt (.NET, Java) thì có thể [KTC]. | **Đạt.** G6 phần chứng chỉ xong |
| B2 (kiểm sau, máy trạm) | 06/12 18:02 | Đăng báo đã gõ B2 trên console. Claude hỏi DNS 172.31.245.20 bằng `Resolve-DnsName -TcpOnly` và `nslookup -vc`: `uat-wfm.pcce3uat.com` và PTR .120 vẫn `Non-existent domain`; `uat-ad.pcce3uat.com` vẫn ra .20. Claude không thấy màn hình console (cửa sổ VMware không ở trước). | **Chưa đạt**, chờ Đăng xem kết quả lệnh trên console |
| B2 (Đăng gõ lại, kiểm sau từ máy trạm) | 06/12 trước 18:44 (Đăng gõ), 18:44:17 (kiểm) | Đăng gõ lại B2 trên console `uat-ad`. Claude, chỉ đọc, hỏi DNS 172.31.245.20 qua TCP (`nslookup -vc`, `Resolve-DnsName -TcpOnly`):<br>• `uat-wfm.pcce3uat.com` A `172.31.245.120`, TTL 3600.<br>• `120.245.31.172.in-addr.arpa` PTR `uat-wfm.pcce3uat.com`, TTL 3600.<br>• Claude không thấy kết quả lần gõ trước trên console (vì sao lần đầu chưa có bản ghi: chưa rõ). | **Đạt.** G6 đóng |
| B4a, B5a kiểm trước (Đăng chạy, chỉ đọc) | 08/12 trước 10:55 | Đăng chạy trên `uat-awds` (RDP, SSMS và PowerShell Admin), gửi ảnh:<br>• `win_only = 0`: SQL Server cho đăng nhập bằng SQL login.<br>• `pcce_hds` `ONLINE`.<br>• **Đã có SQL login `wfmuser`** (`SQL_LOGIN`, `is_disabled = 0`). CR mong đợi chưa có login nào tên chứa `wfm`: chưa rõ ai tạo, quyền gì.<br>• `pcce_hds.dbo.t_Agent_Team` với `EnterpriseName LIKE 'VTB%'`: 0 dòng (bảng rỗng ở HDS hoặc tên team khác dạng): chưa có ID team.<br>• Registry `SuperSocketNetLib`: chỉ hiện cột `PSPath` (`MSSQL15.MSSQLSERVER`), cột `Certificate`, `ForceEncryption` bị cắt do bảng quá rộng: chưa biết.<br>• `adsisearcher` `vtb.sup01`: có user AD `CN=VTB SUP01,OU=PCCE_User,DC=pcce3uat,DC=com`, tức supervisor có sẵn **có** user AD; giả định "không cần user AD" ở B5a không đúng, giữ bước 1, OU `PCCE_User`. | **Dừng trước B4a:** chờ Đăng quyết dùng lại `wfmuser` hay tạo login mới; kiểm thêm (chỉ đọc). **08/12 Đăng chốt: tạo login mới `wfmuser2`**, không đụng `wfmuser` |
| B4a (Đăng làm, kèm verify) | 08/12, ảnh gửi cùng tin nhắn duyệt (~11:25) | Đăng tạo login `wfmuser2` trong SSMS trên `uat-awds`, rồi chạy khối Verify của B4a và lệnh registry, gửi ảnh:<br>• `wfmuser2` thuộc `db_datareader` trong `pcce_hds` (1 dòng).<br>• `EXECUTE AS LOGIN = 'wfmuser2'`: `can_insert = 0`, `can_read = 1` (đọc được `t_Termination_Call_Detail`).<br>• Team VTB trong `pcce_awdb`: `5000` `VTB_UAT`, `5001` `VTB_UAT02`, `5005` `VTB_UAT03`.<br>• Registry `MSSQL15.MSSQLSERVER\...\SuperSocketNetLib`: `Certificate` rỗng, `ForceEncryption = 0`. SQL Server dùng chứng chỉ tự sinh, nên B4c nhiều khả năng báo lỗi chứng chỉ (dự kiến phải chạy B4d) [SL].<br>• Ảnh tới cùng tin nhắn duyệt: Claude không thấy giờ Đăng tạo login so với lúc gõ duyệt. Mật khẩu Đăng giữ, không qua Claude.<br>• Ghi nhận thêm (không thuộc CR): trên `uat-awds` đang mở UltraViewer, 2 client, đang xem máy `PANIND-HANGNTT`. | **Đạt** |
| B3 (tạo tenant) | 08/12 11:33:00 (log `api`) | Đăng yêu cầu Claude làm trên trình duyệt ("vô trình duyệt tạo hết giùm anh"). Chrome đã có phiên root sẵn, Claude không dùng mật khẩu root.<br>• Claude điền form **Tạo tenant**: tên `VTB UAT`, email quản trị `admin@vtbuat.local` (Claude đặt), loại Dùng thử, giấy phép 50 agent, số agent 50, hết hạn 30/06/2027, shard tự chọn, bật cho phép đăng nhập. Ô mật khẩu để trống; Đăng gõ mật khẩu và bấm **Tạo tenant**.<br>• Sau khi tạo: danh sách có 1 tenant `VTB UAT`, Dùng thử, shard `local`, id `0721483c-5c77-4bb6-a830-9e5462afd7ac`.<br>• **Ngày hết hạn lưu thành 29/06/2027**, lệch 1 ngày so với 30/06/2027 đã chọn: nhiều khả năng FE đổi ngày theo UTC [SL]. Báo dev; không sửa trong CR này.<br>• Khối `Bv` (11:35:21, sha256 `1e06be17…3e3e` OK, chỉ đọc): `api` Up (healthy); log `Provisioning tenant 0721483c…`, `Seeded 34 common settings`, `Created administrator 857e9878…`, `AUDIT create Tenant … by …/root@wfm.local`, `tenant/create` 200; `Shard registry loaded: 1 shards, 1 tenants`. 11 dòng `WRN No instantiatable types implementing IEntityTypeConfiguration` (cảnh báo EF lúc nạp model, vô hại [SL]). Đếm `access_token` = `0`. rc=1 là do `grep -c` lệnh cuối không thấy dòng nào, không phải lỗi.<br>• 11:39 Đăng đăng nhập `/login` bằng `admin@vtbuat.local` (Claude điền tên đăng nhập, Đăng gõ mật khẩu). **Cài đặt › Tích hợp và hệ thống › Thiết lập chung**: múi giờ đã là `(GMT+07:00) Việt Nam (Hà Nội, TP. Hồ Chí Minh)` từ lúc cấp tenant, nút Lưu không sáng, không phải sửa.<br>• **Nhật ký hệ thống › Đăng nhập:** 08/12 11:39, `admin@vtbuat.local`, Thành công, IP **`10.69.68.8`** (máy trạm của Đăng), Chrome 158. Không phải 172.19.10.10, nên `KnownProxies` đúng. | **Đạt** |
| B4b (bật quét HDS) | 08/12 11:44:17–11:45:03 | Khối `B4b` (sha256 `a227ce18…a093` khớp tại máy trạm và trên VM), Đăng gõ sudo (lần 1 gõ sai, lần 2 đúng), rc=0:<br>• `Integration__Scan__Enabled=true`, `Integration__AgentState__Enabled=false`.<br>• `wfm.env`: `root:root 600`, 1347 byte. Cỡ file trước khi sửa không được ghi lại nên chưa đối chiếu được "ngắn đi 1 byte"; khối dừng nếu không thấy đúng 1 dòng `Scan=false`, và `grep` sau `sed` ra đúng 2 dòng mong đợi.<br>• `docker compose config -q` không báo lỗi; `up -d api`: postgres, redis Healthy, api Started.<br>• Sau 45 giây: `wfm-api-1` `Up 45 seconds (healthy)`; số dòng lỗi trong log 2 phút: `0`.<br>• Máy trạm (Claude, chỉ đọc): `curl --cacert` CA UAT `--ssl-no-revoke` tới `/health/live`, `/health/ready`: `200`, `200`. | **Đạt** |
| B4c lần 1 (kết nối PCCE) + `Bv` | 08/12 13:33–13:39 | Claude điền form **Kết nối tổng đài › PCCE**: máy chủ `uat-awds.pcce3uat.com`, cổng `1433`, DB `pcce_hds`, tài khoản `wfmuser2`; **tắt** công tắc "Bật quét dữ liệu" (form mặc định bật; lưu khi bật thì ứng dụng quét ngay, trước khi kiểm); để trống "Mật khẩu hết hạn ngày" (login `CHECK_EXPIRATION = OFF`) và "Múi giờ dữ liệu nguồn" (= múi giờ tenant). Đăng gõ mật khẩu, bấm Lưu, rồi Kiểm tra kết nối.<br>• Log `api` (giờ UTC): 06:33:53 `AUDIT update-settings ... connector-pcce` (khóa `pcce_scan_enabled`, `pcce_database_host`, `pcce_database_name`, `pcce_database_username`, `pcce_database_password`), PUT 200.<br>• 06:33:58, 06:34:16, 06:36:56 (3 lần kiểm): `Source check pcce ... failed: Cannot connect to SqlServer uat-awds.pcce3uat.com:1433/pcce_hds: A connection was successfully established with the server, but then an error occurred during the pre-login handshake. (provider: TCP Provider, error: 35 - An internal exception was caught)`. Log không in exception bên trong.<br>• Scan job: `pcce=off` (đúng, công tắc đã tắt). `api` `Up 2 hours (healthy)`; `grep -c access_token` = `0` (rc=1 của `Bv` là do dòng này, như mong đợi).<br>• Nhận định: TCP tới 1433 thông (đã kết nối được), lỗi nằm ở bước TLS trong pre-login. Trên Linux, `Microsoft.Data.SqlClient` báo chứng chỉ không tin cậy đúng dưới dạng error 35 này, và registry ở B4a cho thấy SQL Server dùng chứng chỉ tự sinh, nên nhiều khả năng là lỗi chứng chỉ [SL]. Khả năng còn lại: không khớp phiên bản TLS hoặc khóa chứng chỉ tự sinh quá ngắn so với OpenSSL trong container [SL]; khi đó B4d không giúp được. | **Không đạt, dừng:** lỗi không ghi rõ chữ "certificate", chờ Đăng quyết có chạy B4d để phân biệt hay không |
| B4d (TrustServerCertificate, chạy thử theo Đăng) | 08/12 13:41:04–13:41:50 | Đăng: "Chạy B4d thử" (Claude đề xuất chạy B4d để phân biệt lỗi chứng chỉ với lỗi TLS; vẫn lỗi y hệt thì rollback ngay). Khối `B4d` (sha256 `d19e31e1…8f28ff`), Đăng gõ sudo, rc=0:<br>• `grep ^Integration__`: `Scan=true`, `AgentState=false`, `Sources__TrustServerCertificate=true`.<br>• `wfm.env` `root:root 600`, 1347 → 1397 byte (+50, đúng độ dài dòng thêm kèm xuống dòng).<br>• `up -d api`: postgres, redis Healthy; `wfm-api-1` `Up 45 seconds (healthy)`. | **Đạt** |
| B4c lần 2 (kiểm lại, bật quét) | 08/12 13:42–13:44 | Claude bấm "Huỷ thay đổi" (bỏ ô mật khẩu Chrome tự điền, chưa lưu), rồi **Kiểm tra kết nối**:<br>• `Kết nối thành công lúc 13:42 · 281 ms · đọc được 4/4 bảng`; `Đọc được Termination_Call_Detail · đủ 20 cột`; `Đọc được Precision_Queue · đủ 2 cột`. Xác nhận lỗi lần 1 là lỗi chứng chỉ (chứng chỉ tự sinh của SQL Server).<br>• Claude bật công tắc "Bật quét dữ liệu", Lưu (1 thay đổi, ô mật khẩu để trống = giữ mật khẩu đã lưu; form hiện `Đã lưu`). Sau lưu: "Chưa có thay đổi".<br>• **Chưa quét được:** đầu trang vẫn `Kết nối: Đang tắt`; tab **Lịch chạy** (áp dụng cho mọi nguồn của tenant): `Chu kỳ quét cuộc gọi (phút) = 0` ("0 = tắt quét cho tenant"), chu kỳ workload `0`, đọc chồng lại `30`, quét lại ngày hôm trước `2` giờ, độ trễ an toàn trống (= 15), **"Lấy dữ liệu từ ngày" trống = lùi 12 tháng** ở lần quét đầu. CR không ghi các giá trị này. | **Một phần:** kết nối đạt, quét bật ở nguồn; chờ Đăng chốt chu kỳ quét và ngày bắt đầu lấy dữ liệu (lần đầu lùi 12 tháng sẽ đọc nhiều trên HDS UAT) |
| B4c lần 3 (lịch quét, quét đầu) | 08/12 13:45 | Đăng chốt: "lấy dữ liệu từ đầu năm luôn đi, do UAT người ta k có sử dụng liên tục đâu". Claude đặt ở tab **Lịch chạy**: `Chu kỳ quét cuộc gọi = 15` phút (Claude đề xuất, Đăng không đổi), `Lấy dữ liệu từ ngày = 01/01/2026`; các ô khác giữ mặc định (workload `0`, đọc chồng lại `30`, quét lại ngày hôm trước `2` giờ, độ trễ an toàn trống = 15). Lưu: đầu trang `quét dữ liệu mỗi 15 phút`.<br>• Claude bấm **Quét ngay**. Tab **Nhật ký**: `08/12/2026 13:45 · Quét ngay · 01/01/2026 00:00 – 08/12/2026 13:30 · Thành công · 24611 mới · 0 trùng · 0 bỏ qua` (mốc cuối = 13:45 trừ độ trễ an toàn 15 phút).<br>• Ô trạng thái đầu trang vẫn `Chưa chạy lần nào` dù Nhật ký đã có lần chạy: nhiều khả năng giao diện chưa tải lại [SL]; xem lại sau lần quét định kỳ.<br>• Còn: Đăng đối chiếu số cuộc gọi với CUIC (một ngày bất kỳ, cùng bộ lọc); `Bv` không có lỗi HDS sau lần quét định kỳ. | **Đạt một phần** (kết nối và quét đầu đạt; chờ đối chiếu CUIC) |
| B4c đối chiếu (CUIC, Đối soát WFM) | 08/12 ~14:00 | Đăng: "vô tab cuic tự đối chiếu đi". Claude làm trên Chrome, chỉ đọc (CUIC `172.31.245.54:8444`, phiên Đăng đã đăng nhập sẵn; chạy báo cáo, không lưu, không sửa).<br>• **CUIC** `Stock › CCE › CCE_AF_Historical › Precision Queue Interval All Fields`, 01/12–08/12/2026, cả ngày, chọn hết 42 PQ: dòng tổng `Queued 24`, `Completed Tasks Total 71`, `Abandoned 24`, `RONA 10`, `Handled 37`. Có số liệu ở 8 PQ (`PQ_Vietnamese` 29, `PQ_QuangNam` 13, `PQ_FE_CARD_LOSS` 12, `PQ_VNMienNam` 6, `PQ_FE_LOAN` 5, `PQ_VIP_VN` 3, `PQ_FE_CREDIT_CARD` 2, `PQ_UCRMV4` 1; cộng = 71, khớp dòng tổng). Theo ngày: 01/12 7, 02/12 1, 03/12 24, 04/12 16, 07/12 15, 08/12 8.<br>• **WFM › Kết nối tổng đài › PCCE › Đối soát dữ liệu** 03/12/2026 13:30–15:30: `Đoạn gọi gốc 60`, `Cuộc gọi sau ghép 26`, `Đang lưu trong WFM 26`, `Chưa có trong WFM 0`, `Lệch dữ liệu 0`, `Chỉ có trong WFM 0`; 22 cuộc gọi vào, 4 cuộc gọi ra, tất cả `Khớp`. CUIC cùng khung (các interval 13:30, 14:00, 14:30, 15:00): 13 task PQ. Hai số **không cùng định nghĩa**: WFM đếm mọi cuộc gọi ghép từ TCD (cả gọi ra, cả cuộc không vào PQ), CUIC chỉ đếm task đã vào PQ [SL]. Không chép số điện thoại vào vault.<br>• Cột Hàng đợi trong Đối soát đều `—`: **Cài đặt › Hàng đợi** của tenant chưa có hàng đợi nào ("Chưa có hàng đợi nào"). Cần tạo hàng đợi và gán PQ VTB thì mới so được theo hàng đợi với CUIC; việc cấu hình nghiệp vụ, ngoài CR này.<br>• Trạng thái nguồn sau khi tải lại: `Hoạt động bình thường`, lần chạy gần nhất 13:45, dữ liệu mới nhất 13:28, lỗi liên tiếp 0. | **Đạt** (HDS → WFM đủ và khớp theo Đối soát; so theo hàng đợi với CUIC chờ tạo hàng đợi) |
| B5a bước 1 (user AD) | 08/12 chiều | Console `uat-ad` (VMware Workstation và web console vCenter) bị vỡ hình ở màn hình đăng nhập. Claude kiểm từ máy trạm (chỉ đọc): ping .20 trả lời; TCP 53, 88, 389, 445, 80 mở; DNS trả `uat-wfm` → .120; TCP 3389 đóng. Kết luận: DC chạy bình thường, lỗi hiển thị; không reboot. Chuyển sang chạy từ `uat-awds` (RDP, PowerShell admin, join domain): `Get-Module -ListAvailable ActiveDirectory` có module `1.0.1.0`.<br>• Lần 1: `New-ADUser` không báo lỗi nhưng `Get-ADUser` báo không tìm thấy; dấu nhắc mật khẩu có khoảng 150 dấu `*` (nghi dán 2 lệnh cùng lúc) [SL]. Claude dừng, đưa lệnh kiểm chỉ đọc.<br>• Lần 2 (Đăng chạy lại, gõ mật khẩu): `Get-ADUser`: `CN=svc_wfm_sup,OU=PCCE_User,DC=pcce3uat,DC=com`, `Enabled True`, `PasswordNeverExpires True`, UPN `svc_wfm_sup@pcce3uat.com`. Lần 2 không báo "already exists", nên lần 1 không tạo được gì, không có user trùng. Mật khẩu Đăng giữ. | **Đạt** (lần thử thứ 2) |
| B5a bước 2–3 (agent Supervisor, Supervised Teams) | 08/12 chiều | Claude làm trên Chrome, cceadmin `https://172.31.245.53/cceadmin` (Đăng đăng nhập). Trước khi tạo, Claude đọc cấu hình 8 supervisor có sẵn qua API `unifiedconfig` (chỉ GET): mẫu `sup01` (ID `80003`) dùng Desk Settings `VTB_UAT_Agent_Desk_Settings` và giám sát đúng `VTB_UAT`, `VTB_UAT02`, `VTB_UAT03`; cả 8 supervisor không bật SSO.<br>• Nút **New** lúc đầu không mở form (2 lần bấm + Enter, trang không báo lỗi). Đăng: "bấm lại đi em"; bấm thêm 1 lần vẫn không mở; tải lại trang thì form New Agent hiện ra.<br>• Claude điền: Username `svc_wfm_sup@pcce3uat.com`, First/Last `WFM`/`Supervisor`, Agent ID trống (hệ thống cấp), Description `AI-WFM UAT Finesse supervisor (CR-WFM-APP B5a)`, Desk Settings `VTB_UAT_Agent_Desk_Settings`, Team `None`, tích **Is Supervisor**, không tích Enable SSO, **Login Enabled** giữ tích, không gán skill group; tab **Supervised Teams** thêm `VTB_UAT`, `VTB_UAT02`, `VTB_UAT03` (gán ngay trên agent, không sửa danh sách agent của team). Đăng gõ mật khẩu CCE (Claude đề xuất trùng mật khẩu AD), bấm Save: `Successfully saved WFM Supervisor (svc_wfm_sup@pcce3uat.com)`.<br>• Kiểm lại qua API (GET `agent?q=svc_wfm_sup`): **Agent ID `4260519`** (SkillTargetID `5206`), `supervisor true`, `loginEnabled true`, `ssoEnabled false`, Desk Settings `VTB_UAT_Agent_Desk_Settings`, team trống, không skill group, supervisorTeams = `VTB_UAT`, `VTB_UAT02`, `VTB_UAT03`.<br>• Còn: Verify trên Finesse (`/finesse/api/User/4260519`, role Supervisor và 3 team). | **Đạt** (cấu hình CCE); chờ Verify Finesse |
| B5a Verify (Finesse) | 08/12 15:45 | Trình duyệt máy trạm báo `ERR_NAME_NOT_RESOLVED` cho `uat-finesse.pcce3uat.com`: DNS mặc định của máy trạm không có zone `pcce3uat.com` (file hosts chỉ có dòng `uat-wfm`; `Resolve-DnsName -Server 172.31.245.20` trả `.56`). Lỗi của máy trạm, không ảnh hưởng VM (VM dùng DNS `.20`).<br>• Claude chạy ở tab terminal (chỉ đọc): `curl.exe --ssl-no-revoke --cacert uatca.pem --resolve uat-finesse.pcce3uat.com:8445:172.31.245.56 -u svc_wfm_sup@pcce3uat.com https://uat-finesse.pcce3uat.com:8445/finesse/api/User/4260519`; Đăng gõ mật khẩu ở dấu nhắc của curl. TLS kiểm theo CA UAT và đúng tên, không lỗi.<br>• XML trả về: `loginId 4260519`, `loginName svc_wfm_sup@pcce3uat.com`, `<roles>` có `Agent` và **`Supervisor`**, `<teams>` = **`5000 VTB_UAT`, `5001 VTB_UAT02`, `5005 VTB_UAT03`**, `state LOGOUT`, `teamId 1 Default` (agent không thuộc team nào, đúng như cấu hình), `skillTargetId 5206`. Đồng bộ sang Finesse ngay, không phải chờ.<br>• Đăng nhập Finesse API bằng `loginName` đạt. Claude đề xuất đặt mật khẩu CCE trùng mật khẩu AD (Đăng chưa xác nhận), nên chưa phân biệt Finesse kiểm mật khẩu nào [KTC]; không ảnh hưởng B5c. | **Đạt**: B5a xong |
| B5b (bật cờ trạng thái agent) | 08/12 15:46:00–15:46:45 | Khối `B5b` (sha256 `0108be1d…cbd8`), Đăng gõ sudo, rc=0:<br>• `grep ^Integration__`: `Scan=true`, `AgentState=true`, `Sources__TrustServerCertificate=true`.<br>• `wfm.env` `root:root 600`, 1397 → 1396 byte (−1, đúng chênh lệch `false` → `true`).<br>• `up -d api`: postgres, redis Healthy; `wfm-api-1` `Up 45 seconds (healthy)`; đếm lỗi log 2 phút = `0`.<br>• Máy trạm: `/health/live`, `/health/ready`: `200`, `200`. | **Đạt** |
| B5c (Finesse trên giao diện) | 08/12 15:50–16:26 | Claude điền **Kết nối tổng đài › Finesse › Kết nối**: máy chủ `uat-finesse.pcce3uat.com`, dự phòng và Domain XMPP trống, **Bảo mật XMPP `TLS trực tiếp (5223)`**, cổng XMPP `5223`, REST `8445`, công tắc "Bật nhận trạng thái Agent" bật (mặc định), hạn mật khẩu trống, **Team theo dõi trống** (= các team của supervisor), múi giờ Finesse trống (= tenant). Form không có ô team ID riêng.<br>• Lần 1 (Đăng chọn: "test trước cho anh dùng tên thường, không được mới sang ID"): tài khoản `svc_wfm_sup@pcce3uat.com`, Đăng gõ mật khẩu. Lưu lần đầu báo `Network Error`: VPN FortiClient của máy trạm rớt (16:22, mọi host `172.31.245.0/24` không vào được, 2 card Fortinet `Disconnected`), không phải lỗi ứng dụng. Đăng nối lại VPN, lưu thành công. **Kiểm tra kết nối**: `Kết nối thành công lúc 16:23` (REST). Luồng XMPP: `Đang lỗi`, 2 lỗi liên tiếp, `Finesse XMPP login refused (not-authorized)` lúc 16:24. TLS 5223 và chứng chỉ qua được, chỉ bước xác thực XMPP bị từ chối khi dùng tên.<br>• Lần 2 (lần thử lại thứ nhất, theo chỉ dẫn của Đăng): Claude đổi tài khoản sang **Agent ID `4260519`**, để trống mật khẩu (giữ mật khẩu đã lưu), Lưu (`Cập nhật thành công`). Sau ~20 giây: `Hoạt động bình thường`, lần chạy `16:25`, kết nối `Đang kết nối`, máy chủ đang dùng `uat-finesse.pcce3uat.com`, lỗi liên tiếp `0`. **Kết luận (đã xác minh): Finesse REST nhận tên đăng nhập, XMPP chỉ nhận Login ID.**<br>• Tab **Theo dõi** đã nhận sự kiện XMPP lúc 16:25 từ 3 agent Finesse: Login ID `80054`, `80055`, `80058` (máy lẻ `7055`, `7056`, `7059`), xếp vào "Agent Finesse không khớp" vì tenant chưa có người dùng WFM nào có máy lẻ trùng. Claude không bấm "Gán người dùng" hay "Bỏ qua" (cấu hình nghiệp vụ, ngoài CR).<br>• Verify màn **Tuân thủ** (đổi trạng thái 1 agent test) chưa làm được: cần tạo người dùng agent WFM có máy lẻ trùng Login ID Finesse. | **Đạt một phần:** luồng Finesse kết nối và nhận sự kiện; Verify màn Tuân thủ chờ ánh xạ người dùng |
| `Bv` sau B5c (log `api` 30 phút) | 08/12 16:29:56 | Khối `Bv` (sha256 `1e06be17…3e3e`), chỉ đọc, Đăng gõ sudo; rc=1 do `grep -c access_token` = `0` (như mong đợi). `wfm-api-1` `Up 43 minutes (healthy)`. Giờ log là UTC.<br>• **HDS:** lịch `pcce=*/15 * * * *`, quét lại ban đêm `0 19 * * *` (UTC, = 02:00 giờ VN). 09:15:05 `Scan pcce ... from uat-awds.pcce3uat.com:1433/pcce_hds: 1 window(s) from 12/08/2026 15:15:04` → `4 inserted, 24 read again (0 with new data)`. Không có lỗi HDS, chứng chỉ hay TLS.<br>• **Finesse:** 09:23:12 AUDIT lưu `finesse_host, finesse_username, finesse_password, finesse_xmpp_port, finesse_xmpp_security`, PUT 200. Không có AUDIT nào trước 09:23, nên lần lưu bị `Network Error` lúc VPN rớt **chưa tới server** (xác nhận nhận định trước đó). 09:23:51 `check-connection-finesse` 200. 09:24:01–09:24:37 `Finesse XMPP login refused (not-authorized)` 4 lần (thử lại sau 5, 10, 20, 40 giây). 09:24:43 AUDIT lưu `finesse_username`. 09:25:01 feed khởi động lại (`settings changed`); 09:25:02 `connected to finesse uat-finesse.pcce3uat.com:5223 tls (rest 8445) as 4260519@uat-finesse.pcce3uat.com/wfm-adherence, 3 node(s)`; `snapshot of 3 team(s): UnknownAgent=3, Stale=22`; `INTEGRATION finesse in connected success`. Cảnh báo: `no WFM user has the extension 80054/80055/80058 (Finesse login id); its changes are ignored`; `Integration alerts ...: 3 raised` (nhiều khả năng là 3 agent không khớp [SL]). Không có lỗi chứng chỉ hay TLS.<br>• JID XMPP ứng dụng dùng có dạng `<tài khoản>@<máy chủ Finesse>` (thấy trong log). Điền tên `svc_wfm_sup@pcce3uat.com` thì JID thành chuỗi có hai dấu `@`, Finesse không nhận; đó nhiều khả năng là lý do bị `not-authorized` [SL]. `3 node(s)` và `Stale=22` chưa rõ nghĩa trong tài liệu: có thể là 3 node pubsub của 3 team và 22 agent không có trạng thái mới [SL]. | **Đạt** (log sạch lỗi HDS/Finesse; còn cảnh báo agent không khớp, chờ ánh xạ người dùng) |
| B5c-T (bước thêm ngoài rev 3.4: người dùng test để Verify Tuân thủ) | 08/12 16:43 | Claude trình (chat): tạo 1 người dùng WFM trong tenant VTB UAT, máy lẻ = Login ID Finesse, quyền agent, không gán ca, không gửi mail; impact chỉ trong tenant UAT; Verify: agent hết "không khớp", đổi Ready/Not Ready thấy trên màn Tuân thủ; rollback: chuyển người dùng sang ngừng hoạt động (không xoá). **Đăng duyệt bằng lời: "tạo cho mình luôn đi"**, kèm agent test do team PCCE đăng nhập sẵn trên Finesse Desktop: **Login ID `80091`**, số máy `7091`. Máy lẻ trong WFM đặt `80091` (log `api` ghi rõ WFM so máy lẻ với Finesse login id). | **Thay bằng B5c-U** (Đăng đổi phạm vi: map cả team của luồng test inbound, không tạo 1 user lẻ) |
| B5c-U (bước thêm ngoài rev 3.4: map team UCRMV4 vào WFM, đổi supervisor kết nối Finesse) | 08/12 22:00–22:55 | Đăng: "muốn dùng chính supervisor mà UAT đang test inbound, và tất cả agent trong queue đó, map vô wfm"; chọn phương án **A: dùng 80090** ("A: dùng 80090"), duyệt nhập ("Nhập đi").<br>• **Luồng gọi test (chỉ đọc):** cceadmin API: DN `2873020208` (id `5084`, routing client `C5001` và `C5002`, MRD `Cisco_Voice`) → Call Type `CT_UAT_TESTCTI` (id `5026`). Đăng mở Script Editor `Callflow_TestCTI` bản `.002` (Active): Start → node DN → ✓ **Precision Queue `PQ_UCRMV4`** (điều kiện `A_UCRMV4 == true`) → Run Ext. Script `1900558868Busy1VN`, `20sMusic`, `1900558868Busy2VN` → End; ✗ → Release Call. Trong ảnh, khung Target dialed numbers của node DN (14 mục, thấy 11) **không có** `2873020208`; nếu 3 mục khuất cũng không có thì cuộc gọi vào số test đi nhánh Release, trái với thông tin "vào thẳng queue". Chưa kiểm Call Type Manager / Call Tracer [KTC].<br>• **Team UCRMV4** (id `5006`): 31 agent, supervisor duy nhất `80090` `ucrmv4_sup01`. Agent test `80091` (`ucrmv4_agent01`) thuộc team này, attribute `A_Vietnamese`, `A_UCRMV4`. Có 54 agent mang `A_UCRMV4` (30 ở UCRMV4, 16 ở VTB_UAT02, 8 ở VTB_UAT); chỉ map team UCRMV4 vì Finesse chỉ đẩy trạng thái agent thuộc team supervisor giám sát. WFM Đối soát 08/12 09:25–09:27: cuộc gọi vào được agent `80021` rồi `80017` (cùng team UCRMV4) nhận; Đối soát không hiện DNIS nên chưa chắc là cuộc gọi vào số test [SL].<br>• **WFM, Claude làm trên Chrome:** đổi tên địa điểm `UAT Test` → `VTB UAT`, nhóm `UAT Test Finesse` → **`UCRMV4`** (2 đối tượng tạo lúc B5c-T, dùng lại thay vì tạo mới). Tải mẫu nhập (`mau-nhap-nguoi-dung.xlsx`, không có cột extension, không có cột mật khẩu), dựng file `90-Raw/wfm-import/nhap-ucrmv4.xlsx` (không lên git): 31 dòng, email = username CCE `@pcce3uat.com`, nhóm `UCRMV4`, hồ sơ `Supervisor` cho `ucrmv4_sup01`, `Agent` cho 30 agent, quản lý trực tiếp = `ucrmv4_sup01`. Nhập: **31 thêm mới, 0 lỗi**. WFM tự sinh mật khẩu tạm, chỉ hiện 1 lần; Claude không tải, không xem, để Đăng quyết.<br>• **Extension = Login ID** cho 31 user (tab Thông tin, Lưu từng người; 80090 tay, 30 user còn lại bằng script trên trang). Đọc lại từng user sau khi lưu: **31/31 đúng** (80014–80018, 80020–80042, 80090–80092). Ghi chú nguồn chỉ lưu ở 80090 (script không điền được ô Ghi chú).<br>• **Kết nối Finesse:** Claude đổi Tài khoản supervisor `4260519` → **`80090`**, bấm Đổi mật khẩu; Đăng gõ mật khẩu Finesse của 80090, Lưu. Kiểm tra kết nối: **Kết nối thành công 22:54**, nguồn Finesse "Hoạt động bình thường". Tab Theo dõi: từ 22:54 có mã trạng thái mới chưa khai báo `NOT_READY_50002`, `LOGOUT_50003`, `NOT_READY_32767` (đã nhận sự kiện qua 80090); danh sách "Agent Finesse không khớp" chỉ còn `80054`, `80055`, `80058` (team VTB_UAT, sự kiện cũ qua `svc_wfm_sup`), không có agent UCRMV4 nào. Chưa đọc log `api` để xem JID [KTC].<br>• **Màn Tuân thủ:** Theo tổ chức "Không có nhóm nào có lịch hôm nay"; Theo agent "0 agent trong ca", ngoài ca 0. Lý do: tenant chưa có ca/lịch, và mã trạng thái Finesse chưa khai báo nên WFM bỏ qua. Banner báo khoảng mất trạng thái 16:24–16:25 (lúc đổi tài khoản ở B5c).<br>• `svc_wfm_sup` (4260519) không còn dùng cho kết nối; vẫn tồn tại trên AD/CCE. **Rollback B5c-U:** đổi lại tài khoản `4260519` (Đăng gõ mật khẩu); 31 user chuyển Ngừng hoạt động (không xoá). | **Đạt một phần** (map và kết nối đạt; Tuân thủ chờ khai báo mã trạng thái và lịch) |
| B5c-V (bước thêm ngoài rev 3.4: cấu hình Tuân thủ, ca, lịch cho team UCRMV4) | 08/12 ~23:00–23:28 | Claude trình bảng ánh xạ, ca hành chính 08:00–17:00 và lịch 31 user từ 09/12; **Đăng: "Duyệt, cấu hình đi"**. Claude làm trên Chrome, tenant VTB UAT.<br>• **Reason code (cceadmin API, chỉ GET):** team UCRMV4 có Not Ready `101`–`110`, Sign Out và Wrap-Up trống. Desk Settings `VTB_UAT_Agent_Desk_Settings`: `idleReasonRequired=false`, `logoutReasonRequired=false`, `agentStateAfterRONA=notReady`. Mã hệ thống: `32767` RONA, `50002` Connection Failure, `50003` Device Error.<br>• **Hoạt động:** `Trực điện thoại` (60, cả 4 cờ), `Nghỉ` (15, hợp đồng + trả lương), `Họp, đào tạo` (60, hợp đồng + làm việc + trả lương).<br>• **Nhóm trạng thái** (mã theo dạng `STATE` / `STATE_reasoncode`, suy từ tab Theo dõi [SL]): Sẵn sàng, phục vụ = `READY`, `RESERVED`, `TALKING`, `HOLD`, `WORK`, `WORK_READY`; Công việc khác = `NOT_READY_103/104/105/108/109/110`; Nghỉ = `NOT_READY_101/102`; Họp, đào tạo = `NOT_READY_106/107`; Không mã, RONA = `NOT_READY`, `NOT_READY_32767`; Lỗi hệ thống = `NOT_READY_50002/50003`, `LOGOUT_50002/50003`; Đăng xuất = `LOGOUT`.<br>• **Quy tắc:** Đúng lịch (Tuân thủ, 0); Lệch quá 5 phút (Không tuân thủ, 5, có Cảnh báo); Vi phạm ngay (Không tuân thủ, 0, Cảnh báo màu Vi phạm; lần đầu chưa bật Cảnh báo nên ma trận hiện "Lệch", đã sửa); Trung lập (Trung lập). **Ánh xạ 21/21 ô**, kiểm lại sau khi tải trang: Trực điện thoại: Sẵn sàng và Công việc khác = Đúng lịch, Nghỉ/Họp/Đăng xuất = Lệch 5, Không mã = Vi phạm ngay, Lỗi = Trung lập; Nghỉ: Nghỉ = Đúng lịch, Lỗi = Trung lập, còn lại Lệch 5; Họp, đào tạo: Họp = Đúng lịch, Lỗi = Trung lập, còn lại Lệch 5.<br>• **Loại ca** `Hành chính`; **Ca** `Hành chính 08–17` (mã `HC`, id `dc0a5a9b…`): Trực điện thoại, 08:00–17:00, 9:00, Thứ Hai–Thứ Sáu. Ca có **4 biến thể con không tên** (`326dcf31`, `4f3b5e50`, `da9a28b0`, `b5ec9752`, khung bắt đầu 08:00–00:00, kết thúc 17:00–00:00), sinh ra từ các lần lưu đầu khi form còn giá trị mặc định; hiện là 4 mục trống ở đầu danh sách Ca. Chưa xoá.<br>• **Nhóm ca** `UCRMV4 Hành chính` chứa ca HC (tạo để thử gỡ lỗi bên dưới); gán Nhóm ca này cho **1 user** `UCRMV4 AGENT02` (80092) để thử. 30 user còn lại chưa gán.<br>• **Xếp lịch: không làm được.** Lưới Lịch làm việc: chọn 31 agent × 09–11/12, bấm Gán ca… thì danh sách ca "Không có dữ liệu"; gõ `HC` vào ô thì bị từ chối: "Không có ca hoặc ngày nghỉ nào có tên tắt này" (mã `SD_20`). Gán Nhóm ca cho user không đổi gì. Nguyên nhân (đã xác minh): API `setting/api/shift/get-all` trả ca HC và 4 biến thể với **`IsActive: false`**; mã giao diện lưới lịch (`index-qkS4vZES.js`) chỉ lấy ca `IsActive && !IsOvertime`; form Ca (`hook-CoJi3xbn.js`) mặc định `IsActive: false` và **không có ô nào để bật**. Nghĩa là mọi ca tạo qua giao diện đều không dùng được trên lưới lịch; lỗi của ứng dụng [SL: chưa hỏi dev]. Claude dừng, không sửa payload API hay DB (vượt lỗi bằng cách mạnh tay hơn, cần Đăng quyết).<br>• **Rollback B5c-V:** xoá ánh xạ, quy tắc, nhóm trạng thái, hoạt động, ca, loại ca, nhóm ca vừa tạo (tenant UAT); bỏ Nhóm ca khỏi user 80092. Chưa có lịch nào được lưu. | **Đạt một phần** (Tuân thủ cấu hình xong; lịch bị chặn vì ca `IsActive=false`) |
