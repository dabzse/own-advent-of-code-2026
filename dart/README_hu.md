# Blackjack (21) - Dart implementáció

Ez a mappa a klasszikus Blackjack játék tiszta, modern **Dart** megvalósítását tartalmazza mind konzolos (CLI), mind beépített grafikus (Web GUI) felülettel.

## Jellemzők

- **Választható pakliméret**: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap), 3:2 arányú Natural Blackjack kifizetés.
- **Többszemélyes asztal**: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` játszik az `Osztó (Dealer)` ellen.
- **Döntések**: Lapkérés (*Hit*), Megállás (*Stand*), Duplázás (*Double Down*).
- **Osztó mesterséges intelligencia**: 16-ig kötelezően húz, 17-nél vagy felette megáll.
- **Konzolos megjelenítés**: Vízszintes ASCII kártya rajzok színes ANSI szimbólumokkal (♠ ♥ ♦ ♣).
- **Grafikus megjelenítés**: Beépített könnyűsúlyú HTTP szerver a `dart:io` könyvtárral, modern kártyadizájnnal és automatikus böngészőmegnyitással.
- **Zsetonkezelés**: Kezdő $1,000 egyenleg, minimális tét $10, re-buy lehetőség csőd esetén.

## Követelmények

- [Dart SDK](https://dart.dev/get-dart) (2.12+ vagy 3.x)

## Futtatás

### Konzolos mód (CLI)

```bash
dart dart/blackjack.dart
```

vagy binárissá fordítva:

```bash
cd dart
dart compile exe blackjack.dart -o blackjack
./blackjack
```

### Grafikus mód (Web GUI)

```bash
dart dart/gui.dart
```
