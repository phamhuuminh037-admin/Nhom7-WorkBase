using System.Net;
using System.Net.Mail;

namespace StationOp.API.Services;

public sealed class SmtpPasswordResetEmailSender : IPasswordResetEmailSender
{
    private readonly IConfiguration _configuration;

    public SmtpPasswordResetEmailSender(IConfiguration configuration)
    {
        _configuration = configuration;
    }

    public async Task SendAsync(
        string email,
        string resetUrl,
        CancellationToken cancellationToken = default)
    {
        var smtp = _configuration.GetSection("Smtp");
        var host = smtp["Host"];
        var from = smtp["From"];
        if (string.IsNullOrWhiteSpace(host) || string.IsNullOrWhiteSpace(from))
            throw new InvalidOperationException("Thiếu cấu hình Smtp:Host hoặc Smtp:From.");

        if (!int.TryParse(smtp["Port"], out var port) || port is < 1 or > 65535)
            throw new InvalidOperationException("Smtp:Port phải là một số cổng hợp lệ.");

        if (!bool.TryParse(smtp["EnableSsl"], out var enableSsl))
            enableSsl = true;

        using var message = new MailMessage(from, email)
        {
            Subject = "WorkBase - Đặt lại mật khẩu",
            Body = $"WorkBase đã nhận được yêu cầu đặt lại mật khẩu.\n\n" +
                   $"Mở liên kết sau trong vòng 30 phút:\n{resetUrl}\n\n" +
                   "Nếu bạn không yêu cầu đặt lại mật khẩu, hãy bỏ qua email này.",
        };

        using var client = new SmtpClient(host, port)
        {
            EnableSsl = enableSsl,
            UseDefaultCredentials = false,
        };

        var username = smtp["Username"];
        var password = smtp["Password"];
        if (!string.IsNullOrWhiteSpace(username))
            client.Credentials = new NetworkCredential(username, password);

        cancellationToken.ThrowIfCancellationRequested();
        await client.SendMailAsync(message);
    }
}
