# Blackjack - Scala

Konzolos (CLI) és asztali grafikus (Swing GUI) Blackjack (21) játék Scala nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- **Konzolos mód**: ASCII kártya grafika és ANSI színek a terminálban
- **Grafikus mód**: Natív Swing asztali ablak zöld posztóval és renderelt kártyalapokkal
- Zseton és tétkezelés, automatikus újratöltési lehetőség

## Futtatás

### Konzolos felület (CLI)

Közvetlen futtatás (a `-nc` kapcsoló kikapcsolja a régi fordító-démont modern JDK alatt):

```bash
scala -nc scala/Blackjack.scala
```

vagy fordítva:

```bash
cd scala
scalac Blackjack.scala
scala Blackjack
```

### Grafikus felület (Swing GUI)

```bash
scala -nc scala/BlackjackGui.scala
```
