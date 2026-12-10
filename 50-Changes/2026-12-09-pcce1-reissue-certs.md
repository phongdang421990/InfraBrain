---
type: change
status: approved
risk: TB
window: 11–17/12/2026, ngoài giờ cao điểm, từng node một
systems: [finesse01 10.138.139.16, finesse02 10.138.139.36, cuic01 10.138.139.20, cuic02 10.138.139.40, 10.138.139.81 (chưa rõ máy), labyengaocrm (lab)]
customer: Toàn bộ khách dùng PCCE1 (VIKKI, VCCB, VRB, PhuLong, PLSL, YenGao, Novaland_Test_CRM)
updated: 2026-12-09
tags: [change, pcce1, finesse, cucm, cuic, certificate, contact-center]
---
# CR-PCCE1-CERT-REISSUE: cấp lại cert cho các node PCCE1 sau khi gia hạn CA

Chỉ làm sau khi [[2026-12-09-pcce1-rootca-renew]] xong và verify. Rủi ro [[risk-register]] R-047. Site [[FSG01]].

## Mục tiêu và lý do
Mọi cert còn hiệu lực do `pccebasebs-PCCE-AD-CA` cấp đều hết hạn 2026-12-20 21:36. Gia hạn CA không kéo dài các cert này.

## Danh sách cần cấp lại
Nguồn: `07-issued-all.csv` (khảo sát 09/12 16:41) và `show cert list own` Đăng gửi 09/12 17:28.

**Đang dùng cert do CA PCCE1 cấp (đã xác minh bằng `show cert list own` / `show cert own`, 09/12 17:28–17:32):**
| # | Node | IP | Cert CA cấp đang dùng | Hạn | Thứ tự đề xuất |
|---|---|---|---|---|---|
| 1 | finesse02 | 10.138.139.36 | tomcat (cấp 22/02/2022) | **2026-12-20 21:36:41** | 1 (gộp được với CR restart finesse02) |
| 2 | finesse01 | 10.138.139.16 | tomcat (cấp 05/01/2022); ipsec tự ký | **2026-12-20 21:36:41** | 2 |
| 3 | cuic01 | 10.138.139.20 | tomcat, serial …0039 (Request 57), SAN `cuic01.pccebasebs.com`, `pccebasebs.com`; ipsec tự ký | **2026-12-20 21:36:41** | 3 |
| 4 | cuic02 | 10.138.139.40 | tomcat, serial …0019 (Request 25), SAN `pccebasebs.com`, `cuic01`, `cuic02`; **ipsec** serial …001A (Request 26) | **Đã hết hạn từ 2021-12-20 10:46** (cả hai) | 4. Không bị hạn 20/12 ép, nhưng làm cùng đợt cho sạch |
| 5 | 10.138.139.81 | 10.138.139.81 | Request 62–66 (CN là IP) | 2026-12-20 | **Chưa biết là máy gì** |
| 6 | labyengaocrm | ? | Request 61 | 2026-12-20 | Cuối, hoặc bỏ nếu lab không còn dùng |

**cuic02 chạy cert hết hạn suốt 5 năm** mà hệ thống vẫn hoạt động. Tuy vậy, trình duyệt mở báo cáo trên cuic02 chắc chắn đang báo lỗi chứng chỉ. ipsec hết hạn có thể làm hỏng DRS (backup / restore giữa các node CUIC); cần kiểm trạng thái backup DRF của CUIC [SL]. Với ipsec, đề xuất sinh lại cert **tự ký** cho giống cuic01, thay vì xin CA cấp. Cách làm chi tiết và đồng bộ ipsec-trust giữa 2 node cần duyệt riêng.

**Ngoài phạm vi: CUCM .18, .19, .39** đều đang dùng cert tự ký cho mọi mục đích (tomcat, CallManager, CAPF, TVS, ipsec…). 4 cert CA cấp ngày 06/10/2025 cho cucmpub/sub1/sub2 (Request 67–70) **chưa từng được cài** hoặc đã bị thay. CUCM không bị ảnh hưởng ngày 20/12.

Không còn cert hiệu lực từ CA này, nên cũng ngoài phạm vi: msncb, msyengao, crmyengao, vccbaqm, outbound, msvgs, ece_webserver, VHUWEBCHAT, ice-holcim1, expe/expc (xem [[open-questions]] #159).

## Cách cấp cert trên CA này (Stand-alone CA, không có template)
Các lần trước cert được xin qua web enrollment (Requester `NT AUTHORITY\IUSR`). Cách dưới đây dùng dòng lệnh, chạy trên PCCE-AD:
1. `certreq -submit -config "PCCE-AD.pccebasebs.com\pccebasebs-PCCE-AD-CA" <node>-tomcat.csr` → ghi lại **RequestId**. Stand-alone CA thường để yêu cầu ở trạng thái chờ (pending).
2. Nếu pending: `certutil -resubmit <RequestId>` (phát hành).
3. `certreq -retrieve -config "PCCE-AD.pccebasebs.com\pccebasebs-PCCE-AD-CA" <RequestId> <node>-tomcat.cer`
4. `certutil -dump <node>-tomcat.cer`. Phải thấy:
   - NotAfter khoảng 2031 (5 năm). Nếu vẫn là 2026-12-20 nghĩa là CA chưa gia hạn: dừng.
   - Issuer `pccebasebs-PCCE-AD-CA`.
   - **SAN** đúng như CSR. Nếu SAN bị mất: dừng. Không tự bật cờ `EDITF_ATTRIBUTESUBJECTALTNAME2` trên CA nếu chưa có CR riêng.
   - EKU có Server Authentication (và Client Authentication nếu CSR có).

## Phạm vi ảnh hưởng
- **Finesse:** restart Finesse Tomcat đăng xuất agent đang ở node đó. Agent phải đăng nhập lại hoặc chuyển sang node kia. Trong lúc làm, cụm chỉ còn 1 node.
- **CUIC:** restart dịch vụ CUIC làm gián đoạn báo cáo và gadget Live Data trong vài phút.
- **CUCM tomcat:** restart Cisco Tomcat ảnh hưởng web admin, UDS / Jabber, Extension Mobility, dịch vụ điện thoại trên node đó. **Không** ảnh hưởng xử lý cuộc gọi.
- **CUCM CallManager** (nếu có): ảnh hưởng xử lý cuộc gọi trên node đó. Cần làm riêng, ngoài giờ, có duyệt riêng.
- **Máy agent:** cert mới cùng tên CA. Xem phép thử ở [[2026-12-09-pcce1-rootca-renew]] để biết có phải phân phối cert CA mới không. Máy nào phải bấm bỏ qua cảnh báo thì phải chấp nhận lại **ở cả 8445 và 7443**.

## Điều kiện tiên quyết (không đạt thì DỪNG)
| # | Việc | Phải thấy |
|---|---|---|
| G1 | CR-PCCE1-CA-RENEW xong | Có `C:\Temp\pccebasebs-PCCE-AD-CA-2036-b64.cer`, NotAfter ≈ 2036 |
| G2 | Đồng hồ node lệch < 10 phút so với PCCE-AD | CA lùi NotBefore 10 phút (`ClockSkewMinutes = 10`). finesse02 chậm khoảng 3–9 phút, cụm Finesse mất NTP (R-048): so `show status` với giờ PCCE-AD ngay trước khi upload |
| G3 | Node còn lại của cặp đang chạy tốt | Finesse: `SystemInfo` = `IN_SERVICE`. CUCM: node kia `utils service list` bình thường |
| G4 | Đã báo khách / team trực | Đăng xác nhận |
| G6 | **Máy agent đã có cert CA `pccebasebs-PCCE-AD-CA` (bản 2036) trong Trusted Root** (chỉ chặn với Finesse và CUIC). IT từng ngân hàng tự nạp; BaseBS gửi file CA (Đăng quyết định 09/12 17:34), chờ từng khách xác nhận | Kiểm 1–2 máy agent mỗi khách: `certmgr.msc` thấy `pccebasebs-PCCE-AD-CA` hạn 2036. Hiện máy agent chỉ ghim một cert leaf (thumbprint 408f101b…, ảnh 09/12 17:11), nên đổi cert khi chưa nạp CA thì agent sẽ bị cảnh báo chứng chỉ |
| G5 | Đã lưu cert đang dùng | Tải `.pem` hiện tại trong OS Admin > Certificate Management (để đối chiếu) |

## Kế hoạch tối 2026-12-09 (Đăng, 17:37)
- Làm finesse02 rồi finesse01 ngay tối 09/12. Email gửi IT ngân hàng sáng 10/12, tức **làm khi G6 chưa đạt**. Cần Đăng duyệt bỏ qua G6.
- Hệ quả: từ lúc đổi cert tới khi IT ngân hàng nạp CA, trình duyệt máy agent báo cảnh báo chứng chỉ ở finesse01/02. Agent phải bấm chấp nhận ở **8445 và 7443**, nếu không desktop báo lỗi kết nối notification. Báo team trực và đầu mối khách trước ca sáng 10/12.
- Restart Finesse Tomcat trên finesse02 trong đợt này thay luôn cho [[2026-12-09-restart-finesse-tomcat-finesse02]].
- Phương án lùi cuối cùng nếu cert mới lỗi: `set cert regen tomcat` (về cert tự ký) rồi restart. Không quay lại được cert cũ, vì key cũ đã bị thay khi sinh CSR và upload cert mới; cert cũ cũng hết hạn 20/12.

### Kiểm tra trước giờ làm (09/12 21:45–21:55)
- finesse02 `show status` 21:45:36; Đăng ước lệch khoảng **10 phút chậm** so với điện thoại. SystemInfo (ảnh 21:55) `IN_SERVICE`, timestamp 14:49:45Z.
- G2 sửa thành phép kiểm cụ thể: CA lùi NotBefore 10 phút, nên node chậm d phút thì phải chờ ít nhất (d − 10) phút sau khi cấp mới upload. Cách làm: trước khi upload, so `NotBefore` của cert mới (giờ máy agent / PCCE-AD) với `show status` của node; **giờ node phải muộn hơn NotBefore**. An toàn nhất là chờ khoảng 15 phút sau khi cấp. Không đổi `ClockSkewMinutes` của CA, không sửa NTP trong đợt này (R-048 làm riêng).

## Các bước cho một node Finesse (finesse02 trước, rồi finesse01)
OS Admin: `https://<node>.pccebasebs.com:8443/cmplatform`.
| # | Việc | Verify | Rollback |
|---|---|---|---|
| 1 | Chuyển agent đang ở node này sang node kia | Không còn agent ở node này | — |
| 2 | OS Admin > Security > Certificate Management > **Generate CSR**: purpose `tomcat`, key 2048, SHA256, SAN giữ như cert cũ. Tải CSR | Có `.csr`. Cert đang chạy chưa đổi | Không cần |
| 3 | Cấp cert theo mục "Cách cấp cert" | `certutil -dump` đạt cả 4 điểm | `certutil -revoke <serial>` nếu cấp sai |
| 4 | Upload `pccebasebs-PCCE-AD-CA-2036-b64.cer`, purpose **tomcat-trust** | `show cert list trust` thấy CA, NotAfter ≈ 2036 | Xóa bản vừa upload |
| 5 | Upload `<node>-tomcat.cer`, purpose **tomcat** | "Success: Certificate Uploaded" | Cert cũ vẫn chạy tới 20/12 nếu chưa restart |
| 6 | CLI: `utils service restart Cisco Tomcat` ; `utils service restart Cisco Finesse Notification Service` ; `utils service restart Cisco Finesse Tomcat` | Mỗi lệnh báo STARTED; `utils service list` không có service mới bị STOPPED | Service không lên sau 2 lần thử → `utils system restart` cho node đó |
| 7 | `show cert own tomcat` | NotAfter ≈ 2031 | — |
| 8 | Trình duyệt: `https://<node>:8445/finesse/api/SystemInfo` và `https://<node>:7443` | `IN_SERVICE`; cả 2 cổng trả cert mới | — |
| 9 | Đăng nhập thử 1 agent và 1 supervisor ở node này | Call Control tải được | — |
| 10 | `utils dbreplication runtimestate` | Replication bình thường (09/12 queue finesse02 là 1432) | — |

## CUIC: cuic01 (.20) và cuic02 (.40), chỉ cert tomcat
Đợt này chỉ đổi **tomcat**. ipsec của cuic02 (hết hạn từ 2021) làm riêng sau, khi đã xem lịch sử backup DRF.
Khảo sát 10/12 08:23 (CLI Đăng gửi): **cuic01 .20 = Publisher**, **cuic02 .40 = Subscriber**. Mô hình **co-resident CUIC + Live Data + IdS**: có các service CCE Live Data (NGINX, Socket.IO, Web Service…) và Cisco Identity Service, tất cả STARTED. DRF Master chạy trên cuic01. Giờ 2 node khớp giờ thật, không lệch.
Cert tomcat được dùng chung cho CUIC (8444), Live Data (12005, 12008) và IdS (8553). Vì vậy quy trình CUIC của Cisco cho PCCE dùng `utils system restart` sau khi upload cert, để mọi service nạp cert mới.
OS Admin: `https://cuic0X.pccebasebs.com:8443/cmplatform`. **Làm cuic02 (subscriber, cert đã hết hạn) trước, sau đó cuic01 (publisher).**
| # | Việc | Verify | Rollback |
|---|---|---|---|
| 0 | CLI: `show network cluster` (xem node nào là publisher), `utils service list` (lấy đúng tên service Reporting / Live Data), `show status` (so giờ) | Ghi lại tên service; giờ node lệch < 10 phút, hoặc chờ sau khi cấp cert | — |
| 1 | Generate CSR: purpose `tomcat`, CN `cuic0X.pccebasebs.com`, Parent Domain `pccebasebs.com`, 2048 / SHA256. Tải CSR | CSR đúng CN/SAN (gửi agent chính kiểm) | Không cần |
| 2 | Cấp cert trên PCCE-AD: `certreq -submit` → `certutil -resubmit` nếu pending → `certreq -retrieve` → `certutil -dump` | NotAfter ≈ 2031, có DNS Name `cuic0X.pccebasebs.com`, có Server Authentication | `certutil -revoke` nếu cấp sai |
| 3 | Upload `pccebasebs-PCCE-AD-CA-2036-b64.cer` làm **tomcat-trust** trên node | Thành công, hoặc báo đã tồn tại | Xóa bản vừa upload |
| 4 | Upload `cuic0X-tomcat.cer` làm **tomcat** | "Success" | Cert cũ vẫn chạy tới khi restart |
| 5 | **Ngoài giờ cao điểm, từng node một**: `utils system restart` (khoảng 15–20 phút; báo cáo và Live Data trên node đó gián đoạn, node còn lại vẫn phục vụ) | Node lên lại, `utils service list` toàn STARTED như trước (DRF Master chỉ chạy trên cuic01) | Không lên → console VM trên vCenter 10.0.3.50, báo agent chính |
| 6 | `show cert own tomcat`; trình duyệt xem cert ở `https://cuic0X.pccebasebs.com:8444/cuic`, `:12005`, `:12008`; mở 1 báo cáo; kiểm gadget Live Data trên Finesse; trong CUIC > Data Sources, Live Data Streaming phải Online | Cert hạn 2031 ở cả 3 cổng; báo cáo và Live Data chạy | — |

## CUCM
Ngoài phạm vi: cả 3 node .18 / .19 / .39 đều dùng cert tự ký (`show cert list own`, 09/12 17:28). Node .18 báo `WARNING: DNS unreachable` khi đăng nhập CLI, cần theo dõi riêng.

## 10.138.139.81 và labyengaocrm
Xác định máy và dịch vụ trước (IIS? ứng dụng Java?), rồi bổ sung bước vào CR này. Windows / IIS: xin cert theo mục "Cách cấp cert" (CSR tạo trên máy đó), nhập vào `LocalMachine\My`, đổi binding (`netsh http show sslcert` để xem binding hiện tại). Nếu ứng dụng dùng Java keystore: `keytool -list`, Đăng tự gõ mật khẩu keystore.

## Phê duyệt
- Mỗi node một lần duyệt: **"DUYỆT CR-PCCE1-CERT-REISSUE finesse02"**, rồi **"… finesse01"**, v.v.
- Gộp với [[2026-12-09-restart-finesse-tomcat-finesse02]]: **có** (restart Finesse Tomcat finesse02 trong đợt này).
- Thời điểm duyệt: 2026-12-09 21:57. Đăng gõ "DUYỆT" ngay sau yêu cầu duyệt "CR-PCCE1-CERT-REISSUE finesse02, finesse01, bỏ qua G6". Hiểu là duyệt **finesse02 và finesse01**, **bỏ qua G6** (khớp quyết định 17:37: làm tối nay, sáng 10/12 gửi email cho IT ngân hàng). Không áp dụng cho cuic01, cuic02, .81, lab.
- 2026-12-10 08:26: Đăng gõ "DUYỆT" ngay sau câu hỏi duyệt CUIC. Hiểu là duyệt **đổi cert tomcat trên cuic02 rồi cuic01**, restart bằng `utils system restart` từng node ngoài giờ cao điểm, **bỏ qua G6**. Không gồm ipsec cuic02, .81, lab.
- 2026-12-10 09:57: Đăng quyết định **tối 10/12 làm nốt finesse01 (upload + restart) và restart cuic01**, dù IT ngân hàng chưa cài CA. Trong ngày gửi email cho khách kèm CA, hướng dẫn ngắn và mô tả hiện tượng nếu chưa cài. Agent chưa cài CA sẽ gặp cảnh báo trên mọi node Finesse/CUIC từ 11/12, đã báo trước rủi ro trình duyệt khóa nút "Proceed".

## Kết quả thực tế
| Node | Ngày làm | Cert mới (serial, NotAfter) | Verify | Ghi chú |
|---|---|---|---|---|
| finesse02 | 2026-12-09 22:06–22:11 | B: CSR (RSA 2048, SHA256, SAN finesse02 + pccebasebs.com, EKU server+client) → Request **75**, `20 -- Issued`, serial `290000004bc25e375fe7611b0b00020000004b`, NotBefore 2026-12-09 21:58, **NotAfter 2031-12-09 22:08**, SAN đúng, có Server Authentication | B đạt; C: Đăng báo upload tomcat-trust + tomcat xong (22:16, chưa có ảnh) | PCCE-AD = 10.138.139.53 (RDP). D–E (log CLI 22:24): đã restart Cisco Tomcat và Cisco Finesse Notification Service (đều STARTED). **Trong log không có lệnh restart Cisco Finesse Tomcat**, cần xác nhận. `show cert own tomcat`: serial …4B, 2026-12-09 21:58:24 → **2031-12-09 22:08:24**, SAN đúng. `utils service list`: tất cả STARTED, DRF Master dừng như cũ. `utils dbreplication runtimestate` 22:15 (giờ node): **REPL. QUEUE 0 cả hai node** (sáng 09/12 là 1432). SystemInfo finesse02 `IN_SERVICE` (15:14:53Z). Giờ finesse02 vẫn chậm khoảng 9 phút. | 22:29: trình duyệt ở `:8445/desktop` nhận **cert mới** (fingerprint SHA-256 f804ad45…751221, trùng `show cert own tomcat`; hạn 2031-12-09), nên Finesse Tomcat đã dùng cert mới. Trình duyệt máy Đăng báo "Not secure" vì máy chưa nạp CA 2036. 22:33: Đăng nạp CA 2036 vào kho user (`certutil -addstore -user Root`), mở lại Chrome: trang đăng nhập finesse02 **hết cảnh báo cert**. Đã chứng minh: chỉ cần nạp cert CA là máy agent tin cert mới. 22:34: `:7443` (Openfire HTTP Binding) cũng dùng cert mới, fingerprint f804ad45…751221, không cảnh báo. Chờ: đăng nhập thử agent (Call Control) |
| finesse01 | 2026-12-10 08:15 | A: CSR kiểm bằng openssl, chữ ký OK, CN `finesse01.pccebasebs.com`, RSA 2048, sha256, SAN `pccebasebs.com` + `finesse01.pccebasebs.com`, EKU server+client | A đạt | Đang giờ hành chính: A–C không ảnh hưởng; D (restart) để ngoài giờ cao điểm hoặc sau khi khách nạp CA |
| cuic02 | 2026-12-10 08:30 | 1: CSR single-server (đã bấm OK cảnh báo thay cert multi-server cũ 2017 trên cuic02); openssl verify OK, CN `cuic02.pccebasebs.com`, RSA 2048, sha256, SAN `pccebasebs.com` + `cuic02.pccebasebs.com`, EKU server+client | 1 đạt; 2: Request **77**, pending → resubmit → Issued; NotBefore 2026-12-10 08:21, **NotAfter 2031-12-10 08:31**, SAN `pccebasebs.com` + `cuic02.pccebasebs.com`, có Server Authentication | 3–4: Đăng upload xong. 5: Đăng báo **đã restart sau khi upload** (10/12, trước 09:17, bằng **`utils system restart`**, Đăng xác nhận 09:20). 09:01 Chrome/Edge tin cert ở `:8444`; 09:12 `:12005` được tin. Data Sources (09:13): mọi nguồn Connected, Live Data Streaming cuic01/cuic02:12008 xanh. **Báo cáo Live Data trên cuic02 đứng ở "Loading view…"** (Firefox và Chrome), đang khoanh vùng. 09:20: **cả báo cáo historical trên cuic02 cũng đứng "Loading view…"**; Đăng chưa từng chạy báo cáo trên cuic02 nên không biết lỗi có từ trước hay không. Lỗi ở tầng hiển thị báo cáo của cuic02, không riêng Live Data [SL] 09:23: **cuic01 (chưa restart, vẫn chạy cert cũ) cũng đứng "Loading view…"**, nên lỗi báo cáo **không do đợt đổi cert**, nhiều khả năng đã có từ trước. Nghi: CUIC 11.5.1.10000-86 chưa cài ES, không tương thích trình duyệt mới (Field Notice FN70219, CSCvj74116: báo cáo CUIC và gadget Live Data treo từ Chrome 67) [SL, kiểm `show version active`]. Theo dõi riêng ở R-052 | Mở: `show version active` trên CUIC; restart cuic01 để nạp cert mới (bước 5) |
| cuic01 | 2026-12-10 08:40–08:52 | 2: Request **78**, pending → resubmit → Issued; openssl kiểm file `.cer`: serial `…4E`, CN `cuic01.pccebasebs.com`, SAN `cuic01.pccebasebs.com` + `pccebasebs.com`, EKU server+client, AKI E4258F04…, CA:FALSE, RSA 2048, sha256, 2026-12-10 08:40 → **2031-12-10 08:50**, SHA-256 2FC8AEFA…68E1 | 2 đạt | Chờ 3–4 (upload); restart ngoài giờ cao điểm |

Phát hiện phụ (syslog Cisco Certificate Monitor 22:00 trên finesse02): cert **tomcat-ECDSA** (tự ký) của finesse02 đã hết hạn, kèm nhiều CA công cộng cũ trong tomcat-trust (Thawte, UTN, AddTrust…), `ECE_Webserver.pccebasebs.com`, `finesse01-EC`, `finesse02-EC` cũng đã hết hạn. Không chặn đợt này. Nếu trình duyệt nhận cert ECDSA ở 8443/8445 thì cần `set cert regen tomcat-ECDSA` qua CR riêng [SL, kiểm bằng trình duyệt].
