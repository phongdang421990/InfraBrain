---
type: design
status: decided
updated: 2026-12-11
tags: [design, wfm, vietinbank, prod, ha, standalone, capacity, fhn01]
---
# WFM PROD VTB: HA hay Standalone mở rộng được (đánh giá tài nguyên Duy Tân)

- **Yêu cầu:** Đăng 11/12: đánh giá mô hình WFM HA và standalone có khả năng mở lên HA, chủ yếu theo tài nguyên Duy Tân, để triển khai kết nối PCCE PROD trên Duy Tân.
- **Nguồn:** [[2026-12-03-resource-HN-DuyTan-PVB]] (vCenter 03/12); [[FHN01]] (host, datastore local, port group, live 03–04/12); CR-SWAP-LOCAL [[2026-12-04-chuyen-swap-ra-local-FHN01]] (bảng local từng host, live 04/12); HD AI-WFM 1.0 §4, §7–8 (`90-Raw/ingested/2026-12-04/`); [[2026-12-09-wfm-prod-standalone-truoc]]; [[2026-12-09-wfm-danh-gia-ram-uat]]; [[WFM]].
- **Giới hạn:** số tài nguyên là số đọc 03–04/12, đã kiểm lại live 11/12 (§2).
- **Liên quan:** [[WFM]] · [[VietinBank]] · [[FHN01]] · [[open-questions]] #122, #147, #166, #167

> **Quyết định (Đăng chốt 11/12/2026 10:37, chat):** triển khai **phương án B (HA-ready)**. Pha 1: `db-01` + `app-01`; pha 2 thêm `db-02`, `app-02`, `witness-01`. Còn mở: #166, #167, mốc pha 2, rủi ro standalone pha 1 cần anh Thanh/anh Phong chấp nhận.
>
> **Đổi datastore pha 1 (Đăng chốt 11/12 10:44):** đặt **tạm `db-01` và `app-01` lên `Cust_SAN.BK`** (host vẫn .22 / .24); song song Đăng chạy CR-SWAP-LOCAL để giải phóng SAN. Lợi thêm cho pha 1: host chết vẫn bật lại VM trên host khác bằng tay. Pha 2: `db-02` phải khác host **và khác datastore** với `db-01`. CR: [[2026-12-11-wfm-prod-vtb-vm]].
>
> **Rev 2 (11/12 10:57):** `db-01` đặt trên **.23** thay vì .22 (host .22 lệch giờ +8h, NTP dừng). Pha 2: `db-02` khác host và datastore với `db-01` (vd .22 sau khi sửa NTP, trên local).

## 1. Kết luận
1. **Duy Tân đủ RAM/CPU cho cả HA đầy đủ** (khoảng 100–108 GB, trong biên an toàn N+1 khoảng 267 GB của cụm A-App). Điểm nghẽn là **lưu trữ**: SAN không còn chỗ an toàn cho workload khách hàng mới, nên WFM PROD (mọi phương án) phải nằm trên **SSD local của host**.
2. Vì cụm A-App **HA/DRS OFF** và chỉ có disk local, **HA tầng ứng dụng (Patroni + 2 app) là cách duy nhất để WFM sống qua lỗi 1 host ở Duy Tân**. Standalone trên local: host chết thì WFM nằm tới khi sửa host, và mất trạng thái agent Finesse suốt khoảng đó.
3. **Khuyến nghị: phương án B "HA-ready"** (pha 1 dựng `db-01` + `app-01`, cấu hình sẵn Patroni/etcd/Redis dạng cụm 1 node; pha 2 thêm `db-02`, `app-02`, `witness-01`). Mở lên HA chỉ là **thêm node, không chuyển dữ liệu, không cửa sổ dừng dài** [SL]. Nếu anh Thanh/VTB cần HA ngay từ go-live thì làm C (tài nguyên vẫn đủ).
4. Kết nối PCCE PROD giống nhau ở mọi phương án; chỉ khác số IP nguồn cần mở. **Xin IP và rule FortiGate cho đủ cấu hình HA ngay từ đầu** để pha 2 không phải xin lại.

## 2. Tài nguyên Duy Tân dùng được cho WFM
| Nguồn | Tình trạng | Dùng cho WFM? |
|---|---|---|
| CPU cụm A-App | 22% (122 / 553 GHz) | Không phải điểm nghẽn |
| RAM cụm A-App | còn 651 GB; giữ N+1 còn cấp thêm an toàn khoảng 267 GB (N+1 chỉ có nghĩa khi bật HA, R-017) | Đủ cho mọi phương án |
| SAN Unity300 | Cust_SVR.01 85,9% (giảm khoảng 5,3 GB/ngày do CRM v4), Cust_SAN.BK 88,9% sau CR-ACCX02-DEL. Infra_SVR.01 là datastore hạ tầng | **Không** (trừ khi xong các CR dọn storage và có quyết định riêng) |
| SSD local A-App | xem bảng dưới; SvrApp.05 (.25) là HDD | **Có**, là nơi duy nhất |
| PCCE Cluster03 / A-CCX | còn 266 GB RAM, 6,9 TB local | Không: chuyên dụng Cisco |
| Unity NAS | Sys_VTB_NFS 750 GiB (48%, alert "filling up" 23/11) | Đích backup `pg_dump`/pgBackRest; NFS `config_trains` (vài GB, chỉ cần khi HA) |
| Mạng | Port group `PCCE3-WFM` VLAN 289 có trên **5/6 host**, 0 VM (03/12). Mỗi host 4 × 1 GbE | Đủ cho replication WFM [SL]; phải đặt VM trên host có port group |

**Từng host A-App** (RAM % ngày 04/12; local còn trống ngày 04/12 và sau CR-SWAP-LOCAL nếu chạy):

| Host | Local (loại) | Còn trống | Sau CR-SWAP-LOCAL | RAM còn (ước) | Ghi chú cho WFM |
|---|---|---|---|---|---|
| .21 R660xs | SvrApp.01, SSD 447 GiB | 433 GiB | 129 GiB | khoảng 80 GB (79%) | **Tránh**: RAID chưa xác minh, iDRAC treo từ 26/11 |
| .22 R640 (256 GB) | SvrApp.02, RAID5 SSD | **739 GiB** | 561 GiB | khoảng 74 GB | Chỗ disk rộng nhất → `db-01` |
| .23 R640 | SvrApp.03, RAID5 SSD | 471 GiB | **221 GiB** | khoảng 115 GB | `db-02`: xung đột với CR-SWAP-LOCAL (#167) |
| .24 R650xs | SvrApp.04, RAID1 SSD | 392 GiB | 154 GiB | khoảng 146 GB | `app-01` |
| .25 R650xs | SvrApp.05, RAID5 **HDD** | 2.389 GiB | 2.307 GiB | khoảng 100 GB | Chỉ `witness-01` (nhẹ); không đặt DB trên HDD |
| .26 R640 | SvrApp.06, RAID1 SSD | 390 GiB | 142 GiB | khoảng 107 GB | `app-02` (đang có WFM UAT 32 GB) |

RAM ước = tổng × (1 − % dùng ngày 04/12).

**Kiểm lại live 11/12/2026 ~10:45** (vSphere Client `vcsa.ccxbasebs.com`, tài khoản `dangtp@ccxbasebs.com`, Chrome, chỉ đọc; tab Hosts, Datastores, port group `PCCE3-WFM` › Hosts):
- RAM host không đổi so với 04/12: .21 79%, .22 71%, .23 70%, .24 62%, .25 74%, .26 72%. CPU .21–.23 khoảng 31–34%, .24–.26 9–20%.
- Local: SvrApp.01 433,22 GB · SvrApp.02 738,68 / 885,75 GB · SvrApp.03 471,44 / 885,75 GB (VMFS 6) · SvrApp.04 391,73 GB · SvrApp.05 2,55 TB (HDD) · SvrApp.06 380,58 GB. CR-SWAP-LOCAL chưa chạy.
- SAN: Cust_SAN.BK còn 5,75 / 49,53 TB (88,4%), Cust_SVR.01 còn 2,1 / 15 TB (86%), Infra_SVR.01 còn 1,52 TB.
- Port group `PCCE3-WFM`: 0 VM, có trên **.22, .23, .24, .25, .26**; **.21 không có**. Khớp bố trí §4 (không dùng .21).
- → Bố trí §4 **giữ nguyên**: `db-01` .22, `app-01` .24 (pha 1); `db-02` .23, `app-02` .26, `witness-01` .25 (pha 2).

## 3. So sánh phương án
| | A. Standalone 1 VM | **B. HA-ready (khuyến nghị)** | C. HA đầy đủ ngay |
|---|---|---|---|
| VM pha 1 | `wfm-01` 8 vCPU / 32 GB / 100 + 300 GB | `app-01` 8 / 16 / 100; `db-01` 8 / 32 / 100 + 300 (thin) | 5 VM (LB gộp vào app bằng keepalived + HAProxy) hoặc 7 VM theo HD |
| Tổng pha 1 | 8 vCPU / 32 GB / 400 GB, 1 host | 16 vCPU / 48 GB / 500 GB, 2 host | 34 vCPU / 100 GB / khoảng 1,05 TB (5 VM); HD: 38 / 108 / khoảng 1,3 TB (7 VM) |
| Mở lên HA | Dựng 4–6 VM mới, chuyển dữ liệu `pg_dump`/`pg_restore` trong cửa sổ dừng; đổi FQDN sang VIP | Thêm `db-02` (Patroni tự clone replica), `app-02`, `witness-01` (+18 vCPU / 52 GB / khoảng 550 GB). Không chuyển dữ liệu | Không cần |
| Lỗi 1 host | WFM dừng tới khi sửa host (HA vSphere OFF, disk local), mất trạng thái agent | Pha 1: như A. Pha 2: chuyển primary tự động, dừng vài chục giây [SL] | Như B pha 2 |
| Patch / reboot | Dừng WFM | Pha 1: dừng; pha 2: cuốn chiếu từng node | Cuốn chiếu |
| Độ phức tạp vận hành | Thấp (giống UAT) | Trung bình: Patroni/etcd/Sentinel dạng 1 node từ đầu | Cao nhất ngay go-live; Redis Sentinel chưa có kiểm thử failover (HD L303) |
| RAM so với biên N+1 267 GB | 12% | 18%, đủ HA 37% | 37–40% |

- Cả 3 phương án đều cần `pg_dump` hằng ngày **ra ngoài host** (local disk, HA vSphere OFF), khoá DataProtection lưu ra volume ngoài (#147), FQDN dịch vụ + chứng chỉ PROD.
- Cỡ VM theo HD (quy mô 200 agent). Có thể bớt sau khi đo UAT ở 16 GB ([[2026-12-09-wfm-danh-gia-ram-uat]]): ví dụ data disk DB 200 GB thin, nới online khi cần [SL].
- **Cách B làm khác ghi chú 09/12:** thay vì "PG thường rồi `pg_dump` sang Patroni", dựng `db-01` bằng Patroni + etcd 1 thành viên ngay từ đầu; API nối vào tên/VIP của DB, không nối IP máy. Pha 2 chỉ thêm thành viên etcd/Patroni [KTC].

## 4. Bố trí đề xuất (B và C), cụm A-App Duy Tân
```mermaid
flowchart LR
  U[Người dùng VTB] -->|443 FQDN/VIP| A1
  U -.pha 2.-> A2
  subgraph h24[".24 SvrApp.04"]
    A1[app-01<br/>FE+API+worker, Redis, HAProxy/keepalived]
  end
  subgraph h26[".26 SvrApp.06"]
    A2[app-02 · pha 2]
  end
  subgraph h22[".22 SvrApp.02"]
    D1[(db-01<br/>Patroni primary + etcd)]
  end
  subgraph h23[".23 SvrApp.03"]
    D2[(db-02 · pha 2<br/>sync replica)]
  end
  subgraph h25[".25 HDD"]
    W[witness-01 · pha 2<br/>etcd + Sentinel]
  end
  A1 --> D1
  A2 -.-> D1
  D1 -.sync.-> D2
  A1 -->|1433| HDS[HDS PROD A/B]
  A1 -->|8445, 5223| FIN[Finesse PROD A/B]
  D1 -->|pg_dump/pgBackRest| NFS[Unity NAS]
```
- Hai bản cùng tầng trên 2 host khác nhau (HD L127). DRS OFF nên vị trí giữ nguyên, không cần rule anti-affinity; ghi vị trí vào note để không ai vMotion gộp lại.
- Tổng RAM pha 2: khoảng 100 GB. Sau khi thêm, cụm A-App khoảng 75% RAM (1.620 / 2.171 GB) [SL].
- Port group `PCCE3-WFM` có trên .22–.26, không có trên .21 (live 11/12).

## 5. Kết nối PCCE PROD (chung cho mọi phương án)
| Hạng mục | Cần | Ghi chú |
|---|---|---|
| IP VLAN 289 | Pha 1: 2 IP (B) hoặc 1 (A). **Dành sẵn:** 5 IP node + 1 VIP web + 1 VIP DB | Subnet/gateway, FortiGate đã có interface VLAN 289 chưa (09/12 còn mở) |
| WFM → HDS PROD | TCP 1433, SQL login chỉ đọc | Dùng **tên DNS chuyển được sang HDS-B** (HD); mỗi tenant chỉ 1 HDS |
| WFM → Finesse PROD | REST 8445, XMPP 5223 (TLS) | Supervisor PROD riêng; ô tài khoản điền **Login ID** (bài học UAT 08/12). Hỏi dev cách chuyển sang Finesse B |
| Rule FortiGate | Nguồn = **cả dải IP WFM dành sẵn** (không chỉ IP pha 1) | Nếu VLAN 289 và PCCE3 PROD khác vùng FG |
| DNS / NTP / CA | Domain PROD, chứng chỉ SAN = FQDN dịch vụ | Như 09/12 |
| Người dùng VTB → WFM | 443 tới VIP | Dải mạng phía VTB |

Rủi ro nghiệp vụ gắn với kết nối PROD: khi WFM ngừng (A, hoặc B pha 1) thì **báo cáo Tuân thủ hổng đúng khoảng ngừng** vì không bù từ HDS (HD L111). Cần anh Thanh/anh Phong chấp nhận bằng văn bản cho tới khi xong pha 2.

## 6. Cần chốt
1. Chọn A / B / C và mốc pha 2 (anh Thanh, anh Phong).
2. **Ngoại lệ chính sách 24/11 "không đặt DB production trên local"** (#166): đề xuất chấp nhận cho WFM vì có 2 bản DB đồng bộ trên 2 host + backup ra NAS. Với A thì ngoại lệ yếu hơn (1 bản duy nhất trên local).
3. **Xung đột CR-SWAP-LOCAL** (#167): CR này dự tính dùng local cho swap. Chốt host WFM trước, rồi CR-SWAP-LOCAL giữ swap ở SAN cho host đặt `db-02` (hoặc giảm data disk DB).
4. Dọn WFM UAT trên .26 xuống 16 GB (CR riêng) trước khi đặt `app-02` lên .26.
5. ~~Đọc lại vCenter live~~: xong 11/12, bố trí giữ nguyên.

## 7. Theo pha (B)
- **Pha 0 (hạ tầng, không chờ tag app):** IP, DNS, chứng chỉ, rule FG, tài khoản HDS/Finesse PROD; CR-WFM-PROD-VM dựng `db-01` (.22) + `app-01` (.24).
- **Pha 1 (go-live):** cài app khi dev có tag (sửa lỗi `IsActive`); nối PCCE PROD; backup ra NAS; test khôi phục.
- **Pha 2 (HA):** thêm `db-02` (.23), `app-02` (.26), `witness-01` (.25), NFS `config_trains`, Redis Sentinel; test failover (tắt `db-01`, tắt Redis chính, tắt `app-01`) theo HD mục 19.

## Lịch sử
- 2026-12-11 10:37: Đăng chốt phương án B.
- 2026-12-11 ~10:45: kiểm lại vCenter Duy Tân live, bố trí giữ nguyên.
- 2026-12-11 10:44: Đăng chốt pha 1 đặt tạm trên Cust_SAN.BK; soạn CR-WFM-PROD-VM.
- 2026-12-11: soạn theo yêu cầu Đăng (vai si-architect). Chỉ đọc vault, chưa đọc lại vCenter, chưa đổi gì.
