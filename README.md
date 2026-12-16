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
