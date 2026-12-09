---
type: change
status: draft   # chờ Đăng gõ "DUYỆT CR-UCRMV5-DISK"
risk: Thấp
window: "Giờ hành chính, không cần tắt VM"
systems: [VTB_uCRMv5_App01 172.31.185.80]
customer: "[[VietinBank]]"
updated: 2026-12-09
tags: [change, ucrm-v5, vm, disk, storage, fhn01]
---
# CR-UCRMV5-DISK: thêm disk 100 GB cho VTB_uCRMv5_App01

Liên quan: [[VietinBank]] · [[FHN01]] · [[2026-12-04-xoa-thu-muc-A-CCX02-Cust_SAN.BK]]

## Mục tiêu và lý do
Anh Phong (Phong Tran Hong) nhắn Đăng 2026-12-09 09:45: thêm 1 disk 100G trên uCRM v5 để lưu trữ hình ảnh. Output `df -h` gửi kèm là của máy `ucrmv5-app01`: `/` 56G, dùng 7,7G (14%).

## Hiện trạng (live 2026-12-09 khoảng 09:51–09:53, vSphere Client `vcsa.ccxbasebs.com`, chỉ đọc)
- VM `VTB_uCRMv5_App01_172.31.185.80` (vm-1090), host 10.179.110.21, Powered On, DNS Name `ucrmv5-app01`, 8 vCPU / 8 GB.
- 1 disk 60 GB Thin trên `Cust_SVR.01`, SCSI controller 0 LSI Logic Parallel. Không có snapshot (menu "Revert to Latest Snapshot" bị mờ).
- **Giả định:** đây là máy anh Phong cần, vì hostname khớp. Chưa xem hostname của `PROD_uCRMv5_APP_10.199.185.90` (uCRM Cloud, PVB) để loại trừ trùng tên.

| Datastore host .21 thấy | Dung lượng | Trống | % dùng | % dùng nếu disk đầy 100 GB |
|---|---|---|---|---|
| **Infra_SVR.01** (SAN, SAS) | 3 TB | 1,52 TB | khoảng 49% | khoảng 53% |
| Cust_SAN.BK (SAN, NL-SAS) | 49,53 TB | 5,49 TB | khoảng 89%, đang Alert | khoảng 89% |
| Cust_SVR.01 (SAN, SAS) | 15 TB | 2,11 TB | khoảng 86%, đang Alert | khoảng 87% |
| SvrApp.01-Local01 (local) | 439 GB | 433 GB | khoảng 1% | khoảng 24%; disk nằm trên 1 host |

**Đề xuất: `Infra_SVR.01`, Thin.** Đây là datastore SAN duy nhất không Alert. Phần 1,1 TB dọn ngày 04/12 nằm ở `Cust_SAN.BK`, datastore này vẫn đang Alert.

## Phạm vi ảnh hưởng
- Hệ thống: `VTB_uCRMv5_App01`. Không đụng disk 1.
- Gián đoạn: Không (hot-add, không reboot).
- Thông báo cho: anh Phong.

## Điều kiện tiên quyết
- [ ] Anh Phong xác nhận đúng máy VTB 172.31.185.80 và mount point (CR ghi tạm `/data`).
- [ ] Ngay trước bước 1: VM vẫn 1 disk, không snapshot, `Infra_SVR.01` còn trên 1 TB.

## Các bước thực hiện
| # | Lệnh | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 1 | vSphere Client: VM → Edit Settings → Add New Device → Hard Disk. Size 100 GB, Location `Infra_SVR.01`, Thin Provision, SCSI controller 0 → OK | Task Reconfigure virtual machine Completed; Summary có Hard disk 2, 100 GB, `Infra_SVR.01` | Nếu đã làm bước 3: rollback bước 3 trước. Sau đó Edit Settings → xóa Hard disk 2 (kèm file; mất dữ liệu trên disk 2) |
| 2 | Trong VM (root): khối A | Có đúng 1 disk mới 100G, không partition, không filesystem; `/data` chưa tồn tại hoặc rỗng | Chỉ đọc, trừ lệnh rescan SCSI |
| 3 | Trong VM (root): khối B, chỉ chạy khi khối A xác nhận disk mới là `/dev/sdb` | `df -h /data` khoảng 100G; `mount -a` không lỗi | `umount /data`; xóa dòng `/data` trong `/etc/fstab`; `vgremove vg_data` (mất dữ liệu trên disk 2) |

Khối A:
```bash
for h in /sys/class/scsi_host/host*/scan; do echo "- - -" > "$h"; done
lsblk -f; lsblk -d -o NAME,SIZE,TYPE
wipefs /dev/sdb          # không in gì = disk trống
ls -la /data; grep -n data /etc/fstab
```
Khối B:
```bash
set -e
cp -a /etc/fstab /etc/fstab.bak-20261209
pvcreate /dev/sdb
vgcreate vg_data /dev/sdb
lvcreate -n lv_data -l 100%FREE vg_data
mkfs.xfs /dev/vg_data/lv_data
mkdir -p /data
echo '/dev/mapper/vg_data-lv_data /data xfs defaults,nofail 0 0' >> /etc/fstab
mount -a
df -h /data
```
Dán khối B vào file rồi chạy `bash <file>`, không dán thẳng vào shell đang đăng nhập (`set -e` sẽ đóng phiên nếu có lỗi). Quyền thư mục cho user chạy ứng dụng: anh Phong / team App tự đặt.

## Phê duyệt
- Người duyệt: Đăng, gõ "DUYỆT CR-UCRMV5-DISK" (áp dụng cho bước 1; bước 2–3 do người có root trong VM chạy).
- Thời điểm duyệt:

## Kết quả thực tế

## Việc còn mở
- Anh Phong xác nhận máy và mount point.
- Nếu sau này dựng App02 (HA), hình ảnh trên disk riêng của App01 sẽ không có ở App02; cần team App chốt cách dùng chung.
