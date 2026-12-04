# Blackjack - Ruby

Konzolos Blackjack (21) játék Ruby 3.x nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika és ANSI színek a terminálban
- Zseton és tétkezelés, automatikus újratöltési lehetőség
- Beépített standard könyvtár (külső gem függőség nélkül)

## Futtatás

### Konzolos verzió (CLI)

```bash
ruby ruby/blackjack.rb
```

vagy közvetlenül a mappában: `ruby blackjack.rb`

### Grafikus felület (Web GUI)

```bash
ruby ruby/gui.rb
```

vagy közvetlenül a mappában: `ruby gui.rb` (automatikusan megnyitja a böngészőt).
