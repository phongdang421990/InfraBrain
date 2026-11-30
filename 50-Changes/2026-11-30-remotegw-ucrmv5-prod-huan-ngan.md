---
type: change
status: approved
risk: Thấp
window: Giờ hành chính (không gián đoạn dịch vụ)
systems: [RemoteGW pcce3basebs.com (DB 172.31.184.56), VTB_uCRMv5_App01 172.31.185.80, VTB_uCRMv5_DB01 172.31.90.101, uCRMv5 Cloud PROD tại Duy Tân (IP chưa có)]
customer: VietinBank, UCRM Cloud (BaseBS)
updated: 2026-11-30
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
> **Đính chính 2026-11-30 10:37 (Đăng xác nhận):** toàn bộ uCRMv5 PROD (VTB và Cloud) đều ở **Duy Tân ([[FHN01]])**, không có ở PVB. Bỏ các dòng hn02basebs.com / 10.199.90.65 bên dưới khỏi phạm vi; RemoteGW hn02 không đụng tới.

| Instance RemoteGW | VM | IP | Giao thức | Nguồn | Trạng thái |
|---|---|---|---|---|---|
| pcce3basebs.com | VTB_uCRMv5_App01 | 172.31.185.80 | SSH 22 (OL7) | [[VietinBank]], [[FHN01]] [Live 24/11] | Đã xác minh |
| pcce3basebs.com | VTB_uCRMv5_DB01 | 172.31.90.101 | SSH 22 (OL7) | như trên | Đã xác minh |
| hn02basebs.com | PROD_uCRMv5_DB | 10.199.90.65 | SSH 22 | [[FHN02]] [Live] | Đã xác minh tên/IP |
| hn02basebs.com | PROD_uCRMv5_App* (Cloud) | **chưa có** | SSH 22 | Vault chưa có IP App v5 Cloud (chỉ biết folder `UCRMv5` trên vCenter 10.199.110.10, host .23) | **Cần lấy từ vCenter HN02** |

Ghi chú: VTB v5 hiện chỉ có 1 App + 1 DB ở Duy Tân (chưa HA). Nếu đã có VM mới (App02, cụm PVB) thì bổ sung vào bảng trước khi duyệt.

## Điều kiện tiên quyết
- [ ] Xác nhận "Cloud" = UCRM Cloud trên FHN02 (PVB), không phải môi trường khác (Quang Bùi Anh).
- [ ] Lấy đủ danh sách VM `UCRMv5` Cloud: vCenter HN02 → folder `UCRMv5` (tên + IP).
- [ ] Username AD của Huân, Ngân trên **cả hai** domain (pcce3basebs.com, hn02basebs.com). Chưa có tài khoản → tạo trên AD trước (change riêng).
- [ ] Quyền: chỉ kết nối (READ connection), không quyền admin Guacamole.
- [ ] Credential đăng nhập server: Guacamole **không lưu** user/mật khẩu OS (để trống → Guacamole hỏi khi kết nối), hoặc dùng `${GUAC_USERNAME}` nếu server join LDAP. Không ghi credential vào vault.
- [ ] Đăng tự đăng nhập Guacamole bằng tài khoản admin (qua VPN).

## Các bước thực hiện (làm trên từng instance)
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
- Đường mạng RemoteGW → VM: cùng site nên dự kiến thông; nếu bước 6 timeout thì kiểm tra FortiGate External-Primary (FHN1) giữa VLAN 284 (Ext, nơi đặt RemoteGW pcce3) và VLAN 285/290 → CR network riêng (net-warden).
- Truy cập PROD ngân hàng: nên bật recording và đặt thời hạn (ví dụ hết go-live thì rà lại quyền).
- Credential RemoteGW (DB root / Guacamole admin / LDAP bind) từng lộ plaintext; Đăng xác nhận đã rotate 24/11 ([[2026-11-24-quarantine-credential-files]]).

## Phê duyệt
- Người duyệt: Đăng — "DUYỆT" trong chat 2026-11-30 10:37 (phạm vi đã đính chính: chỉ Duy Tân)
- Thời điểm duyệt: 2026-11-30 10:37
- Còn thiếu trước khi chạy: URL Guacamole cần dùng; tên/IP VM uCRMv5 Cloud ở Duy Tân và chúng nằm trên RemoteGW nào; username Huân, Ngân. Bổ sung máy Cloud vào bảng = cùng loại thao tác, nằm trong phạm vi đã duyệt.

## Kết quả thực tế
(chưa thực hiện)
