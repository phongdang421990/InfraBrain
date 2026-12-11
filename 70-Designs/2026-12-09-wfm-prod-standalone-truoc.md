---
type: design
status: draft
updated: 2026-12-09
tags: [design, wfm, vietinbank, prod, standalone, ha]
---
# WFM PROD VTB: Standalone trước, mở rộng HA sau

- Yêu cầu: anh Thanh (email 09/12 09:49) "em triển khai luôn pdt nhé". Đăng hỏi 09/12: triển khai standalone trước rồi mở rộng HA sau được không.
- Liên quan: [[WFM]] · [[VietinBank]] · [[FHN01]] · [[2026-12-04-wfm-review-huong-dan-trien-khai]] §5 · [[2026-12-09-wfm-danh-gia-ram-uat]] · [[open-questions]] #122, #147

> **Thay thế một phần (11/12):** Đăng chốt phương án B HA-ready ([[2026-12-11-wfm-prod-ha-vs-standalone-duytan]]): DB dựng Patroni 1 node từ đầu, không dùng đường `pg_dump` sang Patroni như bảng dưới.

## Trả lời: được, với điều kiện thiết kế từ đầu cho HA
| Hạng mục | Làm ngay ở Standalone | Khi lên HA |
|---|---|---|
| Tên truy cập | FQDN riêng của dịch vụ (vd `wfm.<domain PROD>`), chứng chỉ có SAN cho tên này. Không cho người dùng/agent dùng IP | Trỏ FQDN sang VIP keepalived, không đổi gì phía người dùng |
| DB | PostgreSQL 16, bố trí **4 database** (`W01`, `W02`, `W03`, `WFM_Hangfire`) như PROD, role `wfm_app`, data trên đĩa riêng | Dựng db-01/db-02 Patroni + etcd, chuyển dữ liệu bằng `pg_dump`/`pg_restore` trong một cửa sổ dừng (dữ liệu WFM nhỏ) [SL] |
| Khoá DataProtection (#147) | **Bắt buộc** lưu ra volume ngoài container trước go-live | Dùng chung cho app-01/02 (thiếu thì đăng nhập bị văng khi LB chuyển node) |
| Thư mục `config_trains` | Mount ra đĩa data | Chuyển sang NFS dùng chung |
| Redis | `SingleInstance=true` | Redis + Sentinel trên app-01/02 + witness |
| Kết nối DB của API | Thẳng vào PG, không PgBouncer transaction | Qua VIP/HAProxy Patroni |
| Sao lưu | `pg_dump` hằng ngày **ra ngoài host** (khác UAT, #120) | pgBackRest + WAL archive |

## Rủi ro chấp nhận khi chạy Standalone
- WFM dừng (patch, reboot, host lỗi) thì **mất trạng thái agent từ Finesse trong khoảng dừng**, chưa có cơ chế bù từ HDS (HD L111). Báo cáo Tuân thủ khoảng đó bị hổng.
- Cụm A-App Duy Tân HA/DRS tắt: host chết thì VM nằm tới khi sửa host.
- Cần anh Thanh/anh Phong (và VTB nếu có SLA) chấp nhận bằng văn bản.

## Giả định đang dùng (Đăng chưa chốt, 09/12)
1. Site: **Duy Tân, cụm A-App**, port group `PCCE3-WFM` (VLAN 289), vì PCCE3 PROD chỉ ở Duy Tân và không có Metro sang PVB.
2. Cỡ VM: 8 vCPU / 32 GB / 100 + 300 GB SSD theo tài liệu (quy mô PROD 200 agent); xem lại sau khi đo UAT ở 16 GB.
3. Phiên bản: **dựng hạ tầng ngay; cài app khi dev sửa lỗi ca `IsActive` và gắn tag** (hoặc Đăng chốt dùng commit UAT).
4. Kết nối PCCE3 PROD (SQL login chỉ đọc HDS PROD, supervisor Finesse PROD): **chưa có**, cần phiếu yêu cầu gửi team PCCE/VTB.

## Thông tin còn thiếu để soạn CR-WFM-PROD-VM
- Subnet/gateway VLAN 289, IP cho VM (và dành sẵn 4–6 IP + 1 VIP cho HA sau này); FortiGate đã có interface VLAN 289 chưa.
- Domain/DNS/NTP/CA của môi trường PCCE3 PROD; FQDN dịch vụ.
- Host và datastore SSD local còn trống ≥ 450 GB (kiểm vCenter, chỉ đọc).
- Dải người dùng VTB vào WFM PROD (policy FortiGate).
