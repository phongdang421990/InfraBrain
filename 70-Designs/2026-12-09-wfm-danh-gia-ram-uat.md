---
type: design
status: draft
updated: 2026-12-09
tags: [design, wfm, vietinbank, uat, sizing, ram]
---
# Đánh giá hạ RAM VM WFM UAT VTB (`uat-wfm`, 32 GB)

- Yêu cầu: anh Thanh (email 09/12 09:49, thread "V/v triển khai WFM trên môi trường UAT + PRO VTB !"): "Phần UAT em thử bóp nhỏ RAM lại xem có vấn đề gì không". Đăng giao 09/12 10:31.
- Nguồn: hướng dẫn triển khai AI-WFM 1.0 (`90-Raw/ingested/2026-12-04/`, §4, §7.1); CR-WFM-APP ([[2026-12-04-wfm-uat-vtb-app]]) compose L345–347, connection string L213–214, kết quả P0; [[2026-12-09-wfm-uat-vtb-tong-hop]]. **Tài liệu sizing gốc (artifact claude.ai `63fKqMnerehqSrnuoePm1u`) không đọc được**: không thuộc/không chia sẻ cho tài khoản Đăng. **Chưa có số đo RAM thực tế** sau khi app chạy.
- Liên quan: [[WFM]] · [[VietinBank]] · [[FHN01]] · [[open-questions]] #122

## 1. RAM đang được phân cho ai
| Thành phần | Cấu hình | Nhận xét |
|---|---|---|
| PostgreSQL 16 (container) | `shared_buffers=6GB`, `effective_cache_size=16GB`, `max_connections=300`, `maintenance_work_mem=512MB` | Chỉ `shared_buffers` thật sự chiếm RAM (cấp dần khi chạm trang). `effective_cache_size` chỉ là tham số cho planner. DB UAT rất nhỏ (24.611 cuộc gọi, 31 user) nên 6 GB gần như không được dùng hết [SL] |
| API + worker Hangfire (.NET 10) | Cùng image; pool PG 30 + Hangfire 10 | Server GC theo số vCPU; dự báo (ML.NET) và xếp lịch (OR-Tools) là lúc tốn RAM nhất [KTC]. Chưa có giới hạn `mem_limit`/`DOTNET_GCHeapHardLimit` |
| Redis 7, HAProxy, FE nginx | mặc định | Vài chục tới vài trăm MB [KTC] |
| OS Ubuntu 24.04 + Docker | — | Khoảng 1 GB |

So sánh tài liệu: Standalone khuyến nghị 8 vCPU / 32 GB cho quy mô tham chiếu **200 agent, 100 cuộc gọi đồng thời**. Trong HA, node app (FE + API + worker + Redis) chỉ 16 GB, DB tách riêng 32 GB. UAT hiện có 31 user, tenant dùng thử 50 agent: tải nhỏ hơn quy mô tham chiếu khoảng 4–6 lần.

## 2. Kết luận
- Hạ được. Đề xuất **bước 1: 32 → 16 GB**, kèm hạ tham số PG để không đặt 6 GB cố định trên máy 16 GB:
  - `shared_buffers=4GB`, `effective_cache_size=10GB`, `maintenance_work_mem=256MB`; giữ `max_connections=300` (kết nối rảnh tốn ít RAM).
- Chạy 2–3 ngày có cả quét HDS, feed Finesse, **một lần chạy dự báo và một lần xếp lịch** (hiện xếp lịch đang chặn bởi lỗi ca `IsActive`, nên đợt đo chưa trọn vẹn).
- Nếu đạt ngưỡng ở §4 thì có thể thử **bước 2: 12 GB** (`shared_buffers=3GB`, `effective_cache_size=7GB`). Dưới 12 GB không khuyến nghị: các tác vụ ML.NET/OR-Tools chưa đo được đỉnh.
- Ý nghĩa cho PROD: nếu UAT chạy ổn ở 16 GB với 31 user, đó là số liệu thật để bàn lại sizing PROD (tài liệu: 108 GB cho 7 VM).

## 3. Cách làm (cần CR riêng, Đăng duyệt)
1. Đo trước (chỉ đọc, chạy trên VM qua `sudo -i`), lưu kết quả vào CR:
```
free -m; swapon --show
docker stats --no-stream --format 'table {{.Name}}\t{{.MemUsage}}\t{{.MemPerc}}\t{{.CPUPerc}}'
cd /opt/wfm && docker compose ps
docker compose exec -T postgres psql -U postgres -Atc "select pg_size_pretty(sum(pg_database_size(datname))) from pg_database;" -c "select count(*) from pg_stat_activity;"
for c in $(docker ps -q); do docker inspect --format '{{.Name}} OOM={{.State.OOMKilled}} restarts={{.RestartCount}}' $c; done
```
   Kèm biểu đồ Memory (Consumed, Active) 7 ngày của VM trên vCenter `vcsa.ccxbasebs.com`.
2. Sửa dòng `command:` của postgres trong `/opt/wfm/docker-compose.yml` (sao lưu file trước), `docker compose config -q`.
3. Báo anh Thanh (đang dùng UAT) giờ dừng khoảng 10–15 phút. Tắt VM sạch (`shutdown -h now`), vCenter đổi RAM 32 → 16 GB (Ubuntu không giảm RAM nóng), bật lại.
4. Verify: 5 container tự lên, health 200, `show shared_buffers` = 4GB, quét HDS chạy tiếp, Finesse kết nối lại.
5. Rollback: tắt VM, trả 32 GB, trả file compose cũ.

## 4. Ngưỡng đạt sau khi hạ
- `MemAvailable` ≥ 25% kể cả lúc chạy dự báo/xếp lịch; swap dùng ≈ 0.
- Không container nào `OOMKilled=true`, `RestartCount` không tăng.
- Thời gian phản hồi màn Lịch, Tuân thủ, Đối soát không chậm rõ so với trước.

## Lịch sử
- 2026-12-09: soạn theo yêu cầu Đăng (vai infra-sentinel / si-architect). Chưa đổi gì trên VM.
