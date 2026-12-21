# Blackjack - C

Konzolos Blackjack (21) játék C11 szabvány szerint írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika és ANSI színek a terminálban
- Zseton és tétkezelés, automatikus újratöltési lehetőség

## Fordítás és futtatás

### Konzolos felület (CLI)

```bash
make
./blackjack
```

### Grafikus felület (GTK 3 GUI)

```bash
make gui
./blackjack-gui
```
