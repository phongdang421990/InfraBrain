---
type: agent-log
agent: doc-scribe
updated: 2026-11-27
tags: [agent-log]
---
# Nhật ký doc-scribe

| Ngày | Task | File đã đọc | File đã ghi | Kết quả / việc còn mở |
|---|---|---|---|---|
| 2026-11-27 | Thống kê công việc BaseBS/DJS và review phân bổ agent | 50-Changes, 40-Incidents, 70-Designs, 80-Reports, 10-Systems, 95-Agent-Logs | [[2026-11-27-agent-review]] | Chờ Đăng quyết đề xuất P1–P3 |
| 2026-11-24 | (ghi bù) Nạp bộ bàn giao BaseBS 11/2026 → Master Overview, phụ lục IP, note 5 site + 7 khách hàng, open-questions | 90-Raw/BaseBS-Handover-2026-11/* | [[BaseBS-Infra-Master-Overview]], [[BaseBS-Infra-Master-Overview-Appendix-IP]], 20-Sites/*, 30-Customers/*, [[open-questions]] | Status review; 42 câu hỏi mở |
| 2026-11-25 | (ghi bù) Note hệ thống VTB CRM v4 PostgreSQL | trao đổi với Ngân, tài liệu VTB | [[_VTB-CRMv4-DB]] | Chưa xác minh; chuyển theo dõi sang db-keeper |
| 2026-11-27 | Áp dụng review agent đã duyệt: thêm app-ops, db-keeper, pm-planner; thu hẹp cc-echo; routing CLAUDE.md; ghi bù nhật ký; khung DJBrain | [[2026-11-27-agent-review]] | _setup/claude/*, CLAUDE.md, 95-Agent-Logs/*, _setup/DJBrain-template | Chờ Đăng chạy Install-AgentTeam.ps1 và tách DJBrain |
| 2026-11-27 | Áp dụng góp ý (bài FB về Claude): quy tắc 8–10 trong CLAUDE.md, bộ kiểm thử agent, thay "chủ vault" → "Đăng" (26 file) | CLAUDE.md, toàn vault | CLAUDE.md, [[agent-tests]], _setup/claude/* | Chờ Đăng chạy Install-AgentTeam.ps1 và lưu skill infrabrain-dispatch mới |
| 2026-11-28 | Tạo file import mRemoteNG (190 kết nối: 175 SSH, 15 RDP) + script điền credential chạy local | [[BaseBS-Infra-Master-Overview-Appendix-IP]], CR AICC/wp-fe, [[_VTB-CRMv4-DB]] | 60-Runbooks/mremoteng/* | Không đọc sổ mật khẩu; Đăng tự chạy script điền credential. Chờ Đăng import thử, nếu lỗi định dạng cần header CSV export từ mRemoteNG |
| 2026-11-30 | Thống kê hạ tầng vào file Excel kỹ thuật: 7 vCenter, 31 host, 11 cluster, 29 datastore, 9 storage array, 33 thiết bị mạng, VM tắt / thu hồi, 35 rủi ro, 40 việc, 46 câu hỏi | 80-Reports/*, 20-Sites/*, [[2026-11-24-vsphere-health-VDC]], [[2026-11-25-vsphere-health-FSG-FHN]] | 80-Reports/2026-11-30-bao-cao-GD1/BaseBS_Infra_DanhGia_KyThuat_2026-11-30.xlsx | KPI tính bằng công thức, recalc 0 lỗi |
| 2026-11-30 | Vẽ sơ đồ tổng thể: 5 DC, IPsec liên DC (hub RNET-01 VDC), kênh riêng khách hàng, dịch vụ public theo DC | [[BaseBS-Infra-Master-Overview]] §2/§4/§6, [[BaseBS-Infra-Master-Overview-Appendix-IP]], 20-Sites/*, 30-Customers/* | Whiteboard https://claude.ai/artifact/Wp3oXHDrHMue3B1Rtd5Uyn; link trong Master Overview §2.1 | Nét đứt = chưa xác minh (FSG01 public, khách hàng FSG01); CMC Cloud chưa có dữ liệu kết nối; VinBD chưa rõ |
| 2026-11-30 | Vẽ sơ đồ thiết bị theo DC: router, FW, ExtSW / IntSW, VoiceGW, từng vCenter (cluster, host), RemoteGW, SAN switch, storage cho VDC, FSG01, FSG02 (+ LAB), FHN01, FHN02 | [[BaseBS-Infra-Master-Overview]] §3 + §3.9, [[BaseBS-Infra-Master-Overview-Appendix-IP]], 20-Sites/*, [[2026-11-24-vsphere-health-VDC]], [[2026-11-25-vsphere-health-FSG-FHN]] | Whiteboard https://claude.ai/artifact/7uNxZizhCW7cgACLqwmhJQ; link trong Master Overview §2.1 và trên board tổng quan | Nét đứt = theo inventory (router và Internet FSG01, CLD.FW, DMZ switch → FPTDC). Chưa có dữ liệu: switch uplink cụm SG02, đường vào VoiceGW FSG01, thiết bị CMC Cloud |
| 2026-12-06 | Soạn runbook thực thi onsite uCRM 5.1.0 UAT VietBank (không Internet) từ runbook cũ + kết quả LAB 06/12 | runbook cũ, CR pha 1, CR pha 2, open-questions | [[vietbank-ucrm-5.1.0-uat-onsite-offline]] | K0–K20, R1–R9 đã sửa; còn mở: diễn tập RHEL 9.8, chốt mang dự phòng N96/remi, K15/K19 chưa diễn tập, DWH |
| 2026-12-06 | Soạn tài liệu hướng dẫn triển khai uCRM 5.1.0 UAT tại VietBank cho ngày onsite 07/12 (phiếu yêu cầu IT, lịch trình, K0–K20 giải thích từng lệnh, nghiệm thu, xử lý lỗi, rollback) | runbook onsite, runbook cũ, CR LAB pha 2, VietBank, open-questions | [[vietbank-ucrm-uat-huong-dan-trien-khai]], PDF trong 90-Raw | Kiểm chéo lệnh 2 chiều đạt. Còn mở: IP/ADMIN_NET/NTP/DNS/role DBA/SSD chờ IT VietBank; cách chuyển file khi chỉ có console (#91) |
