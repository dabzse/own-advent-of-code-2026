# Blackjack - Rust

Konzolos Blackjack (21) játék Rust nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- ASCII kártya grafika és ANSI színek a terminálban
- Zseton és tétkezelés, automatikus újratöltési lehetőség
- Nulla külső függőség (zero dependencies)

## Futtatás

### Konzolos verzió (CLI)

```bash
cargo run --manifest-path rust/Cargo.toml
```

vagy közvetlenül a mappában: `cargo run`

### Grafikus felület (Web GUI)

```bash
cargo run --manifest-path rust/Cargo.toml --bin gui
```

vagy közvetlenül a mappában: `cargo run --bin gui` *(automatikusan megnyitja a böngészőt).*
