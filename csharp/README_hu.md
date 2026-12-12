# Blackjack - C\#

Konzolos Blackjack (21) játék C# / .NET nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika és ANSI színek a terminálban
- Zseton és tétkezelés, automatikus újratöltési lehetőség

## Futtatás

**FONTOS**: először ellenőrizd le, hogy milyen **.NET** verziód van fent! Szükség szerint ennek megfelelően módosítsd ezt a sort a **`Blackjack.csproj`** fájlban:

```xml
<TargetFramework>net11.0</TargetFramework>
```

### Konzolos verzió (CLI)

```bash
dotnet run --project csharp
```

vagy közvetlenül a mappában: `dotnet run`

### Grafikus felület (Web GUI)

```bash
dotnet run --project csharp -- --gui
```

vagy közvetlenül a mappában: `dotnet run -- --gui` *(automatikusan megnyitja a böngészőt).*

(A `c#` szimbolikus link a `csharp` mappára mutat, így mindkét elérési út használható.)
