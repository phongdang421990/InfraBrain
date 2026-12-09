---
type: change
status: draft
risk: TB
window: 11–17/12/2026, ngoài giờ cao điểm, từng node một
systems: [finesse01 10.138.139.16, finesse02 10.138.139.36, cuic01, cucmpub, cucmsub1, cucmsub2, 10.138.139.81 (chưa rõ máy), labyengaocrm (lab)]
customer: Toàn bộ khách dùng PCCE1 (VIKKI, VCCB, VRB, PhuLong, PLSL, YenGao, Novaland_Test_CRM)
updated: 2026-12-09
tags: [change, pcce1, finesse, cucm, cuic, certificate, contact-center]
---
# CR-PCCE1-CERT-REISSUE: cấp lại cert cho các node PCCE1 sau khi gia hạn CA

Chỉ làm sau khi [[2026-12-09-pcce1-rootca-renew]] xong và verify. Rủi ro [[risk-register]] R-047. Site [[FSG01]].

## Mục tiêu và lý do
Mọi cert còn hiệu lực do `pccebasebs-PCCE-AD-CA` cấp đều hết hạn 2026-12-20 21:36. Gia hạn CA không kéo dài các cert này.

## Danh sách cần cấp lại
Nguồn: `07-issued-all.csv` (khảo sát 09/12 16:41). CA cấp tổng cộng 25 cert còn hiệu lực; một node có nhiều cert là do cấp lại nhiều lần hoặc nhiều mục đích. Cert nào **đang được dùng** phải xem bằng `show cert list own` trên từng node.
| # | Node | Request ID (ngày cấp) | Cần kiểm trước | Thứ tự đề xuất |
|---|---|---|---|---|
| 1 | finesse02.pccebasebs.com | 48–56 (11–22/02/2022) | Đang dùng cert cấp 22/02/2022 (CLI 09/12) | 1 (gộp được với CR restart finesse02) |
| 2 | finesse01.pccebasebs.com | 46 (21/12/2021), 47 (05/01/2022) | Đang dùng cert cấp 05/01/2022 (CLI 09/12) | 2 |
| 3 | cuic01.pccebasebs.com | 57 (01/03/2022) | `show cert list own`: tomcat? Live Data có dùng không | 3 |
| 4 | cucmsub2.pccebasebs.com | 70 (06/10/2025) | `show cert list own`: tomcat hay CallManager | 4 |
| 5 | cucmsub1.pccebasebs.com | 69 (06/10/2025) | như trên | 5 |
| 6 | cucmpub.pccebasebs.com | 67, 68 (06/10/2025) | Có 2 cert: nếu một cái là **CallManager** thì xử lý riêng (xem mục CUCM) | 6 |
| 7 | 10.138.139.81 | 62–66 (28/04/2022), CN là địa chỉ IP | **Chưa biết là máy gì**. Vault chưa có IP này | Sau khi xác định |
| 8 | labyengaocrm.pccebasebs.com | 61 (16/03/2022) | Lab CRM YenGao còn dùng không | Cuối, hoặc bỏ nếu không dùng |

Không còn cert hiệu lực từ CA này nên **ngoài phạm vi**: cuic02 (chỉ có cert 2017, hết hạn 2021), msncb, msyengao, crmyengao, vccbaqm, outbound, msvgs, ece_webserver, VHUWEBCHAT, ice-holcim1, expe/expc. Các máy này đã dùng cert khác, đang chạy cert hết hạn, hoặc đã bỏ (xem [[open-questions]]).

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
| G6 | **Máy agent đã có cert CA `pccebasebs-PCCE-AD-CA` (bản 2036) trong Trusted Root** (chỉ chặn với Finesse và CUIC) | Kiểm 1–2 máy agent mỗi khách: `certmgr.msc` thấy `pccebasebs-PCCE-AD-CA` hạn 2036. Hiện máy agent chỉ ghim một cert leaf (thumbprint 408f101b…, ảnh 09/12 17:11), nên đổi cert khi chưa nạp CA thì agent sẽ bị cảnh báo chứng chỉ |
| G5 | Đã lưu cert đang dùng | Tải `.pem` hiện tại trong OS Admin > Certificate Management (để đối chiếu) |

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

## CUIC (cuic01)
Như Finesse bước 2–5 (purpose `tomcat`). Sau đó restart `Cisco Tomcat` và `Cisco Unified Intelligence Center Reporting Service`. Nếu Finesse dùng gadget Live Data / CUIC: kiểm gadget trên desktop agent sau khi xong. Bổ sung lệnh chi tiết sau khi có `show cert list own` của cuic01.

## CUCM (cucmsub2 → cucmsub1 → cucmpub)
- Trước hết đọc `show cert list own` trên cả 3 node để biết cert 67–70 là **tomcat** hay **CallManager**.
- **tomcat:** upload CA mới làm `tomcat-trust` ở publisher (CUCM tự nhân ra cả cụm), Generate CSR + upload `tomcat` từng node, `utils service restart Cisco Tomcat` từng node. Verify: `show cert own tomcat`; mở `https://<node>:8443/ccmadmin`.
- **CallManager** (nếu có): upload CA làm `CallManager-trust`, upload cert `CallManager`, restart `Cisco CallManager` và `Cisco TFTP` trên node đó. Điện thoại sẽ tải lại ITL. Rủi ro **Cao**: cần viết bước chi tiết và duyệt riêng.
- Hỏi trước: agent PCCE1 có dùng Jabber không. Nếu có, Jabber kiểm cert tomcat của CUCM.

## 10.138.139.81 và labyengaocrm
Xác định máy và dịch vụ trước (IIS? ứng dụng Java?), rồi bổ sung bước vào CR này. Windows / IIS: xin cert theo mục "Cách cấp cert" (CSR tạo trên máy đó), nhập vào `LocalMachine\My`, đổi binding (`netsh http show sslcert` để xem binding hiện tại). Nếu ứng dụng dùng Java keystore: `keytool -list`, Đăng tự gõ mật khẩu keystore.

## Phê duyệt
- Mỗi node một lần duyệt: **"DUYỆT CR-PCCE1-CERT-REISSUE finesse02"**, rồi **"… finesse01"**, v.v.
- Gộp với [[2026-12-09-restart-finesse-tomcat-finesse02]]: có / không.
- Thời điểm duyệt:

## Kết quả thực tế
| Node | Ngày làm | Cert mới (serial, NotAfter) | Verify | Ghi chú |
|---|---|---|---|---|
