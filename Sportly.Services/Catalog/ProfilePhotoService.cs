using Microsoft.EntityFrameworkCore;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.Processing;
using Microsoft.Extensions.Logging;
using Sportly.Services.Database;

namespace Sportly.Services.Catalog;

public sealed class ProfilePhotoService(SportlyContext db, ICurrentUser actor, GalleryPaths paths,
    GalleryService images, ILogger<ProfilePhotoService> logger)
{
    private string? PathFor(string? key, int? userId = null)
    {
        var prefix = $"user-{userId ?? actor.Id}-";
        if (key == null || key.Length != prefix.Length + 36 ||
            !key.StartsWith(prefix, StringComparison.Ordinal) || !key.EndsWith(".jpg", StringComparison.Ordinal) ||
            !Guid.TryParseExact(key[prefix.Length..^4], "N", out _)) return null;
        return Path.Combine(paths.Uploads, key);
    }

    public async Task<byte[]> ThumbnailAsync(int id, CancellationToken ct)
    {
        var key = await db.Users.Where(u => u.Id == id).Select(u => u.PhotoPath).SingleOrDefaultAsync(ct);
        var file = PathFor(key, id);
        if (file == null || !File.Exists(file)) throw new NotFoundException();
        try
        {
            using var image = await Image.LoadAsync(file, ct);
            image.Mutate(x => x.Resize(new ResizeOptions { Mode = ResizeMode.Max, Size = new Size(96,96) }));
            using var buffer = new MemoryStream();
            await image.SaveAsJpegAsync(buffer, ct);
            return buffer.ToArray();
        }
        catch (FileNotFoundException) { throw new NotFoundException(); }
    }

    public async Task<byte[]> ReadAsync(CancellationToken ct)
    {
        var key = await db.Users.Where(u => u.Id == actor.Id).Select(u => u.PhotoPath).SingleOrDefaultAsync(ct);
        var file = PathFor(key);
        if (file == null || !File.Exists(file)) throw new NotFoundException();
        try { return await File.ReadAllBytesAsync(file, ct); }
        catch (FileNotFoundException) { throw new NotFoundException(); }
    }

    public async Task UploadAsync(Stream stream, string mime, CancellationToken ct)
    {
        if (stream.Length is <= 0 or > GalleryService.MaxBytes)
            throw new BusinessException("Dopuštena veličina je do 5 MB.");
        using var image = await GalleryService.DecodeAsync(stream, mime, ct);
        Directory.CreateDirectory(paths.Uploads);
        var next = $"user-{actor.Id}-{Guid.NewGuid():N}.jpg";
        try
        {
            await images.SaveAsync(image, 512, next, ct);
            await ReplaceAsync(next, ct);
        }
        catch
        {
            Cleanup(next);
            throw;
        }
    }

    public Task DeleteAsync(CancellationToken ct) => ReplaceAsync(null, ct);

    private async Task ReplaceAsync(string? next, CancellationToken ct)
    {
        await using var tx = await db.BeginCatalogAsync(ct);
        var user = await db.Users.SingleOrDefaultAsync(u => u.Id == actor.Id, ct) ?? throw new NotFoundException();
        var previous = user.PhotoPath;
        user.PhotoPath = next;
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        Cleanup(previous);
    }

    private void Cleanup(string? key)
    {
        if (PathFor(key) is not string file) return;
        try { File.Delete(file); }
        catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
        {
            logger.LogWarning(ex, "Brisanje stare fotografije korisnika {UserId} nije uspjelo.", actor.Id);
        }
    }
}
