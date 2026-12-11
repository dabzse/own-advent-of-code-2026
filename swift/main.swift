import Foundation

/**
 * Blackjack (21) - Swift CLI Implementation
 *   - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
 *   - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
 *   - Blackjack pays 3:2, Dealer stands on 17+
 *   - Hit, Stand, Double Down
 */

struct Colors {
    static let reset  = "\u{001B}[0m"
    static let bold   = "\u{001B}[1m"
    static let red    = "\u{001B}[31m"
    static let green  = "\u{001B}[32m"
    static let yellow = "\u{001B}[33m"
    static let cyan   = "\u{001B}[36m"
    static let white  = "\u{001B}[37m"
    static let gray   = "\u{001B}[90m"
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

    var color: String {
        switch self {
        case .hearts, .diamonds: return Colors.red
        default: return Colors.white
        }
    }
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

struct Card: CustomStringConvertible {
    let rank: Rank
    let suit: Suit
    var description: String { "\(rank.rawValue)\(suit.symbol)" }
}

class Deck {
    private var cards: [Card] = []
    let numDecks: Int

    init(numDecks: Int = 1) {
        self.numDecks = numDecks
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

class Hand {
    var cards: [Card] = []
    func add(_ card: Card) { cards.append(card) }

    var score: Int {
        var total = cards.reduce(0) { $0 + $1.rank.value }
        var aces = cards.filter { $0.rank == .a }.count
        while total > 21 && aces > 0 {
            total -= 10
            aces -= 1
        }
        return total
    }

    var isBlackjack: Bool { cards.count == 2 && score == 21 }
    var isBusted: Bool { score > 21 }
}

func renderCards(_ cards: [Card], hideSecond: Bool = false) {
    guard !cards.isEmpty else { return }
    var l0: [String] = [], l1: [String] = [], l2: [String] = [], l3: [String] = [], l4: [String] = []
    for (i, c) in cards.enumerated() {
        if i == 1 && hideSecond {
            l0.append("\(Colors.gray)┌─────┐\(Colors.reset)")
            l1.append("\(Colors.gray)│░░░░░│\(Colors.reset)")
            l2.append("\(Colors.gray)│░ ? ░│\(Colors.reset)")
            l3.append("\(Colors.gray)│░░░░░│\(Colors.reset)")
            l4.append("\(Colors.gray)└─────┘\(Colors.reset)")
        } else {
            let r = c.rank.rawValue
            let rl = r.count == 2 ? r : "\(r) "
            let rr = r.count == 2 ? r : " \(r)"
            let col = c.suit.color
            l0.append("\(Colors.white)┌─────┐\(Colors.reset)")
            l1.append("\(Colors.white)│\(col)\(rl)   \(Colors.white)│\(Colors.reset)")
            l2.append("\(Colors.white)│  \(col)\(c.suit.symbol)\(Colors.white)  │\(Colors.reset)")
            l3.append("\(Colors.white)│   \(col)\(rr)\(Colors.white)│\(Colors.reset)")
            l4.append("\(Colors.white)└─────┘\(Colors.reset)")
        }
    }
    print(l0.joined(separator: " "))
    print(l1.joined(separator: " "))
    print(l2.joined(separator: " "))
    print(l3.joined(separator: " "))
    print(l4.joined(separator: " "))
}

func readTrimmed(_ prompt: String) -> String? {
    print(prompt, terminator: "")
    fflush(stdout)
    return readLine()?.trimmingCharacters(in: .whitespacesAndNewlines)
}

func printBanner() {
    print("\(Colors.cyan)\(Colors.bold)")
    print("╔═════════════════════════════════════════════════════════════╗")
    print("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║")
    print("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║")
    print("║               Blackjack kifizetés aránya: 3:2               ║")
    print("╚═════════════════════════════════════════════════════════════╝\(Colors.reset)\n")
}

func showTable(xHand: Hand, pHand: Hand, zHand: Hand, dHand: Hand, hideDealer: Bool, chips: Int, bet: Int, numDecks: Int) {
    print("\n\(Colors.cyan)\(Colors.bold)═════════════════════════════════════════════════════════════════\(Colors.reset)")
    print(" Egyenleg: \(Colors.green)$\(chips)\(Colors.reset)  |  Tét: \(Colors.yellow)$\(bet)\(Colors.reset)  |  Pakli: \(numDecks) (\(numDecks * 52) lap)")
    print("-----------------------------------------------------------------")
    if hideDealer, let up = dHand.cards.first {
        print("\(Colors.bold)Osztó (Dealer) keze:\(Colors.reset) [1 rejtett lap] (Látható: \(up) = \(up.rank.value) pont)")
    } else {
        print("\(Colors.bold)Osztó (Dealer) keze:\(Colors.reset) \(Colors.yellow)\(dHand.score) pont\(Colors.reset)")
    }
    renderCards(dHand.cards, hideSecond: hideDealer)

    print("-----------------------------------------------------------------")
    print("\(Colors.cyan)X (Gép): \(xHand.score) pont\(Colors.reset)")
    renderCards(xHand.cards)

    print("-----------------------------------------------------------------")
    print("\(Colors.bold)\(Colors.yellow)Játékos (Te) keze: \(pHand.score) pont  |  Tét: $\(bet)\(Colors.reset)")
    renderCards(pHand.cards)

    print("-----------------------------------------------------------------")
    print("\(Colors.cyan)Z (Gép): \(zHand.score) pont\(Colors.reset)")
    renderCards(zHand.cards)
    print("\(Colors.cyan)\(Colors.bold)═════════════════════════════════════════════════════════════════\(Colors.reset)\n")
}

func botShouldHit(score: Int, dealerUpVal: Int) -> Bool {
    return score < 12 || (score >= 12 && score <= 16 && dealerUpVal >= 7)
}

func playBotTurn(name: String, hand: Hand, dealerUpVal: Int, deck: Deck) {
    print("\n\(Colors.bold)--- \(name) (Gép) köre ---\(Colors.reset)")
    if hand.isBlackjack {
        print("\(Colors.yellow)\(name) Blackjackkel kezd! (21 pont)\(Colors.reset)")
        return
    }
    while true {
        let sc = hand.score
        if sc > 21 {
            print("\(Colors.red)\(name) besokallt (\(sc) pont)!\(Colors.reset)")
            break
        } else if botShouldHit(score: sc, dealerUpVal: dealerUpVal) {
            let c = deck.draw()
            hand.add(c)
            print("\(Colors.cyan)\(name) lapot húz: \(c) (Összesen: \(hand.score) pont)\(Colors.reset)")
        } else {
            print("\(Colors.green)\(name) megáll (\(sc) pontnál).\(Colors.reset)")
            break
        }
    }
}

func settleBot(name: String, hand: Hand, dScore: Int, dBj: Bool) {
    let sc = hand.score
    let bj = hand.isBlackjack
    if sc > 21 {
        print("\(Colors.red)\(name) (Gép): Besokallt (\(sc) pont) - Vesztett\(Colors.reset)")
    } else if bj && dBj {
        print("\(Colors.yellow)\(name) (Gép): Döntetlen (Push - mindkettő Blackjack)\(Colors.reset)")
    } else if bj {
        print("\(Colors.green)\(name) (Gép): ★ BLACKJACK! ★ Nyert (3:2)\(Colors.reset)")
    } else if dBj {
        print("\(Colors.red)\(name) (Gép): Vesztett az osztó Blackjackje ellen\(Colors.reset)")
    } else if dScore > 21 || sc > dScore {
        print("\(Colors.green)\(name) (Gép): Nyert (\(sc) vs \(dScore))\(Colors.reset)")
    } else if dScore > sc {
        print("\(Colors.red)\(name) (Gép): Vesztett (\(sc) vs \(dScore))\(Colors.reset)")
    } else {
        print("\(Colors.yellow)\(name) (Gép): Döntetlen (\(sc) pont)\(Colors.reset)")
    }
}

func getBet(chips: Int) -> Int? {
    while true {
        guard let raw = readTrimmed("Egyenleged: \(Colors.green)$\(chips)\(Colors.reset). Add meg a téted (10 - \(chips), vagy 'q' kilépéshez) [50]: ") else {
            return nil
        }
        let low = raw.lowercased()
        if low == "q" || low == "quit" { return nil }
        if low.isEmpty { return min(50, chips) }
        if let val = Int(raw), val >= 10 && val <= chips { return val }
        print("\(Colors.red)Érvénytelen tét! Add meg a 10 és \(chips) közötti összeget.\(Colors.reset)")
    }
}

func main() {
    printBanner()
    let dAns = readTrimmed("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ")
    let numDecks = (dAns == "4") ? 4 : 1
    print("\(Colors.green)Kiválasztva: \(numDecks) pakli (\(numDecks * 52) lap).\(Colors.reset)\n")

    let deck = Deck(numDecks: numDecks)
    var chips = 1000

    while true {
        if chips < 10 {
            print("\(Colors.red)\(Colors.bold)Elfogytak a zsetonjaid!\(Colors.reset)")
            if let ans = readTrimmed("Szeretnél újratölteni $1000 zsetont? (i/n): "),
               ["i", "y", "igen", "yes"].contains(ans.lowercased()) {
                chips = 1000
            } else {
                break
            }
        }

        guard let initialBet = getBet(chips: chips) else { break }
        var bet = initialBet
        chips -= bet

        let xHand = Hand(); xHand.add(deck.draw()); xHand.add(deck.draw())
        let pHand = Hand(); pHand.add(deck.draw()); pHand.add(deck.draw())
        let zHand = Hand(); zHand.add(deck.draw()); zHand.add(deck.draw())
        let dHand = Hand(); dHand.add(deck.draw()); dHand.add(deck.draw())
        let dUp = dHand.cards[0].rank.value

        playBotTurn(name: "X", hand: xHand, dealerUpVal: dUp, deck: deck)

        var quitMid = false
        if pHand.isBlackjack {
            print("\n\(Colors.green)\(Colors.bold)★ Játékos (Te) Blackjack (21)! ★\(Colors.reset)")
        } else {
            while true {
                showTable(xHand: xHand, pHand: pHand, zHand: zHand, dHand: dHand, hideDealer: true, chips: chips, bet: bet, numDecks: numDecks)
                let canDouble = pHand.cards.count == 2 && chips >= bet
                let prompt = canDouble
                    ? "Mit lépsz? [(H) Lapkérés / (S) Megállás / (D) Duplázás / (Q) Kilépés]: "
                    : "Mit lépsz? [(H) Lapkérés / (S) Megállás / (Q) Kilépés]: "
                guard let raw = readTrimmed(prompt) else {
                    quitMid = true
                    break
                }
                let act = raw.lowercased()
                if act == "q" || act == "quit" {
                    quitMid = true
                    break
                } else if act == "h" || act == "hit" || act == "l" {
                    let c = deck.draw()
                    pHand.add(c)
                    print("\(Colors.green)Húztál: \(c) (\(pHand.score) pont)\(Colors.reset)")
                    if pHand.score >= 21 { break }
                } else if act == "s" || act == "stand" || act == "m" {
                    print("\(Colors.cyan)Megálltál (\(pHand.score) pont).\(Colors.reset)")
                    break
                } else if canDouble && (act == "d" || act == "double") {
                    chips -= bet
                    bet *= 2
                    let c = deck.draw()
                    pHand.add(c)
                    print("\(Colors.yellow)Duplázás! Húzott lap: \(c) (\(pHand.score) pont)\(Colors.reset)")
                    break
                } else {
                    print("\(Colors.red)Érvénytelen választás!\(Colors.reset)")
                }
            }
        }

        if quitMid { break }

        playBotTurn(name: "Z", hand: zHand, dealerUpVal: dUp, deck: deck)

        if !xHand.isBusted || !pHand.isBusted || !zHand.isBusted {
            print("\nAz osztó következik...")
            while dHand.score < 17 {
                dHand.add(deck.draw())
            }
        }

        let dScore = dHand.score
        let dBj = dHand.isBlackjack
        let pScore = pHand.score
        let pBj = pHand.isBlackjack

        showTable(xHand: xHand, pHand: pHand, zHand: zHand, dHand: dHand, hideDealer: false, chips: chips, bet: bet, numDecks: numDecks)
        print("\(Colors.cyan)\(Colors.bold)═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════\(Colors.reset)")
        settleBot(name: "X", hand: xHand, dScore: dScore, dBj: dBj)

        if pHand.isBusted {
            print("\(Colors.bold)\(Colors.red)Játékos (Te): Besokalltál (\(pScore) pont)! Elvesztetted a tétet (-$\(bet)).\(Colors.reset)")
        } else if pBj && dBj {
            print("\(Colors.bold)\(Colors.yellow)Játékos (Te): Döntetlen (Push)! Mindkét félnek Blackjackje van.\(Colors.reset)")
            chips += bet
        } else if pBj {
            let profit = Int(floor(Double(bet) * 1.5))
            print("\(Colors.bold)\(Colors.green)Játékos (Te): ★ BLACKJACK! Nyertél 3:2 arányban! (+$\(profit))\(Colors.reset)")
            chips += bet + profit
        } else if dBj {
            print("\(Colors.bold)\(Colors.red)Játékos (Te): Az osztónak Blackjackje van! Vesztettél (-$\(bet)).\(Colors.reset)")
        } else if dHand.isBusted {
            print("\(Colors.bold)\(Colors.green)Játékos (Te): Az osztó besokallt (\(dScore) pont)! Nyertél! (+$\(bet))\(Colors.reset)")
            chips += bet * 2
        } else if pScore > dScore {
            print("\(Colors.bold)\(Colors.green)Játékos (Te): Nyertél! (\(pScore) vs \(dScore)) (+$\(bet))\(Colors.reset)")
            chips += bet * 2
        } else if dScore > pScore {
            print("\(Colors.bold)\(Colors.red)Játékos (Te): Az osztó nyert (\(dScore) vs \(pScore)). (-$\(bet))\(Colors.reset)")
        } else {
            print("\(Colors.bold)\(Colors.yellow)Játékos (Te): Döntetlen (Push, \(pScore) pont)! A tét visszajár.\(Colors.reset)")
            chips += bet
        }

        settleBot(name: "Z", hand: zHand, dScore: dScore, dBj: dBj)
        print("\nJelenlegi egyenleged: \(Colors.green)$\(chips)\(Colors.reset)")

        guard let cont = readTrimmed("\nSzeretnél még egy kört játszani? (i/n) [i]: "),
              !["n", "nem", "no", "q", "quit"].contains(cont.lowercased()) else {
            break
        }
    }

    print("\n\(Colors.cyan)Köszönjük a játékot! Végső egyenleged: $\(chips). Viszlát!\n\(Colors.reset)")
}

main()
