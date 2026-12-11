---
type: change
status: done
risk: Thấp (tạo template mới từ bản clone; app-01 không bị tắt hay sửa). Bước xoá template cũ không lùi được
window: "Sau khi anh QuangBA báo `dnf update` trên app-01 xong. Không gián đoạn dịch vụ"
systems: [UAT_WFM_App01_172.31.245.121 (nguồn, chỉ clone), template Ol8.10-update-12012026 (xoá), template mới Ol8.10-update-<DDMMYYYY>]
customer: "[[VietinBank]]"
updated: 2026-12-11
tags: [change, template, oracle-linux, fhn01, vsphere]
---
# CR-OL8-TEMPLATE: template Oracle Linux 8.10 mới từ app-01 (đã `dnf update`), xoá template cũ

## Mục tiêu và lý do
- Anh QuangBA đề nghị (chat nhóm WFM BASEBS, 11/12 16:25): mỗi lần cài từ template cũ phải `yum update` mất vài giờ. Khi anh `dnf update` xong `UAT_WFM_App01_172.31.245.121` thì lấy máy này làm template mới.
- **Đăng chốt 11/12:**
  - Template mới clone từ app-01.
  - Xoá template cũ `Ol8.10-update-12012026` (vm-1030, folder Infra's VMs, đăng ký trên .22).
  - **Template giữ mật khẩu root của app-01** (đã lưu password manager). Giả định: `baseuser` cũng giữ mật khẩu của app-01; Đăng xác nhận ở G3.
- Template cũ không ai giữ mật khẩu root (CR-WFM-UAT2-VM phải reset bằng `rd.break`). Template mới phải có mục riêng trong password manager.

## Phạm vi ảnh hưởng
- `app-01` chỉ bị **clone khi đang chạy**: không tắt, không reboot, không sửa gì trong OS. Lúc tạo snapshot tạm để clone, I/O có thể chậm vài giây.
- Template mới đặt cạnh template cũ, cùng folder. Đĩa 100 GB Thin (bằng app-01, xfs không thu nhỏ được), dữ liệu thực khoảng 6–8 GB. VM tạo từ template mới tối thiểu 100 GB.
- Xoá template cũ: các VM đã clone từ nó (`app-01`, `db-01`) là full clone, không phụ thuộc template. Người tạo template cũ là anh Tín.

## Gate (cả 3 phải đạt trước bước 1)
| Gate | Nội dung | Ai | Trạng thái |
|---|---|---|---|
| G1 | Anh Quang báo `dnf update` trên app-01 **xong**, và **chưa** cài PostgreSQL/.NET/nginx/WFM hay đổi cấu hình khác. Khối K (chỉ đọc) xác nhận | Anh Quang, Claude | Chờ |
| G2 | Báo anh Tín việc xoá `Ol8.10-update-12012026` (template của anh Tín, có thể team khác đang dùng). Anh Tín đồng ý, hoặc Đăng tự quyết | Đăng | **Đạt** 11/12 16:45: Đăng tự quyết ("cứ xóa cái cũ, mình full quyền") |
| G3 | Đăng xác nhận `baseuser` trong template giữ mật khẩu của app-01, rồi gõ **"DUYỆT CR-OL8-TEMPLATE"** | Đăng | **Đạt** 11/12 16:45: Đăng gõ DUYỆT trên CR có ghi giả định `baseuser` giữ mật khẩu app-01 (tính là chấp nhận giả định) |

## Các bước thực hiện
Console là Web Console (không nhận Shift/Ctrl từ Chrome): Claude ghi khối lệnh vào `/root/x.sh` bằng `sed` + `\xHH`, kiểm bằng `cat`/`md5sum` rồi mới chạy, như CR-WFM-UAT2-VM. Mật khẩu do Đăng gõ.

| # | Việc | Verify | Rollback |
|---|---|---|---|
| 0 (chỉ đọc) | Đăng đăng nhập root trên Web Console `app-01` (hoặc SSH), Claude chạy **Khối K**. vCenter: ghi lại datastore của template cũ; kiểm datastore đích còn ≥ 120 GB | `NEEDS_REBOOT` hay không; không có gói/dịch vụ/cổng lạ; cache dnf không quá lớn | — |
| 1 | vCenter: `app-01` → **Clone to Virtual Machine**: tên `Ol8.10-update-<DDMMYYYY>`, folder Infra's VMs, host và datastore như template cũ (Thin). Customize hardware: **4 vCPU / 4 GB**, shares Normal, NIC `PCCE3_UAT` **bỏ Connected và Connect At Power On**. Không customize guest, không power on | Task Clone Completed; VM mới NIC disconnected | Delete from Disk **đúng tên VM mới** |
| 2 | Power On VM mới. Web Console: Đăng đăng nhập root (mật khẩu app-01). Kernel mới (nếu có) chạy ở lần boot này | `uname -r` là kernel mới nhất (`rpm -q kernel`); hostname vẫn `uat-wfm-app01` (chưa làm sạch); NIC không có link | Power Off, Delete from Disk |
| 3 | **Khối GEN** (làm sạch). Dòng cuối tự `poweroff` | Trước khi tắt in: `ens32 method auto`, hostname `oracle-temp`, `/etc/machine-id` rỗng, không còn `ssh_host_*`, chrony về bản gốc | Power Off, Delete from Disk, làm lại từ bước 1 |
| 4 | vCenter: VM mới → Template → **Convert to Template**. Notes: "OL 8.10 dnf update <ngày>, từ UAT_WFM_App01 (CR-OL8-TEMPLATE); root/baseuser: password manager mục <tên>" | Template mới hiện trong Infra's VMs | Convert to Virtual Machine |
| 5 (kiểm thử) | Clone VM thử `zz-test-ol8tmpl` từ template mới (NIC disconnected), Power On, Đăng đăng nhập root. Chạy **Khối TEST**, sau đó Power Off và **Delete from Disk** VM thử | machine-id mới khác rỗng; 3–4 SSH host key tự sinh lại; hostname `oracle-temp`; `dnf -C check-update` gần như rỗng (chỉ đọc cache); `NEEDS_REBOOT` không còn | — |
| 6 | Chỉ làm khi bước 5 đạt và G2 đạt: template cũ `Ol8.10-update-12012026` → **Delete from Disk** | Template cũ không còn trong inventory; task Delete Completed | **Không lùi được** |
| 7 | Password manager: Đăng tạo mục "Template Ol8.10-update-<DDMMYYYY>" (root, baseuser). Cập nhật [[FHN01]], CR-WFM-UAT2-VM (§6) | Đăng xác nhận | — |

### Khối K (chỉ đọc, trên app-01)
```bash
cat /etc/oracle-release; uname -r; rpm -q kernel kernel-uek 2>/dev/null | tail -3
needs-restarting -r >/dev/null 2>&1 && echo NO_REBOOT_NEEDED || echo NEEDS_REBOOT
dnf history | head -8
rpm -qa --last | head -5
rpm -q postgresql-server redis nginx dotnet-runtime-8.0 docker-ce podman 2>&1 | grep -v 'not installed' || echo NO_APP_PKG
ss -lntp | grep -v -E ':22 |127.0.0.1|::1' | tail -n +2 || true
awk -F: '$3>=1000 && $3<65000 {print $1}' /etc/passwd
ls -la /root/.ssh /home/*/.ssh 2>/dev/null; du -sh /var/cache/dnf
```
Mong đợi: chỉ có lịch sử `update`; `NO_APP_PKG`; không cổng lạ; user chỉ `baseuser`; không có `authorized_keys`. Có gói ứng dụng, cổng hay user mới → **dừng**, hỏi anh Quang, sửa CR.

### Khối GEN (trên VM mới, NIC đang rút)
```bash
set -e
nmcli con mod ens32 ipv4.method auto ipv4.addresses '' ipv4.gateway '' ipv4.dns '' ipv4.dns-search '' ipv6.method disabled connection.autoconnect yes
hostnamectl set-hostname oracle-temp
[ -f /etc/chrony.conf.bak-cr ] && mv -f /etc/chrony.conf.bak-cr /etc/chrony.conf
dnf clean all
rm -f /.autorelabel /root/.bash_history /home/baseuser/.bash_history
rm -rf /tmp/* /var/tmp/*
journalctl --rotate; journalctl --vacuum-time=1s
truncate -s 0 /var/log/wtmp /var/log/btmp /var/log/lastlog
rm -f /etc/ssh/ssh_host_*
truncate -s 0 /etc/machine-id
nmcli -f ipv4.method,ipv4.addresses con show ens32; hostnamectl | head -1; wc -c /etc/machine-id; ls /etc/ssh/ssh_host_* 2>&1 | head -1; grep -E '^(pool|server)' /etc/chrony.conf
rm -f /root/x.sh; sleep 15; poweroff
```
Ghi chú: OL 8 tự sinh `machine-id` khi file rỗng và tự sinh SSH host key (`sshd-keygen`) ở lần boot đầu của VM clone. Mật khẩu root/`baseuser`, cấu hình sshd (root login, mật khẩu), SELinux Disabled, firewalld, timezone Asia/Ho_Chi_Minh, repo: giữ nguyên.

### Khối TEST (chỉ đọc, trên VM thử)
```bash
hostnamectl | head -1; cat /etc/machine-id; ls /etc/ssh/ssh_host_*_key.pub
uname -r; needs-restarting -r >/dev/null 2>&1 && echo NO_REBOOT_NEEDED || echo NEEDS_REBOOT
nmcli -f ipv4.method con show ens32; dnf -C -q check-update | wc -l
```

## Rollback tổng
- Bước 1–5: xoá VM/template mới (Delete from Disk đúng tên), `app-01` và template cũ không đổi.
- Bước 6 không lùi được: chỉ chạy sau khi bước 5 đạt.

## Phê duyệt
- Mã duyệt: **"DUYỆT CR-OL8-TEMPLATE"** (chỉ hiệu lực sau khi G1, G2 đạt)
- Người duyệt: Đăng (chat: "DUYỆT CR-OL8-TEMPLATE , cứ xóa cái cũ, mình full quyền")
- Thời điểm duyệt: 2026-12-11 16:45. Bước 1 chỉ chạy khi G1 đạt; nếu thực thi khác ngày, vẫn chạy lại bước 0 (chỉ đọc) trước

## Kết quả thực tế
| Bước | Thời gian | Chi tiết | Đạt? |
|---|---|---|---|
| Duyệt | 11/12 16:45 | Đăng duyệt; G2, G3 đạt. Chờ G1 (anh Quang báo `dnf update` trên app-01 xong, chưa cài thêm) | — |
| 0 / G1 (Khối K, app-01) | 11/12 16:47–16:49 | Đăng đăng nhập root trên Web Console; md5 `/root/x.sh` fa62ae543335f5a7fb8efbec2bf06040 khớp bản soạn. `uptime` 1:00, `who`: root tty1, baseuser pts/0 từ 10.69.68.15 (anh Quang, từ 16:23). **`NO_PKG_PROC`** (không còn dnf/yum/rpm/packagekit). OL 8.10; đang chạy 4.18.0-553.89.1; đã cài thêm **kernel-4.18.0-553.193.1.el8_10** → `NEEDS_REBOOT`. `dnf history`: #14 `update -y` 16:36:10–16:40:16 (246 s), Return-Code **Success**, 242 gói, user baseuser; trước đó chỉ #11–13 (từ template, 01/2026). Lỗi duy nhất trong #14: "Job for dtprobed.service failed" (đã biết từ template, vô hại). `NO_APP_PKG`; không cổng lạ ngoài 22/localhost; user ≥1000 chỉ `baseuser`; không có `.ssh`; cache dnf 967M (Khối GEN xoá); `/` 6,1G/96G. Gõ nhầm 1 dòng `dnf history … \x7c …` thẳng vào shell, **chưa Enter**, xoá bằng BackSpace. Đăng xuất root 16:50 | **G1 đạt** |
| 0 (vCenter, chỉ đọc) | 11/12 16:53 | Template cũ `Ol8.10-update-12012026` (vm-1030): host 10.179.110.22, datastore **Cust_SAN.BK** (VMFS 5, 49,53 TB, trống 5,75 TB, trạng thái Alert), 4 vCPU / 4 GB / 60 GB, NIC PCCE3_UAT disconnected, Tools 12389. Đích template mới: Cust_SAN.BK (cùng chỗ, ≥ 120 GB trống: đạt) | Đạt |
| 1 (clone) | 11/12 16:53:47–16:55:03 | Clone app-01 (đang chạy) → `Ol8.10-update-11122026` (vm-1101): folder Infra's VMs, host 10.179.110.22, Cust_SAN.BK Thin; customize HW 4 vCPU (Shares Normal) / 4 GB (Shares Normal) / 100 GB; NIC PCCE3_UAT, Connect At Power On bỏ tick, MAC mới 00:50:56:ad:5e:00 (khác app-01 :df:c2). Không guest customization, không power on. Verify Summary: Powered Off, NIC disconnected, dùng 9,37 GB | Đạt |
| 2 (power on) | 11/12 16:56:04 | Power On vm-1101 (NIC vẫn disconnected). Boot kernel **4.18.0-553.193.1.el8_10** (kernel mới sau update #14, nên template không còn NEEDS_REBOOT). Đăng tự đăng nhập root trên Web Console | Đạt |
| 3 (Khối GEN) | 11/12 16:58–16:59 | Chạy theo cách sed/x.sh, md5 khớp (efab7e86…d018). Khác CR: (a) thêm chốt chặn đầu script, nếu `/sys/class/net/ens32/carrier`=1 (tức là app-01 thật) thì dừng; kết quả `GUARD_OK_carrier=0`; (b) tách `poweroff` ra khỏi script: xem verify xong mới gõ `history -c; poweroff`, để history phiên root không ghi lại. Verify: ens32 method auto, không còn address/dns, ipv6 disabled, autoconnect yes; hostname `oracle-temp`; machine-id 0 byte; không còn `ssh_host_*`; chrony đã khôi phục config gốc của template (`server 172.31.245.1 iburst`, `server 172.31.245.20`); /root và /home/baseuser không còn `.bash_history`; dnf clean xóa 40 file (cache còn 12M); `/` 96G, dùng 5,0G. vCenter: Powered Off, DNS Name oracle-temp | Đạt |
| 4 (template) | 11/12 16:59–17:02:54 | Edit Notes rồi Convert to Template (Mark as template 17:00:17). Sai sót: (a) lần gõ Notes đầu bị nối vào note cũ copy từ app-01, đã xóa hết và gõ lại; (b) Notes lần 2 ghi nhầm "root giữ như template cũ", trong khi §… CR ghi template giữ mật khẩu root của app-01. HTML client 6.5 khóa Edit Notes trên template, nên làm theo rollback bước 4: Convert to VM 17:01:44 (host .22, không bật nguồn), sửa Notes 17:02:38, Mark as template lại 17:02:54. Notes cuối: "OL 8.10, dnf update 11/12/2026 (kernel 4.18.0-553.193.1.el8_10). Clone từ UAT_WFM_App01_172.31.245.121 (CR-OL8-TEMPLATE, …). DHCP, hostname oracle-temp, machine-id và SSH host key tự sinh khi boot, NIC disconnected. Mật khẩu root và baseuser: giống app-01 (CR-WFM-UAT2-VM), lưu trong password manager." | Đạt |
| 5a (deploy VM thử) | 11/12 17:04:12–17:08:14 | Deploy from template → `zz-test-ol8tmpl` (vm-1102), Infra's VMs, host .22, Cust_SAN.BK Thin, không customize. NIC PCCE3_UAT (disconnected). Power On khoảng 17:09; log boot có "Commit a transient machine-id on disk", OpenSSH ecdsa/ed25519/rsa Server Key Generation OK; dtprobed FAILED (đã biết). Prompt `oracle-temp login:`, kernel 553.193.1. Đăng đăng nhập root, chạy Khối TEST (5b) | Đạt |
| 5b (Khối TEST) | 11/12 17:12–17:13 | Đăng đăng nhập root trên `zz-test-ol8tmpl` bằng mật khẩu root của app-01, **được**. md5 `/root/x.sh` 09409d27…ccd0 khớp. Kết quả: carrier=0; hostname `oracle-temp`; machine-id mới `7277dd67…ffec1` (không rỗng); `ssh_host_ecdsa/ed25519/rsa_key.pub` tự sinh lại; kernel 4.18.0-553.193.1.el8_10; **NO_REBOOT_NEEDED** (`needs-restarting` mất khoảng 40 s vì không có mạng); ens32 `auto`; `dnf -C check-update` ra 1 dòng (suy luận: dòng báo cache trống do Khối GEN đã `dnf clean all`, không phải gói cần update); sshd, chronyd active. Tắt máy bằng `history -c; poweroff` | Đạt |
| 5c (xóa VM thử) | 11/12 17:14:13–17:14:14 | `zz-test-ol8tmpl` (vm-1102) Powered Off → Delete from Disk, Completed. Bước 5 đạt, đủ điều kiện làm bước 6 | Đạt |
| 6 (xóa template cũ) | 11/12 17:15:07–17:15:10 | Mở đúng `Ol8.10-update-12012026` (vm-1030, 60 GB, Cust_SAN.BK) qua ô Search. Actions → Delete from Disk, hộp thoại ghi đúng tên → Yes. Task Delete virtual machine Completed. Infra's VMs chỉ còn template OL8 là `Ol8.10-update-11122026` (cùng `Oracle-8.10_update_9_2025`, VM đang tắt, không thuộc CR này) | Đạt |
| 7 (ghi chép) | 11/12 17:16 | Cập nhật [[FHN01]] (mục ISO và template, dòng "Chung" của WFM UAT bản 2) và [[2026-12-11-wfm-uat-ol8-vm]] §6. Password manager: mật khẩu root/baseuser của template **giống app-01**, mục app-01 đã lưu (Đăng xác nhận 11/12). Mục riêng "Template Ol8.10-update-11122026": Đăng tự tạo khi tiện (việc còn mở) | Đạt |
| Đóng CR | 11/12 17:16 | Bước 0–7 đạt. Lệch so với CR: chốt carrier và poweroff tách riêng ở Khối GEN; Notes phải chuyển về VM để sửa (xem bước 4) | done |

## Việc còn mở
- [ ] Đăng tạo mục password manager "Template Ol8.10-update-11122026" (root, baseuser = mật khẩu app-01), hoặc ghi chú vào mục app-01 rằng template dùng chung mật khẩu.
- [ ] app-01 vẫn chạy kernel cũ 553.89.1, cần reboot để lên 553.193.1. Anh Quang quyết, ngoài CR này.
- [ ] Guest OS của template khai "Other Linux (64-bit)" (giữ như template cũ).
- [ ] Ghi chú cho người dùng template: cache dnf trống, lần đầu chạy `dnf` sẽ tải lại metadata (cần mạng/proxy).
