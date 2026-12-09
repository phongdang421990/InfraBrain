---
type: change
status: cancelled   # 2026-12-09 10:11 Đăng: đúng là máy Duy Tân 172.31.185.80
risk: Thấp
window: "Giờ hành chính, không cần tắt VM"
systems: [PROD_uCRMv5_APP 10.199.185.90]
customer: BaseBS (uCRM v5 Cloud)
updated: 2026-12-09
tags: [change, ucrm-v5, vm, disk, storage, fhn02]
---
# CR-UCRMV5-CLOUD-DISK: thêm disk 100 GB cho PROD_uCRMv5_APP (Cloud, PVB)

Liên quan: [[FHN02]] · [[2026-12-09-them-disk-100G-vtb-ucrmv5-app01]] (CR đang dùng)

> **Đã hủy 2026-12-09, chưa thực hiện bước nào.** Đăng xác nhận lại: máy cần thêm là 172.31.185.80 ở Duy Tân.

## Mục tiêu và lý do
Anh Phong (Phong Tran Hong) nhắn Đăng 2026-12-09 09:45: thêm 1 disk 100G trên uCRM v5 để lưu trữ hình ảnh. Đăng xác nhận 10:01: máy ở Cloud PVB.

## Hiện trạng (live 2026-12-09 khoảng 10:05–10:07, vSphere Client `vcsa.hn02basebs.com`, chỉ đọc)
- VM `PROD_uCRMv5_APP_10.199.185.90` (vm-3024), host 10.199.110.23, Powered On, Oracle Linux 8, 4 vCPU / 8 GB, DNS Name **`ucrmv5-app`**.
- 1 disk 60 GB Thick Provision Lazy Zeroed trên `UnityHN02_LUN02`, SCSI controller 0 VMware Paravirtual. Không có snapshot.
- `UnityHN02_LUN02`: còn 4,57 / 10 TB (dùng khoảng 54%), Normal. Thêm 100 GB thì dùng khoảng 55%.

⚠️ **Hostname lệch:** `df -h` anh Phong gửi chạy trên `ucrmv5-app01`. Tên này trùng với máy VTB ở Duy Tân (172.31.185.80).

| VM ở PVB | DNS Name | RAM | Disk |
|---|---|---|---|
| PROD_uCRMv5_APP .185.90 | ucrmv5-app | 8 GB | 60 GB |
| PROD_uCRMv5_Node02 .185.91 | ucrmv5-node02 | 8 GB | 60 GB |
| PROD_uCRMv5_Share .185.92 | ucrmv5-share01 | 6 GB | 200 GB |
| PROD_uCRMv5_Unify01 .185.93 | ucrmv5-unify01 | 8 GB | 120 GB |
| PROD_uCRMv5_DWH_APP01 .185.96 | v5-dwh-app01 | 8 GB | 120 GB |

Chưa xem DNS Name của các VM DB.

## Phạm vi ảnh hưởng
- Hệ thống: `PROD_uCRMv5_APP`. Không đụng disk 1.
- Gián đoạn: Không (hot-add, không reboot).
- Thông báo cho: anh Phong.

## Điều kiện tiên quyết
- [ ] Anh Phong xác nhận IP máy cần thêm (10.199.185.90) và mount point (CR ghi tạm `/data`).
- [ ] Ngay trước bước 1: VM vẫn 1 disk, không snapshot, `UnityHN02_LUN02` còn trên 4 TB.

## Các bước thực hiện
| # | Lệnh | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 1 | vSphere Client: VM → Edit Settings → Add New Device → Hard Disk. Size 100 GB, Location `UnityHN02_LUN02`, Thick Provision Lazy Zeroed (giống disk 1), SCSI controller 0 → OK | Task Reconfigure virtual machine Completed; Summary có Hard disk 2, 100 GB, `UnityHN02_LUN02` | Nếu đã làm bước 3: rollback bước 3 trước. Sau đó Edit Settings → xóa Hard disk 2 (kèm file; mất dữ liệu trên disk 2) |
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
- Người duyệt: Đăng, gõ "DUYỆT CR-UCRMV5-CLOUD-DISK" (áp dụng cho bước 1; bước 2–3 do người có root trong VM chạy).
- Thời điểm duyệt:

## Kết quả thực tế

## Việc còn mở
- Anh Phong xác nhận IP máy và mount point.
- Cụm Cloud có Node02 và VM Share 200 GB. Hình ảnh đặt trên disk riêng của APP thì Node02 không tự thấy; hỏi anh Phong có định dùng Share không.
