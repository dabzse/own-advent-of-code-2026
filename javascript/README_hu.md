# Blackjack - JavaScript

Blackjack (21) játék JavaScriptben, Node.js CLI és böngészős HTML5 / Canvas felülettel.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika terminálban ÉS zöld posztós modern böngészős felület (`index.html`)
- Zseton és tétkezelés, automatikus újratöltési lehetőség

## Futtatás

### Terminálban (CLI - Node.js)

```bash
node blackjack.js
```

vagy a projekt gyökeréből:

```bash
node javascript/blackjack.js
```

### Böngészőben (Grafikus felület)

Nyisd meg a [javascript/index.html](index.html) fájlt bármilyen webböngészőben!
