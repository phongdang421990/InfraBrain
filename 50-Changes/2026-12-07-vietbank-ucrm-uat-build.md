---
type: change
status: draft
risk: TB
window: "07/12/2026, giờ hành chính tại VietBank. Mục tiêu ngày 07/12 là Mức 1 (K1–K15); K16–K20 làm khi có chứng chỉ, có thể sang ngày khác. Ước khoảng 10 giờ gõ tay cho cả K1–K20, chưa tính thời gian chờ [SL]"
systems: [VietBank UAT App01 <IP>, VietBank UAT DB01 <IP>]
customer: VietBank
updated: 2026-12-06
tags: [change, ucrm, ucrm-v5, vietbank, uat, onsite, offline, rhel9, postgresql, nginx, redis, app-ops, db-keeper]
---
# CR 2026-12-07: Cài uCRM 5.1.0 UAT standalone tại VietBank, onsite, không Internet (CR-VB-UCRM-UAT)

- Soạn: agent chính, vai app-ops (App01) và db-keeper (DB01), ngày 06/12 theo yêu cầu của Đăng: "làm cho mình cái tài liệu hướng dẫn triển khai, để ngày mai mình qua Vietbank cài UAT".
- **Người thực hiện: Đăng, tự gõ lệnh trên máy VietBank.** Claude không chạy lệnh nào trên máy VietBank (không có kết nối, onsite dùng máy của khách hàng, không dùng AI: email anh Phong 02/12).
- Lệnh chính xác: [[vietbank-ucrm-uat-huong-dan-trien-khai]] (gọi tắt "hướng dẫn"), Phần F, khối K1–K20, bản ngày 06/12. Khối K giữ đúng số của runbook [[vietbank-ucrm-5.1.0-uat-onsite-offline]]. Không sửa hướng dẫn trong lúc chạy; cần đổi bước thì ghi vào CR này (mục Điều chỉnh) trước khi làm.
- Secret: CR không chứa mật khẩu, khóa hay token. Mật khẩu do Đăng sinh trong password manager, nhập ở prompt ẩn (`read -rs`, `\password`, form web). Khóa chỉ dùng trên App01 sinh bằng `openssl rand`, ghi thẳng vào file quyền 600.
- Liên quan: [[VietBank]] · CR LAB [[2026-12-04-ucrm-5.1.0-lab-standalone]], [[2026-12-05-ucrm-5.1.0-lab-app]] · runbook cũ [[vietbank-ucrm-uat-standalone-offline]] · [[open-questions]] #81, #108, #113, #127, #151, #152

## Mục tiêu và lý do
- Cài uCRM 5.1.0 (BE `si_ai_ucrm_be-v5.1.0`, FE `si_ai_ucrm_fe-1822c0e9`, script DB gốc V031) lên 2 VM UAT do VietBank cấp: App01 (Nginx 443, BE `Host` 127.0.0.1:8888, Redis) và DB01 (PostgreSQL 17.10), domain `callcenter-uat.vietbank.com.vn`.
- Kết quả "xong": đăng nhập được crm-root và tenant thử qua HTTPS bằng chứng chỉ do VietBank ký; nghiệm thu theo hướng dẫn Phần G; backup hằng đêm chạy.
- Lý do: dự án nâng cấp uCRM V5 tại VietBank đang trễ tiến độ (email anh Phong 02/12); VietBank đã quét bảo mật xong BE/FE 5.1.0 ngày 01/12.
- **Không làm trong CR này:** DWH (chặn bởi #111, #112); tích hợp IC, IBOX, CTI, email, MongoDB và các rule firewall tích hợp; PgBouncer, HA, Chromium; dự phòng Redis remi (D2 chưa có quyết định).
- Vì vậy khi nghiệm thu: script CTI widget từ `cn247.basebs.com` (rule 4, 10) lỗi là **đúng dự kiến**, ghi "chưa mở rule", không tính là lỗi. Xuất/nhập Gói cấu hình (cần tenant thứ hai) là mục tùy chọn.

## Phạm vi ảnh hưởng
- Hệ thống: 2 VM UAT mới của VietBank, chưa có người dùng. Không đụng hệ thống đang chạy của VietBank hay của BaseBS.
- Gián đoạn: **Không** (máy mới).
- Rủi ro: **TB**. Môi trường ngân hàng, gõ tay, và bộ gói rhel9.8 (nginx.org 1.30.5, PGDG `17.10-2PGDG.rhel9.8`) **chưa diễn tập** (LAB chạy RHEL 9.4).
- Thông báo cho: IT VietBank (đầu mối onsite), anh Phong, anh QuangBA (standby phần ứng dụng).

## Điều kiện tiên quyết (GATE): thiếu mục nào thì không bắt đầu phần cài
- [ ] G1. VietBank xác nhận 2 VM là **RHEL 9.8**, `openssl-libs` có `OPENSSL_3.5.0` (#81, #151). Không mang bộ gói dự phòng (Đăng chốt 06/12): khác thì dừng ở K2 (D0).
- [ ] G2. Bundle `bundle-ucrm.tar` (124.385.280 byte, sha256 `c42086b042c1c9636e25df4dac3b15037daac65b6b2d8da098950daa25170ac4`, đóng gói trên Stage LAB 06/12) đã qua quét của VietBank và nằm ở `/tmp` của cả 2 VM. Cần trước K1; K2–K6 không dùng bundle nên làm trước được.
- [ ] G3. Quyền: tài khoản sudo/root trên 2 VM, console dự phòng; SSH từ máy quản trị (rule 11).
- [ ] G4. Rule firewall cần cho ngày cài: 1 (client → App01 443), 5 (App01 → DB01 5432), 11 (SSH), 12 (DNS, NTP); 2 và 13 nếu cần (hướng dẫn Phần C3).
- [ ] G5. IT VietBank chụp snapshot 2 VM sau K2 (chỉ đọc), trước K1 (thay đổi đầu tiên); ghi tên snapshot vào mục Kết quả.
- [ ] G6. Password manager có sẵn: mật khẩu role DB `ucrm` và role DBA (chỉ chữ và số, từ 24 ký tự); mật khẩu web mới cho `admin@ucrm.local` và admin tenant (≥ 8 ký tự, có hoa, thường, số, 1 ký tự trong `@#$%^&+=`).
- [ ] G7. Đăng chấp nhận rủi ro "bộ gói rhel9.8 chưa diễn tập" (ghi khi duyệt). Ngày cài là lần chạy đầu trên 9.8.
- [ ] G8. Đầu mối IT VietBank onsite và lịch ký CSR (C5) đã hẹn; anh QuangBA biết lịch để standby.

## Các bước thực hiện
Lệnh: nguyên văn hướng dẫn Phần F. Verify: dòng "Phải thấy" của từng khối (số đo LAB 06/12 nếu có). Rollback: hướng dẫn Phần I.

| # | Khối | Máy | Việc | Verify chính | Rollback |
|---|---|---|---|---|---|
| 1 | K2 | Cả hai | Khảo sát read-only, kiểm OS/OpenSSL | `release 9.8`, có `OPENSSL_3.5.0`; SELinux Enforcing; firewalld active | Không cần (chỉ đọc) |
| 2 | K1 | Cả hai | Đưa bundle vào `/opt/bundle`, kiểm MANIFEST, import 4 key | sha256 tar khớp G2; `sha256sum -c`, `rpm -K` không in gì; `comm` in 4 key | `rm -rf /opt/bundle`; `rpm -e` 4 key |
| 3 | K3 | Cả hai | Repo ISO/nội bộ, `/root/uat.env` | `dnf repolist` thấy repo; `echo "$OSREPO"` ra tên | Xóa file repo, `/root/uat.env` |
| 4 | K4 | Cả hai | Baseline `/etc`, gói chung, chrony, NTP | ID dnf ghi lại; `chronyc` đồng bộ | `dnf history undo <ID>`; trả file từ baseline |
| 5 | K5 | App01 | Sinh key và CSR, gửi IT ký | CSR đúng domain | Xóa key, CSR |
| 6 | K6 | Cả hai | firewalld | App01 `https ssh`; DB01 `ssh` + 2 rich rule 5432 | Trả service mặc định |
| 7 | K7–K10 | DB01 | PostgreSQL, TLS, pg_hba, role, DB `ucrm`, script V031, backup | Theo hướng dẫn K7–K10 (31 migration, 62 bảng, `ssl` on, backup rc=0) | Hướng dẫn Phần I (DB) |
| 8 | K11–K15 | App01 | Gói, Nginx, Redis, giải nén BE/FE, BE, sao lưu khóa DataProtection | BE active, NRestarts=0, `/health/ready` 200 qua 127.0.0.1:8888, 31 đã áp | Hướng dẫn Phần I (App01) |
| 9 | K16 | App01 | Cài chứng chỉ VietBank ký, Nginx | `nginx -t` ok; `openssl verify` OK; vòng `curl --cacert` đúng mong đợi | Xóa `uat.conf`, trả `default.conf` |
| 10 | K17–K18 | PC VietBank | Đổi mật khẩu root, Ngành nghề, Bản mẫu DB, tenant thử, kiểm chức năng | 295 lỗi = 158 + 134 + 3; tenant 340 migration, checksum khớp; WebSocket nối được | Xóa tenant thử trên crm-root (ngoài giờ backup 01:30) |
| 11 | K19 | DB01, App01 | Backup lần 2, restore thử | Hướng dẫn K19 (chưa diễn tập ở LAB) | Xóa DB restore thử |
| 12 | K20 | Cả hai | Nghiệm thu | Hướng dẫn Phần G | — |

Thứ tự trong ngày: hướng dẫn Phần D (K2 trước K1 để dừng sớm nếu OS sai; K5 làm sớm để IT ký CSR trong ngày). Chưa có chứng chỉ thì dừng sau K15, làm K16–K18 ngày khác.

## Điểm dừng
D0–D5 theo hướng dẫn Phần E. Tóm tắt: D0 OS không phải 9.8/thiếu `OPENSSL_3.5.0`, `noexec`, firewalld tắt; D1 `dnf --assumeno` có Upgrading/Downgrading/Removing/`nothing provides`/conflicts/Error; D2 không có module `redis:7`; D3 BE không lên như mong đợi; D4 dựng DB mẫu lệch 158/134/3; D5 kết quả khác mà hướng dẫn không ghi cách xử lý. Mỗi bước thử lại tối đa 2 lần sau khi đã sửa nguyên nhân. Không dùng cờ bỏ qua dependency, không `curl -k`, không đổi `ASPNETCORE_ENVIRONMENT`.

## Rollback
- Toàn bộ: IT VietBank revert snapshot G5 cả hai VM (mất mọi thứ đã cài, kể cả backup trên VM).
- Từng phần: hướng dẫn Phần I (gói theo ID dnf, `/etc`, App01, DB01, khối `\gexec` gỡ DB uCRM).
- Trước khi rollback: chép bản dump DB01 và thư mục khóa DataProtection (K15) ra ngoài VM nếu cần giữ.

## Rủi ro
| Rủi ro | Xử lý |
|---|---|
| Bộ gói rhel9.8 chưa diễn tập: `dnf` báo thiếu dependency | D1/D0, dừng; không có gói thay thế onsite |
| VM không phải 9.8 | D0 ở K2, dừng; xử lý bằng CR riêng (VietBank cấp VM 9.8, hoặc đóng gói lại, quét lại, diễn tập lại) |
| Chứng chỉ ký chậm | Dừng sau K15, hẹn ngày làm K16–K18 |
| Bundle chưa quét xong | K3–K6 không dùng bundle (chỉ repo OS và `openssl`), làm trước được; K1 và từ K7 trở đi chờ bundle |
| Gõ tay sai | Mỗi khối có "Phải thấy"; sai thì dừng, sửa, thử lại tối đa 2 lần |
| Mất khóa DataProtection khi rollback `userdel -r` | K15 sao lưu trước (#152) |
| Cấu hình #127 dùng mặc định như LAB | Ghi nhận; anh QuangBA xác nhận sau |
| Onsite không dùng được AI | Hướng dẫn tự đủ, in hoặc mở trên điện thoại; lỗi ngoài hướng dẫn thì chụp màn hình, ghi lại, hỏi anh QuangBA hoặc Đăng hỏi Claude sau |

## Việc còn mở (trước khi chạy)
- IP App01, DB01, subnet quản trị, DNS, NTP, tên ISO/repo: điền ở Phụ lục hướng dẫn khi có.
- #108: anh Phong xác nhận domain `callcenter-uat.vietbank.com.vn` (đã cố định trong bản build FE).
- #113 (CTI 8585), #127 (cấu hình uCRM), #152 (khóa DataProtection): không chặn ngày cài.

## Phê duyệt
- Người duyệt BaseBS: Đăng, gõ **"DUYỆT CR-VB-UCRM-UAT"**, kèm câu chấp nhận rủi ro G7. "OK", "được", "làm đi" hoặc duyệt cho CR khác đều không tính.
- Phía VietBank: theo quy trình change của VietBank. Người phê duyệt: ________ Thời điểm: ________
- Thời điểm Đăng duyệt: ________

## Kết quả thực tế
(Điền sau ngày cài, từ phiếu ghi kết quả ở hướng dẫn Phần G: tên snapshot, sha256 bundle, ID dnf từng khối, giờ bắt đầu/kết thúc, kết quả verify, lỗi gặp và cách xử lý.)

## Lịch sử
- 2026-12-06: soạn bản nháp theo yêu cầu Đăng, cùng hướng dẫn [[vietbank-ucrm-uat-huong-dan-trien-khai]]. Bundle trên Stage LAB đã kiểm lại tối 06/12: `/tmp/bundle-ucrm.tar` 124.385.280 byte, sha256 khớp CR LAB A4, 14 file bên trong. Chưa chạy lệnh nào trên máy VietBank.
- 2026-12-06 23:40: doc-scribe soạn [[vietbank-ucrm-uat-huong-dan-trien-khai]] (Phần A–I, K0–K20, phiếu yêu cầu IT C1–C10 kèm email nháp). Agent chính kiểm chéo bằng script: 485 dòng lệnh, ngoài các dòng thêm có chủ ý (chép bundle tối nay, kiểm OS, email nháp, `cat /root/uat.csr`, 1 câu SQL thêm `;`) đều có nguyên văn trong runbook onsite/runbook cũ; chiều ngược đủ mọi lệnh K1–K19. Không có secret, `-k`, `--nodeps`. Bổ sung đường đưa CSR ra và chứng chỉ vào qua `/tmp` khi chỉ có console (kèm đổi DER sang PEM), đồng bộ vào runbook onsite K5, K16 [chưa diễn tập]. Sửa: G5 snapshot "sau K2, trước K1"; `window` theo Mức 1 (K1–K15) vì ước khoảng 10 giờ gõ tay; CTI widget (rule 4, 10) lỗi là đúng dự kiến. Xuất PDF (git bỏ qua): `90-Raw/vietbank-ucrm-uat-huong-dan-trien-khai.pdf`, `90-Raw/vietbank-ucrm-uat-phieu-yeu-cau-it.pdf` (chỉ Phần C, bỏ dòng ghi chú nội bộ).
- 2026-12-07 00:05: **Đổi phạm vi, CR này cần soạn lại trước khi duyệt.** Đăng báo VietBank chỉ cho mang 2 file BE, FE đã quét; RHEL do VietBank cài sẵn. Bundle 14 file không dùng. Gate G1 (RHEL 9.8, `OPENSSL_3.5.0`) và G2 (quét bundle) không còn đúng. Thay bằng: repo VietBank phải có PostgreSQL ≥ 17, và anh QuangBA phải xác nhận BE tự dựng DB gốc từ DB trống (#153). Hướng dẫn từng bước mới dạng Excel: `60-Runbooks/vietbank-ucrm-uat-tung-buoc.xlsx` (77 bước A–U). Gói PostgreSQL, Nginx, Redis lấy từ repo RHEL; đường dẫn `/usr/bin`, `/var/lib/pgsql/data`, service `postgresql`; Nginx dùng cú pháp `listen 443 ssl http2;` của LAB. Chưa diễn tập: PostgreSQL từ AppStream, DB gốc do BE tự tạo (O6–O7), restore thử.
