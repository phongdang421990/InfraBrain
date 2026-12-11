---
type: change
status: done
risk: Thấp (chỉ tạo 2 VM mới từ template, không đổi host/vSwitch/FortiGate, không đụng uat-wfm đang chạy)
window: "Giờ hành chính. Không gián đoạn dịch vụ nào"
systems: [WFM UAT 2 VM (mới), ESXi 10.179.110.25, ESXi 10.179.110.26, SvrApp.05-Local.01, SvrApp.06-Local.01, port group PCCE3_UAT (VLAN 245), template Ol8.10-update-12012026]
customer: "[[VietinBank]]"
updated: 2026-12-11
tags: [change, wfm, vietinbank, uat, fhn01, oracle-linux]
---
# CR-WFM-UAT2-VM: cấp 2 VM Oracle Linux 8.10 (app + db) cho WFM UAT VTB

Liên quan: [[WFM]] · [[VietinBank]] · [[FHN01]] · bản UAT hiện tại [[2026-12-03-wfm-uat-vtb]], [[2026-12-04-wfm-uat-vtb-app]] · [[open-questions]] #146

## 0. Tóm tắt
- **Đề bài:** ngày 11/12, anh QuangBA và anh Thanh muốn dựng lại WFM UAT theo cách deploy chuẩn của team (không dùng Docker), trên 2 VM Oracle Linux 8.10. Anh Phong cho biết anh Thanh sẽ họp để trao đổi lại. **Đăng chốt (chat 11/12):** "cấp 1 app 1 db theo tài liệu anh Thanh trên UAT, cài Oracle Linux 8.10".
- **Phạm vi CR này:** tạo 2 VM, OS OL 8.10 chạy được (IP, tên, giờ, đĩa, định danh riêng), rồi bàn giao cho anh Quang. **Không** cài PostgreSQL, Redis, .NET, nginx, WFM; không tạo bản ghi DNS, không cấp chứng chỉ (anh Quang hoặc CR sau).
- **Không đụng** VM `UAT_WFM_172.31.245.120` đang chạy. Tắt/xoá nó là CR riêng, sau khi bản mới chạy ổn.
- **Sizing theo tài liệu anh Thanh** (Hướng dẫn triển khai tổng thể AI-WFM 1.0, §4 "HA (Production)", [TL L121–122]): `app-01` 8 vCPU · 16 GB · 100 GB; `db-01` 8 vCPU · 32 GB · 100 GB OS + 400 GB SSD. UAT dùng 1 bản mỗi tầng.

## 1. Kiểm tra tài nguyên (live 11/12 ~14:30–14:45, vSphere Client, phiên `dangtp@ccxbasebs.com`, chỉ đọc)
| Mục | Giá trị | Sau CR |
|---|---|---|
| Host .25 (cluster A-App) | Consumed Memory 74%, CPU 11% | `db-01` 32 GB → khoảng 82% [SL: tính theo 383 GB như các R650xs khác] |
| Host .26 | Memory 72%, CPU 20%; đang chạy `uat-wfm` (32 GB, shares Low) | `app-01` 16 GB → khoảng 76% |
| Host khác | .21 79%, .22 71% (NTP lệch +8h, tránh), .23 70% và .24 62% (đã giữ chỗ cho 2 VM WFM PROD chưa bật) | Không dùng |
| `SvrApp.05-Local.01` (local của .25, xác minh tab Hosts) | 6,54 TB, trống 2,55 TB | `db-01` 500 GB thin |
| `SvrApp.06-Local.01` (local của .26) | 439 GB, trống 380,57 GB; `uat-wfm` đã cấp phát 280 GB thin | `app-01` 100 GB thin → cấp phát 380/439 GB |
| Template `Ol8.10-update-12012026` (vm-1030, folder Infra's VMs, đăng ký trên .22) | 4 vCPU, 4 GB, 1 đĩa 60 GB, NIC `PCCE3_UAT` (disconnected), VM version 13, Guest OS khai "Other Linux (64-bit)", open-vm-tools 12389 | Nguồn clone; không sửa template |
| IP `172.31.245.121`, `.122` | Ping không trả lời, không có PTR trên DNS .20, vCenter Search "172.31.245.12" chỉ ra `UAT_WFM_172.31.245.120`. Đối chứng: .120 và .20 ping được (VPN thông) | Cấp cho `app-01`, `db-01` |

**Rủi ro chấp nhận (như `uat-wfm`):** cụm A-App tắt HA và DRS, VM nằm trên đĩa local. Host chết thì VM dừng tới khi sửa host. Chấp nhận được với UAT.

## 2. Thiết kế
| Mục | `app-01` | `db-01` |
|---|---|---|
| Tên VM | `UAT_WFM_App01_172.31.245.121` | `UAT_WFM_DB01_172.31.245.122` |
| Hostname | `uat-wfm-app01.pcce3uat.com` | `uat-wfm-db01.pcce3uat.com` |
| Host / datastore | 10.179.110.26 / `SvrApp.06-Local.01` | 10.179.110.25 / `SvrApp.05-Local.01` |
| Folder | `VTB UAT's VMs` (cùng `uat-wfm`) | như `app-01` |
| vCPU / RAM | 8 (1 socket × 8 core) / 16 GB, shares CPU và RAM **Low**, không reservation | 8 (1 × 8) / 32 GB, shares Low |
| Đĩa | Đĩa 1 (từ template) nới 60 → **100 GB** | Đĩa 1 nới 60 → **100 GB**; thêm đĩa 2 **400 GB Thin**, để trống cho anh Quang chọn điểm mount PostgreSQL |
| NIC | `PCCE3_UAT`, bỏ tick Connect At Power On tới bước 6 | như `app-01` |
| Mạng | `172.31.245.121/24`, GW `.1`, DNS `172.31.245.20`, search `pcce3uat.com`, NTP `172.31.245.20` | `172.31.245.122/24`, còn lại như `app-01` |
| Notes | `WFM UAT app-01 (OL 8.10), CR-WFM-UAT2-VM 2026-12-11, bàn giao anh QuangBA` | `WFM UAT db-01 (OL 8.10), CR-WFM-UAT2-VM 2026-12-11, bàn giao anh QuangBA` |

Lệch tài liệu, có lý do: tài liệu ghi OS "Ubuntu 24.04 hoặc RHEL 9", ở đây OL 8.10 theo yêu cầu của anh Quang (chuẩn deploy của team). .NET 10 và PostgreSQL 16/17 trên OL 8 cần anh Quang xác nhận gói [KTC].

## 3. Gate
| Gate | Điều kiện | Ai | Trạng thái |
|---|---|---|---|
| G1. IP trống | FortiGate FHN1: `get system arp \| grep 172.31.245.12` không có .121, .122 | Đăng | Mở (ping, PTR, vCenter đã đạt 11/12) |
| G2. Tài khoản template | Anh Tín đã cấp mật khẩu root template cho Đăng (Đăng giữ, không vào vault). **Đăng chốt 11/12:** đăng nhập bằng mật khẩu đó; không được thì reset root trên bản clone bằng `rd.break` (Khối R). Dù cách nào, root 2 VM đều đổi sang mật khẩu mới, khác nhau, lưu password manager. Template giữ nguyên | Đăng | **Đạt** (quyết định 11/12) |
| G3. Phân vai | Anh Quang nhận 2 VM sau bước 9, tự cài phần mềm | Đăng / anh Quang | Mở (chờ họp với anh Thanh) |

## 4. Các bước
Claude thao tác vCenter qua Chrome trong phiên Đăng đã đăng nhập. Console VM: Claude thao tác GRUB và gõ lệnh ở Khối R; **lệnh `passwd` do Đăng tự gõ mật khẩu**; sau đó Đăng tự đăng nhập root, Claude gõ các khối còn lại (không có secret). Mỗi bước chạy cho từng VM, xong VM này mới sang VM kia.

| # | Việc | Verify (mong đợi) | Rollback |
|---|---|---|---|
| 0 (5') | Chỉ đọc: kiểm lại RAM .25/.26, datastore trống, vCenter Search tên/IP mới; Đăng chạy G1 | .25 còn ≥ 60 GB RAM, .26 ≥ 40 GB; Search rỗng; G1 rỗng | — |
| 1 (10') | Template → **Clone to Virtual Machine**: tên, folder, host, datastore theo §2, disk format **Thin**, **không** customize guest, **không** power on | Task Clone Completed; VM ở đúng host/datastore | Delete from Disk **đúng tên VM** |
| 2 (10') | **Edit Settings** VM vừa clone: CPU 8 (Cores per Socket 8), RAM theo §2, Shares Low (CPU, RAM); Hard disk 1 = 100 GB; `db-01` thêm Hard disk 400 GB Thin; NIC `PCCE3_UAT`, bỏ tick Connected và Connect At Power On; Notes theo §2 | Summary đúng §2 | Sửa lại hoặc Delete from Disk |
| 3a (5') | Mở Web Console **trước**, rồi Power On. Đăng đăng nhập `root` bằng mật khẩu anh Tín cấp (Đăng tự gõ). **Tối đa 2 lần sai** (tránh khoá tài khoản nếu template bật faillock). Vào được: Đăng chạy `passwd root` đặt mật khẩu mới ngay, bỏ qua 3a-R | Đăng nhập được; `passwd` báo `all authentication tokens updated successfully` | Power Off |
| 3a-R (15') | Chỉ khi 3a sai 2 lần: Restart Guest từ console (Ctrl+Alt+Del), bắt màn hình GRUB, chạy **Khối R** (reset root). Lần boot tiếp theo SELinux relabel tự chạy rồi reboot 1 lần | Đăng nhập root bằng mật khẩu mới được | Power Off, Delete from Disk, clone lại. GRUB có mật khẩu hoặc đĩa LUKS → dùng nhánh rescue ở Khối R |
| 3b (10') | Đăng đăng nhập root. **Khối S** và **Khối U** (chỉ đọc) | OL 8.10; NIC chưa có link; đĩa 100 GB (`db-01` thêm 400 GB trống); danh sách user/key/sudo/repo ghi vào Kết quả | Power Off |
| 3c (5') | Chỉ khi Khối U thấy `authorized_keys` hoặc user lạ: **Khối U-FIX** (đổi tên file key thành `.bak-cr`, khoá user lạ bằng `usermod -L`, không xoá). Claude báo danh sách, Đăng xác nhận trong chat trước khi chạy | Khối U chạy lại không còn key/user lạ hoạt động | `mv` ngược `.bak-cr`; `usermod -U` |
| 4 (10') | **Khối ID**: đổi hostname, sinh lại `machine-id` và SSH host key | `hostnamectl` đúng tên; `/etc/machine-id` khác template; 3 key mới trong `/etc/ssh` | Power Off, Delete from Disk |
| 5 (10') | **Khối G**: nới phân vùng và LV root lên hết 100 GB. Khối tự dừng nếu bố cục đĩa không như Khối S cho thấy | `df -h /` khoảng 96–98 GB | Không lùi được việc nới; nếu lỗi: Delete from Disk, clone lại |
| 6 (10') | **Khối N** (IP tĩnh). Xong mới tick **Connected** trên vCenter | `ip -br a` đúng IP; ping GW .1 và DNS .20; `getent hosts uat-awds.pcce3uat.com` ra .53 | Bỏ tick Connected; `nmcli con mod … ipv4.method auto` |
| 7 (5') | **Khối T** (chrony về .20) | `chronyc tracking`: Leap status Normal, offset < 1 s | Khôi phục `/etc/chrony.conf.bak-cr` |
| 8 (2') | Đăng xác nhận mật khẩu root mới của 2 VM đã lưu password manager (đặt ở bước 3a hoặc 3a-R) | Đăng xác nhận | — |
| 9 (5') | **Khối I** (chỉ đọc, kiểm luồng cho anh Quang) | In mã/OK cho GitLab, HDS, Finesse, db-01 từ app-01 | — |
| 10 | Ghi kết quả, cập nhật [[FHN01]], [[WFM]]; báo anh Quang IP + cách nhận tài khoản | — | — |

### Khối R (reset root trên bản clone, OL 8; chỉ dùng ở bước 3a-R)
1. Web Console: khi menu GRUB hiện, chọn kernel mặc định, bấm `e`.
2. Dòng bắt đầu bằng `linux`: xuống cuối dòng, thêm ` rd.break` (nếu có `rhgb quiet` thì giữ nguyên). Bấm Ctrl+X.
3. Tại dấu nhắc `switch_root:/#`:
```bash
mount -o remount,rw /sysroot
chroot /sysroot
passwd root          # Đăng tự gõ mật khẩu mới 2 lần
touch /.autorelabel
exit
exit
```
4. VM boot tiếp, SELinux relabel (vài phút) rồi tự reboot. Đăng nhập root bằng mật khẩu mới.

**Nhánh rescue** (GRUB đòi mật khẩu, hoặc không thấy menu GRUB): Power Off, gắn CD `[Infra_SVR.01] ISO-/OracleLinux-R8-U10-x86_64-boot.iso` (Connected, Connect At Power On), Force EFI/BIOS setup → boot CD → Troubleshooting → Rescue a Oracle Linux system → chọn 1 (Continue) → `chroot /mnt/sysroot` → `passwd root` (Đăng gõ) → `touch /.autorelabel` → `exit` → `reboot`; sau đó bỏ CD. Gặp LUKS (hỏi passphrase): **dừng**, bỏ template, sửa CR sang cài sạch.

### Khối S (chỉ đọc)
```bash
cat /etc/oracle-release; uname -r
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT
pvs; vgs; lvs; df -hT /
ip -br a; nmcli -t -f NAME,DEVICE con show
hostnamectl | head -3; systemctl is-active chronyd firewalld sshd; getenforce
which growpart || echo NO_GROWPART
```

### Khối U (chỉ đọc: template có gì lạ)
```bash
awk -F: '$7 !~ /(nologin|false|sync|shutdown|halt)$/ {print $1,$3,$6,$7}' /etc/passwd
ls -la /root/.ssh /home/*/.ssh 2>/dev/null; wc -l /root/.ssh/authorized_keys /home/*/.ssh/authorized_keys 2>/dev/null
grep -rv '^#' /etc/sudoers.d/ 2>/dev/null; getent group wheel
sshd -T | grep -Ei '^(permitrootlogin|passwordauthentication|pubkeyauthentication) '
dnf -q repolist 2>&1 | head; crontab -l 2>/dev/null; ls /etc/cron.d
```

### Khối U-FIX (chỉ chạy sau khi Đăng xác nhận danh sách)
```bash
F=<đường dẫn authorized_keys lạ>; mv "$F" "$F.bak-cr"
U=<user lạ>; usermod -L "$U"; chage -E0 "$U"
```

### Khối ID
```bash
NAME=uat-wfm-app01.pcce3uat.com   # db-01: uat-wfm-db01.pcce3uat.com
hostnamectl set-hostname "$NAME"
rm -f /etc/machine-id && systemd-machine-id-setup
rm -f /etc/ssh/ssh_host_* && ssh-keygen -A && systemctl restart sshd
hostnamectl | head -3; cat /etc/machine-id; ls /etc/ssh/ssh_host_*_key.pub
```

### Khối G (nới đĩa OS; giả định bố cục OL chuẩn: `/dev/sda2` là PV, LV root XFS)
Claude chỉ chạy khi Khối S cho thấy đúng bố cục này. Khác thì dừng, sửa CR và xin duyệt lại.
```bash
set -e
[ "$(lsblk -bndo SIZE /dev/sda)" = "107374182400" ] || { echo STOP_DISK_NOT_100G; exit 1; }
pvs --noheadings -o pv_name | tr -d ' ' | grep -qx /dev/sda2 || { echo STOP_PV_NOT_SDA2; exit 1; }   # rev 2: pvs in thêm khoảng trắng cuối dòng
ROOTLV=$(findmnt -no SOURCE /)
[ "$(findmnt -no FSTYPE /)" = "xfs" ] || { echo STOP_ROOT_NOT_XFS; exit 1; }
if which growpart >/dev/null 2>&1; then growpart /dev/sda 2; else echo Fix | parted ---pretend-input-tty /dev/sda resizepart 2 100%; fi
pvresize /dev/sda2
lvextend -r -l +100%FREE "$ROOTLV"
lsblk /dev/sda; df -hT /
```

### Khối N
```bash
CON="<tên connection theo Khối S>"
IP=172.31.245.121   # db-01: 172.31.245.122
nmcli con mod "$CON" ipv4.method manual ipv4.addresses $IP/24 ipv4.gateway 172.31.245.1 \
  ipv4.dns 172.31.245.20 ipv4.dns-search pcce3uat.com ipv6.method disabled connection.autoconnect yes
nmcli con up "$CON"
ip -br a; ip r
# sau khi tick Connected trên vCenter:
ping -c2 172.31.245.1; ping -c2 172.31.245.20; getent hosts uat-awds.pcce3uat.com
```

### Khối T
```bash
cp -a /etc/chrony.conf /etc/chrony.conf.bak-cr
sed -i -E 's/^(pool|server) /#\1 /' /etc/chrony.conf
echo 'server 172.31.245.20 iburst' >> /etc/chrony.conf
systemctl restart chronyd; sleep 20; chronyc sources; chronyc tracking | grep -E 'Leap|System time'
timedatectl | grep -E 'Time zone|synchronized'
```
Múi giờ: nếu chưa là `Asia/Ho_Chi_Minh` thì `timedatectl set-timezone Asia/Ho_Chi_Minh`.

### Khối I (chỉ đọc, từ `app-01`)
```bash
curl -sk -o /dev/null -w 'gitlab %{http_code}\n' --max-time 5 https://10.189.120.23/
for t in 172.31.245.53:1433 172.31.245.56:8445 172.31.245.56:5223 172.31.245.122:22; do
  timeout 3 bash -c "</dev/tcp/${t%:*}/${t#*:}" && echo "$t OK" || echo "$t FAIL"; done
dnf -q repolist 2>&1 | head -5
```
GitLab trả mã HTTP (200/302) là runner trên VM dùng được; `FAIL`/000 thì ghi vào Việc còn mở (CR mạng riêng, net-warden).

## 5. Rollback tổng
Power Off rồi **Delete from Disk** đúng 2 VM `UAT_WFM_App01_172.31.245.121`, `UAT_WFM_DB01_172.31.245.122`. Không ảnh hưởng `uat-wfm` hay template.

## 6. Việc còn mở
- [x] Bản ghi A/PTR `uat-wfm-app01`, `uat-wfm-db01` trên DNS AD UAT: xong 11/12 16:17 theo [[2026-12-11-wfm-uat2-dns]].
- [ ] Chứng chỉ CA UAT cho tên mới (nếu dùng HTTPS bằng tên khác `uat-wfm`).
- [ ] Anh Quang: vá OS (`dnf update`), firewalld, cài PostgreSQL/Redis/.NET/nginx, mount đĩa 400 GB của `db-01`.
- [ ] Tài khoản HDS `wfmuser2` và supervisor Finesse `80090` dùng lại được; chuyển tenant/cấu hình (31 user UCRMV4, Tuân thủ) sang bản mới.
- [ ] Sau khi bản mới chạy ổn: CR tắt và xoá `UAT_WFM_172.31.245.120`; thu hồi chứng chỉ cấp nhầm cho `Administrator` (khoá nằm trên VM đó).
- [ ] Guest OS khai trong vCenter là "Other Linux (64-bit)" theo template; đổi sang Oracle Linux nếu ESXi 6.5 có mục phù hợp (không bắt buộc).
- [x] **Bước 8:** Đăng xác nhận 4 mật khẩu (root và `baseuser` của `app-01`, `db-01`) đã lưu password manager (chat 11/12).
- [ ] Báo anh QuangBA (Claude soạn nháp, Đăng gửi): IP, hostname, cách nhận tài khoản; nhắc SSH đang cho root login và mật khẩu (như template), anh Quang siết lại khi cài (key, `PermitRootLogin no`).
- [x] Template mới `Ol8.10-update-11122026` từ app-01 sau khi anh Quang `dnf update` xong, đã xóa template cũ `Ol8.10-update-12012026` (11/12 17:15), giữ mật khẩu root app-01: [[2026-12-11-ol8-template-moi]].
- [ ] app-01 đã cài kernel 4.18.0-553.193.1 nhưng vẫn chạy 553.89.1 (`NEEDS_REBOOT`). Việc reboot để anh Quang quyết.
- [ ] Mỗi VM còn `/root/x.sh` (file tạm chứa khối lệnh cuối cùng, không có secret) và `/.autorelabel` (vô hại vì SELinux Disabled). Anh Quang hoặc Đăng tự xoá khi tiện.
- [ ] `dnf repolist` chỉ liệt kê repo; chưa thử tải gói qua Internet/proxy (anh Quang kiểm khi `dnf update`).

## Phê duyệt
- Mã duyệt: **"DUYỆT CR-WFM-UAT2-VM"**
- Người duyệt: Đăng (chat: "DUYỆT CR-WFM-UAT2-VM")
- Thời điểm duyệt: 2026-12-11 15:08

## Kết quả thực tế
| Bước | Thời gian | Chi tiết | Đạt? |
|---|---|---|---|
| 0 (khảo sát trước, chỉ đọc) | 11/12 ~14:30–14:45 | Xem §1 | Đạt |
| 0 (thực thi) | 11/12 15:09 | vCenter: host .25 RAM trống 99,35/383,21 GB (≥ 60 đạt), .26 trống 105,61/382,62 GB (≥ 40 đạt); SvrApp.05-Local.01 trống 2,55 TB, SvrApp.06-Local.01 trống 380,57 GB; Search `UAT_WFM` chỉ ra `UAT_WFM_172.31.245.120` (không trùng tên). G1 (ARP FortiGate) chờ Đăng | Đạt phần vCenter; chờ G1 |
| G1 | 11/12 15:10 | Đăng chạy trên External-Primary (10.179.249.90): `get system arp \| grep 172.31.245.12` → **rỗng** (kể cả .120: entry đã hết hạn vì .120 im lặng). Bổ sung 15:11: Claude ping .120 (trả lời), .121/.122 (không) để FG ARP lại; nhờ Đăng chạy lại grep trước bước 6 (cắm NIC) — host chặn ICMP vẫn phải trả ARP | Đạt (kiểm lại trước bước 6) |
| 1 | 11/12 15:13–15:18 | "New VM from This Template" (template là đối tượng Template): `UAT_WFM_DB01_172.31.245.122` → folder VTB UAT's VMs, host .25, SvrApp.05-Local.01, Thin, không customize, không power on (task 15:13:29–15:14:56 Completed). `UAT_WFM_App01_172.31.245.121` → VTB UAT's VMs, host .26, SvrApp.06-Local.01, Thin (task 15:16:56–15:18:05 Completed). Trang Ready to complete khớp §2 | Đạt |
| 2 | 11/12 15:19–15:21 | Edit Settings: `db-01` 8 vCPU (1×8), 32 GB, CPU/RAM shares Low, Hard disk 1 100 GB, Hard disk 2 400 GB Thin (SCSI 0:1), NIC PCCE3_UAT bỏ Connect At Power On (Summary: disconnected), Notes đặt (Reconfigure 15:19:57, 15:20:17 Completed). `app-01` 8 vCPU (1×8, CPU shares 4000 Low), 16 GB, RAM shares Low, Hard disk 1 100 GB, NIC disconnected, Notes (Reconfigure 15:21:10, 15:21:29 Completed). Ghi nhận từ template: SCSI LSI Logic Parallel, NIC E1000 (giữ nguyên, không đổi ngoài CR) | Đạt |
| 3a (db-01) | 11/12 15:22–15:2x | Power On `db-01` (task 15:22:14 Completed), NIC vẫn disconnected. Web Console: "Oracle Linux Server 8.10, Kernel 4.18.0-553.89.1.el8_10.x86_64", dấu nhắc `oracle-temp login:` (hostname của template). Đăng thử mật khẩu anh Tín cấp: **sai 2 lần** (Đăng báo) → chuyển 3a-R | Không đạt → 3a-R |
| 3a-R (db-01) | 11/12 15:25–15:28 | Send Ctrl+Alt+Delete → menu GRUB hiện (5 kernel/rescue, **không** có mật khẩu GRUB, đếm ngược 5 s, dừng bằng phím Up). `e` trên 4.18.0-553.89.1.el8_10; dòng linux: root=/dev/mapper/ol-root, rd.lvm.lv=ol/root, ol/swap (**không LUKS**). Thêm ` rd.break`, boot bằng **F10** (Ctrl+X từ Chrome không lọt: console nhận phím Ctrl/Shift giả lập không đúng, chữ hoa thành thường, `\|` thành `\\`). `switch_root:/#` → `mount -o remount,rw /sysroot`, `chroot /sysroot`; `touch /.autorelabel` thành công 15:28 (xác nhận rw; làm trước passwd, thứ tự không ảnh hưởng). Đăng gõ `passwd root`: lần 1 "passwords do not match", lần 2 "all authentication tokens updated successfully" (15:3x). Claude `exit` × 2 → boot tiếp (lỗi phụ: DTrace USDT probe daemon FAILED, có sẵn từ template), về `oracle-temp login:` sau ~40 s, không thấy relabel + reboot (kiểm SELinux ở Khối S) | Đạt (chờ Đăng thử đăng nhập) |
| 3b (db-01) | 11/12 15:3x | Đăng đăng nhập root bằng mật khẩu mới: **được**. Web Console không nhận Shift/Ctrl từ Chrome (cả "Enforce US Keyboard Layout"), nên Claude ghi từng khối vào `/root/x.sh` bằng `sed` (ký tự cần Shift mã hoá `\xHH`) rồi `bash /root/x.sh`; nội dung khối giữ nguyên CR. **Khối S:** OL 8.10, kernel 4.18.0-553.89.1.el8_10; SELinux **Disabled** (nên không relabel; `/.autorelabel` còn, vô hại); hostname `oracle-temp`, machine-id `098a6d7d…23e1` (của template); `sda` 100G = sda1 1G `/boot` + sda2 59G PV (VG `ol`: root 55G xfs, swap 4G, PFree 0), còn ~41G chưa phân vùng; `sdb` 400G trống; NIC `ens32` DOWN, connection `ens32`; chronyd/firewalld/sshd active; có `growpart`. **Khối U:** user có shell: `root`, `baseuser` (uid 1000, nhóm wheel); không có `.ssh`/`authorized_keys` ở root và /home; `sudoers.d` không có dòng hiệu lực; sshd: PermitRootLogin yes, PasswordAuthentication yes, PubkeyAuthentication yes; repo: oracle-epel-ol8, oracle-linux-ol8, uek-ol8, virt-ol8; root không có crontab, `/etc/cron.d`: 0hourly | Đạt. Không có key lạ. `baseuser` mang mật khẩu template (chờ Đăng quyết: khoá hay đặt mật khẩu mới) |
| 4 (db-01) | 11/12 15:3x | Khối ID (file kiểm bằng `cat` trước khi chạy): hostname `uat-wfm-db01.pcce3uat.com`; machine-id mới `a51badc0f2744c86a283fc9b4244be8a` (khác template); SSH host key sinh mới RSA/DSA/ECDSA/ED25519 (4 key, CR ghi 3: `ssh-keygen -A` sinh cả DSA), sshd restart | Đạt |
| 5 (db-01) lần 1 | 11/12 15:3x | Khối G dừng ở guard `STOP_PV_NOT_SDA2`, **trước** growpart, đĩa không đổi. Nguyên nhân (chỉ đọc, `od -c`): `pvs --noheadings` in `/dev/sda2` kèm khoảng trắng **đầu và cuối** dòng (21 byte), `grep -qx '\s*/dev/sda2'` không khớp. Bố cục đĩa đúng như Khối S. Sửa guard thành `tr -d ' ' \| grep -qx /dev/sda2` (thử chỉ đọc: `GUARD2_OK`). **Rev 2 Khối G, chờ Đăng duyệt lại** | Dừng an toàn |
| Duyệt rev 2 | 11/12 15:38 | Đăng (chat): "Duyệt, tự đặt mật khẩu" → duyệt rev 2 Khối G (guard PV) cho db-01 và app-01; `baseuser`: Đăng tự đặt mật khẩu mới (`passwd baseuser`, Đăng gõ), không khoá | — |
| 5 (db-01) lần 2 | 11/12 15:38 | Khối G rev 2 (file kiểm bằng `cat`): growpart CHANGED sda2 123729920 → 207615967 sector; pvresize 1 PV; ol/root 55,04 → 95,04 GiB; xfs data blocks 14428160 → 24913920; `lsblk`: sda2 99G, ol-root 95G, ol-swap 4G; `df -hT /`: xfs 96G, dùng 5,4G (6%) | Đạt |
| 3c (db-01) | 11/12 15:38 | Đăng gõ `passwd baseuser`: lần 1 bị cảnh báo "BAD PASSWORD: shorter than 8 characters" và gõ lại không khớp; lần 2 "all authentication tokens updated successfully". Không khoá baseuser (Đăng chọn) | Đạt |
| G1 kiểm lại (trước bước 6) lần 1 | 11/12 15:43 | Đăng chạy lại grep ARP: **rỗng, kể cả .120** (đang chạy) → entry ARP đã hết hạn kể từ lần ping 15:11, kết quả không phân biệt được. Claude ping liên tục .120/.121/.122 trong 3 phút từ 15:43, nhờ Đăng chạy lại grep trong lúc đó | Chưa kết luận |
| G1 kiểm lại lần 2 | 11/12 15:43 | Trong lúc Claude ping liên tục: `172.31.245.120  0  00:50:56:ad:08:47 PCCE3-UAT`; **không có** .121/.122 → 2 IP trống; tên interface FG: `PCCE3-UAT` | Đạt |
| 6 (db-01) | 11/12 15:42–15:45 | Khối N: `nmcli con mod ens32` (file kiểm bằng `cat`), `con show`: manual, 172.31.245.122/24, GW .1, DNS .20, search pcce3uat.com, ipv6 disabled, autoconnect yes, interface ens32. vCenter: NIC (MAC 00:50:56:ad:1e:44) tick Connected + Connect At Power On (Reconfigure 15:44:24 Completed). `nmcli con up ens32`: successfully activated; `ip -br a` ens32 UP 172.31.245.122/24; default via .1; ping .1 (0,13–0,18 ms) và .20 (0,23–0,52 ms) 0% loss; `getent hosts uat-awds.pcce3uat.com` → 172.31.245.53 | Đạt |
| 6 (db-01) bổ sung | 11/12 15:45 | Từ máy trạm (VPN): ping 172.31.245.122 trả lời; TCP 22 mở | Đạt |
| 7 (db-01) | 11/12 15:46–15:47 | Khối T (file kiểm bằng `cat`; thêm dòng chỉ đặt timezone khi chưa đúng, như CR ghi): backup `/etc/chrony.conf.bak-cr`; comment pool/server cũ; `server 172.31.245.20 iburst`. `chronyc sources`: `^* uat-ad.pcce3uat.com` stratum 3, Reach 17; tracking: System time 0.000000005 s slow, Leap status Normal; Time zone Asia/Ho_Chi_Minh (+07); System clock synchronized: yes | Đạt |
| 3a (app-01) | 11/12 15:48 | Power On app-01 (vm-1099). **Bỏ qua bước thử mật khẩu anh Tín**: app-01 clone cùng template với db-01, mật khẩu đó đã sai 2 lần trên db-01 → chuyển thẳng 3a-R (Claude tự quyết, báo Đăng) | Bỏ qua → 3a-R |
| 3a-R (app-01) | 11/12 15:49 | Web Console: Send Ctrl+Alt+Delete (VM mới bật, chưa có dịch vụ) → GRUB, `e`, thêm ` rd.break` cuối dòng linux, F10 → `switch_root:/#`; `mount -o remount,rw /sysroot`; `chroot /sysroot`; `touch /.autorelabel; passwd root`; Đăng gõ mật khẩu → "all authentication tokens updated successfully"; `exit` ×2, VM boot lại tới `oracle-temp login:` | Đạt |
| 3a-R (app-01) ghi chú | 11/12 15:49 | Sự cố nhỏ ở màn hình login: lần gõ `root` đầu tiên của Claude đã vào nhưng ảnh chụp chưa cập nhật, nên Claude gõ `root` lần nữa và chuỗi này rơi vào ô Password → 1 lần "Login incorrect" (không phải mật khẩu thật, không lộ secret). Đã gõ lại `root`; Đăng đăng nhập root thành công | Ghi nhận |
| 3b (app-01) | 11/12 15:50 | Khối S: Oracle Linux Server release 8.10, kernel 4.18.0-553.89.1.el8_10; sda 100G (sda1 1G xfs /boot, sda2 59G LVM2_member → ol-root 55G xfs, ol-swap 4G), sr0 1024M; VG ol 1 PV /dev/sda2, VFree 0; `df` / 56G dùng 5,1G; ens32 DOWN (NIC chưa cắm), connection `ens32`; hostname oracle-temp; chronyd/firewalld/sshd active; SELinux Disabled; có /usr/bin/growpart. Khối U: user shell = root, baseuser (1000, wheel); không có thư mục .ssh, không authorized_keys; sudoers.d trống; sshd PermitRootLogin yes, PubkeyAuthentication yes, PasswordAuthentication yes; repo oracle-epel/oracle-linux/uek/virt-ol8; không crontab root; /etc/cron.d chỉ 0hourly → giống db-01, không cần U-FIX | Đạt |
| 4 (app-01) | 11/12 15:50 | Khối ID (file kiểm bằng `cat`): hostname uat-wfm-app01.pcce3uat.com; machine-id mới 210604061fd44f9880abcf97a974ae88 (khác db-01); ssh-keygen sinh RSA/DSA/ECDSA/ED25519; sshd restart | Đạt |
| 5 (app-01) | 11/12 15:51 | Khối G rev 2 (file kiểm bằng `cat`): growpart CHANGED sda2 123729920 → 207615967 sector; pvresize 1 PV; ol/root 55,04 → 95,04 GiB; xfs data blocks 14428160 → 24913920; `lsblk` sda2 99G, ol-root 95G, ol-swap 4G; `df -hT /` xfs 96G, dùng 5,4G (6%) | Đạt |
| 3c (app-01) | 11/12 15:51 | Đăng gõ `passwd baseuser` → "all authentication tokens updated successfully". Không khoá baseuser (Đăng chọn) | Đạt |
| 6 (app-01) | 11/12 15:52–15:54 | Khối N (file hiện bằng `cat` trước khi chạy): `con show` manual, 172.31.245.121/24, GW .1, DNS .20, search pcce3uat.com, ipv6 disabled, autoconnect yes, ens32. vCenter: NIC (MAC 00:50:56:ad:df:c2) tick Connected + Connect At Power On (Reconfigure 15:53:41 Completed). `nmcli con up ens32` successfully activated; ens32 UP 172.31.245.121/24; default via .1; ping .1 và .20 0% loss; `getent hosts uat-awds.pcce3uat.com` → 172.31.245.53. Từ máy trạm: ping .121 trả lời, TCP 22 mở | Đạt |
| 7 (app-01) | 11/12 15:54 | Khối T: md5 `/root/x.sh` = 4b4246dbb0bf7eb647425b946acc8ce8, khớp bản đã kiểm trên db-01. `^* uat-ad.pcce3uat.com` stratum 3 Reach 17; System time 0.000000043 s fast; Leap Normal; Asia/Ho_Chi_Minh (+07); synchronized yes | Đạt |
| 9 (app-01) | 11/12 15:55 | Khối I (md5 `/root/x.sh` 8d67fa586a4f102244de71ba1713a4b7 khớp bản soạn): `gitlab 302` (GitLab 10.189.120.23 HTTPS tới được); 172.31.245.53:1433 OK (HDS); 172.31.245.56:8445 OK và :5223 OK (Finesse); 172.31.245.122:22 OK (app-01 → db-01). `dnf -q repolist`: ol8_UEKR7, ol8_appstream, ol8_baseos_latest, ol8_developer_EPEL (chỉ liệt kê repo đã cấu hình, chưa thử tải gói) | Đạt |
| 10 (một phần) | 11/12 15:56 | Cập nhật [[FHN01]] (mục WFM UAT bản 2), [[WFM]] (dòng Instance + Lịch sử), `95-Agent-Logs/infra-sentinel.md`. Đăng xuất root ở cả 2 Web Console (hiện `uat-wfm-db01 login:`, `uat-wfm-app01 login:`), đóng 2 tab console. Nháp tin báo anh Quang đã đưa Đăng trong chat (Đăng tự gửi) | Đạt |
| 8 | 11/12 15:56 | Đăng (chat): "Đã lưu" → 4 mật khẩu root/baseuser của 2 VM đã vào password manager | Đạt |
| Đóng CR | 11/12 15:56 | Bước 0–10 đạt; `status: done`. Việc còn mở chuyển theo §6 (DNS A/PTR, gửi tin anh Quang, dọn file tạm, CR xoá .120 sau) | — |
