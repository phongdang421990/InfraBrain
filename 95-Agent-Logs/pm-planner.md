---
type: agent-log
agent: pm-planner
updated: 2026-12-03
tags: [agent-log]
---
# Nhật ký pm-planner

| Ngày | Task | File đã đọc | File đã ghi | Kết quả / việc còn mở |
|---|---|---|---|---|
| 2026-11-25 | (ghi bù) Định hướng chuyển toàn bộ VTB từ Duy Tân sang PVB — cần roadmap và họp liên team | [[VietinBank]], 70-Designs | — | Chưa có roadmap; việc đầu tiên của pm-planner |
| 2026-11-26 | (ghi bù) Tuyển kỹ sư SI — đang phỏng vấn | — | — | Chưa có JD/phiếu chấm trong vault |
| 2026-11-30 | Tổng hợp tiến độ review hạ tầng BaseBS (đã xong / chưa xong / cần quyết) làm đầu vào báo cáo quản lý | [[risk-register]], [[open-questions]], [[BaseBS-Infra-Master-Overview]], [[2026-11-24-vsphere-health-VDC]], [[2026-11-25-vsphere-health-FSG-FHN]], 20-Sites/*, [[2026-11-11-FPTDC-host186-LUN-loss]], 50-Changes/*, 95-Agent-Logs/*, email Duy Tân–PVB 18–25/11 | [[2026-11-30-tien-do-review-infra]] | Draft. Mở: Đăng soạn / gửi báo cáo; chốt R-007 với OQ #10 |
| 2026-11-30 | Lập 2 file Excel báo cáo hạ tầng (bản kỹ thuật 15 sheet, bản giám đốc 5 sheet); cập nhật sheet handover (GĐ1 xong 30/11, trễ 3 ngày so với mốc 27/11) và tải bản mới lên Drive (giữ nguyên link); bỏ đề xuất thuê Metro theo quyết định của sếp | [[risk-register]], [[open-questions]], [[BaseBS-Infra-Master-Overview]], [[2026-11-30-tien-do-review-infra]], 20-Sites/*, 50-Changes/*, 70-Designs/*, 95-Agent-Logs/*, handover Drive (bản 22/11), email SI / CC 13–30/11 | 80-Reports/2026-11-30-bao-cao-GD1/*.xlsx; Drive `BaseBS_Infra_Handover_DangTP.xlsx` (phiên bản 30/11 10:53); cập nhật [[2026-11-30-tien-do-review-infra]] | Thời gian dự kiến là đề xuất, chờ Đăng chốt trước khi gửi; R-007 ghi đã đổi mật khẩu 24/11 nhưng câu hỏi #10 vẫn Mở |
| 2026-11-30 | Viết lại báo cáo giám đốc: tạm bỏ nâng cấp / mua sắm; network + hạ tầng = Team Infra, bỏ cột phụ trách / nhóm | bản giám đốc 10:46, [[risk-register]] | 80-Reports/2026-11-30-bao-cao-GD1/BaseBS_Infra_BaoCao_GiamDoc_2026-11-30.xlsx (14 hạng mục, 3 việc cần quyết, 32 rủi ro); [[2026-11-30-tien-do-review-infra]] | Bản kỹ thuật chưa đổi (vẫn có mục nâng cấp / mua sắm và cột phụ trách) |
| 2026-11-30 | Soạn nháp email báo cáo tuần 2 (To anh Phong, Cc anh Thanh) | email tuần 1 (22/11) + phản hồi 23/11, email AIQC 30/11, handover 30/11, bản giám đốc 30/11 | [[2026-11-30-email-bao-cao-tuan-2]] | Nháp, Đăng tự gửi; không kèm bản kỹ thuật; handover I1.4 còn ghi 35 rủi ro |
| 2026-12-03 | Báo cáo tài nguyên 2 site HN (Duy Tân, PVB) cho anh Thanh, theo câu hỏi anh Phong chuyển trên Teams | Số live 03/12 của infra-sentinel, [[2026-11-30-email-bao-cao-tuan-2]] (văn phong bản giám đốc 30/11), [[VietinBank]], [[BaseBS-Infra-Master-Overview]], [[risk-register]] | [[2026-12-03-resource-HN-DuyTan-PVB]] (bản kỹ thuật, §7 nháp Teams); Claude Doc [Tài nguyên hạ tầng 2 site Hà Nội: Duy Tân và PVB](https://claude.ai/artifact/1FY7gsHj79MHB3qJwbKWtm) | Doc 6 mục, số đã đối chiếu với script và report. Theo hướng bản giám đốc 30/11: không đề xuất mua sắm, chỉ nêu hướng xử lý không tốn chi phí. Chưa gửi, Đăng tự gửi. Còn mở: chốt #123 với anh Quang; nếu anh Tín đổi cấu hình 4 VM mới thì sửa bảng trong doc |
| 2026-12-06 | Phân tích email HDSS CU Avaya → IPT Cisco (CUCM HCM) + E1→SIP | Gmail: "Nội bộ - Triển khai HDSS CU chuyển đổi qua IPT Cisco", "Thông tin hạ tầng E1 tại FPT DC - HDSS"; [[HD-SAISON]], [[FSG01]] | 80-Reports/2026-12-06-HDSS-CU-Avaya-sang-IPT-Cisco.md | Mở: retention 1y vs 5y, sizing 1TB, lỗi portal recording, ghi âm cũ Avaya, E1→SIP 15/12 |
