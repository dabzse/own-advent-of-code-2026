# Blackjack (21) - Elixir Implementáció

Ez a mappa a klasszikus kaszinó Blackjack játék tiszta, funkcionális **Elixir** nyelvű (BEAM VM) megvalósítását tartalmazza mind konzolos (CLI), mind beépített grafikus (Web GUI) felülettel.

## Jellemzők

- **Választható pakliméret**: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap), 3:2 arányú Natural Blackjack kifizetés.
- **Többszemélyes asztal**: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` játszik az `Osztó (Dealer)` ellen.
- **Játékos opciók**: Lapkérés (*Hit*), Megállás (*Stand*), Duplázás (*Double Down*).
- **Osztó mesterséges intelligencia**: 16-ig kötelezően húz, 17-nél és felette megáll.
- **Konzolos megjelenítés**: Vízszintes ASCII kártya rajzok ANSI színekkel és szimbólumokkal (♠ ♥ ♦ ♣).
- **Grafikus megjelenítés**: Beépített könnyűsúlyú HTTP szerver az Erlang `:gen_tcp` moduljával, zöld posztó asztallal és automatikus böngészőmegnyitással.
- **Zsetonkezelés**: $1,000 kezdőtőke, minimális tét $10, re-buy lehetőség csőd esetén.
- **Funkcionális állapotkezelés**: Immutábilis állapotátadások, külső függőségek nélkül.

## Követelmények

- [Elixir](https://elixir-lang.org/install.html) (1.12+) és Erlang/OTP

## Futtatás

### Konzolos felület (CLI)

```bash
elixir elixir/blackjack.exs
```

### Grafikus felület (Web GUI)

```bash
elixir elixir/gui.exs
```
