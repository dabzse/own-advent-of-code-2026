# Blackjack - TypeScript

Konzolos Blackjack (21) játék TypeScript / Node.js környezetben írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika és ANSI színek a terminálban
- Zseton és tétkezelés, automatikus újratöltési lehetőség
- Beépített `node:readline/promises` (külső npm csomagok nélkül működik)

## Fordítás és futtatás

### Konzolos verzió (CLI)

```bash
cd typescript && tsc && node dist/main.js
```

vagy:

```bash
npm start
```

### Grafikus felület (Web GUI)

```bash
cd typescript && tsc && node dist/gui.js
```

vagy:

```bash
npm run gui
```

vagy:

```bash
pnpm run gui
```

*(Automatikusan szabad portot foglal, és megnyitja az alapértelmezett böngészőt).*
