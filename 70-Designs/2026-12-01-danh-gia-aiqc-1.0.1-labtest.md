---
type: design
status: draft
updated: 2026-12-02
tags: [design, aiqc, ai, labtest, review, release]
---
# Đánh giá gói release AIQC 1.0.1 trước khi triển khai labtest

> **Cập nhật 01/12:** Đăng chốt không triển khai LAB-Test nữa; đích mới là **UAT VTB** ([[FHN01]], 172.31.245.0/24). Kế hoạch triển khai: [[2026-12-01-aiqc-1.0.1-vtb-uat]]. Các phát hiện về gói release ở §1–§3 và §5 vẫn giữ nguyên. Riêng §4 (phạm vi labtest) đã được thay bằng kế hoạch mới.
>
> **Cập nhật 02/12:** Đăng xác nhận quay lại **LAB-Test** (email anh Phong 02/12: Đăng cấp OS, anh Phong tự triển khai). §4 dùng lại. Điều kiện 2 và 3 của L1 (rà vCenter LAB, IP trống) đã có kết quả ở [[2026-12-02-vsphere-LAB-aiqc-labtest]]. CR cấp OS: [[2026-12-02-aiqc-1.0.1-lab-vm]].

- **Đề bài:** anh Phong (Head of Service Delivery) giao Đăng "review qua trước"; trước mắt triển khai AIQC trên labtest. Nguồn: email "Triển khai AIQC trên môi trường labtest !", 30/11 08:36.
- **Hệ thống:** [[AIQC]]. Môi trường đích: LAB-Test 172.23.90.0/24 ở [[FSG02]].
- **Người làm:**
  - Agent chính: đọc email, Drive (sizing/firewall, test, Sonar), thread SSO và vault.
  - `app-ops`: đọc hết 1.392 dòng hướng dẫn cài đặt. Agent chính đã đối chiếu lại khoảng 40 dòng được trích dẫn, tất cả khớp.
- **Chi tiết từng mục của hướng dẫn cài đặt:** [[2026-12-01-aiqc-1.0.1-review-hd-cai-dat]].
- **Chưa đọc:**
  - File mô hình `.drawio.xml`: connector Drive không đọc được định dạng này.
  - HDSD admin / end-user.
  - Sheet "Sizing SIPREC".
  - Nội dung gói build (không tải về), nên chưa xem được `deploy.sh`, `update.sh`, `aiqc.service`, `nginx.conf`.

## 1. Kết luận
- Gói bàn giao **đầy đủ về hình thức** và tốt hơn hẳn đợt AICC Heineken. Gói gồm:
  - sizing kèm firewall rule;
  - hướng dẫn cài 21 mục, có backup/restore, upgrade/rollback, rotate key, xử lý sự cố;
  - HDSD;
  - bộ SIT gần 3.000 test case;
  - ảnh Sonar.
- **Chưa nên cài ngay.** Có 3 điểm chặn lab, cần anh Kiệt / Sang trả lời trước:
  1. **File cấu hình mẫu trỏ tới DB + Redis dev 172.23.90.98.** Máy này nằm ngay trong dải LAB-Test, và `deploy.sh` tự start service. VM lab mới vì thế sẽ nối vào DB dev trước khi kịp sửa cấu hình. Chính tài liệu thừa nhận điều này ở dòng 495.
  2. **Chưa chắc đang cài build nào.** Gói "linux-x64" thực chất là source và được build ngay trên server, không kèm checksum. Gói được upload lúc 16:45 ngày 30/11, tức 8 tiếng sau email. Ngoài ra, init SQL có 2 nguồn, và tài liệu nói 2 điều ngược nhau về việc chạy lại.
  3. **Chưa có danh sách Internet cần mở lúc cài** (apt, .NET, npm, NuGet, Playwright). Danh sách egress lúc chạy thì có, nhưng không khớp tài liệu.
- **Điểm chặn production, cần đưa lên anh Phong:** AIQC gửi ghi âm và transcript ra AI cloud nước ngoài, nhưng email không nhắc gì chuyện này. Theo tài liệu là Google Gemini, Azure Speech, OpenRouter; theo file firewall là OpenAI và Vertex AI `us-central1`. Với khách hàng ngân hàng, đây là quyết định về dữ liệu cá nhân và hợp đồng, không phải quyết định kỹ thuật.
- **Các điểm chặn production khác:**
  - Chỉ chạy standalone, không HA.
  - Cấu hình mặc định mở quá rộng.
  - Phần realtime chưa được test hiệu năng.

## 2. Gói bàn giao: email nói gì, Drive thực tế có gì
| Hạng mục trong email | File trên Drive | Ghi nhận |
|---|---|---|
| Mô hình | `AIQC-Standalone _ AIQC System Design.drawio.xml` (anh Kiệt, sửa 30/11 08:26) | Chưa đọc được |
| Sizing | Sheet `AIQC_Noibo2 \| AIQC Sizing Firewall Rule` (anh Kiệt, sửa 28/11 12:00) | Có thêm **firewall rule và egress Internet**, email không nhắc |
| Tài liệu triển khai | `AICC-Noibo2 _ Guide_Install_AIQC.docx`: phiên bản 1.0.1, đề ngày 03/11/2026, 1.392 dòng | Xem §3B |
| HDSD | `AIQC_ADMIN_GUIDE.docx` (9,1 MB, 25/11) và `AIQC_USER_GUIDE.docx` (2,6 MB, 28/11), đều của Sang | Chưa đọc (không cần cho phần hạ tầng) |
| Source build sẵn `/ai-qc/` | `aiqc-1.0.1-linux-x64.tar.gz`, 20,5 MB, Sang upload **30/11 16:45** | Thực chất là source (`deploy/`, `Backend/`, `ClientApp/`). Không có checksum, không có CHANGELOG |
| Test case + Performance | `SIT_TestCase_AIQC_RTM_xlsx.xlsx` (PhuongLT, sửa 28/11 15:48) và thư mục `Performance` | Xem §3A |
| Sonar | 2 ảnh PNG chụp 28/11 15:47 | Xem §3A |

## 3. Phát hiện
Mức: **Chặn lab**, **Chặn prod**, **Nên làm**. Ký hiệu: [TL] = tài liệu ghi, [SL] = suy luận, [KTC] = kiến thức chung, cần xác minh.

### A. Email, file sizing/firewall, test, Sonar, SSO (agent chính)
| # | Mức | Phát hiện | Nguồn |
|---|---|---|---|
| A1 | Chặn prod | **Dữ liệu cuộc gọi đi ra AI cloud nước ngoài.** File firewall mở App ra cổng 443 tới: `api.openai.com` (REST + realtime WSS); `generativelanguage.googleapis.com`; tuỳ chọn `us-central1-aiplatform.googleapis.com` (Vertex AI, region Mỹ) và `oauth2.googleapis.com`. Ghi âm của khách hàng ngân hàng là dữ liệu cá nhân. Cần có quyết định về: chuyển dữ liệu ra nước ngoài (Luật Bảo vệ dữ liệu cá nhân hiệu lực 01/01/2026, NĐ 13/2023 [KTC]); điều khoản hợp đồng với khách hàng; ISO 27001 A.5.23 và A.5.34. Người quyết: anh Phong, ISO và khách hàng | Sheet firewall; tài liệu dòng 218–220, 1299 |
| A2 | Chặn lab | **Nhà cung cấp AI không khớp.** Sheet ghi OpenAI + Gemini, còn Azure OpenAI để "tạm chưa dùng". Tài liệu lại ghi: Gemini (STT + chấm điểm), **Azure Speech** (STT realtime), **OpenRouter** (AI Decision, model cố định `typesafe/jev-1.14`). Lab cần chốt dùng nhà cung cấp nào, key của ai, ai trả tiền | Sheet; tài liệu 218–220 |
| A3 | Nên làm | Gửi mail qua `smtp.gmail.com:587` cần một tài khoản Gmail kèm app password. Nên dùng SMTP relay của công ty; ở lab có thể tắt | Sheet |
| A4 | Chặn prod | **Standalone, không HA.** Email xác nhận điều này, tài liệu dòng 347 ghi SIPREC "cài chung máy, không HA", dòng 1241 ghi không có Backup CTI Manager. Ghi âm nằm trên đĩa 2 (500 GB) của App VM, còn backup ghi âm chỉ được ghi là "cân nhắc" (1146). Vậy App VM là điểm lỗi đơn cho cả ứng dụng lẫn dữ liệu ghi âm | Email; tài liệu |
| A5 | Chặn lab | **Sizing chưa đủ cho lab.** Sizing prod: App 8 vCPU / 12 GB / 80 + 500 GB; DB 4 / 6 / 80 (PostgreSQL 17); tổng 12 vCPU / 18 GB / 660 GB. Email chỉ nói lab hạ App xuống 4 vCPU / 6 GB, chưa nói gì về DB và đĩa ghi âm, trong khi App lab còn phải build .NET + Node tại chỗ. Đĩa 500 GB không có cơ sở tính (số cuộc/ngày, codec, thời hạn lưu; xem [[open-questions]] #38). Còn một sheet "Sizing SIPREC" riêng (tài liệu dòng 212) mà email không gửi | Sheet; email; tài liệu 212 |
| A6 | Nên làm | **Vòng đời phần mềm [KTC].** Debian 12.8 là bản point 11/2024, Debian 12 đã sang pha LTS từ 06/2026. Node.js 20.20.2 hết hỗ trợ từ 30/04/2026. .NET 10 và PostgreSQL 17 vẫn còn hạn. Debian cũng lệch chuẩn RHEL / Oracle Linux đang dùng (webportal-TEST chạy RHEL 8.10), nên cần baseline patch và monitoring riêng | Tài liệu 196–200 |
| A7 | Nên làm | **Firewall rule:** RTP App→VGW UDP 8000–65000 quá rộng. SIP/RTP đi UDP, không mã hoá. Sheet ghi VGW→App SIP 5080, còn tài liệu ghi 5060 (drachtio). Dòng "App→Grafana 5050" bị ngược chiều; đúng ra là Prometheus → App:5050 | Sheet; tài liệu 355, 371, 394, 1122 |
| A8 | Chặn prod | **Bằng chứng Sonar yếu:** chỉ có 2 ảnh chụp SonarQube Community. Project là `AIQC-BE` (không có FE, siprec, cucm-connector) và đang ở **Version 1.0.0**. Lần phân tích khoảng 27/11 18:47, tức trước khi đóng gói 1.0.1. Quality Gate "Passed" nhưng gate đã bị nới: coverage yêu cầu 0% (thực tế 0,0% trên 27k dòng mới), duplication cho phép 20%. Không có quét thư viện (SCA) | 2 ảnh Sonar |
| A9 | Chặn prod | **Kết quả SIT đẹp bất thường và không khớp nhau.** Bảng theo nhóm: 2.999/2.999 TC chức năng "Đạt", 50 nhóm, 1 tester, test từ 02/10 đến 16/11. Bảng theo mức ưu tiên lại chỉ có 2.664 TC / 2.406 Đạt (High 203/211, Medium 2.137/2.387), lệch khoảng 258 TC. Không thấy dữ liệu Defect Log. Lần test cuối là 16/11, trước build 1.0.1 (30/11) | Sheet Test Summary |
| A10 | Chặn prod | **Hiệu năng chưa phủ phần nặng.** Chỉ có 6 TC "Tải & đồng thời", ứng với các thư mục 100/200/300 file có và không qua SFTP, ngày 09/11. Nhóm "Chất lượng thoại & ghi âm" có **0 TC**, nhóm "Chịu lỗi & phục hồi" có **0 TC**. Trong khi đó email lại lấy realtime recording + agent assist làm lý do prod cần nhiều resource. Lab 4 vCPU / 6 GB cũng không đủ để kết luận về hiệu năng | Sheet Test Summary; thư mục Performance |
| A11 | Chặn lab (chọn đúng SSO) | SSO Cloud 3.2.1 đã hỗ trợ AIQC; SSO VTB đang hoàn thiện. Ngày 26–27/11 SSO vừa gặp sự cố: tạo 387 user làm mất nhóm user của UCRMv4.0, và đường dẫn API đồng bộ nhóm bị cấu hình sai. Lab nên dùng tài khoản local trước, vì SSO là tuỳ chọn (tài liệu §10.3). Khi tích hợp SSO thì dùng tenant không phải production | Thread "V/v triển khai SSO môi trường Cloud + môi trường VTB !" |
| A12 | Chặn lab | **Không xác định được build.** Gói lên Drive lúc 30/11 16:45, sau email 08:35, còn tài liệu đề ngày 03/11. Cần sha256 + commit/tag + CHANGELOG. Bài học từ AICC: file systemd trên Drive từng bị cụt dòng ([[open-questions]] #42) | Metadata Drive; tài liệu 157–158 |

### B. Hướng dẫn cài đặt (app-ops; chi tiết ở [[2026-12-01-aiqc-1.0.1-review-hd-cai-dat]])
| # | Mức | Phát hiện | Dòng |
|---|---|---|---|
| B1 | Chặn lab | `appsettings.json.example` chứa JWT:Secret và Encryption:Key cố định của source, kèm connection string trỏ **DB + Redis dev 172.23.90.98**. `deploy.sh` start service ngay, nên VM mới có thể nối vào DB dev [TL 495]. Mật khẩu DB dev coi như đã lộ cho mọi người có gói, vì ENC: được mã hoá bằng key nằm cùng file [SL]. Vault chưa có máy .98 trong inventory LAB | 489–495, 519 |
| B2 | Chặn lab | Init SQL có 2 nguồn: link Drive (325) và file trong gói (995). Dòng 337 ghi "chỉ chạy 1 lần, chạy lại sẽ sinh quyền thừa và dòng trùng", còn dòng 1198 ghi "chạy lại an toàn" | 325, 337, 995, 1198 |
| B3 | Chặn lab | Gói là source, build ngay trên server và chạy root. Không có danh sách egress lúc cài: §2.4 chỉ là link tới sheet, sheet chỉ có egress lúc chạy, còn §20 lại trỏ ngược về §2.4 | 424–428, 225, 1323 |
| B4 | Nên làm | Lệnh tạo DB ở dòng 279 có mật khẩu mẫu trông như thật [MASKED]. Không dùng lại mật khẩu này; sinh mật khẩu riêng và lưu vào password manager | 279 |
| B5 | Chặn prod | **Cấu hình mặc định mở quá rộng.** `TrustedProxyCidrs` mẫu tin cả dải private (bắt đầu từ 10.0.0.0/8), nên /swagger và /metrics mở cho toàn LAN. Backend nghe 0.0.0.0:5050. `/fs/*` và `/qc-realtime/ingest` không có xác thực. Tài liệu không có lệnh host firewall. Ngoài ra có thể giả header X-Forwarded-For [SL, cần dev xác nhận] | 185, 519, 719, 733, 1120 |
| B6 | Chặn lab | Ai mở trang đầu tiên (Initial Setup) sẽ thành **Root**, mà service lại tự start. Phải tạo Root ngay qua SSH tunnel, trước khi publish | 737 |
| B7 | Chặn prod | **Stack SIPREC thiếu kiểm soát.** Script clone từ GitHub cá nhân (`kietcaodev/...`) và không pin version; script chạy `apt upgrade -y`; Docker + rc.local + forever đều chạy root; token SignalWire nằm trong Google Doc dùng chung; script vẫn báo thành công khi đã lỗi | 392–400, 416 |
| B8 | Chặn prod | **Backup có lỗi.** Cron thiếu `pipefail`, nên khi pg_dump lỗi vẫn ra file .gz và vẫn xoá bản cũ [SL]. Restore bắt đầu bằng `DROP DATABASE … WITH (FORCE)`. Bản backup key không mã hoá và nằm cùng máy. Ghi âm chỉ được ghi là "cân nhắc" backup | 1144–1176 |
| B9 | Nên làm | **Upgrade / rollback.** SQL chạy khi bản cũ còn đang chạy. Build tại chỗ nên downtime bằng thời gian build. Rollback không hoàn lại unit, connector, DB. `.env.production` (SSO) có thể mất ở lần update sau [SL] | 787, 1194–1217 |
| B10 | Nên làm | **Web.** Mặc định chỉ HTTP 80, trong khi sheet ghi proxy → App 443. `client_max_body_size` 10M, trong khi app nhận tới 100 MB/file. `server_name` mẫu là 192.168.1.221 | 615, 631 |
| B11 | Nên làm | **Lặt vặt.** §11.1 thiếu Bước 4. Pool 300 kết nối so với `max_connections` mặc định 100 [KTC]. Bảng sizing trong tài liệu lệch cột. Tên hệ thống ghi nhầm "AICC" | 153, 208–210, 573, 819–827 |

## 4. Phạm vi labtest đề xuất
| Pha | Làm | Chưa làm | Điều kiện sang pha sau |
|---|---|---|---|
| **L1** | 2 VM (App + DB) trong LAB-Test, chạy chế độ **Recorded Call only**: upload file ghi âm qua web, Gemini chuyển giọng nói và chấm điểm. Tạo 1 tenant test. Chạy lại SIT và perf 100/200/300 file. Backup (cron đã sửa) và **thử restore** 1 lần | SIPREC/FreeSWITCH, CUCM, SSO, SMTP, OpenRouter, Azure Speech, Agent Assist | Dev trả lời các câu chặn lab; L1 pass SIT |
| L2 | Nguồn SFTP (tài liệu chưa có hướng dẫn); SMTP qua relay nội bộ | — | Có hướng dẫn SFTP |
| L3 | Live Call (SIPREC) với VGW/CUBE lab và Azure Speech | CUCM | Stack SIPREC đã sửa; có VGW lab |
| L4 | CUCM JTAPI (cần CUCM lab); SSO (tenant không phải prod, bắt buộc HTTPS); Agent Assist | — | Đã có quyết định về dữ liệu cho prod |

**Điều kiện trước L1.** Mọi việc chạm vào hệ thống phải đi qua `change-request`.
1. Có sha256 + commit/tag + CHANGELOG của gói. Đọc trước `deploy.sh`, `update.sh`, `aiqc.service`, `nginx.conf`, `appsettings.json.example` và init SQL.
2. Rà vCenter LAB 172.23.90.10 (chưa rà, [[open-questions]] #33). Cần đủ khoảng 8 vCPU / 12–14 GB RAM / 160 GB, cộng đĩa ghi âm cho lab.
3. Xác minh 2 IP còn trống trong 172.23.90.0/24. Tránh .98 (dev AIQC), .172 (DB lab unify chat), .197 (webportal-TEST) và .10/.12/.254.
4. **Chặn VM App → 172.23.90.98** (cổng 5432, 6379) bằng host firewall **trước** khi chạy `deploy.sh`. Đồng thời chặn 5050/6379 từ bên ngoài vào.
5. Mở egress Internet qua firewall LAB cho 2 giai đoạn:
   - lúc cài: danh sách do dev cung cấp;
   - lúc chạy: `generativelanguage.googleapis.com:443`.

   Chưa rõ firewall LAB là FG SMB 10.189.110.1 hay FW-LAB 10.189.14.109 (xem [[2026-11-27-rule-693-vpn-hiepvt-labdb]]).
6. Chọn cách truy cập, một trong hai:
   - chỉ dùng IP nội bộ;
   - publish `test.basebs.cloud/ai-qc/` giống labtest BVB [SL]. Khi đó proxy phải hỗ trợ WebSocket và body ≥ 100 MB, `TrustedProxyCidrs` chỉ chứa IP proxy.

   Dù chọn cách nào cũng phải tạo Root trước khi publish.
7. Gemini API key cho lab: xác định ai cấp, tài khoản/billing của ai, quota bao nhiêu. Key lưu trong password manager, Đăng tự nhập trên UI. Chỉ dùng ghi âm giả lập hoặc ghi âm nội bộ, không dùng ghi âm khách hàng thật.
8. Snapshot VM trước khi deploy. Ghi CR `50-Changes/2026-12-xx-aiqc-1.0.1-labtest.md`.

## 5. Câu hỏi gửi anh Kiệt / Sang
**Chặn lab** (đã ghi vào [[open-questions]] #48–#55):
1. sha256 + commit/tag + CHANGELOG của `aiqc-1.0.1-linux-x64.tar.gz`. Tài liệu (đề 03/11) có khớp build này không?
2. Init SQL dùng file trong gói hay file ở link Drive? Chạy lại có an toàn không?
3. 172.23.90.98 là máy gì? Đề nghị bỏ connection string thật và key cố định khỏi file mẫu, và không tự start khi còn cấu hình mẫu.
4. Danh sách domain Internet cần mở lúc cài và lúc chạy.
5. Sizing lab cho App (có build tại chỗ) và DB. Lab có cần đĩa ghi âm không, nếu có thì bao nhiêu?
6. Publish lab qua cổng 80 hay 443, dùng host nào?
7. Lab dùng nhà cung cấp AI nào, ai cấp key, có được gửi ghi âm test ra ngoài không?
8. Gửi `deploy.sh`, `update.sh`, `aiqc.service`, `nginx.conf`, `encrypt-tool.html` để review trước.

**Chặn production** (gộp ở [[open-questions]] #56):
- Bảo vệ dữ liệu khi gửi ra AI nước ngoài: region, DPA, cam kết không dùng để train, che PII, khách ngân hàng đã chấp thuận chưa.
- Nhà cung cấp AI thực tế là gì.
- HA/DR.
- Bảo mật mặc định: key mẫu, `TrustedProxyCidrs`, bind 5050, xác thực `/fs/*`.
- Đóng gói lại stack SIPREC.
- Cổng 5060 hay 5080.
- Backup, restore và retention ghi âm.
- Sonar cho đúng bản 1.0.1 (BE + FE + SCA).
- Test hiệu năng Live Call và failover.
- HTTPS.

## 6. Việc tiếp theo
1. Đăng phản hồi anh Phong (tóm tắt §1) và gửi các câu chặn lab cho anh Kiệt / Sang. Claude soạn nháp nếu cần, Đăng tự gửi.
2. Rà vCenter LAB bằng infra-sentinel (read-only, Đăng đăng nhập SSO).
3. Có câu trả lời thì viết CR L1 bằng `change-request`: VM, IP, host firewall, egress, cài đặt.
4. Khi bàn tới production, đưa A1 vào [[risk-register]].

## Nguồn
- Gmail:
  - thread "Triển khai AIQC trên môi trường labtest !" (27/11 09:27, 30/11 08:35, 30/11 08:36);
  - thread "V/v triển khai SSO môi trường Cloud + môi trường VTB !" (SSO 3.2.1, sự cố 26–27/11).
- Drive, đọc ngày 01/12:
  - sheet sizing/firewall;
  - Google Doc `Guide_Install_AIQC`;
  - sheet Test Summary trong `SIT_TestCase_AIQC_RTM_xlsx.xlsx`;
  - thư mục Performance (chỉ xem danh sách file);
  - 2 ảnh Sonar;
  - metadata của gói build và HDSD.
- Vault: [[BaseBS-Infra-Master-Overview]] (LAB-Test), [[BVB-WebPortal-FE]], [[2026-11-27-hnk-aicc-1.0.11-upgrade]], [[open-questions]] #33, #38, #42.
