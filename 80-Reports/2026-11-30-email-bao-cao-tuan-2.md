---
type: report
status: draft
updated: 2026-11-30
tags: [report, email, weekly, management, basebs]
---
# Email báo cáo tuần 2 (nháp, Đăng tự gửi)

- **To:** anh Phong (phongth@basebs.com) · **Cc:** anh Thanh (thanhnc@basebs.com), giống email tuần 1 (22/11).
- **Đính kèm:** `80-Reports/2026-11-30-bao-cao-GD1/BaseBS_Infra_BaoCao_GiamDoc_2026-11-30.xlsx`. Không kèm bản kỹ thuật (còn mục nâng cấp / mua sắm).
- **Nguồn:** email tuần 1 (22/11) và phản hồi anh Phong (23/11); email AIQC 1.0.1 (anh Kiệt, anh Phong, 30/11); [[2026-11-30-tien-do-review-infra]]; handover 30/11; bản giám đốc 30/11.
- **Cần Đăng kiểm tra trước khi gửi:** handover trên Drive (I1.4) vẫn ghi "sổ 35 rủi ro", bản giám đốc là 32; R-007 ghi đã đổi mật khẩu nhưng [[open-questions]] #10 còn Mở.

**Tiêu đề:** Cập nhật tiến độ tuần 2 và kết quả rà soát hạ tầng GĐ1 – Infrastructure, Cisco Contact Center & SI

Dear anh Phong,

Em xin cập nhật tiến độ tuần 2 (23/11 – 29/11), kết quả Giai đoạn 1 (rà soát hiện trạng) và kế hoạch tiếp theo đối với 3 mảng Infrastructure, Cisco Contact Center và SI như sau.

Báo cáo GĐ1 em hoàn thành ngày 30/11, trễ 3 ngày so với mốc 27/11. Trong tuần có thêm một số việc phát sinh ngoài kế hoạch, em liệt kê trong từng mục bên dưới.

1. Infrastructure

Kết quả rà soát GĐ1:
- Đã rà thực tế 6/7 vCenter (31 host ESXi, 796 máy ảo) tại 5 DC; network VDC, FHN01, FHN02; storage và phần cứng FHN01. Phần còn lại (network và storage array FSG01 / FSG02 / VDC, vCenter LAB, Cloud) chuyển sang GĐ2, hạn 18/12.
- Xây dựng bộ tài liệu hạ tầng tập trung theo cấu hình thực tế, đối chiếu với tài liệu bàn giao: tổng quan 5 DC, bảng IP, 7 khách hàng; ghi nhận 46 điểm sai lệch / cần xác minh.
- Lập sổ rủi ro có hướng xử lý, trạng thái và thời gian dự kiến (chi tiết trong file đính kèm).

Các điểm chính cần lưu ý:
- Khả năng tự phục hồi thấp: 4/6 vCenter không có HA hoạt động. Sự cố 11–12/11 cho thấy khi host lỗi, máy ảo nằm tắt tới khi có người bật tay.
- Lưu trữ sắp đầy ở 3/5 DC (FHN01, FHN02 91%; FPTDC 88%); ghi âm VietinBank 92–94%. Khoảng 24 TB máy ảo đang tắt có thể thu hồi nếu chủ ứng dụng xác nhận.
- DB CRM v4 VietinBank sắp đầy ổ (chạm 80% khoảng 09–13/12): em sẽ xử lý trên storage sẵn có trước 08/12.
- 14/31 host ESXi lệch giờ (tới khoảng 8 giờ), gồm 2 host tổng đài PCCE3 VietinBank (chậm 19–25 phút). Em đã lập change request.
- Backup chỉ lưu cùng site, chưa có bằng chứng test restore; giám sát và log tập trung chưa đầy đủ.

Việc đã xử lý / phát sinh trong tuần:
- Cách ly 12 file chứa mật khẩu khỏi kho tài liệu và đổi mật khẩu (24/11).
- Dựng lại timeline sự cố 11/11 tại FPTDC: đính chính host bị ảnh hưởng, phát hiện SG02 cũng khởi động lại đêm 12/11. Đang thu thêm log FC switch, storage, CIMC và ticket DC FPT để chốt RCA (dự kiến 11/12).
- Đánh giá phương án HA uCRM v5 VietinBank giữa Duy Tân và PVB, đo băng thông App – DB. Theo chốt ngày 30/11 không thuê kênh Metro, mô hình đề xuất (HA tại Duy Tân, DR ở PVB) dùng kết nối hiện có.
- Soạn 2 change request NTP cho SMB và PCCE3 VietinBank, chờ duyệt và cửa sổ bảo trì.
- Kiểm tra rule VPN dev → DB LAB: FortiGate VDC đã cho qua, đang kiểm tra tiếp firewall SMB / LAB.
- Chuẩn hóa công cụ truy cập: file kết nối 190 thiết bị (SSH / RDP) theo site, không lưu mật khẩu trong file.

Kế hoạch 2 tuần tới (đến 11/12):
- Sửa NTP: SMB 04/12; PCCE3 VietinBank và các site còn lại 11/12.
- Bật HA SG02; dọn ổ đĩa máy ảo đầy; tách / mở rộng disk DB CRM v4 VietinBank trước 08/12.
- Chốt RCA sự cố 11/11; rà thực tế toàn bộ backup; sửa uplink dự phòng PCCE1; chốt mô hình HA uCRM v5.
Đến 25/12 (hết GĐ2): bật HA FPTDC, FHN01; test restore; audit firewall; danh mục chứng chỉ; chuẩn hóa monitoring; hoàn thiện CMDB, runbook và roadmap chuyển Duy Tân → PVB.

Cần anh hỗ trợ / quyết định:
1. Duyệt cửa sổ bảo trì: SMB trong tuần này; PCCE3 VietinBank tuần 07–11/12 (khung ít cuộc gọi, không trùng go-live uCRM v5), có thông báo khách hàng.
2. Chủ ứng dụng xác nhận danh sách máy ảo đang tắt (khoảng 24 TB) để thu hồi, trước 11/12.
3. Chốt phạm vi roadmap chuyển Duy Tân → PVB, trước 11/12.

2. Cisco Contact Center
- Triển khai AICC Heineken bản 1.0.11 (từ 1.0.8) cùng Lợi ngày 27/11; anh Khôi đã chạy 20 test case (28/11), hệ thống sẵn sàng pilot 01/12. Còn tham số media_timeout / sip_profiles chờ anh Kiệt.
- Đánh giá ảnh hưởng tầng PCCE3 cho change request NTP VietinBank.
- Phát hiện CUCM Publisher nhóm B tại VDC chạy CPU khoảng 100%, em sẽ điều tra qua RTMT trước 11/12. Ngoài ra còn snapshot CUCM từ 2021 ở FHN01 cần xóa trong cửa sổ bảo trì, và host .47 (PCCE3-B) lỗi quạt từ 12/2024.
- Tiếp tục tham gia các case tổng đài VietinBank cùng team.

3. System Integration (SI)
- Eximbank: đến 26/11, UAT đã cấu hình 2.661 / 3.035 hạng mục (88%), CTI phía Base xong; đang làm Consolidated view, popup call, tích hợp Core / IC-IBOX; chờ môi trường Production.
- Vietbank: chờ khách hàng hoàn tất quét bảo mật source để deploy; ngày 27/11 Vietbank đang xem xét bỏ iBOX, tích hợp trực tiếp qua CRM v5.
- Labtest: đã deploy BVBank web portal FE 1.0.15 (26/11). GitLab CI lỗi nên em deploy tay, cần sửa lại template CI.
- AIQC 1.0.1: đã nhận tài liệu sizing, hướng dẫn triển khai và test case từ anh Kiệt (30/11). Em sẽ review và triển khai trên labtest trước như anh chỉ đạo.
- Lab end-to-end uCRM: chưa bắt đầu.
- Nhân sự: đang phỏng vấn tuyển 01 kỹ sư SI khu vực Hà Nội.

Em gửi kèm báo cáo hiện trạng hạ tầng GĐ1 (rủi ro chính, hướng xử lý, trạng thái và thời gian dự kiến). File Timeline / handover em đã cập nhật đến 30/11, vẫn ở link cũ:
BaseBS_Infra_Handover_DangTP: https://docs.google.com/spreadsheets/d/1m6G91rnCZB_4t2ybcv19gTQkl_NNbE15/edit?usp=sharing&ouid=107534786760064631830&rtpof=true&sd=true

Thời gian trong báo cáo là dự kiến; em sẽ cập nhật nếu có thay đổi.

Best regards,
Em Đăng
