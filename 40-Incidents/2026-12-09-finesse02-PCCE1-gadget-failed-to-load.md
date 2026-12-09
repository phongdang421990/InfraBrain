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

### Vòng 2 (Đăng gửi 2026-12-09 08:26: CLI finesse02 và finesse01)
- **finesse01:** `Primary Node =true`; Finesse Tomcat, Notification Service, DB đều STARTED.
- **NTP lỗi từ gốc:** finesse01 lấy giờ từ 10.138.139.254 (`.INIT.`, stratum 16, reach 0, `unsynchronised`); finesse02 lấy giờ từ finesse01. Cả cụm Finesse không có nguồn giờ.
- **Đồng hồ finesse02 chậm khoảng 3–9 phút** [SL từ giờ ghi file log so với giờ gửi tin; cần so trực tiếp].
- **Mạng 02 → 01:** ping 4/4, khoảng 0,3 ms.
- **DB replication:** cả 2 node `(2) Setup Completed`, 726/726 bảng (lần sync 2025-09-06). Nhưng **REPL. QUEUE của finesse02 = 1432**, bình thường là 0. Mới có 1 mẫu, chưa biết đang giảm hay kẹt.
- **Cert finesse01 và finesse02 hết hạn cùng giây: 2026-12-20 21:36:41**, dù cấp khác ngày (05/01/2022 và 22/02/2022), cùng CA key. AD CS không cấp cert dài hơn cert của CA, nên gần như chắc cert CA này hết hạn đúng lúc đó [SL mạnh, cần xem cert CA].
- **finesse02, Finesse Tomcat** chạy liên tục từ 2026-04-22 09:18 (231 ngày). Con số 17,3% CPU trong `show process` là trung bình cả đời tiến trình, không phải mức hiện tại.
- **finesse02, log:** webservices vẫn ghi đều, dung lượng xoay file như mọi ngày. Error log ghi lần cuối 08:10:29 (giờ finesse02), chưa đọc nội dung.
- Log CLI gốc có mật khẩu gõ nhầm và `trustStorePassword`: không đưa vào vault, không chuyển tiếp.

### Vòng 3 (Đăng gửi 2026-12-09 08:34: ảnh trình duyệt)
- **finesse01: `IN_SERVICE`**, timestamp 08:31:03, NON_SSO, peripheralId 5000.
- **finesse02:8445 không mở được trang nào:** SystemInfo `ERR_CONNECTION_RESET`; clientlogs và webservices timeout. SSH vẫn vào được.
- **Nhận định:** web Finesse Tomcat trên finesse02 treo dù service ghi STARTED [SL mạnh]. Khớp với gadget "Failed to load". Nguyên nhân gốc chưa rõ.
- **Xử lý đề xuất:** chuyển agent sang finesse01; restart theo [[2026-12-09-restart-finesse-tomcat-finesse02]] (nháp, chờ duyệt).

### Vòng 4 (Đăng gửi 2026-12-09 08:36: CLI finesse02)
- 8445 LISTEN nhưng không có kết nối ESTABLISHED; 8 socket CLOSE_WAIT. Khớp với việc tiến trình không còn nhận kết nối mới [SL], chưa loại trừ đường mạng.
- Không thấy "OutOfMemory" trong error log webservices; RAM của tiến trình khoảng 2,07 GB, không bất thường rõ.
- Thêm cổng kiểm G0 vào CR: thử 8445 từ finesse01.

### Vòng 5 (Đăng gửi 2026-12-09 09:03: ảnh trình duyệt)
- `https://finesse02.pccebasebs.com:8445/cfadmin/` trả **HTTP 404**; finesse01 vào cfadmin được.
- Khác lúc 08:34 (reset / timeout): web 8445 của finesse02 **đã trả lời lại**. Chưa biết do Đăng đã restart, hay tự hồi.
- 404 chưa đủ để kết luận tốt hay hỏng; cần SystemInfo của 02 và `utils service list`. CR restart tạm dừng tới khi có kết quả.

### Đăng cho biết (2026-12-09 09:06)
- Thỉnh thoảng Finesse PCCE1 bị mất layout, phải add lại. Đăng định add lại layout lần này.
- Giả thuyết cần kiểm: layout của team bị mất liên quan tới replication (queue 1432) hoặc lệch giờ giữa 2 node. Chưa có bằng chứng.
- Mất layout không giải thích được việc finesse02:8445 reset / timeout và cfadmin 404; hai việc theo dõi riêng.

### Còn mở
- Duyệt và thực hiện CR restart; tìm nguyên nhân gốc từ error log sau khi web lên lại.
- REPL. QUEUE của finesse02: đo lại.
- 10.138.139.254 là thiết bị gì, còn chạy NTP không; nguồn NTP thay thế.
- Hạn của CA `pccebasebs-PCCE-AD-CA` và danh sách cert do CA này cấp. Đăng xác nhận 09/12 16:24: RootCA hết hạn 20/12. Kế hoạch: [[2026-12-09-pcce1-rootca-renew]] (CA đã gia hạn tới 2036, 09/12 17:17), [[2026-12-09-pcce1-reissue-certs]] (chưa làm).
- Đổi mật khẩu bị gõ nhầm vào CLI.
