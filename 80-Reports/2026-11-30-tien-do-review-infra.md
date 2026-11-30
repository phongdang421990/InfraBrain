---
type: report
status: draft
updated: 2026-11-30
tags: [report, progress, management, basebs]
---
# Tiến độ review hạ tầng BaseBS: tổng hợp đến 2026-11-30

Đầu vào để Đăng báo cáo quản lý (anh Phong, anh Thanh). Mốc trước: email tiến độ Đăng gửi anh Phong ngày 22/11 (review VDC + FDC; kế hoạch: cert, storage, các site còn lại, Inter-DC, bộ tài liệu tập trung).

Nguồn: [[BaseBS-Infra-Master-Overview]], [[2026-11-24-vsphere-health-VDC]], [[2026-11-25-vsphere-health-FSG-FHN]], [[risk-register]], [[open-questions]], [[2026-11-11-FPTDC-host186-LUN-loss]], [[FHN01]], [[FHN02]], [[FSG01]], [[FSG02]], [[VDC-VNPT]], [[2026-11-24-danh-gia-trien-khai-ucrm-v5-HA]], [[2026-11-24-ket-noi-FHN01-FHN02-app-db]], 50-Changes/*, 95-Agent-Logs/*, email "Hỗ trợ về việc kết nối giữa 2 site FPT Duy Tân - FPT Phạm Văn Bạch" (18–25/11).

## 1. Quy mô đã nắm
- 5 DC (VDC + FSG01, FSG02, FHN01, FHN02), cloud CMC (AICC Heineken) và FPT Cloud (POC); 7 vCenter; 8 SAN array (khoảng 525 TB raw); khoảng 49 thiết bị mạng ở các DC FPT; khoảng 35 khách hàng. Nguồn: bộ bàn giao ([[BaseBS-Infra-Master-Overview]]).
- Đã rà live 6/7 vCenter: **31 host ESXi, 796 VM** (VDC 24/11; SG02, FPTDC, SMB, FHN01, FHN02 25/11). Chưa rà LAB 172.23.90.10.

## 2. Đã phân tích / đánh giá xong
### Tài liệu và quản trị rủi ro
- Master Overview + phụ lục IP từ bộ bàn giao (24/11). Bản tổng hợp cũ (x05) sai IP nhiều chỗ, nên lấy cấu hình live làm chuẩn.
- Note cho 5 DC (kèm note chung [[FDC-FPT]]) và 7 khách hàng.
- [[risk-register]]: 35 rủi ro (2 Rất cao, trong đó R-007 đã xử lý; 24 Cao; 9 TB).
- [[open-questions]]: 46 câu (3 đã trả lời, 4 có hướng, 39 còn mở).

### Compute / vSphere (live 24–25/11)
- HA: 4/6 vCenter không có HA thực sự (SG02, FPTDC, FHN01 tắt; SMB bật nhưng tắt restart). VDC có 4 host CCX chạy standalone. Đêm 12/11 SG02 .22 khởi động lại; vCenter SG02 nằm tắt tới khoảng 09:51.
- N+1 RAM: SMB không đạt (thiếu khoảng 261 GB), FHN02 không đạt; SG02 (97%) và FHN01 A-App (khoảng 85–90%) sát ngưỡng.
- NTP: 14/31 host lệch giờ (tối đa khoảng 8 giờ), gồm 2 host PCCE3 [[VietinBank]] (R-014).
- EOL: vCenter 6.5 / 6.7 / 7.0 và ESXi 5.5–7.0 đều hết hỗ trợ; 3 host ESXi 5.5 ở FPTDC (.139.2 chạy liên tục khoảng 10 năm); server Dell đời mới chạy ESXi 6.5 / 6.7 [SL: nhiều khả năng ngoài HCL]; EVC tắt ở các cluster trộn đời CPU.
- SPOF: FPTDC DMZ chỉ 1 host (55 VM); PCCE1 .139.2 mất uplink dự phòng từ 26/08 (alarm đã ack); PCCE3 chạy local disk, host .47 lỗi quạt từ 12/2024 (alarm ack nên ẩn).
- VDC: CUCM Publisher nhóm B CPU khoảng 100% (R-016).

### Storage
- Datastore ≥ 85%: FHN02 UnityHN02_LUN01 91% (alarm treo từ 19/11/2025), FHN01 Cust_SAN.BK 91% / Cust_SVR.01 86%, FPTDC VNXe2_BE_07 88% / BE_04 85%. VDC Datastore1 84%.
- FHN01 Unity300 rà sâu (Unisphere, iDRAC 25–26/11): pool không over-subscribe, 40 đĩa OK; chỗ chiếm: swap khoảng 1,2 TiB, file không thuộc VM khoảng 1,4 TiB, Calabrio DFS 31,5 TiB. Có kế hoạch tối ưu (R-019, đang xử lý).
- VM đang tắt chiếm khoảng 23,7 TB ở 4 site (R-030); ổ trong VM đầy 100% (VTB_Centrallog, VTB_Percona, UAT_App_Record; R-031); ghi âm Calabrio VTB 92–94% (R-032).

### Network
- FHN01, FHN02: ExtSW + FortiGate live CLI 24/11. HA A-P OK nhưng tắt session pickup (R-023); FortiGate FHN1 uptime 2.969 ngày, FortiOS 5.6.6 (R-024); route backup TPBank qua VNPT trỏ next-hop không tồn tại ([[open-questions]] #22).
- VDC: review live 18–21/11. FortiGate có 39 policy ALL/accept, trunk nội bộ 1–4094, SSL-VPN / IPsec public (R-009).
- Kết nối Duy Tân ↔ PVB: đo băng thông App–DB từ Grafana CRM v4; đánh giá mô hình DB uCRM v5 (App + DB01 ở Duy Tân, DB02 / DB03 ở PVB) (email 24–25/11). **30/11: sếp chốt không thuê kênh Metro** (Đăng xác nhận); mô hình E' vẫn chạy qua IPsec hiện có.

### Sự cố, thiết kế, change
- Sự cố 11/11 FPTDC: dựng lại timeline, đính chính host bị ảnh hưởng (.186, không phải PCCE1), bổ sung SG02 .22 reboot. Root cause chưa chốt (A01–A17 còn mở).
- Thiết kế VTB uCRM v5 HA 2 site + kết nối FHN01–FHN02 + quy hoạch IP (VLAN 291, transit 10.179.254.0/30): draft.
- Change: cách ly 12 file credential khỏi vault (24/11, xong); renew cert host VDC .123 (20/11); [[2026-11-27-ntp-esxi-smb]] và [[2026-11-27-ntp-esxi-pcce3-fhn01]] (draft, chờ duyệt); kiểm tra rule #693 (FG VDC đã cho qua); file import mRemoteNG 190 kết nối (28/11).

## 3. Chưa xong, làm tiếp
### P1 (tuần này)
- Thực thi 2 CR NTP (pre-check + Đăng gõ DUYỆT). Soạn CR NTP cho FHN01 .22: host chạy `VTB_uCRMv5_DB01`, lệch khoảng +8 giờ, nên xong trước go-live uCRM v5.
- Chốt RCA 11/11: log FC switch, VNXe2, Unity380 (A02–A04), CIMC .186, log SG02 .22.
- Backup: chưa kiểm tra live ở site nào (phần mềm, job, retention, test restore). Hiện chỉ biết qua tài liệu: cùng site, 2–7 ngày, chưa test restore (R-008).
- Soạn CR bật HA: SG02 trước; SMB phải có thêm RAM hoặc thu hồi VM trước.

### P2
- Storage mức array: VDC (Unity350F, Unity380), FSG01 (VNXe3200 ×2, Unity380XT), FSG02 (Unity380); FHN02 mới xem pool. 10 SAN switch chưa xem.
- Network FSG01 (FPTDC) và FSG02 (SMB): firewall / switch / router chưa đối chiếu cấu hình live. Chưa audit FortiGate (policy, VPN, admin access, HA) cho site nào (R-001, R-009). Sơ đồ Inter-DC bản đã xác minh.
- LAB vCenter 172.23.90.10 (cần Đăng đăng nhập SSO).
- Inventory từng VM (snapshot, VMware Tools, đồng bộ giờ) bằng PowerCLI cho 6 vCenter; VAMI / backup VCSA; license vCenter FPTDC; Skyline SG02; hardware health FPTDC / SMB / FHN02.
- Giám sát và log tập trung: chưa rà. Wazuh / SELKs / LogSvr ở SMB đang tắt (R-029); ESXi chưa có remote syslog (A05).
- Cloud CMC, FPT Cloud POC (theo tài liệu đang mở RDP 13389, APISIX cho mọi nguồn) và văn phòng: chưa rà live.
- Dọn dẹp: VM tắt (khoảng 23,7 TB) chờ chủ ứng dụng xác nhận; nạp 2 file trong 00-Inbox (rule request VTB uCRM v4.1, đánh giá storage HN02).
- Đóng câu hỏi mở. Chốt rotate credential: [[risk-register]] R-007 ghi Đăng đã rotate 24/11, nhưng [[open-questions]] #10 vẫn Mở.
- Sự cố tổng đài Eximbank 24/11 (team support đã khắc phục): vault chưa có hồ sơ.

### Dài hạn
- Roadmap chuyển Duy Tân → PVB: sức chứa PVB (RAM 77%, LUN01 91%), hướng đi cho PCCE3, Metro của VTB về PVB, kế hoạch cutover. Chưa lập.
- Lộ trình nâng cấp vSphere / thay phần cứng (92 thiết bị trong danh sách bảo trì), gia hạn subscription 8 firewall, backup off-site.

## 4. Cần quản lý quyết / hỗ trợ
- Mô hình HA uCRM v5 (E': HA tại Duy Tân, DR ở PVB): chờ chốt. Kênh Metro FPT Duy Tân–PVB: **30/11 sếp chốt không thuê**, không đưa vào đề xuất (Đăng xác nhận).
- Ngân sách / kế hoạch: RAM hoặc host để HA đạt N+1, nâng cấp vSphere EOL, license firewall, backup off-site.
- Cửa sổ bảo trì với VTB cho CR NTP PCCE3; lịch go-live uCRM v5 ([[open-questions]] #46).
- Chủ ứng dụng xác nhận các VM tắt để thu hồi storage.

## 5. Ngoài infra (vault có ghi)
- Nâng cấp AICC [[Heineken]] 1.0.11 (27/11); deploy BVBank web portal FE 1.0.15 lên labtest (26/11).

## 6. Báo cáo đã lập (30/11)
Thư mục `80-Reports/2026-11-30-bao-cao-GD1/`:
- `BaseBS_Infra_DanhGia_KyThuat_2026-11-30.xlsx`: bản kỹ thuật đầy đủ, 15 sheet (site, vCenter, 31 host ESXi, cluster HA / N+1, datastore, storage array, network & firewall, VM tắt & thu hồi, 35 rủi ro, 40 việc xử lý, công việc đã làm, change & sự cố, câu hỏi mở, nguồn). KPI tính bằng công thức từ các sheet chi tiết.
- `BaseBS_Infra_BaoCao_GiamDoc_2026-11-30.xlsx`: bản gửi giám đốc, 5 sheet (Tóm tắt, Rủi ro & xử lý 14 hạng mục, Tiến độ & kế hoạch, Cần quyết định 3 mục, Phụ lục 32 rủi ro). Viết lại 30/11 theo Đăng: tạm bỏ các nội dung nâng cấp / mua sắm (VMware EOL, thiết bị hết bảo hành, FortiGate FHN1 chưa vá, subscription firewall, thêm RAM / host, backup off-site); network và hạ tầng đều do Team Infra (team của Đăng) nên không tách cột phụ trách. Không có mục thuê Metro. Bản kỹ thuật vẫn giữ đủ các mục này.
- `BaseBS_Infra_Handover_DangTP.xlsx`: sheet handover cập nhật 30/11 (GĐ1 xong 30/11, trễ 3 ngày so với mốc 27/11; thêm cột kết quả và hạn mới; 10 việc phát sinh P0–P9; SI-10 AIQC labtest).
- Thời gian dự kiến trong các file là đề xuất; Đăng chốt trước khi gửi.
