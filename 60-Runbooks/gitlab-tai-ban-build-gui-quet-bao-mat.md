---
type: runbook
status: draft
updated: 2026-12-04
tags: [runbook, gitlab, dwh, ucrm, vietbank, security-scan, app-ops]
---
# Runbook: tải source và bản build FE/BE từ GitLab để khách hàng quét bảo mật

Lần đầu dùng cho **DWH 1.0.7 gửi VietBank quét** (03/12). Dùng lại được cho uCRM v5 và Eximbank.
**Đăng tự đăng nhập và tự tải.** Claude chưa vào được GitLab (#105) và không nhập mật khẩu.
Liên quan: [[VietBank]] · [[2026-12-02-vietbank-ucrm-phuong-an-onsite-offline]] §1.1, §3.1 (D1–D3), §4.3 · [[2026-12-02-vietbank-ucrm-review-tai-lieu-kha]] (training 18/11) · [[open-questions]] #101, #105.
Lần trước làm việc tương tự: email "bảng build UCRM v5 - DWH" ngày 20/11. Đăng gửi BE 5.1.0 và FE 5.1.0 qua link Drive, anh Phong chuyển VietBank quét.

Nhãn: **[TL]** có bằng chứng (chat, email, training) · **[SL]** suy luận · **[KTC]** kiến thức chung về giao diện GitLab; tên menu có thể khác theo phiên bản GitLab.

## 0. Đã biết (03/12)
| Mục | Nội dung | Nguồn |
|---|---|---|
| Group GitLab | `https://gitlab.smbbasebs.com/dwh`. Repo DB: `dwh/basebs-db-dwh` | Link anh QuangBA gửi 03/12 [TL] |
| Bản | **1.0.7** là bản release mới nhất | Chat Webex 03/12, 9:00 [TL] |
| BE | Pipeline gồm `create-tag` (đã xong) → `build:dwh-be-uat` (đang chạy lúc 9:04) → stage `push-code-SI`, job `pushcode-dwh-be-SI` chạy tay. Anh QuangBA: "BE chờ push" | Ảnh pipeline trong chat 03/12, 9:04 [TL] |
| FE | Anh QuangBA đã gửi "Tham số build FE nhánh SI" trong Webex. Giá trị nằm ngoài ảnh Đăng gửi. Ngày 02/12 anh QuangBA nói FE đã build được | Chat 02/12 và 03/12 [TL] |
| FE build (đã đọc) | Repo SI **`si/dwh/si_dwh_fe`**, nhánh `main`, commit `57eb300520b7d812d6fab4cfbbf73852b1f61c1e` (25/11). Repo chỉ có `.gitlab-ci.yml` và README mẫu, **không có source FE**. Job `build` clone source từ **`dwh/basebs-fe-dwh`** theo biến `version`, chép biến File `env` thành `.env.production`, chạy `npm ci` và `npm run build`, rồi xuất artifact `basebs-fe-dwh/dist` (hết hạn sau 12 giờ). Chỉ có stage build, không có job deploy. Job chỉ chạy trên nhánh `main`, `Release*`, `Hotfix*` | Zip `si_dwh_fe-main.zip` Đăng tải 03/12 9:37 [TL] |
| Cách build (uCRM) | Tải BE theo tag. Build FE bằng pipeline với **2 file env** (tenant và root) và version; mất 2–5 phút. Chưa rõ ai giữ bản env đúng của VietBank (#84) | Training 18/11 [TL]. DWH làm giống vậy [SL] |
| Chứng chỉ | Máy Đăng chưa tin CA của GitLab (`ERR_CERT_AUTHORITY_INVALID`) | #105 [TL] |
| Repo DB uCRM | `ai-unify-crm/basebs-db-ai-unify-crm`. Nhánh develop chỉ có README. Script khởi tạo và update DB nằm ở các nhánh phát hành (`v5.0.6`…`v5.1.2`). Bản cài cho VietBank là 5.1.0 (Đăng chốt 04/12), nên lấy nhánh **`v5.1.0`**. Đã tải ngày 04/12: `90-Raw/basebs-db-ai-unify-crm-v5.1.0 (2).zip`, commit `3655b7ae` (GitLab ghi SHA vào comment của zip). Tải lại thì theo bước 3 mục 2 (Code → Download source code → zip) và so commit SHA (#126) | Link Đăng gửi 04/12 [TL]; zip Đăng tải 04/12 |

## 1. Chuẩn bị
- Dùng trình duyệt của Đăng, trên mạng công ty hoặc VPN có rule tới GitLab (10.189.120.23).
- Nếu trình duyệt cảnh báo chứng chỉ, đó là lỗi #105. Cách xử lý đúng là IT cài CA. Không bấm bỏ qua cảnh báo khi đang dùng mạng ngoài công ty. Nếu buộc phải vào trước khi có CA, đối chiếu fingerprint chứng chỉ với IT hoặc anh QuangBA trước.
- Không dùng `git clone` kèm `http.sslVerify=false`. Tải zip qua giao diện web là đủ.
- Lưu vào `C:\Users\DevMaster\Documents\InfraBrain\90-Raw\dwh-1.0.7\`. Thư mục này không được đẩy lên git. **Không giải nén** và giữ nguyên tên file GitLab đặt.

## 2. BE: chỉ tải sau khi `pushcode-dwh-be-SI` đã xong
1. Mở pipeline BE: dùng link anh QuangBA gửi, hoặc vào project BE trong group `dwh` → **Build → Pipelines** [KTC]. Kiểm tra `build:dwh-be-uat` và `pushcode-dwh-be-SI` đều xanh (passed).
   - Nếu `pushcode-dwh-be-SI` vẫn xám (đang chờ chạy tay) thì code chưa push sang SI. Nhắc anh QuangBA. Không tự bấm ▶: đây là thao tác phát hành của team Dev.
2. Bấm vào job `pushcode-dwh-be-SI` và đọc mấy dòng cuối log để biết code được đẩy sang đâu (nhánh `SI` của cùng repo hay một repo khác) và commit SHA nào. [SL] Tên job cho thấy đích là SI; log chưa được xem.
3. Vào đúng repo và nhánh đó. Kiểm tra commit mới nhất trùng SHA trong log, rồi bấm nút **Code** → **Download source code** → **zip** [KTC]. Ở bản GitLab cũ, đây là biểu tượng tải ⤓ cạnh nút Clone.
   - Nếu có tag `1.0.7` (do job `create-tag` tạo), vào **Code → Tags** để xem tag trỏ tới SHA nào. Tag trùng với SHA ở nhánh SI thì tải theo tag. Hai SHA khác nhau thì hỏi anh QuangBA bản nào là bản giao.
4. Gói build BE (bản publish .NET để mang đi cài offline), nếu cần: mở job `build:dwh-be-uat` → khung **Job artifacts** bên phải → **Download**. Bấm **Keep** để artifact không bị hết hạn [KTC].
   - Tên job có chữ "uat". Hỏi anh QuangBA PROD dùng job nào, hay UAT và PROD dùng chung một gói và chỉ khác appsettings. [SL]

## 3. FE: build bằng pipeline nhánh SI theo tham số anh QuangBA gửi
0. **Đọc cấu hình trước khi build** (đã làm cho DWH 03/12, kết quả ở §3.2). Tải zip source FE nhánh SI (**Code → Download source code → zip**) bỏ vào thư mục lưu. Claude đọc `.gitlab-ci.yml` trong zip và liệt kê tên biến, kiểu (Variable hay File), giá trị mặc định, cách job dùng 2 file env, và có job deploy tự chạy hay không. Đăng đối chiếu với tin nhắn anh QuangBA rồi mới chạy pipeline.
1. Vào project FE trong group `dwh` → **Build → Pipelines** → **Run pipeline** [KTC].
2. Ở ô "Run for branch name or tag", chọn nhánh của repo SI. Với DWH, "nhánh SI" là repo `si/dwh/si_dwh_fe` và chọn nhánh **`main`** (job chỉ chạy trên `main`, `Release*`, `Hotfix*`).
3. Ở mục **Variables**, nhập từng cặp Key/Value **đúng như tin nhắn "Tham số build FE nhánh SI"**. Gõ đúng hoa/thường; không để thừa dấu cách hay dấu `/` ở cuối URL.
   - Theo training 18/11, các biến gồm env tenant, env root và version. Version = `1.0.7`. Domain và URL lấy theo môi trường VietBank đang build: build UAT trước, PROD build riêng sau, cùng commit, chỉ khác tham số.
   - Nếu form đã điền sẵn biến (prefilled variables) thì chỉ sửa giá trị.
   - Biến kiểu **File** (2 file env tenant và root): ở cột Type chọn **File**, dán nguyên nội dung file vào ô Value [KTC].
   - Nếu FE dùng job chạy tay, mở trang job, nhập biến vào ô Key/Value, rồi bấm **Run job**.
   - Không dán vào chat hay vault những giá trị bí mật như token hay mật khẩu.
4. **Trước khi bấm Run**, kiểm tra pipeline có job deploy tự chạy hay không. Xem ở **Build → Pipeline editor** hoặc file `.gitlab-ci.yml` trên nhánh SI. Nếu có job deploy tự chạy tới một server, dừng lại và hỏi anh QuangBA. Chỉ chạy khi pipeline chỉ có build.
   - Lý do: pipeline wp-fe từng có job `deploy-fe-dev` chạy trên runner và đẩy thẳng lên host thật ([[2026-11-26-wp-fe-1.0.15-labtest]]).
5. Bấm **Run pipeline** và chờ khoảng 2–5 phút, đến khi job build xanh.
6. Tải gói build: mở job build → **Job artifacts** → **Download**, rồi bấm **Keep**.
   - Nếu job không có artifact (build xong đẩy sang repo hay nhánh khác, hoặc upload lên Package Registry), đọc log cuối job để biết gói nằm ở đâu, hoặc hỏi anh QuangBA.
7. Ghi lại pipeline ID, job ID và commit SHA (hiện trên trang pipeline).
8. Tải source FE để quét: bấm SHA trên trang pipeline → **Browse files** → **Code → Download source code → zip**. Làm vậy để source và gói build cùng một commit.
9. Nếu không thấy nút **Run pipeline**, tài khoản chưa đủ quyền (thường phải có role Developer) [KTC]. Nhờ anh QuangBA chạy với đúng tham số rồi gửi link pipeline; Đăng chỉ cần tải artifact.

### 3.1 Biến file nằm ở đâu, đọc thẳng từ GitLab được không
| Nơi lưu | Ai xem được | Cách Claude đọc |
|---|---|---|
| File trong repo FE, hoặc repo config riêng theo nhánh env (BVB đang làm vậy: `feportal-config`, xem [[BVB-WebPortal-FE]]) | Ai có quyền đọc repo | Từ zip Đăng tải, hoặc đọc trên GitLab khi đã vào được |
| CI/CD variable kiểu File trong **Settings → CI/CD → Variables** của project hoặc group | Chỉ Maintainer trở lên [KTC] | Chỉ khi tài khoản Đăng có quyền đó. Claude chỉ liệt kê tên biến, che giá trị bí mật |
| Nhập tay lúc **Run pipeline** (như tin nhắn anh QuangBA) | Không nằm trong repo. GitLab có lưu theo pipeline, nhưng xem lại được hay không tùy role và phiên bản [KTC, chưa chắc] | Lấy từ tin nhắn anh QuangBA |

`.gitlab-ci.yml` cho biết biến thuộc trường hợp nào. Để Claude đọc thẳng trên GitLab cần hai điều: IT cài CA (#105), và Đăng tự đăng nhập GitLab trong browser pane của app. Claude chỉ đọc; không dùng mật khẩu hay access token, không bấm Run.

### 3.2 DWH FE: biến của pipeline `si/dwh/si_dwh_fe` (đọc từ `.gitlab-ci.yml` của `si/dwh/si_dwh_fe` (nhánh main, commit `57eb3005`))
| Biến | Kiểu | Bắt buộc | Dùng để | Ghi chú |
|---|---|---|---|---|
| `env` | **File** | Có. Thiếu hoặc rỗng thì job dừng | Chép thành `.env.production` trong source FE trước khi build | Dán **nguyên nội dung** file env của VietBank (UAT trước). Mọi giá trị trong file này được build vào JS và ai mở trình duyệt cũng đọc được, nên file không được chứa secret |
| `version` | Variable | Không. Bỏ trống thì build nhánh `main` | Nhánh hoặc tag của `dwh/basebs-fe-dwh` cần build | **Điền `1.0.7`** (ảnh Run pipeline của anh QuangBA 03/12; Đăng xác nhận). Bỏ trống thì có thể build nhầm bản |
| `token` | Variable (secret) | Có. Thiếu thì job báo `token variable is not configured` | Clone `dwh/basebs-fe-dwh` với user `gitlab-runner` | Form Run pipeline của anh QuangBA không có dòng `token`, nên nhiều khả năng đã cấu hình sẵn trong Settings → CI/CD → Variables [SL]. Đăng **không nhập** và không dán vào chat; job báo thiếu thì nhờ anh QuangBA |

**Giá trị anh QuangBA gửi** (chat Webex anh QuangBA 03/12 8:58–9:00, Đăng xác nhận). Đây là env của **LAB-test `test.basebs.cloud`**, không phải của VietBank:
```
env (File):  VITE_API_URL=https://test.basebs.cloud/dwh_be
             VITE_BASE_PATH=/dwh_tenant
version:     1.0.7
```
- Build bằng env này chỉ dùng được cho LAB. Biến `VITE_*` được build cứng vào JS, nên FE mang sang VietBank sẽ gọi về `test.basebs.cloud`: không chạy được vì không có Internet, và nếu máy người dùng có Internet thì request sẽ đi về server test của BaseBS.
- Bản cho VietBank: `VITE_API_URL=https://<domain DWH của VietBank>/dwh_be`. `VITE_BASE_PATH=/dwh_tenant` giữ nguyên nếu DWH publish theo path giống LAB (#108).
- Source FE gửi quét không phụ thuộc env, nên tải và gửi trước được. Gói `dist` cho VietBank build sau khi có domain.
- **Nhánh `main`** là nhánh duy nhất của `si/dwh/si_dwh_fe` (ảnh Đăng gửi 03/12) và job `build` được phép chạy trên nhánh này. `main` chỉ là nhánh chứa script build; bản FE được build do biến `version` quyết định.
- **Khi chưa có domain:** chạy thử bằng env LAB để kiểm pipeline (token, build) và lấy `Source commit` của FE 1.0.7. Lưu artifact vào `90-Raw\dwh-1.0.7\lab\` và không mang sang VietBank.
- **Cách khỏi phải chờ domain** [SL]: nếu FE chạy được với `VITE_API_URL=/dwh_be` (đường dẫn tương đối, cùng origin) thì một bản build dùng được cho cả LAB, UAT và PROD, miễn là Nginx route `/dwh_tenant` và `/dwh_be`. Cần anh QuangBA xác nhận, hoặc đọc cách source FE dùng `VITE_API_URL` (#109).
- **Build trước, sửa env sau?** Sửa `.env` trên server sau khi build **không có tác dụng**: Vite thay `import.meta.env.VITE_*` bằng chuỗi cố định lúc `npm run build` [KTC]. Có 3 hướng:
  1. **Chạy lại pipeline với env VietBank** khi có domain (khoảng 2–5 phút). Đây là cách chuẩn. Source gửi quét không đổi, chỉ `dist` đổi, nên không phải quét lại source.
  2. **Sửa chuỗi `https://test.basebs.cloud/dwh_be` trong `dist/assets/*.js`**: về kỹ thuật chạy được nếu URL nằm nguyên một chuỗi, nhưng không khuyến nghị cho VietBank. Bản deploy sẽ khác bản pipeline tạo ra, dễ sót chỗ (sourcemap, chuỗi bị ghép), và `VITE_BASE_PATH` còn ảnh hưởng đường dẫn asset hoặc router nên không sửa được kiểu này [SL]. Chỉ dùng thử trên LAB.
  3. **Không phụ thuộc domain**: `VITE_API_URL=/dwh_be` (#109) hoặc dev đổi FE sang đọc config lúc chạy (vd `config.js` do Nginx phục vụ). Cách 3 cần dev xác nhận hoặc sửa code.
- Domain UAT VietBank: sheet "Vietbank-System infor - Sizing Firewall UCRM V5" (Drive, đọc 03/12) vẫn ghi mẫu "domain của Vietbank cung cấp, ví dụ crm.vietbank.com", tức **chưa có** (#108).

- **Đọc lại biến file của lần build trước:** job in nguyên `.env.production` ra log (dòng 118–119). Ai xem được job log đều đọc được env đã dùng, giữa hai dòng `========== .env.production ==========`. Kiểm đúng env của VietBank trước khi dùng lại; nếu thấy secret thì không chép vào chat hay vault.
- **Ghi phiên bản thật:** artifact đặt tên theo SHA của repo SI (`si_dwh_fe-<sha>`), không theo source FE. Bản FE nào được build thì xem dòng `Build branch:` và `Source commit:` trong job log; ghi lại cho manifest.
- **Source FE gửi quét** là repo `dwh/basebs-fe-dwh` ở đúng commit trong `Source commit:`, không phải zip của repo SI. Đăng cần quyền đọc repo đó (#106).
- **Tải artifact trong 12 giờ** (`expire_in: 12 hours`) hoặc bấm Keep.
- **Rủi ro trong pipeline** (#107): `git config --global http.sslVerify false` khi clone kèm token; `npm config set strict-ssl false`; registry npm qua HTTP `10.189.184.84:8081`; `cat .env.production` ra log (comment trong file cũng ghi là nên gỡ). Không chặn việc build UAT; nên sửa trước bản PROD.

## 4. DB `dwh/basebs-db-dwh` (nên tải cùng lúc)
- Anh QuangBA: "Nhánh DB đã share quyền để down DB khởi tạo". Ở ô chọn nhánh/tag, chọn đúng ref `1.0.7` (Đăng xác nhận 03/12: chỉ tải bản 1.0.7), rồi **Code → Download source code → zip**.
- Cần bộ này để trả lời câu anh Phong hỏi: có cài DWH và DB chung trên app server được không.

## 5. Ghi lại cho Claude (dán vào chat, không cần tạo file)
| Thành phần | Project path | Ref (tag hoặc nhánh) | Commit SHA | Pipeline / job ID | Tên file |
|---|---|---|---|---|---|
| BE source | | | | | |
| BE build (nếu có) | | | | | |
| FE source | | | | | |
| FE build | | | | | |
| DB scripts | | | | | |

Kèm danh sách tham số FE đã nhập (tên biến và các giá trị không bí mật).

## 6. Sau khi có file (Claude làm, chỉ đọc)
1. Đối chiếu SHA. Zip GitLab tạo bằng `git archive` có ghi commit ID vào phần comment của file zip (đã kiểm với `si_dwh_fe-main.zip` ngày 03/12). So với SHA Đăng ghi; nếu zip không có comment thì dùng SHA Đăng ghi.
2. Quét secret trong source: `appsettings*.json`, `.env*`, connection string, private key, `.npmrc` hoặc `nuget.config` có token, biến trong `.gitlab-ci.yml`. Nếu thấy secret, Claude che lại và báo Đăng, đề nghị Dev xoá và đổi secret trước khi gửi khách hàng.
3. Lập manifest sha256 cho từng file gửi quét. Đây là bộ đảm bảo "bản quét = bản deploy" (§4.3 phương án).
4. Đọc runtime, cổng, yêu cầu RAM và script DB để trả lời câu cài chung DWH và DB trên app server.
5. Soạn nháp tin bàn giao để anh Phong gửi VietBank. Đăng tự gửi; lần trước gửi bằng link Drive.

## 7. Lỗi thường gặp
| Hiện tượng | Nguyên nhân | Xử lý |
|---|---|---|
| Cảnh báo chứng chỉ | CA của GitLab chưa được cài (#105) | IT cài CA; xem §1 |
| Mở project FE hoặc BE bị 404 | Chưa được cấp quyền project đó. Email GitLab mới chỉ báo cấp quyền `basebs-db-dwh` | Nhờ anh QuangBA cấp quyền project FE và BE |
| Không thấy nút Run pipeline | Role thấp | Anh QuangBA chạy giúp, Đăng tải artifact |
| Không xem được giá trị biến trong Settings → CI/CD | Cần role Maintainer [KTC] | Hỏi anh QuangBA. Chỉ cần biết tên biến và biến nào phải nhập lúc Run |
| Artifact báo "expired" | Hết hạn theo `expire_in` | Chạy lại pipeline; lần sau bấm Keep ngay |
| File zip rất nhỏ hoặc mở ra là trang HTML | Phiên đăng nhập hết hạn, tải về trang login | Đăng nhập lại rồi tải lại |

## Lịch sử
- 2026-12-03: thêm mục "Build trước, sửa env sau" (3 hướng) và ghi domain UAT VietBank chưa có theo sheet sizing.
- 2026-12-03: ghi nhánh `main` của repo SI, cách làm khi chưa có domain và phương án `VITE_API_URL` tương đối (#109).
- 2026-12-03: ghi env FE và `version` anh QuangBA gửi (env LAB-test); cảnh báo phải build lại bằng domain VietBank (#108); DB chỉ tải bản 1.0.7.
- 2026-12-03: đọc `.gitlab-ci.yml` của `si/dwh/si_dwh_fe`. Thêm §3.2 (biến `env`, `version`, `token`), sửa bước chọn nhánh (`main`), ghi rủi ro pipeline (#107).
- 2026-12-03: thêm bước đọc `.gitlab-ci.yml` trước khi build (§3 bước 0) và mục biến file (§3.1).
- 2026-12-03: tạo runbook cho DWH 1.0.7 gửi VietBank quét. Chưa chạy thử. Các bước giao diện GitLab là [KTC]; chỉnh lại sau lần Đăng làm thật.
