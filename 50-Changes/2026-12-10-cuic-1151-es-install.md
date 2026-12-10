---
type: change
status: draft
risk: TB
window: Ngoài giờ cao điểm, sau khi xong đợt đổi cert; mỗi node khoảng 30–60 phút (theo ReadMe)
systems: [cuic01.pccebasebs.com 10.138.139.20 (Publisher), cuic02.pccebasebs.com 10.138.139.40 (Subscriber)]
customer: Supervisor các khách dùng PCCE1 (báo cáo CUIC, gadget Live Data trên Finesse)
updated: 2026-12-10
tags: [change, pcce1, cuic, es, contact-center]
---
# CR-CUIC-ES: cài Engineering Special cho CUIC 11.5(1) (PCCE1)

Rủi ro [[risk-register]] R-052. Site [[FSG01]]. Liên quan [[2026-12-09-pcce1-reissue-certs]].

## Mục tiêu và lý do
Báo cáo CUIC (historical và Live Data) đứng ở "Loading view…" trên cả cuic01 và cuic02, cả Chrome lẫn Firefox hiện nay. Trước đây phải dùng Firefox bản cũ mới xem được (Đăng, 10/12).
- CUIC đang ở **11.5.1.10000-86**; `show version active`: **"No Installed Software Options Found"** (10/12 09:27), tức chưa cài ES nào.
- Cisco Field Notice **FN70219** (CSCvj74116): báo cáo CUIC và gadget Live Data treo từ Chrome 67. Hướng xử lý cho 11.5 là cài ES (FN nêu 11.5(1)ES11).
- CUIC 11.5(1): hết hỗ trợ (EoS) từ 2021-10-31.

**Kỳ vọng thực tế:** ES 11.5(1) sửa được lỗi với trình duyệt đời 2018–2021. Trình duyệt năm 2026 mới hơn nhiều, nên **không chắc ES sửa được hết**. Cách sửa bền vững là nâng cấp CUIC/PCCE (làm trong lộ trình thay PCCE1, R-027).

## Phạm vi ảnh hưởng
- Chỉ 2 node CUIC. Không đụng Finesse, CUCM, PG, Router.
- Trong lúc cài và reboot, báo cáo và Live Data trên node đó gián đoạn; node còn lại vẫn phục vụ (dù hiện báo cáo vốn đang không chạy trên trình duyệt mới).

## Pha 0: chuẩn bị (chỉ đọc / tải file)
1. Vào software.cisco.com > Unified Intelligence Center > **11.5(1)**, tải **bản ES mới nhất** (dạng `ciscocuic.11.5.1.<NN>.cop.sgn`), **file ReadMe** của bản đó và **COP rollback**. Sản phẩm đã EoS, nếu tài khoản CCO không tải được thì mở TAC case xin file.
2. Đọc ReadMe, ghi vào CR này:
   - Tên file và MD5. Kiểm MD5 trên máy tải về: `certutil -hashfile <file> MD5`.
   - Có liệt kê **CSCvj74116** (và các lỗi trình duyệt về sau như SameSite) trong Resolved Caveats không.
   - Điều kiện cài: build gốc phải đúng 11.5.1.10000-86; có cần COP tiên quyết không (ví dụ COP khóa ký 2021 `ciscocm.enable-sha512sum-2021-signing-key` nếu ES được ký sau 2021).
   - Thứ tự cài (thường Publisher trước), có phải reboot không, lưu ý riêng cho mô hình co-resident Live Data / IdS.
3. Chuẩn bị máy chủ **SFTP** mà CUIC (10.138.139.20/.40) tới được, đặt file COP vào đó.

## Điều kiện tiên quyết (không đạt thì DỪNG)
| # | Việc | Phải thấy |
|---|---|---|
| G1 | Đã đọc ReadMe, điền tên file, MD5, điều kiện, thứ tự vào CR | Đủ thông tin |
| G2 | MD5 file tải về khớp ReadMe | Khớp |
| G3 | Backup | **DRS backup** cụm CUIC thành công (lưu ý: ipsec cuic02 đã hết hạn từ 2021, DRS có thể lỗi). DRS lỗi thì dùng **snapshot VM** cả 2 node, xóa trong 48 giờ qua CR (kiểm dung lượng datastore local PCCE1 trước; datastore2 (1) đã 83% ngày 25/11) |
| G4 | Báo supervisor về cửa sổ làm | Đăng xác nhận |
| G5 | Cụm CUIC khỏe trước khi cài | `utils dbreplication runtimestate` trên cuic01: 2 node `(2) Setup Completed`; `utils service list` toàn STARTED |

## Các bước (cuic01 Publisher trước, rồi cuic02; theo ReadMe nếu khác)
| # | Lệnh | Verify | Rollback |
|---|---|---|---|
| 1 | CLI cuic01: `utils system upgrade initiate` → Remote Filesystem, SFTP, đường dẫn, IP SFTP, user (Đăng tự gõ mật khẩu) → chọn file `ciscocuic.11.5.1.<NN>.cop.sgn` → xác nhận MD5 → cài. (Hoặc OS Admin > Software Upgrades > Install/Upgrade) | Báo cài thành công | COP rollback theo ReadMe |
| 2 | Reboot nếu ReadMe yêu cầu: `utils system restart`. **Gộp được với bước restart còn treo của cuic01 trong CR đổi cert**, nên sau lần này cuic01 cũng nạp cert mới | Node lên, `utils service list` toàn STARTED | — |
| 3 | `show version active` | Có dòng ES vừa cài | — |
| 4 | Lặp lại 1–3 trên cuic02 | Như trên | Như trên |
| 5 | Xóa cache trình duyệt; mở báo cáo historical và Live Data trên Chrome/Edge mới, cả 2 node; mở gadget Live Data trên Finesse | Báo cáo hiện dữ liệu | — |
| 6 | `utils dbreplication runtimestate` trên cuic01; Data Sources toàn Connected | Như trước khi cài | — |

## Phê duyệt
- Chờ hoàn tất Pha 0 và G1–G5. Duyệt bằng "DUYỆT CR-CUIC-ES".

## Kết quả thực tế
(chưa thực hiện)
