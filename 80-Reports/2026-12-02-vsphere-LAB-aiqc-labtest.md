---
type: report
status: final
updated: 2026-12-02
tags: [report, health-check, vsphere, lab, fsg02, aiqc, labtest]
---
# Rà vCenter LAB 172.23.90.10 và mức sẵn sàng cấp OS cho AIQC labtest: 2026-12-02

- **Đề bài:** anh Phong email 02/12 08:26 (thread "Triển khai AIQC trên môi trường labtest !"): "em xem anh phần cấp hạ tầng (OS) cho labtest này nhé, anh sẽ vào triển khai AIQC". Đăng giao Claude "ktra môi trường labtest".
- **Nguồn:** vSphere Client UI **live**, đăng nhập 09:47 ngày 02/12 (UTC+7) qua Claude in Chrome. Đăng tự đăng nhập SSO (tài khoản `tinn@LABBASEBS.COM`), Claude không nhập mật khẩu. Máy trạm đi SSL-VPN FG VDC (10.69.68.8).
- **Chỉ đọc:** chỉ bấm cây inventory, tab, sắp xếp và lọc lưới, xem Monitor > Events. **Không** bấm Acknowledge, Reset, Edit, Power, Console. Lúc đăng nhập, vSphere Client tự chạy "Deploy plug-in" (vcIntegrity, ImageBuilder) và "Download plug-in" VDP 6.1 (lỗi `NoRouteToHostException`). Đây là tác vụ phía client, không đổi cấu hình.
- **Kiểm thêm từ máy trạm (chỉ đọc):** DNS (PTR cả dải trên AD LAB 172.23.90.12), TCP 443 tới vCenter và 5 ESXi, ping 8 IP ứng viên + 4 máy đối chứng. Dữ liệu thô (không commit): `90-Raw/lab-vcenter-vms-public90-2026-12-02.csv`, `90-Raw/lab-172.23.90-ptr-2026-12-02.csv`.
- **Đường vào:** `vcsa.labbasebs.com` có PTR nhưng **không có bản ghi A** trên AD LAB, còn DNS của VPN (10.169.120.20) không biết zone `labbasebs.com`. Vì vậy Đăng phải thêm tạm dòng hosts trên máy trạm mới đăng nhập SSO được ([[open-questions]] #72).
- Liên quan: [[FSG02]] · [[AIQC]] · [[2026-12-01-danh-gia-aiqc-1.0.1-labtest]] · [[2026-12-01-aiqc-1.0.1-vtb-uat]] · [[2026-11-25-vsphere-health-FSG-FHN]] · [[risk-register]] R-037 · [[open-questions]] #33, #50, #72–#77

## 1. Tóm tắt
1. **LAB đủ chỗ cho 2 VM AIQC** (App 4 vCPU / 8 GB, DB 2 vCPU / 4 GB, khoảng 280 GB thin). Đề xuất: host **.252** + **Datastore-252** (còn 96 GB RAM, 1,38 TB), clone từ template **`debian12.8`** có sẵn trên chính host này, IP **.107 (App) / .108 (DB)**.
2. **Điểm chặn an toàn, đã xác minh:** 172.23.90.98 là VM **`LAB_ViCall`** (Debian 10, Notes "kietct"), **đang chạy**, cùng L2 với VM mới. File cấu hình mẫu của AIQC trỏ DB + Redis vào máy này, và `deploy.sh` tự start service. Vì vậy VM App phải có nftables chặn .98 **trước** khi chạy `deploy.sh`.
3. **Nền LAB yếu, chỉ hợp cho lab:** vCenter 6.7 và ESXi 6.5/6.7 đã hết hỗ trợ; 5 host standalone (không cluster, không HA); chỉ có datastore local, trong đó 1 datastore **không RAID**; 2 datastore ≥ 95%; RAM tổng đã dùng 76% (host .249: 87%).

| Mức | Phát hiện |
|---|---|
| 🔴 | .98 `LAB_ViCall` đang chạy, cùng dải với VM AIQC mới (rủi ro B1 của bản đánh giá); Datastore-244.02 96% và 248-02 95% (Alert); Datastore-241-NonRaid 1,09 TB không RAID |
| 🟠 | vSphere 6.5/6.7 EOL; host standalone, không HA, không shared storage; .249 RAM 87% và alarm system board; .252 uptime 1.665 ngày; DNS thiếu bản ghi A của vCenter |
| 🟡 | 4 PTR lệch với VM; 15 PTR không có VM tương ứng; plug-in VDP 6.1 đã chết vẫn còn đăng ký; VM `LAB_ProxySvr` .25 đang tắt; 3 VM `LAB_AI_*` chưa rõ mục đích |
| 🟢 | 5/5 host Connected; CPU còn dư nhiều (dùng 24%); dải 172.23.90.0/24 còn khoảng 120 IP chưa thấy dấu vết; có template Debian 12.8 đúng bản Guide AIQC yêu cầu |

## 2. vCenter và host
- vCenter **6.7.0 build 20504362**, SSO domain `LABBASEBS.LOCAL`, datacenter `BASELAB`, không cấu hình vCenter HA. 5 host, 225 VM.
- CPU dùng 77,17 / 320,1 GHz (24%); RAM 1,18 / 1,56 TB (76%); storage 13,04 / 18,22 TB (72%).
- 10 issue. Đã đọc: Datastore-244.02 usage on disk; .249 Host hardware system board status; Content Library Service Health; vCenter Stats Monitor Service Health; .241 Host storage status.

| Host | Model / CPU | ESXi | VM | CPU dùng | RAM dùng / tổng (còn) | Storage còn / tổng | Uptime | Ghi chú |
|---|---|---|---|---|---|---|---|---|
| 172.17.203.241 | Dell R630, E5-2630 v3, 32 LP | 6.7.0 b14320388 | 25 | 5,7 / 38,4 GHz (15%) | 151 / 192 GB (40 GB) | 0,77 / 2,45 TB | 615 ngày | Alarm Host storage status |
| 172.17.203.244 | Cisco UCSC-C240-M4SX, E5-2660 v3, 20 LP | 6.7.0 b15160138 | 39 | 14,9 / 51,9 GHz (29%) | 192 / 256 GB (64 GB) | 1,52 / 4,34 TB | 418 ngày | Chứa .98 `LAB_ViCall` |
| 172.17.203.248 | Cisco UCSC-C240-M4S, E5-2695 v4, 72 LP | 6.5.0 b13932383 | 39 | 7,3 / 75,4 GHz (10%) | 249 / 384 GB (134 GB) | 0,31 / 1,63 TB | 418 ngày | Còn nhiều RAM nhất, nhưng datastore nhỏ và 248-02 gần đầy |
| 172.17.203.249 | Cisco UCSC-C240-M4S, E5-2695 v4, 36 LP | 6.5.0 b20502893 | 68 | 18,8 / 75,4 GHz (25%) | 333 / 384 GB (51 GB) | 1,22 / 5,45 TB | 615 ngày | RAM 87%; alarm system board; HA state "Uninitialized" |
| 172.17.203.252 | Dell R640, Gold 5220, 72 LP | 6.5.0 b19092475 | 54 | 30,5 / 79,0 GHz (39%) | 286 / 383 GB (96 GB) | 1,38 / 4,36 TB | **1.665 ngày** | Chứa template `debian12.8` |

- Cột Cluster trống ở cả 5 host: không có cluster, không HA/DRS. Mọi datastore đều local theo host, nên host chết thì VM trên host đó dừng và không chuyển đi được.
- vSphere 6.5 và 6.7 hết general support từ 15/10/2022 [KTC].

## 3. Datastore (12, đều VMFS local)
| Datastore | Loại | Dung lượng | Còn trống | Đã dùng | Trạng thái |
|---|---|---|---|---|---|
| Datastore-241-NonRaid | VMFS 6 | 1,09 TB | 427,67 GB | ~62% | Normal; **tên ghi không RAID** |
| Datastore-241.01 | VMFS 6 | 271,25 GB | 143,21 GB | 47% | Normal |
| Datastore-241.02 | VMFS 6 | 1,09 TB | 200,55 GB | 82% | Warning |
| Datastore-244.01 | VMFS 5 | 1,08 TB | 570,45 GB | 48% | Normal |
| Datastore-244.02 | VMFS 5 | 1,09 TB | 41,47 GB | **96%** | **Alert** (chứa .98 `LAB_ViCall`) |
| Datastore-244.03 | VMFS 5 | 1,09 TB | 366,8 GB | 67% | Normal |
| Datastore-244.04 | VMFS 5 | 1,09 TB | 580,32 GB | 48% | Normal |
| Datastore-248-01 | VMFS 6 | 278,25 GB | 125,13 GB | 55% | Normal |
| Datastore-248-02 | VMFS 6 | 1,09 TB | 50,84 GB | **95%** | **Alert** (chứa `LAB_AI_App` .104) |
| Datastore-248-OS | VMFS 5 | 271 GB | 130,83 GB | 52% | Normal |
| Datastore-249 | VMFS 5 | 5,45 TB | 1,22 TB | 78% | Warning |
| Datastore-252 | VMFS 5 | 4,36 TB | 1,38 TB | 68% | Normal |

## 4. Network và IP
- 6 port group, đều trên standard switch: `Public_172.23.90.0` (131 đối tượng = 123 VM + 8 template, trên cả 5 host), `VLAN-203` (84 VM), `Public_172.23.91.0` (14), `NAT-184` (4), `External-184` (3), `Mirror` (1).
- 123 VM trên `Public_172.23.90.0` (108 bật, 15 tắt). 116 VM có IP trong tên theo mẫu `<Môi trường>_<Vai trò>_<IP>`. Tên có thể đã cũ: mới xác minh IP thật (qua VMware Tools) cho .98 và .104.
- DNS AD LAB:
  - 35/254 IP có PTR. 96 VM không có PTR, trong đó có .98, .172, .197.
  - 15 PTR không có VM tương ứng trên port group: .6, .15, .22, .42, .54, .78, .84, .89, .92, .117, .118, .121, .143, .166, .167.
  - 4 PTR lệch với VM: .77 (`dcdr-listener` ↔ `LAB_SIP_Rec`), .87 (`cluster1` ↔ `LAB_uCRM_Portainer`), .91 (`mds01.mailbasebs.com` ↔ `LAB_UnifyVer2`), .229 (`labexpe01.basebs.com.vn` ↔ `LAB_Test_LinuxApp01`).
- .145 (RADIUS phụ của FG VDC, [[open-questions]] #68): không có VM nào trên port group này và không có PTR.
- Tổng hợp: 133 IP đã dùng hoặc có bản ghi (tên VM + PTR + .145, .254). Còn khoảng 120 IP chưa thấy dấu vết; các dải lớn: .27–.41, .43–.50, .107–.113, .125–.130, .146–.157, .239–.253.
- Ping từ máy trạm qua VPN: 4 máy đối chứng (.12, .197, .104, .98) đều trả lời; 8 ứng viên .100–.103 và .107–.110 **không trả lời**. Không trả lời ping chưa chắc là trống (có thể chặn ICMP, VM đang tắt, hoặc nằm trong DHCP scope), nên cần người giữ IP plan LAB xác nhận.

## 5. Template
| Template | Guest OS khai báo | HW | RAM | Ghi chú |
|---|---|---|---|---|
| **debian12.8** | Other Linux (64-bit) | v13 | 4 GB | Folder `BASE-Infra`, host .252; 4 vCPU; đĩa 60 GB thin (mới dùng 3,79 GB); NIC `VLAN-203` (disconnected); Tools 12352 (guest managed); Notes trống nên **chưa rõ ai dựng**. Console 02/12: guest là Debian 12.11, hostname `record-fsw`, IP tĩnh 172.17.203.173 (dải UAT), xem [[open-questions]] #74 |
| Centos7-templatev2, ol8-template-30, Oracle-8.10v2.1, rhel9.5, temp-244 | CentOS 7 / Oracle Linux / RHEL | v13–v15 | 2–8 GB | Không khớp Guide AIQC (Debian 12.8) |
| win-2019-template, win11-template, Win2k16-templatev2 | Windows | v13 | 6–8 GB | — |

Ngoài ra có 6 VM tắt được dùng như template: `window2019-update`, `rhel9-template`, `oracle9.4-temp`, `oracle8.10-v2`, `Oracle-9.5`, `ol8-template-60`.

## 6. Máy liên quan AIQC
- **`LAB_ViCall_172.23.90.98`:**
  - đang bật; Debian GNU/Linux 10 (64-bit), bản đã hết LTS từ 06/2024 [KTC];
  - DNS name `vicall`; 5 IP (172.23.90.98 cùng các bridge Docker 172.18.0.1, 172.20.0.1…);
  - host .244, **Datastore-244.02 (96%)**; folder `BASE-Implementing`; Notes "kietct".
  - Kết luận: đây là máy dev của team anh Kiệt, trùng địa chỉ DB + Redis trong `appsettings.json.example` (Guide dòng 491, 495). Trả lời [[open-questions]] #50.
- **`LAB_AI_App_172.23.90.104`, `LAB_AI_DB_172.23.90.105`, `LAB_AI_App01_172.23.90.106`** (folder `BASE-Dev`):
  - `LAB_AI_App`: DNS name `ai-app`; 4 vCPU / 6 GB; khai báo Oracle Linux 7; đĩa 60 GB thin trên Datastore-248-02 (95%); NIC E1000; host .248. Máy gần như không hoạt động (CPU 20 MHz, RAM active 1%); Notes trống; Events trống nên không biết ai tạo.
  - Cấu hình App trùng đúng sizing lab anh Kiệt gửi (4 vCPU / 6 GB), nhưng chưa biết có phải đã được cấp sẵn cho AIQC không ([[open-questions]] #73).
  - Dù có đúng là cho AIQC thì cũng không nên dùng lại nguyên trạng [SL]: OS khai báo là OL7 trong khi Guide yêu cầu Debian 12.8, và datastore gần đầy.

## 7. Đề xuất cấp OS cho AIQC labtest (chưa thực hiện, cần CR)
Đăng xác nhận đích LAB-Test ngày 02/12 ([[open-questions]] #77). CR cấp OS: [[2026-12-02-aiqc-1.0.1-lab-vm]].

| VM | Host / datastore | vCPU | RAM | Đĩa (thin) | IP | Ghi chú |
|---|---|---|---|---|---|---|
| `LAB_AIQC_App01_172.23.90.107` | .252 / Datastore-252 | 4 | 8 GB | 60 GB OS (theo template) + 100 GB `/var/lib/aiqc/qc-storage` | .107 | App phải build .NET, Node và Playwright tại chỗ, nên để 8 GB thay vì 6 GB như trong email |
| `LAB_AIQC_DB01_172.23.90.108` | .252 / Datastore-252 | 2 | 4 GB | 60 GB OS + 60 GB `/var/lib/postgresql` | .108 | PostgreSQL 17 |

- Tổng 6 vCPU / 12 GB / 280 GB thin. Sau khi thêm, RAM host .252 lên khoảng 78%; Datastore-252 lên khoảng 75% nếu dùng hết phần thin.
- **Vì sao chọn .252:** còn 96 GB RAM; datastore ở trạng thái Normal, còn 1,38 TB; template nằm ngay trên host nên clone local, không phải chép qua mạng.
- **Phương án 2:** host .244 + Datastore-244.04 (còn 580 GB; host còn 64 GB RAM).
- **Nên tránh:** Datastore-244.02 và 248-02 (≥ 95%), 241-NonRaid (không RAID), 241.02 và 249 (Warning), host .249 (RAM 87%).
- **Gói bàn giao OS cho anh Phong** (đề xuất; anh Phong tự cài AIQC):
  1. Debian 12 đã cập nhật point release (giữ `bookworm`), IP tĩnh, DNS trỏ AD LAB .12, chrony, đĩa data đã mount.
  2. User riêng cho anh Phong (SSH key, sudo). Không gửi mật khẩu qua email.
  3. **nftables trên App: chặn egress tới 172.23.90.98 (5432, 6379) trước khi chạy `deploy.sh`.** DB chỉ nhận 5432 từ App/32. Chặn 5050 và 6379 từ ngoài vào App.
  4. Snapshot S0 trước khi bàn giao.
  5. Nhắc anh Phong: tạo Root qua SSH tunnel trước khi mở web; sinh JWT:Secret và Encryption:Key mới (xem [[2026-12-01-danh-gia-aiqc-1.0.1-labtest]] B1, B6).
- **Cần chốt trước khi viết CR:**
  - đích là LAB hay UAT (#77);
  - 3 VM `LAB_AI_*` là gì (#73);
  - template `debian12.8` có sạch không (#74);
  - người giữ IP plan LAB xác nhận .107/.108 (#75);
  - egress Internet từ LAB cho apt / .NET / npm / NuGet / Playwright và Gemini (#76);
  - phạm vi "OS": PostgreSQL, Redis, .NET do Đăng cài hay anh Phong cài theo Guide.

## 8. Việc còn mở
- [[open-questions]] #72–#77.
- Gỡ dòng hosts `172.23.90.10 vcsa.labbasebs.com` trên máy Đăng khi không cần nữa.
- Nên có tài khoản vCenter LAB riêng cho Đăng (read-only để rà, thêm quyền tạo VM khi làm CR) thay vì dùng tài khoản `tinn`, để log ghi đúng người làm.
- Chưa đọc: 5/10 issue còn lại ở Monitor; Tasks và Events cấp vCenter; hardware health; NTP của host LAB; license.
