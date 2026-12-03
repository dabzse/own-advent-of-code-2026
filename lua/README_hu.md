# Blackjack - Lua

Konzolos (CLI) és grafikus (GUI - Zenity) Blackjack (21) játék Lua nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- **Konzolos mód**: ASCII kártya grafika és ANSI színek a terminálban
- **Grafikus mód**: Natív GTK párbeszédablakok Zenity segítségével
- Zseton és tétkezelés, automatikus újratöltési lehetőség
- Kompatibilis: Lua 5.1, 5.2, 5.3, 5.4 és LuaJIT

## Futtatás

### Konzolos mód (CLI)

```bash
lua lua/blackjack.lua
```

vagy közvetlenül:

```bash
chmod +x lua/blackjack.lua
./lua/blackjack.lua
```

### Grafikus mód (Zenity GUI)

```bash
lua lua/blackjack_gui.lua
```

vagy közvetlenül:

```bash
chmod +x lua/blackjack_gui.lua
./lua/blackjack_gui.lua
```
