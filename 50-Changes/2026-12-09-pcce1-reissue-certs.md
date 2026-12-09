---
type: change
status: draft
risk: TB
window: 11–17/12/2026, ngoài giờ cao điểm, từng node một; khoảng 30–45 phút mỗi node Finesse
systems: [finesse01.pccebasebs.com 10.138.139.16, finesse02.pccebasebs.com 10.138.139.36, các node khác lấy từ danh sách Pha 0]
customer: Toàn bộ khách dùng PCCE1 (VIKKI, VCCB, VRB, PhuLong, PLSL, YenGao, Novaland_Test_CRM)
updated: 2026-12-09
tags: [change, pcce1, finesse, certificate, contact-center]
---
# CR-PCCE1-CERT-REISSUE: cấp lại cert cho các node PCCE1 sau khi gia hạn CA

Chỉ làm sau khi [[2026-12-09-pcce1-rootca-renew]] đã xong và verify. Rủi ro [[risk-register]] R-047. Site [[FSG01]].

## Mục tiêu và lý do
Mọi cert do `pccebasebs-PCCE-AD-CA` cấp đều hết hạn 2026-12-20 21:36:41, vì bị cắt theo hạn CA cũ. Gia hạn CA không kéo dài các cert này, nên phải cấp lại từng cái.

## Danh sách cần cấp lại
Lấy từ Pha 0 (`07-issued-all.csv` và `show cert list own` trên từng node). Hiện mới xác minh được 2 dòng đầu.
| Node | Loại cert | Hạn hiện tại | Nguồn | Trạng thái |
|---|---|---|---|---|
| finesse02.pccebasebs.com | tomcat | 2026-12-20 21:36:41 | CLI 09/12 | Chờ |
| finesse01.pccebasebs.com | tomcat | 2026-12-20 21:36:41 | CLI 09/12 | Chờ |
| (CUCM, CUIC, AW/HDS IIS, CVP, cert DC…) | | | Pha 0 | Chưa biết |

## Phạm vi ảnh hưởng
- Mỗi node Finesse: restart Finesse Tomcat làm agent đang ở node đó bị đăng xuất, phải đăng nhập lại (hoặc tự chuyển sang node còn lại). Trong lúc làm, cụm chỉ còn 1 node.
- Máy agent: cert mới cùng tên CA. Máy đã tin CA cũ thì nên nạp thêm cert CA mới. Máy chưa tin CA (đang bấm bỏ qua cảnh báo) phải chấp nhận lại cảnh báo **ở cả 8445 và 7443** (cổng notification), nếu không desktop báo lỗi kết nối.
- Có thể gộp với [[2026-12-09-restart-finesse-tomcat-finesse02]]: cấp lại cert cho finesse02 đã bao gồm restart Finesse Tomcat. Nếu gộp, ghi rõ ở mục Phê duyệt và đóng CR restart cùng lúc.

## Điều kiện tiên quyết (không đạt thì DỪNG)
| # | Việc | Phải thấy |
|---|---|---|
| G1 | CR-PCCE1-CA-RENEW đã xong | `C:\Temp\pccebasebs-PCCE-AD-CA-renewed-b64.cer` có sẵn, NotAfter mới |
| G2 | Biết template đã dùng để cấp cert cũ | Cột CertificateTemplate trong `07` (ví dụ WebServer) |
| G3 | Đồng hồ node lệch < 10 phút so với PCCE-AD | AD CS lùi NotBefore 10 phút theo mặc định. finesse02 đang chậm khoảng 3–9 phút và cả cụm mất NTP (R-048), nên kiểm `show status` trên node so với giờ PCCE-AD ngay trước khi làm. Lệch ≥ 10 phút → upload có thể báo cert "not yet valid" |
| G4 | Node còn lại đang `IN_SERVICE` | `https://<node còn lại>:8445/finesse/api/SystemInfo` |
| G5 | Đã báo khách / team trực về thời điểm làm | Đăng xác nhận |
| G6 | Đã lưu bản cert hiện tại | Tải `tomcat.pem` hiện tại trong OS Admin > Certificate Management (để đối chiếu, không phải để rollback) |

## Các bước cho một node Finesse (làm finesse02 trước, rồi finesse01)
OS Admin: `https://<node>.pccebasebs.com:8443/cmplatform`.
| # | Việc | Verify | Rollback |
|---|---|---|---|
| 1 | Chuyển agent đang ở node này sang node còn lại | Không còn agent đăng nhập ở node này (hoặc đã báo) | — |
| 2 | OS Admin > Security > Certificate Management > **Generate CSR**: purpose `tomcat`, key 2048, hash SHA256, giữ SAN như cert cũ. Tải CSR về | Có file `.csr`. Sinh CSR chưa đổi cert đang chạy | Không cần |
| 3 | Trên PCCE-AD: `certreq -submit -attrib "CertificateTemplate:<template ở G2>" <node>-tomcat.csr <node>-tomcat.cer` (chọn CA `pccebasebs-PCCE-AD-CA` khi được hỏi) | `certutil -dump <node>-tomcat.cer`: NotAfter **sau 20/12/2026**, CN/SAN đúng FQDN, Issuer đúng CA | Thu hồi nếu cấp sai: `certutil -revoke <serial>` |
| 4 | Upload `pccebasebs-PCCE-AD-CA-renewed-b64.cer`, purpose **tomcat-trust** | `show cert list trust` thấy CA, NotAfter mới. Nếu bản cũ vẫn còn hoặc bị thay thế đều chấp nhận được, vì cùng key | Xóa bản vừa upload nếu cần |
| 5 | Upload `<node>-tomcat.cer`, purpose **tomcat** | "Success: Certificate Uploaded" | Sinh lại CSR và cấp lại; cert cũ vẫn chạy được tới 20/12 nếu chưa restart |
| 6 | CLI: `utils service restart Cisco Tomcat`, `utils service restart Cisco Finesse Notification Service`, `utils service restart Cisco Finesse Tomcat` | Mỗi lệnh báo STARTED; `utils service list` không có service nào STOPPED ngoài trước đó | Nếu service không lên sau 2 lần thử → `utils system restart` cho node đó (quy trình của Cisco cho PCCE dùng restart cả server) |
| 7 | `show cert own tomcat` | Hạn mới | — |
| 8 | Trình duyệt: `https://<node>:8445/finesse/api/SystemInfo` và mở `https://<node>:7443` | `IN_SERVICE`; cả hai cổng trình bày cert mới (xem chi tiết cert trên trình duyệt) | — |
| 9 | Đăng nhập thử 1 agent và 1 supervisor ở node này; nếu layout có gadget Live Data / CUIC thì mở thử | Call Control tải được; gadget Live Data lên (nếu có) | — |
| 10 | `utils dbreplication runtimestate` | Replication bình thường, so với số đo trước đó (queue 1432 ngày 09/12) | — |

## Các node khác
Bổ sung sau Pha 0. Nguyên tắc chung:
- **Cisco VOS (CUCM, CUIC):** như trên. Với CUCM, nạp tomcat-trust ở publisher sẽ nhân ra cả cụm; restart Cisco Tomcat từng node. Nếu CUIC cấp lại cert hoặc Live Data dùng cert CA này → nạp CA mới vào tomcat-trust của Finesse và CUIC theo hai chiều, rồi restart dịch vụ CUIC Reporting.
- **Windows (AW/HDS, CVP, IIS):** xin cert mới theo template cũ, đổi binding IIS (`netsh http show sslcert` để xem binding hiện tại), kiểm Java keystore nếu ứng dụng đọc cert từ đó (`keytool -list` trên cacerts; Đăng tự gõ mật khẩu keystore khi được hỏi).
- **Cert của DC** (nếu do CA này cấp): autoenrollment xin lại sau khi gia hạn CA (CR-PCCE1-CA-RENEW bước 12).

## Máy agent
- Máy đã tin CA cũ: nạp thêm cert CA mới (base64 ở G1) vào Trusted Root (GPO nếu trong domain, nạp tay nếu không).
- Máy chưa tin CA: nên lập việc riêng để phân phối CA, vì "Not secure" hiện tại buộc agent phải bỏ qua cảnh báo ở 2 cổng.

## Phê duyệt
- Mỗi node cần một lần duyệt: **"DUYỆT CR-PCCE1-CERT-REISSUE finesse02"**, rồi **"… finesse01"**, v.v.
- Gộp với CR restart finesse02: có / không.
- Thời điểm duyệt:

## Kết quả thực tế
(chưa thực hiện)
