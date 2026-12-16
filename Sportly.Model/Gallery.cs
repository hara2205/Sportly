namespace Sportly.Model;

public record PhotoDto(int Id, int CourtId, bool IsPrimary);
public record PhotoContent(byte[] Bytes, string ContentType);
