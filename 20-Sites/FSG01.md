---
type: site
status: unverified
updated: 2026-12-09
tags: [site, fpt, hcm, basebs]
---
# FSG01 — FPT Tân Thuận DC4 (HCM)

Thuộc [[FDC-FPT]]. Báo cáo tổng: [[BaseBS-Infra-Master-Overview]] §3.2. IP chi tiết: [[BaseBS-Infra-Master-Overview-Appendix-IP]] mục B.

## Thông tin site
| Mục | Giá trị | Nguồn |
|---|---|---|
| Mã site | FSG01 (vCenter gọi "FPTDC"; tài liệu cũ gọi "FDC HCM", "FPT IDC HCM", "SG02") | [2N] x11 StorageLogin + x05 + BG |
| Rack | FDC-TanThuan-DC4-C5, DC4-C6 | [2N] x13 rack + BG_Maintain |
| Môi trường | (1) **FPTDC** legacy: HDSS / PCCE1 / Avaya / CTI, 10.0.3–4.x, 10.138.139/173/180.x. (2) **SG02** Cluster01: 10.138.110.x | [2N] x01 + x11 |
| WAN | Router 877 Internet 192.168.3.1 (PPPoE VNPT theo x05); Router MPLS 2911 **10.127.109.2** (DeviceList ghi .129.2); C8200 ×2, 3845 ×2 | [2N] BG + rack / [1N] x05 |
| Metro khách hàng | ExtSW Po40 MetroFPT (VLAN 2621–2630: Novaland, DongA, KLB, NCB, TPBank, VRB, BVB-FCIbot), Po42 MetroViettel (3127 Daikin), cùng nhiều leased line VNPT | [1N] x05 + x03 |
| Nguồn A/B | Chưa có dữ liệu | — |

## Network
| Thiết bị | Model | IP | Ghi chú | Nhãn |
|---|---|---|---|---|
| FDC.FW01/02 | Palo Alto PA-3020 HA A/P, PAN-OS 7.0, hết subscription | 10.0.4.31 / .32 | Perimeter FDC; có cáp trên BE/DMZ/Ext switch | [2N] x14 + x03 + BG + x21 |
| CLD.FW01/02 (?) | FortiGate 201E (rack C5 U17/U18) | BG ghi serial và IP **trùng với FW02 PVB** (10.199.249.91) | Vai trò và chủ sở hữu chưa rõ (K33) | [SL] |
| ExtSW | C9300-24T stack | 192.168.4.1 | | [2N] |
| BE SW / DMZ SW | C3850 stack | 10.0.4.21 / 10.0.4.22 | | [2N] |
| VoiceGW | C3900 ×2 10.138.139.51 / .52; C8200 10.138.173.56, 10.138.70.11; Avaya G450 ×6 10.138.173.x | | | [2N] |
| SAN SW | Brocade / Connectrix 300 | 10.0.4.100 / .97 | | [2N] |

## VLAN
- Có ID: 2 DMZ, 3 PCCE, 4 Untrust, 8 BE-MGT (10.0.3.252), 10 Backend, 20 DMZ/External-MGT, 26 CLD-WAN-FPT, 36 ASA-PaloAlto, 71 FPT-WAN, 104 Mgmt, 110 DMZ-MGT, 3491 BVB-SIP.
- Gateway FDCHCM-Prod ghi x.x.x.254.
- Nhãn [1N] x03/x05/x18: chưa có running-config.

## ESXi / vCenter
| Host | Model | ESXi | Cluster / vCenter | VM (22/11) |
|---|---|---|---|---|
| 10.138.139.2 / .3 | UCS C240 M4SX | 5.5 | PCCE1 / 10.0.3.50 | 9 + 9, **không có FC** (local disk) |
| 10.0.3.186 (esx21) | UCS C240 M4S | 5.5 | BACKEND | 53 |
| 10.0.3.188 | R650xs | 6.5 | BACKEND | 38 |
| 10.0.3.178 | R650xs | 6.5 | DMZ | 55 |
| 10.138.110.21 / .22 / .23 | R660xs ×2, R650xs | 7.0.3 | SG02 Cluster01 / vcsa.sg02basebs.com 10.138.110.10 | 32 / 37 / 30 (live 25/11) |

Nguồn: [2N] x01 (PowerCLI live) + x11. Host .186/.188 đặt ở rack DC4-C6 [1N BG].

## Storage
| Array | IP | Raw | Nhãn |
|---|---|---|---|
| VNXe3200 #1 | 10.0.4.11 | ≈ 32 TB | [2N] |
| VNXe3200 #2 ("VNXe2", lỗi ngày 11/11) | 10.0.4.12 | ≈ 25 TB | [2N] |
| Unity380XT | 10.0.4.10 | ≈ 91 TB; FAST Cache 2 SSD "không nhận". 2 SSD này mang P/N 005053269, là mã hợp lệ trong bảng Dell (D4-2SFX-400), nên nghi lỗi do chính ổ. Hỏng 1 ổ 1.8TB ở slot 9 (08/2024) ([[2026-12-03-review-de-xuat-spare-disk-SAN]]) | [2N] / [1N] x14 |

## Vị trí U thiết bị voice (sơ đồ rack-layout.xlsx Đăng gửi 2026-11-30)
Sơ đồ vẽ mỗi thiết bị voice cao 1U, nhưng chiều cao thật có thể lớn hơn (C3900 / G450 theo datasheet thường 2–3U) → cần FPT xác nhận khi báo U chính xác.

| Rack | U | Nhãn trên sơ đồ | Suy ra | Nhãn |
|---|---|---|---|---|
| DC4-C6 | U23 | VOICE-GW-01_10.138.139.5… | C3900 VGW01 10.138.139.51 (PCCE1 / E1) | [1N] sơ đồ + DeviceList (IP bị cắt chữ) |
| DC4-C6 | U2 | NET.VOICEGW.02_10.138.13… | C3900 VGW02 10.138.139.52 (PCCE1 / E1) | [SL] IP bị cắt chữ |
| DC4-C5 | U28 | b1-gw2-10-138-173-81 | Avaya G450 (b1-gw2) | [1N] |
| DC4-C5 | U26 | 10.138.173.81 | Avaya G450 / gateway cùng IP .81 (trùng nhãn với U28?) | [1N] |
| DC4-C5 | U11 | VOICE-GW-03_10.138.173.5… | C8200 10.138.173.56 (SIP) | [2N] sơ đồ + BG |
| DC4-C5 | U10 | VOICE-GW-04_10.138.70.11 | C8200 10.138.70.11 (SIP) | [2N] sơ đồ + BG |

Patton-HDF1/HDF2 (có trên port map ExtSW) **không xuất hiện** trên sơ đồ C5/C6.

**2026-11-30 — anh Phong xác nhận (Webex):** E1 của [[HD-SAISON]] cắm trên **Avaya G450** (FPT chỉ còn 1 con, IP .81 hoặc .75), chiếm **3U**. Khớp với sơ đồ: DC4-C5 **U26–U28** (nhãn U28 b1-gw2-10-138-173-81, U26 10.138.173.81). IP .75 không có trên sơ đồ → nhiều khả năng là .81 [SL].

## Khách hàng / dịch vụ
- **[[HD-SAISON]]**: FDCHCM-Prod (Asterisk 173.112/.165, LCM, Nginx, Calabrio); SG02 HDS_Cn247s standby.
- **[[VIKKI-NCB]]**: PCCE1 / Avaya / CTI.
- NTT: uCRM 173.125–127.
- TPBank, KienLongBank, Novaland, VRB, Bảo Việt Bank, Daikin, Amway, InSee, VNTEL, VCCB… qua leased line.
- Backup: 10.138.180.199/.200 (FDC.NAS01), smb.sg02basebs.com.
- Nguồn: [1N] x18 + x08 + x05.

## Sự cố
- [[2026-11-11-FPTDC-host186-LUN-loss]]

## Rủi ro
- ESXi 5.5 trên PCCE1 và .186; PA-3020 EOL / PAN-OS 7.0.
- VNXe3200 năm 2015, linh kiện hiếm.
- 2 vCenter trong cùng 1 site.
- Backup cùng site.
- Xem [[risk-register]] R-004, R-005, R-008, R-010.

## Cần xác minh
- CLD.FW / CLD.RNET là gì (SG02 hay SG03)? FG trong rack C5 có trùng serial với FW02 PVB không? (K13, K33)
- **2026-12-01 (rà CVE-2018-13379):** nếu CLD.FW là FortiGate đang chạy thì cần lấy `get system status` và trạng thái SSL-VPN theo [[fortigate-sslvpn-cve-check]] ([[open-questions]] #66). PA-3020 (PAN-OS 7.0) không thuộc nhóm CVE FortiOS; nếu có GlobalProtect mở ra Internet thì phải rà riêng.
- Router 877 dùng PPPoE VNPT hay FPT? Public IP của FSG01 là gì? (chưa có bảng Domain cho FSG01)
- Rack C6 có "VNPT-CORE-SW-01/02" và "LIGHTSMART": đây là thiết bị carrier hay của BaseBS?
- Ai đã đổi uplink vSwitch trên host .186? (K27)

## Live vSphere 2026-11-25
Nguồn: [[2026-11-25-vsphere-health-FSG-FHN]] (vSphere Client UI, read-only).

**vCenter FPTDC 10.0.3.50**
- 6.5.0 b5973321 (bản 2017), SSO domain `VCenterBASE`. 5 host, 164 VM (111 bật / 53 tắt), 23 datastore.
- 3 cluster BACKEND / DMZ / PCCE1 đều **HA OFF, DRS OFF**. Cụm DMZ chỉ có **1 host (.178, 55 VM)**.
- ESXi: .139.2 / .139.3 **5.5.0 b1746018** (uptime 3,668 / 3,190 ngày); .186 **5.5.0 b2068190**; .178 / .188 6.5.0 b19092475.
- NTP: .178 / .188 tắt NTP, lệch ≈ +7 / −8 phút. .186 và PCCE1 chạy NTP (10.0.3.47, 10.0.3.39).
- Alarm:
  - VNXe2_BE_07 88% và BE_04 85% (Critical).
  - .139.2 **Network uplink redundancy lost** từ 26/08/2026, đã bị ack 12/11.
  - "Expired vCenter Server license" từ 2018 (đã ack).
- Không có datastore nào của VNXe3200 #1. Datastore **Unity_DAE01_Backup02 dùng chung với vCenter SG02**.

**vCenter SG02 10.138.110.10**
- 7.0.3 b22837322. Cluster01: 3 host ESXi 7.0.3 b24411414, 99 VM. **HA OFF, DRS OFF, EVC Disabled**. RAM 65%. NTP OK.
- **SG03 (10.148.x) chạy trên Cluster01 này** (AD / PKI SG03, PROD Cn247, CUCM, Expressway, Calabrio, Recording). Cùng cluster còn có chính VM vCenter (`Infra_VCSA`, đang ở .22), HDSS (HDS_*), BASE_Ketoan, Guacamole.
- .22 reboot đêm 12/11 (uptime 13 ngày), vCenter SG02 bật lại khoảng 09:51 → xem [[2026-11-11-FPTDC-host186-LUN-loss]].
- Datastore: Unity_DAE01_Backup02 25 TB (53%), Unity_DAE01_Backup03 17 TB (49%), cùng 3 local.

## PCCE1 Finesse (CLI 2026-12-09)
Nguồn: log CLI Đăng gửi, chi tiết ở [[2026-12-09-finesse02-PCCE1-gadget-failed-to-load]].
- finesse01.pccebasebs.com 10.138.139.16 (primary), finesse02.pccebasebs.com 10.138.139.36 (secondary). Finesse 11.5.1.10000-66, mỗi VM 4 vCPU / 10 GB RAM / 146 GB.
- CA nội bộ: `pccebasebs-PCCE-AD-CA` (máy PCCE-AD). Cert tomcat của 2 node hết hạn 2026-12-20 21:36:41 ([[risk-register]] R-047).
- **PCCE-AD (khảo sát 09/12):** DC duy nhất của `pccebasebs.com`, Windows Server 2012 R2. AD CS **Stand-alone Root CA**, KSP RSA SHA256; cert CA D3BAFC48… hết hạn **2026-12-20 21:36:41**, đã gia hạn dùng lại key năm 2021. **09/12/2026 17:14 gia hạn lần 2 (dùng lại key): cert CA mới 2CF98411… hạn 2036-12-09**, SKI E4258F04B473AAB68E4C3232565F9896447D4B48. Cert con 5 năm. PDC chạy đồng hồ nội bộ. Cert còn hiệu lực trên: finesse01/02, cuic01, cucmpub, cucmsub1, cucmsub2, 10.138.139.81, labyengaocrm. Kế hoạch: [[2026-12-09-pcce1-rootca-renew]], [[2026-12-09-pcce1-reissue-certs]].
- NTP cấu hình: finesse01 → 10.138.139.254 (không trả lời), finesse02 → finesse01 (R-048).
- **IP các node PCCE1 (Đăng cho biết 09/12 17:28):** CUCM .18 / .19 / .39, CUIC .20 / .40, Finesse .16 / .36 (dải 10.138.139.x). Cert (`show cert list own`): CUCM 3 node dùng toàn bộ cert tự ký; CUIC .20 = **cuic01** (tomcat do CA cấp, hết hạn 2026-12-20); CUIC .40 = **cuic02** (tomcat và ipsec do CA cấp năm 2017, **đã hết hạn từ 2021-12-20**); Finesse .36 có tomcat do CA cấp. CUCM .18 báo `DNS unreachable`. CUIC 11.5.1.10000-86, co-resident Live Data + IdS, cuic01 là Publisher; **chưa cài ES nào**, báo cáo chỉ chạy trên Firefox bản cũ (R-052).
- Team trên Finesse (ảnh cfadmin 2026-12-09, danh sách đang cuộn nên có thể còn thiếu): Novaland_Test_CRM 5009, PhuLong 5008, PLSL 5010, VCCB 5005, VIKKI 5021, VIKKI_Interrnal 5025, VIKKI_UAT 5024, VRB 5006, YenGao 5004. VIKKI_Interrnal không bật "Override System Default" nên dùng layout mặc định của hệ thống. Các team khác chưa kiểm.
- Unified CCE Administration 11.5.1.0.0.1246; có department DAB và `DAB_Agent_Desk_Settings`.
