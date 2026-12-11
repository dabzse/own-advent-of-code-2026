# Blackjack - Swift

Konzolos (CLI) és beépített grafikus (Web GUI) Blackjack (21) játék Swift nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- **Konzolos mód**: ASCII kártya grafika és ANSI színek a terminálban
- **Grafikus mód**: Beépített könnyűsúlyú HTTP szerver a POSIX socket API segítségével (zero külső csomagfüggőség), zöld posztó asztallal és automatikus böngészőmegnyitással
- Zseton és tétkezelés, automatikus újratöltési lehetőség

## Futtatás

### Konzolos mód (CLI)

```bash
swift swift/main.swift
```

vagy lefordítva binárissá:

```bash
cd swift
swiftc main.swift -o blackjack
./blackjack
```

### Grafikus mód (Web GUI)

```bash
swift swift/gui.swift
```

vagy lefordítva binárissá:

```bash
cd swift
swiftc gui.swift -o blackjack-gui
./blackjack-gui
```
