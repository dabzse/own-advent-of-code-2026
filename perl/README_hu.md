# Blackjack - Perl

Konzolos (CLI) és asztali grafikus (Perl/Tk GUI) Blackjack (21) játék Perl 5 nyelven írva.

## Tulajdonságok

- Választható pakliméret: 1 pakli (52 lap, alapértelmezett) vagy 4 paklis cipő (208 lap)
- Többszemélyes kaszinó asztal: `X (Gép)`, `Játékos (Te)` és `Z (Gép)` az `Osztó (Dealer)` ellen
- Valósághű kaszinó szabályok (Osztó 17-nél megáll, 3:2 Blackjack kifizetés)
- Lapkérés (Hit), Megállás (Stand), Duplázás (Double Down)
- **Konzolos mód**: ASCII kártya grafika és ANSI színek a terminálban
- **Grafikus mód**: Perl/Tk grafikus ablak Canvas kártyarajzolással és vezérlőgombokkal
- Zseton és tétkezelés, automatikus újratöltési lehetőség
- Beépített standard modulok (`List::Util`, `Time::HiRes`), nulla külső CPAN modul a CLI-hez

## Futtatás

### Konzolos mód (CLI)

```bash
perl perl/blackjack.pl
```

vagy közvetlenül:

```bash
chmod +x perl/blackjack.pl
./perl/blackjack.pl
```

### Grafikus felület (Perl/Tk GUI)

```bash
perl perl/blackjack_gui.pl
```
