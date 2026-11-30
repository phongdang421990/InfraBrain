---
type: agent-log
agent: net-warden
updated: 2026-11-27
tags: [agent-log]
---
# Nhật ký net-warden

| Ngày | Task | File đã đọc | File đã ghi | Kết quả / việc còn mở |
|---|---|---|---|---|
| 2026-11-24 | (ghi bù) CR cách ly 12 file credential khỏi vault, bổ sung .gitignore | 00-Inbox/Base (quét có che secret) | [[2026-11-24-quarantine-credential-files]], .gitignore | Done; còn rotate credential (R-007) |
| 2026-11-27 | Kiểm tra rule #693 VPN hiepvt → 172.23.90.172 tcp/5432 | FSG02, VDC-VNPT, FG VDC live API | [[2026-11-27-rule-693-vpn-hiepvt-labdb]] | FG VDC đã cho qua (#272); còn mở FG SMB/FW-LAB + pg_hba |
| 2026-11-30 | Yêu cầu Quang Bùi Anh: thêm uCRMv5 PROD (VTB + Cloud) lên RemoteGW cho Huân, Ngân. Soạn CR, chưa thực thi | [[VietinBank]], [[FHN01]], [[FHN02]], [[BaseBS-Infra-Master-Overview]], [[2026-11-24-danh-gia-trien-khai-ucrm-v5-HA]], Appendix-IP | [[2026-11-30-remotegw-ucrmv5-prod-huan-ngan]] | Chờ: IP App v5 Cloud, user AD Huân/Ngân 2 domain, xác nhận "Cloud"=FHN02, DUYỆT |
