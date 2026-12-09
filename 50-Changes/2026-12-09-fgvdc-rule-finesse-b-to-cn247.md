---
type: change
status: cancelled
risk: Thấp
window: 2026-12-09, ngay sau khi duyệt; khoảng 10 phút, không cần cửa sổ bảo trì
systems: [FortiGate VDC FG201E4Q17901640 10.169.249.90/.91, B-UCCX03 10.169.183.27, B-UCCX04 10.169.183.28, cn247 VIP 10.169.90.58]
customer: VietBank
updated: 2026-12-09
tags: [change, fortigate, vdc, vietbank, finesse, uccx, cti, connect247]
---
# CR-FGVDC-FINESSE-B-CN247: mở Finesse cụm B (UCCX03/04 .183.27/.28) → cn247.basebs.com 10.169.90.58 tcp/443

Khách [[VietBank]], site [[VDC-VNPT]]. Liên quan CR [[2026-12-09-fgvdc-rule-vietbank-ucrm-uat-to-cn247]].

## Mục tiêu và lý do
- QuangNM, 09/12 lúc 14:21–14:32: cần rule từ 10.169.183.0 về CTI proxy. Bên gọi là **Finesse** cụm B, IP 10.169.183.27 và .28.
- Trên FortiGate, 2 IP này là `B-UCCX03_10.169.183.27` và `B-UCCX04_10.169.183.28`. Finesse chạy chung trên node UCCX nên khớp với lời Quang.
- Live CLI 09/12 lúc 14:35: không có policy nào từ B.CCX tới `Cn247-LB.VIP_10.169.90.58` cho .27/.28.
  - Policy 423 chỉ mở cho Calabrio .43–.45.
  - Policy 211 đi tới .90.52, không phải .58.
  - Không có policy rộng kiểu "B.CCX to PUBLIC".
  - Kết luận: hiện tại luồng này rơi vào implicit deny.

## Phạm vi ảnh hưởng
- Thêm 1 policy accept mới, B.CCX → PUBLIC. Dùng lại các address đã có, không sửa policy 423.
- Gián đoạn: Không.
- Ngoài phạm vi: cấu hình gadget và URL CTI trên Finesse; tomcat-trust cho cert cn247 (cert key yếu, xem R-050); DNS của `cn247.basebs.com` trên UCCX.

## Cổng kiểm trước khi làm
| # | Việc | Phải thấy |
|---|---|---|
| G1 | Quang xác nhận cổng | Chỉ 443. Nếu có cổng khác thì sửa CR và duyệt lại |
| G2 | Trên CLI UCCX03: `utils network host cn247.basebs.com` | Ra **10.169.90.58**. Nếu ra IP public thì traffic đang đi wan1 (policy 149), không qua CR này: DỪNG, báo lại |
| G3 | Backup config FG (bản mới, sau CR 1/2) | Có file `.conf` |

## Các bước thực hiện (FW01 10.169.249.90)
| # | Lệnh | Verify | Rollback |
|---|---|---|---|
| 1 | Khối B1 | `show firewall policy \| grep -f "B-UCCX03-04 to Cn247"` ra 1 policy, đủ 9 dòng `set`; ghi lại ID | `config firewall policy` → `delete <ID>` → `end` |
| 2 | Debug flow `saddr 10.169.183.27`, `daddr 10.169.90.58`; agent mở Finesse B có gadget CTI (lặp lại với .28) | `Allowed by Policy-<ID>` | Không áp dụng |

Khối B1:
```
config firewall policy
    edit 0
        set name "B-UCCX03-04 to Cn247"
        set srcintf "B.CCX"
        set dstintf "PUBLIC"
        set srcaddr "B-UCCX03_10.169.183.27" "B-UCCX04_10.169.183.28"
        set dstaddr "Cn247-LB.VIP_10.169.90.58"
        set action accept
        set schedule "always"
        set service "HTTPS"
        set logtraffic all
        set comments "QuangNM 09/12: Finesse B -> CTI proxy cn247 443"
    next
end
```

## Phê duyệt
- Người duyệt: Đăng
- Thời điểm duyệt:

## Kết quả thực tế
- 2026-12-09 15:04: **Tạm giữ, chưa duyệt.** QuangNM gửi phân tích (từ một phiên AI khác): widget POST `https://cn247.basebs.com/http-bind-uccx03` bị 405, vì nginx trên cn247 chưa có `location /http-bind-uccx03` (tenant `core_id = http-bind-uccx03`). Nếu đúng vậy thì luồng mạng cần là **LB cn247 (.56/.57) → B-UCCX03/04** (cổng BOSH, giống policy 503 đang mở cho A-UCCX 7071), không phải B-UCCX → cn247:443. Trên FG chưa có policy PUBLIC → B.CCX cho LB tới B-UCCX (378 chỉ mở tới CalabrioPf; 210 đi từ .90.52). Chờ kiểm nginx trên LB rồi viết lại CR.
- 2026-12-09 15:11: Kiểm trên cn247-lb01 (user baseuser):
  - `/etc/nginx/conf.d/cti/cti.conf` chỉ có `location /http-bind-uccx01` → `proxy_pass http://10.169.182.20:7071/http-bind/` (dòng 31–33) và `/http-bind-uccx02` → `http://10.169.182.21:7071/http-bind/` (dòng 41–43). **Không có uccx03/04**, đúng như phân tích của Quang.
  - `getent`: b-uccx03.basebs.com → 10.169.183.27, b-uccx04 → .28.
  - Từ LB: **183.27:7071 FAIL, 183.27:7443 FAIL**.
  - `nginx -T` không ra gì vì baseuser không đủ quyền.
- 2026-12-09 15:13: **Hủy.** Sniffer không thấy traffic nào từ B-UCCX03/04 ra cổng 443. Debug flow xác nhận chiều cần mở là LB → B-UCCX03 (7071/7443 bị `Denied by forward policy check (policy 0)`). Thay bằng [[2026-12-09-cn247-bosh-uccx03-04]].

## Việc còn mở
- Finesse tin cert cn247 (tomcat-trust); cert key yếu (R-050).
