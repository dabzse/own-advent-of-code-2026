# Blackjack - R

Konzolos Blackjack (21) játék R nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika és ANSI színek a terminálban
- Zseton és tétkezelés, automatikus újratöltési lehetőség
- Beépített R báziskönyvtár (nulla külső CRAN csomagfüggőség)

## Futtatás

### Konzolos felület (CLI)

```bash
Rscript r/blackjack.R
```

### Grafikus felület (Tcl/Tk GUI)

```bash
Rscript r/blackjack_gui.R
```
