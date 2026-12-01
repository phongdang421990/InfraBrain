---
type: agent-log
agent: infra-sentinel
updated: 2026-11-27
tags: [agent-log]
---
# Nhật ký infra-sentinel

| Ngày | Task | File đã đọc | File đã ghi | Kết quả / việc còn mở |
|---|---|---|---|---|
| 2026-11-24 | (ghi bù) Health check vSphere VDC (vcsa.basebs.com) | vSphere Client UI live qua Claude in Chrome (sửa 27/11: trước ghi nhầm là CSV PowerCLI) | [[2026-11-24-vsphere-health-VDC]], [[risk-register]] | Final |
| 2026-11-25 | (ghi bù) Health check vSphere FSG01, FSG02, FHN01, FHN02 | vSphere Client UI live qua Claude in Chrome (sửa 27/11: trước ghi nhầm là CSV PowerCLI) | [[2026-11-25-vsphere-health-FSG-FHN]], [[risk-register]] | Final |
| 2026-11-27 | Soạn CR NTP ESXi: SMB (.21 / .22 / .25) và PCCE3 VietinBank (.45 / .47). Chỉ soạn, chưa thực thi | [[2026-11-25-vsphere-health-FSG-FHN]], [[2026-11-24-vsphere-health-VDC]], [[FSG02]], [[FHN01]], [[VietinBank]], [[BaseBS-Infra-Master-Overview-Appendix-IP]], [[risk-register]], email phongth 23/11 (uCRM v5) | [[2026-11-27-ntp-esxi-smb]], [[2026-11-27-ntp-esxi-pcce3-fhn01]], [[risk-register]] R-014, [[open-questions]] #43–46 | Draft, chờ "DUYỆT" từng CR. Mở: chốt nguồn NTP SMB (#43), cửa sổ + lịch backup (#45), đầu mối VTB (#46); CR tiếp theo: FHN01 .22 (có uCRM v5 DB01) / .53, FPTDC .178 / .188, VDC |
| 2026-11-30 | Tra rack/U của VGW E1 (HDSS) tại FPT để anh Phúc báo HDSS | [[FSG01]], [[BaseBS-Infra-Master-Overview]] §3.2/§3.9, DeviceList, Master Inventory PortMap FSG01, Gmail/Drive (không mở x13 và sổ password) | [[open-questions]] #47 | Chỉ có rack-level (DC4-C5/C6), chưa có U → cần ảnh rack/BG_Maintain hoặc FPT xác nhận |
| 2026-11-30 | Đọc rack-layout.xlsx (ảnh 6 tủ) để chốt U VGW E1 FSG01 | rack-layout.xlsx (Đăng gửi), [[FSG01]] | [[FSG01]] mục vị trí U, [[open-questions]] #47 | C6 U23 / U2 cho C3900 .51/.52; chiều cao thật và Patton còn mở |
| 2026-11-30 | Chốt VGW E1 HDSS = Avaya G450 theo anh Phong | Webex anh Phong 16:43, rack-layout.xlsx | [[FSG01]], [[open-questions]] #47 | DC4-C5 U26–U28 (3U), IP .81; chờ anh Phúc dùng báo HDSS |
| 2026-12-01 | Kiểm tra resource UAT VTB để cài WFM UAT (anh Phong hỏi trên Webex) | [[FHN01]], [[VietinBank]], [[2026-11-25-vsphere-health-FSG-FHN]], vCenter Duy Tân live (Chrome, Đăng đăng nhập) | [[FHN01]] mục UAT live 01/12 | Host .25 còn 99 GB RAM, CPU 11%, SvrApp.05 còn 2,33 TB HDD. Mở: cần spec WFM từ hãng / anh Phong; chưa rõ WFM là module Calabrio hay VM riêng |
