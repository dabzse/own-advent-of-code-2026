# Játékszabályok (Blackjack / 21)

## Alapok és pakli

- **Választható pakliméret**: **1 pakli (52 lap, alapértelmezett)** vagy **4 pakli (208 lap)** — a CLI-ben indításkor, a GUI-ban pedig gombokkal / választóablakkal állítható. Ha 15 lap alá csökken a cipő, automatikusan újrakeveredik.
- **Cél**: A lapok összértéke ne haladja meg a 21-et, ugyanakkor magasabb legyen, mint az **Osztó (Dealer)** pontszáma.
- **Lapok értéke**:
  - **2–10**: Névértéküknek megfelelő pont.
  - **J, Q, K** (figurák): **10 pont**.
  - **Ász (A)**: **11 vagy 1 pont**, attól függően, hogy melyik kedvezőbb (ha 11-gyel 21 fölé menne a kéz, automatikusan 1-re vált).

## Többszemélyes kaszinó asztal

Minden nyelv CLI és GUI verziójában 3 ülőhely játszik az osztó ellen:

1. **X (Gép)** (bal oldali ülés) — gépi alapstratégiát követ (< 12 esetén húz; 12–16 között húz, ha az osztó látható lapja ≥ 7; 17+ esetén megáll).
2. **Játékos (Te)** (középső ülés) — te irányítod a zsetonokkal (`Lapkérés / Hit`, `Megállás / Stand`, `Duplázás / Double Down`).
3. **Z (Gép)** (jobb oldali ülés) — szintén gépi alapstratégiával játszik közvetlenül utánad.

## A kör menete és kifizetés

1. **Tét és osztás**: Minden ülés és az osztó is 2-2 lapot kap (az osztó második lapja rejtett).
2. **Lépések sorrendje**: **X (Gép)** → **Játékos (Te)** → **Z (Gép)**.
3. **Osztó köre**: Ha bármelyik ülés még játékban van (≤ 21 pont), az osztó felfedi a rejtett lapját, és addig húz, amíg el nem éri a **17 pontot** (17+ esetén megáll).
4. **Kiértékelés**: Minden ülés külön-külön mérkőzik az osztóval:
   - **Natural Blackjack (első 2 lapból 21 pont)**: **3:2** arányú nyeremény (kivéve, ha az osztónak is Blackjackje van → Push / döntetlen).
   - **Győzelem vagy osztó besokallása**: **1:1** nyeremény (tét duplája jár vissza).
   - **Döntetlen (Push)**: A tét visszajár.
   - **Besokallás (> 21) vagy kisebb pontszám**: A tét elvész.
