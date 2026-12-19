# Blackjack (21) - Clojure implementáció

Ez a mappa a klasszikus kaszinó Blackjack játék modern, funkcionális **Clojure** (JVM / Babashka) megvalósítását tartalmazza mind konzolos (CLI), mind asztali grafikus (Swing GUI) felülettel.

## Jellemzők

- **Választható pakliméret**: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap), 3:2 arányú Natural Blackjack kifizetés.
- **Többszemélyes asztal**: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` játszik az `Osztó (Dealer)` ellen.
- **Játékos lehetőségek**: Lapkérés (*Hit*), Megállás (*Stand*), Duplázás (*Double Down*).
- **Osztó mesterséges intelligencia**: 16-ig kötelező lapot húzni, 17-nél és felette megáll.
- **Konzolos mód**: Vízszintes ASCII kártya rajzok színes ANSI szimbólumokkal (♠ ♥ ♦ ♣).
- **Grafikus mód**: Natív asztali Swing felület (`javax.swing.*`), zöld posztó asztallal, renderelt kártyalapokkal és vezérlőgombokkal.
- **Zsetonkezelés**: $1,000 kezdőtőke, minimális tét $10, re-buy lehetőség csőd esetén.
- **Funkcionális kód**: Immutábilis adatstruktúrák, `loop`/`recur` vezérlés és állapotkezelés Clojure atom segítségével.

## Követelmények

Bármelyik az alábbiak közül:

- [Clojure CLI](https://clojure.org/guides/getting_started) (`clojure`)
- [Babashka](https://babashka.org/) (`bb`)
- [Leiningen](https://leiningen.org/) (`lein`)
- vagy közvetlen futtatás Clojure JAR fájllal (`java -jar clojure.jar`)

## Futtatás

### Konzolos mód (CLI)

Clojure CLI használatával (Debian/Kali `apt` csomag, illetve hivatalos `clj`):

```bash
clojure clojure/blackjack.clj

# vagy hivatalos tools.deps CLI-vel:
clj -M clojure/blackjack.clj
```

Babashka használatával:

```bash
bb clojure/blackjack.clj
```

### Grafikus mód (Swing GUI)

```bash
clojure clojure/blackjack_gui.clj

# vagy:
clj -M clojure/blackjack_gui.clj
```
