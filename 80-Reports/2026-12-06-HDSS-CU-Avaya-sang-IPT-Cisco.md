---
type: report
status: draft
updated: 2026-12-06
tags: [report, hdss, cucm, avaya, recording, migration]
---
# HDSS – Chuyển nhóm CU từ Avaya sang IPT Cisco (CUCM) — phân tích email

Khách hàng: [[HD-SAISON]] · Site: [[FSG01]] (CUCM HCM = SG03 trên SG02 Cluster01; Avaya G450 DC4-C5) · Agent: cc-echo + pm-planner

## Nguồn (Gmail, chỉ đọc)
1. Thread "Nội bộ - Triển khai HDSS CU chuyển đổi qua IPT Cisco" (30/11 → 06/12): anh Phúc, anh Phong, anh Khôi, Hoàng (Support), Quang.
2. Thread "Thông tin hạ tầng E1 tại FPT DC - HDSS" (30/11 → 03/12): anh Phúc ↔ HDSS (Kỳ, Huy).
3. Vault: [[HD-SAISON]], [[FSG01]], [[2026-11-25-vsphere-health-FSG-FHN]], risk-register R-026, open-questions #47.

## Bối cảnh
- "HĐ cũ" = hệ thống Avaya cũ của HDSS tại FPT Tân Thuận. Mục tiêu (anh Phúc): bỏ hẳn Avaya, thu hồi hạ tầng, vì BaseBS đang trả song song chi phí Avaya + C247.
- Bước 1: chuyển phòng CU (Avaya) sang IPT CUCM HCM, softphone Jabber, ghi âm Base Recording. AICC chuyển sau.
- Bước 2: 5 luồng E1 VNPT của HDSS trên Avaya G450 10.138.173.81 (DC4-C5 U26–U28, 3U) phải chuyển sang SIP trunk → mới thu hồi được Avaya.

## Hiện trạng CU trên Avaya (Support/Hoàng, 01/12)
- Outbound qua FPT, số chính 02873061529 (FPT random số hiển thị). Backup outbound: Digitel.
- Không có inbound (KH gọi lại số random → FPT ngắt).
- Ghi âm 5 năm: 1 năm online + 4 năm offline chuyển sang HDSS. Sup: nghe + export all; Agent: chỉ nghe của mình. Login theo username (không email).
- Danh sách user: Lộc (HDSS, đầu mối nghiệp vụ) đã confirm.

## Tiến độ (06/12)
| Hạng mục | Trạng thái | Owner |
|---|---|---|
| 86 device Jabber trên CUCM HCM | Xong | Khôi |
| Route gọi ra FPT cho CU | Xong phía BaseBS, chờ FPT sửa cấu hình | Khôi / FPT |
| Backup Digitel | Chưa thấy nhắc tới | Khôi |
| Tenant Base Recording (PRR406 phone, PRR407 siprec) trên portal.sg02basebs.com | Đã tạo, đang lỗi | Quang + dev/team Phong |
| Lỗi 1: `baserec-phone/general-settings/download-file` → 404 | Mở | |
| Lỗi 2: `baserec-siprec/recording-audio` → trang trắng | Mở | |
| Mode Gateway nhận số 80052 cho CU | Chờ Quang cấu hình tenant | Quang |
| Thêm 1 TB lưu trữ ghi âm | Yêu cầu team Phong/Đăng | Đăng |
| Test gọi ra với Lộc | Anh Phúc hẹn 07/12 | Phúc |
| Cutover CU | Dự kiến tuần 07–11/12 | Phúc |
| E1 → SIP (VNPT) | HDSS đang làm thủ tục pháp lý; hạn mềm 15/12, trễ thì HDSS thuê rack trực tiếp FPT | HDSS Huy / Phúc |

## Phân tích / rủi ro
1. **Retention mâu thuẫn.** Anh Phong (01/12): Base chỉ giữ 1 năm gần nhất, phần cũ chép định kỳ sang share HDSS. Anh Khôi (04/12, 06/12): tenant lưu 5 năm, sizing 5 năm. → Cần chốt: tenant để 1 năm + job export, hay 5 năm tại Base. Chưa ai được giao viết script/job export sang HDSS cho Base Recording.
2. **Sizing 1 TB chưa khớp số liệu.** 10 cuộc/ngày × 2 phút = 20 phút/ngày ≈ 7.300 phút/năm. G.711 mono (~0,48 MB/phút) ≈ 3,5 GB/năm, 5 năm ≈ 18 GB (stereo ≈ 35 GB). 1 TB dư khoảng 30–60 lần. Nếu ý là 10 cuộc/agent/ngày × 86 user thì ≈ 300 GB/năm, 5 năm ≈ 1,5 TB (stereo ≈ 3 TB) → 1 TB lại thiếu. Cần anh Khôi xác nhận cách tính + codec/kênh. SG02 datastore còn ~50% (21,6/43,1 TB, live 25/11) nên cấp 1 TB không vướng dung lượng.
3. **Ghi âm cũ trên Avaya chưa có phương án.** Khi thu hồi Avaya, phần ghi âm online (≤1 năm) trên Avaya đi đâu: export sang share HDSS hay import vào Base Recording? Chưa ai nêu.
4. **CUCM HCM đang chạy trên SG02 Cluster01 HA OFF / DRS OFF (R-026)**, cùng cluster với recording sg02. Thêm CU (86 user) vào cluster không có HA → tăng tác động nếu host lỗi. Anh Khôi cũng nhờ anh Phong đánh giá việc can thiệp CUCM đang golive — chưa thấy phản hồi.
5. **Phụ thuộc nhà mạng.** Cutover phụ thuộc FPT sửa outbound; số hiển thị random dựa trên 02873061529 phải giữ nguyên. Digitel backup chưa được cấu hình/test.
6. **Avaya chưa tắt được dù CU xong**: còn 5 E1 VNPT trên G450 .81. Mốc 15/12 phụ thuộc thủ tục VNPT phía HDSS; khi có SIP thì BaseBS phải làm đường truyền vào DC FPT + SIP trunk (việc của Team Infra/CC).
7. **Lỗi portal recording** (404 ở module phone, trang trắng ở module siprec) giống lỗi route/Nginx/frontend chưa deploy cho tenant mới hơn là lỗi lưu trữ — cần dev xem log Nginx/app.

## Việc của Đăng / Team Infra
- [ ] Chốt với anh Khôi + anh Phong: retention 1 năm hay 5 năm tại Base, và công thức sizing → mới tạo CR cấp dung lượng.
- [ ] CR cấp thêm dung lượng cho recording SG02 (chỉ khi đã chốt con số).
- [ ] Hỗ trợ Quang/dev kiểm tra lỗi portal.sg02basebs.com (Nginx/reverse proxy, log app) nếu được nhờ.
- [ ] Đánh giá tác động CUCM HCM / SG02 không HA trước cutover; đề xuất bật HA (R-026) trước hoặc ngay sau.
- [ ] Chuẩn bị phương án SIP trunk VNPT cho HDSS vào DC FPT (net-warden/cc-echo) và kế hoạch thu hồi G450 .81.
- [ ] Hỏi phương án ghi âm cũ trên Avaya.
