---
type: customer
status: unverified
updated: 2026-12-05
tags: [customer, bank, ucrm, onprem]
---
# VietBank

Tenant ngân hàng tại [[VDC-VNPT]]. **Không phải [[VietinBank]].** Sheet VM VDC có tiêu đề "VIETBANK-BVbank"; cần xác minh BVBank là khách riêng hay chung hợp đồng.

## Hệ thống / kết nối
| Hạng mục | Chi tiết | Nguồn |
|---|---|---|
| LCM | CUST_LCM_App01 10.169.185.51, App02 .185.53, DB 185.52, 188.62–64 | [2N] x08 + x18 |
| uCRM | Vietbank_UnifyCRM_App01 10.169.187.51, Db01 .187.52 | [2N] x08 |
| CN247 | CUST_Cn247_App01 10.169.184.51, Db01 .184.52 (khả năng cao phục vụ VietBank [SL]) | [1N] x08 |
| FortiGate VDC | 17 route, 9 policy, 18 object (VietBank-Svr / CC / Backend, VietBank_FPT, VietBank_VNPT, VietBank-VPN) | [1N] x06 |
| Đường truyền | Metro FPT + VNPT qua RNET-02 / RNET-NAT; có VPN | [1N] x06 |
| Backup | \\10.169.120.6 hoặc .9 \CN247_Backup\LCM\VietBank, 7 ngày, cùng site | [1N] x08 (K31) |

## Dự án nâng cấp uCRM on-prem (2026)
| Mục | Thông tin | Nguồn |
|---|---|---|
| Tên dự án | "VIETBANK - UPGRADE UCRM V4" (PRJ-2026-001). Email và bản build gọi là UCRM v5 / si_ai_ucrm 5.x. Nâng cấp từ UCRM V2. Kèm phase IVR Self-service (UCCX → Nginx → CRM → Core) thay cho IBox, đang chờ VietBank duyệt | Sheet `VietBank_CRM_v4_SelfService_Plan_3Weeks_AutoDates`; email 27/11, 01/12 |
| Hạ tầng | **On-prem tại VietBank, không có Internet**. IT VietBank cấp VM, mở firewall và quét bảo mật | Email anh Phong 02/12; sheet |
| Trạng thái | Đợt quét 1 (15/11) ra 68 lỗ hổng (4 nghiêm trọng, 42 cao, 22 trung bình). Gửi lại BE/FE 5.1.0 ngày 20/11. VietBank báo quét xong chiều 01/12. Chưa deploy UAT; VietBank chưa từng được deploy, Kha chỉ deploy Eximbank. Dự án trễ, go-live dự báo 19/01/2027 | Email 16/11, 20/11, 02/12; sheet; chat Webex 02/12 |
| Mô hình | **UAT standalone, PROD HA** | anh Phong, chat Webex 02/12 |
| DWH | Công cụ kéo dữ liệu từ CRM cũ sang v5 (VTB đã dùng). Anh Phong muốn cài chung server UCRM, khác cổng, dùng chung DB. Ngày 03/12: bản release mới nhất 1.0.7, BE đang push sang nhánh SI, chưa gửi VietBank quét. Chưa từng cài chung server UCRM | Email anh Phong 02/12; chat Webex 02/12, 03/12 |
| Người liên quan | BaseBS: anh Phong (Head of SD), Vũ (vuhq), anh Chiến (chienvd), QuangNM, Thảo (AM), QuangBA (DevOps). Kha (khatld) đã nghỉ, tài liệu bàn giao ở Drive folder TLBG-Khatld | Sheet; email |
| Bản build và domain UAT | BE `si_ai_ucrm_be-v5.1.0` (.NET 10, self-contained); FE `si_ai_ucrm_fe-1822c0e9` (build 20/11); FE DWH `si_dwh_fe-57eb3005` (build 03/12). Hai bản FE đã cố định domain UAT `callcenter-uat.vietbank.com.vn`, theo path `/ucrm-tenant/`, `/ucrm-root/`, `/ucrm-be/`, `/dwh_tenant/`, `/dwh_be/`. Domain này **chưa được xác nhận** với anh Phong (#108). Bản cài cho VietBank chốt là uCRM 5.1.0, không lên 5.1.2. Script DB gốc: repo DB nhánh `v5.1.0` (commit `3655b7ae`), file `ucrm_root_V031.sql`. Checksum khớp BE 5.1.0 (root 31/31, tenant 340/340). Script gieo tài khoản root `admin@ucrm.local` với mật khẩu mặc định công khai, phải đổi ngay. Chờ diễn tập LAB (#126) | Đọc bản build và zip repo DB trong `90-Raw/` ngày 03/12 và 04/12; Đăng xác nhận bản 5.1.0 ngày 04/12 |
| Review và phương án | [[2026-12-02-vietbank-ucrm-review-tai-lieu-kha]], [[2026-12-02-vietbank-ucrm-phuong-an-onsite-offline]], runbook [[vietbank-ucrm-uat-standalone-offline]] | — |
| Diễn tập LAB (G2) | CR pha 1 [[2026-12-04-ucrm-5.1.0-lab-standalone]] (Đăng duyệt 04/12 khoảng 14:32): 3 VM trên LAB-Test, App01 .109 và DB01 .110 không Internet, Stage .111 để đóng gói. Chỉ uCRM, DWH tạm bỏ. Chứng chỉ vCenter LAB đã xử lý (#143). LAB không có ISO RHEL 9.8; 05/12 Đăng chọn dùng tạm RHEL 9.4 (điều chỉnh DC1, Đăng duyệt 05/12 khoảng 08:26). Vì vậy lần này là **diễn tập sơ bộ, chưa qua G2**: phần phụ thuộc gói OS phải chạy lại trên 9.8 trước onsite. 05/12: đã copy ISO 9.4 sang Datastore-252 và tạo 3 VM (vm-3655, vm-3656, vm-3657). 05/12 khoảng 10:33 Đăng xác nhận licence RHEL cho LAB (#144). 05/12 khoảng 11:13 cài xong RHEL 9.4 trên cả 3 VM, boot đúng hostname (bước 3 đạt). Root của 3 VM LAB có mật khẩu theo quyết định của Đăng; runbook onsite vẫn khoá root. 05/12 khoảng 12:04: mạng tĩnh (.109, .110, .111) và kiểm sau cài đạt, chạy qua SSH (điều chỉnh DC2). Phát hiện cho runbook: chronyd không bật sau cài, mục 4.4 nên `enable --now`. 05/12 khoảng 12:13: App01 và DB01 có snapshot `S0-rhel94-base-20261205`; ISO 9.4 vẫn gắn sau power on. **Pha 1 (dựng 3 VM) xong 05/12**, danh sách VM ở [[FSG02]]. Pha 2 (cài uCRM): CR [[2026-12-05-ucrm-5.1.0-lab-app]] soạn 05/12, chờ duyệt. Extension giữ trong `template1` (Đăng chốt 04/12) | Đăng yêu cầu 04/12; chọn 9.4 ngày 05/12; CR dòng 1' đến 7 |

## Cần xác minh
- [Live CLI 09/12 15:02] Group `B-UCCX` = B-UCCX01 .183.20, 02 .21, **03 .27, 04 .28**. Service `To Finesse` = TCP 8445, 7443, 443. Vậy policy 190 (VietBank_Group → B-CUCM, B-UCCX) đã cho PC agent trong `VietBank_Group` vào Finesse B qua 8445/7443/443. PC agent → cn247 VIP .58:443 hiện chỉ có policy 409 cho `VietBank_CC04_10.56.29.0`; cần dải PC agent UAT.
- [QuangNM 09/12 14:32] Finesse cụm B (B.CCX) **10.169.183.27, .28** gọi CTI proxy `cn247.basebs.com` (10.169.90.58). Rule nội bộ B.CCX → PUBLIC chưa kiểm. [09/12 14:34] VIP .118 đang nằm trên node **.116** (`ip a` trên uat-ucrm-app-rhel9-58116-01).
- [Live CLI 09/12, VDC.RNET-02] `192.168.58.0/24` static, directly connected **via Tunnel17806**. Không có `ip nat inside source` nào (chỉ có `ip nat inside/outside` trên interface) và không có ACL nào chứa 192.168.58 → VietBank nhìn thấy IP thật 10.169.182.91/.92. Test 11:36 từ .91 tới .118:443: FG cho qua (policy 195), không có SYN-ACK quay về.
- [Sheet sizing, Đăng gửi 09/12] **UAT 4 VM** (4 vCPU, 8 GB, 120 GB, RHEL 9.8): App Node 1 và App Node 2 (FE, BE, Nginx proxy, Keepalived, chung VIP 1 = .118), NFS (NFS Server, Nifi, Redis), PostgreSQL DB (PG 17.10). Cột IP trong sheet bỏ trống. IP (Đăng 09/12): App1 192.168.58.116, App2 .117, VIP .118, NFS .119; DB chưa có. **PROD 8 VM**: 2 Proxy (Nginx, Keepalived, VIP 1), 2 App, 1 NFS, 3 PG (cluster, HAProxy, Keepalived, VIP 2).
- [Live CLI 09/12, FG VDC 10.169.249.90] Route `192.168.58.0/24` → static via `RNET-NAT` 10.169.30.234. Object `VietBank_Backend_192.168.58.123-126` (iprange) có trong `VietBank_Group`, **không gồm .118**. .91/.92 trên FG tên `Ibox_App01/02_10.169.182.9x` (A.CCX) chính là **CTI app**: policy 470 "Proxy to CTI-App" (LB cn247 .56-57 → .91/.92 TCP 8300–8302), 471 "CTI-App to DB". Tiền lệ Eximbank: policy 348 CTI APP → `Exim_ProxyUAT_10.128.133.51` TCP_8585 qua RNET-NAT, không NAT trên FG (giải thích 8585 trong sheet, #113). 5 policy VietBank (189, 190, 315, 316, 409) đều chiều vào (srcintf RNET-NAT); chưa thấy policy A.CCX → VietBank.
- `192.168.58.118` = **VIP uCRM UAT** (`callcenter-uat.vietbank.com.vn`, Đăng xác nhận 09/12); 2 app node .116, .117 (suy từ câu hỏi của Đăng, chưa xác nhận vai trò từng node). Rule từ BaseBS chỉ mở tới VIP. DNS phía VietBank đã trỏ chưa?
- Phạm vi hợp đồng, SLA, owner.
- Dự án uCRM on-prem: xem [[open-questions]] #80–#104.
- Quan hệ với "BVbank" / "BVB" (Bảo Việt Bank hay Bản Việt?).

## SLA / liên hệ
(bổ sung, không ghi dữ liệu khách hàng nhạy cảm)
