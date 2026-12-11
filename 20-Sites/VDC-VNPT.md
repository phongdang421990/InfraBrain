---
type: site
status: unverified
updated: 2026-12-03
tags: [site, vnpt, hcm, basebs]
---
# VDC / VNPT — Tân Thuận HCM (rack BX17)

[VAULT] Data Center thuộc phạm vi tiếp nhận hạ tầng của BaseBS.

Site duy nhất có **review live** (CLI / config / vCenter 18–21/11/2026). Báo cáo tổng: [[BaseBS-Infra-Master-Overview]] §2.2, §3.1. IP chi tiết: [[BaseBS-Infra-Master-Overview-Appendix-IP]] mục A. Không thuộc phạm vi Managed Service của FPT. Liên quan: [[FDC-FPT]].

## Thông tin site
| Mục | Giá trị | Nguồn |
|---|---|---|
| Mã | VDC / VSG01 (x05 ghi "Viettel Data Center" là **sai**) | [2N] |
| Rack | VDC-TanThuan-BX17 (42U) | [2N] x13 + x14 |
| Internet | FTTH VNPT 221.132.28.184/29, GW .185. Default route ưu tiên của FG đi qua 10.169.10.100 "FPT Gateway" (thiết bị chưa rõ) | [2N] / [1N] |
| Public | .186 RNET-01 (SSL-VPN :10443 → FG; IPsec hub); .187:443 → VJA proxy; .188 UDP 500/4500, :9443 PRTG | [2N] x06 |
| IPsec hub | RNET-01 tunnel tới FSG2.R1 210.245.72.172, FHN1.R1 103.35.64.45, FHN1.R2, FHN2.R1, FSG1.PA, CLD.R2, HN Office, VinBD | [1N] x06 CLI, khớp x21 |
| MPLS khách hàng | RNET-02: CMC / FPT cho [[Eximbank]], [[VietBank]]; ExtSW Po24 METRO.VNPT, Po26 METRO.FPT (**chỉ còn 1 member**) | [2N] |

## Network
| Thiết bị | Model | IP mgmt | Ghi chú | Nhãn |
|---|---|---|---|---|
| RNET-01 | ISR4431-SEC | 10.169.10.99 (inside); WAN .186 | NAT, IPsec | [2N] |
| RNET-02 | ISR | 10.169.110.8; .30.234 | MPLS, IP SLA 196 (1215 lần đổi trạng thái) | [1N]. DeviceList ghi 10.169.10.101 |
| FortiGate 01 / 02 | FG-201E HA A-P (BASE-IDCVNPT) | 10.169.249.90 / .91 | 315 policy (39 policy service ALL), 154 route, 3 VIP; port WAN của FW02 notconnect | [2N] |
| ExternalSW | 3650-24TS stack | 10.169.20.234 | | [2N] |
| InternalSW | 3650-48TS stack, IOS XE 03.06.06E, uptime ~9 năm | 10.169.110.20 | Trunk 1–4094, NTP off, OutDiscards | [2N] |
| VoiceGW 01–03 | ISR4331-V | 10.169.70.11–13 | | [2N] |
| SAN SW | DS-300B | 10.169.110.5 / .6 | | [2N] |

## VLAN (gateway .1 trên FortiGate)
20 FW-External · 30 RNET-NAT · 70 DMZ / VoiceGW · 90 PUBLIC · 110 MGT · 120 SYS · 181 Ibox · 182 A.CCX · 183 B.CCX · 184 CN247 · 185 LCM · 186 SonyApp · 187 uCRM · 188 Database · 189 WFM · 190 Interaction · 249 MGT-FW. [2N x06]

## ESXi / vCenter
- vCenter vcsa.basebs.com 10.169.110.12, 6.7. 8 host / **107 VM** [2N].
- AppSvr Cluster: .122 (UCS M4S), .123 / .124 (R640), .125 (R660xs). HA on, DRS off, 94 VM. ~~Cert của host .123 hết hạn 31/10/2026~~ → **đã renew 20/11/2026, hiệu lực đến 17/03/2030** [Live 2026-11-24].
- CCX: .21 / .22 (UCS M4S2, ESXi 6.0), .23 / .24 (BE7M-M5, 6.5). Local disk.
- **Live 2026-11-24** ([[2026-11-24-vsphere-health-VDC]]):
  - vCenter 6.7.0 build 24323669; 8 / 8 host Connected; 107 VM.
  - **.123 "Reboot Required"** (uptime 1536 ngày).
  - **Host CCX chạy standalone, không có vSphere HA** (folder A-CCX / B-CCX, không phải cluster). Uptime .21 / .22 / .23 / .24 = 3000 / 3350 / 2706 / 1275 ngày.
  - AppSvr: master HA là .122; RAM .124 = 73%.
  - Alarm 84% của Unity380_Datastore1 **đã bị ack từ trước**, nên không hiện trong All Issues. [Live]
  - **NTP: chỉ .21 / .22 / .23 đồng bộ.** .24, .122, .123: service Stopped. .124, .125: NTP client Disabled. **.125 lệch khoảng +8 giờ**, các host còn lại lệch 6–22 phút. [Live]
  - Build ESXi trong AppSvr: .122 6.0.0 b5050593, .123 6.0.0 b10719132, .124 6.0.0 b13635687, .125 **6.7.0** b20497097. **EVC Disabled**, cluster trộn 3 đời CPU. HA: host isolation và APD/PDL đều Disabled. [Live]
  - VM **B-CUCMPUB 10.169.183.22 (CUCM 12.0 Publisher nhóm B) đang chạy CPU ~100%**. [Live]
  - Network: 18 Standard port group, không có vDS; port group CCX đặt tên trùng lặp (`A-CCX-vlan182` / `A.CCX-VLAN182`). [Live]

## Storage
- Unity350F 10.169.110.9 (≈ 16 TB SSD).
- Unity380 10.169.110.10 (≈ 77 TB): Datastore1 **84%**, Datastore2 58%, Cust_LUN-01, Infra_LUN-01.
  - S/N CKM01212005591 (2021): RAID5 13×1.8 TB + RAID6 9×6 TB + cache 2×400 GB [2N x14].
  - **Hỏng 5 ổ 1.8TB từ 08/2024** (slot 8, 10, 7, 0, 14; riêng 11/2026 hỏng 2 ổ). Tất cả đã thay bằng spare P/N 005053154 [1N sheet x14 online, tab DiskSpared 30/11/2026].
  - Sheet ghi P/N ổ gốc là 005053362, cần đọc lại trên Unisphere. Rủi ro RAID5: [[risk-register]] R-046. Chi tiết: [[2026-12-03-review-de-xuat-spare-disk-SAN]].
- QNAP iSCSI ×2 ở trạng thái Dead.
- Nhãn [2N].

## Khách hàng / dịch vụ
- [[VietBank]] (+ "BVbank"), [[Eximbank]], [[VietJet]] (proxy 10.169.90.60).
- Sony / Hoa Sao, CFC, GHN, Kerry, LaviFood, JioHealth, Savills, Daikin, Vietcredit, Amway, REE (VPN văn phòng).
- Connect247: LB cn247-lb01 10.169.90.56 (+ .57), VIP .58 → CTI **10.169.182.91 / .92** (object FG `Ibox_App01/02`, VLAN A.CCX), TCP 8300–8302. [Live CLI 09/12: policy 470 "Proxy to CTI-App"; FG không có object nào cho 10.169.184.91/.92 → ghi chú cũ "184" là sai.]
- PRTG 10.169.120.52; syslog .120.51.
- Backup: 10.169.120.6 hoặc .9 (K31).
- Nguồn: [2N] x06 + x08 + x18.

## FortiGate: FortiOS và SSL-VPN (rà CVE-2018-13379, 2026-12-01)
Nguồn:
- File export config FG VDC `FG201E4Q17901640_20261118_0845.conf`: EV01 của báo cáo x06, lưu ngoài vault (thư mục Downloads của Đăng). Ngày 01/12 chỉ đọc header và các khối SSL-VPN / log / user / HA, đã che secret.
- x06 sheet `11_VIP_NAT` dòng 9; x21.
- Cách kiểm và lệnh: [[fortigate-sslvpn-cve-check]].

| Mục | Giá trị | Nguồn / mức xác minh |
|---|---|---|
| FortiOS | Header config ghi `FG201E-5.04-FW-build1117-170210`, tức nhánh **5.4** ([KTC] build 1117 = 5.4.4). Dòng `#buildno=5968` không khớp build 1117 (bất thường). Cú pháp HA `set ha-mgmt-interface "mgmt"` là kiểu 5.4 [KTC] | Config 18/11. **Chưa xác minh bằng CLI** |
| | x21 ghi FortiOS 5.6.6 cho mọi FG → **mâu thuẫn** với config | x21 (lời khai chung) |
| SSL-VPN | **Bật** trên `wan1` (10.169.10.110), port mặc định (10443, khớp NAT). `source-address "all-Vietnam"` (geography VN). Cert `Fortinet_Factory`. idle-timeout 8 giờ, auth-timeout 72 giờ | Config 18/11 |
| Public | RNET-01 static NAT 221.132.28.186:10443 → 10.169.10.110:10443. Đang được dùng: VPN của Đăng 10.69.68.8; dev hiepvt 27/11 | x06 (EV02, RNET-01 CLI 18/11); [[2026-11-27-rule-693-vpn-hiepvt-labdb]] |
| Portal | web-mode bật ở `web-access` (đang là **default-portal**) và `No-Access-Portal`. tunnel-mode bật ở 21 portal. 18 authentication-rule | Config 18/11 |
| Policy | 71 / 315 policy có srcintf `ssl.root` (gồm nhóm Admin → MGT firewall/ESXi, policy 272 VPN → các DC khác qua IPsec hub) | Config 18/11 |
| Xác thực | 22 nhóm VPNgrp-* đi qua RADIUS `RADIUS_2FA` 10.169.120.26 (secondary **172.23.90.145, thuộc dải LAB FSG02**). Có khai báo LDAP `DC_10.169.120.20`, nhưng không nhóm VPN nào dùng trực tiếp. 4 user local: 3 disable; **1 đang bật**, gán thẳng ở authentication-rule 20 (portal tunnel-access-GJOY), không 2FA. VPNgrp-AdminLocal gồm 2 user local, đều disable. 2 FortiToken chưa gán ([SL] 2 token miễn phí kèm máy) | Config 18/11 |
| Quản trị | 2 admin, không trusthost, không 2FA. `wan1` chỉ allowaccess ping, snmp. Không có local-in-policy | Config 18/11 |
| Log | Disk bật; syslog tới 10.169.120.51:30000 | Config 18/11 |
| Kết luận CVE | **CVE-2018-13379: chưa kết luận.** 5.4.4 nằm ngoài dải (5.4.6–5.4.12); nếu thực tế là 5.6.6 thì nằm trong dải. **CVE-2022-42475** (Fortinet ghi 5.4 / 5.6 "all versions", RCE trước xác thực, đã bị khai thác) và **CVE-2018-13382** (có 1 user local đang bật): **thuộc dải dù là 5.4 hay 5.6** → [[risk-register]] R-036, CR nháp [[2026-12-01-fortigate-vdc-sslvpn-cve]] | Advisory Fortinet + config 18/11 |
| Còn thiếu | `get system status`, `diagnose debug crashlog read`, log VPN / system, `show running-config \| include 10443` trên RNET-01 | Đăng chạy theo runbook ([[open-questions]] #66) |

Kết quả CLI (Đăng chạy, điền theo mẫu ở mục 4 của runbook):
- _(chưa có)_

## SSL-VPN: nhóm nội bộ ↔ nhóm AD ↔ dải IP (config 18/11, chưa đối chiếu live)
Portal nội bộ đều cấp IP từ `VPN-BaseBS_10.69.68.0/24`; policy riêng dùng dải con theo nhóm (cách gán IP: [[open-questions]] #168).

| Nhóm FG | Match group (AD/RADIUS) | Dải IP (object) |
|---|---|---|
| VPNgrp-Admin | VPNAdmin | 10.69.68.8–15 |
| VPNgrp-Ops | VPNTechTeam | 10.69.68.16–31 |
| VPNgrp-Development | VPNDevelopment | 10.69.68.32–63 |
| VPNgrp-Presale | VPNPresale | 10.69.68.64–79 |
| VPNgrp-Integration | VPNIntegration | 10.69.68.80–95 |
| VPNgrp-SI | VPNSI | 10.69.68.96–103 |
| VPNgrp-Accountant | VPNAccountant | 10.69.68.112–127 |
| VPNgrp-DevOps | VPNDevOps | 10.69.68.128–135 |
| VPNgrp-Tester | VPNTester | 10.69.68.136–143 |
| **VPNgrp-Implement (team triển khai)** | **VPNImplementing** | **10.69.68.144–151** |
| VPNgrp-R&D | VPNR&D | 10.69.68.152–159 |
| VPNgrp-Sale | VPNSale | 10.69.68.160–175 |
| VPNgrp-Support | VPNSupport | 10.69.68.176–191 |
| VPNgrp-Design | VPNDesign | 10.69.68.192–199 |

Nguồn: file config FG VDC 18/11, khối `user group`, `vpn ssl settings`, `firewall address`, `firewall policy` (đọc 11/12). Policy riêng của team triển khai: [[2026-12-11-ad-khoi-vpn-implement]].

## Rủi ro
Xem [[risk-register]]: chứng chỉ ESXi hết hạn, ESXi 6.0 / vCenter 6.7, datastore 84%, Po26 suy giảm, 39 policy ALL, NAT 2 tầng, SSL-VPN public, **SSL-VPN trên FortiOS 5.x hết hỗ trợ (R-036)**.

## Cần xác minh
- **`get system status` FG VDC** (version thật: config 18/11 ghi 5.4, x21 ghi 5.6.6) và crashlog sslvpnd ([[fortigate-sslvpn-cve-check]]).
- Live `get system ha status`; IP mgmt FG02.
- Thiết bị 10.169.10.100 "FPT Gateway" là gì?
- Model RNET-02, và .10.101 có còn dùng không (K10)?
- Export VM 1:1 (ExportList.csv).
- Share backup .6 hay .9 (K31).
