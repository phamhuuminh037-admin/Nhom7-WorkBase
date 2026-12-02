namespace StationOp.API.Services;

public interface IPasswordResetEmailSender
{
    Task SendAsync(string email, string resetUrl, CancellationToken cancellationToken = default);
}
