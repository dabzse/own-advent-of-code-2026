#!/usr/bin/env dart

import 'dart:convert';
import 'dart:io';
import 'dart:math';

/**
 * ==============================================================================
 * Blackjack (21) - Dart Web GUI Implementation
 *   - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
 *   - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
 *   - Blackjack pays 3:2, Dealer stands on 17+
 *   - In-process HTTP server via dart:io (zero external dependencies)
 * ==============================================================================
 */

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
      case "Hearts":   return "♥";
      case "Diamonds": return "♦";
      case "Clubs":    return "♣";
      default:         return "♠";
    }
  }

  bool get isRed => suit == "Hearts" || suit == "Diamonds";

  Map<String, dynamic> toJson() => {
        'rank': rank,
        'suit': suit,
        'symbol': symbol,
        'isRed': isRed,
      };
}

class Shoe {
  final List<Card> cards = [];
  final Random _rng = Random();
  int numDecks;

  static const suits = ["Spades", "Hearts", "Diamonds", "Clubs"];
  static const ranks = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"];

  Shoe({this.numDecks = 1}) {
    reset();
  }

  void setDecks(int n) {
    numDecks = (n == 4) ? 4 : 1;
    reset();
  }

  void reset() {
    cards.clear();
    for (int d = 0; d < numDecks; d++) {
      for (final s in suits) {
        for (final r in ranks) {
          cards.add(Card(r, s));
        }
      }
    }
    cards.shuffle(_rng);
  }

  Card draw() {
    if (cards.length < 15) reset();
    return cards.removeLast();
  }
}

int calcScore(List<Card> hand) {
  int total = hand.fold(0, (sum, c) => sum + c.value);
  int aces = hand.where((c) => c.rank == "A").length;
  while (total > 21 && aces > 0) {
    total -= 10;
    aces--;
  }
  return total;
}

bool isBlackjack(List<Card> hand) => hand.length == 2 && calcScore(hand) == 21;

class GameState {
  final Shoe shoe = Shoe(numDecks: 1);
  final List<Card> xHand = [];
  final List<Card> playerHand = [];
  final List<Card> zHand = [];
  final List<Card> dealerHand = [];

  String xStatus = "Várakozik...";
  String xStatusType = "info";
  String pStatus = "Várakozik...";
  String pStatusType = "info";
  String zStatus = "Várakozik...";
  String zStatusType = "info";

  int chips = 1000;
  int currentBet = 50;
  bool inRound = false;
  bool hideDealer = true;
  bool gameOver = false;
  String message = "Tegyél tétet és kattints az Osztás gombra!";
  String msgType = "info";

  void actionDeck(int count) {
    if (inRound) return;
    shoe.setDecks(count);
    message = "Pakli beállítva: ${shoe.numDecks} pakli (${shoe.numDecks * 52} lap).";
    msgType = "info";
  }

  bool _botShouldHit(int sc, int dUp) => sc < 12 || (sc >= 12 && sc <= 16 && dUp >= 7);

  (String, String) _playBot(List<Card> hand, int dUp) {
    if (isBlackjack(hand)) return ("★ Blackjack!", "win");
    while (true) {
      final sc = calcScore(hand);
      if (sc > 21) return ("Besokallt ($sc)", "lose");
      if (_botShouldHit(sc, dUp)) {
        hand.add(shoe.draw());
      } else {
        return ("Megállt ($sc)", "info");
      }
    }
  }

  (String, String) _settleBot(List<Card> hand, int dScore, bool dBj) {
    final sc = calcScore(hand);
    final bj = isBlackjack(hand);
    if (sc > 21) return ("Besokallt ($sc) - Vesztett", "lose");
    if (bj && dBj) return ("Döntetlen (Push)", "push");
    if (bj) return ("★ BLACKJACK! Nyert (3:2)", "win");
    if (dBj) return ("Vesztett (Osztó BJ)", "lose");
    if (dScore > 21 || sc > dScore) return ("Nyert ($sc vs $dScore)", "win");
    if (dScore > sc) return ("Vesztett ($sc vs $dScore)", "lose");
    return ("Döntetlen ($sc)", "push");
  }

  void actionDeal() {
    if (chips < 10) {
      message = "Nincs elég zsetonod! Kattints az Újratöltés gombra.";
      msgType = "lose";
      gameOver = true;
      return;
    }

    if (currentBet > chips) currentBet = chips;
    chips -= currentBet;
    inRound = true;
    hideDealer = true;
    gameOver = false;

    xHand..clear()..add(shoe.draw())..add(shoe.draw());
    playerHand..clear()..add(shoe.draw())..add(shoe.draw());
    zHand..clear()..add(shoe.draw())..add(shoe.draw());
    dealerHand..clear()..add(shoe.draw())..add(shoe.draw());

    final dUp = dealerHand.first.value;
    final xRes = _playBot(xHand, dUp);
    xStatus = xRes.$1;
    xStatusType = xRes.$2;

    pStatus = "Te következel!";
    pStatusType = "active";
    zStatus = "Várakozik...";
    zStatusType = "info";
    message = "X (Gép) lépett. Te következel: Hit, Stand vagy Double!";
    msgType = "info";

    if (calcScore(playerHand) == 21) {
      endRound();
    }
  }

  void actionHit() {
    if (!inRound) return;
    playerHand.add(shoe.draw());
    if (calcScore(playerHand) >= 21) {
      endRound();
    }
  }

  void actionStand() {
    if (!inRound) return;
    endRound();
  }

  void actionDouble() {
    if (!inRound || playerHand.length != 2 || chips < currentBet) return;
    chips -= currentBet;
    currentBet *= 2;
    playerHand.add(shoe.draw());
    endRound();
  }

  void actionBet(int delta) {
    if (inRound) return;
    int nxt = currentBet + delta;
    if (nxt < 10) nxt = 10;
    if (nxt > chips) nxt = max(10, chips);
    currentBet = nxt;
  }

  void actionRefill() {
    chips = 1000;
    gameOver = false;
    message = "Újratöltve: \$1000! Jó játékot!";
    msgType = "info";
  }

  void endRound() {
    inRound = false;
    hideDealer = false;

    final dUp = dealerHand.first.value;
    _playBot(zHand, dUp);

    final xScore = calcScore(xHand);
    final pScore = calcScore(playerHand);
    final zScore = calcScore(zHand);

    if (xScore <= 21 || pScore <= 21 || zScore <= 21) {
      while (calcScore(dealerHand) < 17) {
        dealerHand.add(shoe.draw());
      }
    }

    final dScore = calcScore(dealerHand);
    final pBj = isBlackjack(playerHand);
    final dBj = isBlackjack(dealerHand);

    final xRes = _settleBot(xHand, dScore, dBj);
    xStatus = xRes.$1;
    xStatusType = xRes.$2;

    final zRes = _settleBot(zHand, dScore, dBj);
    zStatus = zRes.$1;
    zStatusType = zRes.$2;

    if (pScore > 21) {
      pStatus = "Besokalltál ($pScore)! -\$$currentBet";
      pStatusType = "lose";
      message = "Besokalltál ($pScore)! Vesztettél: -\$$currentBet.";
      msgType = "lose";
    } else if (pBj && dBj) {
      pStatus = "Döntetlen (Push)";
      pStatusType = "push";
      message = "Mindkét félnek Blackjackje van! Döntetlen (Push)!";
      msgType = "push";
      chips += currentBet;
    } else if (pBj) {
      final profit = (currentBet * 1.5).floor();
      pStatus = "★ BLACKJACK! +\$$profit";
      pStatusType = "win";
      message = "★ BLACKJACK! ★ Nyertél: +\$$profit!";
      msgType = "win";
      chips += currentBet + profit;
    } else if (dBj) {
      pStatus = "Vesztettél (Osztó BJ) -\$$currentBet";
      pStatusType = "lose";
      message = "Az osztónak Blackjackje van! Vesztettél: -\$$currentBet.";
      msgType = "lose";
    } else if (dScore > 21) {
      pStatus = "Nyertél! +\$$currentBet";
      pStatusType = "win";
      message = "Az osztó besokallt ($dScore)! Nyertél: +\$$currentBet!";
      msgType = "win";
      chips += currentBet * 2;
    } else if (pScore > dScore) {
      pStatus = "Nyertél ($pScore vs $dScore) +\$$currentBet";
      pStatusType = "win";
      message = "Nyertél ($pScore vs $dScore)! Nyeremény: +\$$currentBet!";
      msgType = "win";
      chips += currentBet * 2;
    } else if (dScore > pScore) {
      pStatus = "Vesztettél ($dScore vs $pScore)";
      pStatusType = "lose";
      message = "Az osztó nyert ($dScore vs $pScore)! Vesztettél: -\$$currentBet.";
      msgType = "lose";
    } else {
      pStatus = "Döntetlen ($pScore)";
      pStatusType = "push";
      message = "Döntetlen (Push, $pScore pont)! Tét visszajár.";
      msgType = "push";
      chips += currentBet;
    }
  }

  Map<String, dynamic> snapshot() {
    List<Map<String, dynamic>> dCardsJson = [];
    int dScore = 0;

    if (hideDealer && dealerHand.length >= 2) {
      dCardsJson.add(dealerHand[0].toJson());
      dCardsJson.add({'rank': '?', 'suit': 'hidden', 'symbol': '?', 'isRed': false});
      dScore = dealerHand[0].value;
    } else {
      dCardsJson = dealerHand.map((c) => c.toJson()).toList();
      dScore = calcScore(dealerHand);
    }

    return {
      'dealerHand': dCardsJson,
      'dealerScore': dScore,
      'xSeat': {
        'name': 'X (Gép)',
        'hand': xHand.map((c) => c.toJson()).toList(),
        'score': calcScore(xHand),
        'status': xStatus,
        'statusType': xStatusType,
      },
      'playerSeat': {
        'name': 'Játékos (Te)',
        'hand': playerHand.map((c) => c.toJson()).toList(),
        'score': calcScore(playerHand),
        'status': pStatus,
        'statusType': pStatusType,
      },
      'zSeat': {
        'name': 'Z (Gép)',
        'hand': zHand.map((c) => c.toJson()).toList(),
        'score': calcScore(zHand),
        'status': zStatus,
        'statusType': zStatusType,
      },
      'chips': chips,
      'currentBet': currentBet,
      'numDecks': shoe.numDecks,
      'inRound': inRound,
      'hideDealer': hideDealer,
      'gameOver': gameOver,
      'message': message,
      'msgType': msgType,
    };
  }
}

const String htmlPage = r"""<!DOCTYPE html>
<html lang="hu">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>♠ ♥ Blackjack Kaszinó (21) ♦ ♣ - Dart</title>
<meta name="author" content="Mihaly Nyilas, @dabzse, @mnyilas, @mny">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, sans-serif; }
  body { background: radial-gradient(circle at center, #0d5c35 0%, #062b19 100%); color: #fff; min-height: 100vh; display: flex; flex-direction: column; align-items: center; padding: 18px; }
  .container { width: 100%; max-width: 1020px; display: flex; flex-direction: column; gap: 16px; }
  .header { display: flex; justify-content: space-between; align-items: center; background: rgba(0,0,0,0.35); padding: 12px 22px; border-radius: 12px; border: 1px solid rgba(255,215,0,0.3); }
  .title { font-size: 20px; font-weight: bold; color: #ffd54f; }
  .stats { display: flex; gap: 18px; font-size: 16px; font-weight: bold; }
  .chips { color: #81c784; }
  .bet { color: #f3e5ab; }
  .deck-select { display: flex; gap: 6px; }
  .deck-btn { padding: 6px 12px; font-size: 13px; border-radius: 6px; border: 1px solid #ffd54f; background: rgba(0,0,0,0.4); color: #fff; cursor: pointer; font-weight: bold; }
  .deck-btn.active { background: #d4af37; color: #000; }
  .deck-btn:disabled { opacity: 0.5; cursor: not-allowed; }
  .table-area { background: rgba(7,46,26,0.72); border: 2px solid #2e7d32; border-radius: 18px; padding: 20px; display: flex; flex-direction: column; gap: 18px; box-shadow: 0 10px 30px rgba(0,0,0,0.5); }
  .dealer-zone { display: flex; flex-direction: column; align-items: center; gap: 10px; }
  .seats-row { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; }
  .seat { background: rgba(0,0,0,0.28); border: 1.5px solid #2e7d32; border-radius: 12px; padding: 12px; display: flex; flex-direction: column; gap: 8px; min-height: 175px; }
  .seat.player { border: 2px solid #d4af37; background: rgba(212,175,55,0.08); }
  .hand-title { font-size: 15px; font-weight: bold; color: #e8f5e9; display: flex; justify-content: space-between; }
  .seat.player .hand-title { color: #ffd54f; }
  .score-badge { background: rgba(0,0,0,0.5); padding: 2px 9px; border-radius: 10px; color: #ffd54f; font-size: 13px; }
  .cards { display: flex; gap: 8px; flex-wrap: wrap; min-height: 100px; align-items: center; }
  .card { width: 68px; height: 100px; background: #fff; border-radius: 8px; box-shadow: 2px 4px 10px rgba(0,0,0,0.45); display: flex; flex-direction: column; justify-content: space-between; padding: 6px; font-weight: bold; color: #212121; }
  .card.red { color: #d32f2f; }
  .card.hidden { background: linear-gradient(135deg, #1a253a 0%, #2c3e50 100%); border: 2px solid #fff; color: #546e7a; align-items: center; justify-content: center; font-size: 28px; }
  .card-rank-top { font-size: 13px; }
  .card-sym { font-size: 24px; text-align: center; }
  .card-rank-bot { font-size: 13px; text-align: right; }
  .seat-status { font-size: 13px; font-weight: bold; min-height: 18px; }
  .seat-status.win { color: #66bb6a; }
  .seat-status.lose { color: #ef5350; }
  .seat-status.push { color: #ffca28; }
  .seat-status.active { color: #4fc3f7; }
  .seat-status.info { color: #b9f6ca; }
  .banner { text-align: center; font-size: 17px; font-weight: bold; padding: 12px; border-radius: 10px; background: rgba(0,0,0,0.4); }
  .banner.win { color: #66bb6a; }
  .banner.lose { color: #ef5350; }
  .banner.push { color: #ffca28; }
  .controls { display: flex; justify-content: center; gap: 12px; flex-wrap: wrap; }
  button { padding: 11px 22px; font-size: 14px; font-weight: bold; border: none; border-radius: 8px; cursor: pointer; transition: 0.15s; box-shadow: 0 3px 6px rgba(0,0,0,0.3); }
  button:hover:not(:disabled) { transform: translateY(-2px); filter: brightness(1.1); }
  button:disabled { opacity: 0.4; cursor: not-allowed; }
  .btn-bet { background: #37474f; color: #fff; }
  .btn-deal { background: #d4af37; color: #000; font-size: 15px; padding: 11px 30px; }
  .btn-hit { background: #2e7d32; color: #fff; }
  .btn-stand { background: #c62828; color: #fff; }
  .btn-double { background: #0277bd; color: #fff; }
</style>
</head>
<body>
<div class="container">
  <div class="header">
    <div class="title">♠ ♥ BLACKJACK (21) ♦ ♣</div>
    <div class="deck-select">
      <button id="btn-deck1" class="deck-btn active" onclick="doAction('deck', 'count=1')">1 pakli (52)</button>
      <button id="btn-deck4" class="deck-btn" onclick="doAction('deck', 'count=4')">4 pakli (208)</button>
    </div>
    <div class="stats">
      <div class="chips" id="chipsText">Zseton: $1000</div>
      <div class="bet" id="betText">Tét: $50</div>
    </div>
  </div>

  <div class="table-area">
    <div class="dealer-zone">
      <div class="hand-title"><span>Osztó (Dealer) keze</span><span class="score-badge" id="dealerScore">0</span></div>
      <div class="cards" id="dealerHand"></div>
    </div>
    <div class="seats-row">
      <div class="seat"><div class="hand-title"><span>X (Gép)</span><span class="score-badge" id="xScore">0</span></div><div class="cards" id="xCards"></div><div class="seat-status info" id="xStatus">Várakozik...</div></div>
      <div class="seat player"><div class="hand-title"><span>Játékos (Te)</span><span class="score-badge" id="pScore">0</span></div><div class="cards" id="pCards"></div><div class="seat-status info" id="pStatus">Várakozik...</div></div>
      <div class="seat"><div class="hand-title"><span>Z (Gép)</span><span class="score-badge" id="zScore">0</span></div><div class="cards" id="zCards"></div><div class="seat-status info" id="zStatus">Várakozik...</div></div>
    </div>
  </div>

  <div class="banner" id="banner">Tegyél tétet és kattints az Osztás gombra!</div>

  <div class="controls" id="betControls">
    <button class="btn-bet" onclick="doAction('bet', 'delta=-25')">-25</button>
    <button class="btn-bet" onclick="doAction('bet', 'delta=25')">+25</button>
    <button class="btn-bet" onclick="doAction('bet', 'delta=100')">+100</button>
    <button class="btn-deal" onclick="doAction('deal')">OSZTÁS</button>
    <button class="btn-bet" id="btnRefill" style="display:none; background:#6a1b9a;" onclick="doAction('refill')">ÚJRATÖLTÉS ($1000)</button>
  </div>

  <div class="controls" id="actionControls" style="display:none;">
    <button class="btn-hit" onclick="doAction('hit')">Lapkérés (Hit)</button>
    <button class="btn-stand" onclick="doAction('stand')">Megállás (Stand)</button>
    <button class="btn-double" id="btnDouble" onclick="doAction('double')">Duplázás (Double)</button>
  </div>
</div>

<script>
function renderCard(c) {
  if (c.rank === '?') return '<div class="card hidden">♠</div>';
  const red = c.isRed ? ' red' : '';
  return `<div class="card${red}"><div class="card-rank-top">${c.rank}${c.symbol}</div><div class="card-sym">${c.symbol}</div><div class="card-rank-bot">${c.rank}${c.symbol}</div></div>`;
}
function renderSeat(seat, cardsId, scoreId, statusId) {
  document.getElementById(cardsId).innerHTML = seat.hand.map(renderCard).join('');
  document.getElementById(scoreId).innerText = seat.score;
  const st = document.getElementById(statusId);
  st.innerText = seat.status;
  st.className = 'seat-status ' + seat.statusType;
}
function updateUI(s) {
  document.getElementById('chipsText').textContent = 'Zseton: $' + s.chips;
  document.getElementById('betText').textContent = 'Tét: $' + s.currentBet;
  const d1 = document.getElementById('btn-deck1');
  const d4 = document.getElementById('btn-deck4');
  d1.className = 'deck-btn' + (s.numDecks === 1 ? ' active' : '');
  d4.className = 'deck-btn' + (s.numDecks === 4 ? ' active' : '');
  d1.disabled = s.inRound;
  d4.disabled = s.inRound;
  document.getElementById('dealerScore').textContent = s.hideDealer && s.dealerHand.length ? (s.dealerScore + ' + ?') : s.dealerScore;
  document.getElementById('dealerHand').innerHTML = s.dealerHand.map(renderCard).join('');
  renderSeat(s.xSeat, 'xCards', 'xScore', 'xStatus');
  renderSeat(s.playerSeat, 'pCards', 'pScore', 'pStatus');
  renderSeat(s.zSeat, 'zCards', 'zScore', 'zStatus');
  const b = document.getElementById('banner');
  b.textContent = s.message;
  b.className = 'banner ' + s.msgType;
  document.getElementById('betControls').style.display = s.inRound ? 'none' : 'flex';
  document.getElementById('actionControls').style.display = s.inRound ? 'flex' : 'none';
  document.getElementById('btnRefill').style.display = s.gameOver ? 'inline-block' : 'none';
  document.getElementById('btnDouble').disabled = !(s.inRound && s.playerSeat.hand.length === 2 && s.chips >= s.currentBet);
}
async function doAction(action, extra) {
  const url = '/api/action?action=' + action + (extra ? '&' + extra : '');
  const res = await fetch(url);
  updateUI(await res.json());
}
fetch('/api/state').then(r => r.json()).then(updateUI);
</script>
</body>
</html>""";

void openBrowser(String url) {
  try {
    if (Platform.isLinux) {
      Process.start('/usr/bin/xdg-open', [url]);
    } else if (Platform.isMacOS) {
      Process.start('/usr/bin/open', [url]);
    } else if (Platform.isWindows) {
      Process.start('cmd', ['/c', 'start', url]);
    }
  } catch (_) {}
}

void main() async {
  final game = GameState();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final url = "http://127.0.0.1:${server.port}";

  print("♠ ♥ Blackjack Casino (21) ♦ ♣");
  print("Dart GUI elérhető: $url");
  print("Nyomj Ctrl+C billentyűt a kilépéshez.");

  Future.delayed(const Duration(milliseconds: 300), () => openBrowser(url));

  await for (HttpRequest req in server) {
    final path = req.uri.path;
    if (path == "/") {
      req.response
        ..headers.contentType = ContentType.html
        ..write(htmlPage)
        ..close();
    } else if (path == "/api/state") {
      req.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(game.snapshot()))
        ..close();
    } else if (path == "/api/action") {
      final action = req.uri.queryParameters['action'] ?? '';
      switch (action) {
        case 'deck':
          final c = int.tryParse(req.uri.queryParameters['count'] ?? '1') ?? 1;
          game.actionDeck(c);
          break;
        case 'deal':
          game.actionDeal();
          break;
        case 'hit':
          game.actionHit();
          break;
        case 'stand':
          game.actionStand();
          break;
        case 'double':
          game.actionDouble();
          break;
        case 'bet':
          final delta = int.tryParse(req.uri.queryParameters['delta'] ?? '0') ?? 0;
          game.actionBet(delta);
          break;
        case 'refill':
          game.actionRefill();
          break;
      }
      req.response
        ..headers.contentType = ContentType.json
        ..write(jsonEncode(game.snapshot()))
        ..close();
    } else {
      req.response
        ..statusCode = HttpStatus.notFound
        ..close();
    }
  }
}
