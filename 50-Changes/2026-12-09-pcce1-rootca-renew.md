---
type: change
status: draft
risk: TB
window: Đề xuất 2026-12-10, giờ hành chính (CA dừng khoảng 1 phút, không ảnh hưởng agent)
systems: [PCCE-AD (AD DS + AD CS) pccebasebs.com, CA pccebasebs-PCCE-AD-CA]
customer: Toàn bộ khách dùng PCCE1 (VIKKI, VCCB, VRB, PhuLong, PLSL, YenGao, Novaland_Test_CRM)
updated: 2026-12-09
tags: [change, pcce1, pki, certificate, contact-center]
---
# CR-PCCE1-CA-RENEW: gia hạn Root CA `pccebasebs-PCCE-AD-CA` (PCCE1)

Rủi ro: [[risk-register]] R-047. Sự cố liên quan: [[2026-12-09-finesse02-PCCE1-gadget-failed-to-load]]. Site [[FSG01]], khách [[VIKKI-NCB]].
CR tiếp theo (cấp lại cert cho từng node): [[2026-12-09-pcce1-reissue-certs]].

## Phương án tổng thể

### Bối cảnh
- Đăng xác nhận (chat 2026-12-09 16:24): RootCA của bộ PCCE1 (`pccebasebs.com`) hết hạn ngày 20/12. Khớp với suy luận R-047: cert tomcat finesse01 và finesse02 cấp khác ngày (05/01/2022, 22/02/2022) nhưng cùng hết hạn **2026-12-20 21:36:41**, vì AD CS cắt hạn cert con theo hạn của CA.
- Hạn này lẻ giây, nên nhiều khả năng CA được dựng khoảng 2021-12-20 với thời hạn mặc định 5 năm [SL, xác minh ở Pha 0].
- 2026-12-20 là **Chủ nhật**. Hạn chót thực tế để xong việc: thứ Sáu 18/12.

### Hai điều cần hiểu trước khi làm
1. **Gia hạn CA không kéo dài cert đã cấp.** Mọi cert con đang có hạn ≤ 20/12, nên dù CA đã gia hạn, vẫn phải cấp lại cert cho từng node (CR thứ hai).
2. **Phải gia hạn CA trước rồi mới cấp lại cert.** Lúc này CA vẫn ký được, nhưng cert mới sẽ bị cắt hạn về 20/12, nên cấp lại bây giờ là vô ích.

### Chọn cách gia hạn: dùng lại cặp key (khuyến nghị)
| | Dùng lại key (`ReuseKeys`) — **khuyến nghị** | Sinh key mới |
|---|---|---|
| Cert con cũ | Vẫn kiểm được với cert CA mới (cùng key, cùng SKI), vô hại trong lúc chờ thay | Chỉ kiểm được với cert CA cũ, sẽ chết theo nó |
| CRL | Giữ một CRL, không đổi tên file | Thêm CRL mới, đổi hậu tố `(1)` |
| Trust store | Vẫn nên nạp cert CA mới, nhưng thứ tự ít bị ràng buộc | Bắt buộc nạp CA mới vào mọi nơi trước khi đổi cert |
| Khi nào chọn | Key không bị lộ, đủ mạnh (RSA ≥ 2048, ký SHA-256) | Key lộ, hoặc yếu (1024 bit / SHA-1) |

Microsoft mô tả cả hai cách trong tài liệu "Renew root CA certificate" (learn.microsoft.com). Kết quả Pha 0 sẽ quyết định: nếu key yếu thì đổi sang key mới và CR này phải viết lại.

### Lộ trình
| Pha | Ngày đề xuất | Việc | Gián đoạn |
|---|---|---|---|
| 0 | 09–10/12 | Khảo sát chỉ đọc: hạn và key của CA, danh sách cert CA đã cấp, node nào đang dùng, trust store nào chứa CA | Không |
| 1 | 10/12 | **CR này**: backup CA, gia hạn CA dùng lại key, publish, kiểm tra | CA dừng khoảng 1 phút |
| 2 | 11–17/12 | [[2026-12-09-pcce1-reissue-certs]]: cấp lại cert từng node (Finesse trước), từng node một, ngoài giờ cao điểm | Mỗi node: agent đăng nhập lại / chuyển node |
| 3 | 18/12 | Kiểm toàn bộ, theo dõi; còn 2 ngày dự phòng trước 20/12 | Không |

### Pha 0 — khảo sát (chỉ đọc, Đăng chạy, gửi lại kết quả)
1. **Trên PCCE-AD:** chạy `60-Runbooks/pcce1-ca/Survey-PCCE-CA.ps1` bằng PowerShell "Run as administrator". Gửi lại thư mục `C:\Temp\pcce-ca-survey-*` (không có private key, không có mật khẩu). Script trả lời được:
   - Hạn thật, thuật toán ký, độ dài key của CA (`01`).
   - Provider CSP hay KSP (`04`); có `CAPolicy.inf` không (`05`).
   - `ValidityPeriodUnits`, tức hạn tối đa của cert con (`03`).
   - **Danh sách mọi cert CA đã cấp** (`07`): nhìn cột CommonName để biết node nào cần cấp lại.
   - Số DC trong domain (`08`); cert của chính DC (LDAPS, Kerberos) có do CA này cấp không (`10`).
2. **Trên từng node Cisco VOS của PCCE1** (finesse01/02, và CUCM, CUIC nếu có trong danh sách `07`): `show cert list own`, `show cert list trust`, `show cert own tomcat`, `utils ntp status`.
3. **Trên các máy Windows của PCCE1** (AW/HDS, Router/Logger, PG, CVP), PowerShell:
   `Get-ChildItem Cert:\LocalMachine\My | ? Issuer -like '*PCCE-AD-CA*' | ft Subject,NotAfter,Thumbprint -auto`
4. **Hỏi Đăng:**
   - Máy agent và supervisor có tin CA này không (nạp tay hay GPO)? Ảnh 09/12 cho thấy Chrome báo "Not secure", tức ít nhất máy đó chưa tin.
   - CUCM hoặc ứng dụng nào khác xác thực LDAPS (636) tới PCCE-AD không?

### Quyết định cần Đăng chốt
- **D1.** Dùng lại key (khuyến nghị) hay sinh key mới. Chốt sau khi xem `01`.
- **D2.** Thời hạn CA mới: **10 năm** (khuyến nghị, tránh lặp lại việc này sau 5 năm) hay 5 năm. Muốn 10 năm phải đặt `CAPolicy.inf` trước khi gia hạn (bước 3).
- **D3.** Thời hạn cert con: giữ như hiện tại, xem `ValidityPeriodUnits` trong `03`.

## Phạm vi ảnh hưởng (CR này)
- Chỉ dịch vụ **Active Directory Certificate Services (CertSvc)** trên PCCE-AD. Không đụng AD DS, DNS, Finesse, CUCM, PG.
- Gián đoạn: CertSvc tự dừng và bật lại khi gia hạn, khoảng 1 phút. Trong lúc đó không cấp được cert mới. Agent và cuộc gọi không bị ảnh hưởng.
- Cert con đang chạy không đổi gì sau CR này.
- Không có rollback thực sự: cert CA cũ vẫn hết hạn 20/12. Nếu lỗi thì sửa tiếp hoặc khôi phục CA từ backup.

## Điều kiện tiên quyết (không đạt thì DỪNG)
| # | Việc | Phải thấy |
|---|---|---|
| G1 | Đã có kết quả Pha 0, mục `01` | RSA ≥ 2048, ký SHA-256. Nếu không đạt → dừng, viết lại CR theo hướng sinh key mới |
| G2 | Đăng chốt D1, D2 | Ghi vào mục Phê duyệt |
| G3 | Backup CA (bước 1–2) xong, có bản sao ngoài máy PCCE-AD | File backup + file `.reg` ở nơi an toàn; **mật khẩu backup để trong password manager, không ghi vào vault** |
| G4 | Giờ PCCE-AD đúng (mục `11`) | Lệch < 1 phút so với nguồn giờ tin cậy |
| G5 | Không dùng snapshot VM làm phương án lùi | PCCE-AD là DC; revert snapshot DC có thể gây USN rollback nếu domain có hơn 1 DC (`08`). Datastore local PCCE1 `datastore2 (1)` đã 83% |

## Các bước thực hiện (trên PCCE-AD, PowerShell hoặc CMD "Run as administrator")
| # | Lệnh | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 1 | `mkdir C:\CABackup\20261210` rồi `certutil -backup C:\CABackup\20261210` (Đăng tự nhập mật khẩu bảo vệ key khi được hỏi) | Thư mục có `pccebasebs-PCCE-AD-CA.p12` và `Database\` | Không cần |
| 2 | `reg export HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration C:\CABackup\20261210\CertSvc-config.reg` ; `certutil -catemplates > C:\CABackup\20261210\templates.txt` ; chép `C:\CABackup\20261210` ra ngoài máy | File có ở bản sao ngoài máy | Không cần |
| 3 | *(chỉ khi D2 = 10 năm)* tạo hoặc sửa `C:\Windows\CAPolicy.inf`, thêm: `[Version]` / `Signature="$Windows NT$"` / `[certsrv_server]` / `RenewalValidityPeriod=Years` / `RenewalValidityPeriodUnits=10`. Nếu file đã có thì chỉ thêm 2 dòng `Renewal*` vào mục `[certsrv_server]` | `type C:\Windows\CAPolicy.inf` đúng nội dung | Chép lại bản gốc `05-CAPolicy.inf` từ Pha 0, hoặc xóa file nếu trước đó không có |
| 4 | `certutil -renewCert ReuseKeys` | Lệnh báo thành công; `sc query certsvc` = RUNNING | Nếu lỗi với KSP → dừng, đọc KB "CA certificate renewal fails with existing key pair when using KSP" (learn.microsoft.com), không thử cách khác. Nếu CA hỏng → `certutil -restore` từ bước 1 và import `.reg` bước 2 |
| 5 | `certutil -ca.cert C:\Temp\pcce-ca-new.cer` ; `certutil -dump C:\Temp\pcce-ca-new.cer` | NotAfter mới (≈ 2036 nếu 10 năm, ≈ 2031 nếu 5 năm); **Subject Key Identifier giống hệt `01`**; có extension "Previous CA Certificate Hash" | — |
| 6 | `certutil -getreg ca\CACertHash` | 2 hash: cert cũ (index 0) và cert mới (index 1) | — |
| 7 | `certutil -crl` | Có CRL mới trong `C:\Windows\System32\CertSrv\CertEnroll`, **cùng tên file với CRL cũ** (dùng lại key nên không thêm hậu tố) | — |
| 8 | Kiểm publish lên AD: `certutil -viewstore "ldap:///CN=Certification Authorities,CN=Public Key Services,CN=Services,CN=Configuration,DC=pccebasebs,DC=com?cACertificate"` | Thấy 2 cert cùng tên CA, NotAfter cũ và mới. Nếu thiếu → `certutil -dspublish -f C:\Temp\pcce-ca-new.cer RootCA` và `certutil -dspublish -f C:\Temp\pcce-ca-new.cer NTAuthCA` | Không cần (publish thêm, không xóa gì) |
| 9 | Nếu CDP / AIA có đường HTTP (xem `03`): chép CRL và `.crt` mới trong `CertEnroll` ra vị trí web tương ứng | Mở URL HTTP từ máy khác, tải được | — |
| 10 | Xuất bản base64 để nạp vào Cisco: `certutil -encode C:\Temp\pcce-ca-new.cer C:\Temp\pccebasebs-PCCE-AD-CA-renewed-b64.cer` | File bắt đầu bằng `-----BEGIN CERTIFICATE-----` | — |
| 11 | Trên một máy trong domain: `certutil -pulse` rồi mở `certlm.msc` > Trusted Root | Thấy cert CA mới (sau khi Group Policy làm mới) | — |
| 12 | Kiểm cert của chính DC (`10`): nếu cert Domain Controller / Kerberos do CA này cấp và hết hạn 20/12 → `certutil -pulse` để autoenrollment xin lại, xem lại `Cert:\LocalMachine\My` | Có cert DC mới, hạn sau 20/12. Nếu không tự xin → đưa vào [[2026-12-09-pcce1-reissue-certs]] | — |

## Phê duyệt
- Người duyệt: Đăng. Cần gõ **"DUYỆT CR-PCCE1-CA-RENEW"** sau khi qua G1–G5.
- D1: … D2: … D3: …
- Thời điểm duyệt:

## Kết quả thực tế
(chưa thực hiện)
