---
type: change
status: approved
risk: Thấp
window: 2026-12-09, sau CR 1; khoảng 10 phút, không cần cửa sổ bảo trì
systems: [FortiGate VDC FG201E4Q17901640 10.169.249.90/.91, cn247-lb01 10.169.90.56 (VIP .58)]
customer: VietBank
updated: 2026-12-09
tags: [change, fortigate, vdc, vietbank, ucrm, cti, connect247]
---
# CR-FGVDC-VIETBANK-UCRM-UAT-CN247: mở uCRM UAT VietBank (.116/.117/.118) → cn247.basebs.com 10.169.90.58 tcp/443

Khách [[VietBank]], site [[VDC-VNPT]]. Đây là chiều ngược của CR 1: [[2026-12-09-fgvdc-rule-ibox-vietbank-ucrm-uat]]. Tương ứng rule #10 trong [[vietbank-ucrm-uat-huong-dan-trien-khai]] (C3).

## Mục tiêu và lý do
- QuangNM xin mở "2 chiều" (09/12, 11:00). Quang cho biết CTI đi qua proxy `cn247.basebs.com` (11:14).
- Proxy `cn247.basebs.com` = VIP LB cn247 10.169.90.58, object FG `Cn247-LB.VIP_10.169.90.58`. LB chuyển tiếp vào CTI .182.91/.92 qua policy 470, cổng 8300–8302 (Live CLI 09/12).
- Policy 409 "VietBank to Public" đang mở cho `VietBank_CC04_10.56.29.0` → VIP .58 HTTPS. App uCRM UAT chưa có trong policy này.
- IP uCRM UAT (Đăng 09/12): App1 192.168.58.116, App2 .117, VIP .118 (Keepalived trên 2 app node). NFS .119 không gọi CTI nên không đưa vào.

## Phạm vi ảnh hưởng
- Thêm 2 address mới (.116, .117) và 1 policy accept mới (RNET-NAT → PUBLIC), dùng lại address .118 tạo ở CR 1.
- **Không** sửa policy 409 và **không** thêm vào `VietBank_Group`, để rollback chỉ là xóa policy mới.
- Gián đoạn: Không.
- Ngoài phạm vi: DNS hoặc hosts `cn247.basebs.com` → 10.169.90.58 trên .116/.117 (phía VietBank); rule chiều ra phía firewall VietBank.

## Cổng kiểm trước khi làm (không qua thì DỪNG)
| # | Việc | Phải thấy |
|---|---|---|
| G1 | CR 1 đã xong bước B1: `show firewall address VietBank_UCRM_UAT_VIP_192.168.58.118` | Có object |
| G2 | `show firewall address \| grep -f 192.168.58.11` | Chỉ có object .118 của CR 1, chưa có .116/.117 |
| G3 | Trên cn247-lb01: `grep -rnE 'allow\|deny' /etc/nginx/ /etc/haproxy/ 2>/dev/null; firewall-cmd --list-all 2>/dev/null \|\| iptables -S \| head -30` | LB không giới hạn nguồn cho 443, hoặc giới hạn nhưng đã có dải VietBank. Nếu có allow-list mà chưa có 192.168.58.x thì DỪNG: cần CR riêng cho LB |
| G4 | Backup config FG (dùng chung bản backup của CR 1 nếu làm liền nhau) | Có file `.conf` ngày 09/12 |

## Các bước thực hiện (Đăng dán trên FW01 10.169.249.90)
| # | Lệnh | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 1 | Khối B1 | `show firewall address \| grep -f 192.168.58.11` ra .116, .117, .118 | `config firewall address` → `delete "VietBank_UCRM_UAT_App01_192.168.58.116"` → `delete "VietBank_UCRM_UAT_App02_192.168.58.117"` → `end` |
| 2 | Khối B2 | `show firewall policy \| grep -f "VietBank uCRM UAT to Cn247"` ra đúng 1 policy; ghi lại ID | `config firewall policy` → `delete <ID>` → `end`, rồi rollback bước 1 |
| 3 | Khối V + Lợi/Quang curl từ .116 rồi .117 | `Allowed by Policy-<ID>`; curl ra HTTP (200/302/404 đều được, nghĩa là đã tới LB) | Không áp dụng |

Khối B1:
```
config firewall address
    edit "VietBank_UCRM_UAT_App01_192.168.58.116"
        set associated-interface "RNET-NAT"
        set subnet 192.168.58.116 255.255.255.255
        set comment "uCRM UAT App Node 1 - CR 2026-12-09"
    next
    edit "VietBank_UCRM_UAT_App02_192.168.58.117"
        set associated-interface "RNET-NAT"
        set subnet 192.168.58.117 255.255.255.255
        set comment "uCRM UAT App Node 2 - CR 2026-12-09"
    next
end
```

Khối B2:
```
config firewall policy
    edit 0
        set name "VietBank uCRM UAT to Cn247"
        set srcintf "RNET-NAT"
        set dstintf "PUBLIC"
        set srcaddr "VietBank_UCRM_UAT_App01_192.168.58.116" "VietBank_UCRM_UAT_App02_192.168.58.117" "VietBank_UCRM_UAT_VIP_192.168.58.118"
        set dstaddr "Cn247-LB.VIP_10.169.90.58"
        set action accept
        set schedule "always"
        set service "HTTPS"
        set logtraffic all
        set comments "QuangNM 09/12: uCRM UAT -> CTI proxy cn247 443 - CR 2026-12-09"
    next
end
```

Khối V:
```
diagnose debug flow filter daddr 10.169.90.58
diagnose debug flow filter saddr 192.168.58.116
diagnose debug flow show console enable
diagnose debug enable
diagnose debug flow trace start 10
```
Từ .116 (rồi đổi `saddr` sang .117 và lặp lại):
`curl -vk --resolve cn247.basebs.com:443:10.169.90.58 https://cn247.basebs.com/ -o /dev/null`
Tắt: `diagnose debug flow trace stop` → `diagnose debug disable` → `diagnose debug flow filter clear`.
- Debug flow không thấy gói nào: gói chưa tới FG, tức firewall VietBank chặn chiều ra hoặc route phía RNET.
- `Allowed` nhưng curl timeout: kiểm LB (G3) hoặc route trả về.

## Phê duyệt
- Người duyệt: Đăng
- Thời điểm duyệt: 2026-12-09 11:29 (Đăng gõ "DUYỆT" trong chat, ngay sau khi Claude trình CR 2)

## Kết quả thực tế
- 2026-12-09 11:32: G2 đạt: `grep -f 192.168.58.11` không ra object nào. G3 đạt trên cn247-lb01: nginx chỉ có 2 dòng `deny` đã comment trong `conf.d/default.conf` (dòng 37, 41), không có allow-list; iptables policy ACCEPT cả 3 chain, không có firewalld. G1 chờ CR 1 B1. G4 chưa xác nhận.
- 2026-12-09 11:34: G1 đạt (object .118 đã có, từ CR 1). G4 đạt (dùng chung bản backup của CR 1).
- 2026-12-09 11:35: **B1 xong, verify đạt:** object .116 (uuid e756f704-…) và .117 (uuid e7587da4-…), cùng .118. **B2 xong, verify đạt: policy ID 366** (uuid ec4c7f04-…), đủ 10 dòng `set`. Còn bước 3 (debug flow, test từ .116/.117).
- 2026-12-09 13:08: **QuangNM báo "Curl từ app về proxy bên mình ok"**, tức chiều uCRM UAT → cn247 10.169.90.58:443 đã thông đầu-cuối. Chưa có bằng chứng trên FG là gói khớp policy 366 (cần xem hit count hoặc log 366). Gần đạt; đóng CR khi có hit count.
- 2026-12-09 14:23: Đăng gửi output curl từ `uat-ucrm-app-rhel9-58116-01` (.116): **Connected 10.169.90.58:443, TLS 1.2, `HTTP/1.1 200 OK`** (nginx/1.24.0, 06:07:10 GMT = 13:07:10 giờ VN). **Kết nối đạt với .116.** Cert cn247: CN=cn247.basebs.com, issuer `basebs-CA` (CA nội bộ), hạn 15/12/2027, **`EE certificate key too weak (66)`**: RHEL 9 (crypto policy DEFAULT) từ chối key < 2048 bit. Curl chỉ qua được nhờ `-k`. Còn: test từ .117, hit count policy 366. Rủi ro cert ghi R-050.

## Việc còn mở
- Hosts hoặc DNS `cn247.basebs.com` trên .116/.117; chứng chỉ cn247 được app tin.
- PROD: làm lại với IP 2 node Proxy/App PROD khi có.
