# Sportly Mobile

Android aplikacija za klijente. Nakon prijave otvara se početna stranica s preporukama i pretragom. U kartici **Tereni** odaberite teren i slobodan termin, zatim plaćanje u centru ili PayPal Sandbox. Demo ilustracije su SVG, a galerija podržava i fotografije.

U kartici **Rezervacije** možete filtrirati rezervacije po statusu, nastaviti nezavršeno plaćanje i otkazati termin najkasnije 24 sata prije početka. Za plaćeni termin pratite status povrata. Nakon završetka termina i evidentiranja rezervacije kao završene odaberite **Ocijeni teren**, dodijelite 1–5 zvjezdica i po želji unesite komentar. Za istu rezervaciju možete objaviti jednu recenziju.

Zvono na početnoj stranici otvara obavijesti. Dodirnite nepročitanu obavijest da je označite kao pročitanu. Aplikacija svakih 30 sekundi provjerava broj nepročitanih na početnoj stranici ili osvježava prvu stranicu otvorenih obavijesti dok je u prvom planu. Za trenutno osvježavanje povucite listu prema dolje.

## Lokalno pokretanje

Pokreni Sportly Docker Compose prema [uputama u repozitoriju](../../README.md). Za Android su potrebni Flutter, JDK 17 ili kompatibilan noviji JDK, Android SDK i pokrenut emulator. Iz ovog direktorija pokreni sljedeće komande.

```powershell
flutter doctor -v
flutter pub get
flutter devices
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:5000
```

Kada ima više uređaja dodaj opciju `-d` s identifikatorom Android emulatora. Adresa je korijen servera bez /api. HTTP je dopušten samo za lokalne adrese navedene u Android konfiguraciji. Za udaljeni server koristi HTTPS.

Za demo prijavu koristi korisničko ime `mobile` i lozinku `test`. Sesija je u memoriji. Promjena lozinke i odjava prekidaju aktivne sesije istog korisnika. Za oporavak otvori [Mailpit](http://localhost:8025) na računaru i prekopiraj jednokratni kod u aplikaciju. Vrijedi 15 minuta.

## Provjera

```powershell
flutter analyze
flutter test
```

Dodatni integracioni test pokreće se s računara samo uz lokalni Docker demo i Mailpit. Registruje novi račun s jedinstvenim imenom, provjerava profil, sliku, promjenu i reset lozinke te na kraju deaktivira račun. Test ostavlja deaktiviranog korisnika i poruku u lokalnom Mailpitu.

```powershell
flutter test --dart-define=SPORTLY_TEST_LOCAL=true --dart-define=API_BASE_URL=http://127.0.0.1:5000 test/server_check.dart
```
