---
type: change
status: draft
risk: TB
window: 2026-12-09, ngay sau khi duyệt và qua hết cổng kiểm; khoảng 10–15 phút
systems: [finesse02.pccebasebs.com 10.138.139.36]
customer: VIKKI (agent nhóm DAB); khách khác dùng chung PCCE1 cần xác nhận
updated: 2026-12-09
tags: [change, pcce1, finesse, contact-center]
---
# CR-FINESSE02-RESTART: restart Cisco Finesse Tomcat trên finesse02 (PCCE1)

Sự cố: [[2026-12-09-finesse02-PCCE1-gadget-failed-to-load]]. Site [[FSG01]], khách [[VIKKI-NCB]].

## Mục tiêu và lý do
Đưa web Finesse của node phụ finesse02 hoạt động lại.
- finesse02 cổng 8445 không trả lời: SystemInfo `ERR_CONNECTION_RESET`, `/finesse/logs/*` timeout (ảnh Đăng gửi 09/12 08:34).
- Cùng máy đó mở finesse01:8445 bình thường, `IN_SERVICE` lúc 08:31:03. SSH vào finesse02 vẫn được.
- Agent dùng finesse02 bị "Failed to load" ở Call Control.
- `utils service list` vẫn ghi Finesse Tomcat STARTED; tiến trình chạy liên tục từ 2026-04-22 (231 ngày).
- Suy luận: tiến trình Finesse Tomcat bị treo. Nguyên nhân gốc chưa biết; restart để khôi phục, không phải sửa gốc.

## Phạm vi ảnh hưởng
- Chỉ service **Cisco Finesse Tomcat** trên **finesse02**. Không đụng finesse01, CTI server, PG, CUCM, CVP.
- Agent còn mở finesse02 phải đăng nhập lại (Finesse Administration Guide 11.5). Agent trên finesse01 không bị restart tác động.
- Trong lúc làm, finesse01 là node duy nhất: hỏng finesse01 là mất Finesse toàn cụm.
- Không sửa cấu hình, chứng chỉ, NTP.

## Cổng kiểm trước khi làm (không qua thì DỪNG)
| # | Việc | Phải thấy |
|---|---|---|
| G0 | Trên **finesse01** (cùng dải mạng, không qua firewall): `utils network connectivity 10.138.139.36 8445` | **Không** kết nối được: lỗi nằm ở finesse02, đi tiếp. Kết nối được: DỪNG, kiểm đường mạng / firewall từ máy người dùng tới 02 trước |
| G1 | Mở lại `https://finesse01.pccebasebs.com:8445/finesse/api/SystemInfo` | `IN_SERVICE` |
| G2 | 1 agent đăng nhập finesse01 trên chính máy đang lỗi | Call Control hiện "Make a New Call", chuyển Ready được |
| G3 | Supervisor chuyển agent đang dùng finesse02 sang finesse01 | Không còn ai đang có cuộc gọi trên finesse02 |
| G4 | Báo khách dùng PCCE1 (team trên Finesse gồm VIKKI, VCCB, VRB, PhuLong, PLSL, YenGao, Novaland_Test_CRM; Đăng xác nhận team nào còn chạy) | Đăng xác nhận đã báo |
| G5 | Trên finesse02: lấy bằng chứng (khối E), tối đa 5 phút | **Đạt**, Đăng gửi 09/12 08:36 (kết quả dưới khối E) |

Khối E, chỉ đọc, chạy từng lệnh trên finesse02:
```
show open ports regexp 8445
show process using-most memory
file search activelog /desktop/logs/webservices/Error-Desktop-webservices.2026-04-22* "OutOfMemory"
```
- Lệnh nào báo lỗi cú pháp hoặc chạy quá lâu thì Ctrl+C, bỏ qua.
- `show process` in cả `trustStorePassword`: che trước khi gửi.

Kết quả khối E (09/12 08:36):
- Cổng 8445 vẫn LISTEN (PID 30227). Có 8 socket, tất cả CLOSE_WAIT; **không có kết nối ESTABLISHED nào**.
- Finesse Tomcat dùng khoảng 2,07 GB RAM, heap tối đa 1.700 MB: không bất thường rõ.
- Error log webservices từ 22/04: không có "OutOfMemory". Chưa loại trừ hẳn vì chưa xem `catalina.out` và `gc.log`.

## Các bước thực hiện (Đăng gõ qua SSH)
| # | Lệnh | Verify | Rollback |
|---|---|---|---|
| 1 | `show status` | `Host Name : finesse02`. Khác thì DỪNG | Không cần |
| 2 | `utils service restart Cisco Finesse Tomcat` | Lệnh kết thúc, service về `[STARTED]` | Không có cấu hình để trả lại. Xem mục Nếu không lên |
| 3 | Chờ 6 phút, rồi `utils service list` | `Cisco Finesse Tomcat[STARTED]`, `Cisco Finesse Notification Service[STARTED]` | Như trên |
| 4 | Mở `https://finesse02.pccebasebs.com:8445/finesse/api/SystemInfo` | `IN_SERVICE` | Như trên |
| 5 | 1 agent test đăng nhập finesse02 | Call Control tải được; Ready / Not Ready được; 1 cuộc gọi thử đạt | Agent về finesse01 |
| 6 | Theo dõi 30 phút rồi mới cho agent quay lại finesse02 | SystemInfo vẫn `IN_SERVICE` | Agent về finesse01 |

## Nếu không lên
- Sau 15 phút chưa `IN_SERVICE`: giữ mọi agent trên finesse01, gửi output `utils service list` và SystemInfo.
- Service ở trạng thái dừng: chạy `utils service start Cisco Finesse Tomcat` **một lần**.
- Không reboot VM, không restart Notification Service, không đụng finesse01. Cần làm thì lập CR mới.

## Việc tách riêng
- Gia hạn CA và chứng chỉ trước 20/12 ([[risk-register]] R-047).
- Sửa nguồn NTP của cụm Finesse (R-048).

## Phê duyệt
- Người duyệt: Đăng, gõ đúng **"DUYỆT CR-FINESSE02-RESTART"**
- Thời điểm duyệt:

## Kết quả thực tế
