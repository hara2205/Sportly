using Microsoft.EntityFrameworkCore;
using SixLabors.ImageSharp;
using SixLabors.ImageSharp.Formats;
using SixLabors.ImageSharp.Formats.Jpeg;
using SixLabors.ImageSharp.Processing;
using Sportly.Model;
using Sportly.Services.Database;

namespace Sportly.Services.Catalog;

public record GalleryPaths(string Uploads, string Demo);

public sealed class GalleryService(SportlyContext db, ICurrentUser actor, GalleryPaths paths)
{
    public const int MaxBytes = 5 * 1024 * 1024;
    private static bool IsUpload(string name) =>
        name.EndsWith(".jpg", StringComparison.Ordinal) && Guid.TryParseExact(name[..^4], "N", out _);

    public async Task<PageResult<PhotoDto>> ListAsync(int courtId, BaseSearchObject page, CancellationToken ct)
    {
        await db.RequireCourtAsync(courtId, actor.IsAdmin, ct);
        return await db.CourtPhotos.Where(p => p.CourtId == courtId)
            .OrderByDescending(p => p.IsPrimary).ThenBy(p => p.Id)
            .Select(p => new PhotoDto(p.Id, p.CourtId, p.IsPrimary)).PageAsync(page, ct);
    }

    private async Task<CourtPhoto> FindAsync(int courtId, int id, CancellationToken ct) =>
        await db.CourtPhotos.SingleOrDefaultAsync(p => p.Id == id && p.CourtId == courtId, ct)
            ?? throw new NotFoundException();

    public async Task<PhotoContent> ReadAsync(int courtId, int id, bool thumbnail, CancellationToken ct)
    {
        await db.RequireCourtAsync(courtId, actor.IsAdmin, ct);
        var item = await FindAsync(courtId, id, ct);
        string name = thumbnail ? item.ThumbnailPath : item.Path;
        bool demo = System.Text.RegularExpressions.Regex.IsMatch(name, @"^/demo/court-[0-3]-[01]\.svg$");
        if (!demo && !IsUpload(name)) throw new NotFoundException();
        var filename = demo ? Path.Combine(paths.Demo, Path.GetFileName(name)) : Path.Combine(paths.Uploads, name);
        if (!File.Exists(filename)) throw new NotFoundException();
        return new(await File.ReadAllBytesAsync(filename, ct), demo ? "image/svg+xml" : "image/jpeg");
    }

    internal static async Task<Image> DecodeAsync(Stream stream, string mime, CancellationToken ct)
    {
        try
        {
            var options = new DecoderOptions { MaxFrames = 1, SkipMetadata = true };
            var format = await Image.DetectFormatAsync(stream, ct);
            if (format.DefaultMimeType != mime || mime is not ("image/jpeg" or "image/png"))
                throw new BusinessException("Sadržaj mora odgovarati tipu JPEG ili PNG.");
            stream.Position = 0;
            var info = await Image.IdentifyAsync(options, stream, ct);
            if ((long)info.Width * info.Height > 16000000 || info.Width > 8192 || info.Height > 8192)
                throw new BusinessException("Slika može imati najviše 16 megapiksela i 8192 piksela po stranici.");
            stream.Position = 0;
            return await Image.LoadAsync(options, stream, ct);
        }
        catch (Exception ex) when (ex is UnknownImageFormatException or InvalidImageContentException or NotSupportedException)
        {
            throw new BusinessException("Datoteka nije ispravna JPEG ili PNG slika.");
        }
    }

    internal async Task SaveAsync(Image image, int size, string name, CancellationToken ct)
    {
        if (image.Width > size || image.Height > size)
            image.Mutate(c => c.Resize(new ResizeOptions { Mode = ResizeMode.Max, Size = new Size(size,size) }));
        await image.SaveAsJpegAsync(Path.Combine(paths.Uploads, name), new JpegEncoder { Quality = 85 }, ct);
    }

    public async Task<PhotoDto> UploadAsync(int courtId, Stream stream, string mime, CancellationToken ct)
    {
        if (stream.Length is <= 0 or > MaxBytes) throw new BusinessException("Dopuštena veličina je do 5 MB.");
        await db.RequireCourtAsync(courtId, true, ct);
        using var image = await DecodeAsync(stream, mime, ct);
        Directory.CreateDirectory(paths.Uploads);
        var photo = new CourtPhoto { CourtId = courtId, Path = $"{Guid.NewGuid():N}.jpg",
            ThumbnailPath = $"{Guid.NewGuid():N}.jpg" };
        try
        {
            await SaveAsync(image, 1600, photo.Path, ct);
            await SaveAsync(image, 320, photo.ThumbnailPath, ct);
            await using var tx = await db.BeginCatalogAsync(ct);
            photo.IsPrimary = !await db.CourtPhotos.AnyAsync(p => p.CourtId == courtId && p.IsPrimary, ct);
            db.Add(photo);
            await db.SaveChangesAsync(ct);
            if (tx != null) await tx.CommitAsync(ct);
            return new(photo.Id, courtId, photo.IsPrimary);
        }
        catch
        {
            DeleteFiles(photo);
            throw;
        }
    }

    private void DeleteFiles(CourtPhoto photo)
    {
        foreach (var file in new[] { photo.Path, photo.ThumbnailPath })
            if (IsUpload(file)) File.Delete(Path.Combine(paths.Uploads, file));
    }

    public async Task SetPrimaryAsync(int courtId, int id, CancellationToken ct)
    {
        await using var tx = await db.BeginCatalogAsync(ct);
        var target = await FindAsync(courtId, id, ct);
        if (target.IsPrimary) return;
        var old = await db.CourtPhotos.SingleOrDefaultAsync(p => p.CourtId == courtId && p.IsPrimary, ct);
        if (old != null)
        {
            old.IsPrimary = false;
            await db.SaveChangesAsync(ct);
        }
        target.IsPrimary = true;
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
    }

    public async Task DeleteAsync(int courtId, int id, CancellationToken ct)
    {
        await using var tx = await db.BeginCatalogAsync(ct);
        var photo = await FindAsync(courtId, id, ct);
        if (photo.IsPrimary && (await db.Courts.AnyAsync(c => c.Id == courtId && c.Active, ct)
            || await db.CourtPhotos.AnyAsync(p => p.CourtId == courtId && p.Id != id, ct)))
            throw new ConflictException("Prvo odaberite drugu glavnu sliku ili deaktivirajte teren ako je ovo jedina slika.");
        db.Remove(photo);
        await db.SaveChangesAsync(ct);
        if (tx != null) await tx.CommitAsync(ct);
        DeleteFiles(photo);
    }
}
