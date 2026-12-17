using System.Globalization;
using QuestPDF.Fluent;
using QuestPDF.Helpers;
using QuestPDF.Infrastructure;
using Sportly.Model;

namespace Sportly.Services;

internal static class ReportPdf
{
    private const string Ink = "#122F40", Teal = "#006F63";
    private static readonly CultureInfo Locale = CultureInfo.GetCultureInfo("bs-Latn-BA");
    private static string Number(decimal value) => value.ToString("N2", Locale);
    private static string Method(int id) => id == PaymentMethods.PayPal ? "PayPal Sandbox" : "Gotovina";
    private static string Percent(decimal? value) => value.HasValue ? Number(value.Value) + " %" : "Nema ponude";

    private static byte[] Render(string title, string period, string[] labels, string[] values,
        Action<ColumnDescriptor> body) => Document.Create(doc => doc.Page(page =>
    {
        page.Size(PageSizes.A4);
        page.Margin(36);
        page.DefaultTextStyle(s => s.FontFamily("Lato").FontSize(10).FontColor(Ink));
        page.Header().PaddingBottom(18).Column(c =>
        {
            c.Item().Text("SPORTLY     /     ADMINISTRACIJA").Bold().FontColor(Teal).FontSize(9);
            c.Item().PaddingVertical(6).Text(title).Bold().FontSize(23);
            c.Item().Text(period);
        });
        page.Content().Column(c =>
        {
            c.Spacing(10);
            c.Item().Row(row =>
            {
                row.Spacing(6);
                for (int i = 0; i < labels.Length; i++)
                {
                    int index = i;
                    row.RelativeItem().Background("#E7F5F1").Padding(10).Column(card =>
                    {
                        card.Item().Text(labels[index]).FontSize(9).FontColor(Teal);
                        card.Item().PaddingTop(3).Text(values[index]).Bold().FontSize(15);
                    });
                }
            });
            body(c);
        });
        page.Footer().BorderTop(1).BorderColor("#D1DFE4").PaddingTop(8).Row(row =>
        {
            row.RelativeItem().Text("Sportly    /    Europe/Sarajevo").FontSize(9);
            row.AutoItem().Text(t => { t.CurrentPageNumber(); t.Span("  /  "); t.TotalPages(); });
        });
    })).GeneratePdf();

    private static void Grid(ColumnDescriptor column, string title, string[] headers, float[] widths,
        IEnumerable<string[]> data)
    {
        var rows = data.ToList();
        column.Item().EnsureSpace(68).Column(section =>
        {
            section.Item().PaddingVertical(6).Text(title).Bold().FontSize(13);
            if (rows.Count == 0)
            {
                section.Item().Text("Nema zapisa u odabranom periodu.").Italic();
                return;
            }
            section.Item().Table(table =>
            {
                table.ColumnsDefinition(cols => { foreach (var width in widths) cols.RelativeColumn(width); });
                table.Header(h =>
                {
                    foreach (string label in headers)
                        h.Cell().Background(Ink).Padding(6).Text(label).FontColor("#FFFFFF").Bold().FontSize(9);
                });
                int index = 0;
                foreach (var row in rows)
                {
                    string color = index++ % 2 == 0 ? "#F0F5F7" : "#FFFFFF";
                    table.Cell().ColumnSpan((uint)widths.Length).PreventPageBreak().Background(color).Row(line =>
                    {
                        for (int i = 0; i < widths.Length; i++)
                            line.RelativeItem(widths[i]).PaddingHorizontal(6).PaddingVertical(3).Text(row[i]).FontSize(9);
                    });
                }
            });
        });
    }

    public static byte[] Finance(string period, List<Movement> rows)
    {
        decimal gross = rows.Sum(x => x.Paid), returned = rows.Sum(x => x.Returned);
        return Render("Finansije i refundacije", period,
            ["Naplaćeno · EUR", "Vraćeno · EUR", "Neto · EUR"],
            [Number(gross), Number(returned), Number(gross - returned)], c =>
            {
                c.Item().Text("Naplate i povrati ulaze u obračun na dan izvršenja. Storno samo po sebi ne umanjuje prihod.");
                Grid(c, "Promet po terenu i načinu plaćanja", ["Centar / teren", "Način", "Bruto", "Povrat", "Neto"],
                    [3, 1.7f, 1.2f, 1.2f, 1.2f], rows.Where(x => x.Paid != 0 || x.Returned != 0)
                    .GroupBy(x => (x.CourtId, x.Court, x.Method)).OrderBy(g => g.Key.Court).ThenBy(g => g.Key.Method)
                    .Select(g => new[] { g.Key.Court, Method(g.Key.Method), Number(g.Sum(x => x.Paid)),
                        Number(g.Sum(x => x.Returned)), Number(g.Sum(x => x.Paid - x.Returned)) }));
                Grid(c, "Storniranja i izvršeni povrati", ["Datum i vrijeme", "Rezervacija / teren", "Događaj i razlog", "Povrat (EUR)"],
                    [1.6f, 2.5f, 3, 1.3f], rows.Where(x => x.Detail != null).OrderBy(x => x.At)
                    .Select(x => new[] { ReportService.Local(x.At).ToString("dd.MM.yyyy. HH:mm"),
                        $"#{x.BookingId} · {x.Court} · {Method(x.Method)}", x.Detail!,
                        x.Returned > 0 ? Number(x.Returned) : "—" }));
            });
    }

    public static byte[] CapacityReport(string period, List<Capacity> rows)
    {
        int offered = rows.Sum(x => x.Offered), occupied = rows.Sum(x => x.Occupied);
        return Render("Iskorištenost kapaciteta", period,
            ["Ponuđeni termini", "Zauzeti termini", "Popunjenost"],
            [offered.ToString(), occupied.ToString(), Percent(Capacity.Rate(occupied, offered))], c =>
            {
                c.Item().Text("Zauzeti su termini s potvrđenom ili završenom rezervacijom. Sat označava početak termina.");
                Grid(c, "Pregled po sportu", ["Sport", "Ponuđeno", "Zauzeto", "Popunjenost"], [3, 1.4f, 1.4f, 1.8f],
                    rows.GroupBy(x => x.Sport).Select(g => new[] { g.Key, g.Sum(x => x.Offered).ToString(),
                        g.Sum(x => x.Occupied).ToString(), Percent(Capacity.Rate(g.Sum(x => x.Occupied), g.Sum(x => x.Offered))) }));
                Grid(c, "Pregled po satima", ["Sport", "Početak", "Ponuđeno", "Zauzeto", "Popunjenost"], [2, 1, 1.3f, 1.3f, 1.6f],
                    rows.Select(x => new[] { x.Sport, $"{x.Hour:00}:00", x.Offered.ToString(), x.Occupied.ToString(), Percent(x.Percent) }));
            });
    }
}
