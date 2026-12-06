---
type: change
status: approved   # Phần A (VTB, RemoteGW pcce3) duyệt 30/11 10:37; Phần B (Cloud, RemoteGW hn02) chờ DUYỆT sau rà soát 03/12
risk: Thấp
window: Giờ hành chính (không gián đoạn dịch vụ)
systems: [RemoteGW pcce3basebs.com (DB 172.31.184.56), VTB_uCRMv5_App01 172.31.185.80, VTB_uCRMv5_DB01 172.31.90.101, RemoteGW hn02basebs.com (DB 10.199.90.25), PROD_uCRMv5_APP 10.199.185.90, PROD_uCRMv5_Node02 10.199.185.91, PROD_uCRMv5_Share 10.199.185.92, PROD_uCRMv5_DB 10.199.90.65]
customer: VietinBank, UCRM Cloud (BaseBS)
updated: 2026-12-03
tags: [change, remotegw, guacamole, access, ucrm-v5]
---
# Thêm uCRMv5 PROD (VTB + Cloud) lên RemoteGW cho Huân và Ngân

## Mục tiêu và lý do
- Yêu cầu: Quang Bùi Anh nhắn anh Phong trên Webex, 2026-11-30 10:32: add các máy uCRMv5 PROD của VTB và của Cloud lên remote gateway cho Huân và Ngân. Đăng nhận xử lý.
- RemoteGW = Apache Guacamole, mỗi AD domain một instance, xác thực LDAP + DB ([[BaseBS-Infra-Master-Overview]] mục x12).

## Phạm vi ảnh hưởng
- Hệ thống: [[VietinBank]] ([[FHN01]], RemoteGW pcce3basebs.com) · UCRM Cloud ([[FHN02]], RemoteGW hn02basebs.com).
- Gián đoạn: Không. Chỉ thêm connection và quyền trên Guacamole.
- Thông báo cho: Quang Bùi Anh, Huân, Ngân khi xong. VTB: không cần (truy cập nội bộ BaseBS), trừ khi hợp đồng VTB yêu cầu khai báo người truy cập PROD → anh Phong xác nhận.

## Danh sách máy
> **Rà soát 2026-12-03 (live vCenter 2 site, [[2026-12-03-resource-HN-DuyTan-PVB]] §5):** đính chính 30/11 bên dưới không đúng với phần Cloud.
> - vCenter Duy Tân chỉ có `VTB_uCRMv5_App01` và `VTB_uCRMv5_DB01` (folder `VTB uCRMv5`), không có VM uCRMv5 Cloud nào.
> - Toàn bộ uCRMv5 Cloud PROD nằm ở **PVB** (vCenter 10.199.110.10, folder `UCRMv5 - Unify`). Khớp ghi nhận 24/11: uCRMv5 trên PVB là của BaseBS, không phải VTB ([[2026-11-24-danh-gia-trien-khai-ucrm-v5-HA]]).
> - Vì vậy CR tách 2 phần: **A** = VTB trên RemoteGW pcce3 (đã duyệt, phạm vi không đổi); **B** = Cloud trên RemoteGW hn02 (chờ duyệt). Liên quan [[open-questions]] #123.
>
> ~~**Đính chính 2026-11-30 10:37 (Đăng xác nhận):** toàn bộ uCRMv5 PROD (VTB và Cloud) đều ở **Duy Tân ([[FHN01]])**, không có ở PVB. Bỏ các dòng hn02basebs.com / 10.199.90.65 bên dưới khỏi phạm vi; RemoteGW hn02 không đụng tới.~~ _(thay bằng rà soát 03/12)_

| Phần | Instance RemoteGW | VM | IP | Giao thức | Nguồn | Trạng thái |
|---|---|---|---|---|---|---|
| A | pcce3basebs.com | VTB_uCRMv5_App01 | 172.31.185.80 | SSH 22 (OL7) | [[VietinBank]], [[FHN01]] [Live 24/11; vẫn có trên vCenter 03/12] | Đã xác minh |
| A | pcce3basebs.com | VTB_uCRMv5_DB01 | 172.31.90.101 | SSH 22 (OL7) | như trên | Đã xác minh |
| B | hn02basebs.com | PROD_uCRMv5_APP | 10.199.185.90 | SSH 22 (dự kiến, chưa xem OS) | [[FHN02]] [Live 03/12], VLAN 185 uCRM (theo IP) | Đã xác minh tên; IP theo tên VM |
| B | hn02basebs.com | PROD_uCRMv5_Node02 (mới sau 25/11) | 10.199.185.91 | như trên | [[FHN02]] [Live 03/12], port group `UnifyCRM-185` | như trên |
| B | hn02basebs.com | PROD_uCRMv5_Share (mới sau 25/11) | 10.199.185.92 | như trên | như trên | như trên |
| B | hn02basebs.com | PROD_uCRMv5_DB | 10.199.90.65 | như trên | [[FHN02]] [Live 03/12], VLAN 90 Database (theo IP) | như trên |
| Chờ | hn02basebs.com | PROD_uCRMv5_Unify01 (Unify Chat App, mới) | 10.199.185.93 | như trên | [[FHN02]] [Live 03/12], `UnifyCRM-185` | **Ngoài phạm vi** tới khi Quang Bùi Anh xác nhận Unify Chat thuộc yêu cầu; thêm thì duyệt bổ sung |
| Chờ | hn02basebs.com | PROD_uCRMv5_DB_Unify01 (Unify Chat DB, mới) | 10.199.90.68 | như trên | [[FHN02]] [Live 03/12], `Database-90` | **Ngoài phạm vi**, như trên |

Ghi chú: VTB v5 hiện chỉ có 1 App + 1 DB ở Duy Tân (chưa HA). Live 03/12: vẫn vậy, PVB chưa có VM nào của VTB v5. Nếu sau này có VM mới (App02, cụm PVB) thì bổ sung vào bảng và xin duyệt lại.

## Điều kiện tiên quyết
- [ ] Xác nhận "Cloud" = UCRM Cloud trên FHN02 (PVB), không phải môi trường khác, và 2 VM Unify Chat có thuộc yêu cầu không (Quang Bùi Anh).
- [x] Lấy đủ danh sách VM uCRMv5 Cloud: live 03/12 trên vCenter PVB, folder `UCRMv5 - Unify`, 6 VM (bảng trên).
- [ ] Phần B: xem Guest OS và IP thật của 4 VM trên vCenter PVB (Summary) để chốt giao thức và IP. IP trong bảng đang lấy theo tên VM.
- [ ] Phần B: URL Guacamole hn02 và IP máy guacd (vault mới có DB 10.199.90.25).
- [ ] Phần B: đường mạng guacd → VLAN 185 / VLAN 90 thông (xem mục Rủi ro).
- [ ] Username AD của Huân, Ngân trên **cả hai** domain (pcce3basebs.com cho phần A, hn02basebs.com cho phần B). Chưa có tài khoản → tạo trên AD trước (change riêng).
- [ ] Quyền: chỉ kết nối (READ connection), không quyền admin Guacamole.
- [ ] Credential đăng nhập server: Guacamole **không lưu** user/mật khẩu OS (để trống → Guacamole hỏi khi kết nối), hoặc dùng `${GUAC_USERNAME}` nếu server join LDAP. Không ghi credential vào vault.
- [ ] Đăng tự đăng nhập Guacamole bằng tài khoản admin (qua VPN).

## Các bước thực hiện (làm trên từng instance)
Phần A làm trên instance pcce3basebs.com. Phần B làm trên instance hn02basebs.com, chỉ sau khi Đăng gõ "DUYỆT" cho phần B.

| # | Thao tác (Guacamole web UI) | Verify | Rollback |
|---|---|---|---|
| 1 | Settings → Connections: kiểm tra đã có connection cho các IP trên chưa (tránh trùng). Chụp màn hình danh sách hiện tại. | Có ảnh trước khi đổi | — |
| 2 | Tạo group connection `uCRMv5-PROD` (VTB: `VTB-uCRMv5-PROD`; Cloud: `Cloud-uCRMv5-PROD`) | Group xuất hiện | Xóa group |
| 3 | New Connection cho mỗi VM: Name = tên VM + IP, Location = group bước 2, Protocol SSH, Hostname = IP, Port 22, Username/Password để trống. Bật Session Recording nếu instance đã cấu hình path recording. | Connection có trong group | Xóa connection |
| 4 | Settings → Users: nếu user LDAP của Huân, Ngân chưa có bản ghi trong DB thì tạo user trùng username, **không đặt mật khẩu** (đăng nhập vẫn qua LDAP). Tốt hơn: tạo User Group `ucrmv5-prod-ops` gồm 2 user. | User/Group có trong danh sách | Xóa user/group vừa tạo |
| 5 | Cấp quyền group connection `…-uCRMv5-PROD` cho user/group bước 4. Không tick quyền Administer / Create. | Tab Permissions đúng | Bỏ tick quyền |
| 6 | Test: Đăng (hoặc Huân/Ngân) đăng nhập, thấy đúng các connection, mở thử SSH tới từng máy tới màn hình login. | Hiện login prompt của từng VM | Bước 5 rollback |

## Rủi ro / lưu ý
- Hai instance khác nhau: phải làm 2 lần, user trong từng domain riêng.
- Đường mạng phần A (RemoteGW pcce3 → VM VTB): cùng site nên dự kiến thông; nếu bước 6 timeout thì kiểm tra FortiGate External-Primary (FHN1) giữa VLAN 284 (Ext, nơi đặt RemoteGW pcce3) và VLAN 285/290 → CR network riêng (net-warden).
- Đường mạng phần B (RemoteGW hn02 → VM Cloud):
  - Đã xác minh: VLAN 185 uCRM và VLAN 90 Database đều có gateway trên FortiGate FHN02-FW01 (10.199.X.1, [[FHN02]] [Live CLI 24/11]). DB Guacamole hn02 ở 10.199.90.25.
  - Chưa xác minh: máy guacd đặt ở VLAN nào. Nếu guacd cùng VLAN 90 thì tới DB .65 không qua firewall, còn tới dải 10.199.185.x phải có policy SSH 22 trên FortiGate (suy luận).
  - Kiểm tra trước bằng Policy Lookup trên FG FHN02 (chỉ đọc) hoặc qua bước 6. Thiếu policy → CR network riêng (net-warden), không gộp vào CR này.
- Node02 và Share là VM mới (chưa có ở lần rà 24–25/11): SSH hoặc LDAP có thể chưa sẵn sàng, bước 6 với 2 máy này có thể phải đợi bên dựng bàn giao.
- Truy cập PROD ngân hàng: nên bật recording và đặt thời hạn (ví dụ hết go-live thì rà lại quyền).
- Credential RemoteGW (DB root / Guacamole admin / LDAP bind) từng lộ plaintext; Đăng xác nhận đã rotate 24/11 ([[2026-11-24-quarantine-credential-files]]).

## Phê duyệt
- **Phần A** (VTB, RemoteGW pcce3basebs.com, 2 VM): Đăng — "DUYỆT" trong chat 2026-11-30 10:37 (phạm vi lúc đó: chỉ Duy Tân). Rà soát 03/12 không đổi phạm vi phần A.
  - Còn thiếu trước khi chạy: URL Guacamole pcce3; username Huân, Ngân trên pcce3basebs.com.
- **Phần B** (uCRMv5 Cloud, RemoteGW hn02basebs.com, 4 VM: APP .90, Node02 .91, Share .92, DB .65): **chưa duyệt**. Lần duyệt 30/11 loại trừ rõ "RemoteGW hn02 không đụng tới", nên phần B cần Đăng gõ "DUYỆT" riêng cho phần B.
  - Còn thiếu trước khi chạy: các mục "Phần B" ở Điều kiện tiên quyết; username Huân, Ngân trên hn02basebs.com.
- 2 VM Unify Chat (.93, .68): ngoài phạm vi cả A và B. Quang xác nhận cần thì cập nhật bảng và xin duyệt bổ sung.
- ~~Bổ sung máy Cloud vào bảng = cùng loại thao tác, nằm trong phạm vi đã duyệt~~ _(ghi 30/11, không còn áp dụng: câu này dựa trên giả định máy Cloud ở Duy Tân, trên instance pcce3)_

## Kết quả thực tế
(chưa thực hiện)
