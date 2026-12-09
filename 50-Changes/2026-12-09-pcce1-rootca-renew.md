---
type: change
status: done
risk: TB
window: Đề xuất 2026-12-10, giờ hành chính (CA dừng khoảng 1 phút, không ảnh hưởng agent và cuộc gọi)
systems: [PCCE-AD.pccebasebs.com (DC duy nhất + AD CS Stand-alone Root CA), CA pccebasebs-PCCE-AD-CA]
customer: Toàn bộ khách dùng PCCE1 (VIKKI, VCCB, VRB, PhuLong, PLSL, YenGao, Novaland_Test_CRM)
updated: 2026-12-09
tags: [change, pcce1, pki, certificate, contact-center]
---
# CR-PCCE1-CA-RENEW: gia hạn Root CA `pccebasebs-PCCE-AD-CA` (PCCE1)

Rủi ro: [[risk-register]] R-047. Sự cố liên quan: [[2026-12-09-finesse02-PCCE1-gadget-failed-to-load]]. Site [[FSG01]], khách [[VIKKI-NCB]].
CR tiếp theo (cấp lại cert cho từng node): [[2026-12-09-pcce1-reissue-certs]].
Khảo sát gốc: `90-Raw/pcce1-ca/pcce-ca-survey-20261209-1641.zip` (script `60-Runbooks/pcce1-ca/Survey-PCCE-CA.ps1`).

## Phương án tổng thể

### Hai điều quyết định thứ tự làm
1. **Gia hạn CA không kéo dài cert đã cấp.** Mọi cert con còn hiệu lực đều hết hạn 20/12 (bị cắt theo hạn CA), nên vẫn phải cấp lại từng cert ([[2026-12-09-pcce1-reissue-certs]]).
2. **Gia hạn CA trước, cấp lại cert sau.** Cert cấp bây giờ cũng sẽ bị cắt hạn về 20/12.
- 2026-12-20 là **Chủ nhật**. Hạn chót thực tế: thứ Sáu 18/12.

### Kết quả Pha 0 (khảo sát PCCE-AD, 2026-12-09 16:41)
| Mục | Giá trị | Nguồn |
|---|---|---|
| Loại CA | **Stand-alone Root CA** (không phải Enterprise CA), `UseDS=1` (có ghi lên AD) | `02`, `03` |
| Máy | PCCE-AD.pccebasebs.com, **Windows Server 2012 R2** (hết hỗ trợ 10/2023), boot lần cuối 2026-11-11 23:56 | `09` |
| DC | **Duy nhất 1 DC** (PCCE-AD, PDC) | `08` |
| Cert CA | 2 bản: `[0]` 2B8A1FEA… hết hạn 2021-12-20 10:46; `[1]` **D3BAFC48917ED3FC7AC50E3B534D2146F5624006**, 2016-12-20 → **2026-12-20 21:36:41** | `02`, `10` |
| Lần gia hạn trước | Năm 2021 đã gia hạn **dùng lại key**: chỉ có CRL cho index 0, cert[1] báo "No CRL for this Cert" | `02` |
| Provider / hash | Microsoft Software **Key Storage Provider**, RSA, **SHA256** | `04` |
| Độ dài key | **RSA 4096, chữ ký sha256RSA** (đã xác minh) | Ảnh PowerShell Đăng gửi 09/12 17:00 |
| Hạn cert con | `ValidityPeriodUnits = 5` năm | `03` |
| CAPolicy.inf | Không có | `05` |
| CDP / AIA trong cert | Chỉ LDAP (HTTP, file không được đưa vào cert) | `03` |
| CRL | 1 tuần, lần publish tiếp: 2026-12-14 22:44 | `03` |
| Cert cho chính DC | Không có (store `My` chỉ có 2 cert CA) → DC **không có cert để chạy LDAPS** | `10` |
| Giờ | PDC chạy **đồng hồ nội bộ** (`Free-running System Clock`, `LOCL`), không đồng bộ nguồn ngoài. Thư mục khảo sát tạo lúc 16:41, tin nhắn của Đăng lúc 16:42, nên lệch nhiều nhất khoảng 1–2 phút [SL] | `11` |
| Disk C: | Trống 41 GB | `12` |
| Cert đã cấp còn hiệu lực | 25 cert, tất cả hết hạn 2026-12-20 21:36: finesse01, finesse02, cuic01, cucmpub, cucmsub1, cucmsub2, 10.138.139.81, labyengaocrm. Chi tiết ở CR thứ hai | `07` |

### Chọn cách gia hạn: dùng lại key (khuyến nghị)
| | Dùng lại key (`ReuseKeys`) — **khuyến nghị** | Sinh key mới |
|---|---|---|
| Cert con cũ | Vẫn kiểm được với cert CA mới (cùng key, cùng SKI) | Chỉ kiểm được với cert CA cũ |
| CRL | Giữ một CRL, không đổi tên file | Thêm CRL mới |
| Máy agent đã nạp CA | Nhiều khả năng vẫn chạy với cert CA cũ (xem phép thử bên dưới) | Bắt buộc nạp CA mới vào mọi máy agent **trước** khi đổi cert |
| Đã làm trước đây | Có, năm 2021 | — |

KSP, SHA256, RSA 4096: đủ mạnh để dùng lại key thêm 10 năm.

### Phép thử máy agent (đề xuất, chỉ đọc)
Máy agent đã nạp CA (Đăng xác nhận 09/12). Trên 1 máy agent: `certmgr.msc` (hoặc `certlm.msc`) > Trusted Root Certification Authorities > `pccebasebs-PCCE-AD-CA`, ghi lại **thumbprint và ngày hết hạn** của từng bản đang có.
- Nếu máy chỉ có bản **2B8A…** (hết hạn 2021) mà Finesse vẫn mở không cảnh báo, thì trình duyệt đã chấp nhận CA cũ cùng key từ 2021 tới nay. Khả năng cao sau lần gia hạn này cũng vậy, nên việc phân phối CA mới không gấp.
- Nếu máy có bản **D3BA…** (hết hạn 2026), chưa có bằng chứng như trên. Nên phân phối cert CA mới trước 20/12.
Phân phối CA cho máy agent là việc của IT phía khách hàng hoặc người quản trị máy agent. Cần biết sớm ai làm.

### Kết quả phép thử máy agent (ảnh Đăng gửi 09/12 17:11)
- Trusted Root của máy agent **không chứa cert CA**, mà chứa **một cert leaf** do `pccebasebs-PCCE-AD-CA` cấp: Basic Constraints = End Entity, Intended Purposes = Server Authentication, SAN có `pccebasebs.com`, hết hạn 20/12/2026, thumbprint `408f101b940c5308ccc27ab2e3bb869b6e7d7056`, AKI KeyID `e4258f04b473aab68e4…`.
- Phần nhìn thấy của danh sách không có dòng `pccebasebs-PCCE-AD-CA`. Chưa cuộn tới chữ P nên chưa loại trừ hẳn [cần kiểm].
- Theo thứ tự sắp xếp, tên cert nằm giữa "DigiCert…" và "GlobalSign", nên nhiều khả năng là `finesse0X.pccebasebs.com` [SL]. Nếu chỉ một node Finesse được "ghim" như vậy, điều này giải thích vì sao ảnh ngày 09/12 báo "Not secure" ở finesse02 [SL].
- **Hệ quả:** khi Finesse đổi sang cert mới, cert leaf đang ghim không còn khớp. Máy agent chỉ tin được cert mới nếu có **cert CA** trong Trusted Root. Vì vậy phải nạp cert CA 2036 (`pccebasebs-PCCE-AD-CA-2036-b64.cer`) vào máy agent **trước khi** đổi cert Finesse. Đây là điều kiện G6 của [[2026-12-09-pcce1-reissue-certs]].

### Lộ trình
| Pha | Ngày | Việc | Gián đoạn |
|---|---|---|---|
| 0 | 09/12 | Khảo sát. **Xong** | Không |
| 1 | 10/12 | **CR này** | CA dừng khoảng 1 phút |
| 2 | 11–17/12 | [[2026-12-09-pcce1-reissue-certs]]: 8 node, từng node một | Mỗi node khác nhau, xem CR đó |
| 3 | 18/12 | Kiểm toàn bộ; còn 2 ngày dự phòng | Không |

### Quyết định cần Đăng chốt
- **D1.** Dùng lại key (khuyến nghị).
- **D2.** Thời hạn CA mới **10 năm** (khuyến nghị; cert hiện tại cũng 10 năm). Cert con mặc định 5 năm, nên CA 10 năm cho phép cấp cert 5 năm đủ tới khoảng 2031.
- **D3.** Giữ hạn cert con 5 năm (`ValidityPeriodUnits=5`, khuyến nghị giữ).

## Phạm vi ảnh hưởng (CR này)
- Chỉ dịch vụ **Active Directory Certificate Services (CertSvc)** trên PCCE-AD. Không đụng AD DS, DNS, Finesse, CUCM, PG.
- CertSvc tự dừng và bật lại khi gia hạn, khoảng 1 phút. Agent và cuộc gọi không bị ảnh hưởng.
- Cert con đang chạy không thay đổi sau CR này.
- Không có rollback thực sự, vì cert CA cũ vẫn hết hạn 20/12. Nếu lỗi: sửa tiếp, hoặc khôi phục CA từ backup.

## Điều kiện tiên quyết (không đạt thì DỪNG)
| # | Việc | Phải thấy | Trạng thái |
|---|---|---|---|
| G1 | Độ dài key CA. PowerShell trên PCCE-AD: `$c = Get-Item Cert:\LocalMachine\My\D3BAFC48917ED3FC7AC50E3B534D2146F5624006; $c.PublicKey.Key.KeySize; $c.SignatureAlgorithm.FriendlyName` | ≥ 2048 và `sha256RSA`. Không đạt → dừng, viết lại theo hướng sinh key mới | **Đạt**: 4096, sha256RSA (09/12 17:00) |
| G2 | Đăng chốt D1–D3 | Ghi vào mục Phê duyệt | **Đạt** (09/12 17:02) |
| G3 | Backup CA (bước 1–2) xong, có bản sao ngoài PCCE-AD | Mật khẩu backup để trong password manager, **không ghi vào vault** | Chờ |
| G4 | Giờ PCCE-AD đúng | Lệch < 1 phút so với giờ chuẩn (điện thoại). PDC đang chạy đồng hồ nội bộ, xem R-048 | **Đạt**: Đăng so với điện thoại, khớp (09/12 17:05) |
| G5 | Không dùng snapshot VM làm phương án lùi | Dùng backup CA. Lý do: datastore local PCCE1 `datastore2 (1)` đã 83%, snapshot DC trên ESXi 5.5 không cần cho thay đổi này | Đạt |
| G6 | Tài khoản thực hiện thuộc Enterprise Admins (để ghi cert CA lên AD) | `whoami /groups` có `PCCEBASEBS\Enterprise Admins` | **Đạt**: Administrator thuộc Enterprise Admins, Domain Admins, Schema Admins (ảnh 09/12 17:02) |

## Các bước thực hiện (trên PCCE-AD, PowerShell "Run as administrator")
| # | Lệnh | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 1 | `mkdir C:\CABackup\20261210` ; `certutil -backup C:\CABackup\20261210` (Đăng tự nhập mật khẩu bảo vệ key) | Có `pccebasebs-PCCE-AD-CA.p12` và thư mục `Database` | Không cần |
| 2 | `reg export HKLM\SYSTEM\CurrentControlSet\Services\CertSvc\Configuration C:\CABackup\20261210\CertSvc-config.reg` ; chép `C:\CABackup\20261210` ra ngoài máy | Có bản sao ngoài máy | Không cần |
| 3 | Tạo `C:\Windows\CAPolicy.inf` (hiện chưa có), nội dung 5 dòng: `[Version]` / `Signature="$Windows NT$"` / `[certsrv_server]` / `RenewalValidityPeriod=Years` / `RenewalValidityPeriodUnits=10` | `type C:\Windows\CAPolicy.inf` đúng 5 dòng | Xóa file (trước đó không có) |
| 4 | `certutil -renewCert ReuseKeys` | Báo thành công; `sc query certsvc` = RUNNING | Lỗi → dừng, không thử cách khác. Đọc bài Microsoft "CA certificate renewal fails with existing key pair when using KSP" (vì CA dùng KSP). CA hỏng → `certutil -restore` từ bước 1 và import `.reg` từ bước 2 |
| 5 | `certutil -cainfo` | `CA cert count: 3`; cert[2] = Valid | — |
| 6 | `certutil -ca.cert C:\Temp\pcce-ca-2036.cer` ; `certutil -dump C:\Temp\pcce-ca-2036.cer` | NotAfter ≈ 2036-12; **Subject Key Identifier giống cert D3BA…**; `CA Version` = **V2.0** (cert index 2, key index 0: đúng kiểu dùng lại key, như V1.0 của lần 2021) | — |
| 7 | `certutil -crl` | CRL mới trong `C:\Windows\System32\CertSrv\CertEnroll`, **cùng tên file với CRL cũ** | — |
| 8 | `certutil -dspublish -f C:\Temp\pcce-ca-2036.cer RootCA` | `certutil -viewstore "ldap:///CN=Certification Authorities,CN=Public Key Services,CN=Services,CN=Configuration,DC=pccebasebs,DC=com?cACertificate"` thấy bản mới | Không cần (chỉ thêm, không xóa) |
| 9 | `certutil -encode C:\Temp\pcce-ca-2036.cer C:\Temp\pccebasebs-PCCE-AD-CA-2036-b64.cer` | File bắt đầu bằng `-----BEGIN CERTIFICATE-----`. Đây là file nạp vào Cisco tomcat-trust và gửi cho máy agent | — |
| 10 | Kiểm ký thử: `certutil -verify -urlfetch C:\Temp\pcce-ca-2036.cer` | Không lỗi chữ ký; CRL đọc được qua LDAP | — |

## Phê duyệt
- Người duyệt: Đăng. Gõ **"DUYỆT CR-PCCE1-CA-RENEW"** sau khi G1–G6 đạt.
- D1: dùng lại key (Đăng chọn 09/12 16:57). D2: CA mới 10 năm (Đăng chốt 09/12 17:02). D3: giữ cert con 5 năm, không đổi cấu hình
- Thời điểm duyệt: 2026-12-09 17:05, Đăng gõ "DUYỆT" ngay sau yêu cầu duyệt CR-PCCE1-CA-RENEW. Chỉ áp dụng cho CR này, không cho CR restart finesse02 hay CR cấp lại cert.

## Kết quả thực tế
| Bước | Thời gian | Kết quả | Đạt |
|---|---|---|---|
| 1 | 2026-12-09 17:06 | `certutil -backup` completed successfully. Có `pccebasebs-PCCE-AD-CA.p12` (8.485 B), `DataBase\pccebasebs-PCCE-AD-CA.edb`, `edb0000A.log`, `certbkxp.dat`. Lần chạy đầu bị hủy giữa chừng do nhập mật khẩu không khớp, lần hai thành công | Đạt |
| 2 | 2026-12-09 17:08 | Thư mục backup không có `CertSvc-config.reg`, tức chưa chạy `reg export`. Bản nén backup (gồm file key `.p12`) đã được tải lên chat; key có mật khẩu bảo vệ, không lưu vào vault | Chưa đạt lúc 17:08 |
| 2 | 2026-12-09 17:09 | `reg export` completed; thư mục có `DataBase`, `CertSvc-config.reg` (68.184 B), `pccebasebs-PCCE-AD-CA.p12` (8.485 B). Chưa xác nhận nơi chép bản sao ngoài máy (G3) | Đạt (còn G3) |
| G3 | 2026-12-09 17:11 | Đăng xác nhận đã chép `C:\CABackup\20261210` (đủ `DataBase`, `CertSvc-config`, `.p12`) về máy local của Đăng | Đạt |
| 3 | 2026-12-09 17:09 | `C:\Windows\CAPolicy.inf` tạo xong, `Get-Content` đúng: `[Version]`, `Signature="$Windows NT$"`, `[certsrv_server]`, `RenewalValidityPeriod=Years`, `RenewalValidityPeriodUnits=10` (dòng trống bị mất khi dán vào console, không ảnh hưởng) | Đạt |
| 4 | 2026-12-09 17:14 | `certutil -renewCert ReuseKeys` completed successfully, kèm thông báo "The CertSvc service may need to be restarted". `certsvc` RUNNING nhưng `-cainfo` vẫn báo `CA cert count: 2`: dịch vụ chưa nạp cert mới. Cần restart CertSvc (nằm trong phạm vi CR: CertSvc dừng khoảng 1 phút) | Chưa đạt, chờ restart |
| 4–5 | 2026-12-09 17:15 | `Restart-Service certsvc` OK, RUNNING. `-cainfo`: `CA cert count: 3`; cert[2] Valid, version **V2.0**, verify status 0; CRL[0] Valid, CRL[1] và CRL[2] "No CRL for this Cert" (đúng kiểu dùng lại key) | **Đạt** |
| 6–7 | 2026-12-09 17:16 | Cert CA mới: thumbprint **2CF9841198D00B8EBA6F3F82CEE79FD3F18F2CB2**, NotBefore 2016-12-20 10:36:03 (Windows giữ nguyên NotBefore gốc khi gia hạn root dùng lại key, giống bản D3BA…), **NotAfter 2036-12-09 17:14:22**. SKI cũ = SKI mới = `E4258F04B473AAB68E4C3232565F9896447D4B48`. CA Version V2.0. RSA 4096 / sha256RSA. Đã xuất `C:\Temp\pcce-ca-2036.cer`. `certutil -crl` OK: `pccebasebs-PCCE-AD-CA.crl` 17:16:44 (cùng tên cũ); có thêm `PCCE-AD.pccebasebs.com_pccebasebs-PCCE-AD-CA(2).crt` | **Đạt** |
| 8 | 2026-12-09 17:17 | `-dspublish RootCA`: "Certificate added to DS store" (Certification Authorities), AIA "already in DS store". `-store` LDAP thấy 2 cert: D3BA… (NotAfter 2026-12-20 21:36) và **2CF9… (NotAfter 2036-12-09 17:14)**. Dòng "ERROR: missing key association property" là thông tin bình thường với store LDAP (không có private key đi kèm), không phải lỗi | **Đạt** |
| 9 | 2026-12-09 17:17 | `C:\Temp\pccebasebs-PCCE-AD-CA-2036-b64.cer` tạo xong, dòng đầu `-----BEGIN CERTIFICATE-----` | **Đạt** |
| 10 | 2026-12-09 17:17 | `certutil -verify -urlfetch`: "Cert is a CA certificate", "Leaf certificate revocation check passed", completed successfully, không có dòng ERROR | **Đạt** |

**Đóng CR: 2026-12-09 17:17, đạt.** CA `pccebasebs-PCCE-AD-CA` có cert mới 2CF9841198D00B8EBA6F3F82CEE79FD3F18F2CB2, hạn 2036-12-09, cùng key và SKI với cert cũ.

### Việc còn mở
- Cấp lại cert cho 8 node trước 18/12: [[2026-12-09-pcce1-reissue-certs]]. Cert con cũ vẫn hết hạn 2026-12-20 21:36.
- Phân phối cert CA 2036 tới máy agent (G6 của CR cấp lại cert), trước khi đổi cert Finesse.
- Chuyển backup `C:\CABackup\20261210` từ máy local của Đăng sang nơi lưu có kiểm soát; mật khẩu file `.p12` để trong password manager. File zip backup đã từng được tải lên chat.
- Giữ `C:\Windows\CAPolicy.inf` (lần gia hạn sau sẽ dùng lại).
