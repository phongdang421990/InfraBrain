---
type: incident
status: open
updated: 2026-12-09
tags: [incident, pcce1, finesse, contact-center]
---
# Finesse02 PCCE1 (FDC HCM): gadget "Failed to load"

Site [[FSG01]], khách [[VIKKI-NCB]]. Mức ảnh hưởng: **chưa xác định** (mới có ảnh của 1 agent).

## Đã thấy (ảnh Đăng gửi 2026-12-09 08:13)
- `finesse02.pccebasebs.com`, Finesse **11.5(1)**, trình duyệt Chrome, chứng chỉ không được tin cậy ("Not secure").
- Agent nhóm "DAB" đã đăng nhập, máy lẻ 74182, Not Ready 05:43.
- Dải phía trên các tab (vị trí của gadget Call Control): **"Failed to load. Retry"**.
- Tab Manage Customer: gadget Customer Context đứng ở "Loading...".

## Nhận định (suy luận, chưa kiểm trên server)
- Có 2 gadget lỗi, không phải 1. Customer Context phụ thuộc Cisco Context Service (cloud, Cisco đã chấm dứt), nên lỗi của nó không nói lên Finesse hỏng.
- Call Control là gadget nội bộ của Finesse. Đây là phần cần điều tra.
- Đăng nhập được chưa đủ để kết luận CTI đang tốt; cần SystemInfo.

## Chưa kiểm được
- Từ devmasterpc, trình duyệt trong app Claude không mở được finesse02 (8445, 8082), chưa rõ do DNS, chứng chỉ hay đường mạng. Shell không có mạng tới DC.
- Vault chưa có host ESXi của finesse01 / finesse02.

## Thứ tự kiểm tra (chỉ đọc)
1. Phạm vi: 1 agent hay nhiều; tab Home có nút gọi không; cùng agent đó trên finesse01 thế nào.
2. `https://finesse01|02.pccebasebs.com:8445/finesse/api/SystemInfo`: cần `IN_SERVICE` ở cả 2 node.
3. Trình duyệt: cửa sổ ẩn danh, máy khác, F12 > Network rồi bấm Retry.
4. CLI finesse02: `utils service list`, `show status`, `utils ntp status`, `show cert own tomcat`, `utils network host finesse01.pccebasebs.com`.
5. Log: `file list activelog /desktop/logs/webservices/* date detail`.
6. Hạ tầng: host 10.138.139.2 mất uplink dự phòng từ 26/08; datastore2 (1) 83% (25/11).

Restart Cisco Finesse Tomcat hoặc sửa Desktop Layout: chỉ qua change-request.

## Kết quả
### Vòng 1 (Đăng gửi 2026-12-09 08:20: CLI finesse02 và ảnh finesse01)
- **IP:** finesse01 = 10.138.139.16 (primary), finesse02 = 10.138.139.36 (`Primary Node =false`). Bản 11.5.1.10000-66.
- **finesse01 (ảnh, 08:06 theo đồng hồ máy người dùng, 1 supervisor DAB):** Call Control tải được ("Make a New Call"). Customer Context báo "service ... not accessible from this desktop".
- **finesse02, service:** Finesse Tomcat, Notification Service, Cisco Tomcat, DB đều STARTED. DRF Master dừng trên node phụ.
- **finesse02, tài nguyên:** uptime 459 ngày; disk active 44%, logging 31%; IOWAIT 0%. Load 1.10 / 1.04 / 1.01 và CPU user 26,75% trên 4 vCPU, tương đương khoảng 1 vCPU bận liên tục [SL, 1 mẫu].
- **finesse02, NTP: LỖI.** Nguồn duy nhất 10.138.139.16 ở `.INIT.`, stratum 16, reach 0, `unsynchronised`. Đồng hồ ghi 08:10–08:11 trong khi các lệnh nhiều khả năng chạy sau 08:14, nên có thể chậm vài phút [SL, cần so trực tiếp].
- **finesse02, cert tomcat hết hạn 2026-12-20 21:36:41** (còn 11 ngày), do `pccebasebs-PCCE-AD-CA` cấp 22/02/2022. Thời hạn lẻ, có thể bị cắt theo hạn của chính CA [SL, cần xem cert CA].
- Một mật khẩu bị gõ nhầm vào dấu nhắc CLI của finesse02 (không ghi lại ở đây). Cần đổi.

### Còn mở
- SystemInfo của 2 node; cùng một agent thử trên cả 2 node.
- finesse01: `utils ntp status`, `show cert own tomcat`; replication giữa 2 node.
- Hạn của CA `pccebasebs-PCCE-AD-CA` và các cert khác do CA này cấp.
- Triệu chứng người dùng thực sự báo là gì.
