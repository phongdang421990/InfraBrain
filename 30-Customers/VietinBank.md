---
type: customer
status: unverified
updated: 2026-12-05
tags: [customer, bank]
---
# VietinBank (VTB)

## Chủ đề đang làm
- [VAULT] Kiến trúc UCRM giữa PVB và Duy Tân: App HA, PostgreSQL HA, MetroNet, giới hạn tài nguyên.
- [2026-12-01] Triển khai [[AIQC]] 1.0.1 vào UAT VTB (pha 1 Recorded Call only, 2 VM trên host .25): kế hoạch [[2026-12-01-aiqc-1.0.1-vtb-uat]]. Chờ chấp thuận về dữ liệu và egress Internet ([[open-questions]] #57, #58).
- [2026-12-03] Triển khai **WFM UAT** theo phương án standalone (email anh Phong 02/12). Kế hoạch và CR: [[2026-12-03-wfm-uat-vtb]].
  - Thiết kế: 1 VM đặt trên disk local của host .26 [[FHN01]], IP 172.31.245.120. Nối HDS UAT .53 và Finesse UAT .56.
  - CR-WFM-VM: Đăng đã DUYỆT lúc 03/12 13:31 (rev 2). Bước 0 đạt. Bước 1 xong lúc 14:55: ISO Ubuntu 24.04.5 đã lên Infra_SVR.01, đã kiểm hash và chữ ký, nên G5 đạt. G2 đạt 15:12. VM `UAT_WFM_172.31.245.120` tạo lúc 15:22; đến 04/12 đã xong bước 2–12: Ubuntu 24.04.5, `/data` 196 GB, Docker 29.10.1, nftables (SSH chỉ từ VPN 10.69.68.0/24). SSH vào bằng key hoặc mật khẩu (Đăng chốt 04/12, lệch CR). Snapshot S0 chụp 04/12 10:18. Còn: thử SSH bằng mật khẩu. Email báo anh Phong: Đăng gửi lúc 04/12 10:28; anh Thanh trả lời lúc 11:08 bằng tài liệu triển khai. Tài khoản vCenter: dùng phiên `tinn`.
  - CR-WFM-APP: ngày 04/12 viết lại theo tài liệu triển khai anh Thanh gửi ([[2026-12-04-wfm-review-huong-dan-trien-khai]]). File [[2026-12-04-wfm-uat-vtb-app]] (rev 3; pha P duyệt 04/12, đã chạy xong 04–05/12: nền PostgreSQL, Redis, HAProxy và image WFM tự dựng đúng commit tài liệu nêu; pha A Đăng duyệt 05/12 ~10:33, đang chạy). Hệ thống: [[WFM]].
    - Pha P (nền): xong 04–05/12. Bước cuối là P4b (cài CA UAT cho container `api`, 05/12 10:22), chạy sau khi đối chiếu fingerprint CA đạt (P-1, [[open-questions]] #141).
    - Pha A: Đăng duyệt 05/12 ~10:33, **xong 05/12 14:23**; A0–A4 xong (app chạy từ 11:36); A5 chưa đạt vì FE không đăng nhập được (lỗi script điền cấu hình của image FE, #148), rev 3.2 thêm A5a (duyệt và đạt 12:11); đăng nhập root đạt 12:20; A6 (sao lưu 01:30) đạt 12:24; A7 (reboot) đạt 14:23. B1–B2 (rev 3.3) duyệt 06/12 ~16:57: B1 chứng chỉ CA UAT đạt 18:01; B2 DNS A/PTR `uat-wfm` đạt 18:44. **B1–B2 xong, G6 đóng.** Đăng xác nhận 06/12: chỉ nối PCCE UAT (G0 đóng), Đăng tự làm Triển khai, người dùng UAT là khách hàng VTB. Image và script DB đã có, đúng commit đã chốt (G1 đạt 05/12; #134–#136).
    - Pha B: chờ xác nhận phạm vi và tài khoản HDS / Finesse (#115, #118).

## Hệ thống / kết nối
*(Bổ sung 2026-11-24 từ [[BaseBS-Infra-Master-Overview]])*

| Hạng mục | Chi tiết | Nguồn |
|---|---|---|
| Site chính | [[FHN01]] (Duy Tân): PCCE3 PROD, 2 host PCCE Cluster03 10.179.110.45 / .47 (BE7H-M5, ESXi 6.5, local disk) | [2N] x11 + rack + BG |
| Dải mạng | 172.31.0.0/16; **domain PROD `pcce3basebs.com`** (`pcce3-ad01.pcce3basebs.com` = .253.51, nslookup Đăng chạy 11/12); DNS PROD 172.31.253.51 (+ .52 `PCCE3-AD02`); NTP `PCCE3-NTP01` 172.31.253.53 (theo tên VM); WFM VLAN 289 = 172.31.189.0/24; VoiceGW 172.31.70.11 + PCCE3-VGW-01/02 | [1N] x18 + x14 |
| Thành phần | PCCE (BE7K side A/B), Calabrio, CRM / uCRM v4 (App 172.31.185.51, DB 90.51–53), LCM (DB 90.81–83), SSO 184.53 / .54, MID / Ibox (DB 90.91 / .92), CTI, NLB, Voiceportal, RemoteGW (pcce3basebs.com), Video call, Recording, WFM, Report, replicate AW-HDS / Nifi / DB | [1N] x18 FDCHN-VTB-Prod + x08 |
| UAT | 172.31.245.0/24 (AD .20, GW .1), đặt tại Duy Tân | [2N] x18 Domain + nhóm sheet |
| uCRM v5 (live 2026-11-24) | `VTB_uCRMv5_App01_172.31.185.80` (OL7, 8 vCPU / 8 GB / 60 GB, host .21; 09/12 thêm disk 2 150 GB trên Cust_SAN.BK để lưu hình ảnh, [[2026-12-09-them-disk-100G-vtb-ucrmv5-app01]]) + `VTB_uCRMv5_DB01_172.31.90.101` (OL7, 8 vCPU / 16 GB / 600 GB, host .22), đều ở FHN01 A-App Cluster (**không HA**). Đang đánh giá phương án HA với App-2 + Patroni ở PVB: xem [[2026-11-24-ket-noi-FHN01-FHN02-app-db]] | [Live] vCenter Duy Tân |
| iBOX App (live 02/12) | 172.31.181.51 / .52 (thấy trong sniffer FG FHN1, interface `PCCE3-IBox`, đang gọi api-partner 192.168.7.14:443) và `ibox-app03` 172.31.181.53 (Đăng SSH). Máy .53 không có `tcpdump`. Đích iBOX đang gọi (theo `/etc/hosts` + test TCP từ .53): api-partner 192.168.7.14:443, iam 192.168.6.166:443, **be-voicedna 192.168.7.131:9080** (không phải proxy), Nami 192.168.25.181 (4 tên namisense.ai / namigen.ai) | [Live] CLI FG + SSH 02/12, [[open-questions]] #78 |
| CRM v4 PostgreSQL (live từ 06/2026) | Percona/Patroni rút gọn 3 VM (thiết kế gốc 11 VM). Node đã biết `VTB_CRMv4_DB_PG02` 172.31.90.32 (primary theo Ngân); `/` 75.94% (452/595 GiB), tăng ~1.2–1.5 GiB/ngày. Xem [[_VTB-CRMv4-DB]] | Webex CCX-CCE 23/11 + Checkmk |
| Gateway / VLAN (live 24/11) | Gateway mọi dải 172.31.x là **FortiGate External-Primary (FHN1)**. Quy ước VLAN = 200 + octet 3: **PCCE3-DB 172.31.90.0/24 = VLAN 290**, **PCCE3-uCRM 172.31.185.0/24 = VLAN 285**, PCCE3-APP 282, Ext 284, LCM 288, WFM 289, UAT 245… (danh sách đủ: [[FHN01]] mục Network live). VLAN 90/185 là dải 10.179.x của BaseBS, **không phải VTB** | [Live CLI] |
| Uplink VTB trên FHN1.ExtSW | Gi2/0/16 192.168.5.246 (VNPT main), Gi1/0/16 192.168.9.101 (FPT backup), Gi1/0/17 192.168.253.109 (Intercom); tunnel 59/63/65 dùng 5.5.5.x; route ~30 dải VietinCC/DC qua track 353 (FPT) / 354 (VNPT) / Intercom AD 20 | [Live CLI] |
| Public | vcall.connect247.vn 103.35.64.47 → 172.31.183.64; uatwebcall 103.35.64.46 → .245.78 / .94 | [2N] |
| Kết nối riêng | ExtSW FHN01: "MetroVNPT-Vietin-Main", "MetroFPT-Vietin-Backup", "VietinBank-Intercom-Backup" | [1N] x05 PortMap |
| Backup | NFS 10.179.120.5:/VTB_NFSBackup, SMB 10.179.120.6, retention 7 ngày, cùng site | [1N] x08 |
| VDC | 2 address object VietinBank trên FG VDC (chưa rõ vai trò) | [1N] x06 |
| Cloud | Migration PCCE3 lên FPT Cloud (KVM) **đã dừng**; giữ on-premise | [2N] x23 + NOTES |

## Lưu ý
- Quy mô VTB tại [[FHN01]] (live 26/11): 159 VM (96 PROD + 21 PCCE3 + 42 UAT), khoảng 58 TB, khoảng 1,38 TB RAM; riêng ghi âm Calabrio DFS01 / 02 là 31,5 TiB (ổ `E:` 92–94%). Dùng làm số đầu vào khi tính sức chứa PVB.
- **VietinBank ≠ [[VietBank]]** (VietBank là tenant tại [[VDC-VNPT]]).
- ~~IP DB CRM v4 mâu thuẫn~~ **Đã giải (live 24–25/11):** cụm v4 là 172.31.90.31 / .32 / .33. Dải .51–.55 là cụm uCRM cũ (DB02 .52 tắt, DB05 .55 bật). Xem [[_VTB-CRMv4-DB]], [[open-questions]] #19.
- **PCCE3 (live 25/11):** host 10.179.110.45 / .47 tắt dịch vụ NTP, đồng hồ chậm ≈ 25 / 19 phút → [[risk-register]] R-014. Xử lý qua `change-request`, phối hợp `cc-echo`. Chi tiết: [[2026-11-25-vsphere-health-FSG-FHN]]. **CR nháp 27/11:** [[2026-11-27-ntp-esxi-pcce3-fhn01]] (chờ Đăng duyệt; cần đầu mối VTB và cửa sổ không trùng go-live uCRM v5, [[open-questions]] #44, #46). uCRM v5 DB01 nằm trên FHN01 .22 (lệch ≈ +7 giờ 58 phút) → nên sửa NTP .22 trước go-live.
- "MetroNet PVB ↔ Duy Tân" (mục chủ đề): chưa có cấu hình nào chứng minh. BaseBS trả lời FPT rằng giữa các DC "chỉ có VPN site-to-site" [x21]. Cần làm rõ: đây là thiết kế mới hay đường có sẵn?

## SLA / liên hệ
(bổ sung, không ghi dữ liệu khách hàng nhạy cảm)
