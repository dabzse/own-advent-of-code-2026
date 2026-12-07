import 'dart:io';
import 'dart:math';

/**
 * Blackjack (21) - Dart CLI Implementation
 * - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
 * - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 */

class Colors {
  static const reset  = "\x1B[0m";
  static const bold   = "\x1B[1m";
  static const red    = "\x1B[31m";
  static const green  = "\x1B[32m";
  static const yellow = "\x1B[33m";
  static const cyan   = "\x1B[36m";
  static const white  = "\x1B[37m";
  static const gray   = "\x1B[90m";
}

class Card {
  final String rank;
  final String suit;

  Card(this.rank, this.suit);

  int get value {
    if (rank == "J" || rank == "Q" || rank == "K") return 10;
    if (rank == "A") return 11;
    return int.parse(rank);
  }

  String get symbol {
    switch (suit) {
      case "Spades":   return "♠";
      case "Hearts":   return "♥";
      case "Diamonds": return "♦";
      case "Clubs":    return "♣";
      default:         return "?";
    }
  }

  String get color {
    if (suit == "Hearts" || suit == "Diamonds") return Colors.red;
    return Colors.white;
  }

  @override
  String toString() => "$rank$symbol";
}

class Deck {
  final List<Card> _cards = [];
  final int numDecks;
  final Random _rng = Random();

  Deck({this.numDecks = 1}) {
    reset();
  }

  void reset() {
    _cards.clear();
    const suits = ["Spades", "Hearts", "Diamonds", "Clubs"];
    const ranks = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"];
    for (var d = 0; d < numDecks; d++) {
      for (var s in suits) {
        for (var r in ranks) {
          _cards.add(Card(r, s));
        }
      }
    }
    _cards.shuffle(_rng);
  }

  Card draw() {
    if (_cards.length < 15) reset();
    return _cards.removeLast();
  }
}

class Hand {
  final List<Card> cards = [];
  void add(Card c) => cards.add(c);
  void clear() => cards.clear();

  int get score {
    var total = cards.fold<int>(0, (sum, c) => sum + c.value);
    var aces = cards.where((c) => c.rank == "A").length;
    while (total > 21 && aces > 0) {
      total -= 10;
      aces--;
    }
    return total;
  }

  bool get isBlackjack => cards.length == 2 && score == 21;
  bool get isBusted => score > 21;
}

void renderCards(List<Card> cards, {bool hideSecond = false}) {
  if (cards.isEmpty) return;
  final l0 = <String>[], l1 = <String>[], l2 = <String>[], l3 = <String>[], l4 = <String>[];
  for (var i = 0; i < cards.length; i++) {
    if (i == 1 && hideSecond) {
      l0.add("${Colors.gray}┌─────┐${Colors.reset}");
      l1.add("${Colors.gray}│░░░░░│${Colors.reset}");
      l2.add("${Colors.gray}│░ ? ░│${Colors.reset}");
      l3.add("${Colors.gray}│░░░░░│${Colors.reset}");
      l4.add("${Colors.gray}└─────┘${Colors.reset}");
    } else {
      final c = cards[i];
      final rl = c.rank.padRight(2);
      final rr = c.rank.padLeft(2);
      l0.add("${Colors.white}┌─────┐${Colors.reset}");
      l1.add("${Colors.white}│${c.color}$rl   ${Colors.white}│${Colors.reset}");
      l2.add("${Colors.white}│  ${c.color}${c.symbol}${Colors.white}  │${Colors.reset}");
      l3.add("${Colors.white}│   ${c.color}$rr${Colors.white}│${Colors.reset}");
      l4.add("${Colors.white}└─────┘${Colors.reset}");
    }
  }
  print(l0.join(" "));
  print(l1.join(" "));
  print(l2.join(" "));
  print(l3.join(" "));
  print(l4.join(" "));
}

void printBanner() {
  print("${Colors.cyan}${Colors.bold}");
  print("╔═════════════════════════════════════════════════════════════╗");
  print("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║");
  print("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║");
  print("║               Blackjack kifizetés aránya: 3:2               ║");
  print("╚═════════════════════════════════════════════════════════════╝${Colors.reset}\n");
}

void showTable(Hand xHand, Hand pHand, Hand zHand, Hand dHand, bool hideDealer, int chips, int bet, int numDecks) {
  print("\n${Colors.cyan}${Colors.bold}═════════════════════════════════════════════════════════════════${Colors.reset}");
  print(" Egyenleg: ${Colors.green}\$$chips${Colors.reset}  |  Tét: ${Colors.yellow}\$$bet${Colors.reset}  |  Pakli: $numDecks (${numDecks * 52} lap)");
  print("-----------------------------------------------------------------");
  if (hideDealer) {
    final up = dHand.cards.first;
    print("${Colors.bold}Osztó (Dealer) keze:${Colors.reset} [1 rejtett lap] (Látható: $up = ${up.value} pont)");
  } else {
    print("${Colors.bold}Osztó (Dealer) keze:${Colors.reset} ${Colors.yellow}${dHand.score} pont${Colors.reset}");
  }
  renderCards(dHand.cards, hideSecond: hideDealer);

  print("-----------------------------------------------------------------");
  print("${Colors.cyan}X (Gép): ${xHand.score} pont${Colors.reset}");
  renderCards(xHand.cards);

  print("-----------------------------------------------------------------");
  print("${Colors.bold}${Colors.yellow}Játékos (Te) keze: ${pHand.score} pont  |  Tét: \$$bet${Colors.reset}");
  renderCards(pHand.cards);

  print("-----------------------------------------------------------------");
  print("${Colors.cyan}Z (Gép): ${zHand.score} pont${Colors.reset}");
  renderCards(zHand.cards);
  print("${Colors.cyan}${Colors.bold}═════════════════════════════════════════════════════════════════${Colors.reset}\n");
}

bool botShouldHit(int score, int dealerUpVal) {
  return score < 12 || (score >= 12 && score <= 16 && dealerUpVal >= 7);
}

void playBotTurn(String name, Hand hand, int dealerUpVal, Deck deck) {
  print("\n${Colors.bold}--- $name (Gép) köre ---${Colors.reset}");
  if (hand.isBlackjack) {
    print("${Colors.yellow}$name Blackjackkel kezd! (21 pont)${Colors.reset}");
    return;
  }
  while (true) {
    final sc = hand.score;
    if (sc > 21) {
      print("${Colors.red}$name besokallt ($sc pont)!${Colors.reset}");
      break;
    } else if (botShouldHit(sc, dealerUpVal)) {
      final c = deck.draw();
      hand.add(c);
      print("${Colors.cyan}$name lapot húz: $c (Összesen: ${hand.score} pont)${Colors.reset}");
    } else {
      print("${Colors.green}$name megáll ($sc pontnál).${Colors.reset}");
      break;
    }
  }
}

void settleBot(String name, Hand hand, int dScore, bool dBj) {
  final sc = hand.score;
  final bj = hand.isBlackjack;
  if (sc > 21) {
    print("${Colors.red}$name (Gép): Besokallt ($sc pont) - Vesztett${Colors.reset}");
  } else if (bj && dBj) {
    print("${Colors.yellow}$name (Gép): Döntetlen (Push - mindkettő Blackjack)${Colors.reset}");
  } else if (bj) {
    print("${Colors.green}$name (Gép): ★ BLACKJACK! ★ Nyert (3:2)${Colors.reset}");
  } else if (dBj) {
    print("${Colors.red}$name (Gép): Vesztett az osztó Blackjackje ellen${Colors.reset}");
  } else if (dScore > 21 || sc > dScore) {
    print("${Colors.green}$name (Gép): Nyert ($sc vs $dScore)${Colors.reset}");
  } else if (dScore > sc) {
    print("${Colors.red}$name (Gép): Vesztett ($sc vs $dScore)${Colors.reset}");
  } else {
    print("${Colors.yellow}$name (Gép): Döntetlen ($sc pont)${Colors.reset}");
  }
}

String? readTrimmed(String prompt) {
  stdout.write(prompt);
  return stdin.readLineSync()?.trim();
}

int? getBet(int chips) {
  while (true) {
    final raw = readTrimmed("Egyenleged: ${Colors.green}\$$chips${Colors.reset}. Add meg a téted (10 - $chips, vagy 'q' kilépéshez) [50]: ");
    if (raw == null) return null;
    final low = raw.toLowerCase();
    if (low == "q" || low == "quit") return null;
    if (low.isEmpty) return min(50, chips);
    final val = int.tryParse(raw);
    if (val != null && val >= 10 && val <= chips) return val;
    print("${Colors.red}Érvénytelen tét! Add meg a 10 és $chips közötti összeget.${Colors.reset}");
  }
}

void main() {
  printBanner();
  final dAns = readTrimmed("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ");
  final numDecks = (dAns == "4") ? 4 : 1;
  print("${Colors.green}Kiválasztva: $numDecks pakli (${numDecks * 52} lap).${Colors.reset}\n");

  final deck = Deck(numDecks: numDecks);
  int chips = 1000;

  while (true) {
    if (chips < 10) {
      print("${Colors.red}${Colors.bold}Elfogytak a zsetonjaid!${Colors.reset}");
      final ans = readTrimmed("Szeretnél újratölteni \$1000 zsetont? (i/n): ");
      if (ans != null && ["i", "y", "igen", "yes"].contains(ans.toLowerCase())) {
        chips = 1000;
      } else {
        break;
      }
    }

    final betOpt = getBet(chips);
    if (betOpt == null) break;
    int bet = betOpt;
    chips -= bet;

    final xHand = Hand()..add(deck.draw())..add(deck.draw());
    final pHand = Hand()..add(deck.draw())..add(deck.draw());
    final zHand = Hand()..add(deck.draw())..add(deck.draw());
    final dHand = Hand()..add(deck.draw())..add(deck.draw());
    final dUp = dHand.cards.first.value;

    playBotTurn("X", xHand, dUp, deck);

    bool quitMid = false;
    if (pHand.isBlackjack) {
      print("\n${Colors.green}${Colors.bold}★ Játékos (Te) Blackjack (21)! ★${Colors.reset}");
    } else {
      while (true) {
        showTable(xHand, pHand, zHand, dHand, true, chips, bet, numDecks);
        final canDouble = pHand.cards.length == 2 && chips >= bet;
        final prompt = canDouble
            ? "Mit lépsz? [(H) Lapkérés / (S) Megállás / (D) Duplázás / (Q) Kilépés]: "
            : "Mit lépsz? [(H) Lapkérés / (S) Megállás / (Q) Kilépés]: ";
        final raw = readTrimmed(prompt);
        if (raw == null) {
          quitMid = true;
          break;
        }
        final act = raw.toLowerCase();
        if (act == "q" || act == "quit") {
          quitMid = true;
          break;
        } else if (act == "h" || act == "hit" || act == "l") {
          final c = deck.draw();
          pHand.add(c);
          print("${Colors.green}Húztál: $c (${pHand.score} pont)${Colors.reset}");
          if (pHand.score >= 21) break;
        } else if (act == "s" || act == "stand" || act == "m") {
          print("${Colors.cyan}Megálltál (${pHand.score} pont).${Colors.reset}");
          break;
        } else if (canDouble && (act == "d" || act == "double")) {
          chips -= bet;
          bet *= 2;
          final c = deck.draw();
          pHand.add(c);
          print("${Colors.yellow}Duplázás! Húzott lap: $c (${pHand.score} pont)${Colors.reset}");
          break;
        } else {
          print("${Colors.red}Érvénytelen választás!${Colors.reset}");
        }
      }
    }

    if (quitMid) break;

    playBotTurn("Z", zHand, dUp, deck);

    if (!xHand.isBusted || !pHand.isBusted || !zHand.isBusted) {
      print("\nAz osztó következik...");
      while (dHand.score < 17) {
        dHand.add(deck.draw());
      }
    }

    final dScore = dHand.score;
    final dBj = dHand.isBlackjack;
    final pScore = pHand.score;
    final pBj = pHand.isBlackjack;

    showTable(xHand, pHand, zHand, dHand, false, chips, bet, numDecks);
    print("${Colors.cyan}${Colors.bold}═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════${Colors.reset}");
    settleBot("X", xHand, dScore, dBj);

    if (pHand.isBusted) {
      print("${Colors.bold}${Colors.red}Játékos (Te): Besokalltál ($pScore pont)! Elvesztetted a tétet (-\$$bet).${Colors.reset}");
    } else if (pBj && dBj) {
      print("${Colors.bold}${Colors.yellow}Játékos (Te): Döntetlen (Push)! Mindkét félnek Blackjackje van.${Colors.reset}");
      chips += bet;
    } else if (pBj) {
      final profit = (bet * 1.5).floor();
      print("${Colors.bold}${Colors.green}Játékos (Te): ★ BLACKJACK! Nyertél 3:2 arányban! (+\$$profit)${Colors.reset}");
      chips += bet + profit;
    } else if (dBj) {
      print("${Colors.bold}${Colors.red}Játékos (Te): Az osztónak Blackjackje van! Vesztettél (-\$$bet).${Colors.reset}");
    } else if (dHand.isBusted) {
      print("${Colors.bold}${Colors.green}Játékos (Te): Az osztó besokallt ($dScore pont)! Nyertél! (+\$$bet)${Colors.reset}");
      chips += bet * 2;
    } else if (pScore > dScore) {
      print("${Colors.bold}${Colors.green}Játékos (Te): Nyertél! ($pScore vs $dScore) (+\$$bet)${Colors.reset}");
      chips += bet * 2;
    } else if (dScore > pScore) {
      print("${Colors.bold}${Colors.red}Játékos (Te): Az osztó nyert ($dScore vs $pScore). (-\$$bet)${Colors.reset}");
    } else {
      print("${Colors.bold}${Colors.yellow}Játékos (Te): Döntetlen (Push, $pScore pont)! A tét visszajár.${Colors.reset}");
      chips += bet;
    }

    settleBot("Z", zHand, dScore, dBj);
    print("\nJelenlegi egyenleged: ${Colors.green}\$$chips${Colors.reset}");

    final cont = readTrimmed("\nSzeretnél még egy kört játszani? (i/n) [i]: ");
    if (cont == null || ["n", "nem", "no", "q", "quit"].contains(cont.toLowerCase())) {
      break;
    }
  }

  print("\n${Colors.cyan}Köszönjük a játékot! Végső egyenleged: \$$chips. Viszlát!\n${Colors.reset}");
}
