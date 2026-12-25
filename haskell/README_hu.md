# Blackjack - Haskell

Konzolos Blackjack (21) játék tiszta funkcionális Haskell nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika és ANSI színek a terminálban
- Zseton és tétkezelés, automatikus újratöltési lehetőség
- Nulla külső cabal/stack csomagfüggőség (standard `base` és `time` modulokkal működik)

## Fordítás és futtatás

### Konzolos verzió (CLI)

```bash
cd haskell && ghc -O2 Blackjack.hs -o blackjack && ./blackjack
```

### Grafikus felület (Web GUI)

```bash
cd haskell && ghc -O2 -threaded BlackjackGui.hs -o blackjack-gui && ./blackjack-gui
```

*(Automatikusan szabad portot foglal és megnyitja az alapértelmezett böngészőt).*
