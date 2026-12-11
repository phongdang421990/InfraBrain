---
type: change
status: implemented
risk: Thấp
window: giờ hành chính; khoảng 10 phút; anh Khôi phải ngắt và kết nối lại VPN
systems: ["AD basebs.com 10.169.120.20", "RADIUS_2FA 10.169.120.26", "FG VDC FG201E4Q17901640 10.169.249.90"]
updated: 2026-12-11
tags: [change, ad, vpn, sslvpn, vdc]
---
# CR-AD-KHOI-VPN-IMPLEMENT: chuyển anh Khôi (Khoi Nguyen Trong) về nhóm VPN triển khai

## Mục tiêu
- Yêu cầu: Quang Bùi Anh, Webex space 11/12 11:35: "anh Phong anh đổi anh Khôi về group triển khai đi anh. Trên con AD", trước đó Quang nói đã xong việc thì "bỏ ra chuyển về team cũ". Anh Phong thả 👍, rồi thêm Đăng vào space lúc 11:36. Đăng giao Claude lúc 11:48.
- Kết quả mong muốn: tài khoản AD của anh Khôi chỉ còn nhóm VPN của team triển khai (`VPNImplementing`), bỏ nhóm đang dùng tạm. Khi VPN, anh Khôi nhận IP trong dải `VPN-Imp_10.69.68.144-151`.

## Nhóm và dải IP team triển khai (config FG VDC 18/11, chưa đối chiếu live)
| Lớp | Giá trị |
|---|---|
| Nhóm AD / RADIUS (match group) | `VPNImplementing` |
| Nhóm FortiGate | `VPNgrp-Implement` (RADIUS `RADIUS_2FA`) |
| Authentication-rule / portal | rule 32 → `tunnel-access-Implement`; portal cấp IP từ pool chung `VPN-BaseBS_10.69.68.0` (/24) |
| **Dải IP team triển khai** | **`VPN-Imp_10.69.68.144-151`** (8 IP, comment "VDC.VPN-Implement") |
| Policy riêng (nguồn là dải Imp) | 320 → A.CCX 10.169.182.0; 408 → B.CCX 10.169.183.0; 333 → VoiceGW (DMZ); 398 → C247S/Calabrio 10.169.184.x; 394 → Calabrio/Rec DB 10.169.188.x (RDP); 412 → LCM 10.169.185.51; 422 → Cn247 VIP 10.169.90.58; 364 (RTP giữa các nhóm VPN); 381 CheckMK; 375 Kibana |
| Policy chung (nguồn /24) | 272 (→ FSG1/FSG2/FDCHN/HN Office, ALL), 343 (→ PDC, 2FA), 416 (→ uCRM nội bộ) |

**Live 11/12 ~11:55 (Đăng chạy trên FG VDC):** `show user group VPNgrp-Implement` khớp config 18/11 (match `VPNImplementing` qua RADIUS_2FA). `diagnose firewall auth list`: 20 phiên, **không có anh Khôi, không ai thuộc VPNgrp-Implement đang online**. Cả 20 IP đều nằm đúng dải con của nhóm mình (Admin .8/.10/.11/.15, Ops .23, Dev .44/.46/.53, Presale .65–.78, Accountant .116–.119, DevOps .128, Tester .141, R&D .152, Support .178), không theo thứ tự cấp từ đầu pool → củng cố giả thuyết IP gán theo user/nhóm.

Suy luận chưa xác minh: portal cấp IP từ cả /24, nhưng policy riêng chỉ nhận nguồn 144–151. Vậy IP theo nhóm nhiều khả năng do RADIUS trả về (Framed-IP, ví dụ IP tĩnh ở tab Dial-in của user AD). Nếu đúng thì **chỉ đổi nhóm là chưa đủ**: phải đổi cả IP tĩnh của anh Khôi sang một IP còn trống trong 144–151. Bước 0 kiểm điều này.

## Kết quả bước 0a (AD, Đăng chạy trên PDC 10.169.120.20 lúc ~11:59, ảnh chụp PowerShell + ADUC)
- Anh Khôi: `khoint` (Khoi Nguyen Trong). **Member Of (ADUC): Domain Users, `VPNAdmin`** (OU `basebs.com/VPNBaseOffice`). Vậy nhóm tạm (workaround) là `VPNAdmin` → `VPNgrp-Admin` (dải 10.69.68.8–15, portal Admin: Prod 10.169.0.0/16, FSG1/FSG2/FDCHN, HN Office).
- `VPNImplementing` chỉ có 1 thành viên: `tayh` (Tay Huynh; ADUC Member Of: Domain Users, VPNImplementing).
- Cột VPNGroups/StaticIP/Enabled trong output script **đều trống**, kể cả Enabled → output script không tin cậy (ADUC lại thấy VPNAdmin). Chưa kết luận được có dùng IP tĩnh Dial-in hay không: kiểm tab Dial-in của `tayh` và `khoint` trong ADUC.
- Đăng chốt nhóm đích: "implementing" (11:59); 12:01: "tayh là chung team với anh Khôi, sẽ đưa anh về nhóm của tayh".
- **12:01, ADUC tab Telephones của `tayh`: IP phone = `10.69.68.148`** (trong dải Imp 144–151). Suy luận mạnh: RADIUS_2FA đọc thuộc tính AD `ipPhone` làm Framed-IP cho VPN (không dùng Dial-in/msRADIUSFramedIPAddress). Chưa xác minh trên cấu hình RADIUS. → Phải kiểm `ipPhone` của `khoint`; nếu ngoài 144–151 thì đổi sang IP trống trong dải.

## Bước 0: khảo sát (chỉ đọc, Đăng chạy)
**0a. Trên máy có RSAT, ví dụ BASE_Infra_PDC 10.169.120.20 (PowerShell):**
```powershell
Import-Module ActiveDirectory
function IPof($v){ if($v -eq $null){return ''}; $n=[int64]$v; if($n -lt 0){$n+=4294967296}; $b=[BitConverter]::GetBytes([uint32]$n); [array]::Reverse($b); ([System.Net.IPAddress]::new($b)).ToString() }
# Tài khoản anh Khôi: nhóm VPN hiện tại + IP tĩnh RADIUS (nếu có)
Get-ADUser -Filter "Name -like '*Khoi*' -or SamAccountName -like '*khoi*'" -Properties DisplayName,MemberOf,msRADIUSFramedIPAddress,msNPAllowDialin,Enabled,LastLogonDate |
  Select SamAccountName,DisplayName,Enabled,LastLogonDate,DistinguishedName,
    @{n='VPNGroups';e={($_.MemberOf | ?{$_ -match '^CN=VPN'} | %{($_ -split ',')[0] -replace 'CN='}) -join '; '}},
    @{n='StaticIP';e={IPof $_.msRADIUSFramedIPAddress}}, msNPAllowDialin | Format-List
# Nhóm triển khai: ai đang dùng IP nào trong 144-151
Get-ADGroupMember VPNImplementing | Get-ADUser -Properties msRADIUSFramedIPAddress |
  Select SamAccountName,Name,@{n='StaticIP';e={IPof $_.msRADIUSFramedIPAddress}} | Sort StaticIP | Format-Table -Auto
```
**0b. Trên FG VDC (CLI):**
```
show user group VPNgrp-Implement
show firewall address VPN-Imp_10.69.68.144-151
get vpn ssl monitor
diagnose firewall auth list
```
(Hai lệnh cuối để xem anh Khôi đang VPN với IP nào và đang ở nhóm nào; chỉ dán phần dòng của anh Khôi.)

Gate G0: biết (1) sAMAccountName anh Khôi; (2) nhóm VPN hiện tại (nhóm "workaround" `<NHOM_CU>`); (3) có dùng IP tĩnh không; (4) IP trống `<IP_MOI>` trong 144–151. Nếu cả 8 IP đã dùng → dừng, báo anh Phong/Quang (dải triển khai đầy).

## Impact
- Chỉ ảnh hưởng một user: anh Khôi. Phiên VPN đang mở giữ quyền cũ đến khi ngắt; lần đăng nhập sau nhận nhóm và IP mới.
- Mất quyền của `<NHOM_CU>` (theo yêu cầu "bỏ ra"). Không đụng FortiGate, RADIUS, user khác.

## Lệnh (chỉ chạy sau khi Đăng gõ "DUYỆT CR-AD-KHOI-VPN-IMPLEMENT")
```powershell
$u = 'khoint'
Add-ADGroupMember -Identity VPNImplementing -Members $u
Remove-ADGroupMember -Identity VPNAdmin -Members $u -Confirm:$false
Set-ADUser $u -Replace @{ipPhone='10.69.68.145'}
Get-ADPrincipalGroupMembership $u | Select Name
Get-ADUser $u -Properties ipPhone | Select SamAccountName,ipPhone
# Chỉ khi 0a cho thấy có dùng IP tĩnh:
# Set-ADUser $u -Replace @{msRADIUSFramedIPAddress = <INT_CUA_IP_MOI>}
```
Cách tính `<INT_CUA_IP_MOI>`: `$b=([ipaddress]'<IP_MOI>').GetAddressBytes(); [array]::Reverse($b); [BitConverter]::ToInt32($b,0)`. Làm bằng GUI cũng được: ADUC → user → tab Dial-in → "Assign Static IP Addresses".

## Rollback
```powershell
Add-ADGroupMember -Identity VPNAdmin -Members $u
Remove-ADGroupMember -Identity VPNImplementing -Members $u -Confirm:$false
Set-ADUser $u -Replace @{ipPhone='10.69.68.9'}
```

## Verify
1. `Get-ADUser $u -Properties MemberOf,msRADIUSFramedIPAddress`: chỉ còn `VPNImplementing` trong các nhóm VPN; IP tĩnh (nếu có) là `<IP_MOI>`.
2. Nhờ anh Khôi ngắt và kết nối lại FortiClient. Trên FG: `diagnose firewall auth list` thấy user thuộc `VPNgrp-Implement`, IP trong 10.69.68.144–151.
3. Anh Khôi vào thử một đích của team triển khai (ví dụ A.CCX qua policy 320).
4. Nếu AD có nhiều DC, chờ replicate (hoặc `repadmin /syncall`) trước bước 2.

## Việc còn mở
- **Verify bước 2–3**: chờ anh Khôi kết nối VPN lại; FG `diagnose firewall auth list` phải thấy `10.69.68.145, khoint, VPNgrp-Implement`.
- Đối chiếu live config FG (file 18/11 có thể đã cũ).
- Cách cấp IP theo nhóm (Framed-IP từ AD hay RADIUS gán theo nhóm): [[open-questions]] #168.
- Sự cố VPN toàn công ty khoảng 2 tuần (Quang nhắc trong cùng tin nhắn; "chạy một lúc là out"): chưa có incident note.

## Nhật ký
- 2026-12-11 12:04: **Đăng tự chạy** khối lệnh trên PDC (PowerShell Administrator), không qua chữ DUYỆT với Claude. Kết quả (ảnh): `Get-ADPrincipalGroupMembership khoint` = Domain Users, VPNImplementing (đã bỏ VPNAdmin); `ipPhone` = 10.69.68.145, không lỗi. Verify bước 1 đạt. Rollback: VPNAdmin + ipPhone 10.69.68.9.
- 2026-12-11 12:03: `khoint` ipPhone = 10.69.68.9 (dải Admin .8–.15). Trong .144–.151 chỉ `tayh` dùng .148 → chọn **10.69.68.145** cho khoint. CR đủ lệnh, chờ DUYỆT.
- 2026-12-11 12:01: tayh có ipPhone 10.69.68.148 → thêm bước ipPhone vào CR; chờ ipPhone của khoint + IP trống, rồi DUYỆT.
- 2026-12-11 11:59: bước 0a: khoint đang ở VPNAdmin; VPNImplementing chỉ có tayh. CR điền lệnh, chờ DUYỆT.
- 2026-12-11 11:56: bước 0b xong (FG live, xem trên). Chờ 0a (AD).
- 2026-12-11 11:55: net-warden soạn từ config FG VDC 18/11 (file trong Downloads, chỉ đọc khối user group, vpn ssl, address, policy; không đọc secret). Chờ bước 0.

Liên quan: [[VDC-VNPT]], [[2026-11-27-rule-693-vpn-hiepvt-labdb]], [[2026-12-01-fortigate-vdc-sslvpn-cve]].
