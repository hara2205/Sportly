using System.Globalization;
using Sportly.Model;

namespace Sportly.Services.Recommendations;

public record SearchSignal(int? SportId, int? CityId, string? Query, decimal? MaxPrice, decimal? MinRating);
public record BookingSignal(int SportId, int CityId, decimal Amount);
public record Preferences(IReadOnlySet<int> Favorites, decimal? MinPrice, decimal? MaxPrice,
    IReadOnlyList<SearchSignal> Searches, IReadOnlyList<BookingSignal> Bookings);

public sealed class CosineRecommender
{
    private readonly Preferences profile;
    private readonly Dictionary<int,double> sports = new(), cities = new(), prices = new();
    private readonly string[] terms;
    private readonly decimal[] limits;
    private readonly decimal[] minimums;
    private readonly bool budget;
    public bool HasProfile { get; }

    private static int Band(decimal price) => price < 15 ? 0 : price < 25 ? 1 : price < 40 ? 2 : 3;
    private static void Add(Dictionary<int,double> values, int key, double points) =>
        values[key] = values.GetValueOrDefault(key) + points;

    private static void Normalize(Dictionary<int,double> values)
    {
        var length = Math.Sqrt(values.Values.Sum(v => v*v));
        foreach (var key in values.Keys.ToArray()) values[key] /= length;
    }

    public CosineRecommender(Preferences preferences)
    {
        profile = preferences;
        foreach (var id in profile.Favorites) Add(sports,id,4);
        foreach (var b in profile.Bookings)
        {
            Add(sports,b.SportId,2);
            Add(cities,b.CityId,2);
            Add(prices,Band(b.Amount),1);
        }
        foreach (var s in profile.Searches)
        {
            if (s.SportId.HasValue) Add(sports,s.SportId.Value,1);
            if (s.CityId.HasValue) Add(cities,s.CityId.Value,1);
        }
        Normalize(sports);
        Normalize(cities);
        Normalize(prices);
        terms = profile.Searches.Where(s => !string.IsNullOrWhiteSpace(s.Query)).Select(s => s.Query!.Trim()).ToArray();
        limits = profile.Searches.Where(s => s.MaxPrice.HasValue).Select(s => s.MaxPrice!.Value).ToArray();
        minimums = profile.Searches.Where(s => s.MinRating > 0).Select(s => s.MinRating!.Value).ToArray();
        budget = profile.MinPrice.HasValue || profile.MaxPrice.HasValue;
        HasProfile = budget || sports.Count + cities.Count + terms.Length + limits.Length + minimums.Length > 0;
    }

    public RecommendedCourt Score(CourtDto court)
    {
        if (!HasProfile) return new(court,null,[]);
        var parts = new List<RecommendationReason>();
        double normSquared = 0;

        // Each active block has unit length in U and C before scaling by sqrt(weight).
        // Blocks are orthogonal, so the full vector norms have the same squared length.
        void Block(string feature, double weight, double dot, string explanation)
        {
            normSquared += weight;
            if (dot > 0) parts.Add(new(feature, explanation, weight*dot));
        }

        if (sports.Count > 0)
        {
            var n = profile.Bookings.Count(b => b.SportId == court.SportId);
            var s = profile.Searches.Count(x => x.SportId == court.SportId);
            var reasons = new List<string>();
            if (profile.Favorites.Contains(court.SportId)) reasons.Add("među omiljenim sportovima");
            if (n > 0) reasons.Add($"rezervacije {n}/{profile.Bookings.Count}");
            if (s > 0) reasons.Add($"broj pretraga po sportu {s}");
            Block("sport",4,sports.GetValueOrDefault(court.SportId),$"{court.Sport} — {string.Join(", ", reasons)}.");
        }
        if (cities.Count > 0)
        {
            int n = profile.Bookings.Count(b => b.CityId == court.CityId);
            int s = profile.Searches.Count(x => x.CityId == court.CityId);
            var evidence = n > 0 ? $"{n} od {profile.Bookings.Count} rezervacija u ovom gradu" : "";
            if (s > 0) evidence += (n > 0 ? ", " : "") + $"broj pretraga po gradu {s}";
            Block("city",3,cities.GetValueOrDefault(court.CityId),$"{court.City} — {evidence}.");
        }
        if (terms.Length > 0)
        {
            int hits = terms.Count(t => court.Name.Contains(t,StringComparison.OrdinalIgnoreCase));
            Block("name",1,(double)hits/terms.Length,$"Naziv odgovara tekstu {hits} od {terms.Length} pretraga.");
        }
        var price = court.PriceFrom;
        if (budget)
        {
            bool fits = price.HasValue && (!profile.MinPrice.HasValue || price >= profile.MinPrice)
                && (!profile.MaxPrice.HasValue || price <= profile.MaxPrice);
            Block("budget",2,fits ? 1 : 0,$"Početna cijena od {price:0.00} EUR po satu odgovara rasponu iz profila.");
        }
        if (prices.Count > 0)
        {
            int band = price.HasValue ? Band(price.Value) : -1;
            int hits = profile.Bookings.Count(b => Band(b.Amount) == band);
            Block("bookedPrice",1,prices.GetValueOrDefault(band),
                $"Početna satnica je u istom cjenovnom razredu kao {hits} od {profile.Bookings.Count} rezervacija.");
        }
        if (limits.Length > 0)
        {
            int hits = limits.Count(max => price <= max);
            Block("searchedPrice",1,(double)hits/limits.Length,
                $"Početna satnica je unutar limita iz {hits} od {limits.Length} pretraga s cijenom.");
        }
        if (minimums.Length > 0)
        {
            int hits = minimums.Count(min => court.AverageRating >= (double)min);
            Block("searchedRating",1,(double)hits/minimums.Length,
                $"Ocjena zadovoljava minimum iz {hits} od {minimums.Length} pretraga s ocjenom.");
        }
        var rating = Math.Clamp(court.AverageRating ?? 0,0,5);
        Block("rating",1,rating/5,$"Prosjek recenzija nakon završenih termina je {rating.ToString("0.##",CultureInfo.InvariantCulture)}/5.");
        var reasonsByScore = parts.Select(p => p with { Contribution = p.Contribution/normSquared })
            .OrderByDescending(p => p.Contribution).ToArray();
        return new(court, Math.Min(1,reasonsByScore.Sum(p => p.Contribution)),reasonsByScore);
    }
}
