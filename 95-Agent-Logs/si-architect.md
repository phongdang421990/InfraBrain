---
type: agent-log
agent: si-architect
updated: 2026-11-27
tags: [agent-log]
---
# Nhật ký si-architect

| Ngày | Task | File đã đọc | File đã ghi | Kết quả / việc còn mở |
|---|---|---|---|---|
| 2026-11-24 | (ghi bù) Đánh giá triển khai VTB uCRM v5 HA 2 site; kết nối FHN01↔FHN02 cho App–DB tách site | vCenter HN01/HN02, MetroNet, ràng buộc không nâng cấp phần cứng | [[2026-11-24-danh-gia-trien-khai-ucrm-v5-HA]], [[2026-11-24-ket-noi-FHN01-FHN02-app-db]], 70-Designs/*.xlsx | Draft; mô hình E khuyến nghị, mô hình D lỗi thời |
| 2026-11-30 | Ghi quyết định không thuê kênh Metro Duy Tân ↔ PVB (Đăng xác nhận sếp chốt) | 2 note thiết kế 24/11 | [[2026-11-24-danh-gia-trien-khai-ucrm-v5-HA]], [[2026-11-24-ket-noi-FHN01-FHN02-app-db]], [[FHN02]] | Mô hình E' không cần Metro; còn chốt mô hình và sizing DB (việc A-18) |
| 2026-12-09 | Phương án WFM PROD: standalone trước, HA sau (Đăng hỏi) | HD AI-WFM 1.0 §4; review 04/12 §5; CR-WFM-VM; báo cáo tài nguyên 03/12 | [[2026-12-09-wfm-prod-standalone-truoc]] | Được, kèm điều kiện thiết kế. Giả định: Duy Tân, 32 GB, dựng hạ tầng trước chờ tag, PCCE PROD chưa cấp. Còn mở: IP VLAN 289, domain PROD, chấp nhận rủi ro standalone |
| 2026-12-11 | Đánh giá WFM PROD: HA vs standalone mở được HA, theo tài nguyên Duy Tân, để nối PCCE PROD | Báo cáo tài nguyên 03/12; FHN01; CR-SWAP-LOCAL; HD AI-WFM §4/7/8; design 09/12 | [[2026-12-11-wfm-prod-ha-vs-standalone-duytan]] | Khuyến nghị B (HA-ready: db-01 + app-01, Patroni 1 node). RAM đủ cả HA; SAN không dùng được → local SSD. Mở: #166 ngoại lệ DB local, #167 xung đột CR-SWAP-LOCAL, đọc lại vCenter live |
| 2026-12-11 | Ghi quyết định Đăng chốt B (HA-ready) cho WFM PROD; thử đọc lại vCenter Duy Tân | design 11/12, WFM.md, design 09/12 | [[2026-12-11-wfm-prod-ha-vs-standalone-duytan]] (status decided), [[WFM]], [[2026-12-09-wfm-prod-standalone-truoc]] | vCenter chưa đọc được: trình duyệt tích hợp không tin chứng chỉ; Chrome (Browser 1) dừng ở trang cảnh báo chứng chỉ, chờ Đăng tự bấm qua và đăng nhập |
| 2026-12-11 | Kiểm lại vCenter Duy Tân live cho bố trí WFM PROD (B) | vSphere Client: Hosts, Datastores, PCCE3-WFM › Hosts | [[2026-12-11-wfm-prod-ha-vs-standalone-duytan]] §2, [[FHN01]] | Số RAM/local khớp 04/12; PCCE3-WFM có trên .22–.26, không .21; bố trí giữ nguyên. Còn mở: IP VLAN 289, domain PROD, tài khoản HDS/Finesse, #166, #167 |
| 2026-12-11 | Soạn CR-WFM-PROD-VM (db-01 .22 + app-01 .24 trên Cust_SAN.BK, Đăng chốt 10:44) | design 11/12, CR-WFM-VM UAT, vCenter live 11/12 | [[2026-12-11-wfm-prod-vtb-vm]], design 11/12, open-questions #166 (hoãn), #167 (một phần) | Nháp; chờ G1 IP VLAN 289, G2 đường mạng VLAN 289, G3 DNS/NTP/domain PROD, G4 folder, G5 key |
| 2026-12-11 | CR-WFM-PROD-VM bước 0 (sau khi Đăng duyệt 10:51) | vCenter live: Search IP/WFM, RAM, Time Configuration .22–.26, folder | [[2026-12-11-wfm-prod-vtb-vm]] Kết quả thực tế, [[FHN01]] | DỪNG: .22 lệch +8h, NTP stopped, server 10.189.120.20; đề xuất db-01 → .23 (cần duyệt lại). G1 subnet VLAN 289 chưa rõ (172.31.189 hay .89) |
| 2026-12-11 | Ghi duyệt CR-WFM-PROD-VM rev 2 (db-01 → .23, folder VTB PROD's VMs) | CR | [[2026-12-11-wfm-prod-vtb-vm]], design 11/12 | Bước 1 chờ G1 subnet/IP VLAN 289, G3 domain PROD, G5 SSH key |
| 2026-12-11 | CR-WFM-PROD-VM rev 3: G1 subnet 172.31.189.0/24 (FG), G3 domain pcce3basebs.com (nslookup), SSH mật khẩu thay key (Đăng chốt) | ảnh FG + nslookup Đăng gửi 11:03 | [[2026-12-11-wfm-prod-vtb-vm]], [[FHN01]], [[VietinBank]] | Chờ ARP 172.31.189. trên FG + "DUYỆT CR-WFM-PROD-VM rev 3" |
| 2026-12-11 | CR-WFM-PROD-VM bước 0–2: tạo PROD_WFM_DB01_172.31.189.61 (.23) và PROD_WFM_App01_172.31.189.51 (.24) trên Cust_SAN.BK | vCenter live (dangtp) | [[2026-12-11-wfm-prod-vtb-vm]] Kết quả thực tế | Xong bước 1–2, đã verify. Còn: bước 3+ cài Ubuntu (Đăng gõ mật khẩu), mạng, giờ, SSH, data disk, Docker (app-01), nftables, snapshot S0 |
