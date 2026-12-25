namespace Sportly.WebAPI;

public static class SandboxReturns
{
    public static void MapSandboxReturns(this WebApplication app)
    {
        if (!app.Environment.IsDevelopment()) return;
        app.MapGet("/paypal/return", (HttpContext context) => Page(context, false)).ExcludeFromDescription();
        app.MapGet("/paypal/cancel", (HttpContext context) => Page(context, true)).ExcludeFromDescription();
    }

    private static IResult Page(HttpContext context, bool cancelled)
    {
        context.Response.Headers.CacheControl = "no-store";
        context.Response.Headers["Referrer-Policy"] = "no-referrer";
        context.Response.Headers["Content-Security-Policy"] = "default-src 'none'; style-src 'unsafe-inline'; frame-ancestors 'none'";
        var route = cancelled ? "cancel" : "return";
        var title = cancelled ? "Plaćanje je prekinuto" : "Povratak s PayPala";
        var message = cancelled ? "Vrati se u Sportly i provjeri rezervaciju. Prekid plaćanja ne otkazuje rezervaciju."
            : "Vrati se u Sportly radi provjere uplate. Rezervacija je potvrđena tek kada Sportly provjeri naplatu na PayPalu.";
        return Results.Content($$"""
            <!doctype html><html lang="bs"><meta charset="utf-8">
            <meta name="viewport" content="width=device-width, initial-scale=1">
            <title>Sportly · Sandbox</title>
            <style>body{background:#102c38;color:#f5faf7;font:18px/1.55 system-ui;margin:12vh auto;padding:24px;max-width:540px}
            a,strong{color:#86edc7}h1{line-height:1.1}</style>
            <strong>Sportly · PayPal Sandbox</strong><h1>{{title}}</h1><p>{{message}}</p><a href="sportly://paypal/{{route}}">Vrati se u Sportly</a></html>
            """, "text/html; charset=utf-8");
    }
}
