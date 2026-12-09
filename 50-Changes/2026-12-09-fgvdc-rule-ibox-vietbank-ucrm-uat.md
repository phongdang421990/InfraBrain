---
type: change
status: approved
risk: Thấp
window: 2026-12-09, ngay sau khi duyệt; khoảng 10 phút, không cần cửa sổ bảo trì
systems: [FortiGate VDC FG201E4Q17901640 10.169.249.90/.91, Ibox_App01 10.169.182.91, Ibox_App02 10.169.182.92]
customer: VietBank
updated: 2026-12-09
tags: [change, fortigate, vdc, vietbank, ucrm, cti]
---
# CR-FGVDC-VIETBANK-UCRM-UAT: mở .91/.92 → VIP uCRM UAT VietBank 192.168.58.118 tcp/443

Khách [[VietBank]], site [[VDC-VNPT]]. Liên quan rule #9 trong hướng dẫn [[vietbank-ucrm-uat-huong-dan-trien-khai]] (C3), [[open-questions]] #113.

## Mục tiêu và lý do
- QuangNM yêu cầu ngày 09/12, lúc 10:52: CTI app (10.169.182.91, .92) gọi tới CRM VietBank `callcenter-uat.vietbank.com.vn` (VIP uCRM UAT 192.168.58.118) qua 443.
- Đăng đã chạy CLI trên FG VDC lúc 11:03 ngày 09/12. Kết quả:
  - đã có route `192.168.58.0/24` qua `RNET-NAT` (next-hop 10.169.30.234);
  - .118 chưa có address object nào;
  - chưa thấy policy nào đi từ A.CCX ra VietBank. Năm policy VietBank đang có (189, 190, 315, 316, 409) đều là chiều vào.
- Trên FG, .91/.92 mang tên `Ibox_App01/02`; sheet firewall và Quang gọi là CTI app. Cần xác nhận đây là cùng một máy.

## Phạm vi ảnh hưởng
- Tạo mới 1 address và 1 policy accept. Policy mới nằm cuối danh sách, chỉ thêm quyền, không sửa hay xóa gì đang có.
- **Không** thêm .118 vào `VietBank_Group`. Nếu thêm thì .118 sẽ tự có quyền vào CUCM, UCCX, Finesse, VoiceGW qua policy 189 và 190.
- Gián đoạn: Không.
- Ngoài phạm vi CR này:
  - chiều ngược .118 → BaseBS (Quang nói "2 chiều", nhưng chưa có cổng hay đích cụ thể);
  - rule trên firewall VietBank;
  - DNS hoặc hosts cho `callcenter-uat.vietbank.com.vn` trên .91/.92;
  - CTI tin CA nội bộ của VietBank.

## Cổng kiểm trước khi làm (không qua thì DỪNG)
| # | Việc | Phải thấy |
|---|---|---|
| G1 | `show firewall policy \| grep -f Ibox_App0` | Không có policy nào đã cho .91/.92 ra `RNET-NAT` tới .118 (hoặc `all`) với 443. Nếu đã có thì DỪNG: không cần CR này, chuyển sang kiểm phía VietBank |
| G2 | `show firewall address VietBank_UCRM_UAT_VIP_192.168.58.118` | Rỗng (tên chưa tồn tại) |
| G3 | Xem các policy hiện có ra `dstintf "RNET-NAT"`, ví dụ `show firewall policy \| grep -f RNET-NAT`, và chú ý dòng `set nat enable` | Không có `set nat enable` thì giữ nguyên CR (NAT do RNET làm). Có `set nat enable` thì DỪNG, báo lại để sửa CR cho khớp quy ước |
| G4 | Backup config: GUI → admin → Configuration → Backup, lưu ra máy (không đưa vào vault) | Có file `.conf` ngày 09/12 |

## Các bước thực hiện (Đăng dán trên FW01 10.169.249.90)
| # | Lệnh | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 1 | Khối B1 | `show firewall address VietBank_UCRM_UAT_VIP_192.168.58.118` ra đúng subnet và interface | `config firewall address` → `delete "VietBank_UCRM_UAT_VIP_192.168.58.118"` → `end` |
| 2 | Khối B2 | `show firewall policy \| grep -f "Ibox to VietBank"` ra đúng 1 policy; ghi lại ID | `config firewall policy` → `delete <ID>` → `end`, rồi rollback bước 1 |
| 3 | Khối V (debug flow) + Quang curl từ .91 rồi .92 | `Allowed by Policy-<ID>`, gói đi ra `RNET-NAT` | Không áp dụng (chỉ đọc) |

Khối B1:
```
config firewall address
    edit "VietBank_UCRM_UAT_VIP_192.168.58.118"
        set associated-interface "RNET-NAT"
        set subnet 192.168.58.118 255.255.255.255
        set comment "VIP uCRM UAT callcenter-uat.vietbank.com.vn - CR 2026-12-09"
    next
end
```

Khối B2 (`edit 0` để FortiOS tự cấp ID kế tiếp; nếu báo lỗi thì dùng ID trống, kiểm trước bằng `show firewall policy <ID>`):
```
config firewall policy
    edit 0
        set name "Ibox to VietBank uCRM UAT"
        set srcintf "A.CCX"
        set dstintf "RNET-NAT"
        set srcaddr "Ibox_App01_10.169.182.91" "Ibox_App02_10.169.182.92"
        set dstaddr "VietBank_UCRM_UAT_VIP_192.168.58.118"
        set action accept
        set schedule "always"
        set service "HTTPS"
        set logtraffic all
        set comments "QuangNM 09/12: CTI/Ibox -> uCRM UAT 443 - CR 2026-12-09"
    next
end
```

Khối V:
```
diagnose debug flow filter addr 192.168.58.118
diagnose debug flow show console enable
diagnose debug enable
diagnose debug flow trace start 10
```
Quang chạy từ .91 rồi .92: `curl -vk --resolve callcenter-uat.vietbank.com.vn:443:192.168.58.118 https://callcenter-uat.vietbank.com.vn/ucrm-tenant/ -o /dev/null` (Windows: `Test-NetConnection 192.168.58.118 -Port 443`). Xong thì tắt:
```
diagnose debug flow trace stop
diagnose debug disable
```
Đọc kết quả:
- `Allowed by Policy-<ID>` và curl ra 200 hoặc 302: đạt.
- `Allowed` nhưng curl timeout: phía VietBank chặn. Báo Quang IP nguồn sau NAT của RNET để VietBank mở.
- `Denied ... policy 0` hoặc khớp một policy deny: DỪNG, xem thứ tự policy.

HA A-P tự đồng bộ cấu hình sang FW02. Nếu muốn chắc thì kiểm `diagnose sys ha checksum cluster`: checksum 2 node phải giống nhau.

## Phê duyệt
- Người duyệt: Đăng
- Thời điểm duyệt: 2026-12-09 11:14 (Đăng gõ "DUYET" trong chat, cho đúng CR này)

## Kết quả thực tế
- 2026-12-09 11:14: **Tạm dừng trước G1, chưa chạy lệnh nào.** QuangNM báo "cti đang đi qua con proxy cn247.basebs.com" (10.169.90.58, `Cn247-LB.VIP`), .116 là app node, .118 là VIP. Nếu CTI ra VietBank qua proxy thì nguồn không phải .91/.92 và policy B2 sẽ không được dùng tới. Chiều CRM → CTI nhiều khả năng là .116/.117 → 10.169.90.58:443 (giống policy 409, rule #10 trong sheet). Phạm vi đổi thì phải sửa CR và xin duyệt lại.
- 2026-12-09 11:17: Vault ghi LB `cn247-lb01` 10.169.90.56, VIP .58 → **CTI 10.169.184.91/.92** (VLAN 184 CN247, port 8300–8302) [[VDC-VNPT]], [[BaseBS-Infra-Master-Overview]]. Còn 10.169.**182**.91/.92 trên FG là `Ibox_App01/02`. Nghi Quang hoặc sheet ghi nhầm 182 với 184. Phải xác minh trước khi sửa CR.

- 2026-12-09 11:21: **Đã làm rõ, phạm vi không đổi, duyệt 11:14 vẫn còn hiệu lực.**
  - G1 đạt: không có policy nào ra `.118`. Policy 348 (CTI → Eximbank 8585, A.CCX → RNET-NAT) là tiền lệ: CTI gọi thẳng CRM ngân hàng.
  - G2 đạt: `grep -f 192.168.58` không ra object `.118`.
  - G3 đạt: policy 348 không có `set nat enable`.
  - LB cn247-lb01 không có cấu hình hay session nào tới 192.168.58.x → chiều CTI → CRM không đi qua proxy.
  - 184 là ghi chú sai trong vault (đã sửa VDC-VNPT, Master Overview).
  - Debug flow, sniffer và netstat trên .91: không có traffic tới 192.168.58.x (CTI chưa gọi).
  - Còn G4 (backup).
- 2026-12-09 11:32: Kiểm lại trước khi làm: object `.118` và policy "Ibox to VietBank" chưa tồn tại (G2 đạt). Script PowerShell bị dán nhầm vào CLI FG, ra `Unknown action 0`, không ảnh hưởng. Chưa dán B1/B2. G4 (backup) chưa xác nhận.
- 2026-12-09 11:33: **B1 xong, verify đạt.** `new entry 'VietBank_UCRM_UAT_VIP_192.168.58.118' added`; show ra uuid b199a404-…, comment đúng, `associated-interface "RNET-NAT"`, `subnet 192.168.58.118 255.255.255.255`. Lúc dán, echo trên terminal bị xáo thứ tự (dòng `set associated-interface` hiện ở cấp `(address)`), nhưng object cuối cùng đúng.

## Việc còn mở
- Quang chốt chiều ngược (.118 → đích nào, cổng nào). Nếu cần thì lập CR bổ sung.
- Xác nhận .91/.92 = CTI app = `Ibox_App01/02`.
- IP nguồn phía VietBank thấy (sau NAT của RNET) để VietBank mở rule chiều vào.
- Hosts hoặc DNS và CA VietBank trên .91/.92.
