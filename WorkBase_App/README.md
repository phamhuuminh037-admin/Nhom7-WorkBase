# WorkBase

Nền tảng quản lý công việc và vận hành đa địa điểm, dùng chung Flutter Mobile/Web và ASP.NET Core 8.

## Điểm khác biệt

- Một frontend Flutter cho Android/iOS và trình duyệt.
- Không sử dụng Web Admin riêng.
- Onboarding chọn mẫu áp dụng cho:
  - kỹ thuật và vận hành;
  - chuỗi khách sạn;
  - chuỗi cửa hàng;
  - nhà xưởng/nhà máy;
  - chuỗi trang trại.
- Mẫu lưu cấu hình tên địa điểm, tài sản, đối tác và các loại công việc định kỳ.
- Quản lý hồ sơ nhân viên: xem, thêm và sửa ngay trong ứng dụng.
- Nhiệm vụ, phân công nhiều người, báo cáo, đối tác, tài sản, lưu trữ và lịch sử.

## Cấu trúc

- `StationOp.API/StationOp.API`: backend ASP.NET Core 8.
- `softwave  MOBIE APP/untitled`: Flutter Mobile/Web.
- `deploy-web-mobile.ps1`: build Flutter Web và chép vào `wwwroot`.

## Cấu hình

Không sao chép chứng chỉ, dữ liệu upload hoặc thông tin bí mật trong bản này. Cấu hình qua biến môi trường/User Secrets:

- `ConnectionStrings__DefaultConnection`
- `Jwt__Key`
- `Jwt__Issuer`
- `Jwt__Audience`
- `HttpsCert__FileName`
- `HttpsCert__Password`
- `Smtp__Host`
- `Smtp__Port`
- `Smtp__Username`
- `Smtp__Password`
- `Smtp__From`
- `PublicWebUrl`

Sau đăng nhập lần đầu, Admin chọn mẫu tổ chức và nhập tên tổ chức. Cấu hình được lưu tại:

`StationOp.API/StationOp.API/App_Data/workspace-config.json`

## Chạy backend

```powershell
Set-Location "StationOp.API\StationOp.API"
dotnet run
```

Backend mặc định dùng HTTP cổng `5269`; HTTPS cổng `7290` được bật khi có chứng chỉ và mật khẩu hợp lệ.

## Chạy Flutter Web

```powershell
Set-Location "softwave  MOBIE APP\untitled"
flutter pub get
flutter run -d chrome
```

Khi Web chạy cùng backend, API sử dụng đúng origin hiện tại.

## API cấu hình mẫu

- `GET /api/WorkspaceConfiguration`
- `GET /api/WorkspaceConfiguration/templates`
- `POST /api/WorkspaceConfiguration` (JWT hợp lệ; sau khi cấu hình chỉ Admin được đổi)
