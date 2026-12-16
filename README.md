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

Za LocalDB preskočiti prethodnu komandu. Koristiti zasebnu razvojnu bazu bez postojećih poslovnih podataka.

```powershell
dotnet restore Sportly.sln
dotnet build Sportly.sln
dotnet run --project Sportly.WebAPI --launch-profile Sportly -- --init-demo
dotnet run --project Sportly.WebAPI --launch-profile Sportly
```

Treća komanda primjenjuje EF migracije, zatim u transakciji puni praznu bazu 220378 i završava proces. Ne pokretati ručno Documentation/220378.sql. Ako već postoje korisnici, centri ili gradovi, početni podaci se preskaču. Četvrta komanda pokreće API. Provjera dostupnosti baze je na http://localhost:5000/health.

| Testni račun | Korisničko ime | Lozinka |
|---|---|---|
| Desktop administrator | desktop | test |
| Mobilni klijent | mobile | test |

Nalozi su samo za razvoj. Prijava kroz API i Flutter još nije implementirana. Lozinke u bazi su BCrypt hash vrijednosti. Testni podaci uključuju 12 terena, 7.560 satnih termina od 14 dana prije do 30 dana poslije inicijalizacije, 228 rezervacija, 216 pokušaja naplate, 12 povrata i 168 recenzija. Galerije koriste lokalne SVG ilustracije. Podaci s prefiksom DEMO predstavljaju historiju za testiranje izvještaja i ne smiju se slati PayPal servisu. Stvarna sandbox integracija slijedi u modulu plaćanja.

Worker je početni .NET host bez RabbitMQ potrošača. Pokreće se zasebno komandom `dotnet run --project Sportly.Worker`.
