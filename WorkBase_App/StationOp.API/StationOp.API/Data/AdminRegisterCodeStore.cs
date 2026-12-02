using System;
using System.IO;

namespace StationOp.API.Data
{
    // Lưu mã xác nhận đăng ký tài khoản Admin ra FILE TEXT, KHÔNG lưu trong Database.
    // Lý do: yêu cầu nghiệp vụ là dù toàn bộ DB (kể cả bảng USERS) bị xóa/reset,
    // chức năng đăng ký Admin vẫn phải hoạt động để tạo lại tài khoản vào hệ thống.
    // Nếu lưu mã này trong DB thì khi xóa DB sẽ mất luôn mã, không ai đăng ký được nữa.
    //
    // File vật lý: App_Data/admin_register_code.txt (tự tạo thư mục nếu chưa có).
    // Nếu chưa từng có file (lần chạy đầu tiên, hoặc sau khi xóa nhầm file) -> mặc định "admin".
    public static class AdminRegisterCodeStore
    {
        private static readonly string FilePath =
            Path.Combine(AppContext.BaseDirectory, "App_Data", "admin_register_code.txt");

        private const string DefaultCode = "admin";

        public static string GetCode()
        {
            try
            {
                if (File.Exists(FilePath))
                {
                    var value = File.ReadAllText(FilePath).Trim();
                    if (!string.IsNullOrEmpty(value)) return value;
                }
            }
            catch
            {
                // Đọc file lỗi (quyền truy cập, ổ đĩa...) -> rơi về mặc định thay vì chặn đăng ký.
            }
            return DefaultCode;
        }

        public static void SetCode(string newCode)
        {
            if (string.IsNullOrWhiteSpace(newCode))
                throw new ArgumentException("Mã xác nhận không được để trống");

            var dir = Path.GetDirectoryName(FilePath)!;
            Directory.CreateDirectory(dir);
            File.WriteAllText(FilePath, newCode.Trim());
        }
    }
}
