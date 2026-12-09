# Blackjack - Pascal (Free Pascal / Lazarus)

Konzolos (CLI), beépített grafikus (Web GUI) és Lazarus LCL asztali grafikus Blackjack (21) kaszinó játék Pascal nyelven.

## Tulajdonságok

- **Választható pakliméret**: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap), Fisher-Yates keveréssel
- **3 személyes kaszinó asztal**:
  - 1. szék: `X (Gép)` - gépi bot alapstratégiával
  - 1. szék: `Játékos (Te)` - kiemelt arany kerettel
  - 1. szék: `Z (Gép)` - gépi bot alapstratégiával
  - Fent: `Osztó (Dealer)` - 17-nél megáll
- **Klasszikus kaszinó szabályok**: Blackjack 3:2 arányban fizet, Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- **Konzolos mód (CLI)**: Unicode/ANSI kártyagrafika és kártyaszínek a terminálban
- **Beépített Web GUI mód**: Sockets alapú beépített HTTP szerver, zöld posztó asztallal és automatikus böngészőmegnyitással
- **Lazarus LCL Desktop GUI**: Natív Lazarus form (`.lpi`, `.lfm`, `.lpr`) asztali felület

## Követelmények

- **Free Pascal Compiler (`fpc`)**: 3.2+ verzió (már elérhető a rendszeren)
- *(Opcionális)* **Lazarus IDE / lazbuild**: az LCL asztali grafikus projekthez (`apt install lazarus`)

## Fordítás és futtatás

### 1. Konzolos felület (CLI)

Fordítás és futtatás egyszerűen:

```bash
cd pascal
fpc -O2 main.pas -oblackjack
./blackjack
```

vagy Make segítségével:

```bash
cd pascal
make cli
./blackjack
```

### 2. Beépített grafikus felület (Web GUI)

A beépített webes GUI nem igényel külső könyvtárat, standard Free Pascal segítségével azonnal fordul és megnyitja a böngészőt:

```bash
cd pascal
fpc -O2 gui.pas -oblackjack-gui
./blackjack-gui
```

vagy Make segítségével:

```bash
cd pascal
make gui
./blackjack-gui
```

### 3. Lazarus Desktop GUI (LCL)

Nyisd meg a `pascal/lazarus/BlackjackLazarus.lpi` projektfájlt a Lazarus IDE-ben, majd nyomj `F9`-et (Futtatás), vagy fordítsd parancssorból:

```bash
cd pascal/lazarus
lazbuild BlackjackLazarus.lpi
./BlackjackLazarus
```
