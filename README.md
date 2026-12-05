# Treeni

Henkilökohtainen treeni-, ravinto- ja lisäravinnesovellus. Staattinen PWA: ei palvelinta, ei tiliä, ei maksuja.
Kaikki tiedot tallentuvat selaimen IndexedDB:hen. Ruokahaku käyttää Open Food Factsia (ilmainen, ei avainta).

## Ominaisuudet

- **Tänään**: kalorit ja makrot tavoitteita vasten, päivän treeni ja lisäravinteiden checklist yhdellä silmäyksellä.
- **Treeni**: sarjojen kirjaus, edellisen kerran luvut näkyvissä, aiemman treenin voi kopioida pohjaksi.
- **Ravinto**: päiväkirja aterioittain, omat ja tallennetut ruoat, haku ja viivakoodi (Open Food Facts), eri kalorit treeni- ja lepopäivälle.
- **Lisät**: päivittäinen checklist ajankohdan mukaan, purkin annosvarasto ja varoitus kun jäljellä on enintään 7 annosta. Lisäravinteen makrot lasketaan päivän summaan.
- **Kehitys**: painokäyrä, viikkoyhteenveto, ennätykset (paino ja 1RM-arvio).
- Toimii offline, asennettavissa kotinäytölle, JSON-vienti ja -tuonti varmuuskopioon.

## Käyttöönotto (GitHub Pages, ilmainen)

1. Luo GitHubiin uusi julkinen repo (esim. `treeni`) ja pushaa tämän kansion sisältö `main`-haaraan.
2. Repossa: **Settings → Pages → Build and deployment → Deploy from a branch → `main` / `(root)` → Save**.
3. Sivu aukeaa osoitteessa `https://<käyttäjä>.github.io/<repo>/` minuutin sisällä.
4. Puhelimella: avaa osoite, Safari: **Jaa → Lisää kotinäyttöön**. Chrome: **Asenna sovellus**.

Sama kansio toimii sellaisenaan myös Cloudflare Pagesissa, Netlifyssä ja muissa staattisissa hosteissa.

## Tärkeää tietojen säilymisestä

Data on vain siinä selaimessa, jossa sovellusta käytetään. Safari voi poistaa sivuston tietoja, jos sovellusta ei käytä
pitkään aikaan. Asenna sovellus kotinäytölle, paina **Kehitys → Pyydä pysyvää tallennusta** ja vie varmuuskopio
(**Kehitys → Vie**) silloin tällöin. Samalla tiedostolla siirrät tiedot toiselle laitteelle (**Tuo**).

## Kehitys

```
node --test tests/logic.test.mjs     # logiikkatestit (ei riippuvuuksia)
python3 -m http.server 8765          # paikallinen palvelin, avaa http://localhost:8765
```

Ei build-vaihetta eikä npm-riippuvuuksia. Logiikka on `js/logic.js`, tallennus `js/db.js`, ruokahaku `js/off.js`, käyttöliittymä `js/app.js`.
Kun muutat tiedostoja, nosta `CACHE`-versio tiedostossa `sw.js`, jotta vanhat välimuistissa olevat tiedostot vaihtuvat.

## Ruokatietokanta

Open Food Facts kattaa pakatut tuotteet ja viivakoodit maailmanlaajuisesti, ja sen tiedot ovat yhteisön ylläpitämiä, joten
yksittäisissä tuotteissa voi olla puutteita. Siksi omat ruoat voi tallentaa itse. FatSecret ei sovi staattiselle sivulle,
koska sen token vaatii salaisen avaimen ja sallittuja IP-osoitteita.
