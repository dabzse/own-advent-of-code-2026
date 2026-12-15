# Blackjack (21) - Julia Implementáció

Ez a mappa a klasszikus kaszinó Blackjack játék idiomatikus, nagy teljesítményű **Julia** megvalósítását tartalmazza mind konzolos (CLI), mind beépített grafikus (Web GUI) felülettel.

## Jellemzők

- **Választható pakliméret**: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap), 3:2 arányú Natural Blackjack kifizetés.
- **Többszemélyes asztal**: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` játszik az `Osztó (Dealer)` ellen.
- **Játékos opciók**: Lapkérés (*Hit*), Megállás (*Stand*), Duplázás (*Double Down*).
- **Osztó mesterséges intelligencia**: 16-ig húz, 17-nél vagy felette megáll.
- **Konzolos megjelenítés**: Vízszintes ASCII kártya dobozok színes ANSI szimbólumokkal (♠ ♥ ♦ ♣).
- **Grafikus megjelenítés**: Beépített könnyűsúlyú HTTP szerver a Julia standard könyvtárával (`Sockets`), gyönyörű zöld posztó asztallal és automatikus böngészőmegnyitással.
- **Zsetonkezelés**: $1,000 induló bankroll, $10 minimális tét, automatikus re-buy lehetőség csőd esetén.
- **Külső csomagok nélkül**: Csak a Julia beépített standard moduljait (`Random`, `Sockets`) használja.

## Követelmények

- [Julia](https://julialang.org/downloads/) (1.6+)

## Futtatás

### Konzolos felület (CLI)

```bash
julia julia/blackjack.jl
```

### Grafikus felület (Web GUI)

```bash
julia julia/gui.jl
```
