---
type: change
status: draft   # chờ Đăng gõ "DUYỆT CR-SWAP-LOCAL"
risk: TB
window: "Bước 1 (đổi cấu hình): bất kỳ lúc nào, không ảnh hưởng VM đang chạy. Bước 2–4 (vMotion): ngoài giờ, theo khung bảo trì anh Phong chốt; đợt voice / CTI / Interact làm cuối"
systems: [A-App Cluster (host 10.179.110.21–.26), Cust_SVR.01, Cust_SAN.BK, Infra_SVR.01, SvrApp.01–06 local]
customer: "[[VietinBank]]"
updated: 2026-12-04
tags: [change, storage, fhn01, swap, vmotion]
---
# CR-SWAP-LOCAL: chuyển file swap (.vswp) của VM cụm A-App từ SAN ra disk local của host

Liên quan: [[FHN01]] · [[risk-register]] R-019 · [Kế hoạch tối ưu storage FHN01](https://claude.ai/artifact/WLNbuaoMhh8jx6nmTyVtk9) giai đoạn 1 · làm sau [[2026-12-04-xoa-thu-muc-A-CCX02-Cust_SAN.BK]]

## Mục tiêu và lý do
- Swap của VM đang nằm chung thư mục VM trên SAN (cluster để `vmDirectory`). Live 04/12: **Cust_SVR.01 576 GiB, Cust_SAN.BK 650 GiB, Infra_SVR.01 74 GiB**, tổng 1.300 GiB.
- Đưa swap về disk local của chính host đang chạy VM. Không đụng dữ liệu VM.
- Kết quả dự kiến (từ số live 04/12):

| Datastore | Hiện tại | Sau A-CCX02 | Sau CR này |
|---|---|---|---|
| Cust_SVR.01 (15.360 GiB) | 13.203 GiB (86,0%) | — | khoảng 12.627 GiB (**82,2%**) |
| Cust_SAN.BK (50.720 GiB) | 46.247 GiB (91,2%) | 45.101 GiB (88,9%) | khoảng 44.451 GiB (**87,6%**) |
| Infra_SVR.01 (3.072 GiB) | 1.520 GiB (49,5%) | — | khoảng 1.446 GiB (47,1%) |

## Hiện trạng đã kiểm (live 2026-12-04 ~16:00, data service vSphere Client, chỉ đọc)
- Cluster `A-App Cluster`: swap placement `vmDirectory`; 6 host chưa đặt `localSwapDatastore`. **Không VM nào đặt swap riêng** (cả cụm để `inherit`).
- Mỗi host thấy đúng 1 datastore local. Sức chứa:

| Host | Datastore local | Còn trống | Swap VM trên host đang nằm ở SAN | Còn lại nếu VM ở yên host | Ghi chú |
|---|---|---|---|---|---|
| .21 (R660xs) | SvrApp.01-Local01 | 433 GiB | 304 GiB | 129 GiB | RAID local **chưa xác minh** (iDRAC .121 treo từ 26/11). CPU đời mới hơn các host còn lại |
| .22 (R640) | SvrApp.02-Local01 | 739 GiB | 178 GiB | 561 GiB | |
| .23 (R640) | SvrApp.03-Local.01 | 471 GiB | 250 GiB | 221 GiB | |
| .24 (R650xs) | SvrApp.04-Local.01 | 392 GiB | 238 GiB | 154 GiB | |
| .25 (R650xs) | SvrApp.05-Local.01 | 2.389 GiB | 82 GiB (166 GiB đã ở local) | 2.307 GiB | RAID5 HDD |
| .26 (R640) | SvrApp.06-Local.01 | 390 GiB | 248 GiB (32 GiB đã ở local) | 142 GiB | Có VM WFM UAT |

- RAM host (tab Hosts của Infra_SVR.01, 04/12): .21 79% · .22 71% · .23 70% · .24 62% · .25 74% · .26 72%. HA off, DRS off.
- Host A-CCX .53 và PCCE3 .45 / .47 **không thuộc CR này** (không có swap trên SAN).

## Phạm vi ảnh hưởng
- Bước 1: không gián đoạn. VM đang chạy giữ swap cũ cho tới khi được vMotion hoặc khởi động lại.
- Bước 2–4: mỗi VM được vMotion 1 lần. Lúc chuyển xong, VM khựng dưới 1 giây. vMotion đi chung cổng quản trị vmk0 1 Gbps, nên làm lần lượt từng VM.
- Thông báo cho: anh Phong (khung bảo trì; báo VTB nếu hợp đồng yêu cầu khi tác động VM production).

## Điều kiện tiên quyết
- [ ] **G1.** CR-ACCX02-DEL đã xong (để số dung lượng ở trên đúng).
- [ ] **G2.** Reset iDRAC .121 (anh Tín) và xác minh RAID local của host .21. Chưa xác minh được thì **bỏ host .21 khỏi CR** (không trỏ swap của .21 ra local).
- [ ] **G3.** Kiểm lại ngay trước bước 1: cluster vẫn `vmDirectory`, mỗi host vẫn 1 datastore local, sức chứa như bảng trên, không VM nào đang swap hoặc balloon.
- [ ] **G4.** Anh Phong chốt khung bảo trì cho các đêm vMotion.
- [ ] **G5.** Trước mỗi đợt, lập danh sách VM của đợt: VM, host nguồn, host đích **cùng đời CPU** (R640: .22 / .23 / .26; R650xs: .24 / .25), RAM host đích sau khi chuyển **< 85%**, datastore local đích còn **≥ 30 GiB** sau khi chuyển. Đăng xem danh sách trước khi chạy đợt.

## Các bước thực hiện
Đăng tự `Connect-VIServer vcsa.ccxbasebs.com`.

| # | Lệnh (PowerCLI) | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 0 | Báo cáo trước (chỉ đọc): `Get-Cluster 'A-App Cluster' \| Select Name,VMSwapfilePolicy,HAEnabled,DrsEnabled,EVCMode` và `Get-VMHost -Location 'A-App Cluster' \| Select Name,VMSwapfileDatastore,ProcessorType` | `VMSwapfilePolicy = WithVM`; `VMSwapfileDatastore` trống. Lưu kết quả | — |
| 1a | Trỏ datastore swap cho từng host: `$map = @{'10.179.110.21'='SvrApp.01-Local01';'10.179.110.22'='SvrApp.02-Local01';'10.179.110.23'='SvrApp.03-Local.01';'10.179.110.24'='SvrApp.04-Local.01';'10.179.110.25'='SvrApp.05-Local.01';'10.179.110.26'='SvrApp.06-Local.01'}; foreach($h in $map.Keys){ Get-VMHost $h \| Set-VMHost -VMSwapfileDatastore (Get-Datastore $map[$h]) -Confirm:$false }` (bỏ dòng .21 nếu G2 chưa đạt) | `Get-VMHost ... \| Select Name,VMSwapfileDatastore` đúng bảng | Không cần: cấu hình host không có tác dụng khi cluster còn `WithVM` |
| 1b | `Get-Cluster 'A-App Cluster' \| Set-Cluster -VMSwapfilePolicy InHostDatastore -Confirm:$false` | `VMSwapfilePolicy = InHostDatastore`. VM đang chạy không có cảnh báo | `Set-Cluster -VMSwapfilePolicy WithVM -Confirm:$false` |
| 2 | Chạy thử 2 VM: `Move-VM -VM 'PROD_Cn247_Agent01_10.179.186.58' -Destination (Get-VMHost '<host đích G5>')`, rồi `PROD_Cn247_Agent02_10.179.186.59` | `(Get-VM '<tên>').ExtensionData.LayoutEx.File \| ? Type -eq 'swap'` chỉ ra `[SvrApp.0x-...]`; file `.vswp` cũ trên SAN không còn; VM vẫn chạy, ping được | vMotion lại sau khi trả `WithVM` (bước 1b rollback) → swap về thư mục VM |
| 3 | Các đợt, mỗi đêm tối đa khoảng 15 VM theo danh sách G5: `Move-VM -VM '<tên>' -Destination (Get-VMHost '<host đích>')`, từng VM một. Loại `*Voice*`, `*CTI*`, `*Interact*`, VM PCCE / CVP / Finesse khỏi các đợt đầu | Sau mỗi đợt: dung lượng trống của Cust_SVR.01 / Cust_SAN.BK / Infra_SVR.01 tăng tương ứng; SvrApp.0x còn ≥ 30 GiB; RAM host < 85%; không VM nào báo lỗi | Như bước 2 |
| 4 | Đợt cuối: VM voice / CTI / Interact, trong khung bảo trì | Như bước 3, thêm kiểm tra cuộc gọi / agent sau mỗi VM | Như bước 2 |
| 5 | VM trên host .21 không vMotion được sang host đời cũ: **để yên**, swap tự chuyển ở lần khởi động lại sau này (CR này không khởi động lại VM nào) | Ghi danh sách VM còn swap trên SAN | — |
| 6 | Cập nhật vault và đề xuất thêm alarm 85% cho SvrApp.0x (CR riêng) | [[FHN01]], [[risk-register]] R-019, mục Kết quả của CR này | — |

## Rủi ro
- **Disk local hỏng** thì VM đang swap trên đó có thể treo. Hiện không VM nào swap (balloon / swap = 0 ngày 26/11, kiểm lại ở G3). Host .21 chưa rõ RAID: xem G2.
- vMotion sang host khác đời CPU sẽ bị vCenter chặn từ bước kiểm tra tương thích, không làm hỏng VM.
- vMotion 1 Gbps dùng chung cổng quản trị: làm từng VM, không chạy song song.
- Script `Move-SwapToLocal.ps1` nhắc trong kế hoạch tối ưu **không có trong vault**. CR này dùng lệnh PowerCLI trực tiếp ở trên.

## Phê duyệt
- Người duyệt: Đăng, gõ "DUYỆT CR-SWAP-LOCAL". Một lần duyệt cho bước 0–6; danh sách VM từng đợt (G5) Đăng xem trước khi chạy.
- Thời điểm duyệt:

## Kết quả thực tế
