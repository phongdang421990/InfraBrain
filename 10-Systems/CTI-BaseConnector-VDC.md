---
type: system
status: unverified
site: VDC-VNPT
customer: VietBank, Eximbank
group: contact-center
updated: 2026-12-09
tags: [system, cti, base-connector, iis, finesse, uccx]
---
# CTI Base Connector, VDC (10.169.182.91 / .92)

Trên FortiGate, 2 máy này mang tên `Ibox_App01/02` trong VLAN A.CCX. Sheet firewall và QuangNM gọi là "CTI app". Truy cập từ ngoài qua LB [[VDC-VNPT]] `cn247-lb01` (VIP 10.169.90.58, `cn247.basebs.com`).

## Tổng quan
| Thuộc tính | Giá trị | Nguồn |
|---|---|---|
| Vai trò | CTI "Base Connector": **connector gắn vào uCRM để agent đăng nhập Finesse ngay trên giao diện uCRM** (Đăng 09/12). Gồm BE API + SignalR, widget Finesse (WG), FE | Đăng; IIS Live 09/12 |
| IP | 10.169.182.91, 10.169.182.92 (VLAN 182 A.CCX) | FG object, Live 09/12 |
| OS | Windows Server 2016, IIS | PowerShell 09/12 |
| Site | [[VDC-VNPT]] | |
| Khách hàng | [[VietBank]] (đang tích hợp uCRM v5 UAT), [[Eximbank]] (CORS có `unifycrm-uat.eximbank.com.vn`) | appsettings 09/12 |
| Deploy | Có `gitlab-runner` (Windows service), gọi tới GitLab 10.189.120.23:443 | PowerShell 09/12 |

## Thành phần (IIS, giống nhau trên cả .91 và .92)
| Site IIS | Cổng | Thư mục | Ghi chú |
|---|---|---|---|
| BaseConnectorBE | 8300 | `C:\CTI\CTI-BE` | .NET (`appsettings.json`), `CROSS_ORIGIN` = `https://cn247.basebs.com,https://unifycrm-uat.eximbank.com.vn`. **Không có `callcenter-uat.vietbank.com.vn`.** Kết nối MongoDB 10.169.188.81–83:27017 (policy 471) |
| BaseConnectorWG | 8301 | `C:\CTI\CTI-WG` | Widget Finesse. `env.json`: `API_URL` = `https://labpcce-finesse.pccelab.local:8445/finesse`, `WSS_URL` = `wss://labpcce-finesse.pccelab.local:8445/ws/`, `FINESSE_VERSION` 12, `SIGNALR_URL`/`ORIGIN_URL` = cn247. `web.config`: rule URL Rewrite `XmppProxy` → `http://uccx02.labbasebs.com:7071/http-bind/` (BOSH), và các dòng `<add address>` trỏ `uccx02.labbasebs.com:8445/finesse`, `:7071/http-bind` |
| BaseConnectorFE | 8302 | `C:\CTI\CTI-FE` | React, base path `/base-connector-fe`. `env.json`: `API_URL` = `https://cn247.basebs.com/base-connector-api/api` |

## Luồng (suy từ cấu hình, chưa xác minh bằng traffic)
- Trình duyệt agent → `cn247.basebs.com` (LB) → CTI 8300/8301/8302 (policy 470, LB .56–.57 → .91/.92).
- Widget chạy trong trình duyệt agent, đọc `env.json` rồi gọi **thẳng Finesse** qua REST `:8445/finesse` và WebSocket `:8445/ws/` (Finesse 12). Cách khác là đi BOSH qua rewrite `XmppProxy` của site WG, khi đó **chính CTI** gọi `UCCX:7071/http-bind`.
- Policy 503 "Proxy to CCX": LB → A-UCCX01/02 (.182.20/.21) TCP 7071 → LB cn247 cũng proxy BOSH tới cụm A.
- Lúc 14:56 ngày 09/12: không có kết nối nào từ .91/.92 tới UCCX cụm A/B (.18[23].2x). .91 có w3wp → MongoDB; .92 không có (app pool có thể đang nghỉ).

## Rủi ro đã biết
- **Cấu hình WG đang trỏ vào LAB** (`labpcce-finesse.pccelab.local`, `uccx02.labbasebs.com`), không phải Finesse của VietBank (cụm B, B-UCCX03/04 10.169.183.27/.28).
- CORS của BE chưa có origin uCRM VietBank.
- Cert `cn247.basebs.com` key yếu: [[risk-register]] R-050.
- Máy .91 đang mở sẵn MongoDB Compass, nối tới DB CTI.

## Cần xác minh
- WG là một bộ dùng chung nhiều khách hay mỗi khách một bản? Bản của VietBank sẽ trỏ Finesse nào (FQDN B-UCCX03/04)?
- Widget đi WSS trực tiếp hay BOSH qua `XmppProxy`? Từ đó suy ra luồng mạng: PC agent VietBank → B-UCCX:8445, hoặc CTI → B-UCCX:7071.
- Đường dẫn nginx trên LB cn247 cho `/base-connector-api`, `-fe`, `-wg`.

## Lịch sử
- 2026-12-09 15:01: Đăng xác nhận vai trò: connector nhúng trong uCRM để đăng nhập Finesse từ uCRM.
- 2026-12-09: tạo note từ output PowerShell Đăng chạy trên .91 và .92 (IIS, kết nối, cấu hình đã che secret).
