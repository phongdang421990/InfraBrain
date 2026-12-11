---
type: system
status: draft
updated: 2026-12-11
tags: [aicc, lab, freeswitch, contact-center]
---
# AICC labtest (aicc-app01)

AI Contact Center bản lab (voicebot + call center trên FreeSWITCH) ở LAB-Test [[FSG02]]. Dùng làm nguồn cuộc gọi cho [[AIQC]] LAB (quyết định của Đăng ngày 03/12).

Nguồn: khảo sát chỉ đọc trên .202 ngày 2026-12-10 09:49 (Đăng tự đăng nhập root; script `survey-202.sh` để ở scratchpad của phiên, không lưu vào vault). Ngoài ra: anh Kiệt xác nhận qua chat 09/12; tài liệu `00-Inbox/AICC-Noibo2 _ Guide_Install_AICC.docx`; vCenter LAB CSV 02/12.

## Tổng quan
| Mục | Giá trị | Nguồn |
|---|---|---|
| App | `aicc-app01`, 172.23.90.202/24, gateway 172.23.90.254. VM `LAB_AICC_app01` | Khảo sát 10/12 |
| DB | 172.23.90.203 (VM `LAB_AICC_DB01`, hostname `aicc-db01`), Debian 12, PostgreSQL 17.9, database `voicebot_db`, user `voicebot_user`. `log_statement = none` | Anh Kiệt 09/12; khảo sát chỉ đọc .203 10/12 |
| Ai cài / quyền | Bên anh Khôi cài; anh Kiệt không nắm hạ tầng. **Đăng toàn quyền trên LAB**, thay đổi không cần hỏi hay báo anh Khôi, anh Kiệt (vẫn đi qua CR) | Anh Kiệt 09/12; Đăng 11/12 |
| OS / tài nguyên | Debian 12; 2 vCPU, 7,8 GB RAM (dùng 2,6 GB); `/` 58 GB, đã dùng 48%; uptime 77 ngày | Khảo sát 10/12 |
| Phiên bản AICC | **1.0.11** (`/opt/voicebot-publish/version.json`). Source cũ ở `/opt/voicebot-source` là 1.0.5. Cùng bản với [[Heineken]] | Khảo sát 10/12 |
| Service | `aicc.service` (`dotnet /opt/voicebot-publish/VoiceBotConnector.dll`, user `voicebot`), `freeswitch`, `nginx` 1.22.1, `redis-server` (127.0.0.1), `coturn`. Có agent Veeam và Checkmk (6556) | Khảo sát 10/12 |
| FreeSWITCH | **1.11.0**, cùng máy App, gói SignalWire. Đã nạp `mod_audio_fork`, `mod_callcenter`, `mod_event_socket`, `mod_json_cdr`, `mod_xml_curl`, `mod_sofia`. xml_curl trỏ `http://172.23.90.202:5000/ai-callcenter/fs/{configuration,directory,dialplan}` | Khảo sát 10/12 |
| CDR | JSON CDR ở `/var/lib/freeswitch/json_cdr` (`callbot`, `excluded`, `ingested`), có file mới tới 09/12 19:44 | Khảo sát 10/12 |
| Ghi âm | Web System Settings → Call Center → Recording Storage: **Local Storage**, root `/mnt/data/recordings`. Thư mục nằm trên đĩa `/` (`/dev/sda1`, không phải share), chủ `freeswitch:freeswitch`, quyền `drwxrwxr-x+` (có ACL, chưa rõ cấp cho ai). Cấu trúc `<tenant-slug>/YYYY/MM/DD/<uuid>.mp3`, file `664`. Có 1255 mp3 và 9 wav, tổng 170 MB; file mới nhất 10/12 thuộc `ncbdemo`, `col`. `/var/lib/freeswitch/recordings` trống. Recording & Retention: MP3, Stereo, xoá sau 180 ngày, chạy 01:00 (tenant `tenant` của BVB: 90 ngày) | Web 10/12; khảo sát chỉ đọc .202 ngày 11/12 |

## Cổng đang nghe
| Cổng | Bind | Tiến trình | Ghi chú |
|---|---|---|---|
| TCP 22 | 0.0.0.0 | sshd | Cho root đăng nhập bằng mật khẩu (`permitrootlogin yes`, `passwordauthentication yes`) |
| TCP 80 | 0.0.0.0 | nginx | `server_name voicebot.example.com` (vẫn để mẫu). `/api/`, `/ws/`, `/hubs/`, `/swagger/` → localhost:5000 |
| TCP 5000 | **0.0.0.0** | dotnet (AICC) | Backend để lộ ra cả dải LAB, không đi qua nginx |
| TCP 8084 | 0.0.0.0 | dotnet | ESL Outbound (Callflow) |
| TCP 8021 | **0.0.0.0** | FreeSWITCH ESL | ACL `event_socket_acl` (default deny) cho phép 127.0.0.1, 172.20.10.0/24, **172.23.90.0/24**, 10.0.0.0/24, 10.69.68.0/24 |
| UDP/TCP 5060 | .202 | FreeSWITCH internal | |
| UDP/TCP 5080 | .202 | FreeSWITCH external (trunk) | |
| TCP 5066, 7443 | .202 | FreeSWITCH WS / WSS | WebRTC |
| TCP 8081, 8082 | .202, ::1 | FreeSWITCH | Nhiều khả năng là cổng WebSocket của `mod_audio_fork` / verto [SL] |
| UDP 1337 | 0.0.0.0 | FreeSWITCH | Chưa rõ |
| 3478/5349/10000 | .202 | coturn | TURN |

Máy không có firewall (nft / iptables / ufw đều trống).

**Web (thử GET từ máy Đăng, 10/12):**
- Địa chỉ publish: **https://test.basebs.cloud/ai-callcenter/** (Đăng chỉ 10/12).
- Dùng được: **http://172.23.90.202:5000/ai-callcenter/**. File tĩnh và API dưới `/ai-callcenter/` đều trả 200. Đăng nhập: form thường (so `Users.Username`, BCrypt) hoặc SSO `https://test-sso-root.basebs.cloud`.
- Tài khoản của Đăng: `dangtp@basebs.com`, SuperAdmin tenant 2 (Id 140), tạo qua [[2026-12-10-aicc-lab-user-dangtp]]. Đăng đăng nhập được, đủ menu (10/12). Tài khoản `tayh@basebs.com` anh Kiệt gửi sai mật khẩu.
- Qua nginx cổng 80 thì **trang trắng**. HTML nạp `/ai-callcenter/assets/*.js` nhưng nginx trả 404, vì nginx vẫn dùng file mẫu cũ (`server_name voicebot.example.com`, chỉ proxy `/api/`, `/ws/`, `/hubs/`, `/swagger/`), chưa theo BasePath `/ai-callcenter`. Muốn sửa phải có CR trên AICC và báo bên anh Khôi.

## Trunk (sofia external, 10/12)
Có 13 gateway, tất cả `NOREG` (trunk theo IP, không đăng ký). Gateway trỏ tới:
- **10.189.70.13**: VGW LAB, Cisco 2911 theo [[BaseBS-Infra-Master-Overview]]. Gateway `VGW_LAB` có 66/88 cuộc gọi ra lỗi.
- **172.23.90.77**: VM `LAB_SIP_Rec`. Gateway `vCUBE` và `VGW_In`; `vCUBE` có 8/77 cuộc gọi ra lỗi. Tài liệu dev của AIQC (`cucm-connector/Phase-0-findings.md`) gọi .77 là CUBE và cho biết nó đang gửi SIPREC tới SRS 172.23.90.66 / .99.
- **172.23.90.185**: `LAB_C247S_Aut` (voiceportal labtest).

Tính từ lúc FreeSWITCH khởi động: inbound 0/0, outbound 97/198 lỗi. Nghĩa là cuộc gọi vào AICC lab không đi qua các gateway này (có thể vào thẳng profile).

## Kết nối với AIQC (.107), theo khảo sát
- Web (10/12, chỉ đọc): System Settings → AICC đặt ESL `172.23.90.202:8021` (đã có mật khẩu). Integrations có các tab Event Webhooks (chưa có webhook nào), API Access, AICC Plugin Integration, **Recording Push** (AICC chép file ghi âm sang SFTP/FTP/FTPS theo lịch; chưa có đích nào) và Third party (LCM).
- Form tạo webhook của 1.0.11 có 13 event, đặt theo tên FreeSWITCH: `CHANNEL_OUTGOING/PROGRESS/CREATE`, `CHANNEL_ANSWER/HOLD/UNHOLD`, `TRANSFER`, `CHANNEL_HANGUP_COMPLETE`, `RECORDING_READY`, `SURVEY_RESULT`, `CALL_RESULT`, `DIALER_ATTEMPT_RESULT`, `STATE_CHANGE`. Form cho thêm custom header, timeout, retry, backup URL, nút "Send test". Admin Guide §20 đã cũ (#155).
- Tenant `BASEBS LAB TEST` có slug là **`test`**: API base `/ai-callcenter/api/cc/test/pub/`, thư mục ghi âm `test/`.
- .202 → .107:80 mở, `GET /ai-qc/` = 200. **Webhook AICC → AIQC đi được về mạng.**
- ESL .107 → .202:8021: ACL đã cho cả dải 172.23.90.0/24, **không cần sửa ACL**. Chỉ cần mật khẩu ESL (Đăng nhập vào AIQC). Chưa thử kết nối.
- SFTP: sshd có `sftp-server`, chưa có user riêng cho AIQC. Chỉ có `root`, `baseuser`, `gitlab-runner` có shell.

## Rủi ro
- Root SSH bằng mật khẩu, và mật khẩu đó dùng chung với DB, lại đã gửi plaintext qua chat (#156).
- Backend 5000 và ESL 8021 mở 0.0.0.0, máy không có firewall. Bất kỳ máy nào trong 172.23.90.0/24 hoặc dải VPN 10.69.68.0/24 có mật khẩu ESL đều điều khiển được FreeSWITCH.
- 2 vCPU, thấp hơn mức 4 vCPU tài liệu khuyến nghị.

## Cần xác minh
- [[open-questions]] #155 (tên trường trong payload webhook, cần thử bằng Send test), #156 (credential).
- ACL trên `/mnt/data/recordings` đang cấp cho ai (`getfacl`).
- Cuộc gọi vào AICC lab đi từ VGW nào.

## Lịch sử
- 2026-12-09: anh Kiệt chỉ .202 / .203.
- 2026-12-10: khảo sát chỉ đọc .202 (lần đầu SSH bị đóng kết nối ngay sau dấu nhắc mật khẩu, nhiều khả năng do quá LoginGraceTime; lần sau chạy được). Tạo note.
- 2026-12-10: khảo sát chỉ đọc DB .203; CR-LAB-AICC-USER tạo SuperAdmin `dangtp@basebs.com` (Id 140), Đăng đăng nhập web đạt.
- 2026-12-10: đọc cấu hình trên web (Recording Storage, Integrations, form webhook mở ra rồi bỏ, **không lưu**).
- 2026-12-11: khảo sát chỉ đọc `/mnt/data/recordings` trên .202. Lần 1 bị đóng kết nối ngay sau dấu nhắc mật khẩu, lần 2 ra file rỗng, lần 3 chạy được. Đóng #161.
