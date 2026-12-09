---
type: report
status: draft
updated: 2026-12-09
tags: [report, wfm, vietinbank, uat, fhn01]
---
# Báo cáo tổng hợp: triển khai AI-WFM UAT cho VietinBank

Khách hàng: [[VietinBank]] · Site: [[FHN01]] (Duy Tân) · Hệ thống: [[WFM]] · Nguồn: [[2026-12-03-wfm-uat-vtb]] (CR-WFM-VM), [[2026-12-04-wfm-uat-vtb-app]] (CR-WFM-APP), [[open-questions]] #134–#149 · Số liệu tính đến 08/12/2026 23:28.

## 1. Tóm tắt
- **Yêu cầu:** anh Phong gửi email ngày 02/12: triển khai WFM trên môi trường UAT VTB. Đăng nhận việc ngày 03/12.
- **Hiện trạng:** WFM UAT đã chạy và nối với PCCE UAT.
  - Dữ liệu cuộc gọi từ HDS đã vào WFM: lấy từ 01/01/2026, lần quét đầu được 24.611 bản ghi. Sau đó quét tự động mỗi 15 phút. Đối soát mẫu khớp 100%.
  - Trạng thái agent từ Finesse đã vào WFM theo thời gian thực.
  - 31 user của team UCRMV4 đã được đưa vào WFM.
- **Chưa xong:** chưa xếp được lịch làm việc, nên chưa kiểm được màn Tuân thủ. Lý do là lỗi của ứng dụng: ca tạo trên giao diện bị lưu ở trạng thái "không dùng" và không có chỗ nào để bật. Cần dev xử lý (xem §5).
- **Ảnh hưởng tới hệ thống khác:** không có. VM mới nằm trong VLAN UAT, chỉ nối PCCE UAT, không nối PCCE3 PROD.

## 2. Hạ tầng đã dựng
| Hạng mục | Giá trị |
|---|---|
| VM | `uat-wfm`, 172.31.245.120/24, VLAN 245 `PCCE3_UAT` |
| Vị trí | Host ESXi 10.179.110.26, datastore local `SvrApp.06-Local.01` (SSD RAID1) |
| Cấu hình | 8 vCPU, 32 GB RAM, đĩa OS 80 GB và đĩa data 200 GB (thin). Shares Low để ưu tiên các VM PROD cùng host |
| OS | Ubuntu Server 24.04 LTS, Docker Engine và Compose |
| Mô hình | Standalone, đúng khuyến nghị cho UAT trong tài liệu sizing: HAProxy (TLS), FE (nginx), API và worker (.NET 10), PostgreSQL 16, Redis 7, đều chạy container |
| Phiên bản | Chưa có tag phát hành, nên ghim theo commit: BE `c0922c44`, FE `39542d31`, DB `c71fbec3`. Image dựng ngay trên VM từ source, có label commit |
| Truy cập | `https://uat-wfm.pcce3uat.com`. Chứng chỉ do CA UAT `pcce3uat-UAT-AD-CA` cấp; có bản ghi A/PTR trên DNS AD UAT |
| Sao lưu | `pg_dump` hằng ngày lúc 01:30 vào `/data/backup/wfm`. Bản sao lưu đang nằm cùng VM, chưa có bản ngoài host (#120) |
| Kết nối | HDS `172.31.245.53` (SQL, login chỉ đọc `wfmuser2`); Finesse `172.31.245.56` (REST 8445, XMPP TLS 5223). Cùng VLAN, không đi qua FortiGate |

## 3. Tiến độ
| Ngày | Việc | Kết quả |
|---|---|---|
| 03/12 | Kiểm tài nguyên, chọn host .26; dựng VM, cài Ubuntu và Docker (CR-WFM-VM) | Đạt |
| 04/12 | Review tài liệu triển khai của dev, soạn CR và kiểm chéo (sửa 24 mục trước khi chạy); pha P: thư mục, secret, PostgreSQL, Redis, HAProxy | Đạt |
| 05/12 | Dựng image từ source; đối chiếu CA UAT; pha A: tạo DB, migrate, chạy API/FE, đăng nhập root, bật sao lưu, thử reboot | Đạt. Pha A xong 14:23. Sửa tại chỗ 1 lỗi script cấu hình FE của dev (#148) |
| 06/12 | Cấp chứng chỉ chính thức từ CA UAT, tạo bản ghi DNS | Đạt |
| 08/12 sáng | Tạo tenant `VTB UAT` (dùng thử, 50 agent, hạn tới 06/2027); tạo SQL login chỉ đọc trên HDS; bật quét dữ liệu | Đạt |
| 08/12 chiều | Đối chiếu với CUIC; tạo supervisor Finesse; bật nhận trạng thái agent; cấu hình kết nối Finesse | Đạt |
| 08/12 tối | Tra luồng số test inbound, đưa team UCRMV4 (31 user) vào WFM, đổi tài khoản kết nối sang supervisor `80090` của team | Đạt |
| 08/12 tối | Cấu hình Tuân thủ (hoạt động, nhóm trạng thái theo reason code, quy tắc, bảng ánh xạ); tạo ca hành chính 08:00–17:00; thử xếp lịch | Tuân thủ cấu hình xong; **xếp lịch bị chặn** (§5) |

Mọi thay đổi đều đi theo change request, Đăng duyệt từng pha. Mỗi bước có lệnh, rollback và kết quả kiểm ghi trong CR.

## 4. Chức năng đã kiểm
| Chức năng | Trạng thái | Bằng chứng |
|---|---|---|
| Truy cập web qua HTTPS, đăng nhập root và tenant | Đạt | Health `200`, chứng chỉ hợp lệ theo CA UAT |
| Tự lên lại sau reboot VM | Đạt | Thử ngày 05/12, cả 5 container tự chạy, 0 lỗi |
| Quét dữ liệu cuộc gọi từ HDS | Đạt | Lần quét đầu 24.611 bản ghi, 0 trùng; chạy định kỳ 15 phút |
| Đối chiếu số liệu | Đạt | Đối soát 03/12 13:30–15:30: 26/26 cuộc gọi khớp, 0 thiếu, 0 lệch. So theo hàng đợi với CUIC chưa làm được vì tenant chưa khai hàng đợi |
| Nhận trạng thái agent từ Finesse | Đạt | Kết nối thành công 22:54 qua `80090`; nhận được sự kiện Not Ready/Logout của agent UCRMV4 |
| Người dùng | Đạt | 31/31 user UCRMV4 (1 supervisor, 30 agent), máy lẻ = Login ID Finesse |
| Màn Tuân thủ | **Chưa kiểm** | Cần có lịch làm việc; đang bị chặn bởi lỗi ca (§5) |

## 5. Vấn đề phát hiện (cần dev WFM)
1. **Chặn UAT: không xếp được lịch.**
   - Ca tạo ở Cài đặt › Ca luôn được lưu `IsActive=false`. Form không có ô nào để bật.
   - Lưới Lịch làm việc chỉ nhận ca đang dùng, nên báo "Không có ca hoặc ngày nghỉ nào có tên tắt này".
   - Lưu nhiều lần còn sinh thêm các biến thể ca không tên.
2. Script cấu hình FE `40-wfm-runtime-env.sh` không chạy được trên image nginx alpine (#148). Đã sửa tạm bằng một file mount ngoài, chờ dev sửa gốc.
3. Trang đăng nhập root gọi sai đường dẫn API, trả 502 kèm stack trace trong log (#149).
4. Form tenant lưu ngày hết hạn lệch 1 ngày: chọn 30/06/2027 nhưng lưu thành 29/06/2027, nghi do đổi múi giờ.
5. Mẫu HAProxy trong tài liệu thiếu luật cho `/health`. Chép y nguyên thì kiểm health luôn "đạt" giả (#140). Bản UAT đã làm đúng.
6. Khoá DataProtection nằm trong container, mất khi tạo lại container (#147). Cần dev hướng dẫn cách lưu ra ngoài, nhất là cho PROD.
7. Gitleaks báo có secret trong source BE (#145). Image chỉ nằm trên VM UAT. Chờ dev xác nhận và thu hồi nếu là secret thật.
8. Chưa có tag phát hành: UAT đang ghim theo commit. Khi dev gắn tag thì phải so lại.

## 6. Rủi ro và việc còn mở
| Việc | Phụ trách | Ghi chú |
|---|---|---|
| Sửa lỗi ca `IsActive` (§5.1), rồi xếp lịch 31 user, công bố lịch, kiểm Tuân thủ | Dev WFM, sau đó BaseBS | Phương án tạm: change riêng bật cờ qua API hoặc DB, nếu Đăng duyệt |
| **Thu hồi chứng chỉ cấp nhầm** cho `Administrator@pcce3uat.com` (06/12). Khoá riêng của nó đang là khoá TLS của WFM | BaseBS (admin CA UAT) | Rủi ro bảo mật trong domain UAT; đã quyết làm sau, cần change riêng |
| Kiểm số test `2873020208` có đúng vào DN của script `Callflow_TestCTI` không (có thể VGW cắt thành DN khác) | Đăng, 09/12 | Ảnh hưởng tới kịch bản test inbound |
| Khai báo hàng đợi trong tenant (gán PQ VTB) để so số theo hàng đợi với CUIC | BaseBS | Cần chốt danh sách PQ của VTB |
| Cấp tài khoản WFM cho agent (mật khẩu tạm của 31 user) | Đăng / team PCCE | WFM chỉ hiện mật khẩu tạm 1 lần |
| Báo team PCCE: có thêm SQL login `wfmuser2` và supervisor `svc_wfm_sup` trên PCCE UAT | Đăng | `svc_wfm_sup` không còn dùng cho kết nối, quyết giữ hay khoá |
| Kết nối HDS đang bỏ qua kiểm chứng chỉ SQL (`TrustServerCertificate`) | Team PCCE | Cách đúng: cấp chứng chỉ CA UAT cho SQL Server HDS (cần restart SQL) |
| Sao lưu ngoài host; thử restore | BaseBS | Bản sao lưu đang nằm cùng VM (#120) |
| Dọn sau 7 ngày chạy ổn: snapshot S0/S1, thư mục build, image build, chứng chỉ tạm | BaseBS | Đi qua change |
| SSO, SMTP, Firebase, giám sát; policy FortiGate cho người dùng ngoài VLAN | Chưa trong phạm vi | Làm khi có yêu cầu |

## 7. Đề xuất bước tiếp
1. Gửi dev WFM danh sách lỗi ở §5, ưu tiên lỗi ca `IsActive` vì đang chặn kiểm Tuân thủ.
2. Khi bật được ca: xếp lịch HC cho team UCRMV4 từ 09/12, cho agent đổi Ready/Not Ready trong giờ ca, rồi kiểm màn Tuân thủ.
3. Chốt với VTB/team PCCE: danh sách PQ, kịch bản test, ai dùng WFM (để mở policy FortiGate và cấp tài khoản).
4. Lên lịch thu hồi chứng chỉ cấp nhầm trên CA UAT.
