---
type: site
status: unverified
updated: 2026-12-11
tags: [site, fpt, hanoi, basebs, pcce3]
---
# FHN01 — FPT Duy Tân, Hà Nội (rack CG3-i5)

Thuộc [[FDC-FPT]]. Báo cáo tổng: [[BaseBS-Infra-Master-Overview]] §3.4. IP chi tiết: [[BaseBS-Infra-Master-Overview-Appendix-IP]] mục D.

## Thông tin site
| Mục | Giá trị | Nguồn |
|---|---|---|
| Mã | FHN01 / "FDC HN01" / FDCHN | [2N] |
| Rack | FDC-DuyTan-CGY-CG3-i5 (47U) | [2N] x13 + BG |
| Public | FHN1.R1 103.35.64.45 (peer IPsec VDC); NAT 103.35.64.46/.47 qua loopback A-CCX 10.179.11.101/.102 | [2N] x06 + x18 |
| Metro | ExtSW Po24 MetroFPT: VLAN 1009 TPBank, 1010 Vinacis, 1018 MBAL, 1082 HDSS. Port: Lotte P2P/Metro, **VietinBank Metro VNPT (main) / FPT (backup)**, FPT iVoice-HDSS | [1N] x05 |

## Network
| Thiết bị | Model | IP | Nhãn |
|---|---|---|---|
| RNET-01 / 02 | ISR4331-SEC (BG) / ISR4431-SEC (DeviceList) | 10.179.10.99 / **.102** (BG) hoặc .101 (DeviceList) | [1N] mâu thuẫn K11 |
| FortiGate 01 / 02 | FG-201E (serial …18901932 / …18903181) | 10.179.249.90 / .91 | [2N] |
| ExtSW | 2× C3850-24T-E | 10.179.20.234 | [2N] |
| IntSW | 2× C3850-48T-S stack | 10.179.110.20 | [2N] |
| VoiceGW | ISR4331-V 10.179.70.11 / .12; PCCE3-VGW-01/02 (ISR4331, chưa có IP); 172.31.70.11 | | [2N] |
| SAN SW | DS-300B / D6500 | 10.179.110.5 / .6 | [2N] |

Default route của ExtSW → FW 10.179.20.123 [1N x05].

## ESXi / vCenter
vCenter 10.179.110.10 [1N]. ESXi 6.5 [2N x11 + BG + rack].

**Live 2026-11-24** (vCenter UI, read-only, xem [[2026-11-24-ket-noi-FHN01-FHN02-app-db]]):
- vcsa.ccxbasebs.com **6.5.0 b24045034**, datacenter FDCHN, **9 host / 201 VM**.
- Tổng: RAM 1.69 / 2.58 TB (66%), storage 69.96 / 91.21 TB (77%), CPU 12%.
- **A-App Cluster (6 host .21–.26): vSphere HA OFF, DRS OFF, EVC Disabled.** Host chết thì VM không tự khởi động lại. RAM 70% (1.48 / 2.12 TB), storage 83%. RAM từng host 62–74%.
- PCCE Cluster03: .45 (RAM 48%), .47 (43%, **Alert**). A-CCX Cluster: .53 (36%, uptime 2870 ngày).
- 🔴 **Host .47 (PCCE3-B): alarm "Host hardware fan status" CRITICAL từ 19/12/2024**, đã bị ack ngày 13/06/2025 bởi `CCXBASEBS\vinhlq`, nên đang bị ẩn.
- Datastore CRITICAL: **Cust_SAN.BK 91%** (còn 4.39 / 49.53 TB, alarm từ 12/01/2026), **Cust_SVR.01 86%** (còn 2.16 / 15 TB, alarm từ 19/11/2026). Infra_SVR.01 49%. SvrApp.0x-Local là local disk của từng host. [Live]

| Cluster | Host |
|---|---|
| A-App | .21 R660xs, .22 / .23 / .26 R640, .24 R650xs (BG ghi R660XS), .25 R650xs |
| PCCE Cluster03 | .45 PCCE3-A / .47 PCCE3-B (BE7H-M5, local disk, đĩa hỏng nhiều lần) |
| A-CCX | .53 BE7M-M5 |

## Storage
- Unity300 CKM00184201856, 10.179.110.9.
- Raw: theo StorageInfo ≈ 110 TB (có expansion 6 TB); theo DeviceList ít hơn.
- **Ổ 1.8TB hỏng liên tục:** 7 ổ từ 09/2024 đến 10/2026 (slot 4, 17, 22, 12, 2, 15, 18), khoảng 3,4 ổ/năm. Slot 12 hỏng ngày 05/03/2025 và đã được thay khoảng ngày 27/03/2025. Câu cũ "slot 12 chưa có đĩa thay" là tình trạng ngày 05/03/2025. Kho spare P/N 005051633 (D3-2S10-1800, không dùng được cho Unity 380) còn 2 ổ ngày 30/11/2026. [1N sheet x14 online, tab DiskSpared; [[2026-12-03-review-de-xuat-spare-disk-SAN]]]

## Khách hàng / dịch vụ
- **[[VietinBank]]**:
  - PCCE3 PROD và VTB UAT 172.31.245.0/24.
  - vcall / uatwebcall.
  - uCRM 172.31.185.51 / DB 90.51–53; LCM; SSO 184.53 / .54; MID / Ibox; Recording, WFM, Report.
  - Nguồn: [2N] x18 + x08.
- Connect247 standby: App 186.51 / .52, DB 90.51 / .52, Interact, Agent, LB 186.61 / .62, Voice 186.65–67, Autocall 186.71–76, Kamailio LB 184.71 / .72.
- TPBank LCM (188.51 / .52, DB 90.81–83); Lotte (Calabrio Recording, Voicegw, Asterisk).
- BASE_Central_logs 184.41, Proxy_Mgt 184.42.
- AD CN247 10.179.120.20; RemoteGW pcce3basebs.com (DB 172.31.184.56).
- Backup: 10.179.120.5 / .6 (VTB), 10.179.80.5 / .6 (TPB / Lotte / CN247).

## Rủi ro
- ESXi 6.5; Unity300 hỏng đĩa liên tục.
- PCCE3 chạy local disk, không có HA phần cứng; PCCE3 không chuyển lên cloud được (x23).
- FortiOS 5.6.6 theo x21, **chưa xác minh bằng CLI** (xem mục FortiGate FHN1 bên dưới; R-024, R-036).

## Cần xác minh
- Model và IP RNET-02 (K11, K10).
- ~~Mạng PCCE3 172.31.x có FW / router riêng không.~~ **Đã trả lời 2026-11-24:** gateway 172.31.x là FortiGate External-Primary (xem mục Network live).
- "MetroNet PVB ↔ Duy Tân" trong [[VietinBank]]: BaseBS khai với FPT là "chỉ có VPN site-to-site" (x21).

## Network live (CLI Đăng chạy, 2026-11-24)
Nguồn: `show ip interface brief`, `show vlan brief`, `show running-config | include ip route`, `show ip arp vlan 20` trên FHN1.ExtSW; `show system interface`, `get system ha status` trên FortiGate. Inventory x05 sai nhiều chỗ → **lấy mục này làm nguồn chuẩn**.

### FHN1.ExtSW (2× C3850-24T stack)
| Interface | IP | Vai trò |
|---|---|---|
| Vlan20 (FW-EXT) | 10.179.20.234/24 | Quản trị + next-hop tới FortiGate 10.179.20.123 |
| Vlan1009 / 1010 / 1018 / 1082 | 172.16.251.157 / 10.179.252.17 / 172.16.86.30 / 192.168.100.51 | Metro FPT: TPBank / Vinacis / MBAL / HDSS |
| Gi1/0/13 / Gi2/0/13 (routed) | 10.252.19.174 / 10.252.19.170 | Lotte FPT (track 351, peer .173) / Lotte VNPT (peer .169, AD 10) |
| Gi2/0/16 / Gi1/0/16 / Gi1/0/17 (routed) | 192.168.5.246 / 192.168.9.101 / 192.168.253.109 | VietinBank VNPT main / FPT backup / Intercom |
| Tunnel57 | 172.16.252.77 | TPBank FPT (peer .78, track 356) |
| Tunnel59 / 63 / 65 | 5.5.5.2 / 5.5.5.6 / 5.5.5.30 | VietinBank FPT (peer .1, track 353, AD 10) / VNPT (peer .5, track 354, AD 1) / Intercom (peer .29, AD 20) |
| Tunnel67 | 10.179.252.25 | Nami voicebot (192.168.25.0/24 → .26) |
| **Gi1/0/6 (routed, shutdown)** | **10.179.255.5/30** | Không description, chưa rõ mục đích. **Không dùng lại** |
- Default route → 10.179.20.123 (FortiGate). Route nội bộ 10.179.70/90/110/120/182/184–188/200 và 172.31.251/253 → FortiGate.
- VLAN: 10 Internet (Gi1/0/11–12, Gi2/0/11–12 → RNET), 20 FW-EXT, 31 VTY (Gi1/0/18), 32 FPTiVoice-HDSS (Gi1/0/19), 70 DMZ, 90 CCX-LAB, 270 PCCE3-VGW, 1009/1010/1018/1082.
- Port trống (VLAN 1, notconnect): Gi1/0/7–10, 14, 20–23; Gi2/0/5–10, 14, 15, 18–23. SFP **1000BASE-BX10-U** đã cắm ở Gi1/1/1 và Gi2/1/1 (chưa link).
- Bất thường: **Gi1/0/15 up nhưng ở VLAN 1, không cấu hình** (inventory ghi "MetroFPT-Lotte-Main"); **route backup TPBank qua VNPT trỏ 172.16.252.82 nhưng không có interface nào trong dải này** → backup có thể không hoạt động; dải 5.5.5.x là IP public của bên khác dùng cho tunnel.

### FortiGate FHN1 (External-Primary / External-Backup, FG-201E)
- HA A-P OK: FG201ETK18901932 (Primary) + FG201ETK18903181, in-sync, heartbeat `ha` + `port10`. **Cluster uptime 2,969 ngày (từ 15/12/2018)**. **`ses_pickup: disable`**.
- `mgmt` 10.179.249.90; `wan1` 10.179.10.110; MGT (VLAN 110) 10.179.110.1; FW-External (VLAN 20) 10.179.20.123; loopback A-CCX 10.179.11.101/.102.
- VLAN BaseBS (VLAN = octet 3): 70 DMZ, 80 Backup, 90 Database, 110 MGT, 120 SYS, 182 A.CCX, 184 DMZ-Ext, 185 UnifyCRM, 186 CN247, 187 IC, 188 LCM → gateway 10.179.X.1.
- **VLAN VietinBank (VLAN = 200 + octet 3, gateway 172.31.X.1)**: 245 PCCE3-UAT, 250 PCCE-Pri, 251 PCCE-Pub, 252 PCCE3-Pri, 253 PCCE3-Pub, 270 PCCE3-VoiceGW, 280 Interact, 281 IBox, 282 PCCE3-APP (172.31.182), 283 NAT, 284 Ext (172.31.184), **285 PCCE3-uCRM (172.31.185)**, 286 CDP, 288 LCM, 289 WFM, **290 PCCE3-DB (172.31.90)**.
- **FortiOS / SSL-VPN (rà CVE-2018-13379, 2026-12-01):**
  - Version **chưa xác minh**. x21 ghi 5.6.6. Live 24/11 chỉ có `get system ha status` và `show system interface`. Không có file export config.
  - SSL-VPN có bật không: **chưa biết**.
  - Tài liệu public inbound (x07 PUBLIC_IN, NOTES) không có port-forward SSL-VPN tới FG FHN1. 103.35.64.46 / .47 chỉ NAT tới webcall / vcall.
  - Nếu là 5.6.6 và SSL-VPN bật: thuộc dải CVE-2018-13379 và CVE-2022-42475. Ở FG VDC, config 18/11 lại ghi 5.4 nên con số 5.6.6 của x21 không đáng tin.
  - Việc cần làm: Đăng chạy [[fortigate-sslvpn-cve-check]] mục 2.1 và 2.3 trên FG FHN1 và RNET FHN1 ([[open-questions]] #66, #59). Liên quan R-024, R-036.
  - Kết quả CLI: **02/12 (Đăng chạy `get system status` trên External-Primary 10.179.249.90): FortiGate-201E v5.6.6 build1630 (GA), HA a-p master, cluster uptime 2.976 ngày, VDOM tắt, NAT mode.** Đã xác minh 5.6.6. SSL-VPN vẫn chưa kiểm. System time FG 11:21:27 trong khi lệnh chạy sau phiên SSH App01 lúc 11:31 → đồng hồ FG có thể chậm ≥10 phút [SL], cần trừ hao khi đối chiếu log.
  - Route (02/12): `192.168.7.0/24` static, distance 10 → **10.179.20.234 via FW-External** (ExtSW Vlan20). `diagnose firewall proute list`: không có policy route.

## vSphere live bổ sung (2026-11-25)
Nguồn: [[2026-11-25-vsphere-health-FSG-FHN]].
- ESXi build:
  - .21 6.5.0 b20502893 (R660xs, Gold 6442Y).
  - .22 / .23 (R640) và .24 / .25 (R650xs): 6.5.0 b17477841.
  - .26 (R640): 6.5.0 b19092475.
  - .45 / .47 / .53: 6.5.0 b8294253.
  - A-App trộn 3 đời CPU, 3 build, EVC tắt.
- **NTP:**
  - .22 Stopped và trỏ nhầm **10.189.120.20** (NTP của SMB) → ≈ +7 giờ 58 phút. Host này chạy `VTB_uCRMv5_DB01` ([[VietinBank]]) → nên sửa NTP trước go-live uCRM v5 (CR riêng, chưa soạn).
  - **.45 / .47 (PCCE3 VietinBank) Stopped → ≈ −25 / −19 phút.** → CR nháp [[2026-11-27-ntp-esxi-pcce3-fhn01]] (27/11, chờ duyệt).
  - .53 Disabled → ≈ −1 giờ.
  - .21 / .23 / .24 / .25 / .26 OK (10.179.120.20).
- VM: 201 (192 bật / 9 tắt).
  - VTB uCRM v4 DB = 172.31.90.31–.33 (bật), MidDB .90.34 tắt.
  - uCRM cũ: DB02 .90.52 tắt, DB05 .90.55 bật.
  - uCRM v5 Std: App01 .185.80 và DB01 .90.101 bật.
- Triggered alarms vẫn là 3: Cust_SVR.01, Cust_SAN.BK, quạt .47 (ack 13/06/2025).

## Storage & phần cứng live (vCenter, Unisphere, iDRAC — 2026-11-25/26)
Nguồn: vCenter (data service + datastore browser, chỉ đọc), Unisphere REST (GET), iDRAC Redfish (GET); Đăng tự đăng nhập. Kế hoạch xử lý: [Kế hoạch tối ưu storage FHN01](https://claude.ai/artifact/WLNbuaoMhh8jx6nmTyVtk9).

### Datastore dùng chung (VMFS 5, LUN thin trên Unity300)
| Datastore | Dung lượng | Đã dùng | Pool | Ghi chú |
|---|---|---|---|---|
| Cust_SVR.01 | 15.360 GiB | 13.147 GiB (85,6%) | FDCHN_POOL.01 | 58 VM; swap 582 GiB; file không thuộc VM nào 218 GiB |
| Cust_SAN.BK | 50.720 GiB | 46.223 GiB (91,1%) | FDCHN_POOL.NLSAS | 84 VM, **có production** (không chỉ backup); swap 634 GiB; Calabrio DFS01/02 2 × 15.746 GiB thick; file không thuộc VM nào 1.222 GiB |
| Infra_SVR.01 | 3.072 GiB | 1.516 GiB (49,4%) | FDCHN_POOL.01 | 11 VM; khoảng 284 GiB template / ISO không đăng ký |

### Unity300 (CKM00184201856, 10.179.110.9)
- Health OK; 40 đĩa đều OK; có đĩa chưa bind dùng làm spare (1 NL-SAS 5,5 TB, vài SAS 1,5–1,65 TB, SSD 367 GB).
- FDCHN_POOL.01 (SAS, RAID10): 18,69 TiB, trống 4,60 TiB, subscribed 98%. FDCHN_POOL.NLSAS (NL-SAS, RAID10): 53,66 TiB, trống 9,17 TiB, subscribed 95%. Không over-subscribe, nên rủi ro thật nằm ở % datastore.
- File system: Sys_VTB_NFS 750 GiB (48%; alert "filling up" ngày 23/11), Sys_VTB_SMB 300 GiB (30%), Sys_Lotte_SMB 100, Sys_TPB_NFS / SMB 50 / 50, Sys_BackupCisco 30, SFTP_RCD_HDSS 30.

### Host A-App (.21–.26)
| Host | Model / Service tag | iDRAC | RAM dùng / tổng (GB) | RAID local | Ghi chú |
|---|---|---|---|---|---|
| .21 | R660xs / FWD7B74 | .121 | 279 / 383 | H755, SSD 447 GiB | **iDRAC web treo 26/11**; cảm biến ổ đĩa và pin RAID trên vCenter vẫn xanh |
| .22 | R640 / CT8HJF3 | .122 | 182 / 256 | H730P, RAID5 3 × SSD 480 GB | vCenter hiển thị HDD vì SSD nằm sau RAID |
| .23 | R640 / GRLWJF3 | **.158** | 269 / 383 | H730P, RAID5 3 × SSD 480 GB | iDRAC là .158, không phải .123 |
| .24 | R650xs / CP9V1S3 | .124 | 240 / 383 | H755, RAID1 2 × SSD 480 GB | |
| .25 | R650xs / D69DKT3 | .125 | 284 / 383 | H755, RAID5 4 × **HDD** 2,4 TB | Chứa 31 VM UAT trên SvrApp.05 |
| .26 | R640 / 10TYRN3 | .126 | 266 / 383 | H750, RAID1 2 × SSD 480 GB | vmnic2–5 down |
- iDRAC Redfish 26/11: controller, VD, PD đều OK; SSD còn 97–100% tuổi thọ; không PD nào báo predicted failure.
- Mạng: mỗi host 4 × 1 GbE. vSwitch0 (2 uplink) chứa vmk0 dùng chung Management + vMotion (MTU 1500, không có vmk vMotion riêng).
- Multipath: mỗi host thấy 3 LUN × 4 path (2 active / 2 standby, VMW_PSP_RR), không path chết.
- Cluster: HA off, DRS off, swap placement = vmDirectory; 183 VM để inherit; 26/11 không VM nào swap / balloon.

### Phát hiện cần xử lý (chi tiết trong kế hoạch)
- Ổ đĩa trong VM đầy: VTB_Centrallog `/` 100%, VTB_Percona `/` 100%, UAT_App_Record `C:` 100%; VTB_Calabrio_DFS01 / 02 `E:` 94% / 92%; LOTTE_Calabrio `F:` 93%; PCCE3-ROGGER-A `E:` 90%; VTB_RemoteAccessDB `C:` 90%; HN01-UCCX01 `/` 90%; VTB_Calabrio_DB01 / 02 `E:` 88–89%.
- VM đang tắt: VTB_MID_App01 / 02 (2 × 200 GiB, Cust_SVR.01), VTB_uCRMv4_MidDB (300 GiB, Cust_SAN.BK), VTB_uCRM_DB02 .90.52 (400 GiB, Infra), UAT_CRM_DB02 / DB03 / Search (SvrApp.05), debian-12.8v1, Oracle-8.10_update_9_2025.
- Disk rời không gắn VM nào: `[Cust_SVR.01] VTB_Calabrio_DB02_172.31.253.92/VTB_Calabrio_DB02_172.31.253.92_2.vmdk` 200 GiB (08/2023).
- `[Cust_SAN.BK] A-CCX02/Local01, Local02`: bản copy VM UC của host A-CCX02 cũ (CUCM, Unity Connection, UCCX, Prime, IM&P, OVA / ISO), 1.146 GiB, chép ngày 2025-12-02.
  - **Live 2026-12-04 (chỉ đọc, data service vSphere Client qua Chrome):** quét 207 VM / template trên 19 datastore (đường dẫn file của disk, CD / DVD, floppy và `layoutEx.file`), **0 tham chiếu tới `A-CCX02/`**. Cust_SAN.BK chỉ được mount bởi 6 host A-App .21–.26. Ảnh Đăng gửi: file trong `Local01/Cisco Unified Communications Manager` sửa lần cuối 03/12/2025 2:38 AM. Nội dung giống bộ VM mẫu + `OVA-ISO` cài sẵn của BE7000 trên A-CCX.01 (suy luận theo tên thư mục và cỡ disk, ví dụ CUCM 115.343.360 KB ở cả 2 nơi). Chưa kiểm Host Access của LUN trên Unisphere. Đăng chốt xóa trước tiên: [[2026-12-04-xoa-thu-muc-A-CCX02-Cust_SAN.BK]].
- **Thứ tự dọn storage Đăng chốt ngày 04/12:** (1) xóa `A-CCX02` (CR-ACCX02-DEL, **xong 04/12 16:14**: Cust_SAN.BK 91,18% → 88,92%, còn 5.619,6 GiB) → (2) xóa 9 VM đang tắt, 1.459 GiB ([[2026-12-04-xoa-vm-dang-tat-FHN01]], nháp) → (3) chuyển swap ra local, 1.300 GiB ([[2026-12-04-chuyen-swap-ra-local-FHN01]], nháp) → (4) **file cài làm cuối**: ISO / image trên Cust_SAN.BK (76 GiB) và Cust_SVR.01 (17 GiB) sang Infra_SVR.01, VM mẫu BE7000 trên A-CCX local, tháo ISO khỏi CD của HN01-UCCX01.
- ⚠️ Notes (annotation) của VM `VTB_uCRM_DB02_172.31.90.52` trên vCenter chứa tài khoản và mật khẩu (phát hiện 04/12, không chép vào vault).
- **Datastore local A-CCX.01 (host .53, live 2026-12-04):**
  - Local.01: 1.010,61 / 1,62 TB dùng (còn 652,64 GB). VM đăng ký: HN01-CUCMPUB .22 (170,63 GB dùng), HN01-CUCMSUB01 .23 (182,47 GB). 5 thư mục **VM mẫu BE7000 chưa đăng ký** (disk tạo 19/11/2018, `.vmx` sửa 24/01/2019): Cisco Paging Server 80 GB, Prime Collaboration Deployment 80, Prime Collaboration Provisioning 120, CUCM 110, IM&P 2 × 80 = 550 GB. Thư mục `OVA-ISO` (App_Patches, CCX, CER, Conductor, CUCM-CUC, CUCMIMP, Expressway, PagingServer, PCD, PCP, PLM, TMS, TS, VMware…; khoảng 100 GB, suy từ phần còn lại) **có ISO đang được khai báo**: CD của CUCMPUB và CUCMSUB01 trỏ `OVA-ISO/UCSInstall_UCOS_12.5.1.14900-63.sgn.iso` (đang ngắt) → giữ thư mục này. ISO `UCSInstall_UCCX_11_6_2_UCOS_11.6.2.10000-38.sgn.iso` (5,4 GB) ở gốc.
  - Local.02: 785,07 / 1,63 TB dùng (còn 885,68 GB). VM đăng ký: HN01-UCCX01 .20 (2 × 146 GB). VM mẫu chưa đăng ký: Cisco Unified Contact Center Express 2 × 146 GB, Cisco Unity Connection 200 GB = 492 GB.
  - **HN01-UCCX01 .20 hiện ở cả Local.01 và Local.02** vì CD / DVD 1 đang **Connected** tới ISO UCCX 11.6.2 trên Local.01; toàn bộ file VM nằm ở Local.02. VM version 8, 4 vCPU, 16 GB, port group CCX-182. HN01-UCCX02 là .21 (chạy ở cụm A-App).
  - Host .53 **không mount** Infra_SVR.01 (Infra_SVR.01 chỉ mount ở .21–.26), nên ISO đặt trên Infra không gắn được cho VM Cisco.
- Snapshot "Before Upgrade" ngày 2021-10-29 trên HN01-CUCMPUB / CUCMSUB01 (133 GiB, A-CCX.01-Local.01).
- **Bẫy khi dọn:** VTB_uCRMv5_DB01 nằm trong folder `VTB_uCRMv5_App02_172.31.185.81` (VM clone rồi đổi tên). LOTTE_Calabrio nằm trong folder `DEV_Calabrio_10.179.90.33`. Không xóa folder theo tên.
- Quy mô VTB tại FHN01: 159 VM (96 PROD + 21 PCCE3 + 42 UAT), khoảng 58 TB, khoảng 1,38 TB RAM (UAT: 5 TB / 264 GB). CN247 23 VM 1,9 TB / 186 GB; Lotte 5 VM 3,4 TB; BASE 5 VM 1,9 TB; HN01 UC 5 VM 1,0 TB.
- **UAT VTB live 2026-12-01 (kiểm tra cho cài WFM UAT, anh Phong hỏi):** host .25 (R650xs, Silver 4314 64 LP, ESXi 6.5 b17477841, uptime 1445 ngày) chạy 41 VM, gồm 31 UAT và vài VM PROD (VTB_MID_DB02, CTI_App02 / DB02, Proxy02, uCRM_Redis03, VideoCall_Slave, Cn247_Agent02 / Autocall06, LOTTE_Calabrio_Recording, HN01-CUCMSUB02). CPU 8,24 / 76,61 GHz (11%), RAM 283,81 / 383,21 GB (**còn 99,41 GB**). SvrApp.05-Local.01: 4,21 / 6,54 TB, **còn 2,33 TB** (RAID5 HDD). UAT_CRM_DB02 / DB03 / Search vẫn tắt. Không có VM nào tên WFM hay dải 172.31.189 trong vCenter; UAT Calabrio là UAT_Calabrio_172.31.245.66 (10 GB RAM) [Live vCenter qua Chrome]
- **UAT VTB live 2026-12-03 (resource cho WFM UAT; Đăng yêu cầu chạy trên disk local của 1 host trống):** [Live vCenter qua Chrome + ping / PTR / TCP từ máy trạm VPN 10.69.68.8]
  - **Host:**
    - Không host nào trống hẳn: cả 9 host đều đang chạy VM.
    - .21: 28 VM, CPU 11%, RAM còn 103,9 / 382,5 GB.
    - .24: 31 VM, CPU 8%, RAM còn 143,1 / 383,2 GB.
    - **.26: 34 VM, CPU 19%, RAM còn 116,7 / 382,6 GB**, uptime 1.041 ngày.
    - RAM đã dùng ở các host còn lại: .22 71%, .23 70%, .25 74%.
  - **Datastore local:**
    - **Trống (0 VM):** SvrApp.01-Local01 trên .21 (còn 433,22 / 439 GB) và **SvrApp.06-Local.01 trên .26 (còn 433,27 / 439 GB)**. Từ 03/12 15:22, SvrApp.06-Local.01 đã có VM WFM UAT (xem dưới).
    - SvrApp.04-Local.01 trên .24 đã có dữ liệu (còn 391,73 / 439 GB).
  - **Port group:**
    - `PCCE3_UAT` (VLAN 245): nằm trên vSwitch1 của cả 6 host A-App, có 42 VM. Uplink 1000 Full: .26 là vmnic1 + vmnic7; .21 là vmnic1 + vmnic3.
    - `PCCE3-WFM` (VLAN 289): có trên 5 host, **0 VM**. Live 11/12: 5 host là .22–.26 (**.21 không có**), vẫn 0 VM. FortiGate FHN1 (Đăng chạy 11/12): interface `PCCE3-WFM` VLAN 289 trên `InternalSW`, **172.31.189.1/24**, allowaccess ping snmp → VLAN 289 = 172.31.**189**.0/24 (quy ước VLAN − 100, như 282/285).
- **NTP host A-App live 2026-12-11 10:52–10:54** (Time Configuration, chỉ đọc): .23 / .24 / .25 / .26 đúng giờ, NTP Running, server `10.179.120.20`. **.22: lệch khoảng +8 giờ** (6:51 PM lúc thực tế 10:52), NTP Service **Stopped**, server **`10.189.120.20`** (nghi gõ nhầm). Ảnh hưởng `VTB_uCRMv5_DB01_172.31.90.101` trên .22. Xem [[2026-12-11-wfm-prod-vtb-vm]].
  - **PCCE UAT:**
    - Domain UAT là **`pcce3uat.com`** (theo PTR).
    - `UAT_AWDS_172.31.245.53`: TCP 1433 mở.
    - `UAT_Finesse_172.31.245.56`: 8445 / 7443 / 5223 mở; **5222 đóng**.
    - `UAT_ADFS_172.31.245.64`: 443 không mở từ VPN.
    - `UAT_AD_172.31.245.20`: DNS và NTP có trả lời. Là `uat-ad.pcce3uat.com`, domain controller duy nhất của `pcce3uat.com` (DNS SRV, SOA, PTR, kiểm 05/12) và là máy chạy CA `pcce3uat-UAT-AD-CA` (theo CDP trong chứng chỉ Finesse). Khác với AD lab `pdc.basebs.vn` 172.17.203.20 trong vCenter lab. CA có 2 chứng chỉ trong kho Root: mới `3469BBA7…D56A` (24/02/2025–24/02/2030) và cũ `FB124797…7591` (13/12/2022–13/12/2027) (đọc trên console 05/12). VM nằm ở vCenter `vcsa.ccxbasebs.com`, folder `VTB UAT's VMs`.
    - `uat-proxysrv` .75: 443 mở.
    - IP .51 / .58 / .60 chỉ có PTR, không thấy VM tương ứng.
  - **IP trống:** khối **172.31.245.119–.129** không có VM, không có PTR, không trả lời ping. **.120 đã cấp cho WFM UAT** ngày 03/12; ARP trên FortiGate khớp MAC của VM (kiểm 04/12).
  - **ISO và template:**
    - `[Infra_SVR.01] ISO-/` có: Ubuntu 22.04.4, Debian 12.8 netinst, Oracle Linux R7U9 / R8U10, Windows, SQL Server, UCOS 14. **Không có Ubuntu 24.04 hay RHEL 9.** Kiểm lại ngày 03/12 bằng ô Search trên toàn datastore: Infra_SVR.01, Cust_SVR.01 và Cust_SAN.BK đều không có Ubuntu 24.04. File 22.04.4 khớp đúng dung lượng bản gốc (2.104.408.064 byte). Chi tiết ở [[2026-12-03-wfm-uat-vtb]] §1.3. **Lúc 14:55 ngày 03/12 đã upload thêm `ubuntu-24.04.5-live-server-amd64.iso`** (3.984.850 KB, đã kiểm SHA256 và chữ ký) cho CR-WFM-VM.
    - Template: CentOS 7 (2 bản), Windows 2016 / 2019.
    - **Template Oracle Linux 8.10 (từ 11/12/2026): `Ol8.10-update-11122026`** (vm-1101, Infra's VMs, host .22, Cust_SAN.BK Thin, 4 vCPU / 4 GB / 100 GB, `/` 96 GB, NIC PCCE3_UAT disconnected). Clone từ UAT_WFM_App01 sau `dnf update` của anh Quang, kernel 4.18.0-553.193.1.el8_10. DHCP, hostname `oracle-temp`, máy clone tự sinh machine-id và SSH host key mới. Mật khẩu root và `baseuser` giống app-01 (password manager). Đã thử deploy được. Template cũ `Ol8.10-update-12012026` đã xóa 11/12 17:15. Chi tiết: [[2026-12-11-ol8-template-moi]].
  - Kế hoạch và CR: [[2026-12-03-wfm-uat-vtb]]. Đề xuất đặt trên .26 + SvrApp.06-Local.01. CR-WFM-VM đã duyệt 03/12 13:31. Kiểm tra lại lúc 13:32–13:36: .26 còn 116,73 GB RAM, datastore còn 433,27 GB và 0 VM.
  - **VM WFM UAT** (tạo 03/12 15:22 theo CR-WFM-VM; xong bước 2–14 ngày 04/12) [Live vCenter, console và SSH; chi tiết trong CR]:
    - `UAT_WFM_172.31.245.120` (vm-1091), folder `VTB UAT's VMs`, host .26, datastore SvrApp.06-Local.01. 8 vCPU / 32 GB (shares Low), đĩa 80 + 200 GB Thin trên 2 controller PVSCSI, NIC VMXNET3 `PCCE3_UAT`, MAC `00:50:56:ad:08:47`.
    - Ubuntu 24.04.5 (kernel 6.8.0-151), hostname `uat-wfm`, IP 172.31.245.120/24, gateway .1, DNS và NTP .20. User quản trị `baseuser`.
    - `/data` 196 GB ext4 (nhãn `wfmdata`). Docker 29.10.1 và Compose v5.8.1, data-root `/data/docker`, docker0 172.19.0.1/24.
    - nftables chỉ lọc chiều vào host: SSH chỉ từ VPN 10.69.68.0/24; mở 80/443; còn lại drop.
    - SSH vào bằng key hoặc mật khẩu (Đăng chốt 04/12; CR thiết kế chỉ dùng key).
    - Snapshot `S0-OS-baseline-2026-12-04` (04/12 10:18, không memory). Giữ tới khi CR-WFM-APP xong và chạy ổn 7 ngày.
    - Còn mở: Đăng thử SSH bằng mật khẩu.
    - Ứng dụng [[WFM]]: chưa cài. Theo CR-WFM-APP [[2026-12-04-wfm-uat-vtb-app]] (nháp 04/12):
      - Docker Compose gồm HAProxy (publish 80/443), API, FE, PostgreSQL 16, Redis 7;
      - network `front` 172.19.10.0/24; network `back` 172.19.11.0/24 (internal).
  - **WFM UAT bản 2: 2 VM Oracle Linux 8.10** (11/12, CR-WFM-UAT2-VM [[2026-12-11-wfm-uat-ol8-vm]]; sizing theo tài liệu anh Thanh; bàn giao anh QuangBA) [Live vCenter + Web Console]:
    - `UAT_WFM_DB01_172.31.245.122` (vm-1098): host .25, SvrApp.05-Local.01, 8 vCPU / 32 GB (shares Low), đĩa 100 GB + **400 GB Thin chưa phân vùng** (`sdb`, anh Quang mount), NIC E1000 `PCCE3_UAT` MAC `00:50:56:ad:1e:44`. Hostname `uat-wfm-db01.pcce3uat.com`, IP 172.31.245.122/24.
    - `UAT_WFM_App01_172.31.245.121` (vm-1099): host .26, SvrApp.06-Local.01, 8 vCPU / 16 GB (shares Low), đĩa 100 GB, NIC E1000 `PCCE3_UAT` MAC `00:50:56:ad:df:c2`. Hostname `uat-wfm-app01.pcce3uat.com`, IP 172.31.245.121/24.
    - Chung: clone từ template `Ol8.10-update-12012026` (đã xóa 11/12, thay bằng `Ol8.10-update-11122026`), kernel 4.18.0-553.89.1.el8_10, `/` xfs 96 GB (LVM `ol`), swap 4 GB, SELinux Disabled, firewalld active; GW .1, DNS/NTP .20 (chrony đồng bộ `uat-ad`), TZ Asia/Ho_Chi_Minh. Root reset qua `rd.break`; root và `baseuser` (wheel) mang mật khẩu mới Đăng đặt (lưu password manager). SSH mật khẩu bật, root login bật (như template).
    - Từ `app-01` (11/12 15:55): GitLab 10.189.120.23 HTTPS 302; HDS .53:1433, Finesse .56:8445/5223, `db-01`:22 đều mở.
    - DNS UAT: A và PTR cho `uat-wfm-app01` (.121), `uat-wfm-db01` (.122) tạo 11/12 16:17 ([[2026-12-11-wfm-uat2-dns]]). `UAT_WFM_172.31.245.120` (Ubuntu, bản 1) vẫn chạy, chờ CR xoá sau khi bản mới ổn.

## Resource live 2026-12-03 (báo cáo giám đốc)
Nguồn: vSphere Client chỉ đọc, khoảng 13:55–14:05, phiên `tinn@ccxbasebs.com`. Báo cáo: [[2026-12-03-resource-HN-DuyTan-PVB]].
- **Datacenter FDCHN:** 9 host, **201 VM (không đổi)**, 19 datastore.
  - CPU 152,54 / 734,06 GHz (21%).
  - RAM 1,69 / 2,58 TB (65%), còn 916,6 GB.
  - Lưu trữ 70,0 / 91,21 TB (77%), còn 21,2 TB.
- **A-App Cluster:** 240 core.
  - CPU 122,11 / 552,52 GHz (22%).
  - RAM 1.520 / 2.171 GB (70%), còn 650,57 GB. Giữ N+1 thì còn cấp thêm khoảng 267 GB, nhưng HA vẫn OFF.
  - Lưu trữ 64,32 / 77,09 TB (83%).
- **Host CPU / RAM:**
  - .21 40% / 72%; .22 24% / 71%; .23 39% / 70%.
  - .24 7% / 62%; .25 14% / 74%; .26 16% / 69%.
  - .45 10% / 48%; .47 7% / 43% (Alert); .53 12% / 36%.
- **SAN Unity300:** tổng 67,53 TB, còn 8,03 TB (88%).
  - Cust_SAN.BK còn 4,39 / 49,53 TB (91,1%).
  - **Cust_SVR.01 còn 2,12 / 15 TB (85,9%; 25–26/11 còn 2,16 TB, tức khoảng −5,3 GB/ngày).**
  - Infra_SVR.01 còn 1,52 / 3 TB.
- **Local:**
  - SvrApp.01–.06: còn 4,74 / 9,56 TB.
  - PCCE3A/B datastore1–4: còn 6,92 / 10,86 TB.
  - A-CCX.01-Local.01 / .02: còn 1,50 / 3,25 TB.
- **Alarm mới:** `PROD_Cn247_Db01_10.179.90.51` "Virtual machine CPU usage" ([[open-questions]] #125).
- **Tìm "uCRMv5" / "Unify" / "10.199.":** chỉ có `VTB_uCRMv5_App01`, `VTB_uCRMv5_DB01` và folder `VTB uCRMv5`. Không có VM uCRMv5 Cloud nào ở Duy Tân (xem [[FHN02]]).
