---
type: report
status: draft
updated: 2026-12-03
tags: [report, san, unity, spare, procurement, review]
---
# Review đề xuất mua ổ spare cho SAN Unity (anh Tín, 03/12/2026)

- **Yêu cầu:** anh Tín gửi email "Đề xuất mua sắm sớm ổ cứng dự phòng (Spare) cho hệ thống SAN" cho anh Phong lúc 16:19 ngày 03/12. Lúc 16:26, anh Phong nhờ Đăng review; nếu ổn thì nhờ chị Hạnh mua.
- **Đề xuất của anh Tín:**
  - Unity 380, ổ 1.8TB SAS, P/N 005053154. Kho còn 2 ổ (tháng 11 vừa thay liên tiếp 2 ổ ở BX17). Đề xuất "mua mới 4 ổ + 2 ổ dự phòng".
  - Unity 300, ổ 1.8TB SAS, P/N 005051633. Kho còn 2 ổ tốt. Đề xuất "mua mới 4 ổ + 2 ổ dự phòng".
- **Vai:** infra-sentinel (agent chính tự làm). Chỉ đọc Gmail, Drive, vault và tài liệu Dell. Không đăng nhập array nào.
- **Trạng thái:** Đăng đã gửi email review lúc 17:12 ngày 03/12 (bản Đăng tự sửa: Unity 380 mua 6, Unity 300 mua 6). **Đăng chốt lại: mỗi loại chỉ mua 4 ổ** (Unity 380 4 ổ, Unity 300 4 ổ, tổng 8). Email đính chính đã soạn thành nháp Gmail, chưa gửi. Mục 8 là bản nháp đầu, không phải bản đã gửi.

## Nguồn
| Mã | Nguồn | Ghi chú |
|---|---|---|
| EM | Thread Gmail ngày 03/12: anh Tín (16:19), anh Phong (16:26) | |
| SH | Google Sheet "NoiBo2-Infra Device Status" (owner anh Tín, sửa lần cuối 03/12 16:19). Đây là bản online của x14 | Tab DiskSpared: tồn kho SAN ngày 30/11/2026 kèm lịch sử thay. Đọc thêm các tab Order History (đợt 4–7), Storage Info, View (05/03/2025) |
| DL | Dell "Unity XT Disk Support Matrix", [file KB tạo ngày 30/06/2026](https://supportkb.dell.com/attachment/ka0Do000000aqq3IAA/Unity%20XT%20Drive%20Support%20Matrix_pkb_en_US_1.pdf). Đối chiếu thêm bản 05/03/2026 | Tải PDF về, trích text bằng script rồi grep theo P/N |
| WEB | Trang bán linh kiện (DiscTech, Alta, eBay) và trang tra cứu EOL (Router-Switch, Layer23, Park Place) | Chỉ dùng để nhận diện mã ổ đời Unity cũ (D3) và ngày EOSL. **Không phải tài liệu Dell** |
| V | Vault: [[FHN01]] (Unisphere 26/11), [[VDC-VNPT]], [[FSG01]], [[FSG02]], [[FHN02]], [[FDC-FPT]], [[BaseBS-Infra-Master-Overview]], [[2026-12-03-resource-HN-DuyTan-PVB]], [[risk-register]] | |

Mã site dùng trong sheet:
- BX17 = [[VDC-VNPT]] (Unity380 10.169.110.10).
- DC4 = [[FSG01]] (Unity380XT 10.0.4.10).
- DC7 = [[FSG02]] (Unity380 10.189.110.9).
- CG3-I5 / Duy Tân = [[FHN01]] (Unity300 10.179.110.9).

Nguồn bảng mã: [[FDC-FPT]], [[VDC-VNPT]].

## 1. Kết luận
1. **Nhu cầu là có thật, nên mua sớm.**
   - Kho của cả 2 loại ổ chỉ đủ dùng khoảng 7–9 tháng theo tốc độ hỏng hiện tại (mục 2).
   - Đợt mua gần nhất mất khoảng 8 tuần mới có hàng.
2. **P/N đúng loại** (mục 3).
   - 005053154 là model D4-2S10-1800 (khay 25-slot). Dell hỗ trợ ổ này trên Unity 380 với OE từ 5.0.0.0.5.116 [DL].
   - 005051633 là model D3-2S10-1800, dòng Unity 300–600 [WEB].
   - Dell ghi rõ: Unity và Unity XT dùng P/N ổ riêng, và không hỗ trợ dùng DAE hay ổ của dòng Unity trong Unity XT [DL]. Vì vậy 2 kho ổ **không dùng chéo được**.
3. **Đề xuất có chỗ chưa rõ:** "mua mới 4 ổ + 2 ổ dự phòng" là mua tổng 6 ổ hay 4 ổ cho mỗi loại? Cần anh Tín ghi rõ tổng số và nơi cất (HCM hay HN) ([[open-questions]] #128).
4. **Số lượng đề nghị** (cách tính ở mục 4):
   - Unity 380: **6 ổ** (tối thiểu 4).
     - Kho này dùng chung cho VDC và DC4 (30 ổ 1.8TB), có thể cả PVB (17 ổ).
     - Riêng VDC đã hỏng 5 ổ.
   - Unity 300: **4 ổ**. Chỉ tăng lên 6 nếu Duy Tân chắc chắn còn chạy Unity 300 thêm hơn 2 năm. Lý do:
     - Theo các trang tra cứu, array đã quá EOSL.
     - Ổ D3 không dùng lại được cho Unity 380 khi thay array.
5. **Đề xuất còn thiếu:**
   - **Ổ NL-SAS 6TB loại Unity XT** (D4-VS07-6000, P/N 005053122 / 005053123) cho 42 ổ 6TB của 4 array Unity 380.
     - Kho hiện chỉ có 6 ổ P/N 005053112. Đây là mã D3, chỉ dùng cho Unity 300.
     - Cần kiểm tra lại nhãn 6 ổ này. Nếu đúng là D3 thì mua thêm 1–2 ổ loại XT.
   - **2 SSD 400GB P/N 005053269 cắm ở DC4 nhưng array không nhận.**
     - P/N này có trong bảng Dell (D4-2SFX-400), nên nhiều khả năng lỗi nằm ở chính ổ.
     - Nên đổi trả nhà cung cấp; chưa mua thêm SSD cho đến khi rõ nguyên nhân.
6. **Điều kiện mua:**
   - Ghi đúng model và P/N.
   - Ổ EMC (firmware EMC, khay EMC), không nhận ổ "compatible".
   - Bảo hành từ 12 tháng; array không nhận ổ thì nhà cung cấp phải đổi.
   - Kiểm tra từng ổ ngay khi nhận hàng. Cắm thử lên array là thay đổi cấu hình, nên đi qua CR.
   - Lý do: đã có ổ mua ngoài mà array không nhận (mục 5).
7. **Việc kỹ thuật làm song song, không chặn mua sắm** (mục 6–7):
   - Kiểm tra hot spare và cấu hình RAID của VDC Unity380 (RAID5, hỏng dồn dập; R-046).
   - Đọc P/N và firmware thực tế trên Unisphere.
   - Kiểm tra bảo hành Dell của Unity380 PVB (mua năm 2024).

## 2. Hỏng ổ và tồn kho (SH, tab DiskSpared, tồn kho ngày 30/11/2026)

### 2.1 Unity 380, ổ 1.8TB 10K, P/N 005053154. Tồn kho: 2
| # | Thời điểm | Array | Slot | Người thay |
|---|---|---|---|---|
| 1 | 08/2024 | DC4 ([[FSG01]] Unity380XT) | 9 | |
| 2 | 08/2024 | BX17 ([[VDC-VNPT]] Unity380) | 8 | |
| 3 | 02/2025 | BX17 | 10 | |
| 4 | 16/10/2025 | BX17 | 7 | Lợi |
| 5 | 11/2026 | BX17 | 0 | Quang + Tín |
| 6 | 30/11/2026 | BX17 | 14 | Lợi + Tín |

- **Mua và dùng:** đã mua 8 ổ: 6 ổ ở đợt 4 (18/06/2024) và 2 ổ ở đợt 5 (đề xuất 14/11/2024). Đã thay 6, còn 2, khớp với tồn kho.
- **Tốc độ hỏng:** 6 ổ trong 28 tháng, tức khoảng 2,6 ổ/năm. Với 2 ổ trong kho thì đủ khoảng 9 tháng.
- **VDC là điểm nóng:**
  - 5 trên 6 lần hỏng nằm ở VDC.
  - Array này có 13 ổ 1.8TB chạy RAID5 [SH Storage Info, 2N]. Như vậy tỉ lệ hỏng khoảng 16%/năm, trong khi HDD enterprise thường chỉ khoảng 1–2%/năm [KTC].
  - Riêng tháng 11/2026 hỏng 2 ổ.
  - 5 lần hỏng ở 5 slot khác nhau. Vậy đây là ổ gốc đang lão hoá, không phải ổ vừa thay lại hỏng.
- **Các array khác:** DC4 hỏng 1 ổ trên 17 ổ. PVB (17 ổ, RAID6, mua 2024) chưa ghi nhận lần nào.

### 2.2 Unity 300 (Duy Tân), ổ 1.8TB 10K, P/N 005051633. Tồn kho: 2 (anh Tín ghi "02 ổ tốt")
| # | Thời điểm | Slot | Ghi chú |
|---|---|---|---|
| 1 | 12/09/2024 | 4 | |
| 2 | 17/12/2024 | 17 | |
| 3 | 17/12/2024 | 22 | |
| 4 | Hỏng 05/03/2025, thay khoảng 27/03/2025 | 12 | Lúc hỏng không có ổ để thay. Ngày 27/03 nhận 4 ổ: thay 1, "gắn thêm 1" |
| 5 | 05/08/2025 | 2 | |
| 6 | 16/04/2026 | 15 | |
| 7 | 13/10/2026 | 18 | Sheet ghi "1 disk mới chưa nhận", chưa rõ nghĩa (#129) |

- **Mua và dùng:**
  - Đợt 4 (06/2024): 2 ổ.
  - 4 ổ nhận ngày 27/03/2025. Sheet ghi "mua đợt 5", nhưng đề xuất 4 ổ nằm ở đợt 6 (05/03/2025).
  - Đợt 7 (đề xuất 01/06/2026, nhận 26/07/2026): 4 ổ.
  - Đề xuất đợt 5 (11/2024) có 1 ổ, nhưng sheet không ghi đã nhận.
  - Đã gắn 8 ổ (7 lần thay và 1 lần "gắn thêm" tháng 03/2025). Sheet không cân tuyệt đối. Tồn kho lấy theo email và sheet: 2 ổ tốt.
- **Tốc độ hỏng:** 7 ổ trong 25 tháng, tức khoảng 3,4 ổ/năm. Với 2 ổ trong kho thì đủ khoảng 7 tháng.
- **Số ổ 1.8TB trong array chưa chốt:**
  - Sheet ghi 11 ổ, RAID5.
  - Unisphere ngày 26/11 đếm được 40 ổ (đủ loại) và pool SAS RAID10 18,69 TiB. Con số này không khớp với 11 ổ [V [[FHN01]]].
  - Vì vậy chưa tính được AFR.
- **Hiện trạng ngày 26/11:** Health OK, 40 ổ đều OK, có vài ổ SAS chưa bind đang làm hot spare [V [[FHN01]]].
- **Thông tin cũ trong vault (đã sửa ngày 03/12):** câu "slot 12 chưa có đĩa thay" là tình trạng ngày 05/03/2025. Slot 12 đã được thay khoảng ngày 27/03/2025.

### 2.3 Các loại ổ khác trong kho SAN (SH, 30/11/2026)
| Loại | P/N | Tồn | Nhận xét |
|---|---|---|---|
| Unity 380, 1.2TB (DC7 / [[FSG02]]) | 005053361 | 4 | Đủ, vì array chỉ có 5 ổ 1.2TB |
| SSD 400GB cho Unity 380 | 005053269 | 2 | **Cả 2 cắm ở DC4 nhưng array "không nhận"**, nên coi như kho có 0 ổ dùng được |
| SSD 400GB cho Unity 300 | 005052254 | 2 | |
| NL-SAS 6TB, sheet ghi "Unity 300 Expansion" | 005053112 | 6 | Mã D3-VS07-6000, chỉ dùng cho Unity 300–600 [WEB]. Không có trong bảng Unity XT [DL] |
| NL-SAS 6TB loại Unity XT | 005053122 / 005053123 | **0** (sheet không có dòng nào) | 4 array Unity 380 có tổng 42 ổ 6TB chạy RAID6: VDC 9, DC4 10, DC7 15, PVB 8 [SH Storage Info] |

## 3. Đối chiếu P/N với bảng tương thích Dell (DL)
Đầu tài liệu, Dell ghi: Unity và Unity XT dùng P/N ổ và mã đặt hàng riêng; hiện không hỗ trợ dùng DAE hay ổ của dòng Unity trong array Unity XT.

| P/N | Model | Khay | Array được hỗ trợ | OE tối thiểu | Nguồn | Kết luận |
|---|---|---|---|---|---|---|
| 005053154 | D4-2S10-1800 (1.8TB 10K, 12Gb SAS) | 25-slot | Unity 380 (dòng XT) | 5.0.0.0.5.116 | DL | ✅ Đúng cho Unity 380. Đã thay 6 lần ở VDC và DC4, array đều nhận |
| 005053155, 005053362, 005053365 | Cùng hàng 1.8TB với 005053154. Hàng này gồm 2 model: D4-2S10-1800 (25-slot) và D4-D2S10-1800 (80-slot) | Bản trích không cho thấy mã nào thuộc khay nào | — | — | DL | Sheet ghi ổ đang chạy ở VDC là 005053362 ("6Gb/s"), ở PVB là 005053365 → **cần đọc trên Unisphere**. Khi mua, không lấy model khay 80-slot (D4-D2S10-1800) |
| 005051633 (cùng model với 005051636) | D3-2S10-1800 (1.8TB 10K, 12Gb SAS, 2.5") | 25-slot | Unity 300/400/500/600 | — | WEB. Không có trong bảng XT [DL] | ✅ Đúng cho Unity 300. Không dùng được cho Unity 380 |
| 005053361 | D4-2S10-1200 | 25-slot | Unity 380–880 | 5.0.0.0.5.116 | DL | ✅ |
| 005053269, 005054157 | D4-2SFX-400 / D4FC-2SFX-400 (SAS Flash 2) | 25-slot | Unity 380–880 | 5.0.0.0.5.116 | DL | P/N hợp lệ. 2 ổ "không nhận" ở DC4 nhiều khả năng do chính ổ (hàng không chuẩn hoặc firmware) → đổi trả |
| 005053122, 005053123 | D4-VS07-6000 (6TB NL-SAS) | 15-slot 3.5" | Unity 380–880 | (chưa trích) | DL | Đây là mã cần có để làm spare NL-SAS cho các Unity 380 |
| 005053112 | D3-VS07-6000 | 15-slot 3.5" | Unity 300–600 | — | WEB. Không có trong bảng XT [DL] | Chỉ dùng cho Unity 300. 005053118 (sheet ghi là NL-SAS của Unity300) cũng không có trong bảng XT |

## 4. Cách tính số lượng
- **Nguyên tắc:**
  - Luôn giữ ít nhất 2 ổ mỗi loại.
  - Mỗi lần mua đủ dùng khoảng 1,5–3 năm, vì linh kiện EMC ngày càng hiếm (R-011).
  - Xem lại sau mỗi 6 tháng.
- **Vì sao giữ 2 ổ là đủ cho thời gian chờ hàng:**
  - Với 2,6–3,4 ổ hỏng/năm, trong khoảng 8 tuần chờ hàng trung bình chỉ hỏng 0,4–0,5 ổ.
  - Theo phân bố Poisson, xác suất hỏng không quá 2 ổ trong 8 tuần là khoảng 98–99% [SL].
  - Tháng 11/2026 VDC hỏng 2 ổ liền nhau; mức 2 ổ vẫn đủ cho trường hợp này.

| Loại | Tồn 30/11 | Hỏng/năm | Đề nghị mua | Tồn sau khi mua | Đủ dùng khoảng |
|---|---|---|---|---|---|
| Unity 380 1.8TB (005053154) | 2 | 2,6 | **6** (tối thiểu 4) | 8 (hoặc 6) | 3 năm (hoặc 2,3 năm) |
| Unity 300 1.8TB (005051633) | 2 | 3,4 | **4** (6 nếu Duy Tân chạy thêm hơn 2 năm) | 6 (hoặc 8) | 1,8 năm (hoặc 2,4 năm) |
| Unity XT NL-SAS 6TB (005053122) | 0 | Chưa ghi nhận hỏng | **1–2**, sau khi kiểm 6 ổ 005053112 | 1–2 | — |

- **Vì sao Unity 380 lấy 6 ổ:**
  - Một kho dùng chung cho 2–3 array (30–47 ổ 1.8TB).
  - VDC đang hỏng nhanh, riêng tháng 11 hỏng 2 ổ.
  - Mua một lần, cùng một lô tốt. Nhờ vậy tránh phải tìm hàng nhiều lần giữa các mã dễ nhầm (25-slot và 80-slot).
- **Vì sao Unity 300 chỉ 4 ổ:**
  - Các trang tra cứu EOL ghi Unity 300 hết hỗ trợ (EOSL) ngày 31/07/2026; một trang ghi 2025 [WEB]. Chưa đối chiếu với file chính thức của Dell (KB 000208328).
  - Ổ D3 không dùng lại được cho Unity XT [DL].
  - VTB có lộ trình chuyển từ Duy Tân sang PVB. Nhưng hiện PVB còn thiếu tài nguyên: cần khoảng 4,9 lần RAM và 6,9 lần SAN so với phần đang trống ([[2026-12-03-resource-HN-DuyTan-PVB]]). Vì vậy Unity 300 nhiều khả năng còn chạy ít nhất 12–18 tháng. 6 ổ đủ khoảng 21 tháng là vừa.
  - Báo giá Managed Service của FPT (07/10/2026, đang đàm phán) có Duy Tân. Nếu gói này gồm thay linh kiện thì ổ cho Unity 300 có thể lấy từ FPT (#133).
- **Giá tham khảo** (chỉ để soát báo giá) [WEB]: 005051633 trên các trang refurb quốc tế khoảng 156–316 USD/ổ. Báo giá trong nước sẽ khác vì có thuế, VAT và bảo hành.

## 5. Sai lệch và điểm cần làm rõ
| # | Vấn đề | Bằng chứng | Hỏi ai |
|---|---|---|---|
| 1 | "4 ổ + 2 ổ dự phòng" là tổng 6 hay 4 ổ? Cất ở kho nào? | EM | anh Tín (#128) |
| 2 | Ngày 13/10/2026 sheet ghi "1 disk mới chưa nhận". Array không nhận ổ, hay nhà cung cấp chưa giao? Nếu array không nhận thì ổ thuộc lô đợt 7 (nhận 26/07) và phải đổi trả | SH | anh Tín / Tú (#129) |
| 3 | Tab View (05/03/2025) ghi 6 ổ NL-SAS 005053112 (loại D3) là "Unity Expansion 380". Kho không có ổ 6TB loại XT | SH, DL, WEB | anh Tín (#130) |
| 4 | Sheet ghi P/N ổ 1.8TB: VDC 005053362 "6Gb/s", DC4 005053154, PVB 005053365. Trong khi đó, spare 005053154 đã cắm chạy ở VDC 5 lần | SH, DL | Đăng đọc Unisphere (#131) |
| 5 | 2 SSD 005053269 cắm ở DC4 (FAST Cache FSG01) nhưng array "không nhận" | SH, [[FSG01]] | anh Tín (#132) |
| 6 | Unity 300: sheet ghi 11×1.8TB, RAID5; Unisphere 26/11 ghi 40 ổ, cả pool SAS lẫn NL-SAS đều RAID10 | SH, V | Sửa lại sheet |
| 7 | Vault ghi "slot 12 chưa có đĩa thay" (R-003, [[FHN01]], [[BaseBS-Infra-Master-Overview]]) | SH | Đã sửa ngày 03/12 |
| 8 | Gói Managed Service của FPT có gồm thay linh kiện SAN không? | V [[FDC-FPT]] | anh Phong (#133) |

## 6. Rủi ro kỹ thuật (không chặn việc mua)
- **VDC Unity380 (R-046, mới):**
  - Nhóm ổ 1.8TB chạy RAID5 (13 ổ) [SH] và đang hỏng nhanh.
  - Nếu ổ thứ hai trong cùng RAID group hỏng trước khi rebuild xong thì mất cả pool chứa nhóm đó.
  - VDC có Datastore1 (84%), Datastore2, Cust_LUN-01 và Infra_LUN-01 trên Unity380. Chưa xác minh LUN nào nằm ở pool nào.
  - Backup chỉ nằm cùng site (R-008).
  - Cần kiểm tra:
    - Sau lần thay ngày 30/11, array còn hot spare cho ổ 1.8TB không, và rebuild đã xong chưa.
    - Cấu hình RAID group thực tế.
    - Event của ổ và LCC, nhiệt độ rack BX17.
  - Dài hạn: chuyển tier SAS sang RAID6 hoặc thay array.
- **Unity 300 Duy Tân:**
  - Theo các trang tra cứu, array đã quá EOSL. Ổ hỏng khoảng 3,4 ổ/năm.
  - Array chứa dữ liệu VTB, các datastore đã dùng 86–91%.
  - Hiện vẫn còn hot spare (Unisphere 26/11).
  - Cần đưa vào lộ trình thay hoặc chuyển (R-011).
- **PVB Unity380 (mua 2024):**
  - Kiểm tra bảo hành Dell theo S/N CRK00240415710.
  - Nếu còn bảo hành thì ổ hỏng xử lý qua RMA, không cần tính PVB vào kho tự mua.

## 7. Lệnh đọc (read-only) để chốt trước khi đặt hàng
Đăng tự xác thực, không ghi mật khẩu vào lệnh. Cũng có thể đọc qua Unisphere hoặc REST GET như lần rà [[FHN01]] ngày 26/11.

Array cần đọc: VDC 10.169.110.10, FSG01 10.0.4.10, FHN02 10.199.110.9, FHN01 10.179.110.9.

```
uemcli -d <IP_mgmt> -u <user> /sys/soft/ver show               # OE; Unity 380 cần >= 5.0.0.0.5.116 để dùng 005053154
uemcli -d <IP_mgmt> -u <user> /env/dae show -detail            # loại enclosure (25-slot 2.5", 15-slot 3.5")
uemcli -d <IP_mgmt> -u <user> /env/disk show -detail           # slot, health, P/N, firmware, thuộc pool nào / chưa bind (hot spare)
uemcli -d <IP_mgmt> -u <user> /stor/config/pool show -detail   # loại RAID, số ổ mỗi tier
```

## 8. Nháp email trả lời anh Phong (Đăng tự gửi)
> Dear anh Phong,
>
> Em đã review đề xuất của Tín. Em đối chiếu với file "NoiBo2-Infra Device Status" (tab DiskSpared, cập nhật 30/11) và bảng tương thích ổ đĩa Unity XT của Dell (bản 06/2026).
>
> **1. Nhu cầu: đồng ý, cần mua sớm.**
> - Unity 380, ổ 1.8TB: từ 08/2024 đến nay hỏng 6 ổ. Trong đó 5 ổ ở VDC (BX17), riêng tháng 11 hỏng 2 ổ. Kho còn 2.
> - Unity 300 Duy Tân, ổ 1.8TB: từ 09/2024 đến nay hỏng 7 ổ. Kho còn 2.
> - Với tốc độ này, 2 ổ chỉ đủ dùng khoảng 7–9 tháng, trong khi đợt mua trước mất khoảng 8 tuần mới nhận hàng.
>
> **2. P/N: đúng loại.**
> - 005053154 (model D4-2S10-1800) có trong bảng tương thích của Dell cho Unity 380.
> - 005051633 (model D3-2S10-1800) là ổ của dòng Unity 300.
> - Dell không hỗ trợ dùng ổ của dòng Unity 300 cho Unity 380, nên 2 loại này không dùng chéo được.
>
> **3. Số lượng.** Nhờ Tín ghi rõ "4 ổ + 2 ổ dự phòng" là tổng 6 ổ hay 4 ổ cho mỗi loại. Em đề xuất:
> - Unity 380: 6 ổ (tối thiểu 4). Kho này dùng chung cho VDC và FPT DC4 (khoảng 30 ổ 1.8TB), có thể cả PVB.
> - Unity 300: 4 ổ; sau khi mua kho còn 6 ổ, đủ khoảng 1,5–2 năm. Theo các trang tra cứu EOL, Unity 300 đã hết hỗ trợ của hãng từ 07/2026. Ổ của nó cũng không dùng lại được khi thay array, nên chưa cần mua dư.
> - Thêm 1–2 ổ NL-SAS 6TB loại Unity XT (P/N 005053122) cho các Unity 380. Hiện 6 ổ 6TB trong kho ghi P/N 005053112, là loại của Unity 300. Nhờ Tín kiểm tra lại nhãn trước khi chốt.
>
> **4. Điều kiện mua** (nhờ chị Hạnh ghi vào yêu cầu báo giá):
> - Đúng P/N và model ở trên.
> - Ổ EMC chính hãng (firmware và khay EMC), không lấy hàng "compatible".
> - Bảo hành tối thiểu 12 tháng; nếu array không nhận ổ thì nhà cung cấp phải đổi.
>
> Lý do: trước đây có 2 SSD (P/N 005053269) cắm ở DC4 mà array không nhận. Khi nhận hàng, bên em sẽ kiểm tra từng ổ trước khi nhập kho.
>
> **5. Phía kỹ thuật**, em kiểm tra song song, không ảnh hưởng việc mua:
> - P/N, firmware và hot spare thực tế trên từng array.
> - Bảo hành Dell của Unity 380 PVB (mua 2024).
> - Nguyên nhân VDC hỏng ổ dồn dập. Array này chạy RAID 5, nên rủi ro mất dữ liệu cao hơn các site khác.
>
> Thanks anh,
> Đăng

## 9. Việc còn mở
- [ ] Anh Tín ghi rõ "4 + 2" và nơi cất (#128).
- [ ] Đọc Unisphere 4 array Unity: P/N, firmware, hot spare, RAID, OE. Kiểm tra bảo hành Dell của PVB (#131).
- [ ] Làm rõ "1 disk mới chưa nhận" ngày 13/10 và 2 SSD không nhận (#129, #132).
- [ ] Kiểm tra nhãn 6 ổ NL-SAS 005053112 (#130).
- [ ] VDC: kiểm tra RAID5, hot spare và nguyên nhân hỏng dồn dập (R-046).
- [ ] Hỏi gói Managed Service của FPT có gồm linh kiện không (#133).
- [ ] Sau khi nhận hàng: ghi S/N và firmware vào sheet; kiểm tra ổ qua CR.

## Lịch sử
- 2026-12-03: tạo note (agent chính làm theo vai infra-sentinel). Đọc email, sheet và bảng Dell. Sửa thông tin cũ về slot 12 trong vault.
- 2026-12-03: theo yêu cầu của Đăng, tạo nháp Gmail reply-all trong thread với nội dung mục 8, có chữ ký Gmail. To: anh Phong; CC: anh Tín, chị Hạnh, Linh, anh Thanh. Đã kiểm tra: nhãn DRAFT, đúng thread, **chưa gửi**.
- 2026-12-03 17:12: Đăng gửi email review (sửa số lượng thành 6 + 6). Sau đó Đăng xác nhận gửi nhầm: **mỗi loại mua 4 ổ, không mua dư**. Đã tạo nháp Gmail đính chính trong thread (cùng người nhận), chưa gửi.
