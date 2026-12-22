# Blackjack (21) - Zig implementáció

Ez a mappa a klasszikus kaszinó Blackjack játék modern és memóriabiztos **Zig** nyelvű megvalósítását tartalmazza mind konzolos (CLI), mind beépített grafikus (Web GUI) felülettel.

## Jellemzők

- **Választható pakliméret**: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap), 3:2 arányú Natural Blackjack kifizetés.
- **Többszemélyes asztal**: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` játszik az `Osztó (Dealer)` ellen.
- **Játékos akciók**: Lapkérés (*Hit*), Megállás (*Stand*), Duplázás (*Double Down*).
- **Osztó mesterséges intelligencia**: 16-ig kötelező lapot húzni, 17-nél és felette megáll.
- **Konzolos mód**: Vízszintes ASCII dobozrajzok ANSI színekkel (♠ ♥ ♦ ♣).
- **Grafikus mód**: Beépített könnyűsúlyú HTTP szerver a Zig standard könyvtárával (`std.net`), gyönyörű kaszinó zöld posztó asztallal és automatikus böngészőmegnyitással.
- **Zsetonkezelés**: $1,000 kezdőtőke, minimális tét $10, re-buy lehetőség csőd esetén.
- **Zero külső függőség**: Kizárólag a Zig standard könyvtárát (`std`) használja.

## Követelmények

- [Zig](https://ziglang.org/download/) (0.17+)

## Futtatás

### Konzolos felület (CLI)

Közvetlen futtatás:

```bash
zig run zig/main.zig
```

Bináris fordítása és futtatása:

```bash
zig build-exe zig/main.zig -O ReleaseSafe
./main
```

### Grafikus felület (Web GUI)

Közvetlen futtatás:

```bash
zig run zig/gui.zig
```

Bináris fordítása és futtatása:

```bash
zig build-exe zig/gui.zig -O ReleaseSafe
./gui
```
