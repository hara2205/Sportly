# Sportly

Seminarski rad iz Razvoja softvera II za 2025/26. Sportly povezuje korisnike koji rezervišu sportske terene s administratorima sportskih centara.

## Plan prema prijavi

- Flutter za Android — pretraga terena, kalendar dostupnosti, rezervacije, PayPal, historija, otkazivanje i refundacije, preporuke po kosinusnoj sličnosti i obavijesti.
- Flutter za Windows — pregled poslovanja, upravljanje terenima, terminima, cijenama, rezervacijama i refundacijama te PDF izvještaji.

## Kontrolna lista za razvoj i predaju

- [ ] Potvrditi odobrenje prijave na DL-u prije početka implementacije.
- [ ] Provjeriti da model ima najmanje 10 poslovnih tabela bez referentnih tabela.
- [ ] Odvojiti RabbitMQ worker u zaseban Docker servis. Provjeriti pokretanje kroz Docker Compose.
- [ ] Testirati autorizaciju po ulogama i vlasništvu, paginaciju i automatsko osvježavanje obavijesti.
- [ ] Omogućiti preuzimanje i ispis najmanje dva PDF izvještaja.
- [ ] Dokumentovati algoritam preporuke i provjeriti sve funkcionalnosti iz prijave.
- [ ] Objaviti izvorni kod bez tajni. Buildove predati kroz GitHub Release. Za finalnu predaju uključiti Immutable Releases prije objave.
- [ ] Na DLWMS predati link na tačan release. Nakon roka ne mijenjati repozitorij ni release.
