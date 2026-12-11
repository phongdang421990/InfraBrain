---
type: incident
status: investigating
severity: P3
start: "khoảng 2 tuần trước 11/12 (theo Quang, chưa có mốc chính xác)"
end:
customer: "Nội bộ BaseBS (user SSL-VPN VDC)"
systems: ["FG VDC FG201E4Q17901640 10.169.249.90", "RNET-01 VDC 10.169.10.99", "RADIUS_2FA 10.169.120.26", "AD basebs.com 10.169.120.20"]
updated: 2026-12-11
tags: [incident, vpn, sslvpn, vdc, net-warden]
---
# SSL-VPN VDC rớt định kỳ (60–90 phút, nhiều user, nặng hơn buổi chiều)

## Tóm tắt điều hành
- Nhiều user SSL-VPN VDC bị rớt sau khoảng 60–90 phút, nặng hơn buổi chiều. Tín (Tin Nguyen) đang kiểm; Tín nói khác với vụ QuangBA báo 10/12.
- Có **hai vụ khác nhau**: (A) anh Khôi rớt do đụng IP sau workaround `VPNAdmin` / ipPhone .9, đã xử lý 12:04 bằng [[2026-12-11-ad-khoi-vpn-implement]] (chưa verify phía FG); (B) rớt chung nhiều user, **chưa rõ nguyên nhân**.
- Chưa có log FG, chưa có mốc giờ rớt. Bước tiếp: thu dữ liệu chỉ đọc (mục Kiểm tra) để tách nhánh "rớt đồng loạt" và "rớt từng người".

## Ảnh hưởng
- Dịch vụ: SSL-VPN VDC (221.132.28.186:10443) — cổng quản trị vào mọi DC qua policy 272.
- User báo: Khôi, Phong (60–90 phút), Tây (Tay Huynh, buổi chiều), QuangBA (10/12, Tín cho là vụ khác).
- Thời lượng: khoảng 2 tuần, gián đoạn lặp lại.

## Timeline (UTC+7)
| Thời gian | Tầng | Nguồn | Sự kiện |
|---|---|---|---|
| ~2 tuần trước | VPN | Quang, tin nhắn 11/12 (ghi trong CR Khôi) | "chạy một lúc là out" toàn công ty |
| 10/12 | VPN | Phong, Webex 11/12 11:29 | QuangBA báo vụ VPN; Tín đã kiểm, Tín nói "vụ đó khác" |
| 11/12 11:28 | VPN | Khôi, Webex | Từ đợt Quang làm workaround để vào vCenter lab, VPN rớt liên tục |
| 11/12 11:30 | VPN | Khôi, Webex | "anh bị đụng IP nên cứ rớt hoài", nhờ đổi lại, bỏ workaround |
| 11/12 11:30–11:31 | VPN | Phong, Tây | Phong: gần như 60–90 phút là rớt; Tây: rớt liên tục, nhất là buổi chiều |
| 11/12 11:55 | FG | Đăng, `diagnose firewall auth list` | 20 phiên, IP đúng dải nhóm; Admin online .8/.10/.11/.15 (.9 không online) |
| 11/12 11:27:31 | FG | log VPN | Rớt đồng loạt 6 user (2 IP public khác nhau) |
| 11/12 12:52:14 | FG | log VPN | Rớt đồng loạt 6 user |
| 11/12 12:04 | AD | Đăng, PDC | khoint: VPNAdmin → VPNImplementing, ipPhone .9 → .145 |
| 11/12 17:20 | FG | Claude | Thử truy cập FG VDC: shell không tới được 10.169.x; GUI bị chặn do cert `Fortinet_Factory` tự ký; PuTTY chỉ cho click (không gõ được) → chờ Đăng dán output K2/K3/K5 CLI |

## Phân tích
### Vụ A — anh Khôi (đụng IP)
- Workaround: khoint ∈ `VPNAdmin`, ipPhone **10.69.68.9**. IP VPN gán từ AD `ipPhone` (suy luận mạnh, [[open-questions]] #168).
- Bằng chứng [TL]: máy Đăng VPN IP **10.69.68.8**, card `Ethernet 4` có **next hop 10.69.68.9** ([[2026-12-04-ucrm-5.1.0-lab-standalone]] 05/12). Tức .9 đang được dùng làm next hop của phiên .8 → cấp .9 cho Khôi là đụng.
- [SL] Nếu FortiClient luôn dùng IP+1 làm next hop, thì **mọi cặp user có ipPhone liền kề** đều có thể đụng nhau (liên quan cả vụ B — xem H1).
- Đã đổi sang .145 (next hop .146; .144–.151 chỉ có tayh .148). Còn verify: Khôi VPN lại, `diagnose firewall auth list` thấy `10.69.68.145 khoint VPNgrp-Implement`, và hết rớt.

### Vụ B — rớt chung (giả thuyết, chưa có bằng chứng)
| # | Giả thuyết | Khớp triệu chứng | Kiểm bằng |
|---|---|---|---|
| H1 | Trùng hoặc liền kề ipPhone giữa các user (cùng IP, hoặc IP của người này là next hop của người kia). Càng đông người online (chiều) càng dễ đụng | Từng người rớt, giờ khác nhau, nặng buổi chiều | K1, K5 |
| H2 | sslvpnd crash / FG thiếu RAM (conserve mode) trên FortiOS 5.x lúc tải cao. Crash sslvpnd "signal 11" cũng là dấu hiệu IOC CVE-2022-42475 (R-036) | Mọi người rớt **cùng lúc**, nặng buổi chiều | K2 |
| H3 | HA A-P `BASE-IDCVNPT` failover / flap: SSL-VPN không giữ phiên qua failover | Mọi người rớt cùng lúc | K3 |
| H4 | WAN / NAT RNET-01 (static NAT :10443) hoặc ISP chập chờn | Mọi người rớt cùng lúc; IPsec hub có thể cũng flap | K4 |
| — | idle-timeout (8 giờ) / auth-timeout (72 giờ) | **Không khớp** 60–90 phút → loại | config 18/11 |

Câu hỏi tách nhánh quan trọng nhất: **các user rớt cùng một thời điểm hay mỗi người một giờ khác?**


## Kết quả kiểm live FG VDC (11/12 17:21–17:27, Claude qua Chrome, phiên admin do Đăng đăng nhập; chỉ GET + lệnh `get/diagnose ... read`)
**Hệ thống** [TL]: FortiOS **v5.4.4 build5968** (chốt câu #66 cho FG VDC → CVE-2018-13379 ngoài dải; CVE-2022-42475, CVE-2018-13382 trong dải). Uptime 2075 ngày. HA A-P, master FG201E4Q17901640, slave …631 đủ 2 member. RAM dùng ~57%; `diagnose vpn ssl statistics`: free 2,6/4,1 GB, SSLVPN state **normal**, peak 130 user, hiện 13.

**Crashlog** [TL]: tháng 12 không có crash sslvpnd (chỉ pyfcgid – GUI, 10/12 09:13 và 11/12 11:00). Lịch sử sslvpnd: 2021-04-08 (5 lần status 0xf = bị kill/restart) và **2023-07-09 00:10:08 crash có backtrace, status 0xb (SIGSEGV)**. Crash sslvpnd SIGSEGV là dấu hiệu IOC Fortinet nêu cho CVE-2022-42475 → cần rà theo [[fortigate-sslvpn-cve-check]] / [[2026-12-01-fortigate-vdc-sslvpn-cve]] (C0: điều kiện dừng). Không phải nguyên nhân rớt hôm nay.

**Log VPN 10/12 15:43 → 11/12 17:22** (81 trang, bỏ tunnel-stats) [TL]:
- 120 SSL tunnel-down. Thời lượng phiên lúc rớt rất khác nhau (1 s → 42.000 s) → **không phải timeout cố định** 60–90 phút.
- **2 đợt rớt đồng loạt:** 11:27:31–59 (phongth, hiepvt, khanhttq, khoint, tayh, hanntn) và 12:52:14–57 (phongth, trinhdh, khanhttq, anttt, kietct, huanvc). Mỗi đợt gồm user từ **2 IP public khác nhà mạng** (27.74.249.68 và 113.161.75.211) → không phải lỗi phía mạng người dùng.
- Cùng lúc đó vẫn **có user không rớt** (dangtp .8 từ 08:00; thuyvn .116 từ 10/12 15:43, cùng IP public 113.161.75.211 với phongth; yenth .119) và **không thấy IPsec site-to-site có tên (REE.Office, Savills…) rớt** → không giống WAN/RNET-01 đứt hay HA failover (2 trường hợp này làm rớt tất cả).
- Khôi: rớt 11:14, 11:27, 11:42 (IP .9) và **14:23, 16:35 sau khi đã sang .145** → **giả thuyết H1 "đụng IP" không đủ giải thích**; Khôi rớt chung với vụ B.
- 23 lần `ssl-login-fail` lý do `sslvpn_login_unknown_user` (phongth, tayh, hiepvt, trongdv…) — user đúng nhưng RADIUS_2FA từ chối/timeout lúc đăng nhập lại; cần xem log RADIUS 10.169.120.26.
- Sau ~17:25 trang VPN Events hiện "No matching entries" (có thể log xoay vòng; chưa rõ).

**Đánh giá lại giả thuyết:** H2 (crash sslvpnd) – loại cho hôm nay; H3 (HA) và H4 (WAN) – không khớp vì có user không rớt; H1 – yếu. **Giả thuyết mới [SL]:** lỗi/restart một tiến trình con sslvpnd (5.4.4 chạy nhiều worker, mỗi worker giữ một nhóm phiên) mà không ghi crashlog, hoặc vấn đề phía RADIUS khi re-auth. Cần: `diagnose sys top` theo dõi PID sslvpnd qua một đợt rớt, `diagnose debug application sslvpnd -1` trong cửa sổ ngắn (là debug, ảnh hưởng CPU — cần Đăng đồng ý), log RADIUS 2FA.

## Kiểm tra (chỉ đọc, Đăng hoặc Tín chạy)
**K1. AD — trùng / liền kề ipPhone (PowerShell trên PDC 10.169.120.20)**
```powershell
$u = Get-ADUser -Filter 'ipPhone -like "10.69.68.*"' -Properties ipPhone,Enabled,MemberOf |
  Select SamAccountName,Enabled,ipPhone,@{n='VPN';e={($_.MemberOf|?{$_ -match '^CN=VPN'}|%{($_ -split ',')[0] -replace 'CN='}) -join ';'}},
  @{n='Last';e={[int]($_.ipPhone -split '\.')[3]}} | Sort Last
"== Trung IP =="; $u | Group-Object ipPhone | ?{$_.Count -gt 1} | %{ $_.Group | Format-Table SamAccountName,Enabled,ipPhone,VPN -Auto }
"== Lien ke (IP+1 cua nguoi khac) =="; for($i=1;$i -lt $u.Count;$i++){ if($u[$i].Last -eq $u[$i-1].Last+1){ "{0} ({1}) <-> {2} ({3})" -f $u[$i-1].SamAccountName,$u[$i-1].ipPhone,$u[$i].SamAccountName,$u[$i].ipPhone } }
"== IP ngoai dai nhom / nhieu nhom VPN =="; $u | ?{ ($_.VPN -split ';').Count -gt 1 -or -not $_.VPN } | Format-Table SamAccountName,ipPhone,VPN -Auto
```
**K2. FG VDC — sslvpnd, tài nguyên**
```
get system status
get system performance status
diagnose sys top 2 20
diagnose debug crashlog read
diagnose vpn ssl statistics
```
(crashlog: chỉ cần các dòng có `sslvpnd`, `signal`, `conserve`, kèm giờ.)

**K3. FG VDC — HA**
```
get system ha status
diagnose sys ha history read
```
**K4. RNET-01 VDC**
```
show logging | include LINEPROTO|LINK|NAT|CRYPTO
show interfaces <WAN> | include rate|error|reset|flap
```
**K5. Log VPN trên FG (quan trọng nhất)** — GUI Log & Report → Event Log → VPN, hôm nay 08:00–17:30, lọc `action = tunnel-down`; xuất CSV (cột time, user, tunnelip, reason). Rớt cùng giây cho nhiều user → H2/H3/H4; rải rác → H1.
**Phía client (một user hay rớt, ví dụ Phong):** `ipconfig /all` và `route print -4` card FortiClient khi đang nối (xác nhận next hop = IP+1); lấy giờ rớt trong FortiClient → Logs.

## Việc còn mở
- Verify vụ A (Khôi VPN lại với .145).
- Chạy K1–K5; đối chiếu với kết quả Tín đã kiểm (hỏi Tín đã loại những gì).
- Xác nhận cách RADIUS_2FA gán IP ([[open-questions]] #168) — quyết định H1.

Liên quan: [[VDC-VNPT]], [[2026-12-11-ad-khoi-vpn-implement]], [[2026-12-01-fortigate-vdc-sslvpn-cve]], [[risk-register]].

### 17:30–17:33 — kiểm thời điểm khởi động của sslvpnd (chưa ra kết quả)
- `diagnose sys top-summary`: cột thời gian là CPU time, không phải uptime → không dùng được. Pipe vào `grep` làm lệnh lỗi (Broken pipe).
- FortiOS 5.4.4 không có `diagnose sys process pidof`; `grep` không hỗ trợ `-e`/`-E`; `fnsysctl ps` không pipe được. Widget CLI Console trên GUI không cuộn được nên không tìm thấy dòng sslvpnd.
- Thấy thêm: tiến trình `snifferd any host 10.128.133.38 and host 10.169.90.58 and (icmp or tcp port 443)` đang chạy (10.169.90.58 = VIP Cn247) — ai đó để packet capture chạy trên FG; chưa rõ của ai.
- Bước tiếp (Đăng chạy trong PuTTY, chỉ đọc): `fnsysctl ps` → ghi các PID `/bin/sslvpnd`; rồi `fnsysctl ls -l /proc/<PID>` cho từng PID [KTC: thời gian của thư mục /proc/<PID> ≈ lúc tiến trình khởi động]. PID nào khởi động sau 12:52 hôm nay → worker sslvpnd đã restart.

### 17:34 — `fnsysctl ps` (Đăng chạy, PuTTY)
- Chỉ **một** tiến trình `/bin/sslvpnd` (PID 7015), cùng `info_sslvpnd` 15484. Các daemon khởi động cùng lúc boot có PID liền nhau 15456–15512 → sslvpnd đã được khởi động lại sau boot (PID đã quay vòng; PID thấp không cho biết thời điểm). Chưa có thời điểm: chạy `fnsysctl ls -l /proc/7015`.
- **Giả thuyết "một tiến trình con sslvpnd chết" bị loại:** chỉ có 1 tiến trình, nếu nó restart thì mọi user rớt, nhưng 11:27 và 12:52 vẫn có user không rớt.
- Giả thuyết còn lại [SL]: **mạng phía VDC chập chờn ngắn** (mất gói / nghẽn vài chục giây ở wan1 – RNET-01 – ISP). FortiClient đang truyền dữ liệu sẽ hết keepalive và ngắt; phiên đang rảnh và IPsec S2S (DPD) có thể trụ qua được. Hợp với "buổi chiều nặng hơn" (tải cao). Kiểm: PRTG VDC (ping/băng thông WAN quanh 11:27, 12:52), RNET-01 (`show interfaces` lỗi/drop, `show processes cpu history`, `show logging`), FG `diagnose hardware deviceinfo nic wan1` (lỗi/drop).

### 17:37 — /proc sslvpnd, wan1 FG, RNET-01 (Đăng chạy, dán output)
- FG `fnsysctl ls -l /proc/7015`: file `cmdline` mang ngày 2024-06-27 → sslvpnd chạy liên tục ít nhất từ 27/06/2024 [SL: thời gian file /proc ≈ lần đầu được đọc]. **Không restart gần đây** — khớp việc chỉ một phần user rớt.
- FG `diagnose hardware deviceinfo nic wan1`: up 1000/Full, Host Tx dropped 126 (tổng từ lúc boot, không đáng kể). wan1 không có vấn đề.
- RNET-01 `show logging` (buffer chỉ 4 KB, khoảng 25 dòng gần nhất, có 8 dòng bị rate-limit): **không có link up/down**, không có gì quanh 11:27 và 12:52. Có:
  - `%CERM_DP-4-DP_RX_BW_LIMIT: Maximum Rx Bandwidth limit of 85000 Kbps reached for Crypto functionality with securityk9 technology package license` — 10/12 07:29–08:59 (6 lần), 11/12 07:41. **Router đang bị giới hạn mã hoá 85 Mbps do license**; vượt ngưỡng thì gói IPsec bị bỏ → user VPN đi qua IPsec hub (policy 272 → FSG1/FSG2/FDCHN/HN Office) bị chậm/đứt luồng. Chưa thấy trùng giờ 11:27/12:52.
  - `%IPSEC-3-REPLAY_ERROR` từ peer 113.161.71.83 (10/12, 11/12 13:51, 14:16).
  - IKE aggressive mode / malformed từ IP Internet lạ (scanner) — nhiễu.
- RNET-01 CPU: 10–30% (60 s / 60 phút / 72 giờ) → không phải CPU.
- Còn thiếu: `show platform hardware throughput level` (giới hạn throughput toàn router theo license — nếu bị chặn thì giờ cao điểm mất gói cho cả SSL-VPN), `show interfaces` của cổng WAN (drops/rate), `show platform hardware qfp active statistics drop`.
- 17:40 RNET-01: `show platform hardware throughput level` = **500000 kb/s** (giới hạn tổng 500 Mbps, đủ) → loại giả thuyết router bị chặn throughput tổng. WAN = **Gi0/0/1 221.132.28.186**, LAN = Gi0/0/0 10.169.10.99; 8 Tunnel (120,170,180,182,183,190,200,2968) đều up/up. `show platform hardware qfp active statistics drop` không in gì (nhiều khả năng không có drop; chưa chắc). Còn chờ: `show interfaces GigabitEthernet0/0/1` (rate/drops/errors).
- 17:41 RNET-01 `show interfaces Gi0/0/1`: 0 input/output errors, 0 CRC, 1 interface reset; input queue 0/375, **16704 drops** (hàng đợi xử lý bằng CPU, chủ yếu lưu lượng tới chính router như IKE/quét — không phải luồng NAT SSL-VPN đi qua data plane [KTC]); **total output drops 3889**; tải lúc 17:41: vào 5,5 Mbps / ra 0,9 Mbps. Chưa biết bộ đếm tính từ lúc nào (cần dòng "Last clearing of show interface counters") nên không gắn được với 11:27/12:52.
- **Kết luận tạm 17:41:** thiết bị BaseBS tại VDC (FG wan1, sslvpnd, RNET-01 CPU/throughput/interface) không thấy lỗi khớp 2 đợt rớt. Nghi vấn còn lại: (1) đường VNPT phía trên Gi0/0/1 mất gói ngắn; (2) RADIUS_2FA khi đăng nhập lại. Cần dữ liệu theo thời gian: PRTG hoặc ping liên tục, log RADIUS.
