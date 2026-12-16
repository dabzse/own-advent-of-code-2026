# Blackjack - Bash

Konzolos Blackjack (21) játék tiszta Bash (Linux Shell) szkriptként írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika és ANSI színek a terminálban
- Zseton és tétkezelés, automatikus újratöltési lehetőség
- Nulla függőség: közvetlenül futtatható bármilyen modern Linux / Bash 4+ környezetben

## Futtatás

### Konzolos felület (CLI)

```bash
bash bash/blackjack.sh
```

### Grafikus felület (Zenity GUI)

```bash
bash bash/blackjack_gui.sh
```
