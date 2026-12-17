# Sportly preporuke terena

Na početnoj stranici klijenta koristi se sadržajno filtriranje (content-based filtering). Profil se iznova računa iz interakcija pri svakom zahtjevu. Nema zasebnog treniranja modela. Klijent se identificira iz JWT-a. Tuđe rezervacije i pretrage ne ulaze u profil. Recenzije svih korisnika nakon završenih rezervacija daju prosjek terena.

## Podaci i težine

[RecommendationService](Sportly.Services/Recommendations/RecommendationService.cs) čita omiljene sportove, granice cijene iz profila, posljednjih 100 pretraga i posljednjih 100 potvrđenih ili završenih rezervacija. Redoslijed je po vremenu kreiranja pa ID-u, opadajuće. POST /api/Courts/search bilježi samo prvu stranicu sa signalom. Čitanje preporuka ne stvara pretrage.

[CosineRecommender](Sportly.Services/Recommendations/CosineRecommender.cs) koristi sljedeće grupe koordinata. Težine su početni izbor za Sportly. Sport i grad imaju prednost jer određuju gdje i šta korisnik može igrati. Eksplicitni budžet ima veću težinu od pojedinačne grupe ranijih cjenovnih odluka.

| Grupa | Težina | Kako se izračunava podudaranje |
|---|---:|---|
| sport | 4 | Po sportu se sabiraju 4 boda za omiljeni sport, 2 za svaku rezervaciju i 1 za svaki filter sporta. Uzima se normalizovana koordinata sporta terena. |
| city | 3 | Po gradu se sabiraju 2 boda po rezervaciji i 1 po filteru grada. Uzima se normalizovana koordinata grada centra. |
| budget | 2 | 1 ako je početna satnica unutar postavljenih granica uključujući krajeve, inače 0. Može se postaviti samo jedna granica. |
| bookedPrice | 1 | Broj rezervacija po razredu ugovorene cijene. Uzima se normalizovana koordinata razreda početne satnice. Granice u EUR su ispod 15, od 15 do ispod 25, od 25 do ispod 40 i 40 ili više. |
| name | 1 | Udio nepraznih tekstualnih upita sadržanih u nazivu terena bez razlikovanja velikih i malih slova. |
| searchedPrice | 1 | Udio zadatih maksimalnih cijena koje početna satnica ne prelazi. |
| searchedRating | 1 | Udio pozitivnih minimalnih ocjena koje prosjek dostiže. |
| rating | 1 | Prosjek terena podijeljen sa 5. Uključuje se za svaki formiran profil. |

Početna satnica je najniža važeća cijena iz kataloga. Bez cijene ili ocjene odgovarajuće grupe daju nulu. Grupe za koje korisnik nema podataka izostavljaju se iz oba vektora.

## Kosinusna sličnost

Svaka aktivna grupa ima jedinične vektore korisnika Uᵢ i terena Cᵢ. Za sport, grad i razred cijene vektor brojeva dijelimo njegovom L2 normom. Teren ima jedinicu samo na koordinati svoje kategorije, uz posebnu kategoriju za nepoznatu cijenu. Za binarni uslov korisnik ima (1,0), a teren (1,0) ili (0,1). Kod N uslova iste grupe spajamo parove i dijelimo sa √N. Za ocjenu r u rasponu 0–1 koristimo (1,0) i (r,√(1−r²)).

Svaku grupu množimo sa √wᵢ i spajamo grupe. Obje norme tada su √Σwᵢ. Kod direktno računa ekvivalentni izraz bez stvaranja velikih vektora.

**cos(U,C) = (U · C) / (‖U‖ ‖C‖) = Σ(wᵢ × podudaranjeᵢ) / Σwᵢ**

Ako je tenis jedini omiljeni sport i nema drugih podataka, teniski teren s prosjekom 4/5 dobija (4 × 1 + 1 × 0,8) / 5 = **0,96**. Doprinos sporta je 0,80 i ocjene 0,16. Rezultat mjeri sličnost i ne predstavlja vjerovatnoću rezervacije.

## Provjera kroz API

1. Prijaviti se kao novi klijent i pozvati GET /api/Recommendations. Bez signala se vraća filtrirana ponuda po ID-u, hasProfile je false, similarity je null i nema razloga.
2. Pozvati GET /api/Recommendations/favorite-sports za trenutni izbor. PUT na istoj adresi sa tijelom `{"sportIds":[1]}` zamjenjuje izbor ako sport 1 postoji. Prazan niz briše izbor.
3. Pozvati GET /api/Recommendations?page=1&pageSize=10&includeTotalCount=true. Svaki rezultat ima teren, sličnost i pozitivne doprinose s objašnjenjima. Sama prosječna ocjena nije dovoljna za prikaz.
4. Poslati POST /api/Courts/search sa `{"cityId":1,"maxPrice":20,"minRating":4}` za postojeći grad i ponoviti GET. Provjeriti promjenu doprinosa za grad, cijenu i ocjenu.

SQL filtrira aktivne terene aktivnih centara prema filterima kataloga. Za mali seminarski katalog svi kandidati se učitavaju zajedno i rangiraju u memoriji prije paginacije. Veća sličnost ide prva, zatim manji ID. Ako nema podudaranja, API vraća praznu listu i poruku. Rangiranje ne garantuje slobodan termin.

[Automatski testovi](Sportly.Tests/RecommendationTests.cs) provjeravaju pristup, izolaciju profila, doprinose, redoslijed rezultata po sličnosti, granice cijena i nedostajuće podatke.
