# Sportly

Seminarski rad iz Razvoja softvera II za 2025/26. Sportly povezuje korisnike koji rezervišu sportske terene s administratorima sportskih centara.

## Plan prema prijavi

- Flutter za Android — pretraga terena, kalendar dostupnosti, rezervacije, PayPal, historija, otkazivanje i refundacije, preporuke po kosinusnoj sličnosti i obavijesti.
- Flutter za Windows — pregled poslovanja, upravljanje terenima, terminima, cijenama, rezervacijama i refundacijama te PDF izvještaji.

## Kontrolna lista za razvoj i predaju

- [x] Tema je uslovno odobrena.
- [ ] U prijavi povezati stavke sadržaja s poglavljima i provjeriti svaki link.
- [ ] Uskladiti poglavlja, prototipe i numeraciju slika s tokom korištenja aplikacije. Prvo prikazati pretragu i filtriranje, zatim detalje terena i rezervaciju.
- [ ] Nakon zadnjeg prototipa dodati zaključak o tome kako rezervacija korisnika utiče na raspored i rad administratora.
- [ ] Uz završeni rad predati ažuriranu prijavu.
- [ ] Provjeriti da model ima najmanje 10 poslovnih tabela bez referentnih tabela.
- [ ] Odvojiti RabbitMQ worker u zaseban Docker servis. Provjeriti pokretanje kroz Docker Compose.
- [ ] Testirati autorizaciju po ulogama i vlasništvu, paginaciju i automatsko osvježavanje obavijesti.
- [ ] Omogućiti preuzimanje i ispis najmanje dva PDF izvještaja.
- [ ] Dokumentovati algoritam preporuke i provjeriti sve funkcionalnosti iz prijave.
- [ ] Objaviti izvorni kod bez tajni. Buildove predati kroz GitHub Release. Za finalnu predaju uključiti Immutable Releases prije objave.
- [ ] Na DLWMS predati link na tačan release. Nakon roka ne mijenjati repozitorij ni release.

## Baza podataka

[Projekt baze 220378](Documentation/Baza.md) · [ER dijagram](Documentation/ER.md) · [SQL shema](Documentation/220378.sql)

## Pokretanje razvojnog okruženja

Za trenutnu verziju potrebni su .NET 8 SDK, SQL Server i PowerShell. Otvoriti terminal u folderu koji sadrži Sportly.sln. Podrazumijevana instanca je Windows LocalDB (localdb)\MSSQLLocalDB. Za lokalni SQL Express po potrebi prije pokretanja postaviti varijablu samo za trenutnu sesiju.

```powershell
$env:ConnectionStrings__Sportly = 'Server=.\SQLEXPRESS;Database=220378;Integrated Security=True;TrustServerCertificate=True'
```

### Lokalna konfiguracija

Pri prvom pokretanju iz korijena projekta napraviti privatni fajl iz predloška. Komande ostavljaju postojeći .env netaknutim. Za PowerShell 5 i 7 koristiti sljedeće.

```powershell
$path = Join-Path (Get-Location) 'Sportly.WebAPI/.env'
if (-not (Test-Path -LiteralPath $path)) {
    $bytes = New-Object byte[] 48
    $rng = [Security.Cryptography.RandomNumberGenerator]::Create()
    try { $rng.GetBytes($bytes) } finally { $rng.Dispose() }
    $template = Get-Content -Raw -LiteralPath "$path.example"
    [IO.File]::WriteAllText($path, $template.Replace('Jwt__Key=', 'Jwt__Key=' + [Convert]::ToBase64String($bytes)))
}
```

Prilagoditi ConnectionStrings__Sportly i SMTP vrijednosti u .env. Varijable procesa imaju prednost. Ne objavljivati .env. Ako se koristi dotnet ef direktno iz Sportly.Services, zadati ConnectionStrings__Sportly u sesiji. Za već kreiranu bazu 220378 ponoviti komandu s --init-demo radi nove migracije AccountSecurity. Ona dodaje SecurityStamp postojećim računima. Kreirani tereni i termini ostaju u bazi.

Za LocalDB preskočiti postavku za SQLEXPRESS. Koristiti zasebnu razvojnu bazu bez postojećih poslovnih podataka.

```powershell
dotnet restore Sportly.sln
dotnet build Sportly.sln
dotnet run --project Sportly.WebAPI --launch-profile Sportly -- --init-demo
dotnet run --project Sportly.WebAPI --launch-profile Sportly
```

Treća komanda primjenjuje EF migracije, zatim u transakciji puni praznu bazu 220378 i završava proces. Ne pokretati ručno Documentation/220378.sql. Ako već postoje korisnici, centri ili gradovi, početni podaci se preskaču. Četvrta komanda pokreće API. Provjera baze na http://localhost:5000/health zahtijeva Bearer token.

| Testni račun | Korisničko ime | Lozinka |
|---|---|---|
| Desktop administrator | desktop | test |
| Mobilni klijent | mobile | test |

Nalozi su samo za razvoj. Prijava kroz API je dostupna. Flutter klijenti slijede. Lozinke u bazi su BCrypt hash vrijednosti. Testni podaci uključuju 12 terena, 7.560 satnih termina od 14 dana prije do 30 dana poslije inicijalizacije, 228 rezervacija, 216 pokušaja naplate, 12 povrata i 168 recenzija. Galerije koriste lokalne SVG ilustracije. Podaci s prefiksom DEMO predstavljaju historiju za testiranje izvještaja i ne smiju se slati PayPal servisu. Stvarna sandbox integracija slijedi u modulu plaćanja.

Worker je početni .NET host bez RabbitMQ potrošača. Pokreće se zasebno komandom `dotnet run --project Sportly.Worker`.

## Provjera API-ja

Swagger UI je u razvojnom okruženju na http://localhost:5000/swagger. Nakon pokretanja API-ja, u drugom PowerShell prozoru može se provjeriti prijava bez ispisa tokena.

```powershell
$api = 'http://localhost:5000/api'
$body = @{username='mobile'; password='test'} | ConvertTo-Json
$login = Invoke-RestMethod -Method Post -Uri "$api/auth/login" -Body $body -ContentType 'application/json'
$headers = @{Authorization = "Bearer $($login.token)"}
Invoke-RestMethod "$api/auth/me" -Headers $headers
Invoke-RestMethod "$api/Cities?page=1&pageSize=10&includeTotalCount=true" -Headers $headers
Invoke-RestMethod "$api/auth/logout" -Method Post -Headers $headers
```

U Swaggeru izvršiti POST /api/auth/login i u Authorize → Bearer unijeti samo vrijednost token. JWT traje 30 minuta. Odjava, promjena lozinke ili deaktivacija prekidaju sve sesije računa. Identitet za vlastiti profil dolazi iz JWT-a.

| Ruta pod /api | Pristup i namjena |
|---|---|
| POST auth/register | Javno kreiranje klijenta. Nije dozvoljeno slati ulogu. |
| POST auth/login | Korisničko ime i lozinka u JSON tijelu. |
| POST auth/login/email | Početak prijave za oporavak. JSON s poljem email. Za poznat i nepoznat račun odgovor je 202 pri ispravnom SMTP-u. |
| POST auth/reset-password | Zaglavlje X-Recovery-Code, tijelo s newPassword i confirmPassword. Kod vrijedi 15 minuta, jednom i samo za ovu rutu. |
| GET i PUT auth/me | Vlastiti profil, ime, prezime i preferirani raspon cijena. |
| PUT auth/password | currentPassword, newPassword i confirmPassword. |
| POST auth/logout | Poništavanje sesija na serveru. |
| Users | Administratorska pretraga, unos, izmjena i deaktivacija drugih korisnika. Filteri query, active, roleId. |
| Cities, Sports, Amenities, BookingStatuses, PaymentStatuses, RefundStatuses, PaymentMethods | Čitanje uz prijavu. Pisanje samo za Admin. |
| Roles | Samo Admin. Sistemske uloge su zaštićene. |

Liste podržavaju query, page od 1, pageSize od 1 do 100 i includeTotalCount. Detalji, izmjena i brisanje koriste /{id}. Sistemski kodovi i ID vrijednosti imaju fiksno značenje. Dodatni statusi u šifarniku ne uvode nove poslovne prelaze.

Za oporavak lozinke podesiti SMTP server, port, STARTTLS i pošiljaoca te po potrebi korisničko ime i lozinku. Bez SMTP konfiguracije API vraća 503. Testne adrese example.invalid ne primaju poruke. Za provjeru stvarne dostave koristiti vlastitu testnu adresu. Kod se ne vraća u odgovoru.

Pokrenuti `dotnet test Sportly.sln` za HTTP integracijske testove nad EF InMemory bazom i testnim poštanskim servisom. SQL Server ograničenja i stvarna dostava poruka provjeravaju se zasebno.
