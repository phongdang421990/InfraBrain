---
type: change
status: approved   # rev 3 duyệt 11:08; bước 0–2 xong 11:22 (2 VM đã tạo, chưa bật); chờ Đăng cài Ubuntu (bước 3)
risk: Thấp (chỉ tạo VM mới, không đổi host/vSwitch/FortiGate)
window: "Giờ hành chính, sau G1–G3. Không gián đoạn dịch vụ nào"
systems: [WFM PROD (mới), ESXi 10.179.110.23, ESXi 10.179.110.24, Cust_SAN.BK, port group PCCE3-WFM (VLAN 289)]
customer: "[[VietinBank]]"
updated: 2026-12-11
tags: [change, wfm, vietinbank, prod, fhn01, ubuntu, docker, ha-ready]
---
# CR-WFM-PROD-VM: dựng `db-01` và `app-01` WFM PROD VTB (pha 1, mô hình B HA-ready)

Liên quan: [[WFM]] · [[VietinBank]] · [[FHN01]] · [[2026-12-11-wfm-prod-ha-vs-standalone-duytan]] · mẫu UAT [[2026-12-03-wfm-uat-vtb]] (CR-WFM-VM) · [[2026-12-04-chuyen-swap-ra-local-FHN01]] · [[open-questions]] #122, #166, #167

## 0. Tóm tắt
- **Đề bài:** anh Thanh (email 09/12 09:49) yêu cầu triển khai WFM PROD. Đăng chốt 11/12: mô hình **B HA-ready** (10:37); **đặt tạm 2 VM pha 1 lên `Cust_SAN.BK`**, song song Đăng chạy CR-SWAP-LOCAL để chuyển swap VM ra disk local của host (10:44).
- **Phạm vi CR này:** chỉ dựng 2 VM + Ubuntu 24.04 nền (IP, giờ, SSH key, đĩa data); Docker chỉ cài trên `app-01`. **Không** cài PostgreSQL/Patroni/etcd (CR-WFM-PROD-DB, db-keeper) và **không** cài WFM, không nối PCCE PROD (CR-WFM-PROD-APP).
- **Vì sao SAN tạm thời lại tốt cho pha 1:** pha 1 chỉ có 1 bản mỗi tầng và cụm A-App tắt HA. VM trên SAN thì khi host chết vẫn đăng ký lại và bật được trên host khác (thao tác tay, khoảng 10–20 phút) [KTC]; trên local thì phải chờ sửa host. Ngoại lệ "DB PROD trên local" (#166) lùi sang pha 2.

## 1. Kiểm tra tài nguyên (live 11/12 ~10:45, vSphere Client, `dangtp@ccxbasebs.com`, chỉ đọc)
| Mục | Giá trị | Sau CR (cấp phát tối đa) |
|---|---|---|
| Cust_SAN.BK (NL-SAS, `FDCHN_POOL.NLSAS`) | còn 5,75 / 49,53 TB (88,4%, alarm "usage on disk") | 2 VM cấp phát tối đa 480 GB đĩa thin + 48 GB `.vswp` (tới khi CR-SWAP-LOCAL áp dụng) → khoảng 89,5% nếu dùng hết; thực dùng ban đầu ước 20–40 GB [SL] |
| Host .23 (R640, 383 GB) — rev 2 | RAM 70% (còn khoảng 115 GB), CPU 31–34%, NTP đúng (live 11/12 10:54) | `db-01` 32 GB → khoảng 78% |
| Host .24 (R650xs, 383 GB) | RAM 62% (còn khoảng 146 GB), CPU 9% | `app-01` 16 GB → khoảng 66% |
| Port group `PCCE3-WFM` (VLAN 289) | có trên .22–.26, 0 VM | |
| ISO | `[Infra_SVR.01] ISO-/ubuntu-24.04.5-live-server-amd64.iso` đã kiểm SHA256 + chữ ký (03/12) | Dùng lại |

**Rủi ro lưu trữ chấp nhận:** pool `FDCHN_POOL.NLSAS` subscribed 95% (26/11); thin VMDK trên LUN thin nên đầy pool thì mọi LUN trên pool bị ảnh hưởng. Giữ đĩa thin và chỉ cấp đúng mức bên dưới.

## 2. Kiến trúc đích
| Mục | `db-01` | `app-01` |
|---|---|---|
| Tên VM | `PROD_WFM_DB01_172.31.189.61` | `PROD_WFM_App01_172.31.189.51` |
| Host / datastore | **10.179.110.23** (rev 2; rev 1 là .22, đổi vì .22 lệch giờ +8h) / **Cust_SAN.BK** | 10.179.110.24 / **Cust_SAN.BK** |
| Folder | `VTB PROD's VMs` | như `db-01` |
| Compatibility / Guest OS | ESXi 6.5 and later (VM version 13) / Ubuntu Linux (64-bit) | như `db-01` |
| vCPU / RAM | 8 (1 × 8) / 32 GB, shares **Normal**, không reservation | 8 (1 × 8) / 16 GB, shares Normal |
| Đĩa (PVSCSI) | SCSI0: OS **60 GB Thin**; SCSI1: data **300 GB Thin** → `/data` (PostgreSQL, WAL, backup tạm) | SCSI0: OS **60 GB Thin**; SCSI1: data **60 GB Thin** → `/data` (Docker data-root, khoá DataProtection, `config_trains`) |
| NIC | VMXNET3, `PCCE3-WFM` | như `db-01` |
| Hostname | `wfm-db-01` (FQDN dự kiến `wfm-db-01.pcce3basebs.com`) | `wfm-app-01` (`wfm-app-01.pcce3basebs.com`) |
| Mạng | `172.31.189.61/24`, GW `172.31.189.1`, DNS `172.31.253.51`, `172.31.253.52`, search `pcce3basebs.com`, NTP `172.31.253.53` | `172.31.189.51/24`, còn lại như `db-01` |
| Phần mềm nền | Ubuntu 24.04.5, open-vm-tools, timesyncd, nftables (chiều vào). **Không Docker** (HD: máy DB không cần Docker) | như `db-01` + Docker Engine/Compose (repo chính thức) |

- Đĩa nhỏ hơn HD (OS 100 GB): OS không chứa dữ liệu; đĩa thin nới online được. Data DB giữ 300 GB như design 09/12.
- Ghi vị trí VM vào [[FHN01]]: DRS tắt nên không ai tự dời, nhưng pha 2 phải đặt `db-02` khác host **và khác datastore** với `db-01` (#166).

## 3. Gate
| Gate | Điều kiện | Ai | Trạng thái |
|---|---|---|---|
| **G1. IP VLAN 289** | 172.31.189.0/24, GW .1 (rev 3). Kiểm ARP trên FortiGate FHN1: `get system arp \| grep 172.31.189.` phải **rỗng** (VLAN chưa có máy nào) | Đăng | **Đạt** 11:06 (ARP rỗng) |
| **G2. Đường mạng VLAN 289** | FortiGate FHN1 đã có interface VLAN 289 chưa; VLAN 289 ra được apt Ubuntu + download.docker.com (hoặc proxy); dải admin VPN 10.69.68.0/24 vào được 22. Thiếu → CR mạng riêng (net-warden), **không** làm trong CR này | Đăng / net-warden | Mở |
| **G3. DNS / NTP / domain PROD** | `pcce3basebs.com`, DNS 172.31.253.51 / .52, NTP 172.31.253.53 (rev 3) | Đăng | Đạt 11:03 (NTP kiểm ở bước 5) |
| **G4. Folder vCenter** | Folder đặt VM PROD VTB (đọc ở bước 0) | Claude, chỉ đọc | **Đạt** 11/12: `VTB PROD's VMs` |
| **G5. Tài khoản** | vCenter: `dangtp@ccxbasebs.com` có quyền New VM / Snapshot; SSH bằng mật khẩu (rev 3, Đăng chốt 11:03); mật khẩu `baseuser` Đăng tự gõ, khác nhau cho 2 VM, không vào vault | Đăng | Đạt (rev 3) |

Không chặn CR này nhưng chặn go-live (CR-WFM-PROD-APP): anh Thanh/anh Phong chấp nhận rủi ro pha 1 bằng văn bản; tài khoản HDS/Finesse PROD; rule FG tới HDS/Finesse PROD.

## 4. Các bước
Claude thao tác vCenter qua Chrome trong phiên Đăng đã đăng nhập. Console/SSH: Đăng tự đăng nhập, `sudo -i`; Claude dán lệnh. Các khối dùng lại từ CR-WFM-VM UAT ([[2026-12-03-wfm-uat-vtb]] §4), **thay giá trị** như ghi chú.

| # | Việc | Verify | Rollback |
|---|---|---|---|
| 0 (10') | Chỉ đọc: RAM .23/.24, Cust_SAN.BK còn trống, port group trên .23/.24, NTP host, folder (G4), vCenter Search các IP | .23 còn ≥ 50 GB RAM, .24 ≥ 40 GB; NTP .23/.24 Running và đúng giờ; Cust_SAN.BK còn ≥ 5 TB; Search IP rỗng; G1 ARP rỗng | — |
| 1 (15') | New VM `db-01` theo §2 (như bước 2 UAT: PVSCSI × 2, NIC **bỏ tick Connect At Power On**, CD = ISO 24.04.5, BIOS, bỏ đồng bộ giờ guest với host, `disk.EnableUUID=TRUE`, Notes "WFM PROD VTB db-01, CR-WFM-PROD-VM 2026-12-11") | Task Completed; Summary đúng host .23, Cust_SAN.BK, 8/32, đĩa 60 + 300 Thin | Delete from Disk **đúng tên VM** |
| 2 (15') | New VM `app-01` tương tự (host .24, 8/16, đĩa 60 + 60 Thin) | Như bước 1 | Như bước 1 |
| 3 (25' × 2) | Cài Ubuntu theo **khối INST** (server name `wfm-db-01` / `wfm-app-01`, username **`baseuser`**, chỉ chọn đĩa 60 GB, LVM nới tối đa, không snap) | Như bước 3 UAT; đĩa data còn trống; `debconf-show grub-pc` trỏ `/dev/disk/by-id` (không thì **khối G**, kích thước guard đổi thành `64424509440` = 60 GiB) | Power off, Delete from Disk |
| 4 (20' × 2) | NIC còn ngắt: **khối N** (thay IP/GW/DNS/search theo §2), **khối A-PW** (rev 3); kiểm xong mới tick Connected | `grep` cuối khối N đúng IP; `sshd -T` đúng; sau khi cắm: ping GW/DNS, `getent hosts` tên PROD; ARP trên FG khớp MAC | Như bước 4 UAT |
| 5 (10' × 2) | **Khối T** với NTP `<NTP_PROD>` | `System clock synchronized: yes`, offset < 1 s | Như UAT |
| 6 (10') | SSH mới từ máy trạm vào cả 2 VM | Fingerprint khớp; key vào được, mật khẩu bị từ chối | Như UAT |
| 7 (5') | **Khối I** sửa: bỏ dòng HDS/Finesse UAT (đích PROD kiểm ở CR-WFM-PROD-APP); thêm từ `app-01`: `timeout 3 bash -c '</dev/tcp/<IP_DB01>/22' && echo DB_REACH_OK` | 3 mã HTTP; `DB_REACH_OK` | — |
| 8 (20' × 2) | Vá OS (như bước 8 UAT, chỉ khi apt ra Internet) | Như UAT | Dựng lại VM |
| 9 (10' × 2) | **Khối D** format `/data` (guard theo kích thước đĩa data: `db-01` 300 GiB = `322122547200`, `app-01` 60 GiB = `64424509440`) | `findmnt /data` ext4, nhãn `wfmdata`, fstab theo UUID | Như UAT |
| 10 (20') | **Chỉ `app-01`:** khối K-CFG rồi K-ON/K-OFF (Docker data-root `/data/docker`, dải bridge 172.19.0.0/24 như UAT; kiểm lại 172.19. không trùng route PROD ở G2) | Như bước 10 UAT | Như UAT |
| 11 (15' × 2) | **Khối F** nftables chiều vào + dead-man: `app-01` mở 22 (admin VPN), 80/443 (người dùng, dải chốt ở CR-APP); `db-01` mở 22 (admin VPN) và 5432 **chỉ từ `<IP_APP01>`**; chừa sẵn 5432/8008/2379/2380 cho IP pha 2 (comment, chưa bật) | SSH mới vào được thì dừng dead-man; `nft list table inet wfm_host` khớp | Như UAT |
| 12 (10') | Reboot thử cả 2 | IP, `/data`, dịch vụ nền lên đủ; `systemctl --failed` rỗng | Sửa theo bước lỗi |
| 13 (5') | Snapshot `S0-OS-baseline-<ngày>` cả 2 VM (không memory, không quiesce) | Có S0 | Xoá S0 |
| 14 (10') | Ghi kết quả vào CR, [[FHN01]] (vị trí VM), [[WFM]] (Instance PROD) | — | — |

**Thời lượng:** khoảng 4–5 giờ cho 2 VM (cài song song được từ bước 3).

**Snapshot S0 trên SAN gần đầy:** xoá sau khi CR-WFM-PROD-DB xong, tối đa 7 ngày.

### Khối A-PW (rev 3, thay khối A của UAT; chạy trên console ở bước 4, trước khi cắm mạng)
```bash
cat > /etc/ssh/sshd_config.d/10-basebs.conf <<'EOF2'
PermitRootLogin no
PasswordAuthentication yes
KbdInteractiveAuthentication no
PermitEmptyPasswords no
AllowUsers baseuser
MaxAuthTries 3
LoginGraceTime 30
X11Forwarding no
EOF2
install -d -m 0755 /run/sshd
sshd -t && systemctl reload-or-restart ssh
sshd -T | grep -Ei '^(permitrootlogin|passwordauthentication|allowusers|maxauthtries) '
ssh-keygen -lf /etc/ssh/ssh_host_ed25519_key.pub     # ghi lại, so ở lần SSH đầu (bước 6)
```
- Bù cho việc mở đăng nhập mật khẩu trên VLAN ngân hàng: chỉ user `baseuser`, cấm root, tối đa 3 lần thử, và **nftables (bước 11) chỉ mở 22 cho dải admin VPN 10.69.68.0/24**.
- Mật khẩu `baseuser`: Đăng tự gõ ở installer, **khác nhau cho 2 VM**, lưu password manager; không ghi vào vault.
- **Bước 6 verify (rev 3):** SSH bằng mật khẩu vào được, `sudo -i` OK; `ssh root@<IP>` bị từ chối; fingerprint khớp số ghi ở bước 4.

## 5. Sau CR này
1. **CR-WFM-PROD-DB** (db-keeper, skill `postgres-ops`): PostgreSQL 16 + Patroni + etcd **1 thành viên** trên `db-01`; 4 database `W01`, `W02`, `W03`, `WFM_Hangfire`, role `wfm_app`; `pg_dump` hằng ngày ra NAS Unity.
2. **CR-WFM-PROD-APP** (app-ops, `app-release`): WFM theo tag dev; Redis 1 node; khoá DataProtection ra `/data`; chứng chỉ PROD; nối HDS/Finesse PROD.
3. **Pha 2:** `db-02` khác host và khác datastore với `db-01` (#166), `app-02`, `witness-01`, VIP.
4. **CR-SWAP-LOCAL** (Đăng chạy song song): sau khi áp dụng, `.vswp` của 2 VM chuyển ra local ở lần power cycle/vMotion kế tiếp; không cần sửa CR này.

## Rev
- **rev 3 (11/12 11:03; Đăng duyệt 11:08 "DUYỆT CR-WFM-PROD-VM rev 3", chốt giữ VLAN 289, không dùng chung VLAN uCRMv5):**
  - G1: FortiGate FHN1 `show system interface` (Đăng chạy 11:03): interface `PCCE3-WFM`, VLAN 289 trên `InternalSW`, **172.31.189.1/24**, allowaccess ping snmp. vCenter Search "172.31.189" rỗng (10:53).
  - **Kế hoạch IP VLAN 289:** `.51` app-01 · `.52` app-02 (pha 2) · `.50` VIP web (pha 2) · `.61` db-01 · `.62` db-02 (pha 2) · `.60` VIP DB (pha 2) · `.70` witness-01 (pha 2). FQDN dịch vụ đề xuất `wfm.pcce3basebs.com` (pha 1 trỏ .51, pha 2 trỏ VIP .50). Bản ghi DNS trên AD PCCE3 là change trên AD khách hàng, làm ở CR-WFM-PROD-APP.
  - G3: `nslookup 172.31.253.51 172.31.253.51` (Đăng chạy 11:03) → `pcce3-ad01.pcce3basebs.com` → **domain PROD `pcce3basebs.com`**. DNS .51 (+ .52 `PCCE3-AD02` theo tên VM), NTP .53 (`PCCE3-NTP01` theo tên VM; kiểm ở bước 5).
  - G5: **Đăng chốt không dùng SSH key, đăng nhập bằng mật khẩu** (11:03). Khối A đổi thành A-PW bên dưới; bước 6 verify đổi tương ứng.
  - **User quản trị là `baseuser`** (Đăng chốt 11:06), không dùng `baseadmin` như UAT. Khối INST: username `baseuser`.
  - **G1 ARP đạt 11:06:** FortiGate FHN1 `get system arp | grep 172.31.189.` rỗng (ảnh Đăng gửi).
- rev 1 (11/12 10:51): duyệt; dừng ở bước 0 vì .22 lệch giờ.
- **rev 2 (11/12 10:57): `db-01` chuyển sang host .23.** Đăng gõ "DUYỆT CR-WFM-PROD-VM rev 2". Folder: `VTB PROD's VMs`.

## Kết quả thực tế
| # | Thời gian | Kết quả |
|---|---|---|
| Duyệt | 11/12 10:51 | Đăng gõ "DUYỆT CR-WFM-PROD-VM", kèm "bạn vào kiểm tra đi" |
| 0 | 11/12 10:52–10:55 | Chỉ đọc, vSphere Client qua Chrome, phiên `dangtp@ccxbasebs.com`.<br>• vCenter Search "172.31.89." và "172.31.189": **không có kết quả**; "WFM": chỉ port group `PCCE3-WFM` và `UAT_WFM_172.31.245.120` → chưa có VM WFM PROD.<br>• RAM: .22 71%, .24 62% (đạt ngưỡng). Port group `PCCE3-WFM` có trên .22 và .24. Cust_SAN.BK còn 5,75 TB (10:45).<br>• **Time Configuration:** .23 / .24 / .25 / .26 đúng giờ (10:54, NTP Running, `10.179.120.20`). **.22 SAI:** Date & Time `12/11/2026 6:51:46 PM` lúc máy trạm là 10:52 (**lệch khoảng +8 giờ**), NTP Client Enabled nhưng **NTP Service Stopped**, NTP server ghi **`10.189.120.20`** (có vẻ gõ nhầm từ `10.179.120.20`).<br>• **Verify bước 0 KHÔNG ĐẠT cho `db-01` trên .22** (quy tắc: giờ host lệch thì dừng; VMware Tools vẫn đặt giờ guest theo host khi bật máy, snapshot, vMotion; DB/Patroni/etcd/TLS nhảy giờ 8 tiếng là rủi ro). Dừng, không chạy bước 1.<br>• Folder (G4): không có folder WFM. Folder theo sản phẩm: `VTB uCRMv5`, `VTB uCRM v4`, `VTB CTI`…, và `VTB PROD's VMs`. Đề xuất đặt vào **`VTB PROD's VMs`** (không tạo folder mới, để không thêm change).<br>• Thấy trong inventory (gợi ý cho G3, chưa xác minh dịch vụ): `PCCE3-AD01_172.31.253.51`, `PCCE3-AD02_172.31.253.52`, `PCCE3-NTP01-172.31.253.53` |
| 0 (rev 3) | 11/12 11:10 | Hosts: .23 RAM 70%, .24 62% (đạt). Cust_SAN.BK 5,75 TB trống (10:45; wizard 11:16 vẫn 5,75 TB). NTP .23/.24 đúng (10:54). ARP 172.31.189.x rỗng (Đăng 11:06) |
| 1 | 11/12 11:16:32–11:16:35 | **Tạo `PROD_WFM_DB01_172.31.189.61`** (vm-1096), task "Create virtual machine" Completed, initiator `CCXBASEBS\dangtp`. Folder `VTB PROD's VMs`, host .23, Cust_SAN.BK, Ubuntu Linux (64-bit), VM version 13, 8 vCPU (1 socket × 8 core), 32 GB, Hard disk 1 60 GB **Thin** SCSI(0:0), Hard disk 2 300 GB **Thin** SCSI(1:0), 2 controller **VMware Paravirtual**, NIC VMXNET3 `PCCE3-WFM` **disconnected / không Connect At Power On**, CD = `[Infra_SVR.01] ISO-/ubuntu-24.04.5-live-server-amd64.iso` (Connect At Power On), BIOS, **không** đồng bộ giờ guest với host, `disk.EnableUUID=TRUE`. Storage usage 2,31 KB. Notes ghi lúc 11:17 |
| 2 | 11/12 11:22:10–11:22:12 | **Tạo `PROD_WFM_App01_172.31.189.51`** (vm-1097), Completed, `CCXBASEBS\dangtp`. Host .24, Cust_SAN.BK, 8 vCPU (1 × 8), 16 GB, 60 GB + 60 GB Thin trên 2 PVSCSI, NIC `PCCE3-WFM` không Connect At Power On, CD ISO 24.04.5 Connect At Power On. Kiểm lại trong Edit Settings (Cancel, không đổi gì): time sync = false, `disk.EnableUUID` có trong Configuration Parameters. Storage usage 2,32 KB. Notes 11:22:46 |

## Việc còn mở
- **Đề xuất sửa CR (cần Đăng duyệt lại):** đổi host `db-01` từ .22 sang **.23** (RAM 70%, còn khoảng 115 GB; NTP đúng; VM trên SAN nên không đổi datastore). Pha 2 `db-02` đặt .22 sau khi sửa NTP .22, hoặc host khác.
- NTP host .22 (lệch +8 giờ, server gõ nhầm `10.189.120.20`, dịch vụ dừng): CR riêng; ảnh hưởng cả `VTB_uCRMv5_DB01_172.31.90.101` đang chạy trên .22. Sửa giờ host lùi 8 tiếng cần kế hoạch cho các VM đang đồng bộ giờ theo host.
- G1: subnet VLAN 289 chưa rõ: FHN01 ghi VLAN 289 WFM có trên FortiGate FHN1 (24/11), nhưng quy ước octet không nhất quán (282 → 172.31.182, 290 → 172.31.90), nên có thể là 172.31.189.0/24 hoặc 172.31.89.0/24. Cần `show system interface` trên FG.
- G2, G3 (domain PROD), G5.
