# luyen-tranh

Web tự luyện đàn tranh và cổ tranh cho người Việt. Đặc tả: [documents/PROJECT_SPEC.md](documents/PROJECT_SPEC.md). Báo cáo rà soát: [documents/PROJECT_REVIEW.md](documents/PROJECT_REVIEW.md).

## Yêu cầu

- .NET 10 SDK (phiên bản được ghim trong `backend/global.json`)
- Docker (chạy PostgreSQL cho môi trường phát triển)
- Node.js 22 và pnpm (`packageManager` trong `frontend/package.json`)

## Cơ sở dữ liệu (PostgreSQL)

Cần Docker. Compose nằm trong thư mục `docker/`.

```bash
docker compose -f docker/docker-compose.yml up -d
```

Chuỗi kết nối phát triển nằm trong `backend/LuyenTranh.API/appsettings.Development.json`.

Khi nâng cấp stack Docker đã có dữ liệu, dừng Auth và PostgreSQL rồi sao lưu volume cũ. Dùng bản sao với volume `docker_luyen-tranh-pgdata`. Từ một role quản trị khác trên bản sao, đổi tên database và role ứng dụng sang `luyen_tranh` rồi đặt mật khẩu theo Compose. Giữ khóa ký Auth cũ trong `luyen-tranh-auth.env` dưới tên `LUYEN_TRANH_AUTH_JWT_SECRET` để duy trì các phiên hiện tại. Nếu dùng .NET user secrets, chép `secrets.json` sang thư mục của `UserSecretsId` mới trong `LuyenTranh.API.csproj`.

Áp dụng migration trên cơ sở dữ liệu mới hoặc đã có dữ liệu:

```bash
cd backend
dotnet tool restore
dotnet ef database update --project LuyenTranh.Repository
```

Migration `VersionPracticeCatalog` giữ lượt cũ, đối chiếu UUID cho mã bài và đoạn đã biết, rồi nạp 5 bài thử nghiệm từ `backend/LuyenTranh.Repository/Catalog/PrototypeV1.json`. Khi cần quay lại schema cũ, phục hồi từ bản sao lưu. Schema cũ thiếu dữ liệu kết quả ô nhịp và phiên bản thư viện.

## Backend

```powershell
cd backend
dotnet test LuyenTranh.slnx
$env:ASPNETCORE_ENVIRONMENT = "Development"
dotnet run --project LuyenTranh.API
```

Kiểm tra nhanh: `GET /health`.

### API tiến độ luyện tập

Dùng access token `Authorization: Bearer <token>` của nhà cung cấp OIDC. Cấu hình `Auth__Authority` (URL HTTPS của dịch vụ), `Auth__Audience` (audience của API) và `Cors__AllowedOrigins__0` (origin FE khi triển khai). Token cần `sub` là UUID. API ghi nhận `public.users` khi client đăng nhập và gọi `PUT /api/catalog/account` hoặc khi cấp lượt đầu tiên.

| API | Dữ liệu |
| --- | --- |
| `POST /api/practice-sessions` | Gửi `songVersion` (ví dụ `goi-day-ho:1`), `instrumentConfigVersion` (`dan-tranh:1`), `segment` (`ca-bai`, `cau-1` hoặc `cau-2`), `tempoPercent` (`75` hoặc `100`) và `scorerVersion` (mặc định `dsp-v1`). HTTP 201 trả `id`, `targetNoteCount`, `startedAt`. |
| `PUT /api/practice-sessions/{id}/result` | Gửi `measures` với đủ các ô nhịp của đoạn. BE tính tổng và ghi `completedAt` theo giờ nhận. Gửi lại cùng kết quả trả HTTP 200, kết quả khác trả HTTP 409. |
| `POST /api/practice-sessions/{id}/abandon` | Đánh dấu lượt dở dang. Gọi lại trên lượt đã bỏ dở trả HTTP 204. |
| `GET /api/practice-sessions?offset=0&limit=20` | Trả lượt hoàn thành của tài khoản, sắp theo `startedAt` mới nhất trước, kèm hai tỉ lệ và kết quả ô nhịp. |

Mỗi phần tử `measures` cần `measure`, `targetNoteCount`, `onTimeNoteCount`, `earlyNoteCount`, `lateNoteCount`, `inPitchNoteCount`, `highNoteCount`, `lowNoteCount`, `missedNoteCount`, `unclearPitchNoteCount` và `extraNoteCount`. Ô nhịp toàn phách nghỉ có `targetNoteCount` bằng 0. Lượt đã cấp trước migration vẫn nhận payload tổng kết cũ để đồng bộ hàng đợi.

Đặt `LUYEN_TRANH_TEST_CONNECTION_STRING` tới DB PostgreSQL kiểm thử để chạy ca tích hợp nâng schema, lưu đồng thời và phân quyền. Test tạo schema riêng rồi dọn sau khi chạy.

## Frontend

```bash
cd frontend
cp .env.example .env
pnpm install
pnpm dev
pnpm build
```

`VITE_API_URL` trỏ đến ASP.NET Core API.

### Đăng nhập trước khi luyện

Đăng nhập bằng email và mật khẩu trước khi mở thư viện hoặc bài tập trên web và Android. Đăng ký cần tên người dùng, nhập lại mật khẩu và xác nhận email bằng mã 6 chữ số. Tài khoản từng dùng mã email có thể tạo mật khẩu qua **Đặt lại mật khẩu**. GoTrue quản lý tài khoản và phiên trong schema `auth` của PostgreSQL.

Chạy bản cục bộ bằng Docker. Hộp thư Mailpit giữ email thử trên máy.

```powershell
$luyenTranhAuthEnv = Join-Path $env:LOCALAPPDATA 'luyen-tranh-auth.env'
if (!(Test-Path -LiteralPath $luyenTranhAuthEnv)) {
    $authSecretBytes = New-Object byte[] 32
    $authRandom = [Security.Cryptography.RandomNumberGenerator]::Create()
    $authRandom.GetBytes($authSecretBytes)
    $authRandom.Dispose()
    ('LUYEN_TRANH_AUTH_JWT_SECRET=' + [BitConverter]::ToString($authSecretBytes).Replace('-', '')) | Set-Content -LiteralPath $luyenTranhAuthEnv -Encoding Ascii
}
rtk proxy docker compose --env-file $luyenTranhAuthEnv -f docker/docker-compose.yml -f docker/docker-compose.auth.yml up -d auth
```

Muốn gửi email thật thay vì Mailpit, thêm các dòng sau vào tệp `luyen-tranh-auth.env` ở trên (tệp nằm ngoài repo, không commit): `LUYEN_TRANH_SMTP_HOST`, `LUYEN_TRANH_SMTP_PORT`, `LUYEN_TRANH_SMTP_USER`, `LUYEN_TRANH_SMTP_PASS` (với Gmail dùng App Password) và `LUYEN_TRANH_SMTP_FROM`. Bỏ trống thì GoTrue gửi vào Mailpit.

Đặt `VITE_AUTH_URL=http://127.0.0.1:9999` trong `frontend/.env.local` rồi chạy lại Vite. Dùng email thử để đăng ký và lấy mã xác nhận hoặc mã đặt lại mật khẩu tại `http://127.0.0.1:8025`.

Để API cục bộ nhận cùng access token, chạy đoạn sau trong cửa sổ PowerShell dùng để khởi động API. Đặt `VITE_API_URL=http://127.0.0.1:5180` cho web hoặc `LUYEN_TRANH_API_URL` tương ứng khi build mobile.

```powershell
$authFile = Join-Path $env:LOCALAPPDATA 'luyen-tranh-auth.env'
$authLine = Get-Content -LiteralPath $authFile | Where-Object { $_ -like 'LUYEN_TRANH_AUTH_JWT_SECRET=*' } | Select-Object -First 1
$authSecret = ($authLine -split '=', 2)[1]
$env:Authentication__Schemes__Bearer__ValidIssuer = 'http://127.0.0.1:9999'
$env:Authentication__Schemes__Bearer__SigningKeys__0__Issuer = $env:Authentication__Schemes__Bearer__ValidIssuer
$env:Authentication__Schemes__Bearer__SigningKeys__0__Value = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($authSecret))
$env:Auth__Audience = 'authenticated'
$env:ASPNETCORE_ENVIRONMENT = 'Development'
$env:Cors__AllowedOrigins__0 = 'http://localhost:5173'
rtk proxy dotnet run --project backend/LuyenTranh.API --no-launch-profile --urls http://127.0.0.1:5180
```

Mở **Tài khoản** trên web hoặc nút **Cài đặt tài khoản** trên Android để sửa tên, giới thiệu bản thân và đổi mật khẩu. GoTrue lưu hồ sơ cùng tài khoản trong PostgreSQL. Cấu hình `GOTRUE_SECURITY_UPDATE_PASSWORD_REQUIRE_CURRENT_PASSWORD=true` trên GoTrue triển khai để xác minh mật khẩu hiện tại khi đổi.

Với APK debug cục bộ, build thêm `--dart-define=LUYEN_TRANH_AUTH_URL=http://127.0.0.1:9999` rồi chạy `adb reverse tcp:9999 tcp:9999` trên thiết bị kiểm thử đã kết nối. Khi dùng dịch vụ triển khai, trỏ `VITE_AUTH_URL` và `LUYEN_TRANH_AUTH_URL` tới URL Auth HTTPS. Nếu dùng Supabase có gateway, dùng đường dẫn `/auth/v1`, cấu hình `VITE_AUTH_PUBLIC_KEY` và `LUYEN_TRANH_AUTH_PUBLIC_KEY` bằng publishable key. Mẫu thư xác nhận đăng ký và khôi phục mật khẩu cần hiển thị mã `{{ .Token }}`.

## Quản trị thư viện

Mở `/quan-tri` trên web bằng tài khoản có `users.role = 'admin'`. Trang này hiển thị thống kê, tài khoản ứng dụng và thư viện. Quản trị viên đổi vai trò người học/người duyệt, tạo bài, sửa bằng phiên bản mới, ẩn và xuất bản lại. Lịch sử vẫn tham chiếu phiên bản đã tập. Web và app đã cấu hình địa chỉ API đọc bài đã xuất bản qua `GET /api/catalog/songs`.

### Trợ giảng và tiến độ

Tại **Tiến độ**, lộ trình dùng kết quả luyện gần nhất để gợi ý luyện nhịp hoặc cao độ. Trợ giảng gọi Gemini `generateContent` với số đếm nốt mục tiêu, đúng nhịp, đúng cao độ, bỏ lỡ và thừa.

Để bật **Xin lời khuyên AI**, thêm mục sau vào `backend/LuyenTranh.API/appsettings.json`, điền key mới rồi khởi động lại API. Git bỏ qua file cấu hình này.

```json
"Coaching": {
  "Model": "gemini-flash-latest",
  "ApiKey": "<GEMINI_API_KEY_MOI>"
}
```

Khi đã cấp được mã lượt, client lưu kết quả trước trên thiết bị và thử đồng bộ theo mã đó. Các lượt tập mobile ở tốc độ ngoài 75% và 100%, hoặc bài chỉ có trên thiết bị, lưu cục bộ. App di động đọc tối đa 100 lượt gần nhất từ máy chủ cùng các lượt cục bộ.

### Thử quản trị cục bộ

Khởi động PostgreSQL và chạy migration theo các bước trên. Tạo danh tính thử nghiệm với `dotnet user-jwts` rồi cấp quyền trên cơ sở dữ liệu phát triển.

```powershell
$luyenTranhAccount = [guid]::NewGuid().ToString()
$luyenTranhTokenSettings = Join-Path $env:TEMP 'luyen-tranh-admin-local-settings.json'
'{}' | Set-Content -LiteralPath $luyenTranhTokenSettings
rtk proxy dotnet user-jwts create --project backend/LuyenTranh.API/LuyenTranh.API.csproj --name $luyenTranhAccount --issuer luyen-tranh-local --audience luyen-tranh-local --valid-for 8h --appsettings-file $luyenTranhTokenSettings
"INSERT INTO users (id, role) VALUES ('$luyenTranhAccount', 'admin');" | rtk proxy docker compose -f docker/docker-compose.yml exec -T db psql -U luyen_tranh -d luyen_tranh -v ON_ERROR_STOP=1
```

Chạy API với môi trường `Development` trong một cửa sổ PowerShell.

```powershell
$env:ASPNETCORE_ENVIRONMENT = 'Development'
$env:Auth__Audience = 'luyen-tranh-local'
$env:Authentication__Schemes__Bearer__ValidIssuer = 'luyen-tranh-local'
$env:Authentication__Schemes__Bearer__ValidAudiences__0 = 'luyen-tranh-local'
$env:Cors__AllowedOrigins__0 = 'http://127.0.0.1:4192'
rtk proxy dotnet run --project backend/LuyenTranh.API --no-launch-profile --urls http://127.0.0.1:5180
```

Chạy web trong cửa sổ PowerShell khác rồi mở `http://127.0.0.1:4192/quan-tri`. Lấy lại token bằng `rtk proxy dotnet user-jwts print <id> --project backend/LuyenTranh.API/LuyenTranh.API.csproj --output token`.

```powershell
$env:VITE_API_URL = 'http://127.0.0.1:5180'
rtk proxy pnpm --dir frontend dev --host 127.0.0.1 --port 4192 --strictPort
```

## App Android và iOS

App Flutter nằm trong `mobile/`, gồm thư viện, nghe mẫu, luyện với micro và tiến độ trên thiết bị. [Cách chạy và kiểm thử](mobile/README.md)

### Tập đàn qua card thu âm USB

Nối đầu ra pickup hoặc `LINE OUT` của đàn vào đầu vào trên card thu âm USB. Laptop nhận card qua USB. Trên Android, dùng card tương thích USB Audio và điện thoại hỗ trợ USB host qua cổng dữ liệu hoặc OTG.

1. Trên web, mở **Thiết lập micro** và chọn card trong **Nguồn thu**. Nếu trình duyệt chưa hiện tên card, bấm **Bật và kiểm tra micro**, cấp quyền rồi chọn card.
2. Trên Android, mở bài tập, bấm **Hiệu chỉnh micro**, chọn card trong **Nguồn thu** rồi bấm **Bật và kiểm tra nguồn thu**. Nguồn Android cần thu được PCM mono 48 kHz.
3. Gảy thử một dây, chọn **Hiệu chỉnh 8 nhịp** và gảy theo màn hình. App dùng lại nguồn đã chọn khi bấm **Tập với micro**. Nếu rút card, kết nối lại hoặc chọn nguồn khác rồi thử tiếp.

## Kubernetes cục bộ

[Chạy web, API, PostgreSQL và GoTrue trên kind](k8s/README.md).

## Triển khai Render và Vercel

Dùng nhánh `dev` sau khi merge PR cấu hình deploy. Khi cần thử trước khi merge, chọn nhánh PR ở cả hai dịch vụ.

1. **Render Web Service** — chọn runtime **Docker**, Root Directory `backend`, Dockerfile Path `./Dockerfile`, Docker Build Context `.`, Health Check Path `/health`. API nghe cổng `10000`.
2. **Render Environment** — đặt `ConnectionStrings__Default` theo định dạng Npgsql `Host=...;Port=5432;Database=...;Username=...;Password=...;SSL Mode=Require`. Với Supabase Auth dùng khóa ký bất đối xứng, đặt `Auth__Authority=https://<project-ref>.supabase.co/auth/v1` và `Auth__Audience=authenticated`.
3. **PostgreSQL** — chạy migration từ máy có kết nối tới DB, dùng biến môi trường `ConnectionStrings__Default` trỏ đúng DB deploy. Từ thư mục `backend`, chạy `rtk proxy dotnet tool restore` rồi `rtk proxy dotnet ef database update --project LuyenTranh.Repository`.
4. **Vercel** — import repo với Root Directory `frontend`. Đặt `VITE_API_URL` bằng URL HTTPS của Render, `VITE_AUTH_URL` bằng URL Auth và `VITE_AUTH_PUBLIC_KEY` bằng publishable key nếu dùng Supabase. Deploy lại sau khi đổi biến `VITE_*`.
5. **CORS** — đặt `Cors__AllowedOrigins__0` trên Render bằng origin production của Vercel, dạng `https://<project>.vercel.app` không có dấu `/` cuối. Kiểm tra `/health`, tải lại một route con trên Vercel, rồi đăng nhập và lưu một lượt luyện.
