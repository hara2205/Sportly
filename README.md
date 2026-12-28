# Sportly

Seminarski rad iz Razvoja softvera II za 2025/26. Sportly povezuje korisnike koji rezervišu sportske terene s administratorima sportskih centara.

## Pokretanje za pregled rada

| Aplikacija | Korisničko ime | Lozinka |
|---|---|---|
| Windows | desktop | test |
| Android | mobile | test |

1. Preuzmite izvorni kod za isti tag kao i build. Raspakujte ZIP s aplikacijama u zaseban direktorij. Potrebni su Docker Desktop s Linux kontejnerima i Android emulator.
2. Ako su priložene arhive `.env-tajne.zip`, raspakujte svaku u njen direktorij koristeći 7-Zip i šifru s DLWMS-a. Provjerite da postoje `.env` uz `docker-compose.yml` i `Sportly.WebAPI/.env`. Za samostalnu pripremu slijedite upute za lokalnu konfiguraciju i Docker ispod.
3. Pregledajte [Microsoftove uslove](https://go.microsoft.com/fwlink/?linkid=857698). Nakon prihvatanja koristite `ACCEPT_EULA=Y` u korijenskom `.env`. U korijenu pokrenite `docker compose up --build -d`, pa `docker compose ps -a`. Servis `init` nakon migracija i demo podataka treba završiti kodom 0. Sačekajte da `api` i `worker` budu pokrenuti.
4. Pokrenite `Release/sportly_desktop.exe` iz raspakovanog direktorija zajedno s DLL datotekama i folderom `data`. Desktop release se spaja na `http://localhost:5000`.
5. Instalirajte `app-release.apk` na pokrenuti Android emulator. API je na `http://10.0.2.2:5000`. Za povratak iz PayPal preglednika pokrenite `adb reverse tcp:5000 tcp:5000`. Koristite isključivo Personal Sandbox kupca odvojenog od prodavca. Za test bez PayPala odaberite plaćanje u centru.
6. Za provjeru rezervacije otvorite **Rezervacije** na desktopu. Klijent vidi promjenu u **Moje rezervacije** i putem zvona na početnom ekranu. Testne poruke dostupne su u [Mailpitu](http://localhost:8025).

### Izrada paketa za predaju

Iz čiste kopije repozitorija u PowerShellu pokrenite `./Documentation/Build-Release.ps1` uz Flutter, Android SDK i Visual Studio s podrškom za C++. Skripta čisti generisane foldere oba klijenta, analizira kod, pokreće Flutter testove i gradi release verzije. `-PackageOnly` koristite samo za već pripremljene release buildove. ZIP nastaje u `Sportly-builds` pored repozitorija. Za novu provjeru istog dana odaberite drugi direktorij parametrom `-OutputDirectory`.

Prije objave testirajte obje aplikacije iz raspakovanog ZIP-a. Na nacrt GitHub Releasea dodajte samo `fit-build-YYYY-MM-DD.zip`. Provjerite tag, sadržaj i postavku Immutable Releases prije objavljivanja. Na DLWMS predajte link na objavljeni release i šifru arhiva konfiguracije.

## Funkcionalnosti

- Flutter za Android — pretraga terena, kalendar dostupnosti, rezervacije, PayPal, historija, otkazivanje i refundacije, preporuke po kosinusnoj sličnosti i obavijesti.
- Flutter za Windows — pregled poslovanja, upravljanje terenima, terminima, cijenama, rezervacijama i refundacijama te PDF izvještaji.

## Kontrolna lista za razvoj i predaju

- [x] Tema je uslovno odobrena.
- [ ] U prijavi povezati stavke sadržaja s poglavljima i provjeriti svaki link.
- [ ] Uskladiti poglavlja, prototipe i numeraciju slika s tokom korištenja aplikacije. Prvo prikazati pretragu i filtriranje, zatim detalje terena i rezervaciju.
- [ ] Nakon zadnjeg prototipa dodati zaključak o tome kako rezervacija korisnika utiče na raspored i rad administratora.
- [ ] Uz završeni rad predati ažuriranu prijavu.
- [x] Provjeriti da model ima najmanje 10 poslovnih tabela bez referentnih tabela.
- [x] Odvojiti RabbitMQ worker u zaseban Docker servis. Provjeriti pokretanje kroz Docker Compose.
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

Nalozi su samo za razvoj. Prijava kroz API je dostupna. Prva Windows verzija podržava prijavu administratora, pregled poslovanja i rad sa zahtjevima. Lozinke u bazi su BCrypt hash vrijednosti. Testni podaci uključuju 12 terena, 7.560 satnih termina od 14 dana prije do 30 dana poslije inicijalizacije, 228 rezervacija, 216 pokušaja naplate, 12 povrata i 168 recenzija. Galerije koriste lokalne SVG ilustracije. Podaci s prefiksom DEMO predstavljaju historiju za testiranje izvještaja i ne smiju se slati PayPal servisu. Za Sandbox kreirati novu rezervaciju prema uputama niže.

Worker obrađuje RabbitMQ poruke u zasebnom procesu. Za razvoj koristiti Compose prema uputama ispod.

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

## Centri, tereni i raspored

1. Administrator kreira centar kroz POST /api/Centers s poljima cityId, name, address i active. Teren se unosi kroz POST /api/Courts s poljima centerId, sportId, name, description i active postavljenim na false.
2. Za odabrani teren koristiti prefiks /api/Courts/{courtId}. POST photos prima multipart polje file s JPEG ili PNG slikom do 5 MB. Prva slika je glavna. PUT photos/{id}/primary mijenja izbor. GET photos vraća listu, GET photos/{id}?thumbnail=true umanjenu sliku, a DELETE photos/{id} briše sliku. Uploadi se čuvaju u Sportly.WebAPI/App_Data/courts izvan javnog foldera. Za Docker osigurati trajan volumen za ovu putanju.
3. PUT amenities prima cijeli skup sadržaja, npr. `{"amenityIds":[1,2]}`. Prazan niz uklanja sve veze. GET amenities i GET reviews vraćaju paginirane liste.
4. PUT schedule/1 postavlja ponedjeljak, a schedule/7 nedjelju. Primjer rasporeda s pauzom slijedi ispod. Cijene su u EUR po satu, krajnji sat nije uključen. Uzastopne satnice spajaju se u radni interval. Prazan niz zatvara dan. Prvi raspored vrijedi od danas, izmjena postojeće tarife od sutra po vremenu u Sarajevu. GET hours vraća zadnji uneseni sedmični plan. GET rates?on=2027-01-11 vraća tarife važeće odabranog datuma. Obje liste podržavaju isoDay.

```json
{
  "bands": [
    {"fromHour": 8, "toHour": 12, "hourlyPrice": 15},
    {"fromHour": 14, "toHour": 17, "hourlyPrice": 20},
    {"fromHour": 17, "toHour": 22, "hourlyPrice": 25}
  ]
}
```

5. POST slots/generate prima datume from i through u formatu YYYY-MM-DD. Granice su uključene, najviše 90 dana po zahtjevu unutar naredne godine. Nakon proširenja satnice ponoviti generisanje. Postojeći termini se preskaču, uključujući ručno isključene. PUT slots/{id} prima `{"enabled":false}` ili true. Postojeća ugovorena cijena ostaje na rezervaciji. Zatvaranje rezervisanog termina vraća 409.
6. Nakon dodavanja glavne slike PUT /api/Courts/{courtId} s potpunim podacima i active postavljenim na true objavljuje teren. DELETE deaktivira teren ili centar. Klijent vidi samo aktivne terene aktivnih centara.
7. GET /api/Courts podržava query, cityId, centerId, sportId, maxPrice, minRating i paginaciju. PriceFrom je najniža važeća satnica. Prosjek se računa iz recenzija završenih rezervacija. Za preporuke klijent šalje izabrane filtere kao JSON na POST /api/Courts/search jednom pri potvrdi pretrage. Za sljedeće stranice koristiti GET s istim filterima.
8. GET /api/Courts/{courtId}/slots?date=2027-01-11&pageSize=25 vraća lokalni dan. Klijent prikazuje Available zeleno, Occupied crveno i Disabled sivo. LocalStart uključuje UTC pomak. Pri promjeni sata dan ima 23 ili 25 sati. Za stvarno rezervisanje potrebno je ponovo provjeriti dostupnost u transakciji.

Primjeri datuma služe za prikaz formata. Odabrati datum unutar stvarno generisanog perioda. Izmjene u ovoj fazi ne zahtijevaju novu migraciju.

## Rezervacije

Sve rute počinju sa /api/Bookings. U Swaggeru se prijaviti kao mobile i poslati JWT preko Authorize. U /api/Courts/{courtId}/slots odabrati slobodan termin barem dva dana unaprijed. Za provjeru gotovinskog toka poslati POST /api/Bookings s tijelom `{"timeSlotId":123,"methodId":2}`, uz stvarni ID termina. Za PayPal je methodId 1. API izračunava iznos u EUR iz tarife i preuzima korisnika iz JWT-a. Odgovor sadrži allowedActions za trenutno prijavljenu osobu.

| Metoda i nastavak rute | Ko može pristupiti | Ponašanje |
|---|---|---|
| GET / | Klijent vidi svoje, administrator sve | Filteri statusId, courtId, centerId, client, query, from i through. Datumi predstavljaju lokalne dane termina u Sarajevu. |
| GET /{id} i GET /{id}/history | Vlasnik i administrator | Detalji i paginirani dnevnik događaja s razlogom, vremenom i osobom. |
| POST /{id}/confirm | Administrator | Potvrđuje zahtjev za gotovinsko plaćanje. |
| POST /{id}/reject | Administrator | Samo Pending. Obavezan JSON s poljem reason. Nastaje zapis o odbijanju i poruka za naknadnu isporuku. |
| POST /{id}/cash | Administrator | Evidentira stvarno primljenu gotovinu jednom za potvrđenu rezervaciju. |
| POST /{id}/cancel | Vlasnik ili administrator | Klijent šalje {} ili razlog do tačno 24 sata prije početka. Administrator mora navesti razlog i može otkazati prije početka. |
| POST /{id}/complete | Administrator | Samo naplaćena rezervacija nakon isteka punog sata termina. |
| POST /{id}/review | Vlasnik | Jednom nakon završetka. Primjer je `{"rating":5,"body":"Uredan teren."}`. |

Stanja se mijenjaju preko BaseBookingState i izvedenih klasa u Sportly.Services/BookingStateMachine. Odbijanje, istek i otkazivanje vode u Cancelled, a historija razlikuje razloge. Nema fizičkog brisanja rezervacija. Jedan klijent ne može u isto vrijeme zauzeti dva terena.

PayPal zadržava termin najviše 15 minuta, gotovinski zahtjev do početka termina. API provjerava istek svakih 30 sekundi i prije novog zauzimanja. Na SQL Serveru kreiranje koristi transakciju, zaključavanje reda termina i postojeći filtrirani jedinstveni indeks. Istekla rezervacija ostaje u historiji.

Ova faza zapisuje notifikacije i poruke u OutboxMessage. Worker šalje e-mail s razlogom odbijanja preko SMTP-a. Za plaćenu rezervaciju otkazivanje evidentira zahtjev Pending prema Payment.Amount. Status Pending nije potvrda da je novac vraćen.

## PayPal Sandbox i povrati

### Plaćanje na Android emulatoru

Za razvojni API na portu 5000 i povratne adrese na localhostu pokreni `adb reverse tcp:5000 tcp:5000` nakon pokretanja emulatora. Ako je povezano više uređaja, odaberi emulator pomoću `adb -s emulator-5554 reverse tcp:5000 tcp:5000` s odgovarajućim serijskim brojem. Potreban je Android preglednik. API zahtjevi aplikacije i dalje koriste `10.0.2.2`.

1. Kao mobilni klijent odaberi slobodan termin i PayPal Sandbox. Potvrdi rezervaciju pa odaberi **Nastavi na PayPal** i **Otvori PayPal Sandbox**.
2. Odobri isključivo testnu uplatu pomoću Personal Sandbox računa kupca. Na povratnoj stranici odaberi **Vrati se u Sportly**. Ako se aplikacija zatvorila, prijavi se istim korisnikom.
3. Provjeri broj rezervacije i iznos, zatim odaberi **Dovrši uplatu** i **Potvrdi uplatu**. Aplikacija prikazuje **Plaćeno** tek nakon provjere na serveru. U slučaju prekida veze prvo provjeri status.
4. Provjeri i odustajanje. Povratne veze `sportly://paypal/return` i `sportly://paypal/cancel` ne izvršavaju naplatu ni otkazivanje rezervacije. Za nastavak nakon zatvaranja aplikacije Android lokalno pamti ID zadnje otvorene rezervacije po korisniku.

### Provjera putem API-ja

API se povezuje isključivo na api-m.sandbox.paypal.com. Koristi [PayPal OAuth](https://developer.paypal.com/api/rest/authentication/), [Orders v2](https://developer.paypal.com/api/orders/v2) i [Payments v2](https://developer.paypal.com/api/payments/v2). Nema simulirane uspješne naplate u API-ju. Testni HTTP odgovori nalaze se samo u Sportly.Tests.

1. Nakon ažuriranja zaustaviti prethodni API. U razvojnom okruženju pokrenuti `dotnet run --project Sportly.WebAPI --launch-profile Sportly -- --init-demo`. Migracija SandboxReconciliation dodaje jedinstveni ključ pokušaja plaćanja i termine ponovnih provjera. Postojeći demo podaci ostaju sačuvani.
2. U [PayPal Developer Dashboardu](https://developer.paypal.com/dashboard/applications/sandbox) odabrati Sandbox REST aplikaciju prodavca. U privatnom Sportly.WebAPI/.env postaviti PayPal__ClientId i PayPal__Secret. Za lokalni Sandbox test na istom računaru u razvojnom režimu koristiti PayPal__ReturnUrl=http://localhost:5000/paypal/return i PayPal__CancelUrl=http://localhost:5000/paypal/cancel. API mora ostati pokrenut. Stranice samo prikazuju upute i nikad ne naplaćuju niti otkazuju rezervaciju. Izvan razvojnog okruženja koristiti dvije različite HTTPS adrese pod vlastitom kontrolom. U Flutter fazi povezati ih s povratkom u aplikaciju. Ni tajni ključ ni OAuth token ne šalju se mobilnom klijentu.
3. Pokrenuti API. Bez konfiguracije novi checkout vraća 503. Za test odabrati slobodan termin više od 24 sata unaprijed i kao klijent kreirati novu rezervaciju s methodId 1. Koristiti ID rezervacije, a ne termina. Primjeri putanja koriste prefiks /api/Bookings/{id}/payment.
4. POST paypal/order bez tijela kreira ili dohvaća narudžbu. U Swagger provjeri otvoriti approvalUrl i odobriti kupovinu zasebnim Sandbox računom kupca. Povratak na URL nije dokaz plaćanja.
5. POST paypal/capture bez tijela provjerava narudžbu na serveru. API koristi sačuvani ID, iznos i EUR, provjerava custom_id te rezultat naplate. Tek završena naplata potvrđuje rezervaciju. GET na osnovnoj putanji vraća stanje uplate i povrata. Ponavljanje potvrđene naplate ne kreira novu uplatu.
6. Otkazati kroz POST /api/Bookings/{id}/cancel. Za naplaćenu PayPal rezervaciju API automatski zakazuje puni povrat. Dok je API aktivan i konfigurisan, provjerava red svakih 30 sekundi. POST paypal/refund omogućava administratoru obradu postojećeg zahtjeva. POST cash/refund služi isključivo za evidenciju već izvršenog ručnog povrata gotovine.
7. Povrat je završen tek uz refundStatusId 2. Vrijednost 1 označava obradu, a 3 neuspjeh. Provjeriti identifikator i iznos povrata u Sandbox računu. Ako je uplata potvrđena nakon isteka, termin ostaje slobodan za nove rezervacije i kreira se zahtjev za povrat.

Ponovljeni mrežni zahtjevi koriste stabilne [PayPal-Request-Id ključeve](https://developer.paypal.com/api/rest/reference/idempotency/). Nakon izgubljenog odgovora na capture pozadinska provjera samo čita stanje narudžbe. Mrežni pozivi ne drže SQL transakciju otvorenom. Za testove bez vanjskog prometa pokrenuti `dotnet test Sportly.Tests -c Release --filter FullyQualifiedName~ApiTests`. Za završnu provjeru potrebna je transakcija na Sandbox računima i povratak u mobilnu aplikaciju.

## RabbitMQ, notifikacije i testni e-mail

Za lokalni test potrebno je imati Docker Compose s Linux kontejnerima i prethodno pripremljen Sportly.WebAPI/.env. Zaustaviti zasebni API na portu 5000. Compose koristi vlastiti SQL Server i trajne volumene, odvojene od Windows LocalDB-a. Pripremiti .env u korijenu projekta sljedećim komandama. Lozinke se generišu lokalno bez ispisa i ne smiju se objaviti.

```powershell
if (-not (Test-Path -LiteralPath .env)) {
    @("SPORTLY_SQL_PASSWORD=Aa7!$([guid]::NewGuid().ToString('N'))",
      "SPORTLY_MQ_PASSWORD=$([guid]::NewGuid().ToString('N'))") | Set-Content -Encoding ascii .env
}
```

Pregledati [licencu SQL Servera za kontejnere](https://go.microsoft.com/fwlink/?linkid=857698). Samo ako prihvatate uslove dodati red `ACCEPT_EULA=Y` u korijenski .env. Sačuvati lozinke za buduća pokretanja s istim volumenima.

```powershell
docker compose config --quiet
docker compose up --build -d
docker compose ps -a
docker compose logs --tail 40 worker api
```

Servis init primjenjuje migracije i puni praznu bazu, zatim treba završiti s kodom 0. API na http://localhost:5000/swagger čita zapise iz OutboxMessage. Bez RabbitMQ__Host u samostalnom pokretanju poruke ostaju u bazi. Worker koristi potvrde obrade i pauze 1, 2, 4 i 8 sekundi. Nakon petog neuspjeha poruka prelazi u sportly.notifications.failed. Zaštita od ponovne isporuke zadnjih 4096 poruka vrijedi do restarta Workera.

1. Kao mobile rezervisati slobodan termin uz methodId 2. Kao desktop odbiti zahtjev kroz POST /api/Bookings/{id}/reject uz `{"reason":"Održavanje terena"}`.
2. U [Mailpitu](http://localhost:8025) provjeriti primaoca i razlog. Compose koristi samo lokalni testni SMTP, uključujući slanje kodova za oporavak. [RabbitMQ Management](http://localhost:15672) koristi korisnika sportly i SPORTLY_MQ_PASSWORD iz korijenskog .env.
3. Kao mobile pozvati GET /api/Notifications?read=false i GET /api/Notifications/unread-count. PUT /api/Notifications/{id}/read označava vlastitu poruku pročitanom. Dostupni su query, page, pageSize i includeTotalCount. Flutter klijent treba automatski osvježavati prikaz.
4. API u posljednjih sat vremena prije potvrđenog termina jednom kreira podsjetnik. Obustava servisa uz zadržavanje podataka ide komandom `docker compose down`.

[Personalizovane preporuke terena](recommender-dokumentacija.md)

## Recenzije i ocjene terena

- Klijent šalje `POST /api/Bookings/{id}/review` uz `{"rating":5,"body":"Uredan teren."}`. Ocjena je obavezan cijeli broj od 1 do 5. Komentar je opcionalan do 1.500 znakova. Razmaci bez teksta tretiraju se kao izostavljen komentar.
- Akciju ponudi vlasniku završene rezervacije nakon isteka termina ako je među dozvoljenim akcijama dostupna Review. Svaka rezervacija može imati jednu recenziju. Ponovni pokušaj vraća HTTP 409.
- Detalji terena koriste `GET /api/Courts/{id}/reviews`. Najnovije recenzije dolaze prve. Parametri su query za tekst komentara, rating za tačnu ocjenu, mineOnly za vlastite recenzije te page, pageSize i includeTotalCount. IsMine se određuje iz prijavljenog korisnika.
- `GET /api/Courts/{id}/reviews/summary` vraća totalCount, averageRating i distribution za svih pet ocjena redom od 1 do 5. Pregled obuhvata sve recenzije završenih rezervacija tog terena bez obzira na filter liste. Ako je totalCount nula, averageRating je null i prikazuje se „Još nema ocjena“.

## Administratorski dashboard i PDF izvještaji

Za sva tri GET zahtjeva potrebni su administratorski JWT, from i through u formatu YYYY-MM-DD. Oba datuma su uključena prema zoni Europe/Sarajevo. Opcionalni centerId ograničava podatke na sportski centar. Bez njega se obuhvataju svi centri.

| Putanja | Rezultat |
| --- | --- |
| `/api/Reports/dashboard?from=2025-01-01&through=2025-01-31&centerId=1` | JSON s ključnim pokazateljima |
| `/api/Reports/finance.pdf?from=2025-01-01&through=2025-01-31` | A4 PDF s prometom po terenu i načinu plaćanja, storniranjima i izvršenim povratima |
| `/api/Reports/capacity.pdf?from=2025-01-01&through=2025-01-31` | A4 PDF s popunjenošću po sportu i lokalnom satu početka |

Za lokalne demo podatke prilagoditi period datumu inicijalizacije baze. PDF se preuzima zasebno kao application/pdf s nazivom datoteke. Generisanje koristi QuestPDF uz postavku Community za ovaj studentski projekt.

- Neto prihod u EUR je zbir uspješnih naplata po PaidUtc umanjen za uspješne povrate po RefundedUtc. Storniranje se evidentira u trenutku prelaska rezervacije u otkazano stanje. Odbijanje ili istek bez uplate nema finansijski učinak.
- BookingCount broji sve zahtjeve kreirane tokom perioda, uključujući naknadno otkazane. Prosjek je iz pojedinačnih recenzija objavljenih u periodu za završene rezervacije. Bez recenzija averageRating je null.
- Zauzetost se računa po početku termina. Svaki ponuđeni termin s potvrđenom ili završenom rezervacijom broji se jednom. Bez ponuđenih termina occupancyPercent je null.
- Tabela najnovijih zahtjeva koristi `GET /api/Bookings?statusId=1&pageSize=10` uz opcionalni centerId. Redoslijed je po vremenu kreiranja od najnovijeg. Dok je dashboard otvoren, desktop klijent treba redovno osvježavati listu i odmah nakon promjene ponovo dohvatiti podatke. Prikazati samo radnje iz allowedActions. Za Confirm pozvati `POST /api/Bookings/{id}/confirm`, a za Reject `POST /api/Bookings/{id}/reject` s razlogom odbijanja. Server ponovo provjerava stanje pri izvršenju.

## Profilna fotografija i keširanje

Prijavljeni korisnik koristi `/api/auth/me/photo`. PUT prima multipart/form-data s poljem `file` za novu ili zamjensku JPEG ili PNG fotografiju do 5 MB i 16 megapiksela. GET vraća JPEG s najdužom stranicom do 512 px ili 404 ako nema fotografije. DELETE uklanja fotografiju. PUT i DELETE vraćaju 204. Nakon izmjene ponovo učitati profil i osvježiti sliku u klijentu. Vrijednost photoPath je relativna autorizovana ruta ili null. Datoteke koriste postojeći trajni volumen za slike.

API do dvije minute čuva prvu stranicu šifarnika bez tekstualne pretrage. Ključevi razdvajaju šifarnik, veličinu stranice i zahtjev za ukupan broj. Uspješan upis, izmjena ili brisanje mijenja generaciju keša tog šifarnika u procesu API-ja. Odluke o autorizaciji ostaju van keša.

## Provjera lokalnog Compose okruženja

Nakon pokretanja demo okruženja iz korijena projekta u PowerShellu pokrenuti `./Documentation/Test-Integration.ps1`. Skripta provjerava servise, prijavu, vezu s bazom, dashboard i oba PDF-a. Na prvom dostupnom terenu za prekosutra kreira jedan zahtjev s plaćanjem u objektu i odmah ga odbija uz jedinstven razlog. Provjerava obavijest i dostavu razloga kroz RabbitMQ, Worker i Mailpit na portu 8025. U historiji ostaje odbijeni zahtjev. Ne pokreće naplatu. Koristiti isključivo na lokalnim demo podacima.

SQL Server grupiše naplate i povrate po terenu i metodi. Izvještaj o kapacitetu koristi lokalne sate za Sarajevo, a dashboard iz jednog grupnog upita dobija ponuđene i zauzete termine. Testovi u memoriji koriste istu vremensku zonu preko TimeZoneInfo.

Ako je Compose pokrenut, ali terminal za testiranje nema pristup Docker Engineu, dostupna je i provjera preko lokalnih HTTP portova.

```powershell
./Documentation/Test-Integration.ps1 -ViaHttp
```

Ova opcija provjerava aktivnog potrošača na RabbitMQ redu sportly.notifications preko lokalnog upravljačkog API-ja umjesto provjere popisa kontejnera. Koristi SPORTLY_MQ_PASSWORD iz okruženja ili lokalne .env datoteke. Oba načina provjeravaju i da odbijeni zahtjev ostaje neplaćen te da je termin ponovo dostupan. Pokrenuti samo jedan način po testnoj rezervaciji.

## Sportly Mobile za Android

[Pokretanje i testiranje mobilne aplikacije](UI/sportly_mobile/README.md) obuhvata registraciju, prijavu, profil, preporuke, pretragu terena, rezervacije, plaćanje, otkazivanje, recenzije i obavijesti.

## Sportly Desktop za Windows

Pokrenuti lokalni API na portu 5000 prema uputama za Docker Compose. Za razvoj je korišten Flutter 3.50.3, Dart 3.14.3 i Visual Studio 2022 s alatima Desktop development with C++. Iz korijena repozitorija pokrenuti sljedeće komande.

```powershell
Set-Location UI/sportly_desktop
flutter pub get
flutter run -d windows --dart-define=API_BASE_URL=http://127.0.0.1:5000
```

Adresa je korijen servera bez /api. Prijava je namijenjena ulozi Admin. U lokalnom demo okruženju koristiti desktop i test. Sesija se drži u memoriji. Odjava poziva server, a istek pristupa vraća korisnika na prijavu.

Pregled prikazuje neto prihod u EUR, broj zahtjeva po datumu kreiranja, popunjenost i prosječnu ocjenu. Period se odnosi na pokazatelje. Najnoviji zahtjevi prikazuju se nezavisno od perioda. Odabrani centar vrijedi za oba prikaza. Rezervacije se pretražuju po terenu, centru ili klijentu i filtriraju po statusu. Termini se prikazuju u lokalnoj zoni računara. Podaci se osvježavaju svakih 30 sekundi i nakon odluke. Za odbijanje je obavezan razlog.

### Rezervacije i povrati

U **Rezervacijama** kombinuj period termina, centar, status i pretragu po klijentu, terenu ili centru. Period uključuje prvi i zadnji dan. Klik na ikonu računa u koloni **Radnje** otvara detalje s historijom, načinom plaćanja i stanjem povrata.

Za gotovinsku rezervaciju potvrdi zahtjev pa evidentiraj uplatu nakon prijema novca. Plaćenu rezervaciju moguće je završiti nakon isteka termina. Odbijanje i administrativno otkazivanje zahtijevaju razlog. Kod otkazivanja plaćenog termina gotovinski povrat evidentiraj tek nakon vraćanja novca. PayPal Sandbox povrat obrađuje server automatski. Ponovni pokušaj dostupan je za neuspjeli povrat verificirane Sandbox uplate. Za provjeru koristi **Osvježi detalje**.

Za test PayPal povrata kreiraj novu Sandbox rezervaciju. Početne demo transakcije nisu uplate kod PayPala. Za test gotovine kreiraj novi zahtjev s načinom plaćanja Gotovina.

### Upravljanje centrima, terenima i terminima

1. U odjeljku **Centri** potraži ili dodaj sportski centar i otvori njegove terene.
2. U odjeljku **Tereni** odaberi sport i sadržaje. Sačuvaj novi teren kao neaktivan, dodaj glavnu fotografiju u galeriju i zatim aktiviraj teren.
3. U odjeljku **Termini** odaberi teren i datum. Uredi satnice i cijene po danima u sedmici, zatim generiši termine za najviše 90 dana odjednom. Prošli i zauzeti termini su zaključani.

Za postojeću Docker instalaciju iz korijena repozitorija pokreni `docker compose up -d --build api` da se primijeni ispravka filtriranja pri promjeni stranice.

Za dodavanje grada ili sporta bez napuštanja forme koristi dugme **+** pored odgovarajućeg polja. **Nazad** vraća prethodni odjeljak, uključujući odabrani centar ili teren pri prelasku između povezanih pregleda.

Za teren koji je korišten isključi **Aktivan** u formi za izmjenu. Samo administrator može trajno obrisati neaktivan teren bez termina, cijena, radnog vremena, slika i povezanih sadržaja. Nakon potvrde Desktop poziva `DELETE /api/Courts/{id}/permanent`. Povezani podaci se ne brišu automatski. Postojeća ruta `DELETE /api/Courts/{id}` i dalje samo deaktivira teren.

### Korisnici i šifarnici

U odjeljku **Korisnici** pretraži račune po imenu, prezimenu, korisničkom imenu ili e-mailu. Rezultate možeš filtrirati po ulozi i statusu. Pri izmjeni ostavi oba polja lozinke prazna ako želiš zadržati postojeću lozinku. Deaktivirani račun možeš ponovo uključiti kroz opciju **Uredi**. Prijavljeni administrator svoj račun vidi pod oznakom **Vaš račun**.

U odjeljku **Šifarnici** odaberi gradove, sportove, sadržaje, uloge, načine plaćanja ili statuse rezervacija, plaćanja i refundacija. Kod se zadaje prilikom kreiranja i ostaje trajan. Sistemske uloge su zaključane. Sistemskim statusima i načinima plaćanja moguće je promijeniti naziv.

### Izvještaji i statistika

U odjeljku **Izvještaji** odaberi sportski centar ili sve centre i period od početnog do završnog datuma. Oba datuma ulaze u obračun. Isti filteri vrijede za pokazatelje i oba PDF dokumenta.

- **Finansije i refundacije** prikazuju naplate i povrate po terenu i načinu plaćanja te detalje storniranja i povrata. Neto prihod je razlika naplata i izvršenih povrata u periodu.
- **Iskorištenost kapaciteta** prikazuje ponuđene i zauzete termine po sportu i satu početka. Popunjenost se računa prema potvrđenim i završenim rezervacijama. Broj zahtjeva na kartici rezervacija odnosi se na datum kreiranja zahtjeva.

Klikni **Preuzmi PDF** i odaberi lokaciju u Windows dijalogu. Za ispis odaberi **Otvori za ispis**, zatim **Ctrl+P** u podrazumijevanom PDF čitaču.

Za korisnike s fotografijom administrator dobija sličicu do 96 px preko `GET /api/Users/{id}/thumbnail`. Lista vraća oznaku `hasPhoto` bez sadržaja slike ili lokalne putanje.

Samo sistemske uloge Admin i Client omogućavaju pristup aplikacijama i mogu se dodijeliti korisnicima. Dodatne uloge, načini plaćanja i statusi u šifarnicima ne proširuju poslovna pravila. Desktop učitava nazive statusa i načina plaćanja iz API-ja. Nakon unosa korisnika ili zapisa u šifarniku prikazuje se prva stranica bez filtera.

### Provjera i izrada Windows paketa

Iz direktorija `UI/sportly_desktop` pokreni sljedeće komande.

```powershell
flutter analyze
flutter test
flutter test --dart-define=SPORTLY_TEST_LOCAL=true test/server_check.dart
flutter build windows --release --dart-define=API_BASE_URL=http://127.0.0.1:5000
```

Test server_check koristi lokalni demo račun, učitava nadzornu ploču, rezervacije i sliku terena pa poziva odjavu. Odjava poništava sesije tog demo korisnika. Za distribuciju zadržati cijeli folder build/windows/x64/runner/Release uz izvršnu datoteku.
