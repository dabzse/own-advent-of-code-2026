#if canImport(Glibc)
import Glibc
#elseif canImport(Darwin)
import Darwin
#endif
import Foundation
import Dispatch

/**
 * ==============================================================================
 * Blackjack (21) - Swift Web GUI Implementation
 *   - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
 *   - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
 *   - Blackjack pays 3:2, Dealer stands on 17+
 *   - In-process HTTP server via POSIX sockets
 * ==============================================================================
 */

let mimeHtml = "text/html; charset=utf-8"
let mimeJson = "application/json; charset=utf-8"

func responseHeader(status: String, contentType: String, length: Int) -> String {
    "HTTP/1.1 \(status)\r\nContent-Type: \(contentType)\r\nContent-Length: \(length)\r\nConnection: close\r\n\r\n"
}

enum Suit: String, CaseIterable {
    case spades = "Spades"
    case hearts = "Hearts"
    case diamonds = "Diamonds"
    case clubs = "Clubs"

    var symbol: String {
        switch self {
        case .spades: return "♠"
        case .hearts: return "♥"
        case .diamonds: return "♦"
        case .clubs: return "♣"
        }
    }

    var isRed: Bool { self == .hearts || self == .diamonds }
}

enum Rank: String, CaseIterable {
    case r2 = "2", r3 = "3", r4 = "4", r5 = "5", r6 = "6", r7 = "7", r8 = "8", r9 = "9", r10 = "10"
    case j = "J", q = "Q", k = "K", a = "A"

    var value: Int {
        switch self {
        case .j, .q, .k: return 10
        case .a: return 11
        default: return Int(rawValue) ?? 0
        }
    }
}

struct Card {
    let rank: Rank
    let suit: Suit

    func toJSON() -> String {
        "{\"rank\":\"\(rank.rawValue)\",\"suit\":\"\(suit.rawValue)\",\"symbol\":\"\(suit.symbol)\",\"isRed\":\(suit.isRed)}"
    }
}

func calcScore(_ hand: [Card]) -> Int {
    var total = hand.reduce(0) { $0 + $1.rank.value }
    var aces = hand.filter { $0.rank == .a }.count
    while total > 21 && aces > 0 {
        total -= 10
        aces -= 1
    }
    return total
}

func isBlackjack(_ hand: [Card]) -> Bool {
    hand.count == 2 && calcScore(hand) == 21
}

class Deck {
    private var cards: [Card] = []
    var numDecks: Int

    init(numDecks: Int = 1) {
        self.numDecks = numDecks
        reset()
    }

    func setDecks(_ n: Int) {
        numDecks = (n == 4) ? 4 : 1
        reset()
    }

    func reset() {
        cards.removeAll()
        for _ in 0..<numDecks {
            for suit in Suit.allCases {
                for rank in Rank.allCases {
                    cards.append(Card(rank: rank, suit: suit))
                }
            }
        }
        cards.shuffle()
    }

    func draw() -> Card {
        if cards.count < 15 { reset() }
        return cards.removeLast()
    }
}

class GameState {
    let deck = Deck(numDecks: 1)
    var xHand: [Card] = []
    var playerHand: [Card] = []
    var zHand: [Card] = []
    var dealerHand: [Card] = []

    var xStatus = "Várakozik..."
    var xStatusType = "info"
    var pStatus = "Várakozik..."
    var pStatusType = "info"
    var zStatus = "Várakozik..."
    var zStatusType = "info"

    var chips = 1000
    var currentBet = 50
    var inRound = false
    var hideDealer = true
    var gameOver = false
    var message = "Tegyél tétet és kattints az Osztás gombra!"
    var msgType = "info"

    func actionDeck(_ count: Int) {
        guard !inRound else { return }
        deck.setDecks(count)
        message = "Pakli beállítva: \(deck.numDecks) pakli (\(deck.numDecks * 52) lap)."
        msgType = "info"
    }

    private func botShouldHit(sc: Int, dUp: Int) -> Bool {
        sc < 12 || (sc >= 12 && sc <= 16 && dUp >= 7)
    }

    private func playBot(_ hand: inout [Card], dUp: Int) -> (String, String) {
        if isBlackjack(hand) { return ("★ Blackjack!", "win") }
        while true {
            let sc = calcScore(hand)
            if sc > 21 { return ("Besokallt (\(sc))", "lose") }
            if botShouldHit(sc: sc, dUp: dUp) {
                hand.append(deck.draw())
            } else {
                return ("Megállt (\(sc))", "info")
            }
        }
    }

    private func settleBot(_ hand: [Card], dScore: Int, dBj: Bool) -> (String, String) {
        let sc = calcScore(hand)
        let bj = isBlackjack(hand)
        if sc > 21 { return ("Besokallt (\(sc)) - Vesztett", "lose") }
        if bj && dBj { return ("Döntetlen (Push)", "push") }
        if bj { return ("★ BLACKJACK! Nyert (3:2)", "win") }
        if dBj { return ("Vesztett (Osztó BJ)", "lose") }
        if dScore > 21 || sc > dScore { return ("Nyert (\(sc) vs \(dScore))", "win") }
        if dScore > sc { return ("Vesztett (\(sc) vs \(dScore))", "lose") }
        return ("Döntetlen (\(sc))", "push")
    }

    func actionDeal() {
        if chips < 10 {
            message = "Nincs elég zsetonod! Kattints az Újratöltés gombra."
            msgType = "lose"
            gameOver = true
            return
        }
        if currentBet > chips { currentBet = chips }
        chips -= currentBet
        inRound = true
        hideDealer = true
        gameOver = false

        xHand = [deck.draw(), deck.draw()]
        playerHand = [deck.draw(), deck.draw()]
        zHand = [deck.draw(), deck.draw()]
        dealerHand = [deck.draw(), deck.draw()]

        let dUp = dealerHand[0].rank.value
        let xRes = playBot(&xHand, dUp: dUp)
        xStatus = xRes.0
        xStatusType = xRes.1
        pStatus = "Te következel!"
        pStatusType = "active"
        zStatus = "Várakozik..."
        zStatusType = "info"
        message = "X (Gép) lépett. Te következel: Hit, Stand vagy Double!"
        msgType = "info"

        if calcScore(playerHand) == 21 {
            endRound()
        }
    }

    func actionHit() {
        guard inRound else { return }
        playerHand.append(deck.draw())
        if calcScore(playerHand) >= 21 { endRound() }
    }

    func actionStand() {
        guard inRound else { return }
        endRound()
    }

    func actionDouble() {
        guard inRound && playerHand.count == 2 && chips >= currentBet else { return }
        chips -= currentBet
        currentBet *= 2
        playerHand.append(deck.draw())
        endRound()
    }

    func actionBet(delta: Int) {
        guard !inRound else { return }
        var nxt = currentBet + delta
        if nxt < 10 { nxt = 10 }
        if nxt > chips { nxt = max(10, chips) }
        currentBet = nxt
    }

    func actionRefill() {
        chips = 1000
        gameOver = false
        message = "Újratöltve: $1000! Jó játékot!"
        msgType = "info"
    }

    func endRound() {
        inRound = false
        hideDealer = false

        let dUp = dealerHand[0].rank.value
        _ = playBot(&zHand, dUp: dUp)

        let xScore = calcScore(xHand)
        let pScore = calcScore(playerHand)
        let zScore = calcScore(zHand)

        if xScore <= 21 || pScore <= 21 || zScore <= 21 {
            while calcScore(dealerHand) < 17 {
                dealerHand.append(deck.draw())
            }
        }

        let dScore = calcScore(dealerHand)
        let pBj = isBlackjack(playerHand)
        let dBj = isBlackjack(dealerHand)

        let xRes = settleBot(xHand, dScore: dScore, dBj: dBj)
        xStatus = xRes.0
        xStatusType = xRes.1
        let zRes = settleBot(zHand, dScore: dScore, dBj: dBj)
        zStatus = zRes.0
        zStatusType = zRes.1

        if pScore > 21 {
            pStatus = "Besokalltál (\(pScore))! -$\(currentBet)"
            pStatusType = "lose"
            message = "Besokalltál (\(pScore))! Vesztettél: -$\(currentBet)."
            msgType = "lose"
        } else if pBj && dBj {
            pStatus = "Döntetlen (Push)"
            pStatusType = "push"
            message = "Mindkét félnek Blackjackje van! Döntetlen (Push)!"
            msgType = "push"
            chips += currentBet
        } else if pBj {
            let profit = Int(floor(Double(currentBet) * 1.5))
            pStatus = "★ BLACKJACK! +$\(profit)"
            pStatusType = "win"
            message = "★ BLACKJACK! ★ Nyertél: +$\(profit)!"
            msgType = "win"
            chips += currentBet + profit
        } else if dBj {
            pStatus = "Vesztettél (Osztó BJ) -$\(currentBet)"
            pStatusType = "lose"
            message = "Az osztónak Blackjackje van! Vesztettél: -$\(currentBet)."
            msgType = "lose"
        } else if dScore > 21 {
            pStatus = "Nyertél! +$\(currentBet)"
            pStatusType = "win"
            message = "Az osztó besokallt (\(dScore))! Nyertél: +$\(currentBet)!"
            msgType = "win"
            chips += currentBet * 2
        } else if pScore > dScore {
            pStatus = "Nyertél (\(pScore) vs \(dScore)) +$\(currentBet)"
            pStatusType = "win"
            message = "Nyertél (\(pScore) vs \(dScore))! Nyeremény: +$\(currentBet)!"
            msgType = "win"
            chips += currentBet * 2
        } else if dScore > pScore {
            pStatus = "Vesztettél (\(dScore) vs \(pScore))"
            pStatusType = "lose"
            message = "Az osztó nyert (\(dScore) vs \(pScore))! Vesztettél: -$\(currentBet)."
            msgType = "lose"
        } else {
            pStatus = "Döntetlen (\(pScore))"
            pStatusType = "push"
            message = "Döntetlen (Push, \(pScore) pont)! Tét visszajár."
            msgType = "push"
            chips += currentBet
        }
    }

    private func seatJSON(name: String, hand: [Card], status: String, statusType: String) -> String {
        let cards = hand.map { $0.toJSON() }.joined(separator: ",")
        return "{\"name\":\"\(name)\",\"hand\":[\(cards)],\"score\":\(calcScore(hand)),\"status\":\"\(status)\",\"statusType\":\"\(statusType)\"}"
    }

    func toJSON() -> String {
        var dCards = ""
        var dScore = 0
        if hideDealer && dealerHand.count >= 2 {
            let hidden = "{\"rank\":\"?\",\"suit\":\"hidden\",\"symbol\":\"?\",\"isRed\":false}"
            dCards = "\(dealerHand[0].toJSON()),\(hidden)"
            dScore = dealerHand[0].rank.value
        } else {
            dCards = dealerHand.map { $0.toJSON() }.joined(separator: ",")
            dScore = calcScore(dealerHand)
        }

        return "{\"dealerHand\":[\(dCards)],\"dealerScore\":\(dScore)," +
               "\"xSeat\":\(seatJSON(name: "X (Gép)", hand: xHand, status: xStatus, statusType: xStatusType))," +
               "\"playerSeat\":\(seatJSON(name: "Játékos (Te)", hand: playerHand, status: pStatus, statusType: pStatusType))," +
               "\"zSeat\":\(seatJSON(name: "Z (Gép)", hand: zHand, status: zStatus, statusType: zStatusType))," +
               "\"chips\":\(chips),\"currentBet\":\(currentBet),\"numDecks\":\(deck.numDecks)," +
               "\"inRound\":\(inRound),\"hideDealer\":\(hideDealer),\"gameOver\":\(gameOver)," +
               "\"message\":\"\(message)\",\"msgType\":\"\(msgType)\"}"
    }
}

let htmlPage = """
<!DOCTYPE html>
<html lang="hu">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>♠ ♥ Blackjack Kaszinó (21) ♦ ♣ - Swift</title>
<meta name="author" content="Mihaly Nyilas, @dabzse, @mny, @mnyilas">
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
</html>
"""

func openBrowser(url: String) {
    let task = Process()
    #if os(macOS)
    task.executableURL = URL(fileURLWithPath: "/usr/bin/open")
    task.arguments = [url]
    #elseif os(Linux)
    task.executableURL = URL(fileURLWithPath: "/usr/bin/xdg-open")
    task.arguments = [url]
    #endif
    try? task.run()
}

func main() {
    let game = GameState()

    #if os(Linux)
    let serverFd = socket(AF_INET, Int32(SOCK_STREAM.rawValue), 0)
    #else
    let serverFd = socket(AF_INET, SOCK_STREAM, 0)
    #endif
    guard serverFd >= 0 else {
        print("Socket létrehozási hiba.")
        return
    }

    var yes: Int32 = 1
    setsockopt(serverFd, SOL_SOCKET, SO_REUSEADDR, &yes, socklen_t(MemoryLayout<Int32>.size))

    var addr = sockaddr_in()
    addr.sin_family = sa_family_t(AF_INET)
    addr.sin_addr.s_addr = inet_addr("127.0.0.1")
    addr.sin_port = 0

    let bindRes = withUnsafePointer(to: &addr) { ptr in
        ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
            bind(serverFd, saPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
        }
    }
    guard bindRes == 0 else {
        print("Bind hiba.")
        close(serverFd)
        return
    }
    guard listen(serverFd, 10) == 0 else {
        print("Listen hiba.")
        close(serverFd)
        return
    }

    var actualAddr = sockaddr_in()
    var actualLen = socklen_t(MemoryLayout<sockaddr_in>.size)
    _ = withUnsafeMutablePointer(to: &actualAddr) { ptr in
        ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
            getsockname(serverFd, saPtr, &actualLen)
        }
    }
    let port = UInt16(bigEndian: actualAddr.sin_port)
    let url = "http://127.0.0.1:\(port)"

    print("♠ ♥ Blackjack Casino (21) ♦ ♣")
    print("Swift Web GUI elérhető: \(url)")
    print("Nyomj Ctrl+C billentyűt a kilépéshez.")

    DispatchQueue.global().asyncAfter(deadline: .now() + 0.3) {
        openBrowser(url: url)
    }

    while true {
        var clientAddr = sockaddr_in()
        var clientLen = socklen_t(MemoryLayout<sockaddr_in>.size)
        let clientFd = withUnsafeMutablePointer(to: &clientAddr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                accept(serverFd, saPtr, &clientLen)
            }
        }
        guard clientFd >= 0 else { continue }

        var buffer = [UInt8](repeating: 0, count: 4096)
        let bytesRead = read(clientFd, &buffer, buffer.count)
        if bytesRead > 0 {
            let reqStr = String(decoding: buffer[0..<bytesRead], as: UTF8.self)
            let firstLine = reqStr.components(separatedBy: "\r\n").first ?? ""
            let parts = firstLine.components(separatedBy: " ")
            if parts.count >= 2 {
                let target = parts[1]
                let targetParts = target.components(separatedBy: "?")
                let path = targetParts[0]
                let query = targetParts.count > 1 ? targetParts[1] : ""

                if path == "/" {
                    let htmlData = Array(htmlPage.utf8)
                    let header = responseHeader(status: "200 OK", contentType: mimeHtml, length: htmlData.count)
                    let full = Array(header.utf8) + htmlData
                    _ = write(clientFd, full, full.count)
                } else if path == "/api/state" {
                    let jsonData = Array(game.toJSON().utf8)
                    let header = responseHeader(status: "200 OK", contentType: mimeJson, length: jsonData.count)
                    let full = Array(header.utf8) + jsonData
                    _ = write(clientFd, full, full.count)
                } else if path == "/api/action" {
                    var act = ""
                    var delta = 0
                    var count = 1
                    for param in query.components(separatedBy: "&") {
                        let kv = param.components(separatedBy: "=")
                        if kv.count == 2 {
                            if kv[0] == "action" { act = kv[1] }
                            else if kv[0] == "delta" { delta = Int(kv[1]) ?? 0 }
                            else if kv[0] == "count" { count = Int(kv[1]) ?? 1 }
                        }
                    }

                    switch act {
                    case "deck": game.actionDeck(count)
                    case "deal": game.actionDeal()
                    case "hit": game.actionHit()
                    case "stand": game.actionStand()
                    case "double": game.actionDouble()
                    case "bet": game.actionBet(delta: delta)
                    case "refill": game.actionRefill()
                    default: break
                    }

                    let jsonData = Array(game.toJSON().utf8)
                    let header = responseHeader(status: "200 OK", contentType: mimeJson, length: jsonData.count)
                    let full = Array(header.utf8) + jsonData
                    _ = write(clientFd, full, full.count)
                } else {
                    let notFound = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
                    let data = Array(notFound.utf8)
                    _ = write(clientFd, data, data.count)
                }
            }
        }
        close(clientFd)
    }
}

main()
