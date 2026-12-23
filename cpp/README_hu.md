# Blackjack - C++

Konzolos (CLI) és grafikus (GTK 3 GUI) Blackjack (21) játék modern C++20-ban írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- **Konzolos mód**: ASCII kártya grafika és ANSI színek a terminálban
- **Grafikus mód**: Natív GTK 3 ablakos grafikus felület zöld posztóval és vizuális kártyákkal
- Zseton és tétkezelés, automatikus újratöltési lehetőség

## Fordítás és futtatás

### Konzolos felület (CLI)

A mellékelt `Makefile` használatával:

```bash
make
./blackjack
```

vagy közvetlenül `g++`-szal:

```bash
g++ -std=c++20 -O2 main.cpp -o blackjack
./blackjack
```

### Grafikus felület (GTK 3 GUI)

```bash
make gui
./blackjack-gui
```
