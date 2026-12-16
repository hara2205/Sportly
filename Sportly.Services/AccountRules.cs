using System.Text;
using Sportly.Model;
using Crypt = BCrypt.Net.BCrypt;

namespace Sportly.Services;

internal static class AccountRules
{
    internal static void ValidateProfile(ProfileRequest request)
    {
        if (request.FirstName.Trim().Length < 2 || request.LastName.Trim().Length < 2)
            throw new BusinessException("Ime i prezime moraju imati barem dva znaka.");
        if (request.MinPrice > request.MaxPrice)
            throw new BusinessException("Minimalna cijena ne može biti veća od maksimalne.");
    }

    internal static string PasswordHash(string password)
    {
        if (password.Trim().Length < 8 || Encoding.UTF8.GetByteCount(password) > 72)
            throw new BusinessException("Lozinka mora imati najmanje 8 znakova i najviše 72 UTF-8 bajta.");
        return Crypt.HashPassword(password);
    }
}
