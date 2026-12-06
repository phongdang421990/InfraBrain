---
type: change
status: approved   # CR-WFM-VM duyệt 03/12 13:31, đã xong bước 0–14, chỉ còn Đăng thử SSH bằng mật khẩu. CR-WFM-APP tách sang 2026-12-04-wfm-uat-vtb-app (nháp)
risk: Thấp (CR-WFM-VM) · TB (CR-WFM-APP)
window: "CR-WFM-VM: giờ hành chính, sau khi qua G2 và G5 (không gián đoạn dịch vụ nào). CR-WFM-APP: sau G0, G1, G4"
systems: [WFM UAT (mới), ESXi 10.179.110.26, SvrApp.06-Local.01, port group PCCE3_UAT (VLAN 245), UAT AW-HDS 172.31.245.53, UAT Finesse 172.31.245.56]
customer: "[[VietinBank]]"
updated: 2026-12-04
tags: [change, plan, wfm, vietinbank, uat, fhn01, docker, ubuntu]
---
# Triển khai WFM UAT VTB (standalone) trên FHN01 Duy Tân

Liên quan: [[FHN01]] · [[VietinBank]] · [[open-questions]] #115–#122 · tài liệu "Sizing WFM kết nối PCCE" bản 1.0 (01/12/2026, file PDF đính kèm email, không chép vào vault).

## 0. Tóm tắt
- **Đề bài:** anh Phong gửi email ngày 02/12 08:30, tiêu đề "V/v triển khai WFM trên môi trường UAT VTB !", kèm tài liệu sizing. Anh nhờ team triển khai, hoặc báo thời gian dự kiến bắt đầu nếu chưa xếp được người. Ngày 03/12 Đăng giao: triển khai WFM UAT cho VTB ở Duy Tân, chạy trên disk local của 1 host trống, kiểm tra resource trước.
- **Phương án:** chọn **Standalone** (tài liệu sizing §3 ghi "Phù hợp cho UAT"). Dựng 1 VM chạy Docker Compose gồm nginx (TLS + FE), API + worker Hangfire, PostgreSQL 16 và Redis (tuỳ chọn). Ứng dụng là bản WFM monolith .NET 10, dùng cho PCCE 12.6.
- **Kết quả kiểm tra resource (live 03/12, chỉ đọc):**
  - Không host nào trống hoàn toàn: cả 9/9 host đều đang chạy VM.
  - Có **2 datastore local trống** (0 VM, còn 433/439 GB): SvrApp.01-Local01 trên host .21 và **SvrApp.06-Local.01 trên host .26**.
  - Đề xuất đặt VM trên **host .26 + SvrApp.06-Local.01**. Lý do: RAID1 2 × SSD đã xác minh qua iDRAC ngày 26/11; RAM còn 116,7 GB; port group UAT có đủ 2 uplink.
- **IP đề xuất:** 172.31.245.120. Khối .119–.129 không có VM, không có PTR, không trả lời ping. Còn chờ kiểm ARP trên FortiGate (G2).
- **PCCE UAT có sẵn trong cùng VLAN 245:** HDS `UAT_AWDS` .53 (SQL 1433 mở), Finesse `UAT_Finesse` .56 (8445 mở). Luồng WFM → HDS/Finesse **không đi qua FortiGate**.
- ⚠️ **Cần dev xác nhận cổng XMPP:** tài liệu sizing ghi WFM nối Finesse A/B qua **8445 và 5222** (PDF trang 1, dòng "Ra ngoài" của sơ đồ Standalone; mục 6 về cổng mạng bị cắt). Finesse UAT lại **đóng cổng 5222** (XMPP thường), chỉ mở **5223 (XMPP TLS)**, 7443 và 8445. Dev WFM cần xác nhận feed chạy được với 5223. Nếu bắt buộc phải dùng 5222 thì phải mở cổng này trên Finesse UAT; việc đó làm thành change riêng, phối hợp với cc-echo (#116). **Ngày 04/12:** tài liệu triển khai ghi Finesse dùng được 5222 (STARTTLS) hoặc 5223 (TLS), xem L144 và L582. Vậy #116 đã có câu trả lời; vẫn phải thử thật ở pha B của CR-WFM-APP.
- **Chia 2 CR, mỗi CR duyệt riêng:**
  - **CR-WFM-VM:** dựng VM, cài Ubuntu 24.04 và Docker. Rủi ro Thấp. Chạy được ngay sau khi qua G2 và G5.
  - **CR-WFM-APP:** cài WFM và nối HDS/Finesse UAT. Ngày 04/12 viết lại theo tài liệu triển khai anh Thanh gửi, tách sang file riêng [[2026-12-04-wfm-uat-vtb-app]] (rev 1, nháp, 3 pha P/A/B).

## 1. Kiểm tra resource (live 2026-12-03, chỉ đọc)
**Nguồn:**
- vSphere Client `vcsa.ccxbasebs.com` 6.5, qua Claude in Chrome. Phiên `tinn@ccxbasebs.com` đã đăng nhập sẵn; chỉ bấm xem và tìm kiếm, khoảng 12:25–12:45.
- Từ máy trạm của Đăng (VPN 10.69.68.8): ping, PTR trên AD UAT, test TCP, `w32tm /stripchart`.
- Dữ liệu thô (không commit): `90-Raw/fhn01-uat-172.31.245-scan-2026-12-03.csv`.
- Trình duyệt tích hợp của app không mở được vCenter vì chứng chỉ tự ký (`ERR_CERT_AUTHORITY_INVALID`), nên Đăng chọn dùng Chrome.

### 1.1 Host và datastore local
| Host | Model / CPU | ESXi | VM | CPU dùng | RAM còn / tổng | Datastore local (còn / tổng) | Ghi chú |
|---|---|---|---|---|---|---|---|
| .21 | R660xs, Gold 6442Y, 96 LP | 6.5.0 b20502893 | 28 | 13,2 / 124,8 GHz (11%) | 103,9 / 382,5 GB | SvrApp.01-Local01: **433,22 / 439 GB, 0 VM** | Kiểu RAID của đĩa local **chưa xác minh** (ngày 26/11 iDRAC web bị treo) |
| .24 | R650xs, Gold 5320, 104 LP | 6.5.0 b17477841 | 31 | 9,2 / 114,1 GHz (8%) | **143,1** / 383,2 GB | SvrApp.04-Local.01: 391,73 / 439 GB | Datastore local đã có dữ liệu |
| **.26** | R640, Gold 5220, 72 LP, 8 NIC | 6.5.0 b19092475 | 34 | 14,9 / 79,0 GHz (19%) | **116,7** / 382,6 GB | SvrApp.06-Local.01: **433,27 / 439 GB, 0 VM** | RAID1 2 × SSD 480 GB (H750), iDRAC Redfish OK ngày 26/11 ([[FHN01]]); uptime 1.041 ngày |

- **Các host khác:**
  - RAM đã dùng: .22 71%, .23 70% (CPU 34–53%), .25 74%.
  - PCCE Cluster03 (.45, .47) và A-CCX (.53) không xét. .45/.47 dành cho PCCE3 PROD, riêng .47 đang có alarm quạt.
- A-App Cluster: **HA tắt, DRS tắt** ([[FHN01]]). Host .26 chết thì VM WFM dừng, không tự khởi động lại trên host khác.
- **Sau khi thêm VM:** .26 còn khoảng 84,7 GB RAM (dùng khoảng 78%); datastore cấp phát 312 / 439 GB (71%, Thin).

### 1.2 Mạng
- Port group `PCCE3_UAT` (VLAN 245):
  - nằm trên vSwitch1 của cả 6 host A-App;
  - có 42 VM;
  - uplink: .26 là vmnic1 + vmnic7, .21 là vmnic1 + vmnic3, đều 1000 Full.
- Port group `PCCE3-WFM` (VLAN 289) có trên 5 host nhưng **0 VM**. Dải này để dành cho WFM PROD sau này. Bản UAT đặt ở VLAN 245, cùng các thành phần PCCE UAT.
- **Domain UAT là `pcce3uat.com`** (PTR của .56 = `uat-finesse.pcce3uat.com`; `pcce3uat.com` → .20). Câu hỏi về domain trong [[open-questions]] #61 coi như đã trả lời một phần.
- PCCE UAT mà WFM cần dùng (theo tên VM, PTR và test TCP từ máy trạm):

| Thành phần | VM | IP / tên | Test từ máy trạm 03/12 |
|---|---|---|---|
| AW-HDS-DDS (HDS) | `UAT_AWDS_172.31.245.53` | .53 `uat-awds` | TCP 1433 **mở** |
| Finesse (chỉ 1 node) | `UAT_Finesse_172.31.245.56` | .56 `uat-finesse` | 8445 mở; 7443 mở; 443 mở; **5223 mở; 5222 đóng** |
| ADFS (có thể là IdP SSO) | `UAT_ADFS_172.31.245.64` | .64 `uat-adfs` | 443 **không** mở từ VPN |
| AD / DNS / NTP | `UAT_AD_172.31.245.20` | .20 `uat-ad` | DNS TCP 53 mở; NTP trả lời 1/2 mẫu, lệch khoảng 6,4 s so với máy trạm |
| Khác | CUCM .61, CVP .55, CUIC .54, PG .57, Rogger .59, VVB .63, Calabrio .66, ProxySrv .75 (`uat-proxysrv`, 443 mở) | | |

- **IP:**
  - 38 IP trả lời ping, 24 IP có PTR.
  - Có IP chỉ có PTR mà không có VM: .51 `crm-app`, .58 `uat-pgp`, .60 `uat-roggerp`, coi như đã dùng.
  - Khối **.119–.129**: không VM nào có IP này trong tên (đã tìm bằng vCenter Search), không có PTR, ping 2 lần không trả lời.
  - Đề xuất **.120**, dự phòng .121.
  - Không trả lời ping chưa chắc là trống (VM Windows có thể chặn ICMP), nên vẫn phải kiểm ARP trên FortiGate (G2).

### 1.3 Media OS
- `[Infra_SVR.01] ISO-/` đang có:
  - `ubuntu-22.04.4-live-server-amd64.iso` (07/2024);
  - `debian-12.8.0-amd64-netinst.iso`;
  - Oracle Linux R7U9 và R8U10, Windows, SQL Server, UCOS 14.
- **Không có Ubuntu 24.04 hay RHEL 9**, là 2 OS mà tài liệu sizing yêu cầu (PDF trang 4, mục 3, bảng Standalone: "Ubuntu 24.04 LTS hoặc RHEL 9").
- **Kiểm lại 03/12 13:50** theo yêu cầu của Đăng (vCenter → datastore → Files → ô Search, tìm theo tên trên toàn datastore, chỉ đọc):
  - Infra_SVR.01, tìm "ubuntu": chỉ có `ubuntu-22.04.4-live-server-amd64.iso`, 2.055.086 KB, tức 2.104.408.064 byte. Con số này **khớp đúng** dung lượng bản gốc trên `old-releases.ubuntu.com/releases/22.04.4/`. SHA256 gốc là `45f873de9f8cb637345d6e66a583762730bbea30277ef7b32c9c3bd6700a32b2`; chưa kiểm hash của file trên datastore.
  - Cust_SVR.01 và Cust_SAN.BK: không có file nào tên chứa "ubuntu". Cust_SVR.01 có ISO CentOS 7, Windows, SQL Server, gparted và Cisco; Cust_SAN.BK có 47 ISO Cisco trong `OVA-ISO`.
  - Chưa tìm trên datastore local của các host khác, cũng chưa tìm trên datastore của CCX Cluster và PCCE3 Cluster.
- Template: CentOS 7 (2 bản), Windows 2016 / 2019, và VM `debian-12.8v1` đang tắt. Không có Ubuntu.
- Infra_SVR.01 còn 1,52 / 3 TB.

## 2. Kiến trúc đích
| Mục | Giá trị |
|---|---|
| Tên VM | `UAT_WFM_172.31.245.120` (theo mẫu `UAT_<Vai trò>_<IP>`) |
| Host / datastore | 10.179.110.26 / SvrApp.06-Local.01 (SSD RAID1 local) |
| Folder | Cùng folder với các VM `UAT_*` (xác nhận ở bước 0) |
| Compatibility | ESXi 6.5 and later (VM version 13) |
| Guest OS (khai trong vCenter) | Linux → Ubuntu Linux (64-bit) |
| vCPU / RAM | 8 vCPU (1 socket × 8 core) / 32 GB. Không reservation. Shares CPU và RAM để **Low**, nhường các VM PROD chạy cùng host .26 |
| Đĩa | SCSI0 (VMware Paravirtual): đĩa 1, OS, **80 GB Thin**. SCSI1 (VMware Paravirtual): đĩa 2, data, **200 GB Thin**, mount `/data` (Docker data-root, PostgreSQL, backup cục bộ) |
| NIC | VMXNET3 trên `PCCE3_UAT` |
| Firmware | BIOS |
| Mạng | 172.31.245.120/24; GW .1 (FortiGate FHN1); DNS .20; search `pcce3uat.com`; NTP .20 |
| Hostname | `uat-wfm` (FQDN dự kiến `uat-wfm.pcce3uat.com`, tạo bản ghi DNS ở CR-WFM-APP) |
| OS | Ubuntu Server 24.04 LTS, bản point release 24.04.x mới nhất |
| Phần mềm nền | Docker Engine + Compose plugin (repo chính thức của Docker), systemd-timesyncd, open-vm-tools, nftables (chỉ lọc chiều vào host) |

**Vì sao đĩa nhỏ hơn tài liệu (100 GB OS + 300 GB data):**
- Con số trong tài liệu tính cho 3 năm Production, khoảng 27 GB/năm.
- Datastore chỉ có 439 GB. Nếu theo đúng tài liệu: 400 GB đĩa + 32 GB file swap `.vswp` (cluster đặt swap cạnh VM) = 432 GB, tức gần 100% khi dùng hết.
- Dữ liệu UAT nhỏ, nên chọn 80 + 200 GB Thin. Sau này vẫn nới được.

**Rủi ro chấp nhận cho UAT:**
- 1 VM trên 1 host, đĩa local, HA tắt: host .26 hỏng thì WFM UAT ngừng cho tới khi sửa xong host.
- ESXi 6.5 đã hết hỗ trợ; Ubuntu 24.04 không có trong danh sách guest OS của ESXi 6.5 [KTC].
- Chưa có backup ngoài host (xem #120).

## 3. Gate
| Gate | Điều kiện để đi tiếp | Ai | Trạng thái |
|---|---|---|---|
| **G0. Phạm vi** | Anh Phong xác nhận 3 điểm: UAT dùng Standalone; WFM UAT nối **PCCE UAT** (HDS .53, Finesse .56), **không** nối PCCE3 PROD; dùng dữ liệu UAT | Anh Phong | Mở (#115).<br>• Standalone: tài liệu triển khai ghi "Standalone (UAT, đào tạo, PoC)".<br>• Còn phải xác nhận chỉ nối PCCE UAT; email 04/12 10:28 chưa hỏi điểm này |
| **G1. Gói cài** | Dev WFM giao đủ:<br>• image (registry hoặc file `docker save` kèm sha256)<br>• `docker-compose.yml`, `.env` mẫu, cấu hình nginx<br>• cách khởi tạo DB và migration, tài khoản admin đầu tiên, health endpoint, hướng dẫn cài<br>• xác nhận feed Finesse chạy với **5223 TLS** | Dev WFM / anh Phong | **Một phần** (04/12).<br>• Tài liệu triển khai (anh Thanh gửi 11:08) có cách cài, và xác nhận dùng được 5223 (#116).<br>• Còn thiếu tag, image, script DB (#134–#136). Xem [[2026-12-04-wfm-uat-vtb-app]] |
| **G2. IP và dải Docker** | Đăng chạy CLI chỉ đọc, kết quả rỗng là đạt:<br>• FortiGate FHN1: `get system arp \| grep 172.31.245.120` và `get system arp \| grep 172.31.245.121` đều rỗng (không grep `172.31.245.12`, vì sẽ khớp cả IP .12)<br>• FortiGate FHN1: `get router info routing-table all \| grep 172.19.` rỗng<br>• FHN1.ExtSW: `show ip route \| include 172.19.` rỗng | Đăng | **Đạt** 03/12 15:12 (Đăng xác nhận cả 4 lệnh đều rỗng) |
| **G3. Internet** | VLAN 245 có ra được Internet không (apt Ubuntu, download.docker.com, registry image)? Kiểm ở bước 7. **Không ra được → đi nhánh offline** (khối K-OFF), **không** mở firewall trong CR này | Đăng / net-warden | **Đạt** 03/12 16:45 phần apt và Docker (bước 7: `ubuntu`, `security`, `docker` đều 200, không cấu hình proxy). Registry image: chờ G1 |
| **G4. Tài khoản tích hợp** | • SQL login chỉ đọc trên HDS UAT<br>• tài khoản Finesse cho feed<br>• SMTP relay<br>• IdP SSO (ADFS UAT?)<br>• Firebase: cần Internet, đề xuất tắt ở UAT | cc-echo / db-keeper / anh Phong | Mở (#118, #119, #141). Email 04/12 10:28 đã hỏi "Ở UAT có cần SSO" |
| **G5. ISO** | Ubuntu 24.04.x live-server đã upload lên `[Infra_SVR.01] ISO-/`, đã kiểm SHA256 và chữ ký.<br>Bản mới nhất lúc 03/12 13:38: `ubuntu-24.04.5-live-server-amd64.iso`, 4.080.486.400 byte, SHA256 `97f3d7ffb032c3eb3b23d2c8be9cc76e60c2c1f2c0146ba5ba9fe01cafae0fd8` (theo `SHA256SUMS` đọc qua HTTPS, **chưa** kiểm chữ ký, nên vẫn phải chạy khối ISO) | Đăng | **Đạt** 03/12 14:55 (xem Kết quả thực tế, bước 1) |

---

## 4. CR-WFM-VM: dựng VM + Ubuntu 24.04 + Docker

### Mục tiêu và lý do
- Tạo VM `UAT_WFM_172.31.245.120` để cài WFM UAT theo yêu cầu của anh Phong (email 02/12).
- Đưa OS về trạng thái nền: IP tĩnh, giờ, user quản trị dùng SSH key, đĩa data, Docker Engine, lọc chiều vào host, snapshot S0.

### Phạm vi ảnh hưởng
- **Hệ thống:** [[FHN01]] host .26, datastore SvrApp.06-Local.01, port group `PCCE3_UAT`. ISO đặt ở Infra_SVR.01.
- **Gián đoạn:** **không**. Chỉ tạo VM mới, không đổi cấu hình host, vSwitch hay FortiGate.
- **Ảnh hưởng gián tiếp:**
  - .26 cấp thêm 32 GB RAM (còn khoảng 85 GB);
  - IO trên SSD local trong lúc cài, vài phút;
  - lúc upload ISO, băng thông VPN bị dùng khoảng 4 GB (bản 24.04.5).
- **Thông báo cho:** anh Phong (email trả lời ở §8).

### Điều kiện tiên quyết
- [x] G2 và G5 đạt. *(G5 đạt lúc 14:55; G2 đạt lúc 15:12, Đăng xác nhận)*
- [ ] Tài khoản vCenter có quyền tạo VM, sửa VM và tạo snapshot. Kiểm ở bước 0: menu Actions → New Virtual Machine bấm được.
- [x] **Chốt tài khoản thực hiện** *(03/12: Đăng không đổi phiên; bước 1 và các bước sau chạy dưới `tinn`)*: phiên vCenter Duy Tân trên Chrome hiện là `tinn@ccxbasebs.com`, nên log vCenter sẽ ghi tên `tinn`. Vault đã đề xuất dùng tài khoản riêng của Đăng để log ghi đúng người làm ([[2026-12-02-vsphere-LAB-aiqc-labtest]]). Có tài khoản riêng thì Đăng tự đăng nhập lại trước bước 2. Vẫn dùng `tinn` thì ghi rõ trong "Kết quả thực tế".
- [ ] Có SSH public key của Đăng (`~/.ssh/id_ed25519.pub` trên máy trạm). Chưa có thì Đăng tự tạo bằng `ssh-keygen -t ed25519` và tự đặt passphrase. Claude chỉ đọc file `.pub`.
- [ ] Mật khẩu user quản trị do Đăng tự gõ ở installer và tự lưu vào password manager. **Không** ghi vào vault.
- [ ] Không cần snapshot trước khi làm, vì đây là VM mới.

### Các bước thực hiện
Claude thao tác vCenter qua Chrome, trong phiên Đăng đã đăng nhập. Phần console và SSH: Đăng tự đăng nhập và tự `sudo -i`; Claude dán lệnh theo các khối ở mục sau bảng.

| # | Lệnh | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 0<br>10' | Chỉ đọc, trên vCenter:<br>• host .26: RAM còn trống, alarm<br>• SvrApp.06-Local.01: dung lượng trống, số VM<br>• `PCCE3_UAT` có trên .26<br>• host .26 → Configure → Time Configuration: NTP Running, trỏ 10.179.120.20<br>• folder của `UAT_Calabrio_172.31.245.66` (đặt VM mới vào cùng folder)<br>• vCenter Search "172.31.245.120"<br>Kết quả G2 do Đăng gửi | RAM .26 còn ≥ 40 GB, không có alarm mới; datastore còn ≥ 350 GB và vẫn 0 VM; NTP .26 vẫn OK như 25/11 (giờ host lệch thì dừng, vì VMware Tools vẫn chỉnh giờ guest theo host khi snapshot hoặc resume); Search không ra kết quả; G2 rỗng. Ghi số liệu vào "Kết quả thực tế" | — |
| 1<br>30–60' | **G5:**<br>• Đăng tải `ubuntu-24.04.x-live-server-amd64.iso`, `SHA256SUMS`, `SHA256SUMS.gpg` từ `https://releases.ubuntu.com/24.04/`<br>• kiểm theo **khối ISO**<br>• Datastore Browser → `[Infra_SVR.01] ISO-/` → Upload Files | Hash khớp dòng trong `SHA256SUMS`; `gpg --verify` báo "Good signature" từ khoá `8439 38DF 228D 22F7 B374 2BC0 D94A A3F0 EFE2 1092` [KTC]; file hiện trong `ISO-/` đúng dung lượng | Xoá đúng file ISO vừa upload |
| 2<br>15' | New Virtual Machine theo §2:<br>• tên, folder, host .26, datastore SvrApp.06-Local.01<br>• Compatibility ESXi 6.5 and later; Guest OS Ubuntu Linux (64-bit)<br>• CPU 8, Cores per Socket 8; Memory 32 GB; Shares CPU và Memory **Low**<br>• SCSI controller 0 = VMware Paravirtual; Hard disk 1 80 GB Thin<br>• Add SCSI controller 1 = VMware Paravirtual; Hard disk 2 200 GB Thin trên SCSI(1:0)<br>• Network adapter 1: VMXNET3, `PCCE3_UAT`, **bỏ tick "Connect At Power On"**<br>• CD/DVD: Datastore ISO File = ISO ở bước 1, tick "Connect At Power On"<br>• VM Options: Boot firmware BIOS; VMware Tools **bỏ tick** "Synchronize guest time with host"; Advanced → Edit Configuration: thêm `disk.EnableUUID` = `TRUE` (đĩa có ID ổn định trong `/dev/disk/by-id`; UI không có mục này thì bỏ qua, bước 3b xử lý)<br>• Notes: "WFM UAT VTB, CR-WFM-VM 2026-12-03, OS: Dang, app: <dev WFM>" | Task "Create virtual machine" Completed. Summary: VM version 13, 8 vCPU / 32 GB, 2 đĩa Thin 80 / 200 GB trên 2 controller PVSCSI, NIC VMXNET3 đang ngắt, VM nằm trên .26; Configuration Parameters có `disk.EnableUUID = TRUE` | Delete from Disk **đúng VM** `UAT_WFM_172.31.245.120`. Xoá theo tên VM, không theo folder ([[FHN01]] mục "Bẫy khi dọn") |
| 3<br>25' | Power on, mở Web Console, cài theo **khối INST**. Đăng tự gõ mật khẩu. Cài xong → Reboot Now → trong vCenter bỏ tick "Connected" và "Connect At Power On" của CD/DVD | Boot vào `uat-wfm login:`. Sau khi Đăng đăng nhập: `lsb_release -d` ra Ubuntu 24.04.x; `lsblk` thấy đĩa 80G có LVM chứa `/`, đĩa 200G **trống**; `df -h /` khoảng 76G; `systemctl is-active open-vm-tools` = active và vCenter báo VMware Tools "Running (Guest Managed)"; `debconf-show grub-pc \| grep install_devices` ra `/dev/disk/by-id/…`. Ra `/dev/sdX` thì làm **bước 3b** (khối G) trước khi đi tiếp | Power off, Delete from Disk (VM chưa dùng) |
| 4<br>20' | Trên console, **NIC vẫn ngắt**: chạy **khối N** (IP tĩnh), rồi **khối A** (A1 thêm SSH key, A2 khoá đăng nhập bằng mật khẩu và root). Kiểm xong mới vào Edit Settings → Network adapter 1: tick **"Connected"** và **"Connect At Power On"** | Trước khi cắm: dòng `grep` cuối khối N ra đúng `Address=172.31.245.120/24`, `Gateway=172.31.245.1`, `DNS=172.31.245.20`, `Domains=pcce3uat.com`; `sshd -T` có `permitrootlogin no`, `passwordauthentication no`, `kbdinteractiveauthentication no`; ghi lại fingerprint host key (dòng cuối khối A2). Sau khi cắm: `ip -br a` có 172.31.245.120/24; `ping -c3 172.31.245.20` OK; `ip neigh show 172.31.245.1` có MAC (FortiGate có thể không trả ping); `getent hosts uat-finesse.pcce3uat.com` ra .56. Đăng kiểm ARP trên FG: MAC của .120 trùng MAC NIC trên vCenter | Bỏ tick Connected. Mạng: `rm -f /etc/netplan/60-basebs.yaml /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg && cp -a /root/netplan.bk-<TS>/. /etc/netplan/ && netplan apply`. SSH: `rm /etc/ssh/sshd_config.d/10-basebs.conf && systemctl reload-or-restart ssh` |
| 5<br>10' | **Khối T**: múi giờ, NTP .20 | `timedatectl` ra Asia/Ho_Chi_Minh và `System clock synchronized: yes`; `timedatectl timesync-status` có Server 172.31.245.20, offset < 1 s; log `journalctl -u systemd-timesyncd` không có `too large root distance`. Có dòng đó thì làm **bước 5b** (cuối khối T) | `rm -f /etc/systemd/timesyncd.conf.d/60-basebs.conf; systemctl restart systemd-timesyncd` |
| 6<br>10' | Kiểm SSH: Đăng mở phiên **mới** từ máy trạm, `ssh baseadmin@172.31.245.120`. Giữ phiên console mở tới khi xong | Fingerprint host key khớp số ghi ở bước 4; vào bằng key OK, `sudo -i` OK; `echo "$SSH_CONNECTION"` có trường đầu thuộc 10.69.68.0/24 (không thuộc thì ghi lại IP thấy được và **dừng trước bước 11** để Đăng chọn dải cho `admin_v4`); `ssh -o PubkeyAuthentication=no -o PreferredAuthentications=password,keyboard-interactive baseadmin@172.31.245.120` bị từ chối (`Permission denied (publickey)`) | Chỉ để gỡ rối khi key không vào được: trên console `rm /etc/ssh/sshd_config.d/10-basebs.conf && systemctl reload-or-restart ssh`; sửa xong thì chạy lại A2 |
| 7<br>5' | **Khối I** (G3): thử ra Internet và tới các cổng PCCE UAT | Ghi lại 3 mã HTTP (`ubuntu`, `security`, `docker`) và chọn nhánh theo quy tắc ngay dưới khối I. Phải in ra `HDS_OK`, `FINESSE_REST_OK`, `FINESSE_XMPP_TLS_OK` | — |
| 8<br>20' | *(Chỉ khi `ubuntu` và `security` đều 200)* Kiểm nguồn apt theo **khối U**, rồi `apt-get update && DEBIAN_FRONTEND=noninteractive apt-get -y full-upgrade && apt-get -y autoremove --purge`, sau đó `reboot` | Output `apt-get update` có dòng `noble-security InRelease`; `apt-get -s full-upgrade \| grep -c '^Inst'` = 0; `dpkg --audit` rỗng; `debconf-show grub-pc` vẫn trỏ đúng đĩa 80G; lên lại bình thường, `systemctl --failed` rỗng | Chưa có S0, nên rollback là dựng lại VM (VM chưa dùng) |
| 9<br>10' | **Khối D**: format và mount đĩa data | Guard in ra `DISK_OK` trước khi format. `findmnt /data` ra ext4, nhãn `wfmdata`; `df -h /data` khoảng 196G; `/etc/fstab` có đúng 1 dòng mới theo UUID; `mount -a` không lỗi | Xoá dòng `/data` trong fstab (có file `fstab.bk-*`), `umount /data`, `wipefs -a <DEV>1 <DEV>` (đĩa mới, chưa có dữ liệu) |
| 10<br>20' | **Khối K-CFG trước** (phải in `JSON_OK`), **sau đó** khối K-ON hoặc K-OFF theo nhánh đã chọn ở bước 7 | `docker version` và `docker compose version` chạy được; `docker info` có `Docker Root Dir: /data/docker`, `Storage Driver: overlay2` (không phải containerd snapshotter), logging `json-file`; **không** có thư mục `/var/lib/docker`; `ip -br a show docker0` ra 172.19.0.1/24; `systemctl is-enabled docker` = enabled | `apt-get purge -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin`; `rm -rf /data/docker /var/lib/containerd /etc/docker /etc/systemd/system/docker.service.d /etc/apt/sources.list.d/docker.sources /etc/apt/keyrings/docker.asc && systemctl daemon-reload` |
| 11<br>15' | **Khối F** (F1 rồi F2): nftables chỉ lọc chiều vào host, kèm dead-man 10 phút. Nếu bước 6 thấy IP nguồn SSH ngoài 10.69.68.0/24 thì **chưa** làm bước này | Từ máy trạm mở phiên SSH **mới** vào được thì chạy `systemctl stop nft-deadman.timer`. `nft list table inet wfm_host` khớp file; `iptables -t nat -S DOCKER` vẫn còn chain của Docker (không bị xoá) | Không làm gì: sau 10 phút dead-man tự xoá bảng. Chủ động: `nft delete table inet wfm_host; systemctl disable nftables`. Cố ý **không** chép lại `nftables.conf.bk-*`: file gốc có `flush ruleset`, lần restart sau sẽ xoá rule của Docker |
| 12<br>10' | Reboot thử: `systemctl reboot` | Sau khi lên lại: IP đúng, NIC vẫn connected; `/data` đã mount; docker, nftables, systemd-timesyncd đều active; `systemctl --failed` rỗng | Sửa theo bước lỗi |
| 13<br>5' | vCenter: Take Snapshot `S0-OS-baseline-<ngày>`, không chụp memory, không quiesce | Snapshot Manager có S0 | Delete snapshot S0 |
| 14<br>5' | Ghi kết quả vào CR và [[FHN01]]; báo Đăng, anh Phong IP, hostname, cách vào | — | — |

**Thời lượng:** khoảng 3–4 giờ, chưa tính thời gian tải và upload ISO.

**Giữ snapshot S0** tới khi CR-WFM-APP xong và chạy ổn 7 ngày, rồi xoá. Snapshot trên datastore local sẽ phình theo thời gian.

### Khối ISO (máy trạm Windows, PowerShell, thư mục chứa 3 file)
```powershell
$iso = Get-Item .\ubuntu-24.04.*-live-server-amd64.iso
$h = (Get-FileHash $iso.FullName -Algorithm SHA256).Hash.ToLower()
Select-String .\SHA256SUMS -SimpleMatch $h                                 # phải ra đúng 1 dòng, có đúng tên file ISO
$gpg = 'C:\Program Files\Git\usr\bin\gpg.exe'                             # gpg đi kèm Git for Windows
& $gpg --keyserver hkps://keyserver.ubuntu.com --recv-keys 843938DF228D22F7B3742BC0D94AA3F0EFE21092
& $gpg --verify .\SHA256SUMS.gpg .\SHA256SUMS                              # phải có "Good signature"
```

### Khối INST (installer Ubuntu 24.04, thao tác trên console)
1. English; bàn phím English (US).
2. Kiểu cài: **Ubuntu Server** (không chọn bản minimized).
3. Network: card đang ngắt → **Continue without network**. Proxy để trống; mirror để mặc định (installer sẽ cài từ pool trên ISO).
4. Storage:
   - Chọn **"Use an entire disk"** → chọn **đĩa 80 GB**. Phân biệt bằng dung lượng, **không** chọn đĩa 200 GB.
   - Tick "Set up this disk as an LVM group".
   - Ở màn Storage configuration: sửa `ubuntu-lv` lên **dung lượng tối đa**, vì mặc định installer chỉ cấp khoảng một nửa VG [KTC].
   - Đĩa 200 GB để nguyên, **không** format.
5. Profile:
   - Your name: Dang;
   - server name: `uat-wfm`;
   - username: **`baseadmin`**;
   - mật khẩu: Đăng tự gõ.
6. Ubuntu Pro: Skip.
7. SSH: tick **Install OpenSSH server**; không import key. Nếu có ô "Allow password authentication over SSH" thì để mặc định; khối A ở bước 4 sẽ khoá trước khi cắm mạng.
8. Featured server snaps: **không chọn gì**. Đặc biệt không chọn `docker` dạng snap, vì Docker sẽ cài từ repo chính thức ở bước 10.
9. Cài xong → Reboot Now. Màn hình báo "remove installation medium" thì Enter.
10. Nếu `df -h /` vẫn chỉ khoảng 38G: `lvextend -r -l +100%FREE /dev/ubuntu-vg/ubuntu-lv`.

### Khối G (bước 3b: chỉ khi `install_devices` không phải `/dev/disk/by-id/…`)
```bash
debconf-show grub-pc | grep 'install_devices:'
ls -l /dev/disk/by-path/ | grep -v part                    # tìm đường dẫn của đĩa 80G (SCSI 0:0)
OSDISK=/dev/disk/by-path/pci-0000:03:00.0-scsi-0:0:0:0     # sửa theo kết quả trên
if [ "$(lsblk -bdno SIZE "$(readlink -f "$OSDISK")")" = "85899345920" ]; then
  echo OSDISK_OK
  echo "grub-pc grub-pc/install_devices multiselect $OSDISK" | debconf-set-selections
  debconf-show grub-pc | grep 'install_devices:'
else
  echo "DUNG: $OSDISK khong phai dia 80G"
fi
```
- **Lý do:** tên `sda` / `sdb` có thể đảo giữa 2 controller. Khi đó lần nâng cấp grub sau sẽ nhắm vào đĩa data: dpkg kẹt ở trạng thái lỗi, và có thể không boot được. LAB ngày 02/12 đã gặp đúng lỗi này và sửa bằng by-path ([[2026-12-02-aiqc-1.0.1-lab-vm]] bước 6a).
- `85899345920` byte = 80 GiB, chặn trường hợp chọn nhầm đĩa.

### Khối N (netplan, console, chạy bằng root)
```bash
ip -br link                                    # ghi tên card, thường là ens192
NIC=ens192                                     # sửa theo kết quả trên
BK=/root/netplan.bk-$(date +%Y%m%d-%H%M); mkdir -p "$BK"; cp -a /etc/netplan/. "$BK"/
rm -f /etc/netplan/*.yaml
echo 'network: {config: disabled}' > /etc/cloud/cloud.cfg.d/99-disable-network-config.cfg
cat > /etc/netplan/60-basebs.yaml <<EOF
network:
  version: 2
  renderer: networkd
  ethernets:
    ${NIC}:
      dhcp4: false
      dhcp6: false
      accept-ra: false
      addresses: [172.31.245.120/24]
      routes:
        - to: default
          via: 172.31.245.1
      nameservers:
        addresses: [172.31.245.20]
        search: [pcce3uat.com]
EOF
chmod 600 /etc/netplan/60-basebs.yaml
netplan generate && netplan apply
grep -E '^(Address|Gateway|DNS|Domains)=' /run/systemd/network/10-netplan-${NIC}.network   # phải ra .120/24, gw .1, DNS .20, pcce3uat.com
```
- NIC còn ngắt nên `ip -br a` chưa thấy địa chỉ (networkd chỉ gán địa chỉ khi card có carrier). Đó là bình thường.
- Dòng `grep` là chỗ bắt lỗi gõ sai IP **trước khi** cắm mạng: gõ nhầm `.12` thay vì `.120` sẽ chiếm ARP của máy khác trên VLAN ngân hàng.
- Chạy tiếp khối A, rồi mới tick "Connected" (bước 4).

### Khối T (giờ)
```bash
timedatectl set-timezone Asia/Ho_Chi_Minh
mkdir -p /etc/systemd/timesyncd.conf.d
printf '[Time]\nNTP=172.31.245.20\nFallbackNTP=\n' > /etc/systemd/timesyncd.conf.d/60-basebs.conf
systemctl restart systemd-timesyncd && sleep 15
timedatectl timesync-status; timedatectl
journalctl -u systemd-timesyncd -n 20 --no-pager
```
Nếu `systemctl is-active chrony` ra `active`, tức máy dùng chrony thay vì timesyncd: dừng lại và báo, không tự đổi.

**Bước 5b** (chỉ khi log có `Server has too large root distance`):
```bash
printf '[Time]\nNTP=172.31.245.20\nFallbackNTP=\nRootDistanceMaxSec=15\n' > /etc/systemd/timesyncd.conf.d/60-basebs.conf
systemctl restart systemd-timesyncd && sleep 15 && timedatectl timesync-status
```
- timesyncd bỏ qua server có root distance lớn hơn 5 s (mặc định của `RootDistanceMaxSec`) [KTC]. Windows DC lấy giờ từ đồng hồ của chính máy (Local CMOS Clock) thường báo khoảng 10 s. Lúc kiểm ngày 03/12, .20 chỉ trả lời 1/2 mẫu.
- Nâng ngưỡng lên 15 s nghĩa là chấp nhận nguồn giờ kém chính xác hơn; nguồn vẫn là .20. Làm 5b thì ghi "nguồn giờ AD UAT .20" vào "Việc còn mở".

### Khối A (SSH key + sshd; chạy trên console ở bước 4, trước khi cắm mạng)
```bash
# A1: thêm SSH key
ADMIN=baseadmin
install -d -m 700 -o "$ADMIN" -g "$ADMIN" /home/$ADMIN/.ssh
echo '<NỘI_DUNG_id_ed25519.pub_CỦA_ĐĂNG>' >> /home/$ADMIN/.ssh/authorized_keys
chown "$ADMIN:$ADMIN" /home/$ADMIN/.ssh/authorized_keys && chmod 600 /home/$ADMIN/.ssh/authorized_keys
wc -l /home/$ADMIN/.ssh/authorized_keys          # phải là 1
```
```bash
# A2: khoá đăng nhập bằng mật khẩu và root
cat > /etc/ssh/sshd_config.d/10-basebs.conf <<'EOF'
PermitRootLogin no
PasswordAuthentication no
KbdInteractiveAuthentication no
X11Forwarding no
EOF
install -d -m 0755 /run/sshd                     # xem ghi chú bên dưới
sshd -t && systemctl reload-or-restart ssh
sshd -T | grep -Ei '^(permitrootlogin|passwordauthentication|kbdinteractiveauthentication) '
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub     # ghi lại, so ở lần SSH đầu tiên (bước 6)
```
- File `10-basebs.conf` được đọc trước `50-cloud-init.conf` (do installer tạo), và sshd lấy giá trị đầu tiên gặp được [KTC]. Vì vậy `PasswordAuthentication no` ở đây thắng.
- A1 và A2 chạy trên console ở bước 4, **trước khi** cắm mạng, nên không lúc nào VM mở SSH bằng mật khẩu trên VLAN ngân hàng. Key sai thì vẫn vào console để sửa.
- `/run/sshd`: trên 24.04, sshd được khởi động qua `ssh.socket`. Chưa có phiên SSH nào thì thư mục này có thể chưa có, và `sshd -t` sẽ báo `Missing privilege separation directory` [KTC].
- Dev WFM cần SSH thì thêm public key của họ ở CR-WFM-APP, không mở lại đăng nhập bằng mật khẩu.

### Khối I (G3 + cổng PCCE UAT)
```bash
curl -sS -o /dev/null -w 'ubuntu %{http_code}\n'   --max-time 10 http://archive.ubuntu.com/ubuntu/dists/noble/Release
curl -sS -o /dev/null -w 'security %{http_code}\n' --max-time 10 http://security.ubuntu.com/ubuntu/dists/noble-security/Release
curl -sS -o /dev/null -w 'docker %{http_code}\n' --max-time 10 https://download.docker.com/linux/ubuntu/gpg
timeout 3 bash -c '</dev/tcp/172.31.245.53/1433' && echo HDS_OK
timeout 3 bash -c '</dev/tcp/172.31.245.56/8445' && echo FINESSE_REST_OK
timeout 3 bash -c '</dev/tcp/172.31.245.56/5223' && echo FINESSE_XMPP_TLS_OK
```
**Quy tắc chọn nhánh:**
- `ubuntu` và `security` đều `200`: làm bước 8 (vá OS). Thiếu một trong hai: bỏ bước 8, ghi "OS chưa vá" vào "Việc còn mở".
- `docker` = `200`: bước 10 dùng K-ON. Khác `200`: dùng K-OFF.
- Mã `30x` không tính là ra được Internet, vì có thể là trang chặn của proxy.

### Khối U (nguồn apt, đầu bước 8)
```bash
grep -Ev '^\s*(#|$)' /etc/apt/sources.list.d/ubuntu.sources
grep -Ev '^\s*(#|$)' /etc/apt/sources.list 2>/dev/null
```
Phải thấy `archive.ubuntu.com` với `noble noble-updates`, và `security.ubuntu.com` với `noble-security`, ở một trong hai file. Cài bằng "Continue without network" có thể để thiếu hoặc tắt các nguồn này [KTC]. Nếu thiếu thì ghi lại file mặc định của 24.04:
```bash
cp -a /etc/apt/sources.list.d/ubuntu.sources /root/ubuntu.sources.bk-$(date +%Y%m%d-%H%M) 2>/dev/null
cat > /etc/apt/sources.list.d/ubuntu.sources <<'EOF'
Types: deb
URIs: http://archive.ubuntu.com/ubuntu/
Suites: noble noble-updates noble-backports
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg

Types: deb
URIs: http://security.ubuntu.com/ubuntu/
Suites: noble-security
Components: main restricted universe multiverse
Signed-By: /usr/share/keyrings/ubuntu-archive-keyring.gpg
EOF
```

### Khối D (đĩa data)
```bash
lsblk -dpno NAME,SIZE,TYPE,MOUNTPOINTS          # tìm đĩa 200G (đĩa chứa / là đĩa 80G)
DEV=/dev/sdX                                     # điền đúng đĩa 200G, KHÔNG phải đĩa chứa /
if [ "$(lsblk -bdno SIZE "$DEV")" = "214748364800" ] \
   && [ "$(lsblk -no NAME "$DEV" | wc -l)" = "1" ] \
   && ! blkid -p "$DEV" >/dev/null 2>&1; then
  echo DISK_OK
  parted -s "$DEV" mklabel gpt mkpart wfmdata ext4 1MiB 100% && udevadm settle \
  && mkfs.ext4 -L wfmdata "${DEV}1" \
  && UUID=$(blkid -s UUID -o value "${DEV}1") && echo "UUID=$UUID" \
  && cp -a /etc/fstab /etc/fstab.bk-$(date +%Y%m%d-%H%M) \
  && mkdir -p /data && echo "UUID=$UUID /data ext4 defaults,noatime 0 2" >> /etc/fstab \
  && systemctl daemon-reload && mount /data && findmnt /data && df -h /data \
  && mkdir -p /data/docker /data/wfm /data/backup && chmod 710 /data/docker
else
  echo "DUNG: $DEV khong phai dia 200G trong - KHONG format"
fi
```
Guard kiểm 3 điều: đúng 200 GiB, chưa có partition, chưa có chữ ký filesystem. Lệnh format nằm **trong** nhánh `then`, nên guard sai thì không lệnh ghi đĩa nào chạy, kể cả khi dán cả khối một lần. Đây là bài học từ LAB ngày 02/12: thứ tự `sda` / `sdb` có thể đảo giữa các controller ([[2026-12-02-aiqc-1.0.1-lab-vm]]).

fstab cố ý **không** đặt `nofail`. Mất đĩa data thì VM dừng ở emergency mode và sửa qua console. Như vậy an toàn hơn là để Docker và PostgreSQL chạy trên đĩa OS với dữ liệu rỗng.

### Khối K-CFG (cấu hình Docker, chạy TRƯỚC khi cài gói)
```bash
mkdir -p /etc/docker
cat > /etc/docker/daemon.json <<'EOF'
{
  "data-root": "/data/docker",
  "features": { "containerd-snapshotter": false },
  "log-driver": "json-file",
  "log-opts": { "max-size": "50m", "max-file": "5" },
  "bip": "172.19.0.1/24",
  "default-address-pools": [ { "base": "172.19.128.0/17", "size": 24 } ],
  "live-restore": true
}
EOF
python3 -m json.tool /etc/docker/daemon.json >/dev/null && echo JSON_OK
mkdir -p /etc/systemd/system/docker.service.d
printf '[Unit]\nRequiresMountsFor=/data\n' > /etc/systemd/system/docker.service.d/10-basebs.conf
```
**Vì sao phải đổi dải mạng của Docker:**
- Mặc định Docker cấp dải từ 172.17.0.0/16 tới 172.31.0.0/16, sau đó tới 192.168.0.0/16 [KTC].
- Dải mặc định này **trùng cả dải 172.31.0.0/16 của VTB**, trùng 172.17.203.0/24 (UAT SMB / LAB), và trùng các dải 192.168.x của VTB.
- Chọn 172.19.0.0/16 vì vault không ghi dải này ở đâu. Trước khi chạy vẫn phải kiểm route theo G2.

**Hai thiết lập khác:**
- **`containerd-snapshotter: false`:**
  - Từ Docker Engine 29, bản cài mới mặc định dùng containerd image store. Khi đó image và layer nằm ở `/var/lib/containerd` trên đĩa OS, còn `data-root` chỉ chứa volume [KTC, theo review của app-ops].
  - Tắt đi để giữ overlay2 và để mọi thứ nằm trong `/data/docker`. Verify ở bước 10: `Storage Driver: overlay2`.
  - Nếu Docker không nhận tuỳ chọn này (vẫn báo containerd snapshotter): dừng, báo. Phương án thay là bind-mount `/var/lib/containerd` vào `/data/containerd`.
- **Drop-in `RequiresMountsFor=/data`:** thiếu đĩa data thì Docker không chạy, tránh PostgreSQL tự tạo DB rỗng trên đĩa OS.

### Khối K-ON (nhánh online)
```bash
apt-get update && apt-get install -y ca-certificates curl
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
if gpg --show-keys --with-colons /etc/apt/keyrings/docker.asc | grep -q '9DC858229FC7DD38854AE2D88D81803C0EBFCD88'; then
  echo KEY_OK; chmod a+r /etc/apt/keyrings/docker.asc
else
  echo "KEY_SAI - DUNG"; rm -f /etc/apt/keyrings/docker.asc   # thiếu khoá thì apt không cài được gì từ repo Docker
fi
cat > /etc/apt/sources.list.d/docker.sources <<EOF
Types: deb
URIs: https://download.docker.com/linux/ubuntu
Suites: $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}")
Components: stable
Signed-By: /etc/apt/keyrings/docker.asc
EOF
apt-get update
apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
systemctl enable --now docker && docker version && docker compose version
docker info --format '{{.DockerRootDir}} {{.Driver}} {{.LoggingDriver}}'; ip -br a show docker0; ls -d /var/lib/docker 2>/dev/null || echo NO_VAR_LIB_DOCKER
```

### Khối K-OFF (nhánh offline, khi `docker` không trả 200 ở khối I)
1. **Máy trạm (Đăng tự tải):**
   - Từ `https://download.docker.com/linux/ubuntu/dists/noble/`: tải `InRelease` và `stable/binary-amd64/Packages`.
   - Từ `https://download.docker.com/linux/ubuntu/dists/noble/pool/stable/amd64/`: tải 5 file `.deb` cùng một bộ phiên bản: `containerd.io`, `docker-ce-cli`, `docker-ce`, `docker-buildx-plugin`, `docker-compose-plugin`.
   - Khoá: `https://download.docker.com/linux/ubuntu/gpg`, lưu thành `docker.asc`.
2. **Kiểm trên máy trạm** (PowerShell, trong thư mục chứa các file):
```powershell
$gpg = 'C:\Program Files\Git\usr\bin\gpg.exe'
& $gpg --show-keys --with-colons docker.asc | Select-String '9DC858229FC7DD38854AE2D88D81803C0EBFCD88'   # phải ra 1 dòng fpr
& $gpg --import docker.asc
& $gpg --verify InRelease                                     # phải có "Good signature"
Select-String InRelease -SimpleMatch ((Get-FileHash Packages -Algorithm SHA256).Hash.ToLower())   # phải ra dòng có stable/binary-amd64/Packages
Get-ChildItem *.deb | ForEach-Object {
  $h = (Get-FileHash $_.FullName -Algorithm SHA256).Hash.ToLower()
  if (Select-String Packages -SimpleMatch "SHA256: $h" -Quiet) { "OK   $($_.Name)" } else { "SAI  $($_.Name)" }
}                                                             # cả 5 file phải OK
```
3. **Chép vào VM.** PowerShell không tự mở rộng `*.deb` cho lệnh ngoài, nên liệt kê file bằng `Get-ChildItem`:
```powershell
ssh baseadmin@172.31.245.120 mkdir -p /tmp/docker-debs
scp (Get-ChildItem *.deb).Name baseadmin@172.31.245.120:/tmp/docker-debs/
```
4. **Cài trên VM:** `apt-get install -y --no-install-recommends /tmp/docker-debs/*.deb`, rồi chạy 2 dòng cuối của khối K-ON (`systemctl enable --now docker …` và `docker info …`). Dùng `--no-install-recommends` vì không có mạng, apt sẽ lỗi nếu cố tải gói recommends như `docker-ce-rootless-extras`, `pigz`.
   - Nếu apt báo thiếu gói phụ thuộc: dừng lại và báo. Không tự tải thêm từ nguồn khác.
5. **Lưu ý:** nhánh offline không vá được OS (bỏ qua bước 8). Đây là rủi ro chấp nhận cho UAT, ghi vào "Việc còn mở".

### Khối F (nftables, chỉ lọc chiều vào host)
**F1** (kiểm có `nft`):
```bash
command -v nft && echo NFT_OK || echo "THIEU nft"   # thiếu: nhánh online thì apt-get install -y nftables rồi chạy lại dòng này; nhánh offline thì dừng, báo
```
**F2** (chỉ chạy khi F1 in `NFT_OK`):
```bash
cp -a /etc/nftables.conf /etc/nftables.conf.bk-$(date +%Y%m%d-%H%M)
cat > /etc/nftables.conf <<'EOF'
#!/usr/sbin/nft -f
# BaseBS WFM UAT: chỉ lọc chiều vào của chính host.
# KHÔNG dùng "flush ruleset": Docker giữ bảng riêng (iptables-nft).
table inet wfm_host
delete table inet wfm_host
table inet wfm_host {
  set admin_v4 {
    type ipv4_addr
    flags interval
    elements = { 10.69.68.0/24 }
  }
  chain input {
    type filter hook input priority filter; policy drop;
    iif "lo" accept
    ct state established,related accept
    ct state invalid drop
    ip protocol icmp accept
    meta l4proto ipv6-icmp accept
    tcp dport 22 ip saddr @admin_v4 accept
    tcp dport { 80, 443 } accept
    counter
  }
}
EOF
mkdir -p /etc/systemd/system/nftables.service.d
cat > /etc/systemd/system/nftables.service.d/10-basebs.conf <<'EOF'
[Service]
ExecStop=
ExecStop=-/usr/sbin/nft delete table inet wfm_host
EOF
systemctl daemon-reload
nft -c -f /etc/nftables.conf && echo SYNTAX_OK
systemctl stop nft-deadman.timer 2>/dev/null; systemctl reset-failed nft-deadman.service 2>/dev/null
systemd-run --unit=nft-deadman --on-active=10min /usr/sbin/nft delete table inet wfm_host
systemctl enable nftables && systemctl restart nftables && nft list table inet wfm_host
iptables -t nat -S DOCKER | head -3                    # chain của Docker phải còn
```
- **Override `ExecStop`:** mặc định unit `nftables.service` của Ubuntu chạy `nft flush ruleset` khi stop [KTC]. Lệnh đó sẽ xoá luôn rule của Docker, nên phải đổi ExecStop thành chỉ xoá bảng `wfm_host`. Dấu `-` để lần restart đầu không báo lỗi khi bảng chưa có.
- **Dead-man:** dòng `systemctl stop nft-deadman.timer …` trước `systemd-run` để chạy lại khối F không bị lỗi trùng tên unit.
- **Cổng 80/443:** cổng publish của Docker đi qua chain FORWARD, không qua INPUT, nên bảng này không chặn được truy cập vào container. FortiGate chỉ lọc được người dùng ngoài VLAN 245; 42 VM cùng VLAN vào thẳng .120 qua L2. Vì vậy ở CR-WFM-APP:
  - chỉ publish 80/443 của nginx;
  - DB, Redis, API không publish, hoặc bind `127.0.0.1:`;
  - cần lọc nguồn cho cổng container thì dùng chain `DOCKER-USER`.
- **SSH:** chỉ mở cho dải VPN 10.69.68.0/24. Có thêm jump host hoặc RemoteGW thì thêm IP vào set `admin_v4`.

### Lịch sử sửa
- **Rev 1 (03/12):** bản đầu.
- **Rev 2 (03/12):** sửa theo review chéo của app-ops (1 lỗi chặn, 7 nên sửa, 9 nhỏ); agent chính đã đối chiếu từng điểm.
  - **Lỗi chặn:** bước 10 chạy K-CFG **trước** khi cài Docker. Bản 1 ghi ngược thứ tự, nên Docker sẽ khởi động với cấu hình mặc định: `/var/lib/docker` nằm trên `/`, docker0 lấy 172.17.0.1/16.
  - **Docker:** tắt containerd image store; thêm drop-in `RequiresMountsFor=/data`; guard fingerprint khoá Docker.
  - **Đĩa OS và grub:** thêm `disk.EnableUUID`, kiểm `grub-pc/install_devices`, có bước 3b dùng by-path.
  - **SSH:** khối A chạy trước khi cắm mạng; kiểm IP nguồn SSH (`SSH_CONNECTION`); so fingerprint host key.
  - **Rollback bước 4:** xoá file netplan mới trước khi chép lại bản cũ.
  - **Giờ:** xử lý trường hợp timesyncd báo root distance quá lớn (bước 5b).
  - **Vá OS và nhánh offline:** kiểm nguồn apt (khối U); quy tắc chọn nhánh online / offline; lệnh kiểm đầy đủ cho nhánh offline.
  - **Khác:** G2 grep đúng IP; nftables tách F1 / F2.
- **Sau duyệt (03/12 13:40), không đổi lệnh, bước hay phạm vi:** ghi bản ISO cụ thể vào G5; sửa ước tính dung lượng ISO từ 3 GB thành 4 GB; sửa giờ kết thúc bước 0 thành 13:36 theo log phiên (bản trước ghi 13:40 là giờ ước tính). Sửa ghi chú cổng XMPP ở §0: đọc lại thì PDF trang 1 có ghi Finesse A/B (8445, 5222). Bản trước ghi nhầm là tài liệu không nói WFM dùng cổng nào.
- **Lệch khi thực hiện (03/12–04/12), không phải rev mới:**
  - Khối gõ vào VM khác CR ở 3 chỗ: bỏ comment tiếng Việt, `NIC=ens224`, `ADMIN=baseuser` (xem bước 4).
  - Bước 6: theo quyết định của Đăng (03/12), mở lại đăng nhập SSH bằng mật khẩu bằng chính lệnh rollback của bước 6, không chạy lại A2. Ngày 04/12 Đăng chốt giữ cả key và mật khẩu.

### Phê duyệt
- Người duyệt: Đăng. Cú pháp duyệt: **"DUYỆT CR-WFM-VM"**.
- Thời điểm duyệt: **2026-12-03 13:31 (UTC+7)**. Đăng gõ "DUYỆT CR-WFM-VM" trong chat, áp dụng cho **rev 2**. Lúc duyệt G2, G5 chưa đạt và chưa chốt tài khoản vCenter, nên bước 2 trở đi chỉ chạy khi các mục này xong.

### Kết quả thực tế
| # | Thời gian | Kết quả | Đạt? |
|---|---|---|---|
| 0 | 13:32–13:36 | Chỉ đọc, phiên `tinn@ccxbasebs.com`, qua Chrome.<br>• Host .26: Connected, 34 VM, uptime 1041 ngày, CPU 14,86 / 78,98 GHz, **RAM còn 116,73 / 382,62 GB**; All Issues và Triggered Alarms đều 0.<br>• SvrApp.06-Local.01: VMFS 5, Normal, **còn 433,27 / 439 GB**, tab VMs "No items to display" (0 VM).<br>• Port group `PCCE3_UAT` có trong tab Networks của .26 (có cả `PCCE3-WFM`).<br>• Time Configuration .26: NTP Client Enabled, Running, server 10.179.120.20; giờ host 13:33:22.<br>• Folder của `UAT_Calabrio_172.31.245.66` là **`VTB UAT's VMs`** (cùng cấp có folder `VTB UAT Monolith`).<br>• Tìm "172.31.245.12" trên vCenter: No results found. Đối chứng "172.31.245.11" ra 5 VM (.111–.114, .118), nên ô search hoạt động đúng. Danh sách VM có `UAT_DWH_…118` và `UAT_uCRM_Mono…130–132`, không VM nào dùng .119–.129.<br>• Quyền: menu Actions của host .26 có "New Virtual Machine..." bấm được với phiên `tinn` (chỉ mở menu xem, bấm Esc, không chạy gì).<br>• **G2: chưa có** kết quả CLI của Đăng. | Đạt phần vCenter; G2 chờ |
| 1 | 13:55–14:55 | Đăng đồng ý trong chat ("Tải 24.04.5"). CR ghi Đăng tải, nay Claude tải thay.<br>• `SHA256SUMS` (893 B) và `SHA256SUMS.gpg` (833 B) tải từ `https://releases.ubuntu.com/24.04/`, lưu ở `C:\Users\DevMaster\Downloads\ubuntu-24.04.5\`. Dòng của ISO trong `SHA256SUMS` là `97f3d7ffb032c3eb3b23d2c8be9cc76e60c2c1f2c0146ba5ba9fe01cafae0fd8`, trùng số đã ghi ở G5.<br>• `gpg --verify SHA256SUMS.gpg SHA256SUMS`: **Good signature** từ "Ubuntu CD Image Automatic Signing Key (2012)", primary key fingerprint `8439 38DF 228D 22F7 B374 2BC0 D94A A3F0 EFE2 1092`, khớp CR. Cảnh báo "not certified with a trusted signature" là bình thường.<br>• Cách kiểm: dùng keyring tạm (`GNUPGHOME` trong thư mục scratchpad), không đụng keyring của máy trạm. `gpg --recv-keys` báo lỗi vì dirmngr của Git for Windows không chạy, nên lấy khoá qua HTTPS từ `keyserver.ubuntu.com/pks/lookup` rồi import. Fingerprint vẫn khớp. Lần sau chạy khối ISO trên máy này thì dùng cách lấy khoá qua HTTPS.<br>• ISO tải xong lúc 13:56:23–13:59:54, trung bình khoảng 19 MB/s, dung lượng 4.080.486.400 byte. `sha256sum` ra `97f3d7ffb032c3eb3b23d2c8be9cc76e60c2c1f2c0146ba5ba9fe01cafae0fd8`, **khớp đúng 1 dòng** trong `SHA256SUMS` đã kiểm chữ ký (so bằng `grep -F`, không so bằng mắt).<br>• Sau upload, vCenter phải hiện file đúng **3.984.850 KB**.<br>• Upload: công cụ upload của Chrome chỉ nhận file dưới 10 MB, nên Đăng tự bấm Upload Files. Tab vCenter đã mở sẵn `[Infra_SVR.01] ISO-/`, phiên vẫn là `tinn`. <br>• **14:16:51, upload lần 1 lỗi:** task upload báo "The operation failed", 0 B / 3,80 GB. vCenter cho biết trình duyệt không tin chứng chỉ của host **10.179.110.21**, host mà vCenter chọn để nhận file (KB 2147256). Không có file dở dang nào trong `ISO-/`.<br>• Kiểm từ máy trạm lúc 14:22: TCP 443 tới .21 thông. Chứng chỉ có CN=10.179.110.21, do VMCA của vcsa.ccxbasebs.com cấp, hạn 31/10/2028, SHA-256 `EF:BC:52:EF:39:C5:DF:34:48:A8:96:55:0B:DE:D6:21:3B:74:69:83:17:AA:11:C2:9A:86:B2:FD:BF:9A:52:35`.<br>• Xử lý: Đăng mở https://10.179.110.21, tự chấp nhận chứng chỉ, rồi upload lại. Đây là lần thử lại thứ 1.<br>• **Upload lần 2 (thử lại lần 1): Completed.** Đăng upload lúc 14:24:06–14:55:03, khoảng 31 phút, trung bình khoảng 2,2 MB/s qua VPN. Khung upload ghi "1/1 items completed (3.80 GB / 3.80 GB)".<br>• Claude kiểm trên vCenter lúc 14:5x: `[Infra_SVR.01] ISO-/ubuntu-24.04.5-live-server-amd64.iso` có dung lượng **3.984.850 KB**, khớp mong đợi (4.080.486.400 byte), modified 14:54:56, loại ISO Image. | **Đạt** |
| G2 | 15:12 | Đăng tự chạy 4 lệnh CLI chỉ đọc và báo trong chat: "G2 rỗng hết". Gồm: trên FortiGate FHN1, `get system arp` grep .120 và .121, `get router info routing-table all` grep `172.19.`; trên FHN1.ExtSW, `show ip route` include `172.19.`. Kết luận: không có ARP của .120 / .121, không có route 172.19.x. | **Đạt** (Đăng xác nhận) |
| 2 | 15:12–15:25 | Wizard New Virtual Machine trên host .26, phiên `tinn`.<br>• Wizard tự chọn sẵn datastore Cust_SAN.BK; đã đổi sang **SvrApp.06-Local.01**.<br>• Trang Ready to complete khớp §2: tên `UAT_WFM_172.31.245.120`, folder `VTB UAT's VMs`, host 10.179.110.26, Ubuntu Linux (64-bit), 8 CPU, 32 GB, 1 NIC `PCCE3_UAT` VMXNET 3, 2 SCSI controller VMware Paravirtual, đĩa 1 80 GB ở SCSI(0:0), đĩa 2 200 GB ở SCSI(1:0), ESXi 6.5 and later (VM version 13).<br>• Task "Create virtual machine" **Completed** 15:22:03–15:22:11, initiator `CCXBASEBS\tinn`. VM id `vm-1091`.<br>• Summary sau khi tạo: Powered Off; CPU 8, shares 4000 (Low); RAM 32 GB, shares 163840 (Low); Hard disk 1 80 GB **Thin** và Hard disk 2 200 GB **Thin**, cả 2 trên SvrApp.06-Local.01 (còn 433,27 GB); SCSI controller 0 và 1 đều là VMware paravirtual; NIC VMXNET 3, MAC `00:50:56:ad:08:47`; Storage usage 2,28 KB.<br>• Mở Edit Settings chỉ để xem, rồi Cancel (không phát sinh task Reconfigure):<br>  – NIC **không** tick "Connect At Power On";<br>  – CD/DVD là Datastore ISO File `[Infra_SVR.01] ISO-/ubuntu-24.04.5-live-server-amd64.iso`, có tick "Connect At Power On", gắn ở SATA(0:0);<br>  – Firmware BIOS;<br>  – VMware Tools **không** tick "Synchronize guest time with host" (mặc định đã tắt sẵn);<br>  – Configuration Parameters có `disk.EnableUUID = TRUE`.<br>• Notes: `WFM UAT VTB, CR-WFM-VM 2026-12-03, OS: Dang, app: <dev WFM>`. Task "Reconfigure virtual machine" Completed lúc 15:25:00. Tên dev WFM điền sau. | **Đạt** |
| 3 | 15:26–16:40 | Power on, cài theo khối INST trên Web Console; Đăng tự gõ mật khẩu. Những điểm khác CR hoặc cần ghi lại:<br>• Màn Storage: installer **chọn sẵn đĩa 200 GB**. Đã đổi sang đĩa 80 GB và kiểm lại ở màn xác nhận.<br>• `ubuntu-lv` mặc định 38,996G → sửa thành 77,996G (tối đa).<br>• Profile: **Đăng tự nhập, username là `baseuser`** (CR ghi `baseadmin`). Các khối sau dùng `ADMIN=baseuser`.<br>• Web Console không nhận phím Shift khi Claude gõ qua extension Chrome; bật "Enforce US Keyboard Layout" cũng không đỡ. Cách xử lý: gửi phím Shift riêng bằng KeyboardEvent vào canvas của console.<br>• 15:42:19 Edit Settings → CD/DVD: bỏ tick "Connect At Power On" ("Connected" đã tắt sẵn vì installer đã eject đĩa). Task Reconfigure Completed, initiator `CCXBASEBS\tinn`. Enter ở màn "remove the installation medium" → reboot.<br>• Boot vào `uat-wfm login:`; cloud-init xong 15:45:16 (DataSourceNone). `systemd-networkd-wait-online` chờ khoảng 2 phút vì NIC đang ngắt, đúng như dự kiến.<br>• 16:37 Đăng đăng nhập `baseuser` rồi `sudo -i`.<br>• Kiểm:<br>  – `lsb_release -d`: Ubuntu 24.04.5 LTS; kernel 6.8.0-139-generic (trước khi vá);<br>  – `lsblk`: sda 80G gồm sda1 1M, sda2 2G ext4 `/boot`, sda3 78G LVM → `ubuntu--vg-ubuntu--lv` 78G ext4 `/`; **sdb 200G trống**;<br>  – `df -h /`: 77G, dùng 11G (15%);<br>  – `open-vm-tools` active;<br>  – `grub-pc/install_devices` = `/dev/disk/by-id/scsi-36000c29d723fff9edc1c778d5a4ec006`, đúng WWN của Hard disk 1, nên **không cần bước 3b**;<br>  – chrony inactive, systemd-timesyncd active.<br>• VMware Tools trên vCenter: 16:42 báo "Running"; lúc apt đang chạy báo "Running, version:0 (Not installed)". Kiểm lại sau reboot. | **Đạt** (Tools kiểm lại sau reboot) |
| 4 | 16:38–16:43 | **Cách gõ lệnh:** mỗi khối được ghi vào `/root/cr-wfm-vm/<khối>.sh` bằng heredoc, rồi chạy `sha256sum -c` so với sha256 tính trên máy trạm từ chính CR này; khớp mới chạy (`… \| sha256sum -c && bash …`).<br>• Khác bản CR ở 3 chỗ: bỏ comment tiếng Việt (console chỉ gõ được ASCII), `NIC=ens224`, `ADMIN=baseuser`. Đã diff tự động, không còn khác biệt nào khác.<br>• Trước đó đã gõ `set +H` (tắt history expansion) và `mkdir -p /root/cr-wfm-vm`.<br>• **N:** sha256 `ca751a4e…` OK. `ens224` DOWN, MAC `00:50:56:ad:08:47` (khớp vCenter). `grep` ra `Address=172.31.245.120/24`, `DNS=172.31.245.20`, `Domains=pcce3uat.com`, `Gateway=172.31.245.1`.<br>• **A1:** sha256 `e48075b8…` OK; `authorized_keys` có 1 dòng. Key lấy từ `~/.ssh/id_ed25519.pub` của máy trạm, comment `djlogs-admin`, `SHA256:jD1MoGHI6vf0gJ21mghAaPrn+zLmiMETH4G+x/QZLTo`.<br>• **A2:** sha256 `19ed3a42…` OK; `sshd -T`: permitrootlogin no, passwordauthentication no, kbdinteractiveauthentication no. Host key ED25519 `SHA256:cSkvtFiDFXThiGDPgqGF+0LiBXqFGAyHRsfut0r1H4M`.<br>• 16:42:38 Edit Settings → Network adapter 1: tick "Connected" và "Connect At Power On"; task Reconfigure Completed.<br>• Sau khi cắm:<br>  – `ens224` UP 172.31.245.120/24; `default via 172.31.245.1 proto static`;<br>  – `ping -c3 172.31.245.20` 3/3, khoảng 0,31 ms;<br>  – `ip neigh` của .1 là `00:09:0f:09:00:02` REACHABLE (MAC ảo HA của FortiGate);<br>  – `getent hosts uat-finesse.pcce3uat.com` = 172.31.245.56.<br>• ARP trên FortiGate External-Primary (Đăng chạy `get system arp \| grep 172.31.245.120`):<br>  – lần 1 (03/12, sau bước 12): không ra dòng nào. Có thể ARP đã hết hạn vì VM đứng im sau reboot (suy luận);<br>  – lần 2 (04/12, sau khi Đăng SSH vào lúc 09:54): `172.31.245.120  2  00:50:56:ad:08:47  PCCE3-UAT`. MAC **khớp** NIC trên vCenter. | **Đạt** |
| 5 | 16:43 | **T:** sha256 `746bd854…` OK.<br>• `timesync-status`: Server 172.31.245.20, stratum 3, root distance 142 ms, offset −12,3 ms.<br>• `timedatectl`: Asia/Ho_Chi_Minh (+07), System clock synchronized: yes, NTP service active.<br>• Log không có `too large root distance`, nên không làm bước 5b.<br>• Ghi nhận thêm: 16:42:39, ngay khi cắm NIC và trước khối T, timesyncd với cấu hình mặc định đã đồng bộ được với `ntp.ubuntu.com` 185.125.190.58:123. Nghĩa là VLAN 245 ra được Internet qua UDP 123. | **Đạt** |
| 6 | 16:45– | • Claude kiểm từ máy trạm, không dùng key hay mật khẩu:<br>  – TCP 22 tới .120 thông; IP nguồn **10.69.68.8** (adapter "Ethernet 4"), nằm trong 10.69.68.0/24;<br>  – `ssh-keyscan` ra ED25519 `SHA256:cSkvtFiD…r1H4M`, khớp số ghi ở bước 4;<br>  – `ssh -o BatchMode=yes -o PubkeyAuthentication=no -o PreferredAuthentications=password,keyboard-interactive baseuser@172.31.245.120` bị từ chối: `Permission denied (publickey).`<br>• Đăng thử vào bằng key thì **không dùng được key**. Đăng quyết định trong chat: "không dùng key đc, mở ra, đăng nhập bằng user thôi".<br>• 16:51, chờ apt bước 8 xong rồi mới gõ (gõ chen lúc dpkg đang chạy thì dpkg có thể nhận nhầm phím): chạy đúng lệnh rollback bước 6 của CR, `rm /etc/ssh/sshd_config.d/10-basebs.conf && systemctl reload-or-restart ssh`, RC=0. **Không chạy lại A2**, theo quyết định của Đăng.<br>• Còn lại `50-cloud-init.conf` (`PasswordAuthentication yes`). `sshd -T`: passwordauthentication yes, permitrootlogin without-password (root vẫn không vào được bằng mật khẩu), kbdinteractiveauthentication no, x11forwarding yes, pubkeyauthentication yes. ssh.socket và ssh.service active.<br>• Sau reboot ở bước 8, kiểm từ máy trạm (BatchMode, không dùng mật khẩu): host key không đổi; server mời `publickey,password`.<br>• 04/12 09:54 Đăng SSH từ PowerShell trên máy trạm (`ssh baseuser@172.31.245.120`). Fingerprint ED25519 hiện ra khớp số ghi ở bước 4; Đăng gõ `yes` và vào được. `SSH_CONNECTION` = `10.69.68.8 50698 172.31.245.120 22`.<br>• Ảnh Đăng gửi **không có dòng hỏi mật khẩu** giữa "Permanently added" và "Welcome to Ubuntu". `known_hosts` của profile `DevMaster` có dòng .120 ghi lúc 09:54:47, tức phiên PowerShell dùng đúng profile chứa key `djlogs-admin` (A1 lấy public key từ `~/.ssh/id_ed25519.pub` của profile này). Vì vậy nhiều khả năng Đăng đã vào bằng **key** (suy luận; log sshd sẽ xác nhận). Ghi nhận ngày 03/12 "không dùng được key" là theo lời Đăng, chưa rõ lúc đó thử bằng công cụ nào.<br>• SSH bằng **mật khẩu**: chưa ai thử.<br>• Key `djlogs-admin` vẫn còn trong `authorized_keys`.<br>• **04/12 Đăng chốt trong chat: "giữ cả hai"**, tức SSH vào được bằng cả key lẫn mật khẩu. Không chạy lại A2, không xoá key; cấu hình giữ nguyên như lúc kiểm bước 12. Còn chờ Đăng tự thử SSH bằng mật khẩu. | **Lệch CR** (Đăng quyết định): SSH bằng key và mật khẩu. Chờ thử mật khẩu |
| 7 | 16:45 | **I:** sha256 `63e5bc08…` OK. Ra `ubuntu 200`, `security 200`, `docker 200`, `HDS_OK`, `FINESSE_REST_OK`, `FINESSE_XMPP_TLS_OK`.<br>• Nhánh đã chọn: **làm bước 8**; **bước 10 dùng K-ON**.<br>• Chạy bước 7 trước khi bước 6 xong, vì bước 7 chỉ đọc. | **Đạt** |
| 8 | 16:46– | **U:** `ubuntu.sources` có `archive.ubuntu.com` với noble, noble-updates, noble-backports và `security.ubuntu.com` với noble-security; `sources.list` rỗng. Không cần sửa nguồn apt.<br>• 16:46:25 chạy đúng lệnh vá trong CR, output ghi vào `/root/cr-wfm-vm/step8.log`: `( apt-get update && DEBIAN_FRONTEND=noninteractive apt-get -y full-upgrade && apt-get -y autoremove --purge ) > /root/cr-wfm-vm/step8.log 2>&1; echo STEP8_RC=$?`<br>• Xong 16:49:49, `STEP8_RC=0`, log 831 dòng:<br>  – có dòng `Get:2 http://security.ubuntu.com/ubuntu noble-security InRelease`;<br>  – full-upgrade: `148 upgraded, 7 newly installed, 0 to remove`; autoremove không gỡ gì; log không có dòng `E:` / `W:` / error;<br>  – `apt-get -s full-upgrade \| grep -c '^Inst'` = 0; `dpkg --audit` rỗng;<br>  – `grub-pc/install_devices` vẫn là by-id của đĩa 80G;<br>  – `reboot-required` do libc6, linux-base và kernel `linux-image-6.8.0-151-generic`.<br>• 16:52 `systemctl reboot`. Khoảng 40 giây sau đã lên tới `uat-wfm login:`. Đăng đăng nhập lại console lúc 16:53.<br>• Sau reboot:<br>  – kernel 6.8.0-151-generic; `systemctl --failed` rỗng;<br>  – ssh, open-vm-tools, systemd-timesyncd, systemd-networkd đều active;<br>  – `ens224` UP 172.31.245.120/24; grub vẫn trỏ by-id;<br>  – vCenter: VMware Tools "Running, version:13322 (Guest Managed)".<br>• Motd báo "Failed to connect to https://changelogs.ubuntu.com/meta-release-lts" (kiểm bản phát hành mới). Không ảnh hưởng gì. | **Đạt** |
| 9 | 16:57–17:00 | `lsblk` sau reboot: sda 80G, **sdb 200G**; `lsblk -no NAME /dev/sdb` chỉ 1 dòng; `blkid -p /dev/sdb` RC=2 (không có chữ ký). Đặt `DEV=/dev/sdb`.<br>• Gõ `set +H` (shell mới sau reboot).<br>• **D:** sha256 `ee106b02…` OK; guard in `DISK_OK`.<br>  – `mkfs.ext4`: 52.428.288 block 4k, UUID `74804d37-c725-43f6-b1c8-b9daea8d4ac6`;<br>  – `findmnt /data`: `/dev/sdb1` ext4, nhãn `wfmdata`, `rw,noatime`; `df -h /data`: 196G, còn 186G;<br>  – `/etc/fstab` dòng 13 `UUID=74804d37-… /data ext4 defaults,noatime 0 2`; `diff` với `fstab.bk-20261203-1700` chỉ thêm đúng dòng này;<br>  – `mount -a` RC=0;<br>  – `/data/docker` 710, `/data/wfm` và `/data/backup` 755. | **Đạt** |
| 10 | 17:01–17:04 | **K-CFG:** sha256 `93239681…` OK, in ra `JSON_OK`; drop-in `docker.service.d/10-basebs.conf` có `RequiresMountsFor=/data`.<br>• **K-ON:** sha256 `490a9ac3…` OK, chạy 17:02:20–17:03:10, output ghi vào `/root/cr-wfm-vm/KON.log` (122 dòng, không có dòng `E:` / `W:`). Kết quả:<br>  – `KEY_OK` (khoá Docker đúng fingerprint `9DC8…CD88`);<br>  – Docker Engine **29.10.1**, Docker Compose **v5.8.1**;<br>  – `docker info`: Docker Root Dir `/data/docker`, Storage Driver **overlay2** (không có dòng driver-type của containerd snapshotter), Logging Driver json-file, Cgroup Driver systemd, Live Restore true;<br>  – `docker0` 172.19.0.1/24 (DOWN vì chưa có container);<br>  – `NO_VAR_LIB_DOCKER`; `/var/lib/containerd` chỉ 72K;<br>  – docker và containerd đều enabled; docker active. | **Đạt** |
| 11 | 17:04–17:06 | **F1:** `/usr/sbin/nft`, `NFT_OK`, nftables v1.0.9. Service nftables lúc đầu disabled; file mặc định có `flush ruleset`, đúng như CR dự đoán.<br>• **F2:** sha256 `b6a2b1b8…` OK, chạy khoảng 17:05:10:<br>  – `SYNTAX_OK`; tạo `nft-deadman.timer`; enable nftables;<br>  – `nft list table inet wfm_host` khớp file (set `admin_v4` = 10.69.68.0/24, policy drop, 22 chỉ từ `@admin_v4`, mở 80/443);<br>  – `iptables -t nat -S DOCKER` vẫn ra `-N DOCKER`;<br>  – backup `/etc/nftables.conf.bk-20261203-1705`.<br>• 17:05:28 kiểm từ máy trạm 10.69.68.8:<br>  – SSH tới được sshd (`Permission denied (publickey,password)`, vì cố ý không gửi key hay mật khẩu); `ssh-keyscan` ra đúng host key;<br>  – TCP 80 bị **refused** (firewall cho qua, chưa có dịch vụ).<br>  Đây là cách kiểm thay cho "mở phiên SSH mới": nó chứng minh firewall cho SSH đi qua từ dải admin, mà không cần Claude dùng thông tin đăng nhập của Đăng.<br>• 17:05:44 `systemctl stop nft-deadman.timer`, RC=0; không còn timer `nft-deadman`. nftables enabled + active, docker active. Còn đủ các bảng `ip nat`, `ip filter`, `ip6 nat`, `ip6 filter` của Docker bên cạnh `inet wfm_host`. | **Đạt** |
| 12 | 17:06– | 17:06 `systemctl reboot`; khoảng 40 giây sau đã lên tới `uat-wfm login:`, không rơi vào emergency mode.<br>• Kiểm từ ngoài lúc 17:06:59:<br>  – ping 3/3; SSH tới được sshd; host key không đổi;<br>  – TCP 80 bị refused (được phép); **TCP 5432 bị DROP (timeout)**, nên nftables đã tự nạp lúc boot;<br>  – vCenter: Network adapter 1 **(connected)** `PCCE3_UAT`, CD/DVD Disconnected, VMware Tools "Running, version:13322 (Guest Managed)".<br>• 04/12 09:54 kiểm trong shell: Đăng SSH vào, chạy 1 dòng lệnh chỉ đọc rồi gửi ảnh:<br>  – `ens224` UP 172.31.245.120/24;<br>  – `findmnt /data`: `/dev/sdb1` ext4 `wfmdata`;<br>  – docker, nftables, systemd-timesyncd đều `active`;<br>  – `systemctl --failed` rỗng;<br>  – motd: giờ +07, `/` dùng 15,4% / 76,22 GB, RAM 1%, "0 updates can be applied immediately". Vẫn còn dòng không lấy được `changelogs.ubuntu.com` (xem bước 8). | **Đạt** |
| 13 | 04/12 10:18 | Phiên vCenter hết hạn qua đêm; Đăng đăng nhập lại, vẫn là `tinn@ccxbasebs.com`.<br>• Trước khi chụp: trong menu Snapshots, "Revert to Latest Snapshot" bị mờ, tức VM chưa có snapshot nào.<br>• Take Snapshot: tên `S0-OS-baseline-2026-12-04`; bỏ tick "Snapshot the virtual machine's memory"; không tick quiesce. Đã kiểm cả 2 ô trong DOM trước khi bấm OK. Mô tả: "CR-WFM-VM buoc 13: OS baseline sau buoc 2-12 (Ubuntu 24.04.5, Docker 29.10.1, nftables). Khong memory, khong quiesce. Giu toi khi CR-WFM-APP xong va chay on 7 ngay."<br>• Task "Create virtual machine snapshot" **Completed** lúc 10:18:37, initiator `CCXBASEBS\tinn`.<br>• Manage Snapshots: chỉ có 1 snapshot là `S0-OS-baseline-2026-12-04`, "You are here" nằm ngay dưới; Created 12/04/2026 10:18:37 AM; memory No; quiesce No; Disk usage 10,99 GB (số vCenter hiển thị). Đóng bằng DONE, không bấm nút nào khác. | **Đạt** |
| 14 | 04/12 | • Ghi kết quả vào CR này, [[FHN01]], [[VietinBank]], [[open-questions]] #58 và #61, nhật ký infra-sentinel.<br>• Báo Đăng trong chat: IP 172.31.245.120, hostname `uat-wfm`, SSH user `baseuser` bằng key hoặc mật khẩu, chỉ từ VPN 10.69.68.0/24.<br>• Báo anh Phong: **Đăng gửi email lúc 04/12 10:28** (thread Gmail). Đăng tự rút gọn từ nháp §8:<br>  – giữ: phần VM, mục 1 (gói cài), câu hỏi "Ở UAT có cần SSO";<br>  – bỏ: các mục 5223, SMTP / Firebase, người dùng, SSH của dev, và câu xác nhận chỉ nối PCCE UAT.<br>• 11:08 anh Thanh (Director) trả lời bằng link tài liệu triển khai. 11:28 Đăng trả lời sẽ triển khai theo tài liệu. | **Đạt** |

---

## 5. CR-WFM-APP: cài WFM (đã tách file)
Ngày 04/12 viết lại theo "Hướng dẫn triển khai tổng thể AI-WFM" bản 1.0 (anh Thanh gửi 11:08), thay khung A0–A9 cũ. Bản mới nằm ở [[2026-12-04-wfm-uat-vtb-app]] (rev 3, trình duyệt pha P ngày 04/12). Review tài liệu: [[2026-12-04-wfm-review-huong-dan-trien-khai]].
- **Pha P** (nền: secret, PostgreSQL, Redis, HAProxy, chứng chỉ tạm): làm được ngay sau khi Đăng gõ "DUYỆT CR-WFM-APP-P".
- **Pha A** (cài WFM): chờ G1 (#134–#136).
- **Pha B** (chứng chỉ chính thức, tenant, HDS, Finesse): chờ G0, G4.
- **Các ý của khung cũ vẫn giữ trong CR mới:**
  - không publish DB, Redis, API;
  - `KnownProxies` dùng IP cố định của proxy;
  - container tin CA thay vì tắt kiểm tra chứng chỉ;
  - sao lưu bằng `pg_dump` hằng ngày;
  - lượt quét HDS đầu tiên kéo bù 12 tháng (tài liệu L571), nên chạy ngoài giờ test của team PCCE.

## 6. Luồng mạng
| # | Nguồn → Đích | Cổng | Mục đích | Qua FortiGate? | Trạng thái 03/12 |
|---|---|---|---|---|---|
| 1 | WFM .120 → HDS UAT .53 | TCP 1433 | Job Hangfire đọc `Termination_Call_Detail`, Precision Queue | Không (cùng VLAN) | Cổng mở (test từ VPN). Thiếu SQL login (G4) |
| 2 | WFM → Finesse UAT .56 | TCP 8445 (REST), **5223** (XMPP TLS) hoặc 7443 | Trạng thái agent | Không | 8445 / 5223 / 7443 mở; **5222 đóng** (G1, #116) |
| 3 | WFM → AD UAT .20 | UDP/TCP 53, UDP 123 | DNS, NTP | Không | DNS và NTP trả lời |
| 4 | WFM → SMTP relay | 25 / 587 | Gửi email | ? | Chưa rõ relay nào (#118) |
| 5 | WFM → IdP SSO | 443 | Đăng nhập SSO | ? | ADFS UAT .64:443 không mở từ VPN; chưa rõ dùng SSO hay tài khoản local (#118) |
| 6 | WFM → Firebase (Google) | 443 | Push cho mobile | Có (Internet) | Đề xuất tắt ở UAT (#118) |
| 7 | WFM → archive.ubuntu.com, download.docker.com, registry | 80 / 443 | Cài đặt | Có (Internet) | G3; không ra được thì đi offline |
| 8 | Người dùng (VTB, BaseBS) → WFM | 443 (80 → 443) | Web, SignalR | Có | Chưa có policy (A7, #121) |
| 9 | Admin VPN 10.69.68.0/24 → WFM | 22 | SSH quản trị | Có | VPN → VLAN 245 đã thông (ping, TCP tới .20 / .53 / .56 / .75). TCP 22 kiểm sau khi có VM |

## 7. Việc còn mở
- [x] **Bước 13:** snapshot `S0-OS-baseline-2026-12-04` chụp lúc 04/12 10:18:37. Giữ tới khi CR-WFM-APP xong và chạy ổn 7 ngày, rồi xoá, vì snapshot trên datastore local sẽ phình dần.
- [x] **Bước 14:** Đăng gửi email trả lời anh Phong lúc 04/12 10:28 (bản rút gọn, xem bước 14). Anh Thanh trả lời lúc 11:08 bằng tài liệu triển khai.
- [x] **Chốt cách SSH** (lệch CR bước 6): ngày 04/12 Đăng chọn giữ cả key và mật khẩu. Không làm 2 phương án còn lại: chỉ dùng key (chạy lại A2) và chỉ dùng mật khẩu (xoá key `djlogs-admin`).
- [ ] **Thử SSH bằng mật khẩu** (Đăng tự làm, chưa ai thử): `ssh -o PubkeyAuthentication=no baseuser@172.31.245.120`. Vào xong chạy `journalctl -t sshd --since today --no-pager | grep -E 'Accepted|Failed'`; phải có dòng `Accepted password`.
- [ ] Gate còn mở:
  - G0 (#115);
  - G1 (#134–#136); riêng #116 đã có câu trả lời từ tài liệu;
  - G4 (#118, #119, #141).

  G2, G3 (phần apt và Docker) và G5 đã đạt ngày 03/12. G3 phần registry sẽ kiểm ở bước P0 của [[2026-12-04-wfm-uat-vtb-app]].
- [ ] VLAN 245 ra Internet trực tiếp, không cần proxy (bước 5 và 7: NTP tới `ntp.ubuntu.com`; HTTP/HTTPS tới archive, security, download.docker.com). net-warden cần xác nhận việc này có đúng chính sách mạng UAT của ngân hàng không (#58).
- [ ] Motd báo không lấy được `https://changelogs.ubuntu.com/meta-release-lts`, trong khi HTTPS tới download.docker.com vẫn được. Không ảnh hưởng gì; có thể là kết quả cũ được cache (suy luận, chưa kiểm).
- [ ] Tên dev WFM, để điền vào Notes của VM.
- [ ] Kiểu RAID của đĩa local .21. Chỉ cần nếu Đăng muốn chuyển sang .21 (iDRAC .121).
- [ ] Backup ngoài host cho WFM UAT (#120).
- [ ] Ai dùng WFM UAT, vào từ đâu (#121).
- [ ] WFM PROD (phương án HA, 7 VM, port group `PCCE3-WFM` VLAN 289 đã có sẵn): kế hoạch riêng, chưa thuộc CR này (#122).

## 8. Nháp email trả lời anh Phong (Đăng tự sửa và gửi)
Bản nháp nằm trong Gmail, reply-all trong thread "V/v triển khai WFM trên môi trường UAT VTB !" (To anh Phong, CC 8 người như email gốc). Tạo ngày 03/12. Ngày 04/12 sửa nội dung theo kết quả CR-WFM-VM. **Đăng đã gửi lúc 04/12 10:28**, sau khi tự rút gọn; bản gửi khác nháp dưới đây (xem bước 14). Nháp giữ lại để tham khảo những câu chưa hỏi.

> **Re: V/v triển khai WFM trên môi trường UAT VTB !**
>
> Dear anh Phong,
>
> Em đã dựng xong VM cho WFM UAT VTB tại Duy Tân, theo phương án Standalone trong tài liệu sizing:
> - VM UAT_WFM_172.31.245.120, hostname uat-wfm, IP 172.31.245.120 (dải UAT, VLAN 245).
> - 8 vCPU / 32 GB RAM, ổ OS 80 GB, ổ data 200 GB (mount tại /data), đặt trên disk local của host 10.179.110.26.
> - Ubuntu 24.04.5 LTS đã cập nhật bản vá; Docker 29.10.1 và Docker Compose v5.8.1.
> - Quản trị: SSH tới 172.31.245.120, user baseuser, hiện chỉ mở cho dải VPN quản trị 10.69.68.0/24.
> - Từ VM đã thông tới HDS UAT (172.31.245.53, cổng 1433) và Finesse UAT (172.31.245.56, cổng 8445 và 5223), trong cùng VLAN, không đi qua firewall.
>
> Để cài ứng dụng WFM, anh nhờ team dev gửi giúp em:
> 1. Gói cài: image WFM (registry hoặc file docker save kèm sha256), docker-compose.yml, file .env mẫu, cấu hình nginx, hướng dẫn cài, cách tạo tài khoản admin đầu tiên và health endpoint.
> 2. Finesse UAT hiện chỉ mở cổng 5223 (XMPP TLS), cổng 5222 đang đóng. WFM có kết nối được qua 5223 không?
> 3. Ở UAT có cần SSO, SMTP, Firebase không? Riêng Firebase cần mở Internet từ mạng UAT của ngân hàng, nên em đề xuất tắt.
> 4. Người dùng WFM UAT là ai (VTB hay nội bộ BaseBS), truy cập từ dải mạng nào, để bên em mở firewall.
> 5. Team dev có cần SSH vào VM không? Nếu cần, anh gửi giúp em public key SSH và IP nguồn của dev để bên em mở.
>
> Anh xác nhận giúp em: WFM UAT chỉ kết nối PCCE UAT, không kết nối PCCE3 PROD. Tài khoản đọc HDS và tài khoản Finesse cho WFM, bên em sẽ phối hợp team PCCE tạo.
>
> Thanks & Best Regards,
> Đăng
