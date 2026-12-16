namespace Sportly.Services;

public class BusinessException(string message, int status = 400) : Exception(message)
{
    public int Status { get; } = status;
}
public sealed class NotFoundException() : BusinessException("Zapis nije pronađen.", 404);
public sealed class ConflictException(string message) : BusinessException(message, 409);
