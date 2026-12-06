---
type: change
status: done   # DUYỆT 04/12 ~15:58; thực hiện 16:12–16:15; Cust_SAN.BK 91,18% → 88,92%
risk: Thấp
window: "Bước 1 (đổi tên): giờ hành chính. Bước 3 (xóa): sau thời gian chờ ở bước 2, ngoài giờ cao điểm"
systems: [Cust_SAN.BK (Unity300 FDCHN_POOL.NLSAS), vCenter vcsa.ccxbasebs.com]
customer:
updated: 2026-12-04
tags: [change, storage, fhn01, cleanup, cust-san-bk]
---
# CR-ACCX02-DEL: xóa thư mục `[Cust_SAN.BK] A-CCX02` (1.146 GiB) để giảm tải Cust_SAN.BK

Liên quan: [[FHN01]] · [[risk-register]] R-019 · [[open-questions]] #36 · [Kế hoạch tối ưu storage FHN01](https://claude.ai/artifact/WLNbuaoMhh8jx6nmTyVtk9) giai đoạn 2 · [[2026-12-03-resource-HN-DuyTan-PVB]] §4.4

## Mục tiêu và lý do
- Cust_SAN.BK đang **91,18%** (live 04/12: dung lượng 49,53 TiB, còn 4,37 TiB), vượt ngưỡng đỏ 85%. Datastore này có VM production.
- Thư mục `A-CCX02` (gồm `Local01`, `Local02`) là bản chép 2 datastore local của host A-CCX02 cũ, chép ngày 02–03/12/2025. Không VM nào dùng (xem bằng chứng bên dưới).
- Đăng chốt ngày 04/12: đây là mục dọn **đầu tiên**.
- Kết quả dự kiến: lấy lại khoảng **1.146 GiB**, Cust_SAN.BK còn khoảng **88,9%** (còn 5,49 TiB). Vẫn trên 85%: để về dưới 85% cần giảm thêm khoảng 1,94 TiB (swap, VM tắt, giai đoạn 4 của kế hoạch).

## Bằng chứng "không đang dùng" (live 2026-12-04, chỉ đọc)
| Kiểm tra | Kết quả | Nguồn |
|---|---|---|
| Đường dẫn file của mọi VM / template (disk, CD / DVD, floppy, `layoutEx.file`: vmx, vmdk, snapshot, swap, log) | 207 VM / template trên 19 datastore, **0 đường dẫn chứa `A-CCX02/`**. Cùng lần quét đọc được 820 file trên Cust_SAN.BK và thấy đúng ISO UCCX đang gắn vào HN01-UCCX01, nên cách quét có bắt được disk và ISO | Data service vSphere Client qua Chrome, phiên `tinn` có sẵn |
| Host mount Cust_SAN.BK | Chỉ 6 host A-App .21–.26. Host A-CCX .53 và host PCCE3 không mount | Như trên |
| Ngày sửa file | `Local01/Cisco Unified Communications Manager/*.vmdk`, `.vmx`: 03/12/2025 2:38 AM, không đổi từ lúc chép | Ảnh Đăng gửi 04/12 |
| Nội dung | `Local01`: Cisco Paging Server, Prime Collaboration Deployment / Provisioning, CUCM, CUCM IM&P, `OVA-ISO`. `Local02`: Cisco Unified Contact Center Express, Cisco Unity Connection. Giống bộ VM mẫu + `OVA-ISO` cài sẵn của BE7000 trên A-CCX.01 (**suy luận** theo tên và cỡ disk) | Ảnh Đăng gửi; [[FHN01]] mục A-CCX.01 |

## Phạm vi ảnh hưởng
- Hệ thống: chỉ thư mục `A-CCX02` trên [[FHN01]] Cust_SAN.BK. Không đụng VM, host, LUN hay Unity.
- Gián đoạn: Không.
- Thông báo cho: anh Tín (người chép thư mục, #36). Không cần báo khách hàng.

## Điều kiện tiên quyết
- [ ] **G1. Xác nhận chủ dữ liệu:** anh Tín xác nhận (email / Teams) không cần giữ `A-CCX02`, hoặc Đăng ghi rõ "Đăng chốt thay". Ghi thời điểm vào mục Phê duyệt.
- [ ] **G2. Unisphere, chỉ đọc:** LUN Cust_SAN.BK, mục Host Access, chỉ có 6 host A-App .21–.26 (không có ESXi lẻ hay vCenter khác dùng chung LUN).
- [ ] **G3. File chỉ có ở A-CCX02:** liệt kê `A-CCX02/Local01/OVA-ISO` và so với `[A-CCX.01-Local.01] OVA-ISO`. File nào chỉ có ở A-CCX02 thì Đăng quyết: tải về NAS hoặc bỏ. Các file OVA / ISO Cisco tải lại được từ cisco.com.
- [ ] **G4. Quét lại ngay trước bước 1:** chạy lại phép quét 207 VM ở trên, kết quả vẫn 0 tham chiếu. Trong `A-CCX02` không có file `.lck` hay `.vswp`.
- [ ] Backup: không áp dụng. Bước 1 đổi tên được, nên có thời gian rút lại trước khi xóa thật.

## Các bước thực hiện
Làm trên vSphere Client `vcsa.ccxbasebs.com` → Storage → Cust_SAN.BK → Files. Đăng tự đăng nhập. Agent chỉ thao tác sau khi có DUYỆT, mỗi bước verify xong mới sang bước sau.

| # | Thao tác | Verify (kết quả mong đợi) | Rollback |
|---|---|---|---|
| 1 | Chọn thư mục `A-CCX02` → **Rename to** → `A-CCX02_TODELETE_20261204` | Thư mục mang tên mới. Không có alarm hay lỗi mới trên VM nào. Task "Rename" trong Recent Tasks báo Completed | Rename lại thành `A-CCX02` |
| 2 | Chờ. Mặc định **7 ngày** theo nguyên tắc của kế hoạch tối ưu (đến 11/12/2026). Đăng có thể rút ngắn, ghi rõ vào mục Phê duyệt | Trong thời gian chờ không ai hỏi đến thư mục. Quét lại vẫn 0 tham chiếu | Rename lại thành `A-CCX02` |
| 3 | Chọn `A-CCX02_TODELETE_20261204` → **Delete** → xác nhận | Thư mục biến mất. Summary Cust_SAN.BK: còn trống tăng khoảng 1.146 GiB (từ khoảng 4,37 TiB lên khoảng 5,49 TiB, mức dùng khoảng 88,9%; số thực tế phụ thuộc mức tăng trong thời gian chờ). Không có lỗi trên VM | **Không có.** Xóa trên VMFS là không khôi phục được. Muốn giữ phần nào thì phải làm ở G3 |
| 4 | Cập nhật vault | [[FHN01]], [[risk-register]] R-019, [[open-questions]] #36 (Đã trả lời), mục Kết quả thực tế của CR này | — |

**Ghi chú:**
- LUN của Cust_SAN.BK là thin trên Unity, datastore VMFS 5. Xóa file thì datastore có thêm chỗ ngay, nhưng pool Unity chỉ lấy lại dung lượng khi chạy UNMAP (`esxcli storage vmfs unmap`). Pool đang không cấp phát quá dung lượng nên UNMAP không bắt buộc, và **không nằm trong CR này**.
- Alarm datastore của Cust_SAN.BK vẫn đỏ sau CR này (khoảng 88,9% > 85%).

## Phê duyệt
- Người duyệt: Đăng (gõ "DUYỆT" cho CR-ACCX02-DEL). Lần duyệt này áp dụng cho bước 1–3. Thời gian chờ ở bước 2 do Đăng chốt.
- Thời điểm duyệt: 2026-12-04, khoảng 15:58 (UTC+7). Câu duyệt: "DUYỆT xóa sớm thư mục đó, và các VM đang off, lên luôn plan chuyển swap, và các file cài làm cuối".
  - Phần "xóa sớm thư mục đó" áp dụng cho CR này: **bỏ thời gian chờ 7 ngày ở bước 2**. Bước 3 làm ngay sau khi bước 1 verify xong, trong cùng phiên.
  - Phần "các VM đang off" **không thuộc CR này**. Đã lập CR riêng [[2026-12-04-xoa-vm-dang-tat-FHN01]], chờ DUYỆT riêng (một lần duyệt chỉ cho một change).
- G1 xác nhận bởi / lúc: **Đăng chốt thay**, 04/12 ~15:58 (theo câu duyệt trên).

## Kết quả kiểm điều kiện (2026-12-04 ~15:45–16:00, chỉ đọc)
- **G1:** đạt (Đăng chốt thay).
- **G2:** đạt (16:10, Đăng tự bấm qua cảnh báo chứng chỉ và đăng nhập Unisphere; agent chỉ GET REST). LUN `Cust_SAN.BK` (sv_4) có Host Access cho 6 host: Host_21 SvrApp01, Host_20 SvrApp02, Host_9 AppSrv03 (10.179.110.23), Host_12 SvrApp04 (.24), Host_18 Server05 (.25), Host_19 SvrApp06 (.26). Unity chỉ đăng ký đúng 6 host này, tất cả là host A-App. Host_20 / Host_21 không có IP trong REST, ứng với .22 / .21 theo tên (suy luận).
- **G3:** đạt. Quét đệ quy qua datastore browser của vSphere Client: `A-CCX02` có **82 file, 1.146,1 GiB**, ngày sửa trong khoảng 02/12/2025 10:02–20:02 UTC. Chia theo thư mục:
  - `Local01`: Cisco Paging Server 80,0; Prime Collaboration Deployment 80,0; Prime Collaboration Provisioning 120,0; CUCM 110,0; CUCM IM and Presence Server 160,0; `OVA-ISO` 99,2 (58 file); ISO UCCX 11.6.2 4,8 GiB.
  - `Local02`: Cisco Unified Contact Center Express 292,0; Cisco Unity Connection 200,0.
  - So với `[A-CCX.01-Local.01]` (109 file): **cả 58 file trong `OVA-ISO` và ISO UCCX đều có bản cùng tên, cùng cỡ** trên A-CCX.01. Không có file nào chỉ có ở A-CCX02.
- **G4:** đạt. Quét lại 207 VM / template lúc ~15:55: 0 tham chiếu tới `A-CCX02`. Trong `A-CCX02` không có file `.lck`, `.vswp` hay `.log`.

## Kết quả thực tế
Thực hiện 2026-12-04 trên vSphere Client qua Claude in Chrome (phiên `tinn` Đăng đăng nhập sẵn).

| # | Thời gian | Kết quả | Verify |
|---|---|---|---|
| 1 | 16:12:08–16:12:15 | Task **Move file** (Rename to) `[Cust_SAN.BK] A-CCX02` → `A-CCX02_TODELETE_20261204`: Completed | Thư mục gốc có tên mới, không còn `A-CCX02`; bên trong vẫn `Local01`, `Local02`. Quét 207 VM: tất cả `connected` |
| 2 | — | Bỏ qua theo câu duyệt "xóa sớm" | — |
| 3 | 16:13:24–16:14:09 | Task **Delete file** `A-CCX02_TODELETE_20261204`: Completed | Thư mục không còn. Cust_SAN.BK còn trống **4.473,5 → 5.619,6 GiB (+1.146,1 GiB, đúng bằng cỡ thư mục)**, mức dùng **91,18% → 88,92%**. Quét lại lúc 16:15: 207 VM / template, 193 đang chạy, tất cả `connected` |
| 4 | 16:20 | Cập nhật [[FHN01]], [[open-questions]] #36, [[risk-register]] R-019, nhật ký infra-sentinel | — |

- Alarm datastore Cust_SAN.BK vẫn đỏ (88,92% > 85%), như dự kiến.
- Không chạy UNMAP (ngoài phạm vi).
