/**
 * Blackjack (21) - Kotlin CLI Implementation
 * Casino Multi-Player Table:
 * - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 */

import java.util.Scanner
import kotlin.math.max
import kotlin.math.min

object Colors {
    const val RESET   = "\u001B[0m"
    const val BOLD    = "\u001B[1m"
    const val DIM     = "\u001B[2m"
    const val RED     = "\u001B[31m"
    const val GREEN   = "\u001B[32m"
    const val YELLOW  = "\u001B[33m"
    const val CYAN    = "\u001B[36m"
    const val WHITE   = "\u001B[37m"
    const val GRAY    = "\u001B[90m"
}

data class Card(val rank: String, val suit: String) {
    val value: Int
        get() = when (rank) {
            "J", "Q", "K" -> 10
            "A" -> 11
            else -> rank.toIntOrNull() ?: 0
        }

    val symbol: String
        get() = when (suit) {
            "Spades" -> "♠"
            "Hearts" -> "♥"
            "Diamonds" -> "♦"
            "Clubs" -> "♣"
            else -> "?"
        }

    val color: String
        get() = if (suit == "Hearts" || suit == "Diamonds") Colors.RED else Colors.WHITE

    override fun toString(): String = "$rank$symbol"
}

class Deck(var numDecks: Int = 1) {
    private val cards = mutableListOf<Card>()

    init { reset() }

    fun reset(decks: Int = numDecks) {
        numDecks = decks
        cards.clear()
        val suits = listOf("Spades", "Hearts", "Diamonds", "Clubs")
        val ranks = listOf("2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A")
        for (d in 0 until numDecks) {
            for (suit in suits) {
                for (rank in ranks) {
                    cards.add(Card(rank, suit))
                }
            }
        }
        cards.shuffle()
    }

    fun draw(): Card {
        val threshold = max(10, numDecks * 12)
        if (cards.size < threshold) reset()
        return cards.removeAt(cards.size - 1)
    }
}

class Hand {
    val cards = mutableListOf<Card>()

    fun addCard(card: Card) = cards.add(card)
    fun clear() = cards.clear()

    fun score(): Int {
        var total = cards.map { it.value }.sum()
        var aces = cards.count { it.rank == "A" }
        while (total > 21 && aces > 0) {
            total -= 10
            aces--
        }
        return total
    }

    val isBlackjack: Boolean
        get() = cards.size == 2 && score() == 21

    val isBusted: Boolean
        get() = score() > 21
}

class BlackjackGame(startingChips: Int = 1000) {
    private var chips = startingChips
    private val deck = Deck(1)
    private val xHand = Hand()
    private val playerHand = Hand()
    private val zHand = Hand()
    private val dealerHand = Hand()
    private var currentBet = 0
    private val scanner = Scanner(System.`in`)

    private fun renderCards(cards: List<Card>, hideSecond: Boolean = false): String {
        if (cards.isEmpty()) return ""
        val lines = Array(5) { "" }
        for (i in cards.indices) {
            if (i == 1 && hideSecond) {
                lines[0] += "${Colors.GRAY}┌─────┐${Colors.RESET} "
                lines[1] += "${Colors.GRAY}│░░░░░│${Colors.RESET} "
                lines[2] += "${Colors.GRAY}│░ ? ░│${Colors.RESET} "
                lines[3] += "${Colors.GRAY}│░░░░░│${Colors.RESET} "
                lines[4] += "${Colors.GRAY}└─────┘${Colors.RESET} "
            } else {
                val c = cards[i]
                val col = c.color
                val rLeft = c.rank.padEnd(2)
                val rRight = c.rank.padStart(2)
                lines[0] += "${Colors.WHITE}┌─────┐${Colors.RESET} "
                lines[1] += "${Colors.WHITE}│$col$rLeft   ${Colors.WHITE}│${Colors.RESET} "
                lines[2] += "${Colors.WHITE}│  $col${c.symbol}${Colors.WHITE}  │${Colors.RESET} "
                lines[3] += "${Colors.WHITE}│   $col$rRight${Colors.WHITE}│${Colors.RESET} "
                lines[4] += "${Colors.WHITE}└─────┘${Colors.RESET} "
            }
        }
        return lines.joinToString("\n") + "\n"
    }

    private fun printBanner() {
        println("${Colors.CYAN}${Colors.BOLD}")
        println("╔═════════════════════════════════════════════════════════════╗")
        println("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║")
        println("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║")
        println("║               Blackjack kifizetés aránya: 3:2               ║")
        println("╚═════════════════════════════════════════════════════════════╝")
        println(Colors.RESET)
    }

    private fun readLinePrompt(prompt: String): String? {
        print(prompt)
        return if (scanner.hasNextLine()) scanner.nextLine().trim() else null
    }

    private fun selectDecks() {
        val raw = readLinePrompt("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ") ?: "1"
        val numDecks = if (raw == "4") 4 else 1
        deck.reset(numDecks)
        println("${Colors.GREEN}Kiválasztva: $numDecks pakli (${numDecks * 52} lap).${Colors.RESET}")
    }

    private fun showTable(hideDealer: Boolean = true) {
        println("\n" + "═".repeat(65))
        if (hideDealer) {
            println("${Colors.BOLD}Osztó (Dealer) keze:${Colors.RESET} [1 rejtett lap]")
            print(renderCards(dealerHand.cards, true))
            if (dealerHand.cards.isNotEmpty()) {
                val v = dealerHand.cards[0]
                println("${Colors.DIM}Látható lap: ${v.rank}${v.symbol} (${v.value} pont)${Colors.RESET}")
            }
        } else {
            println("${Colors.BOLD}Osztó (Dealer) keze:${Colors.RESET} ${Colors.YELLOW}${dealerHand.score()} pont${Colors.RESET}")
            print(renderCards(dealerHand.cards, false))
        }

        println("-".repeat(65))
        println("${Colors.BOLD}X (Gép):${Colors.RESET} ${Colors.YELLOW}${xHand.score()} pont${Colors.RESET}")
        print(renderCards(xHand.cards, false))

        println("-".repeat(65))
        println("${Colors.BOLD}Játékos (Te) keze:${Colors.RESET} ${Colors.YELLOW}${playerHand.score()} pont${Colors.RESET}  |  ${Colors.GREEN}Tét: $$currentBet${Colors.RESET}")
        print(renderCards(playerHand.cards, false))

        println("-".repeat(65))
        println("${Colors.BOLD}Z (Gép):${Colors.RESET} ${Colors.YELLOW}${zHand.score()} pont${Colors.RESET}")
        print(renderCards(zHand.cards, false))
        println("═".repeat(65))
    }

    private fun checkRebuy(): Boolean {
        if (chips < 10) {
            println("\n${Colors.RED}${Colors.BOLD}Elfogyott a zsetonod!${Colors.RESET}")
            val rebuy = (readLinePrompt("Szeretnél újratölteni $1000-t? (i/n) [i]: ") ?: "n").toLowerCase()
            if (rebuy in listOf("", "i", "y", "igen", "yes")) {
                chips = 1000
                println("${Colors.GREEN}Egyenleg feltöltve: $1000!${Colors.RESET}")
                return true
            }
            return false
        }
        return true
    }

    private fun placeBet(): Boolean {
        println("\n${Colors.BOLD}Egyenleged (Chips): ${Colors.GREEN}$$chips${Colors.RESET}")
        while (true) {
            val raw = readLinePrompt("Add meg a téted (10 - $chips, vagy 'q' kilépéshez) [alapértelmezett: 50]: ") ?: return false
            if (raw.equals("q", ignoreCase = true)) return false
            if (raw.isEmpty()) {
                currentBet = min(50, chips)
                chips -= currentBet
                return true
            }
            val bet = raw.toIntOrNull()
            if (bet == null) {
                println("${Colors.RED}Kérlek érvényes egész számot adj meg!${Colors.RESET}")
            } else if (bet < 10) {
                println("${Colors.RED}A minimális tét $10!${Colors.RESET}")
            } else if (bet > chips) {
                println("${Colors.RED}Nincs elegendő zsetonod! Maximális tét: $$chips${Colors.RESET}")
            } else {
                currentBet = bet
                chips -= bet
                return true
            }
        }
    }

    private fun botPlay(name: String, hand: Hand, dealerUpcardVal: Int) {
        println("\n${Colors.YELLOW}--- $name (Gép) köre ---${Colors.RESET}")
        while (hand.score() < 21) {
            val score = hand.score()
            val hit = when {
                score < 12 -> true
                score <= 16 -> dealerUpcardVal >= 7
                else -> false
            }
            if (hit) {
                Thread.sleep(500)
                val card = deck.draw()
                hand.addCard(card)
                println("$name lapot húz: ${card.color}$card${Colors.RESET} (Összesen: ${hand.score()} pont)")
            } else {
                break
            }
        }
        if (hand.isBusted) {
            println("${Colors.RED}$name besokallt (${hand.score()} pont)!${Colors.RESET}")
        } else {
            println("${Colors.DIM}$name megáll (${hand.score()} pontnál).${Colors.RESET}")
        }
    }

    private fun playerTurn(): Boolean {
        var canDouble = chips >= currentBet && playerHand.cards.size == 2
        while (true) {
            val options = mutableListOf("(H) Lapkérés [Hit]", "(S) Megállás [Stand]")
            if (canDouble) options.add("(D) Duplázás [Double Down]")
            val action = (readLinePrompt("\nMit lépsz? [${options.joinToString("/")}]: ") ?: return false).toLowerCase()

            when (action) {
                "h", "hit" -> {
                    canDouble = false
                    val card = deck.draw()
                    playerHand.addCard(card)
                    println("\nHúzott lapod: ${card.color}$card${Colors.RESET}")
                    showTable(true)
                    if (playerHand.isBusted) {
                        println("\n${Colors.RED}${Colors.BOLD}Besokalltál (Bust)! Pontszám: ${playerHand.score()}. Vesztettél: -$$currentBet${Colors.RESET}")
                        return true
                    }
                    if (playerHand.score() == 21) {
                        println("${Colors.GREEN}Elérted a 21-et! Automatikus megállás.${Colors.RESET}")
                        return false
                    }
                }
                "s", "stand" -> return false
                "d", "double" -> {
                    if (canDouble) {
                        chips -= currentBet
                        currentBet *= 2
                        println("\n${Colors.YELLOW}Tét megduplázva! Új téted: $$currentBet${Colors.RESET}")
                        val card = deck.draw()
                        playerHand.addCard(card)
                        println("Húzott lapod: ${card.color}$card${Colors.RESET}")
                        showTable(true)
                        if (playerHand.isBusted) {
                            println("\n${Colors.RED}${Colors.BOLD}Besokalltál a duplázás után! Pontszám: ${playerHand.score()}. Vesztettél: -$$currentBet${Colors.RESET}")
                            return true
                        }
                        return false
                    }
                    println("${Colors.RED}Nem duplázhatsz!${Colors.RESET}")
                }
                else -> println("${Colors.RED}Érvénytelen választás!${Colors.RESET}")
            }
        }
    }

    private fun dealerTurn() {
        println("\n${Colors.CYAN}${Colors.BOLD}Az osztó következik...${Colors.RESET}")
        showTable(false)
        while (dealerHand.score() < 17) {
            Thread.sleep(600)
            val card = deck.draw()
            dealerHand.addCard(card)
            println("Az osztó húz egy lapot: ${card.color}$card${Colors.RESET}")
            showTable(false)
        }
    }

    private fun printSeatResult(name: String, hand: Hand, dScore: Int, dBust: Boolean, dBj: Boolean, isHuman: Boolean) {
        val score = hand.score()
        val bj = hand.isBlackjack
        if (hand.isBusted) {
            println("$name: ${Colors.RED}Besokallt ($score pont) - Vesztett${Colors.RESET}")
            return
        }
        when {
            bj && dBj -> {
                println("$name: ${Colors.YELLOW}Mindkét félnek Blackjackje van! Döntetlen (Push)!${Colors.RESET}")
                if (isHuman) chips += currentBet
            }
            bj -> {
                val profit = (currentBet * 1.5).toInt()
                println("$name: ${Colors.GREEN}${Colors.BOLD}★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!${Colors.RESET}")
                if (isHuman) chips += currentBet + profit
            }
            dBj -> println("$name: ${Colors.RED}Az osztónak Blackjackje van - Vesztett.${Colors.RESET}")
            dBust -> {
                println("$name: ${Colors.GREEN}Nyert! Az osztó besokallt ($score vs $dScore).${Colors.RESET}")
                if (isHuman) chips += currentBet * 2
            }
            score > dScore -> {
                println("$name: ${Colors.GREEN}Nyert! ($score vs $dScore).${Colors.RESET}")
                if (isHuman) chips += currentBet * 2
            }
            dScore > score -> println("$name: ${Colors.RED}Vesztett ($score vs $dScore).${Colors.RESET}")
            else -> {
                println("$name: ${Colors.YELLOW}Döntetlen (Push, $score pont egyenlő).${Colors.RESET}")
                if (isHuman) chips += currentBet
            }
        }
    }

    private fun evaluateRound() {
        val dScore = dealerHand.score()
        val dBust = dealerHand.isBusted
        val dBj = dealerHand.isBlackjack
        println("\n" + "═".repeat(25) + " ASZTAL EREDMÉNYEK " + "═".repeat(25))
        printSeatResult("X (Gép)", xHand, dScore, dBust, dBj, false)
        printSeatResult("Játékos (Te)", playerHand, dScore, dBust, dBj, true)
        printSeatResult("Z (Gép)", zHand, dScore, dBust, dBj, false)
    }

    fun playRound(): Boolean {
        if (!checkRebuy() || !placeBet()) return false
        xHand.clear()
        playerHand.clear()
        zHand.clear()
        dealerHand.clear()

        repeat(2) {
            xHand.addCard(deck.draw())
            playerHand.addCard(deck.draw())
            zHand.addCard(deck.draw())
            dealerHand.addCard(deck.draw())
        }

        showTable(true)
        val dealerUpcardVal = dealerHand.cards[0].value

        botPlay("X", xHand, dealerUpcardVal)
        val playerBusted = playerTurn()
        botPlay("Z", zHand, dealerUpcardVal)

        if (!xHand.isBusted || !playerBusted || !zHand.isBusted) {
            dealerTurn()
        } else {
            showTable(false)
        }

        evaluateRound()
        return true
    }

    fun start() {
        printBanner()
        selectDecks()
        while (true) {
            if (!playRound()) break
            println("\n${Colors.BOLD}Jelenlegi egyenleged: ${Colors.GREEN}$$chips${Colors.RESET}")
            val ans = (readLinePrompt("\nSzeretnél még egy kört játszani? (i/n) [i]: ") ?: break).toLowerCase()
            if (ans in listOf("n", "nem", "no", "q")) break
        }
        println("\n${Colors.CYAN}Köszönjük a játékot! Végső egyenleged: $$chips. Viszlát!\n${Colors.RESET}")
    }
}

fun main() {
    BlackjackGame(1000).start()
}
