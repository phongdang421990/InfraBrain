---
type: change
status: draft
risk: Cao
window: "Chưa chốt. C1 giờ hành chính; C4a / C5 sau khi thông báo người dùng VPN; C6 cần nhiều cửa sổ bảo trì"
systems: ["[[VDC-VNPT]]", "FG VDC BASE-IDCVNPT 10.169.249.90 / .91", "RNET-01 VDC 10.169.10.99", "RADIUS_2FA 10.169.120.26", "AD basebs.com 10.169.120.20"]
customer: "Nội bộ BaseBS (VPN quản trị, dev, support). Khách có VPN: Daikin, Savills, GJOY; nhóm VPN khách khác đang khai báo: Kerry, VCredit, Sony, NTT, VJA"
updated: 2026-12-01
tags: [change, fortigate, sslvpn, cve, vdc, security, net-warden, R-036, R-009]
---
# CR (nháp): Giảm rủi ro SSL-VPN trên FG VDC chạy FortiOS 5.x (CVE-2018-13379 / CVE-2018-13382 / CVE-2022-42475)

> **Bản nháp, chưa thực thi gì.** Soạn ngày 2026-12-01 (UTC+7) theo skill `change-request`, vai trò net-warden. Khi soạn không đăng nhập thiết bị nào.
> - Nguồn: file export config FG VDC ngày 18/11 (chỉ đọc header và các khối liên quan, đã che secret); advisory Fortinet PSIRT; vault. Cách kiểm: [[fortigate-sslvpn-cve-check]]. Rủi ro: [[risk-register]] R-036.
> - **Mỗi change C1–C5 độc lập. Chỉ chạy khi Đăng gõ đúng "DUYỆT CR-SSLVPN-Cx"** (ví dụ "DUYỆT CR-SSLVPN-C1"). Một lần duyệt chỉ áp dụng cho một Cx.
> - C0 chỉ đọc, không cần duyệt. C6 là kế hoạch, không có lệnh.
> - Nhãn: [TL] có bằng chứng · [SL] suy luận · [KTC] kiến thức chung, thử `?` hoặc tra tài liệu trước khi chạy.

## Mục tiêu và lý do
**Hiện trạng FG VDC** theo config 18/11 (chi tiết ở [[VDC-VNPT]] mục FortiGate) [TL]:
- FortiOS: header ghi nhánh 5.4 (`5.04-FW-build1117-170210`), còn x21 ghi 5.6.6. Cả hai nhánh đều hết hỗ trợ. Version thật chưa có CLI.
- SSL-VPN bật trên `wan1`, public 221.132.28.186:10443 qua NAT của RNET-01. Nguồn chỉ nhận IP Việt Nam.
- web-mode bật ở portal mặc định; tunnel-mode bật ở 21 portal; 71 policy từ `ssl.root`.
- 22 nhóm VPN xác thực qua RADIUS_2FA. 1 user local đang bật, không 2FA.
- 2 admin, không trusthost, không 2FA.

**Đánh giá theo advisory** (bảng đầy đủ ở runbook mục 0):

| CVE | Nếu là 5.4.4 (header config) | Nếu là 5.6.6 (x21) | Ghi chú |
|---|---|---|---|
| CVE-2018-13379 (lộ credential) | Ngoài dải (5.4.6–5.4.12) | **Trong dải** (5.6.3–5.6.7) | Workaround duy nhất: tắt SSL-VPN. Đã từng thuộc dải thì phải reset mật khẩu |
| CVE-2018-13382 (đổi mật khẩu user local) | **Trong dải** (5.4.1–5.4.10) | **Trong dải** (5.6.0–5.6.8) | Chỉ ảnh hưởng user local: user ở authentication-rule 20 |
| CVE-2022-42475 (RCE trước xác thực) | **Trong dải** (5.4 "all versions") | **Trong dải** (5.6 "all versions") | Đã bị khai thác thực tế. Nhánh 5.x không có bản vá |
| CVE-2023-27997, CVE-2024-21762 | Advisory không đánh giá 5.x | như cột trái | [SL] Không thể coi là an toàn |

**Mục tiêu:**
1. Loại bỏ ngay, hoặc thu hẹp, bề mặt tấn công SSL-VPN của FG chạy 5.x.
2. Nếu credential có thể đã lộ: đổi mật khẩu và bật MFA.
3. Có lộ trình rời nhánh 5.x.

**Trạng thái đích:** không còn SSL-VPN chạy FortiOS 5.x mở ra Internet; remote access đi qua thiết bị đã vá; mọi tài khoản VPN có MFA.

## Phạm vi ảnh hưởng
- **Hệ thống:** [[VDC-VNPT]]: FG VDC (HA A-P `BASE-IDCVNPT`), RNET-01 VDC, AD basebs.com, RADIUS_2FA.
- **Phụ thuộc quan trọng** [TL config 18/11; [[FHN02]] route `10.69.68.0/24 VSG.VPN`]:
  - SSL-VPN VDC là cổng vào quản trị của gần như mọi DC: pool 10.69.68.0/24 → policy 272 → IPsec hub RNET-01 → FSG1 / FDCHN / FSG2 / HN Office.
  - Chính Đăng dùng VPN này (10.69.68.8).
  - → C4 làm mất truy cập từ xa của cả đội nếu chưa có đường thay thế.
- **Người dùng VPN:**
  - Nhóm nội bộ: Admin, AdminLocal, Ops, DevOps, Development, Implement, Support, Integration, SI, Accountant, Sale, Presale, R&D, Design, Tester, VSEC.
  - Nhóm khách: Daikin, Savills, Kerry, VCredit, Sony, NTT, VJA.
  - User local của GJOY.
- **Gián đoạn theo change:**

| Change | Gián đoạn | Mức rủi ro |
|---|---|---|
| C1 | User local GJOY mất VPN | Thấp |
| C2 | Không, trừ người đang dùng web-mode | Thấp |
| C3 | User ngoài allowlist mất VPN | TB |
| C4a | **Mọi** kết nối SSL-VPN qua Internet ngừng | **Cao** |
| C4b | Như C4a, và xoá cấu hình SSL-VPN | **Cao** |
| C5 | Người dùng phải đổi mật khẩu; admin FG có thể tự khoá nếu đặt trusthost sai | TB–Cao |

- **Thông báo:**
  - Nội bộ (toàn bộ user VPN) và khách có VPN (Daikin, Savills, GJOY…): trước C1, C4a, C5.
  - Quản lý: quyết định C6 (chi phí).
  - Claude chỉ soạn nháp thông báo; Đăng tự gửi.

## Điều kiện tiên quyết
- [ ] C0 xong, kết quả ghi vào "Kết quả thực tế" và [[VDC-VNPT]]
- [ ] Backup config FG VDC mới nhất (C0.2), lưu ngoài git và ngoài vault (kho mã hoá)
- [ ] **Trước C4a:** có đường quản trị dự phòng khi mất SSL-VPN. Ví dụ: người tại DC, jump host trong mạng nội bộ vào bằng kênh khác, hoặc VPN trên thiết bị đã vá (C6, phương án C). Chưa có thì **không** chạy C4a, trừ khi có IOC và Đăng chấp nhận mất truy cập
- [ ] [TL x21] Không có console server. Mọi bước phải có người vào được thiết bị bằng đường khác nếu bị khoá
- [ ] Đã thông báo cho người bị ảnh hưởng của từng Cx
- [ ] Người hỗ trợ standby: ____

## C0. Tiền kiểm (chỉ đọc, không cần DUYỆT)
| # | Lệnh / việc | Mục đích, kết quả cần ghi |
|---|---|---|
| C0.1 | Mục 2.1 và 2.2 của [[fortigate-sslvpn-cve-check]] trên FG VDC | Version thật; trạng thái SSL-VPN; crashlog sslvpnd; admin / user lạ; log VPN / system |
| C0.2 | GUI: menu admin (góc phải) → Configuration → Backup. Hoặc `execute backup config tftp <file> <tftp_ip>` | File backup mới; lưu ngoài vault; ghi tên file và giờ |
| C0.3 | RNET-01 VDC: `show running-config \| include 10443` và `show ip nat translations \| include 10443` | Dòng NAT chính xác → biến `<NAT_LINE_10443>` cho C4a |
| C0.4 | FG: `show vpn ssl settings` (lấy tên user ở authentication-rule 20); `show firewall policy 484`; `show firewall policy 312` | Biến `<LOCAL_USER_R20>` cho C1; xác nhận 2 policy này chỉ dùng user đó |
| C0.5 | FG: `get vpn ssl monitor` và log VPN (lọc phiên web) | Có ai dùng web-mode không (cho C2) |
| C0.6 | FG: `show user group "VPNgrp-Admin"`, lặp lại cho từng nhóm VPNgrp-* | Tên nhóm AD được ánh xạ → danh sách user cho C5.1 |
| C0.7 | Đăng thử đăng nhập VPN với mật khẩu đúng nhưng **không** nhập OTP | Phải bị từ chối. Nếu vẫn vào được thì MFA không bắt buộc → báo lại, cập nhật C5 |

**Điều kiện dừng / chuyển khẩn cấp:**
- C0.1 thấy crash sslvpnd "signal 11", admin / user / policy lạ, hoặc đăng nhập bất thường → **coi là sự cố**.
- Khi đó: giữ nguyên log, mở RCA (`rca-tracer`), đề nghị Đăng duyệt C4a ngay (chấp nhận mất VPN tạm thời).

## C1. Khoá user local ở authentication-rule 20 (CVE-2018-13382). Duyệt: "DUYỆT CR-SSLVPN-C1"
- Rủi ro Thấp. Ảnh hưởng: user GJOY mất VPN; policy 484 và 312 không còn người dùng.
- Trước khi làm: báo đầu mối GJOY ([[open-questions]] #70). Phương án thay thế: cấp tài khoản qua RADIUS_2FA (yêu cầu riêng).

| # | Lệnh | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 1.1 | `config user local` → `edit "<LOCAL_USER_R20>"` → `set status disable` → `next` → `end` | `show user local "<LOCAL_USER_R20>" \| grep status` ra `set status disable`. `diagnose sys ha checksum cluster`: 2 máy khớp | `config user local` → `edit "<LOCAL_USER_R20>"` → `set status enable` → `next` → `end` |
| 1.2 | Nếu user đang có phiên: lấy index bằng `get vpn ssl monitor`, rồi `execute vpn sslvpn del-tunnel <index>` [KTC: cú pháp 5.x, thử `?`] | `get vpn ssl monitor` không còn phiên của user này | Không cần |
| 1.3 | Không đổi gì, chỉ kiểm | `show user local \| grep -f "set status disable"` đủ 4 user (2 của VPNgrp-AdminLocal, 1 user cũ, 1 user rule 20) | — |

## C2. Tắt web-mode ở portal mặc định (giảm bề mặt, KHÔNG phải workaround). Duyệt: "DUYỆT CR-SSLVPN-C2"
- **Giá trị thấp.** Fortinet ghi tắt web-mode không phải workaround (FG-IR-24-015). CVE-2018-13379 và CVE-2022-42475 vẫn khai thác được khi tunnel-mode bật.
- C2 chỉ bỏ các lỗi riêng của web-mode, và để user đăng nhập mà không khớp rule nào thì không có quyền gì.
- Chỉ làm khi C0.5 cho thấy không ai cần web-mode.

| # | Lệnh | Verify | Rollback |
|---|---|---|---|
| 2.1 | `config vpn ssl settings` → `set default-portal "No-Access-Portal"` → `end` | `show vpn ssl settings \| grep default-portal` ra `"No-Access-Portal"` | `config vpn ssl settings` → `set default-portal "web-access"` → `end` |
| 2.2 | `config vpn ssl web portal` → `edit "web-access"` → `set web-mode disable` → `next` → `end`. [KTC] Nếu 5.x không cho lưu portal không bật mode nào: `abort`, giữ nguyên `web-access` (sau 2.1 portal này không còn được dùng) | `show vpn ssl web portal \| grep -f web-mode` chỉ còn `No-Access-Portal` (portal không bookmark, `display-connection-tools disable`). 1 user nhóm Admin vẫn kết nối FortiClient bình thường. HA checksum khớp | `config vpn ssl web portal` → `edit "web-access"` → `set web-mode enable` → `next` → `end` |

## C3. Thu hẹp nguồn SSL-VPN theo allowlist (tạm thời, nếu khả thi). Duyệt: "DUYỆT CR-SSLVPN-C3"
- Hiện tại `source-address "all-Vietnam"`. [KTC] GeoIP có thể đã cũ vì hết FortiGuard. Kẻ tấn công dùng IP Việt Nam vẫn vào được.
- Chỉ làm khi liệt kê được IP public cố định của **mọi** người cần VPN (văn phòng, IP tĩnh của admin, khách). Nếu phần lớn dùng IP động thì bỏ C3 và dựa vào C4.

| # | Lệnh | Verify | Rollback |
|---|---|---|---|
| 3.1 | Tạo address cho từng IP: `config firewall address` → `edit "SSLVPN-SRC-<ten>_<IP>"` → `set subnet <IP> 255.255.255.255` → `set comment "CR-SSLVPN-C3 allowlist"` → `next` → `end`. Rồi `config firewall addrgrp` → `edit "GRP-SSLVPN-SRC-ALLOW"` → `set member <cac address tren>` → `next` → `end` | `show firewall addrgrp "GRP-SSLVPN-SRC-ALLOW"` | Xoá group, rồi xoá từng address |
| 3.2 | `config vpn ssl settings` → `set source-address "GRP-SSLVPN-SRC-ALLOW"` → `end` | Từ IP trong danh sách kết nối được. Từ IP khác (4G) không kết nối được. HA checksum khớp | `config vpn ssl settings` → `set source-address "all-Vietnam"` → `end` |

## C4. Cắt SSL-VPN khỏi Internet (cách xử lý duy nhất mà hãng đưa ra)
### C4a. Gỡ port-forward 10443 trên RNET-01 VDC. Duyệt: "DUYỆT CR-SSLVPN-C4a"
- **Ít xâm lấn nhất:** không đụng FG; rollback chỉ là thêm lại một dòng.
- Ảnh hưởng: toàn bộ SSL-VPN qua Internet ngừng (kể cả Đăng và các khách Daikin, Savills, GJOY). IPsec hub trên RNET-01 và các NAT khác (.187:443, .188) không đổi.
- Điều kiện: đã có đường quản trị dự phòng; đã thông báo. Ngoại lệ: có IOC thì Đăng có thể duyệt chạy ngay.

| # | Lệnh (Cisco IOS XE) | Verify | Rollback |
|---|---|---|---|
| 4a.1 | `configure terminal` → `no <NAT_LINE_10443>` → `end`. [KTC] Nếu IOS hỏi có xoá child entries của dòng này không: trả lời `yes` (chỉ xoá translation của chính dòng này). **Cấm** `clear ip nat translation *` và `clear ip nat translation forced` | `show running-config \| include 10443` trống. `show crypto session brief`: các tunnel hub vẫn UP như trước. Từ mạng ngoài (4G Việt Nam): `Test-NetConnection 221.132.28.186 -Port 10443` ra `TcpTestSucceeded : False` | `configure terminal` → `<NAT_LINE_10443>` → `end` |
| 4a.2 | Verify xong mới chạy `write memory` | `show startup-config \| include 10443` trống | Thêm lại dòng như rollback 4a.1, rồi `write memory` |

### C4b. Tắt hẳn SSL-VPN trên FG theo advisory. Duyệt: "DUYỆT CR-SSLVPN-C4b"
- Chỉ làm khi remote access đã chuyển hẳn sang phương án khác (C6-C) và Đăng quyết định bỏ SSL-VPN trên FG VDC.
- **Thao tác phá huỷ:** purge 18 authentication-rule, gỡ 71 policy `ssl.root`.
- Rollback bằng cách dán lại cấu hình đã trích từ backup C0.2. **Không** restore cả file, vì FG sẽ reboot (R-024).

| # | Lệnh | Verify | Rollback |
|---|---|---|---|
| 4b.0 | Từ backup C0.2, trích nguyên khối `config vpn ssl settings` và 71 policy `ssl.root` (giữ thứ tự) ra file rollback ngoài vault; ghi danh sách policy ID | File rollback mở được, đủ 71 policy | — |
| 4b.1 | `config vpn ssl settings` → `config authentication-rule` → `purge` → `end` → `end` | `show vpn ssl settings` không còn authentication-rule | Dán lại khối `config vpn ssl settings` từ file 4b.0 |
| 4b.2 | Bước a: `config firewall policy` → `edit <id>` → `set status disable` → `next` (lặp cho từng policy trong danh sách) → `end`, rồi chạy 4b.3. Bước b, chỉ khi 4b.3 báo `ssl.root` còn được tham chiếu: `config firewall policy` → `delete <id>` (từng policy) → `end` [KTC] | Bước a: các policy trong danh sách ở trạng thái disable. Bước b: `show firewall policy \| grep -c ssl.root` = 0 | Bước a: `set status enable` lại từng policy. Bước b: dán lại 71 policy từ file 4b.0, rồi `move` về đúng thứ tự cũ |
| 4b.3 | `config vpn ssl settings` → `unset source-interface` → `end` | `show full-configuration vpn ssl settings \| grep source-interface` không còn interface; `get vpn ssl monitor` trống; [KTC] `diagnose sys tcpsock \| grep 10443` không còn socket LISTEN. HA checksum khớp | `config vpn ssl settings` → `set source-interface "wan1"` → `end`, rồi rollback 4b.2 và 4b.1 |

## C5. Đổi mật khẩu và MFA. Duyệt từng mục: "DUYỆT CR-SSLVPN-C5.1", "DUYỆT CR-SSLVPN-C5.2"
**Phạm vi phụ thuộc kết quả C0:**

| Tình huống | Phạm vi |
|---|---|
| Version thuộc dải CVE-2018-13379 (5.6.3–5.6.7 hoặc 5.4.6–5.4.12), **hoặc** có IOC | **Toàn bộ** user VPN (AD), user local, 2 admin FG. Thêm các secret trong config FG: RADIUS shared secret, tài khoản bind LDAP, PSK IPsec, SNMP community, mật khẩu HA. Lý do: lỗi này đọc được file hệ thống; [KTC] secret dạng ENC trên 5.x giải được bằng key cố định (CVE-2019-6693) |
| Ngoài dải CVE-2018-13379, không có IOC | Tối thiểu: user local (hoặc khoá ở C1) và 2 admin FG. Reset AD toàn bộ: Đăng quyết định; nên làm nếu C0.7 cho thấy MFA không bắt buộc |

**C5.1 Đổi mật khẩu AD của user VPN**
- Lấy danh sách (chỉ đọc), làm cho từng nhóm AD có được ở C0.6, lưu danh sách ngoài vault:
  ```powershell
  Get-ADGroupMember -Identity "<AD_GROUP>" -Recursive | Get-ADUser -Properties pwdLastSet,LastLogonDate,Enabled | Select-Object SamAccountName,Enabled,@{n='pwdLastSet';e={[datetime]::FromFileTime($_.pwdLastSet)}},LastLogonDate
  ```
- Phải có trước một kênh đổi mật khẩu không đi qua VPN. [KTC] VPN qua RADIUS thường không cho đổi mật khẩu lúc đăng nhập.
- Lệnh: `Set-ADUser -Identity <sam> -ChangePasswordAtLogon $true`, chạy cho từng user trong danh sách đã chốt. Không áp cho service account (xử lý riêng). User đã nghỉ hoặc không còn dùng thì disable (danh sách riêng, Đăng duyệt).
- Verify: hết hạn đổi, `Get-ADUser <sam> -Properties pwdLastSet` có pwdLastSet ≥ ngày thực hiện. Báo cáo danh sách user chưa đổi.
- Rollback: `Set-ADUser -Identity <sam> -ChangePasswordAtLogon $false`, chỉ cho user chưa đổi. Mật khẩu đã đổi thì không hoàn tác.

**C5.2 Admin FG**
- **Đổi mật khẩu:** Đăng tự đổi (GUI / CLI). Claude không nhập mật khẩu.
- **Giới hạn nơi quản trị (trusthost):**
  ```
  config system admin
      edit "<ADMIN>"
          set trusthost1 10.169.110.0 255.255.255.0
          set trusthost2 10.169.249.0 255.255.255.0
          set trusthost3 <IP_JUMP_HOST> 255.255.255.255
      next
  end
  ```
  - Rủi ro tự khoá: chạy từ phiên có IP nằm trong trusthost. Giữ 1 phiên cũ mở; thử đăng nhập bằng phiên mới rồi mới đóng phiên cũ.
  - Verify: đăng nhập được từ IP trong danh sách; `show system admin "<ADMIN>" | grep trusthost`.
  - Rollback (từ phiên còn mở): `config system admin` → `edit "<ADMIN>"` → `unset trusthost1` → `unset trusthost2` → `unset trusthost3` → `next` → `end`.
- **2FA cho admin:**
  - FG đang có 2 FortiToken chưa gán [SL: 2 token FortiToken Mobile miễn phí kèm máy].
  - [KTC] Kích hoạt token cần FG ra được FortiGuard, và gửi mã kích hoạt cần cấu hình email. Thử trên 1 admin trước. Chốt cách làm rồi mới đưa lệnh vào CR.

**C5.3 MFA cho VPN:** làm theo kết quả C0.7. Nếu RADIUS_2FA không bắt OTP với mọi user thì cần CR riêng trên RADIUS server ([[open-questions]] #68).

**C5.4 Secret trong config** (chỉ ở tình huống 1): mỗi loại là một CR con riêng, vì phải đổi đồng thời ở 2 đầu (FG và RADIUS, AD, peer IPsec, PRTG). Chưa soạn lệnh.

## C6. Lộ trình rời FortiOS 5.x (kế hoạch, chưa có lệnh; giao `si-architect` và `pm-planner`)
**Dữ kiện:**
- CVE-2022-42475 không có bản vá trên 5.x; hãng yêu cầu chuyển sang nhánh có bản vá.
- Đích tối thiểu để ra khỏi dải của 3 advisory SSL-VPN đã đọc: 7.4.3, 7.2.7 hoặc 7.0.14 trở lên [SL: suy từ dải ảnh hưởng]. Trước khi chọn bản: rà các advisory mới hơn và chọn bản GA mới nhất của nhánh.
- FG-201E chạy được nhánh 7.4: FG-201E "Connect247-Main" đang chạy 7.4 build 2573 [TL: header backup ngày 14/11]. Nhánh cao nhất FG-201E hỗ trợ: tra release notes [KTC].
- Từ 5.4 / 5.6 phải nâng qua nhiều bước (6.0 → 6.2 → 6.4 → 7.0 → 7.2 → 7.4). Mỗi bước có reboot và chuyển đổi config. Tra Fortinet Upgrade Path Tool [KTC].
- Tải firmware cần hợp đồng FortiCare còn hiệu lực ([[open-questions]] #69). Mua hoặc gia hạn do Đăng / quản lý quyết định; Claude không mua.
- Rủi ro đi kèm:
  - Uptime FG VDC chưa biết (FG FHN1 là 2.969 ngày, R-024).
  - Không có console server.
  - Session pickup ở VDC chưa rõ (FHN1 / FHN2 đang tắt, R-023).
  - 39 policy ALL (R-009).

**Phương án:**

| | Mô tả | Ưu | Nhược |
|---|---|---|---|
| A | Nâng tại chỗ cặp HA VDC, từng bước | Không cần phần cứng mới | Nhiều cửa sổ, nhiều lần reboot, chuyển đổi config qua nhiều nhánh; cần FortiCare và người tại DC |
| B | Dựng sạch FortiOS 7.4.x (thiết bị mới hoặc cặp hiện tại sau khi format), chuyển config bằng FortiConverter kèm rà policy, rồi cutover | Cấu hình sạch, dọn được 39 policy ALL, ít bước chuyển đổi | Cần ngân sách / license; dựng lại cấu hình; cutover lớn |
| C | Tạm thời chuyển remote access sang thiết bị đã vá (FortiGate 7.4.x / 7.6.x sẵn có, hoặc thiết bị mới), sau đó chạy C4b trên FG VDC | Giảm rủi ro ngay, không phải chờ nâng cả cụm | Phải thiết kế lại đường VPN → IPsec hub; phần còn lại của FG VDC vẫn chạy 5.x |

**Đề xuất [SL]:** làm C (kèm C4a) càng sớm càng tốt. Sau đó chọn A hoặc B theo ngân sách và câu trả lời #67, #69.

## Thứ tự đề xuất
1. C0 ngay (chỉ đọc).
2. C1 (rủi ro thấp), sau khi báo đầu mối GJOY.
3. Chuẩn bị đường truy cập thay thế (C6-C), rồi C4a. Nếu có IOC thì làm C4a khẩn cấp.
4. C5 theo bảng phạm vi.
5. C2, C3: tuỳ chọn.
6. C6: lập kế hoạch và trình quản lý.

## Phê duyệt
| Change | Người duyệt | Thời điểm duyệt | Ghi chú |
|---|---|---|---|
| C1 | | | |
| C2 | | | |
| C3 | | | |
| C4a | | | |
| C4b | | | |
| C5.1 | | | |
| C5.2 | | | |

## Kết quả thực tế
_(chưa thực hiện)_

## Việc còn mở
- C0: Đăng chạy runbook. Kết quả quyết định CVE-2018-13379 có áp dụng không, và phạm vi C5.
- Biến chưa có: `<LOCAL_USER_R20>`, `<NAT_LINE_10443>`, `<AD_GROUP>`, `<ADMIN>`, `<IP_JUMP_HOST>`, danh sách allowlist cho C3.
- Đường quản trị dự phòng trước C4a.
- FortiCare / ngân sách ([[open-questions]] #69); thiết bị "Connect247-Main" (#67).
- FHN1 / FHN2 / SMB / FW-LAB: nếu runbook cho thấy SSL-VPN bật và mở ra Internet thì cập nhật CR này (xin duyệt lại) hoặc lập CR riêng.
