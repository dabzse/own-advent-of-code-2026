# Blackjack - Kotlin

Konzolos (CLI) és asztali grafikus (Swing GUI) Blackjack (21) játék Kotlin nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- **Konzolos mód**: ASCII kártya grafika és ANSI színek a terminálban
- **Grafikus mód**: Natív Swing asztali ablak zöld kaszinó posztóval és renderelt kártyalapokkal
- Zseton és tétkezelés, automatikus újratöltési lehetőség

## Fordítás és futtatás

### Konzolos felület (CLI)

```bash
cd kotlin
kotlinc Blackjack.kt -include-runtime -d Blackjack.jar
java -jar Blackjack.jar
```

### Grafikus felület (Swing GUI)

```bash
cd kotlin
kotlinc BlackjackGui.kt -include-runtime -d BlackjackGui.jar
java -jar BlackjackGui.jar
```
