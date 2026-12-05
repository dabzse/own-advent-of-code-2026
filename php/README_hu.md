# Blackjack - PHP

Konzolos Blackjack (21) játék PHP 8.x nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika és ANSI színek a terminálban
- Zseton és tétkezelés, automatikus újratöltési lehetőség

## Futtatás

### Konzolos verzió (CLI)

```bash
php php/blackjack.php
```

vagy közvetlenül a mappában: `php blackjack.php`

### Grafikus felület (Web GUI)

```bash
php php/gui.php
```

vagy közvetlenül a mappában: `php gui.php` (automatikusan megnyitja a böngészőt).
