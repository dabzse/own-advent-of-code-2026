# ♠ ♥ Blackjack (21) gyűjtemény ♦ ♣

Blackjack (21) játék implementációk **25 különböző programozási nyelven**, egységes kaszinó szabályrendszerrel, zsetonkezeléssel és mindegyikhez konzolos (CLI) és grafikus (GUI / Web GUI) felülettel.

## Támogatott nyelvek és mappák

| Nyelv          | Fő fájl(ok) – CLI \| GUI                             | Futtatás – CLI                                                                                   | Futtatás – GUI / Web GUI                                                                                  |
| :------------- | :--------------------------------------------------- | :----------------------------------------------------------------------------------------------- | :-------------------------------------------------------------------------------------------------------- |
| **Python**     | `python/main.py`, `python/gui.py`                    | `python3 python/main.py`                                                                         | `python3 python/gui.py`                                                                                   |
| **JavaScript** | `javascript/blackjack.js`, `javascript/index.html`   | `node javascript/blackjack.js`                                                                   | `javascript/index.html` *(böngészőben)*                                                                   |
| **Lua**        | `lua/blackjack.lua`, `lua/blackjack_gui.lua`         | `lua lua/blackjack.lua`                                                                          | `lua lua/blackjack_gui.lua`                                                                               |
| **Ruby**       | `ruby/blackjack.rb`, `ruby/gui.rb`                   | `ruby ruby/blackjack.rb`                                                                         | `ruby ruby/gui.rb`                                                                                        |
| **PHP**        | `php/blackjack.php`, `php/gui.php`                   | `php php/blackjack.php`                                                                          | `php php/gui.php`                                                                                         |
| **TypeScript** | `typescript/src/main.ts`, `typescript/src/gui.ts`    | `cd typescript && tsc && node dist/main.js`                                                      | `cd typescript && tsc && node dist/gui.js`                                                                |
| **Dart**       | `dart/blackjack.dart`, `dart/gui.dart`               | `dart dart/blackjack.dart`                                                                       | `dart dart/gui.dart`                                                                                      |
| **Go**         | `go/main.go`, `go/gui.go`                            | `cd go && go run .`                                                                              | `cd go && go run gui.go`                                                                                  |
| **Pascal**     | `pascal/main.pas`, `pascal/gui.pas`, `lazarus/`      | `cd pascal && fpc -O2 main.pas -oblackjack && ./blackjack`                                       | `cd pascal && fpc -O2 gui.pas -oblackjack-gui && ./blackjack-gui`                                         |
| **Kotlin**     | `kotlin/Blackjack.kt`, `kotlin/BlackjackGui.kt`      | `cd kotlin && kotlinc Blackjack.kt -include-runtime -d Blackjack.jar && java -jar Blackjack.jar` | `cd kotlin && kotlinc BlackjackGui.kt -include-runtime -d BlackjackGui.jar && java -jar BlackjackGui.jar` |
| **Swift**      | `swift/main.swift`, `swift/gui.swift`                | `swift swift/main.swift`                                                                         | `swift swift/gui.swift`                                                                                   |
| **C#**         | `csharp/Program.cs`, `csharp/Gui.cs`                 | `dotnet run --project csharp`                                                                    | `dotnet run --project csharp -- --gui`                                                                    |
| **Java**       | `java/blackjack/Blackjack.java`, `BlackjackGui.java` | `java java/blackjack/Blackjack.java`                                                             | `java java/blackjack/BlackjackGui.java`                                                                   |
| **R**          | `r/blackjack.R`, `r/blackjack_gui.R`                 | `Rscript r/blackjack.R`                                                                          | `Rscript r/blackjack_gui.R`                                                                               |
| **Julia**      | `julia/blackjack.jl`, `julia/gui.jl`                 | `julia julia/blackjack.jl`                                                                       | `julia julia/gui.jl`                                                                                      |
| **Bash**       | `bash/blackjack.sh`, `bash/blackjack_gui.sh`         | `bash bash/blackjack.sh`                                                                         | `bash bash/blackjack_gui.sh`                                                                              |
| **Perl**       | `perl/blackjack.pl`, `perl/blackjack_gui.pl`         | `perl perl/blackjack.pl`                                                                         | `perl perl/blackjack_gui.pl`                                                                              |
| **Elixir**     | `elixir/blackjack.exs`, `elixir/gui.exs`             | `elixir elixir/blackjack.exs`                                                                    | `elixir elixir/gui.exs`                                                                                   |
| **Clojure**    | `clojure/blackjack.clj`, `clojure/blackjack_gui.clj` | `clojure -M clojure/blackjack.clj` *(vagy `bb clojure/blackjack.clj`)*                           | `clojure -M clojure/blackjack_gui.clj`                                                                    |
| **Scala**      | `scala/Blackjack.scala`, `scala/BlackjackGui.scala`  | `scala -nc scala/Blackjack.scala`                                                                | `scala -nc scala/BlackjackGui.scala`                                                                      |
| **C**          | `c/main.c`, `c/gui.c`                                | `cd c && make && ./blackjack`                                                                    | `cd c && make gui && ./blackjack-gui`                                                                     |
| **Zig**        | `zig/main.zig`, `zig/gui.zig`                        | `zig run zig/main.zig`                                                                           | `zig run zig/gui.zig`                                                                                     |
| **C++**        | `cpp/main.cpp`, `cpp/gui.cpp`                        | `cd cpp && make && ./blackjack`                                                                  | `cd cpp && make gui && ./blackjack-gui`                                                                   |
| **Rust**       | `rust/src/main.rs`, `rust/src/bin/gui.rs`            | `cargo run --manifest-path rust/Cargo.toml`                                                      | `cargo run --manifest-path rust/Cargo.toml --bin gui`                                                     |
| **Haskell**    | `haskell/Blackjack.hs`, `haskell/BlackjackGui.hs`    | `cd haskell && ghc -O2 Blackjack.hs -o blackjack && ./blackjack`                                 | `cd haskell && ghc -O2 -threaded BlackjackGui.hs -o blackjack-gui && ./blackjack-gui`                     |

---

## Játékszabályok és funkciók

Mind a **25 megvalósítás** azonos, szigorú kaszinó Blackjack szabályrendszert követ:

1. **Választható pakliméret (Deck selection)**:
   - **1 pakli (52 lap)**: alapértelmezett választás a klasszikus egypaklis játékhoz.
   - **4 pakli (208 lapos cipő)**: a kaszinókban megszokott cipőméret, automatikus újrakeveréssel ha a lapok száma a küszöb alá esik.
2. **3 személyes kaszinó asztal botokkal (Multiplayer Table)**:
   - **1. szék (balra)**: `X (Gép)` – gépi játékos alapstratégiával.
   - **2. szék (középen)**: `Játékos (Te)` – az emberi játékos kiemelt arany fókusszal.
   - **3. szék (jobbra)**: `Z (Gép)` – gépi játékos alapstratégiával.
   - **Fent**: `Osztó (Dealer)` – mindhárom szék ellen függetlenül versenyez.
3. **Kártyaértékek**:
   - 2–10: számszerű névérték.
   - J, Q, K (Bubi, Dáma, Király): 10 pont.
   - A (Ász): 11 vagy 1 pont (dinamikus Soft/Hard kézszámítás a besokallás elkerülésére).
4. **Kezdeti osztás**:
   - Mind a három játékos (X, Te, Z) és az osztó 2-2 lapot kap.
   - Az osztó második lapja rejtett marad a játékosok döntései alatt.
5. **Kör menete**:
   - Elsőként `X (Gép)` játssza le a körét.
   - Másodikként `Játékos (Te)` dönt: Lapkérés, megállás vagy duplázás.
   - Harmadikként `Z (Gép)` játssza le a körét.
   - Ha legalább egy játékos nem sokallt be: az osztó felfedi lapját és húz 17 pontig.
   - Független Showdown eredményhirdetés mindhárom székre.
6. **Natural Blackjack (21 két lapból)**:
   - 3:2 arányú azonnali kifizetés (1,5× nyeremény a tétre).
   - Ha mindkét félnek Blackjackje van: Döntetlen (Push), a teljes tét visszajár.
7. **Játékos döntési lehetőségek**:
   - **(H) Hit [Lapkérés]**: új lap húzása. Ha a pontszám 21 fölé megy, besokallás (Bust).
   - **(S) Stand [Megállás]**: kéz lezárása, a következő játékos / osztó következik.
   - **(D) Double Down [Duplázás]**: az első körben, ha van elegendő zseton: a tét megduplázódik, pontosan egy további lapot kap a játékos, majd automatikusan megáll.
8. **Osztó mesterséges intelligenciája**:
   - Az osztó kötelezően lapot húz 16 pontig, és 17 vagy afelett köteles megállni (Soft/Hard 17 szabály).
9. **Egyenleg és zsetonkezelés**:
   - Kezdő egyenleg: $1,000.
   - Minimális tét: $10.
   - Ha az egyenleg elfogy, a játékosnak lehetősége van újratölteni ($1,000) vagy kilépni.
10. **Vizuális felület**:
    - **CLI**: Egységes vízszintes 3 személyes asztal kártyadoboz-grafikával, ANSI színkódokkal (♠ ♥ ♦ ♣).
    - **GUI**: Modern grafikus felületek (Tkinter, Web GUI, Zenity, Lazarus LCL, Swing, Tcl/Tk, GTK 3) zöld kaszinó posztó asztallal és 3 személyes elrendezéssel.

---

## Gyorsindítás nyelvenként

### 1. Python

```bash
# Konzolos (CLI):
python3 python/main.py

# Grafikus (Tkinter GUI):
python3 python/gui.py
```

### 2. JavaScript (Node.js és web)

```bash
# Terminálban:
node javascript/blackjack.js

# Böngészőben:
# Nyisd meg a javascript/index.html fájlt bármely böngészőben!
```

### 3. Lua

```bash
# Konzolos (CLI):
lua lua/blackjack.lua

# Grafikus (Zenity GUI):
lua lua/blackjack_gui.lua
```

### 4. Ruby

```bash
# Konzolos (CLI):
ruby ruby/blackjack.rb

# Grafikus (Web GUI):
ruby ruby/gui.rb
```

### 5. PHP

```bash
# Konzolos (CLI):
php php/blackjack.php

# Grafikus (Web GUI):
php php/gui.php
```

### 6. TypeScript

```bash
# Konzolos (CLI):
cd typescript && tsc && node dist/main.js

# Grafikus (Web GUI):
cd typescript && tsc && node dist/gui.js
```

### 7. Dart

```bash
# Konzolos (CLI):
dart dart/blackjack.dart

# Grafikus (Web GUI):
dart dart/gui.dart
```

### 8. Go

```bash
# Konzolos (CLI):
cd go && go run .

# Grafikus (Web GUI):
cd go && go run gui.go
```

### 9. Pascal (Free Pascal / Lazarus)

```bash
# Konzolos (CLI):
cd pascal && fpc -O2 main.pas -oblackjack && ./blackjack

# Grafikus (Web GUI):
cd pascal && fpc -O2 gui.pas -oblackjack-gui && ./blackjack-gui

# Lazarus Desktop GUI:
# Nyisd meg a pascal/lazarus/BlackjackLazarus.lpi fájlt Lazarusban!
```

### 10. Kotlin

```bash
# Konzolos (CLI):
cd kotlin
kotlinc Blackjack.kt -include-runtime -d Blackjack.jar
java -jar Blackjack.jar

# Grafikus (Swing GUI):
cd kotlin
kotlinc BlackjackGui.kt -include-runtime -d BlackjackGui.jar
java -jar BlackjackGui.jar
```

### 11. Swift

```bash
# Konzolos (CLI):
swift swift/main.swift

# Grafikus (Web GUI):
swift swift/gui.swift
```

### 12. C\#

```bash
# Konzolos (CLI):
dotnet run --project csharp

# Grafikus (Web GUI):
dotnet run --project csharp -- --gui
```

### 13. Java

```bash
# Konzolos (CLI):
java java/blackjack/Blackjack.java

# Grafikus (Swing GUI):
java java/blackjack/BlackjackGui.java
```

### 14. R

```bash
# Konzolos (CLI):
Rscript r/blackjack.R

# Grafikus (Tcl/Tk GUI):
Rscript r/blackjack_gui.R
```

### 15. Julia

```bash
# Konzolos (CLI):
julia julia/blackjack.jl

# Grafikus (Web GUI):
julia julia/gui.jl
```

### 16. Bash

```bash
# Konzolos (CLI):
bash bash/blackjack.sh

# Grafikus (Zenity GUI):
bash bash/blackjack_gui.sh
```

### 17. Perl

```bash
# Konzolos (CLI):
perl perl/blackjack.pl

# Grafikus (Perl/Tk GUI):
perl perl/blackjack_gui.pl
```

### 18. Elixir

```bash
# Konzolos (CLI):
elixir elixir/blackjack.exs

# Grafikus (Web GUI):
elixir elixir/gui.exs
```

### 19. Clojure

```bash
clojure clojure/blackjack.clj

# vagy hivatalos tools.deps CLI-vel:
clj -M clojure/blackjack.clj

# Babashka használatával:
bb clojure/blackjack.clj

# Grafikus (Swing GUI):
clojure clojure/blackjack_gui.clj

# vagy:
clj -M clojure/blackjack_gui.clj
```

### 20. Scala

```bash
# Konzolos (CLI):
scala -nc scala/Blackjack.scala

# Grafikus (Swing GUI):
scala -nc scala/BlackjackGui.scala
```

### 21. C

```bash
# Konzolos (CLI):
cd c && make && ./blackjack

# Grafikus (GTK 3 GUI):
cd c && make gui && ./blackjack-gui
```

### 22. Zig

```bash
# Konzolos (CLI):
zig run zig/main.zig

# Grafikus (Web GUI):
zig run zig/gui.zig
```

### 23. C++

```bash
# Konzolos (CLI):
cd cpp && make && ./blackjack

# Grafikus (GTK 3 GUI):
cd cpp && make gui && ./blackjack-gui
```

### 24. Rust

```bash
# Konzolos (CLI):
cargo run --manifest-path rust/Cargo.toml

# Grafikus (Web GUI):
cargo run --manifest-path rust/Cargo.toml --bin gui
```

### 25. Haskell

```bash
# Konzolos (CLI):
cd haskell && ghc -O2 Blackjack.hs -o blackjack && ./blackjack

# Grafikus (Web GUI):
cd haskell && ghc -O2 -threaded BlackjackGui.hs -o blackjack-gui && ./blackjack-gui
```

---

## Nyelvek összehasonlítása és rendezése

A projekt gyökérkönyvtárában két dedikált elemző fájl található a 25 nyelv összehasonlítására:

1. **[`orderby_hardness.txt`](orderby_hardness.txt)**: A nyelvek nehézségi sorrendje a legkönnyebbtől a legnehezebbig (tanulási görbe, szintaxis, memóriakezelés és paradigmák alapján).
2. **[`orderby_popularity.txt`](orderby_popularity.txt)**: A nyelvek globális népszerűségi sorrendje (TIOBE Index, GitHub Octoverse, Stack Overflow felmérések és piaci jelenlét alapján).

---

## Takarítás és binárisok törlése (`delbin.sh`)

A projekt tartalmaz egy kényelmi karbantartó szkriptet ([`delbin.sh`](delbin.sh)), amellyel egyetlen paranccsal eltávolítható az összes fordítási melléktermék:

- **Python**: `__pycache__/`, `*.pyc`
- **TypeScript**: `typescript/dist/`
- **Go**: `go/blackjack`, `go/blackjack-gui`, `go/main`, `go/gui`, `go/*.exe`
- **Pascal**: `pascal/blackjack`, `pascal/blackjack-gui`, `pascal/*.o`, `pascal/*.ppu`
- **Kotlin / Java**: `*.class`, `*.jar` (pl. `Blackjack.jar`, `BlackjackGui.jar`)
- **C#**: `csharp/bin/`, `csharp/obj/`
- **C / C++**: `c/blackjack`, `c/blackjack-gui`, `cpp/blackjack`, `cpp/blackjack-gui`, tárgykódok (`*.o`)
- **Zig**: lefordított futtatható állományok és gyorsítótárak (`zig-cache/`, `zig-out/`)
- **Rust**: `rust/target/`
- **Haskell**: `haskell/blackjack`, `haskell/blackjack-gui`, `*.hi`, `*.o`

Futtatás:

```bash
./delbin.sh
```
