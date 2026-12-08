# Blackjack - Go

Konzolos (CLI) és beépített grafikus (Web GUI) Blackjack (21) játék Go nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- **Konzolos mód**: ASCII kártya grafika és ANSI színek a terminálban
- **Grafikus mód**: Beépített könnyűsúlyú HTTP szerver a `net/http` csomaggal, zöld posztó asztallal és automatikus böngészőmegnyitással
- Zseton és tétkezelés, automatikus újratöltési lehetőség
- Beépített standard könyvtár (külső függőség nélkül)

## Futtatás

### Konzolos felület (CLI)

```bash
go run .
```

vagy a gyökérből:

```bash
go run ./go
```

vagy bináris fordítás:

```bash
cd go && go build -o blackjack && ./blackjack
```

### Grafikus felület (Web GUI)

```bash
cd go && go run gui.go
```
