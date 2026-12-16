# Sportly · Projekt baze 220378

SQL Server · EF Core Code First · upute RSII §§ 2–3 i 7 · prijava §§ 3–4

[Potpuni ER dijagram](ER.md) · [EF konfiguracija](../Sportly.Services/Database/SportlyContext.cs) · [Generisani SQL za pregled](220378.sql)

## Kako pratiti jednu rezervaciju

```mermaid
erDiagram
    City ||--o{ Center : lokacija
    Center ||--o{ Court : ima
    Sport ||--o{ Court : disciplina
    Court ||--o{ Rate : cjenovnik
    Rate ||--o{ TimeSlot : cijena
    Court ||--o{ TimeSlot : raspored
    TimeSlot ||--o{ Booking : historija
    User ||--o{ Booking : rezervise
    Booking ||--o{ BookingEvent : promjene
    Booking ||--o{ Payment : pokusaji
    Payment ||--o| Refund : povrat
    Booking ||--o| Review : ocjena
    Booking ||--o{ Notification : obavijesti
```

Primjer za teren u Mostaru u petak od 18 do 19 sati. Server bira važeću tarifu od 30 EUR. Prvi klijent kreira Pending i zaključava termin. Drugi klijent dobija odgovor da je termin zauzet. Ako prvi otkaže u četvrtak tačno u 18 sati, termin opet postaje dostupan. Stara rezervacija, naplata i povrat ostaju u historiji. Izmjena tarife na 35 EUR ne mijenja već ugovoreni iznos.

## Brojanje tabela prema § 3.1

| Grupa | Tabele | Broj |
|---|---|---:|
| Ponuda | Center, Court, CourtPhoto, OpeningHours, Rate, TimeSlot | 6 |
| Rezervacije i promet | Booking, BookingEvent, Payment, Refund | 4 |
| Iskustvo korisnika | Review, SearchEntry, Notification | 3 |
| Šifarnici | City, Sport, Amenity, Role, BookingStatus, PaymentMethod, PaymentStatus, RefundStatus | 8 |
| Veze | CourtAmenity, FavoriteSport | 2 |
| Račun i infrastruktura | User, ResetToken, OutboxMessage | 3 |

U minimum računamo prvih 13. Čak i bez fotografija, radnog vremena i evidencije promjena ostaje 10. Sve veze imaju EF konfiguraciju i FK. Brisanje korištenih zapisa blokira NO ACTION. API treba objasniti zavisnost i ponuditi deaktivaciju centra, terena ili korisnika. Rezervacije se nikad fizički ne brišu. Šifarnici zahtijevaju desktop CRUD. Sistemski ID i kod zaštićeni su od promjene značenja jer ih koriste indeksi. Prikazni naziv je promjenjiv.

## Granica između baze i servisa

| Prijava | Baza osigurava | Šta još radi servis |
|---|---|---|
| 3.1, 4.2 | Jedan termin po terenu i punom UTC satu. Složeni FK veže tarifu za isti teren. | Generiše lokalne sate po radnom vremenu, odbija preklapanje tarifa i radnih intervala. Provjerava aktivnost, protek vremena i dostupnost u transakciji. |
| 3.2–3.3 | Jedna primarna fotografija najviše, više fotografija i sadržaja. Jedna ocjena 1–5 po rezervaciji. | Za objavu zahtijeva primarnu sliku. Filtrira po nazivu, gradu, sportu, cijeni i prosjeku u SQL-u. Vraća paginirane kartice s umanjenom slikom. Recenzira samo vlasnik završene rezervacije. |
| 3.4–3.5 | Jedna otvorena ili uspješna naplata po rezervaciji, jedinstveni vanjski identifikatori, jedan puni povrat po uplati. | Provjerava PayPal iznos, valutu, narudžbu i capture na serveru. Ponavljanje potvrde vraća postojeći rezultat. IsPaid izvodi iz naplate, status povrata prikazuje odvojeno. |
| 3.6 | SearchEntry, FavoriteSport, raspon cijene profila, rezervacije, ocjene i cijene. | Formira vektore i objašnjenja iz stvarnih podataka. |
| 3.7, 4.3 | BookingEvent bilježi ko, kada, opis i prelaz. Odbijanje zahtijeva razlog i aktera. Notification čuva naslov, tekst, vrijeme i ReadUtc. | U istoj transakciji zapisuje događaj, notifikaciju i OutboxMessage. Zaseban worker obrađuje RabbitMQ poruke za e-mail odbijanja i podsjetnike. SignalR osvježava prikaz. |
| 4.1, 4.4 | Naplate i povrati imaju zasebne iznose i datume. Termini postoje i bez rezervacije. | Agregira KPI i generiše dva PDF izvještaja po centru i periodu. |

## Predložene odluke koje prijava ostavlja otvorenim

- Jedan teren pripada jednom sportu. Administrator ima pregled svih centara iz § 4.3. Jedan korisnik ima jednu ulogu. Ako se uvede ograničenje po centru, dodati vezu administratora i centara prije izrade API-ja.
- Jedna rezervacija obuhvata jedan puni sat. Kraj je početak plus 60 minuta. Radno vrijeme i tarife koriste ISO dan 1–7 i minute 0–1440, kraj je isključen. Interval preko ponoći dijeli se na dva dana. Lokalna zona je Europe/Sarajevo. UTC razlikuje ponovljene sate. Cijene su u jednoj valuti EUR. Za više valuta treba dodati valutu na tarifu, rezervaciju, uplatu i povrat.
- Tarife se verzioniraju. Za isti teren, dan i sat može važiti samo jedna tarifa. ValidUntil je isključiv. Pri promjeni se ažuriraju samo budući slobodni termini. Ugovoreni iznos ostaje na Booking.
- Pending za PayPal traje najviše 15 minuta i nikada poslije početka termina. Za gotovinu administrator potvrđuje zahtjev, zatim evidentira naplatu u objektu. Mobilni tok podrazumijeva PayPal. Jedan neuspjeli povrat ponavlja se nad istim redom i istim RequestKey.

## Prelazi koje treba implementirati u jednom servisu

| Iz stanja | U stanje | Uslov i posljedica |
|---|---|---|
| Novo | Pending (1) | Vlasnik iz JWT-a. Server čita tarifu. Jedinstveni indeks rješava konkurentne upise, konflikt vraća HTTP 409. |
| Pending | Confirmed (2) | Verifikovana PayPal naplata ili odobrenje gotovinskog zahtjeva. Admin dugme ne smije zaobići PayPal. |
| Pending | Cancelled (4) | Odbijanje uz obavezan razlog i e-mail, istek čekanja ili dozvoljeno otkazivanje. |
| Confirmed | Completed (3) | Termin je završen i uplata evidentirana. |
| Confirmed | Cancelled | Vlasnik ako je ostalo najmanje 24 sata ili administrator uz obrazloženje. Za plaćeno obavezno kreirati zahtjev za povrat. |

Completed i Cancelled su konačna stanja. Pravilo 24 sata vrijedi i za dobrovoljno korisničko otkazivanje Pending. Istek čisti worker i servis prije novog zauzimanja. Zakašnjela naplata otkazanog termina pokreće povrat bez ponovnog zauzimanja. Pri otkazivanju iznos se preuzima iz Payment.Amount. Povrat se prikazuje završenim tek nakon potvrde pružaoca ili evidentiranog povrata gotovine. Evidentirati i manuelni pokušaj i ishod u historiji. Koristiti rowversion i transakcije. Ne držati SQL transakciju tokom mrežnog poziva.

Kalendar prvo isključuje prošle i onemogućene termine (sivo), zatim zauzete (crveno), ostali su slobodni (zeleno). Status boje se računa.

## Preporuke i izvještaji

Profil i teren koriste iste koordinate za sport, grad, cjenovni razred i ocjenu. Profil agregira izabrane sportove, stvarne filtere, gradove i cijene potvrđenih i završenih rezervacija te preferirani raspon. Za teren se koristi prosjek stvarnih recenzija normalizovan na 0–1, a za korisnika minimalna tražena ocjena. Normalizovati grupe prije kosinusne sličnosti. Bez signala prikazati nerangiranu ponudu. Objašnjenje treba navesti konkretno podudaranje i broj stvarnih rezervacija. Prije implementacije dokumentovati granice razreda, težine i tretman nedostajućih ocjena.

1. Finansije po terenu i metodi. Posebno grupisati stvarne naplate prema PaidUtc i uspješne povrate prema RefundedUtc. Neto je razlika. Povrat iz drugog mjeseca pripada mjesecu povrata. Otkazanu naplaćenu rezervaciju ne izbacivati iz bruto prometa. Priložiti listu storniranja.
2. Iskorištenost po sportu i lokalnom satu. Broj različitih termina s Confirmed ili Completed podijeliti brojem svih ponuđenih termina, uključujući slobodne. Za nulti nazivnik prikazati da nema ponude. Ne deaktivirati historijske i zauzete termine. KPI ocjene računati iz pojedinačnih recenzija.

## Prije primjene migracije

- Uskladiti SDK sa ostatkom solutiona. Model je provjeren na lokalnom .NET 8 i EF Core 8.0.21. Profesorov predložak koristi .NET 9. Baza treba nositi naziv 220378. SQL je pregled prazne sheme generisan iz EF modela, bez CREATE DATABASE. Koristiti migracije kao jedini put instalacije.
- Trenutno su popunjeni sistemski statusi i metode. Plan za testne podatke je najmanje 3 grada, 4 sporta, 3 centra, 12 terena s galerijama, prošli i budući termini, sve kombinacije stanja, neuspjele naplate, povrati, pretrage, recenzije i notifikacije. Uključiti desktop i mobile račune prema uputama, jedan format hashiranja, hash reset tokena s istekom i jednokratnom upotrebom.
- Na SQL Serveru testirati dvije istovremene rezervacije, ponovno zauzimanje nakon otkazivanja, dvostruku potvrdu, neusklađenu tarifu, ponovljen povrat, granice 24 sata i 23:59:59, ljetno računanje vremena i zabranu brisanja povezanih podataka.
