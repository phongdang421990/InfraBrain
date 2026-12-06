---
type: change
status: draft   # chờ Đăng gõ "DUYỆT CR-VMOFF-DEL" (câu duyệt 04/12 ~15:58 nói "các VM đang off" trước khi CR này có, nên chưa tính)
risk: TB
window: "Giờ hành chính cho bước 1 (đổi tên). Bước 3 (xóa) sau thời gian chờ Đăng chốt"
systems: [VTB_uCRMv4_MidDB, VTB_MID_App01, VTB_MID_App02, UAT_CRM_DB02, UAT_CRM_DB03, UAT_CRM_Search, Oracle-8.10_update_9_2025, debian-12.8v1]
customer: "[[VietinBank]]"
updated: 2026-12-05
tags: [change, storage, fhn01, cleanup, vm]
---
# CR-VMOFF-DEL: xóa VM đang tắt ở Duy Tân (8 VM, 1.059 GiB; VM #5 tạm giữ)

Liên quan: [[FHN01]] · [[open-questions]] #34, #37 · [Kế hoạch tối ưu storage FHN01](https://claude.ai/artifact/WLNbuaoMhh8jx6nmTyVtk9) giai đoạn 2 · [[2026-12-04-xoa-thu-muc-A-CCX02-Cust_SAN.BK]] (làm trước)

## Mục tiêu và lý do
Thu hồi dung lượng của VM đã tắt, ưu tiên 2 datastore đang đỏ. Đăng yêu cầu ngày 04/12 (~15:58): xóa A-CCX02 trước, sau đó tới các VM đang tắt.

## Danh sách (live 2026-12-04 ~15:55, data service vSphere Client, chỉ đọc)
Không tính 5 template (Window2019_Updated_12_2025, Window2016_Update_4_2025, Ol8.10-update-12012026, cent7-vtb-vm, Centos7_07032023): giữ.

| # | VM | Datastore | GiB | Mạng | Ai xác nhận | Ghi chú |
|---|---|---|---|---|---|---|
| 1 | VTB_MID_App01_172.31.182.51 | Cust_SVR.01 | 200 | PCCE3-App | Anh QuangBA (#34) | 2 disk |
| 2 | VTB_MID_App02_172.31.182.52 | Cust_SVR.01 | 200 | PCCE3-App | Anh QuangBA (#34) | 2 disk |
| 3 | VTB_uCRMv4_MidDB_172.31.90.34 | Cust_SAN.BK | 300 | PCCE3-DB | Team App (#37) | DB, dữ liệu VTB |
| 4 | Oracle-8.10_update_9_2025 | Cust_SAN.BK | 60 | PCCE3-uCRM | Anh Tín | Đã có template mới hơn `Ol8.10-update-12012026` |
| ~~5~~ | ~~VTB_uCRM_DB02_172.31.90.52~~ | Infra_SVR.01 | 400 | PCCE3-DB | Team App (#37) | **Ngoài phạm vi: Đăng 04/12 "tạm thời không đụng vào con 5".** ⚠️ Notes của VM chứa mật khẩu (xem Rủi ro) |
| 6 | debian-12.8v1 | Infra_SVR.01 | 80 | PCCE3-NAT | Anh Tín | |
| 7 | UAT_CRM_DB02_172.31.245.86 | SvrApp.05-Local.01 | 100 | PCCE3_UAT | Team App / UAT | Disk local host .25 |
| 8 | UAT_CRM_DB03_172.31.245.87 | SvrApp.05-Local.01 | 80 | PCCE3_UAT | Team App / UAT | Disk local host .25 |
| 9 | UAT_CRM_Search_172.31.245.76 | SvrApp.05-Local.01 | 39,3 | PCCE3_UAT | Team App / UAT | Disk local host .25 |

- **Tổng 1.459,3 GiB:** Cust_SVR.01 400 · Cust_SAN.BK 360 · Infra_SVR.01 480 · SvrApp.05 local 219,3. **Sau khi bỏ VM #5: 8 VM, 1.059,3 GiB** (Infra_SVR.01 còn 80). (Đây là nguồn của số "VM tắt khoảng 1,5 TB" trong email / doc 03/12.)
- Kiểm tra: cả 9 VM **không có snapshot**, **không có disk dùng chung với VM khác** (so đường dẫn disk của toàn bộ 207 VM / template).
- Tác động lên datastore đỏ: Cust_SVR.01 giảm khoảng 400 GiB (khoảng 2,6 điểm %), Cust_SAN.BK giảm khoảng 360 GiB (khoảng 0,7 điểm %).

## Thời điểm tắt (live 2026-12-04 ~16:40, Events của VM và ngày sửa file trong thư mục VM, chỉ đọc)
| # | VM | Tắt lúc (UTC+7) | Ai / cách tắt | Nguồn | Ghi chú |
|---|---|---|---|---|---|
| 1 | VTB_MID_App01 | **05/11/2026 11:19:12**, trên host .24 | Event `VmPoweredOffEvent` không có user và không có task Power Off → **suy luận: tắt từ trong hệ điều hành** | vCenter Events; `vmware.log`, `.vmx`, `.nvram` sửa 05/11 11:19 | Windows Server 2016. Disk tạo 21/02/2023 |
| 2 | VTB_MID_App02 | **05/11/2026 11:19:37**, trên host .23 | Như #1, tắt cách #1 có 25 giây | Như trên | Như #1. Tắt cùng lúc cả cặp → có chủ đích |
| 3 | VTB_uCRMv4_MidDB | **khoảng 09/09/2026 13:44** (suy luận) | Không rõ: vCenter không còn event (đã quá thời gian lưu) | `vmware.log` và `.vmx` sửa 09/09/2026 13:44; `vmware-1.log`, disk, `.hlog` ngày 05/03/2026 | Other Linux 64-bit. VM có từ khoảng 05/03/2026; lần chạy cuối kết thúc khoảng 09/09/2026 |
| 4 | Oracle-8.10_update_9_2025 | **07/11/2026 20:36:10**, trên host .24 | `CCXBASEBS	inn` (anh Tín) chạy task Power Off; trước đó bật lúc 16:56 cùng ngày | vCenter Events | VM mẫu Oracle Linux; template `Ol8.10-update-12012026` mới hơn |

### Vai trò MidDB và folder "Remove VMs" (live 2026-12-04 ~16:55, chỉ đọc)
- **MidDB không phải DB của MID App.** DB của MID App là `VTB_MID_DB01` 172.31.90.91 và `VTB_MID_DB02` .90.92 (Windows Server 2016, mỗi VM 424 GB, **đang chạy**, folder "VTB PROD's VMs"); khớp [[BaseBS-Infra-Master-Overview]] "MID + Ibox DB 90.91 / .92".
- `VTB_uCRMv4_MidDB` .90.34 là Linux giống các DB uCRM v4 (DB01–03 .90.31–.33, Report .90.42), mang tiền tố `uCRMv4_`. **Suy luận:** DB trung gian của uCRM v4, không phải của MID App. Vault chưa có tài liệu về vai trò của nó.
- MidDB **đã nằm trong folder VM "Remove VMs"** (cấp gốc của vCenter), cùng với `UAT_CRM_DB02`, `UAT_CRM_DB03`, `UAT_CRM_Search` (cả 4 đang tắt). Có người đã đánh dấu 4 VM này để xóa; chưa rõ ai và từ khi nào.
- MID_App01 / 02 vẫn nằm trong folder "VTB PROD's VMs", không có trong "Remove VMs".

## Phạm vi ảnh hưởng
- Hệ thống: 9 VM trên, đều đang tắt. Không đụng VM đang chạy.
- Gián đoạn: Không.
- Thông báo cho: người xác nhận ở bảng trên. VM số 1, 2, 3, 5 thuộc hệ thống VTB: không cần báo khách hàng nếu team App xác nhận đã ngừng dùng.

## Điều kiện tiên quyết
- [ ] **G1. Xác nhận theo nhóm** (email / Teams), hoặc Đăng ghi rõ "Đăng chốt thay" cho từng nhóm: nhóm MID_App (#1, #2), nhóm DB VTB (#3, #5), nhóm Tín (#4, #6), nhóm UAT CRM (#7–#9). Nhóm nào chưa xác nhận thì bỏ khỏi đợt.
- [ ] **G2. DB VTB (#3, #5):** team App xác nhận không có yêu cầu lưu dữ liệu theo hợp đồng. Nếu có thì export OVF ra NAS trước, CR này dừng ở bước 1 cho 2 VM đó.
- [ ] **G3. Lưu cấu hình** của 9 VM (tên, vmx, disk, port group, MAC, IP) vào `90-Raw/fhn01-vm-off-2026-12-04.csv` (không commit) để dựng lại nếu cần.
- [ ] **G4. Quét lại ngay trước bước 1:** cả 9 VM vẫn Powered Off, không snapshot, không disk dùng chung.

## Các bước thực hiện
Làm trên vSphere Client `vcsa.ccxbasebs.com`. Đăng tự đăng nhập. Xóa theo **đối tượng VM** (Delete from Disk), **không xóa theo thư mục** (bẫy: VTB_uCRMv5_DB01 nằm trong thư mục `VTB_uCRMv5_App02_172.31.185.81`).

| # | Thao tác | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 1 | Với từng VM đã qua G1: Actions → **Rename** thành `_TODELETE_20261204_<tên cũ>` (PowerCLI: `Set-VM -VM '<tên>' -Name '_TODELETE_20261204_<tên>' -Confirm:$false`) | Tên mới hiển thị, VM vẫn Powered Off | Rename lại tên cũ |
| 2 | Chờ. Mặc định 7 ngày theo kế hoạch tối ưu; Đăng có thể rút ngắn và ghi vào mục Phê duyệt | Không ai hỏi tới các VM này | Rename lại tên cũ |
| 3 | Với từng VM: Actions → **Delete from Disk** (PowerCLI: `Remove-VM -VM '_TODELETE_20261204_<tên>' -DeletePermanently -Confirm:$false`) | VM biến mất khỏi inventory. Thư mục VM trên datastore không còn file `.vmdk` / `.vmx`. Dung lượng trống của datastore tăng đúng phần của VM | **Không có.** Chỉ dựng lại được từ bản export ở G2 (nếu có) |
| 4 | Thư mục rỗng còn sót: xem file còn lại; chỉ xóa nếu **không có** `.vmx` / `.vmdk` của VM khác | Không còn thư mục rỗng | — |
| 5 | Cập nhật vault | [[FHN01]], [[risk-register]] R-019, [[open-questions]] #34 / #37 (Đã trả lời), mục Kết quả của CR này | — |

## Rủi ro
- Xóa nhầm VM: giảm bằng cách đổi tên trước, xóa theo đối tượng VM, đối chiếu đúng tên và IP với bảng trên.
- ⚠️ **Secret trong vCenter:** trường Notes của `VTB_uCRM_DB02_172.31.90.52` đang ghi tài khoản và mật khẩu (root và một user ứng dụng). Em không chép vào vault. Xóa VM sẽ xóa luôn Notes, nhưng nếu mật khẩu này còn dùng ở DB VTB khác thì cần đổi mật khẩu (việc riêng, qua team App / DBA). Nên rà Notes của các VM khác.

## Đợt 1: 3 VM trên SAN (Đăng chọn 05/12)
Đăng 05/12: "xóa trước 3 con nằm trên SAN đi" → đợt 1 = #1 VTB_MID_App01, #2 VTB_MID_App02, #3 VTB_uCRMv4_MidDB. Câu này chưa có chữ "DUYỆT" nên **chưa tính là duyệt**. Các VM còn lại (#4, #6–#9) để đợt sau.

Kiểm điều kiện lại (live 2026-12-05, data service vSphere Client qua Chrome, chỉ đọc):
| Gate | Kết quả |
|---|---|
| G1 | Chờ Đăng: "Đăng chốt thay" cho nhóm MID_App (#1, #2) và nhóm DB VTB (#3), hoặc xác nhận của anh QuangBA / team App |
| G2 | Chờ Đăng: MidDB (#3) có cần giữ dữ liệu theo hợp đồng VTB không. Nếu có → export OVF trước |
| G3 | **Đạt.** Đã lưu `90-Raw/fhn01-vm-off-2026-12-04.csv` (không commit): vmx, disk, port group, MAC, vCPU / RAM |
| G4 | **Đạt.** Cả 3 VM `poweredOff`, không snapshot, mọi disk `sharingNone`. Quét 138 VM khác có file trên Cust_SVR.01 / Cust_SAN.BK: **0 đường dẫn** trỏ vào 3 thư mục VM này |

| VM | vCPU / RAM | Disk | Mạng / MAC |
|---|---|---|---|
| VTB_MID_App01 (vm-723) | 8 / 16 GB | 2 × 100 GiB, Cust_SVR.01 | PCCE3-App / …:24:b5 |
| VTB_MID_App02 (vm-724) | 8 / 16 GB | 2 × 100 GiB, Cust_SVR.01 | PCCE3-App / …:98:c8 |
| VTB_uCRMv4_MidDB (vm-1036) | 6 / 12 GB | 1 × 300 GiB, Cust_SAN.BK | PCCE3-DB / …:03:61 |

Tác động dự kiến (số live 05/12):
| Datastore | Hiện tại | Sau đợt 1 |
|---|---|---|
| Cust_SVR.01 (15.359,8 GiB) | còn 2.156,7 GiB, **85,96%** | còn khoảng 2.556,7 GiB, **khoảng 83,4%** (về dưới ngưỡng đỏ 85%) |
| Cust_SAN.BK (50.719,8 GiB) | còn 5.619,6 GiB, **88,92%** | còn khoảng 5.919,6 GiB, **khoảng 88,3%** (vẫn đỏ) |

## Phê duyệt
- Người duyệt: Đăng, gõ "DUYỆT CR-VMOFF-DEL" (kèm nhóm nào, thời gian chờ bao lâu).
- Thời điểm duyệt:
- G1 theo nhóm:

## Kết quả thực tế
