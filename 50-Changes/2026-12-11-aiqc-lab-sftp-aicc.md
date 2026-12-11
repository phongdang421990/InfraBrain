---
type: change
status: draft
risk: Thấp
window: Bất kỳ lúc nào (LAB, không ảnh hưởng cuộc gọi)
systems: [AICC-LAB, AIQC]
customer:
updated: 2026-12-11
tags: [change, aiqc, aicc, lab, sftp]
---
# CR-LAB-AIQC-SFTP: cho AIQC LAB kéo file ghi âm AICC LAB qua SFTP chỉ đọc

## Mục tiêu và lý do
- Pha 1 của việc nối [[AIQC]] với [[AICC-LAB]] (Đăng quyết định 03/12): AIQC chấm điểm cuộc gọi đã ghi âm của AICC LAB. AIQC dùng Ingestion Source loại `sftp` để kéo file về.
- Kho ghi âm của AICC (xác minh 10–11/12): `/mnt/data/recordings/<tenant-slug>/YYYY/MM/DD/<uuid>.mp3` trên .202. File thuộc `freeswitch`, quyền `664`; thư mục `775`. Tenant LAB là `test`.
- Đọc từ source AIQC 1.0.1 (`Backend/Services/Qc/Ingestion/QcSourceDownloaders.cs`, class `QcSftpDownloader`, dùng SSH.NET):
  - **Chỉ xác thực bằng mật khẩu** (không có private key).
  - Chỉ `ListDirectory` và `DownloadFile`, không xoá hay đổi tên file nguồn. Vì vậy SFTP chỉ đọc là đủ.
  - **Không kiểm host key** của máy nguồn. Ở LAB chấp nhận được; prod cần ghi nhận rủi ro MITM.
- Thư mục theo ngày `{yyyy}/{MM}/{dd}` được hỗ trợ (CHANGELOG 2026-10-20).
- **Đăng quyết định 11/12:** Đăng có toàn quyền trên LAB AICC/AIQC. Không cần hỏi hay báo anh Khôi, anh Kiệt.

## Phạm vi ảnh hưởng
- [[AICC-LAB]] .202:
  - Thêm user hệ thống `aiqcrec` (shell `nologin`).
  - Thêm thư mục `/srv/aiqc-sftp` và bind mount **read-only** `/mnt/data/recordings` vào `/srv/aiqc-sftp/recordings` (thêm 2 dòng vào `/etc/fstab`).
  - Thêm khối `Match` ở cuối `/etc/ssh/sshd_config`, rồi `systemctl reload ssh`.
- [[AIQC]] .107: tạo 1 Ingestion Source qua web.
- Gián đoạn: **không**.
  - `reload ssh` giữ nguyên các phiên SSH đang mở.
  - Không restart AICC hay FreeSWITCH.
  - Bind mount chỉ đọc nên không đụng tới việc ghi file của FreeSWITCH.
- Rủi ro chính: cấu hình sshd sai làm hỏng SSH vào .202. Cách chặn:
  - chạy `sshd -t` trước khi reload, lỗi thì tự trả file cũ về và **không reload**;
  - kiểm bằng `sshd -T -C` để chắc root không bị ảnh hưởng;
  - giữ phiên SSH đang mở cho tới khi verify xong.
- Thông báo cho: không cần (Đăng quyết định 11/12).

## Thiết kế
| Mục | Giá trị | Lý do |
|---|---|---|
| User | `aiqcrec`: `useradd --system`, home `/`, shell `/usr/sbin/nologin`, mật khẩu do Đăng đặt (≥ 16 ký tự, lưu password manager) | AIQC chỉ hỗ trợ mật khẩu |
| Chroot | `/srv/aiqc-sftp`, `root:root 755` | sshd bắt thư mục chroot phải thuộc root và không cho group ghi. `/mnt/data/recordings` thuộc `freeswitch`, mode 775, nên không chroot thẳng vào đó được |
| Dữ liệu | Bind mount `bind,ro,nofail`: `/mnt/data/recordings` → `/srv/aiqc-sftp/recordings` | Chỉ đọc ở mức mount. `nofail` để lỗi mount không chặn boot |
| sshd | `Match User aiqcrec Address 172.23.90.107` → `ChrootDirectory`, `ForceCommand internal-sftp -R` (chỉ đọc), tắt forwarding/TTY/tunnel. Từ IP khác: `DenyUsers aiqcrec`. Khối chèn ở **cuối** `sshd_config`, đóng bằng `Match all` | Chỉ AIQC đăng nhập được, và chỉ dùng được SFTP đọc |
| Quyền đọc | Đọc qua quyền "other" (file 664, thư mục 775). **Không đổi** quyền hay group, không đụng ACL của kho | Không ảnh hưởng AICC |
| Đường dẫn nhìn từ AIQC | `/recordings/test/{yyyy}/{MM}/{dd}` | Đường dẫn bên trong chroot |

## Điều kiện tiên quyết
- [x] Backup: script chép `sshd_config` và `fstab` vào `/root/CR-LAB-AIQC-SFTP-<thời gian>/` (quyền 700) trước khi sửa.
- [ ] Đăng chuẩn bị sẵn mật khẩu cho `aiqcrec` (≥ 16 ký tự), không trùng mật khẩu root (#156). Lưu vào password manager.
- [ ] Phần B: AIQC LAB đã có tenant. Ngày 03/12 vault ghi "chưa có tenant". Nếu vẫn chưa có thì Đăng tạo tenant trước, việc này là cấu hình nghiệp vụ, không thuộc CR này.

## Cách chạy phần A
- File chạy: `C:\Users\DevMaster\AppData\Local\Temp\claude\s\443596494954\scratchpad\aicc\cr-aiqc-sftp.cmd`, mở trong một tab Terminal.
- Lệnh trong file: `ssh -t root@172.23.90.202 "echo <base64 của cr-aiqc-sftp.sh> | base64 -d > /root/cr-aiqc-sftp.sh && bash /root/cr-aiqc-sftp.sh; rm -f /root/cr-aiqc-sftp.sh"`.
- Đăng nhập mật khẩu root .202 **ngay** (sshd ngắt sau khoảng 2 phút), rồi nhập mật khẩu mới của `aiqcrec` hai lần ở dấu nhắc `passwd`. Claude không thấy, không lưu mật khẩu.

## Các bước thực hiện
### A. Trên .202 (script `cr-aiqc-sftp.sh`, có lỗi là dừng)
| # | Lệnh | Verify (mong đợi) | Rollback |
|---|---|---|---|
| A1 | Kiểm tra trước: chưa có user `aiqcrec`, chưa có `/srv/aiqc-sftp`, `fstab` chưa có dòng nào; `sshd_config` và `sshd_config.d` chưa có `Match`; `sshd -t` OK. In bản `openssh-server`, `getfacl` của kho, số file của tenant `test` theo tháng | Không có dòng `DUNG:` | Không cần (chỉ đọc) |
| A2 | `cp -a /etc/ssh/sshd_config /etc/fstab /root/CR-LAB-AIQC-SFTP-<ts>/` | Có 2 file trong thư mục backup | Không cần |
| A3 | `useradd --system --no-create-home --home-dir / --shell /usr/sbin/nologin aiqcrec`; `passwd aiqcrec` (Đăng nhập) | `id aiqcrec` có; `passwd: password updated successfully` | `userdel aiqcrec` |
| A4 | `install -d -o root -g root -m 755 /srv/aiqc-sftp /srv/aiqc-sftp/recordings`. Thêm vào `/etc/fstab` dòng chú thích `# CR-LAB-AIQC-SFTP …` và dòng `/mnt/data/recordings /srv/aiqc-sftp/recordings none bind,ro,nofail 0 0`. Chạy `systemctl daemon-reload` rồi `mount /srv/aiqc-sftp/recordings` | `findmnt` có `ro`. `touch` vào mount **không** được. `runuser -u aiqcrec` liệt kê thư mục và đọc được 1 file mp3 | `umount /srv/aiqc-sftp/recordings`; xoá 2 dòng có `CR-LAB-AIQC-SFTP` trong `/etc/fstab` (hoặc chép lại bản backup); `systemctl daemon-reload`; `rmdir /srv/aiqc-sftp/recordings /srv/aiqc-sftp` |
| A5 | Thêm khối `Match` ở cuối `sshd_config` (xem Thiết kế). `sshd -t` lỗi thì tự chép lại bản backup và dừng. `sshd -T -C` cho 3 trường hợp. `systemctl reload ssh` | (1) aiqcrec từ .107: `chrootdirectory /srv/aiqc-sftp`, `forcecommand internal-sftp -R`, `allowtcpforwarding no`, `permittty no`. (2) aiqcrec từ IP khác: `denyusers aiqcrec`. (3) root: `chrootdirectory none`, `permitrootlogin yes`, như cũ. `systemctl is-active ssh` = `active` | `cp -a /root/CR-LAB-AIQC-SFTP-<ts>/sshd_config /etc/ssh/sshd_config && sshd -t && systemctl reload ssh` |
| A6 | Giữ phiên cũ, mở **một phiên SSH root mới** vào .202 | Đăng nhập root bình thường | Dùng phiên cũ chạy rollback A5 |

### B. Trên AIQC .107 (web, Đăng thao tác; Claude điền giúp các ô không bí mật nếu Đăng muốn)
| # | Việc | Verify (mong đợi) | Rollback |
|---|---|---|---|
| B1 | Tenant AIQC → Ingestion Sources → tạo mới: loại **SFTP**, Host `172.23.90.202`, Port `22`, Username `aiqcrec`, Password (**Đăng tự nhập**), Remote path `/recordings/test/{yyyy}/{MM}/{dd}`, mẫu file `*.mp3`, Max recordings per run `30`. Chạy tay trước, chưa đặt lịch. Backfill from: chọn theo số file của tenant `test` mà A1 in ra | Lưu được, không báo lỗi path | Xoá source |
| B2 | Bấm **Test connection** | Kết nối OK, thấy số file (có thể bằng 0 nếu hôm qua và hôm nay `test` không có cuộc gọi) | — |
| B3 | Bấm **Sync now**, xem run timeline | Có recording `Imported`; không có `Failed` vì lỗi quyền | Xoá các recording vừa kéo về (nếu cần) |

Ngoài phạm vi CR này:
- Chấm điểm cần AI key (#54, ngày 03/12 chưa có Gemini key).
- Metadata agent và số gọi cần file `.xlsx`/`.csv`, AICC không tự sinh.
- Pha 2: webhook/ESL và SIPREC L2.

## Phê duyệt
- Người duyệt: Đăng
- Thời điểm duyệt: 2026-12-11 (Đăng gõ "DUYỆT CR-LAB-AIQC-SFTP" sau khi xem tóm tắt CR)

## Kết quả thực tế

## Việc còn mở
- Metadata cho recording kéo từ AICC (agent, số gọi, chiều gọi). Tên file chỉ là UUID.
- Prod: AIQC không kiểm host key SFTP; mật khẩu nguồn lưu trong DB AIQC, mã hoá bằng `Encryption:Key`.
- Xoá thư mục backup `/root/CR-LAB-AIQC-SFTP-*` khi không cần nữa.
