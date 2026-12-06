---
type: report
status: draft
updated: 2026-12-03
tags: [report, capacity, resource, fhn01, fhn02, management, basebs]
---
# Đánh giá tài nguyên 2 site Hà Nội: Duy Tân (FHN01) và PVB (FHN02), 2026-12-03

- **Yêu cầu:** anh Thanh hỏi qua anh Phong (Teams 03/12, khoảng 13:18–13:27): resource HN Duy Tân và PVBach có bao nhiêu, đang dùng bao nhiêu, còn lại bao nhiêu. Đăng giao soạn report gửi giám đốc.
- **Nguồn:** vSphere Client live, chỉ đọc, ngày 03/12 khoảng 13:50–14:15 (UTC+7), qua Claude in Chrome:
  - Duy Tân: phiên có sẵn `tinn@ccxbasebs.com`.
  - PVB: phiên `tinn@hn02basebs.com`. Đăng tự bấm qua cảnh báo chứng chỉ.
  - Chỉ đọc summary, tab Hosts, tab Datastores, ô tìm kiếm và summary của 4 VM mới. Không sửa gì.
  - Pool Unity lấy từ Unisphere 24–26/11 ([[FHN01]], [[FHN02]]). Bảng cấu hình VM mới lấy từ ảnh Đăng gửi 03/12.
  - Các phép tính được kiểm lại bằng script: tổng datastore khớp vCenter, sai khác ≤ 0,01 TB.
- **Bản gửi giám đốc:** Claude Doc [Tài nguyên hạ tầng 2 site Hà Nội: Duy Tân và PVB](https://claude.ai/artifact/1FY7gsHj79MHB3qJwbKWtm). Xuất được Word/PDF.
- **Đơn vị:** theo vCenter (1 TB = 1.024 GB). CPU/RAM "đã dùng" là mức tiêu thụ thực tế lúc đọc, không phải mức cấp phát.
- **Liên quan:** [[FHN01]] · [[FHN02]] · [[2026-11-25-vsphere-health-FSG-FHN]] · [[2026-11-24-ket-noi-FHN01-FHN02-app-db]] · [[2026-11-24-danh-gia-trien-khai-ucrm-v5-HA]] · [[risk-register]] (R-017, R-019, R-020) · [[open-questions]] #123–#125 · [[VietinBank]] · [[HD-SAISON]]

## 1. Tóm tắt
| Site | Tài nguyên | Tổng | Đã dùng | Còn lại | % dùng |
|---|---|---|---|---|---|
| Duy Tân | CPU | 734,06 GHz | 152,54 GHz | 581,52 GHz | 21% |
| Duy Tân | RAM | 2,58 TB (2.642 GB) | 1,69 TB (1.725 GB) | 916,6 GB | 65% |
| Duy Tân | Lưu trữ (tổng 19 datastore) | 91,21 TB | 70,0 TB | 21,2 TB | 77% |
| Duy Tân | trong đó SAN Unity300 (3 datastore) | 67,53 TB | 59,50 TB | 8,03 TB | 88% |
| PVB | CPU | 352,93 GHz | 50,72 GHz | 302,21 GHz | 14% |
| PVB | RAM | 1,12 TB (1.149 GB) | 862,43 GB | 286,53 GB | 75% |
| PVB | Lưu trữ (tổng 5 datastore) | 48,75 TB | 39,45 TB | 9,29 TB | 81% |
| PVB | trong đó SAN Unity380 (2 LUN) | 47,81 TB | 39,44 TB | 8,37 TB | 82% |

- CPU còn dư nhiều ở cả 2 site.
- **Duy Tân còn RAM nhưng gần hết SAN.**
  - Cụm A-App còn 651 GB RAM. Giữ N+1 thì cấp thêm an toàn khoảng 267 GB.
  - 2 datastore SAN chính đã vượt 85%.
- **PVB còn lưu trữ ở LUN02 nhưng thiếu RAM dự phòng.**
  - LUN02 còn khoảng 3,5 TB tới ngưỡng 85%.
  - N+1 đang thiếu khoảng 96 GB.

## 2. Duy Tân (FHN01): vcsa.ccxbasebs.com 6.5, datacenter FDCHN
- **Tổng:** 9 host, 201 VM (không đổi so với 24–25/11), 3 cluster, 23 network, 19 datastore.
- **Tách theo cụm:** "PCCE3 + A-CCX" được tính bằng datacenter trừ A-App.

| Phần | CPU dùng / tổng | RAM dùng / tổng | Lưu trữ dùng / tổng | Ghi chú |
|---|---|---|---|---|
| **A-App Cluster** (6 host, 240 core) | 122,11 / 552,52 GHz (22%) | 1.520 / 2.171 GB (70%), còn 650,57 GB | 64,32 / 77,09 TB (83%), còn 12,77 TB | Pool chung: VTB PROD/UAT, CN247 standby, TPBank, Lotte, BASE. **HA OFF, DRS OFF** (R-017) |
| PCCE Cluster03 + A-CCX (3 host) | 30,43 / 181,54 GHz (17%) | 205 / 471 GB (44%), còn 266 GB | 5,69 / 14,12 TB, còn 8,43 TB (disk local) | Chuyên dụng Cisco (PCCE3 VietinBank A/B, UC A-CCX), không dùng cho workload khác |

**Host** (live 03/12):

| Host | Cluster | CPU | RAM | Uptime | Ghi chú |
|---|---|---|---|---|---|
| .21 | A-App | **40%** | 72% | 363 ngày | |
| .22 | A-App | 24% | 71% | 546 ngày | 256 GB; NTP sai ngày 25/11, hôm nay chưa kiểm lại |
| .23 | A-App | **39%** | 70% | 1.839 ngày | |
| .24 | A-App | 7% | 62% | 1.496 ngày | |
| .25 | A-App | 14% | 74% | 1.448 ngày | |
| .26 | A-App | 16% | 69% | 1.041 ngày | Đích WFM UAT ([[2026-12-03-wfm-uat-vtb]]) |
| .45 | PCCE Cluster03 | 10% | 48% | 714 ngày | PCCE3-A |
| .47 | PCCE Cluster03 | 7% | 43% | 1.173 ngày | PCCE3-B, Alert quạt (R-018) |
| .53 | A-CCX | 12% | 36% | 2.879 ngày | |

**Datastore** (live 03/12):

| Nhóm | Datastore | Dung lượng | Còn trống | % dùng | So với 25–26/11 |
|---|---|---|---|---|---|
| SAN Unity300 | Cust_SAN.BK | 49,53 TB | 4,39 TB | **91,1%** (Alert) | Không đổi |
| SAN Unity300 | Cust_SVR.01 | 15 TB | 2,12 TB | **85,9%** (Alert) | Giảm khoảng 42 GB (≈ 5,3 GB/ngày) |
| SAN Unity300 | Infra_SVR.01 | 3 TB | 1,52 TB | 49,3% | Không đổi |
| Local A-App | SvrApp.01 … .06 | 9,56 TB | 4,74 TB | 50,4% | .05 (HDD, .25) còn 2,33 / 6,54 TB; .01 và .06 gần trống |
| Local PCCE3 | PCCE3A-/PCCE3B-datastore1–4 | 10,86 TB | 6,92 TB | 36,3% | |
| Local A-CCX | A-CCX.01-Local.01 / .02 | 3,25 TB | 1,50 TB | 53,8% | |

- **Unity300 (26/11, Unisphere):**
  - FDCHN_POOL.01 (SAS): 18,69 TiB, trống 4,60 TiB, subscribed 98%.
  - FDCHN_POOL.NLSAS: 53,66 TiB, trống 9,17 TiB, subscribed 95%.
  - Phần chưa cấp cho LUN nào chỉ khoảng 0,4 + 2,7 TiB, nên không còn chỗ mở rộng datastore đáng kể.
- **Alarm đang treo:**
  - Cust_SVR.01 và Cust_SAN.BK "Datastore usage on disk".
  - **Mới so với 25/11:** `PROD_Cn247_Db01_10.179.90.51` "Virtual machine CPU usage" ([[open-questions]] #125).

## 3. PVB (FHN02): vcsa.hn02basebs.com 7.0.3 b22837322, cluster AppSvrs
- **Tổng:** 3 host, **120 VM** (24–25/11 là 116, tăng 4). HA ON (.21 Primary).

| Host | CPU | RAM | HA | Uptime |
|---|---|---|---|---|
| .21 | 9% | 72% | Running (Primary) | 989 ngày |
| .22 | 17% | **84%** | Connected (Secondary) | 989 ngày |
| .23 | 13% | 68% | Connected (Secondary) | 471 ngày |

| Datastore | Dung lượng | Còn trống | % dùng | So với 24/11 |
|---|---|---|---|---|
| UnityHN02_LUN01 | 37,81 TB | 3,36 TB | **91,1%** (Alert từ 19/11/2025) | Không đổi |
| UnityHN02_LUN02 | 10 TB | 5,01 TB | 49,9% | Giảm 0,54 TB (5,55 → 5,01) vì 4 VM mới |
| SVRAPP01/02/03_LOCAL | 3 × 318,5 GB | 3 × 317,09 GB | ≈ 0% | Không dùng (chính sách chỉ dùng SAN) |

- **Unity380 (24/11, Unisphere):** pool `BASEBS_Prod` 50,8 TB usable, trống 2,6 TB, subscription 94,9%. 2 LUN đã cấp khoảng 100%.

**6 VM `PROD_uCRMv5_*`** (folder `UCRMv5 - Unify`; tất cả Powered On, nằm trên LUN02, HA restart bật):

| VM | Mới 03/12 | vCPU | RAM | Disk | Host | Network | Provisioned | Host Mem (lúc đọc) |
|---|---|---|---|---|---|---|---|---|
| PROD_uCRMv5_APP_10.199.185.90 | | 4 (bảng) | 8 GB (bảng) | 60 GB (bảng) | .23 theo [Ngân] 24/11 | chưa xem | 68,08 GB | 7,87 GB |
| PROD_uCRMv5_DB_10.199.90.65 | | 4 (bảng) | 8 GB (bảng) | 200 GB (bảng) | .23 theo [Ngân] 24/11 | chưa xem | 208,08 GB | 3,64 GB |
| PROD_uCRMv5_Node02_10.199.185.91 | ✓ | 4 | **4 GB** (bảng ghi 8) | 60 GB | .23 | UnifyCRM-185 | 64,08 GB | 1,06 GB |
| PROD_uCRMv5_Share_10.199.185.92 | ✓ | 4 | 6 GB | **120 GB** (bảng ghi 200) | .23 | UnifyCRM-185 | 126,08 GB | 1,09 GB |
| PROD_uCRMv5_Unify01_10.199.185.93 | ✓ | 4 | 8 GB | 120 GB | .23 | UnifyCRM-185 | 128,08 GB | 1,58 GB |
| PROD_uCRMv5_DB_Unify01_10.199.90.68 | ✓ | 4 | 8 GB | 200 GB | .21 | Database-90 | 208,08 GB | 1,25 GB |

- **4 VM mới cộng lại:** 16 vCPU / 26 GB RAM / 500 GB disk (526 GB provisioned, gồm swap).
- **Tác vụ "Reconfigure virtual machine"** trên DB_Unify01 (14:01) và Unify01 (14:07) do `HN02BASEBS\tinn` chạy ngay trong lúc đọc, nên cấu hình có thể còn thay đổi ([[open-questions]] #124).
- **Bố trí:** 3/4 VM mới đặt trên .23. Host .22 (84% RAM) không nhận thêm VM nào.

## 4. Đánh giá
### 4.1 Duy Tân
- **RAM:**
  - Cụm A-App còn 651 GB.
  - Mất host lớn nhất (383 GB) thì còn 1.788 GB cho 1.520 GB đang dùng (85%).
  - Như vậy còn cấp thêm khoảng 267 GB mà vẫn giữ N+1 (khoảng 89 GB nếu giữ 90% của N−1).
  - **HA đang OFF**, nên N+1 chỉ có ý nghĩa sau khi bật HA (R-017).
- **SAN:**
  - Tới ngưỡng 85%: Cust_SAN.BK đã vượt 3,04 TB, Cust_SVR.01 vượt 0,13 TB. Infra_SVR.01 còn 1,07 TB, nhưng là datastore hạ tầng (ISO, template, VM infra).
  - → **Không còn chỗ SAN an toàn cho workload khách hàng mới.**
  - Cust_SVR.01 giảm khoảng 5,3 GB/ngày, khớp tốc độ tăng của DB CRM v4 VTB ([[_VTB-CRMv4-DB]]).
  - Ước tính [SL, từ 2 lần đọc]: chạm 90% sau khoảng 121 ngày (đầu 04/2027), 95% sau khoảng 266 ngày, đầy sau khoảng 412 ngày.
- **Disk local:**
  - Còn 4,74 TB, không có HA. Chỉ dùng cho UAT hoặc thử nghiệm (như WFM UAT trên .26).
  - Theo chốt 24/11: không đặt DB production trên local.
- **CPU:** 21% tổng; .21 và .23 khoảng 40% lúc 14:00. Không phải điểm nghẽn.

### 4.2 PVB
- **RAM:**
  - Mất 1 host thì còn 766 GB cho 862 GB đang dùng, **thiếu khoảng 96 GB**.
  - Khi 4 VM mới chạy đủ 26 GB đã cấu hình: RAM khoảng 883 GB (77%), thiếu khoảng 117 GB.
  - Admission control giữ 33% RAM (24/11). VM vẫn được restart nhưng sẽ overcommit, ballooning hoặc swap (R-020).
- **SAN:**
  - LUN01 vượt ngưỡng 85% 2,31 TB.
  - LUN02 còn 3,51 TB tới 85%, cộng 2,6 TB pool chưa cấp (24/11).
  - Kế hoạch đã biết trên LUN02: VTB uCRM v5 DR replica (DB02/DB03, khoảng 1 TB thin ban đầu, 32 GB RAM; mô hình E', chưa dựng, [[2026-11-24-danh-gia-trien-khai-ucrm-v5-HA]]).
- **CPU:** 14%. Không phải điểm nghẽn.

### 4.3 Ý nghĩa với roadmap chuyển VTB Duy Tân → PVB
- VTB tại Duy Tân (26/11): 159 VM, khoảng 1,38 TB RAM (≈ 1.413 GB), khoảng 58 TB lưu trữ.
- PVB còn 287 GB RAM (và đang thiếu N+1), 8,37 TB SAN.
- → Cần khoảng 4,9 lần RAM và 6,9 lần SAN mà PVB đang trống. Chưa thể chuyển nếu không mở rộng PVB.
- Đây là đầu vào cho việc chốt phạm vi roadmap trước 11/12 ([[2026-11-30-email-bao-cao-tuan-2]]).

### 4.4 Thu hồi không tốn chi phí (cần chủ hệ thống xác nhận, làm qua `change-request`)
- **PVB:** xóa 7 VM `PROD_IC_*` đang tắt (khoảng 2,4 TB trên LUN01, [[open-questions]] #28), LUN01 từ 91% về khoảng 85%. Cân lại RAM của .22.
- **Duy Tân:** làm theo kế hoạch tối ưu storage (R-019):
  - VM tắt: khoảng 1,5 TB.
  - File không thuộc VM nào: 218 + 1.222 GiB.
  - Bản copy `A-CCX02/Local01, Local02`: 1.146 GiB ([[open-questions]] #36).
  - Chuyển swap 582 + 634 GiB ra local.

## 5. Đối chiếu và phát hiện
1. **4 VM mới không nằm ở Duy Tân.** Đăng nói "site Duy Tân", nhưng:
   - Tìm "uCRMv5", "Unify", "10.199." trên vCenter Duy Tân chỉ ra `VTB_uCRMv5_App01`, `VTB_uCRMv5_DB01` và folder `VTB uCRMv5`.
   - vCenter PVB có đủ 6 VM `PROD_uCRMv5_*`. Dải 10.199.x là dải của PVB.
2. **Mâu thuẫn với CR RemoteGW.** [[2026-11-30-remotegw-ucrmv5-prod-huan-ngan]] có đính chính 30/11: "toàn bộ uCRMv5 PROD (VTB và Cloud) đều ở Duy Tân".
   - Thực tế, uCRMv5 **Cloud** PROD nằm ở PVB. Chỉ VTB v5 nằm ở Duy Tân.
   - Phạm vi RemoteGW `hn02basebs.com` cho Huân / Ngân cần xem lại ([[open-questions]] #123).
3. **Cấu hình lệch so với bảng kế hoạch:** Node02 RAM 4 GB (bảng ghi 8 GB); Share disk 120 GB (bảng ghi 200 GB) ([[open-questions]] #124).
4. **Sửa số RAM PVB.**
   - Các note trước ghi "858 / 1.120 GB (77%)". 1,12 TB trên vCenter là 1.147–1.149 GB (3 × 383 GB), nên tỷ lệ đúng khoảng 75% (24/11: 74,7%; 03/12: 75,1%).
   - Đã sửa trong [[FHN02]] và R-020. Mức thiếu N+1: 24/11 khoảng 92 GB, 03/12 khoảng 96 GB.
5. **CPU Duy Tân** lúc 14:00 là 21% (24/11 lúc đọc là 12%): giá trị tức thời theo giờ trong ngày, chưa phải xu hướng.
6. **Phiên vCenter** ở cả 2 site là tài khoản `tinn` (của anh Tín), giống các lần trước. Không phải tài khoản của Đăng.

## 6. Giới hạn
- Không đọc lại Unisphere hôm nay. Số pool lấy từ ngày 24–26/11.
- Chưa tính mức cấp phát vCPU/RAM (tỷ lệ overcommit), chưa xem hiệu năng (latency, IOPS).
- Chưa gồm rack, điện, băng thông, IP.
- Số VTB 1,38 TB RAM / 58 TB lấy từ lần rà 26/11.

## 7. Tin nhắn Teams nháp (Đăng tự gửi, trả lời anh Phong / anh Thanh)
> Dạ em gửi anh Thanh, anh Phong tình hình tài nguyên 2 site Hà Nội (số đọc trực tiếp trên vCenter chiều 03/12):
>
> **Duy Tân** (9 host, 201 VM)
> - CPU: tổng 734 GHz, dùng 153 GHz (21%), còn 582 GHz
> - RAM: tổng 2,58 TB, dùng 1,69 TB (65%), còn 917 GB
> - Lưu trữ: tổng 91,2 TB, dùng 70 TB (77%), còn 21,2 TB. Riêng SAN dùng chung đã 88%, còn 8 TB; 2 vùng chính ở mức 86% và 91%.
>
> **PVB** (3 host, 120 VM)
> - CPU: tổng 353 GHz, dùng 51 GHz (14%), còn 302 GHz
> - RAM: tổng 1,12 TB, dùng 862 GB (75%), còn 287 GB
> - Lưu trữ: tổng 48,8 TB, dùng 39,5 TB (81%), còn 9,3 TB (LUN01 91%, LUN02 còn 5 TB)
>
> Đánh giá nhanh: CPU còn dư nhiều ở cả 2 site. Duy Tân còn RAM nhưng gần hết lưu trữ SAN. PVB còn khoảng 3,5–5 TB lưu trữ nhưng thiếu RAM dự phòng: nếu 1 host lỗi thì thiếu khoảng 96 GB. Chi tiết em gửi trong file đính kèm ạ.

## 8. Email nháp trả lời anh Phong (thread "Rà soát tài nguyên 2 site Duy Tân - Phạm Văn Bạch", 03/12 14:42; Đăng tự gửi)
Anh Phong yêu cầu nêu tổng quan và đánh giá ngay trong email, không mở file. Nội dung nháp nằm trong chat ngày 03/12. Số liệu giống §1 và §4, không đề xuất mua sắm.
