---
type: system
status: verified
updated: 2026-12-10
tags: [system, bvbank, webportal, nextjs, labtest]
---
# BVBank Web Portal FE (wp-fe)

Web portal khách hàng [[BVBank]] (Ngân hàng Bản Việt): trang portal + trang admin, cùng một source Next.js, build 2 lần với `.env` khác nhau.

## Source / CI
- GitLab `crm/webportal/bvb/wp-fe` (project ID 847). Version lấy từ dòng đầu `CHANGELOG.md`.
- CI include `crm/webportal/bvb/template-cicd` ref `Release.v1`: nhánh `Develop` → env `bvb-dev` (runner `portal_bvb_dev`, host `webportal`, `/portal-bvb/...`, service `feportal-bvb`); `Unit-Test`/`main` → env `bvb-test` (runner `portal_bvb_test`, `/portal/...`, service `feportal`). Template được Ngân sửa đường dẫn npm ngày 2026-11-26.
- Cập nhật 10/12 (GitLab API): `Develop` include template ref `Release.v1`, `Unit-Test` dùng `Release.v2`. Trên `Unit-Test`/`main` các job deploy test (`build-module-test`, `deploy-fe`, `deploy-fe-admin`, runner `portal_bvb_test`) đều `when: manual`. Tag version: `v1.0.15` = `84930be2`.
- Next.js thực tế là dòng **15.5.x** (1.0.15 dùng 15.5.23); email BVB/BaseBS ghi "15.2.x" là sai. React 18.3.1.
- `.env` lấy từ repo config (`feportal-config`, `feportal-admin-config`) theo nhánh env.

## Labtest = webportal-TEST (172.23.90.197, RHEL 8.10, [[FSG02]] LAB-Test)
| Service | Thư mục | Port | basePath | Public |
|---|---|---|---|---|
| `feportal.service` | `/portal/feportal` | 8001 | `/bvbank-portal` | `https://test.basebs.cloud/bvbank-portal` |
| `feportal-admin.service` | `/portal/feportal-admin` | 8003 | `/bvbank-setting` | `https://test.basebs.cloud/bvbank-setting` |
- Chạy root, Node `/usr/local/node-v22.23.2-linux-x64` (shell mặc định là v20.9.0 — build phải đổi PATH), `node server.js` HTTPS với `/cert/prod.crt|key`.
- BE: `test.basebs.cloud/bvbank-portal/portal-api`, `.../bvbank-setting/api`. Cấu hình nội dung đọc từ CRM (tenant + object `obj_configuration_bvb_portal_01`).
- Đăng nhập: user thường có sudo (không SSH root). Nguồn: Đăng xác nhận 2026-11-26.
- Bằng chứng labtest = máy này: Kha báo "up xong check labtest" 12/11 15:25 trùng giờ start `feportal`.

## Lịch sử deploy
- 2026-11-12: 1.0.14 (Kha, deploy tay, gói `wp-fe-v1.0.14-12112026.tar.gz` trên SharePoint ĐTT.CSKH-Dự án › Base upload).
- 2026-11-26: 1.0.15 (Đăng, deploy tay) — [[2026-11-26-wp-fe-1.0.15-labtest]]. Quy trình: build ở `/portal/release/<ver>/`, swap bằng `mv`, bản cũ giữ ở `/portal/backup/`.

- 2026-12-07: BVB (Việt Anh) deploy 1.0.15 lên PROD `chamsoc.bvbank.net.vn`. Quét bảo mật 07/12 (UAT `cust-portal-uat.bvbank.net.vn`, source 1.0.15): KHÔNG ĐẠT do Next.js cũ.
- 2026-12-10: 1.0.16 (next 15.5.29, sharp 0.35.6; MR !54) lên DEV `webportal` qua pipeline #78107. MR !54 merge vào `Unit-Test` 11:35 (Đăng), tag `v1.0.16` = `f3e59a24`. Labtest lên 1.0.16 qua CI (pipeline #78113, active 11:50/11:51): [[2026-12-10-wp-fe-1.0.16-labtest]]. Backup 1.0.15: `/portal/backup/feportal(-admin)-1.0.15-20261210-1137`.

## Cần xác minh
- ~~Runner `portal_bvb_test` có nằm trên webportal-TEST không~~ → **Có** (đã xác minh 10/12 qua GitLab API: runner id 547, IP 172.23.90.197, log job "Running on webportal-TEST"). Pipeline #77124 (Unit-Test, 1.0.15) do `nganvt` chạy tay `build-module-test` → `deploy-fe-test` / `deploy-fe-admin-test` lúc 26/11 16:55–17:05, tức là **ghi đè lên bản Đăng deploy tay 16:16–16:18** (cùng 1.0.15). Job CI dừng service rồi build ngay trong `/portal/feportal` → gián đoạn dài hơn cách staging.
- Host `webportal` (DEV) có IP gì.
