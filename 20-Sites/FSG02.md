---
type: site
status: unverified
updated: 2026-12-05
tags: [site, fpt, hcm, basebs, smb, lab]
---
# FSG02 — FPT Tân Thuận DC7-C12 (SMB Production + LAB)

Thuộc [[FDC-FPT]]. Báo cáo tổng: [[BaseBS-Infra-Master-Overview]] §3.3. IP chi tiết: [[BaseBS-Infra-Master-Overview-Appendix-IP]] mục C.

## Thông tin site
| Mục | Giá trị | Nguồn |
|---|---|---|
| Mã site | FSG02 / "FSG2"; SMB Connect247 Production + LAB / UAT dùng chung tủ | [2N] x11 + BG + x13 |
| Rack | FPT-TanThuan-DC7-C12 | [2N] |
| WAN / public | WAN1 103.39.93.192/28 (RNET-01), WAN2 42.119.139.16/29 (RNET-02, **dùng chung với [[#SG03]]**), WAN3 43.239.148.240/29 (RNET-03, LAB/UAT). Router public "FSG2.R1" = 210.245.72.172 | [2N] x18 Domain + x06 + FPT Cloud CONF |
| Uplink | WAN-FPT, WAN-FPT-02, WAN-Viettel trên CoreSW | [1N] x05 PortMap |
| IPsec | Tunnel tới RNET-01 VDC ([[VDC-VNPT]]); FPT Cloud S2S (POC) với selector 172.23.90.0/24 và 10.189.70.0/24 | [2N] |

## Network
| Thiết bị | Model | IP | Nhãn |
|---|---|---|---|
| RNET-01/02 (/03) | ISR4331-SEC (+ ISR4331 UC, 2911) | 10.189.10.101 / .102 | [2N] model / [1N] IP; rack chỉ thấy 1 RNET |
| FortiGate | FG-201E, FortiOS 5.6.6 (x21, **chưa xác minh CLI**; xem mục FortiGate bên dưới) | DeviceList: 10.189.249.90 (×2); rack / BG: 10.189.110.1, 1 serial | [SL] **có thể chỉ 1 FG vật lý**; .110.1 nhiều khả năng là SVI |
| CoreSW | C9300-48T stack | 10.189.110.20 | [2N]. "Switch 02 10.189.110.10" trong DeviceList là sai, vì .10 là vCenter [SL] |
| VoiceGW | ISR4331-V | 10.189.70.11 / .12 (+ LAB 2911 .13) | [2N] |
| SAN SW | DS-6505B 16G | 10.189.110.5 / .6 | [2N] |
| LAB | Router 1811 / 2811 10.189.13.101; FW-LAB FG-201E 10.189.14.109 / 172.17.203.254; SW-LAB 3560G 172.17.203.203 | | [2N] / [1N] |

## VLAN (x18 Matrix)
10 WAN1 · 12 WAN2 · 70 VoiceGW · 90 DMZ (thực tế có DB) · 110 MGT · 120 SYS · 182 AppSvr · 183 DMZ-Int · 184 DMZ-Ext · 185 UnifyCRM · 186 Cn247 · 187 IC · 188 LCM. Gateway 10.189.x.1. [1N]

## ESXi / vCenter
- Prod: .21 / .22 (R740, 48c / 256 GB), .25 (R650xs). ESXi 6.5, Cluster-01. vCenter 10.189.110.10 (VI SDK, chưa live) [2N host / 1N vCenter].
- .23 / .24 (R640) có trong DeviceList và PortMap, nhưng **không có** trong ServerLogin và BG → có thể đã gỡ [SL].
- BASELAB: 172.17.203.241 / .244 / .248 / .249 / .252, do vCenter LAB 172.23.90.10 quản lý [2N]. **02/12 live:** vCenter 6.7.0 b20504362; 5 host standalone (ESXi 6.5 / 6.7), 225 VM. Xem mục "Live vSphere LAB 2026-12-02" bên dưới.

## Storage
- Unity380 CKM00200400906, 10.189.110.9, ≈ 96 TB raw. Đĩa slot 1 và 2 đã thay năm 2024 và 05/2026 [2N x14/x17].

## Dịch vụ chính
- `portal.connect247.vn` (103.39.93.199 → proxy 10.189.184.50): IC 187.71, UCRM 185.50 / .56, Connect247 186.50, LCM 188.50, SSO 184.55.
- CUCM 182.31 / .32 / .39; Expressway 182.35 / .55, 183.25 / 184.26; Calabrio 182.37 / .38; K8s CP 184.71–73.
- GitLab 120.23 (backup sang NAS PVB); AD 10.189.120.21; RemoteGW 10.189.90.22.
- Khách: VinHMS, CRM [[VietJet]] 185.56, Connect247 Cloud (đa tenant).
- Nguồn: [2N] x18 + x08.

## SG03
- SG03 "Basebs Cloud" (10.148.x, PDC 10.148.120.20) publish qua loopback trên RNET-02 dùng WAN2 của SMB.
- Vị trí vật lý chưa rõ. Nhiều khả năng dùng chung edge FSG02 [SL].
- **25/11 (live):** VM SG03 chạy trên SG02 Cluster01 ở [[FSG01]] (vcsa.sg02basebs.com). Phần public vẫn đi qua WAN2 của SMB [SL].

## FortiGate: FortiOS và SSL-VPN (rà CVE-2018-13379, 2026-12-01)
Cách kiểm: [[fortigate-sslvpn-cve-check]]. Chưa có output CLI nào cho FG của site này.

| Thiết bị | FortiOS theo nguồn | SSL-VPN | Kết luận CVE-2018-13379 |
|---|---|---|---|
| FG SMB (FG-201E, …19906124 theo BG) | x21: 5.6.6, chưa xác minh | Chưa biết. WAN1 103.39.93.192/28, WAN2 42.119.139.16/29: tài liệu không có port-forward SSL-VPN | Chưa kết luận |
| FW-LAB (FG-201E, …20903990; 10.189.14.109) | Chưa có dữ liệu | Chưa biết. WAN3 43.239.148.240/29 | Chưa kết luận |
| **"Connect247-Main"** (FG-201E) | **7.4 build 2573** ([KTC] = 7.4.3), theo header 2 file backup **mã hoá** ngày 14/11/2026 (`Connect247-Main_7-4_2573_…_mask.conf` / `_nomask.conf`, thư mục Downloads của Đăng). Header: `#FGBK\|5\|FG201E\|7\|04\|2573\|` | Không đọc được (file mã hoá) | **Không thuộc dải** (nếu đúng 7.4) |

- [SL] "Connect247-Main" có thể chính là FG SMB, vì Connect247 PROD chạy ở site này. Nếu đúng vậy thì x21 ("FortiOS 5.6.6") sai với FG SMB. Chưa có bằng chứng thiết bị này ở site nào ([[open-questions]] #67).
- Bằng chứng FG-201E chạy được nhánh 7.4: dùng cho lộ trình nâng cấp ở CR [[2026-12-01-fortigate-vdc-sslvpn-cve]].
- Kết quả CLI: _(chưa có)_

## Rủi ro
- ESXi 6.5; FortiOS 5.6.6 EOL theo x21 (chưa xác minh; xem mục FortiGate bên trên, R-036).
- FW / RNET có thể không HA.
- LAB và Prod dùng chung tủ và edge.
- LAB (02/12): vSphere 6.5 / 6.7 EOL; host standalone, không HA, chỉ datastore local; Datastore-241-NonRaid không RAID; Datastore-244.02 và 248-02 ≥ 95% (R-037).
- LAB (03/12): Internet ra từ dải 172.23.90.0/24 chậm (khoảng 5 Mbps) và cắt kết nối khi tải file lớn, làm việc build / cài gói kéo dài ([[open-questions]] #154).
- Xem [[risk-register]].

## Cần xác minh
- Số FG và RNET thực tế; IP mgmt của từng FG (K15).
- ~~vCenter .110.10 có phải là vCenter không; host .23 / .24 (K14, K16).~~ **Đã giải 25/11:** .110.10 là vCenter; Cluster-01 chỉ có .21 / .22 / .25.
- ~~SG03 đặt ở đâu.~~ Compute ở SG02 Cluster01 ([[FSG01]]); edge public vẫn cần xác minh.
- LAB ra Internet qua thiết bị nào, và vì sao chậm / cắt kết nối ([[open-questions]] #76, #154).

## Live vSphere 2026-11-25
Nguồn: [[2026-11-25-vsphere-health-FSG-FHN]] (vSphere Client UI, read-only).
- **vCenter SMB 10.189.110.10** (vcsa.smbbasebs.com, 6.5.0 b15259038). Datacenter "SMB", Cluster-01.
  - **Chỉ 3 host:** .21 / .22 (R740, 2× Gold 6252, 256 GB, ESXi 6.5.0 b13635690) và .25 (R650xs, 2× Silver 4314, 384 GB, 6.5.0 b19092475).
  - 109 VM (84 bật / 25 tắt).
- **HA ON nhưng Host failure response = Disabled** (host chết thì VM không restart). DRS OFF, EVC Disabled. **RAM 86%** (84 / 86 / 88%), không đạt N+1.
- **NTP hỏng cả 3 host:** .25 ≈ +8 giờ 01 phút; .21 ≈ −4 giờ 13 phút; .22 ≈ −2 giờ 24 phút. → CR nháp [[2026-11-27-ntp-esxi-smb]] (27/11, chờ duyệt; nguồn NTP SMB chưa chốt, [[open-questions]] #43).
- Datastore (VMFS5): BASE_Customer_LUN01 81.5% (Warning từ 21/07/2026), BASE_Backup_LUN01 61%, BASE_Infra_LUN01 55%.
- VM tắt đáng chú ý: BASE_Infra_Wazuh, SELKs, LogSvr; CN247_ExpressC_SUB / ExpressE_SUB; PROD_ReverseProxy01; PROD_UnifyCRM_App03.
- **LAB 172.23.90.10:** đã rà ngày 02/12, xem mục dưới.

## Live vSphere LAB 2026-12-02
Nguồn: [[2026-12-02-vsphere-LAB-aiqc-labtest]] (vSphere Client UI, read-only, Đăng đăng nhập SSO qua SSL-VPN FG VDC).
- **vCenter LAB** `vcsa.labbasebs.com` 172.23.90.10: 6.7.0 b20504362, SSO `LABBASEBS.LOCAL`, datacenter `BASELAB`. Đăng nhập SSO cần thêm hosts trên máy trạm, vì AD LAB thiếu bản ghi A của vCenter và DNS VPN không biết zone `labbasebs.com` ([[open-questions]] #72).
- **5 host standalone** (không cluster / HA / DRS), 225 VM; CPU 24%, RAM 76%, storage 72%:
  - .241 R630, ESXi 6.7;
  - .244 UCS C240 M4SX, ESXi 6.7;
  - .248 / .249 UCS C240 M4S, ESXi 6.5;
  - .252 R640, ESXi 6.5, uptime 1.665 ngày.
- **12 datastore, đều local:**
  - 244.02 96% và 248-02 95% (Alert);
  - 241.02 và 249 ở mức Warning;
  - 241-NonRaid không RAID.
- **Mạng:** 6 port group standard; `Public_172.23.90.0` có 123 VM. Dải 172.23.90.0/24 còn khoảng 120 IP chưa thấy dấu vết.
- **172.23.90.98** = VM `LAB_ViCall` (Debian 10, Docker, Notes "kietct"), đang bật.
- **172.23.90.25** = `LAB_ProxySvr`, đang **tắt**.
- **Template:** có `debian12.8` (host .252); ngoài ra là CentOS / OL / RHEL / Windows. `debian12.8` thật ra là Debian 12.11, dựng từ VM UAT `record-fsw`, và có vài lỗi cần sửa nếu còn dùng ([[open-questions]] #74).
- **VM mới 02/12 (CR [[2026-12-02-aiqc-1.0.1-lab-vm]]):** `LAB_AIQC_App01_172.23.90.107` và `LAB_AIQC_DB01_172.23.90.108`, folder `BASE-AI CODE`, host .252 / Datastore-252. Debian 12.15, snapshot `S0-base-20261202`. Ngày 03/12 đã cài AIQC 1.0.1 ([[2026-12-02-aiqc-1.0.1-lab-deploy]]) và chụp thêm `S1-aiqc-deployed-20261203` trên cả 2 VM. Chi tiết ở [[AIQC]].
- **VM mới 05/12 (CR [[2026-12-04-ucrm-5.1.0-lab-standalone]], diễn tập uCRM 5.1.0 cho [[VietBank]]):** folder `BASE-Implementing`, host .252 / Datastore-252, RHEL 9.4, SELinux Enforcing, user `baseuser` (wheel), root SSH chỉ bằng key (`permitrootlogin without-password`). CD/DVD gắn `[Datastore-252] ISO/rhel-9.4-x86_64-dvd.iso`.
  - `LAB_UCRM_App01_172.23.90.109` (vm-3655, `lab-ucrm-app01`): 4 vCPU / 8 GB / 80 GB; không default gateway, chỉ route `10.69.68.0/24 via 172.23.90.254`, nên không ra Internet. Snapshot `S0-rhel94-base-20261205`.
  - `LAB_UCRM_DB01_172.23.90.110` (vm-3656, `lab-ucrm-db01`): 4 vCPU / 8 GB / 100 GB; mạng như App01. Snapshot `S0-rhel94-base-20261205`.
  - `LAB_UCRM_Stage_172.23.90.111` (vm-3657, `lab-ucrm-stage`): 2 vCPU / 4 GB / 60 GB; gateway 172.23.90.254, ra Internet được; dùng để đóng gói. Không có snapshot.
  - DNS `172.23.90.12`, search `labbasebs.com`. chronyd chưa bật, giờ VM lệch theo host .252 (#90).
- **Internet từ dải 172.23.90.0/24 chậm (03/12):** lúc build AIQC trên .107, NuGet tải mỗi kết nối khoảng 300 KB/s, 2 kết nối cộng lại khoảng 5 Mbps (`ss -tni`). Các file lớn bị cắt giữa chừng ở khoảng 10–16 MB (`The response ended prematurely`), NuGet phải tự thử lại. `dotnet restore` mất 15,4 phút. Cùng gói 202 MB tải từ máy trạm của Đăng chỉ mất 6,4 s, nên CDN không lỗi; nghẽn nằm trên đường ra Internet của LAB. Chưa biết LAB ra Internet qua thiết bị nào ([[open-questions]] #76, #154).
- **Giờ host:** VM clone từ host .252 boot với đồng hồ lệch (+1 giờ lần đầu, +112 s sau khi tắt/bật), nghi host .252 lệch giờ ([[open-questions]] #90).
- **Mạng nội dải:** các VM cùng `Public_172.23.90.0` nói chuyện trực tiếp qua L2, không đi qua FortiGate; FortiGate chỉ lọc traffic ra khỏi dải, ví dụ từ VPN (kiểm 02/12).
