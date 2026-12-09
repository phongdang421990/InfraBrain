---
type: change
status: approved   # bước 0–1 xong 2026-12-09 10:16; bước 2 đạt; bước 3 anh Phong tự làm
risk: Thấp
window: "Giờ hành chính, không cần tắt VM"
systems: [VTB_uCRMv5_App01 172.31.185.80]
customer: "[[VietinBank]]"
updated: 2026-12-09
tags: [change, ucrm-v5, vm, disk, storage, fhn01]
---
# CR-UCRMV5-DISK: thêm disk 150 GB cho VTB_uCRMv5_App01

Liên quan: [[VietinBank]] · [[FHN01]] · [[2026-12-04-xoa-thu-muc-A-CCX02-Cust_SAN.BK]]

> **Mở lại 2026-12-09 10:11.** Đăng xác nhận đúng máy Duy Tân 172.31.185.80: SSH vào IP này ra hostname `ucrmv5-app01`, `df -h` khớp ảnh anh Phong gửi. CR cho máy Cloud PVB đã hủy ([[2026-12-09-them-disk-100G-ucrmv5-cloud-app-pvb]]).

## Mục tiêu và lý do
Anh Phong (Phong Tran Hong) nhắn Đăng 2026-12-09 09:45: thêm 1 disk 100G trên uCRM v5 để lưu trữ hình ảnh. Output `df -h` gửi kèm là của máy `ucrmv5-app01`: `/` 56G, dùng 7,7G (14%).

## Hiện trạng (live 2026-12-09 khoảng 09:51–09:53, vSphere Client `vcsa.ccxbasebs.com`, chỉ đọc)
- VM `VTB_uCRMv5_App01_172.31.185.80` (vm-1090), host 10.179.110.21, Powered On, DNS Name `ucrmv5-app01`, 8 vCPU / 8 GB.
- 1 disk 60 GB Thin trên `Cust_SVR.01`, SCSI controller 0 LSI Logic Parallel. Không có snapshot (menu "Revert to Latest Snapshot" bị mờ).
- **Đã xác minh máy:** Đăng xác nhận 10:11 (ảnh SSH 172.31.185.80).

| Datastore host .21 thấy | Dung lượng | Trống | % dùng | % dùng nếu disk đầy 100 GB |
|---|---|---|---|---|
| **Infra_SVR.01** (SAN, SAS) | 3 TB | 1,52 TB | khoảng 49% | khoảng 53% |
| Cust_SAN.BK (SAN, NL-SAS) | 49,53 TB | 5,49 TB | khoảng 89%, đang Alert | khoảng 89% |
| Cust_SVR.01 (SAN, SAS) | 15 TB | 2,11 TB | khoảng 86%, đang Alert | khoảng 87% |
| SvrApp.01-Local01 (local) | 439 GB | 433 GB | khoảng 1% | khoảng 24%; disk nằm trên 1 host |

**Đăng chọn `Cust_SAN.BK`, Thin (10:12).** Đề xuất ban đầu: `Infra_SVR.01`. Đây là datastore SAN duy nhất không Alert. Phần 1,1 TB dọn ngày 04/12 nằm ở `Cust_SAN.BK`, datastore này vẫn đang Alert. Lưu ý: `Infra_SVR.01` vốn là datastore hạ tầng (ISO, template, VM infra), theo [[2026-12-03-resource-HN-DuyTan-PVB]].

## Phạm vi ảnh hưởng
- Hệ thống: `VTB_uCRMv5_App01`. Không đụng disk 1.
- Gián đoạn: Không (hot-add, không reboot).
- Thông báo cho: anh Phong.

## Điều kiện tiên quyết
- [x] Đúng máy VTB 172.31.185.80 (Đăng xác nhận 10:11).
- [ ] Trước bước 3: anh Phong chốt mount point (CR ghi tạm `/data`).
- [x] Ngay trước bước 0–1: VM vẫn 1 disk, không snapshot cũ, `Cust_SAN.BK` còn trên 5 TB.

## Các bước thực hiện
| # | Lệnh | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 0 | (Đăng yêu cầu thêm 10:13) vSphere Client: VM → Snapshots → Take Snapshot, tên `pre-add-disk-100G-20261209`, không memory, không quiesce | Task Create virtual machine snapshot Completed; Manage Snapshots có đúng 1 snapshot | Xóa snapshot (cần Đăng duyệt riêng) |
| 1 | vSphere Client: VM → Edit Settings → Add New Device → Hard Disk. Size 150 GB, Location `Cust_SAN.BK`, Thin Provision, SCSI controller 0 → OK | Task Reconfigure virtual machine Completed; Summary có Hard disk 2, 150 GB, `Cust_SAN.BK` | Nếu đã làm bước 3: rollback bước 3 trước. Sau đó Edit Settings → xóa Hard disk 2 (kèm file; mất dữ liệu trên disk 2) |
| 2 | Trong VM (root): khối A | Có đúng 1 disk mới 150G, không partition, không filesystem; `/data` chưa tồn tại hoặc rỗng | Chỉ đọc, trừ lệnh rescan SCSI |
| 3 | Trong VM (root): khối B, chỉ chạy khi khối A xác nhận disk mới là `/dev/sdb` | `df -h /data` khoảng 150G; `mount -a` không lỗi | `umount /data`; xóa dòng `/data` trong `/etc/fstab`; `vgremove vg_data` (mất dữ liệu trên disk 2) |

Khối A:
```bash
for h in /sys/class/scsi_host/host*/scan; do echo "- - -" > "$h"; done
lsblk -f; lsblk -d -o NAME,SIZE,TYPE
wipefs /dev/sdb          # không in gì = disk trống
ls -la /data; grep -n data /etc/fstab
```
Khối B (dán thẳng được; lệnh nào lỗi thì dừng ở đó):
```bash
MP=/data
cp -a /etc/fstab /etc/fstab.bak-20261209 &&
pvcreate /dev/sdb &&
vgcreate vg_data /dev/sdb &&
lvcreate -n lv_data -l 100%FREE vg_data &&
mkfs.xfs /dev/vg_data/lv_data &&
mkdir -p "$MP" &&
echo "/dev/mapper/vg_data-lv_data $MP xfs defaults,nofail 0 0" >> /etc/fstab &&
mount -a &&
df -h "$MP"; tail -n 2 /etc/fstab; ls -ldZ "$MP"
```
Quyền thư mục cho user chạy ứng dụng: anh Phong / team App tự đặt.

## Phê duyệt
- Người duyệt: Đăng, gõ "DUYỆT CR-UCRMV5-DISK" (áp dụng cho bước 1; bước 2–3 do người có root trong VM chạy).
- Thời điểm duyệt: 2026-12-09 10:12, Đăng gõ "DUYỆT CR-UCRMV5-DISK, Cust_SAN.BK"; 10:13 Đăng thêm "snapshot trước nhe" (bước 0); 10:15 Đăng đổi dung lượng từ 100 GB thành 150 GB

## Kết quả thực tế
| # | Thời gian | Kết quả | Nguồn |
|---|---|---|---|
| 0 | 2026-12-09 10:14:32–10:14:33 | Đạt. Snapshot `pre-add-disk-100G-20261209`, không memory, không quiesce | Recent Tasks: Create virtual machine snapshot, Completed |
| 1 | 2026-12-09 10:16:06–10:16:08 | Đạt. Hard disk 2, 150 GB, Thin, `Cust_SAN.BK`, SCSI(0:1). VM vẫn Powered On | Recent Tasks: Reconfigure virtual machine, Completed; Summary của VM |
| 2 | 2026-12-09 khoảng 10:16 | Đạt. `sdb` 150G, không partition, không filesystem, `wipefs` không in gì; `/data` chưa tồn tại, fstab chưa có dòng data | Output SSH Đăng gửi |
| 3 | | Đăng chốt 10:19: anh Phong tự format và mount. Chưa có kết quả | Đăng |

Lưu ý: revert về snapshot sẽ đưa VM về cấu hình chưa có Hard disk 2.

## Việc còn mở
- Anh Phong format, mount `/dev/sdb` và báo lại mount point.
- Xóa snapshot `pre-add-disk-100G-20261209` sau khi ứng dụng chạy ổn (cần Đăng duyệt). Snapshot nằm trên `Cust_SVR.01`, datastore đang Alert, nên không để lâu.
- Nếu sau này dựng App02 (HA), hình ảnh trên disk riêng của App01 sẽ không có ở App02; cần team App chốt cách dùng chung.
