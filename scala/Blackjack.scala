/**
 * Blackjack (21) - Scala CLI Implementation
 * Casino Multi-Player Table:
 * - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 */

import scala.io.StdIn
import scala.util.Random

object Colors {
  val Reset   = "\u001b[0m"
  val Bold    = "\u001b[1m"
  val Dim     = "\u001b[2m"
  val Red     = "\u001b[31m"
  val Green   = "\u001b[32m"
  val Yellow  = "\u001b[33m"
  val Cyan    = "\u001b[36m"
  val White   = "\u001b[37m"
  val Gray    = "\u001b[90m"
}

case class Card(rank: String, suit: String) {
  def value: Int = rank match {
    case "J" | "Q" | "K" => 10
    case "A"             => 11
    case _               => rank.toInt
  }

  def symbol: String = suit match {
    case "Spades"   => "♠"
    case "Hearts"   => "♥"
    case "Diamonds" => "♦"
    case "Clubs"    => "♣"
    case _          => "?"
  }

  def color: String =
    if (suit == "Hearts" || suit == "Diamonds") Colors.Red else Colors.White

  override def toString: String = s"$rank$symbol"
}

class Deck(var numDecks: Int = 1) {
  private val suits = List("Spades", "Hearts", "Diamonds", "Clubs")
  private val ranks = List("2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A")
  private var cards: List[Card] = Nil

  reset(numDecks)

  def reset(decks: Int = numDecks): Unit = {
    numDecks = decks
    val single = for {
      s <- suits
      r <- ranks
    } yield Card(r, s)

    cards = Random.shuffle((1 to numDecks).flatMap(_ => single).toList)
  }

  def draw(): Card = {
    val threshold = math.max(10, numDecks * 12)
    if (cards.size < threshold) {
      reset(numDecks)
    }
    val card = cards.head
    cards = cards.tail
    card
  }
}

class Hand {
  private var _cards: List[Card] = Nil

  def cards: List[Card] = _cards
  def addCard(card: Card): Unit = { _cards = _cards :+ card }
  def clear(): Unit = { _cards = Nil }

  def score: Int = {
    var total = _cards.map(_.value).sum
    var aces = _cards.count(_.rank == "A")
    while (total > 21 && aces > 0) {
      total -= 10
      aces -= 1
    }
    total
  }

  def isBlackjack: Boolean = _cards.size == 2 && score == 21
  def isBusted: Boolean = score > 21
}

object Blackjack {

  def renderCards(cards: List[Card], hideSecond: Boolean = false): String = {
    if (cards.isEmpty) return ""

    val lines = Array.fill(5)("")
    cards.zipWithIndex.foreach { case (card, i) =>
      if (i == 1 && hideSecond) {
        lines(0) += s"${Colors.Gray}┌─────┐${Colors.Reset} "
        lines(1) += s"${Colors.Gray}│░░░░░│${Colors.Reset} "
        lines(2) += s"${Colors.Gray}│░ ? ░│${Colors.Reset} "
        lines(3) += s"${Colors.Gray}│░░░░░│${Colors.Reset} "
        lines(4) += s"${Colors.Gray}└─────┘${Colors.Reset} "
      } else {
        val col = card.color
        val r = card.rank
        val s = card.symbol
        val rLeft = r.padTo(2, ' ')
        val rRight = if (r.length == 1) s" $r" else r

        lines(0) += s"${Colors.White}┌─────┐${Colors.Reset} "
        lines(1) += s"${Colors.White}│$col$rLeft   ${Colors.White}│${Colors.Reset} "
        lines(2) += s"${Colors.White}│  $col$s${Colors.White}  │${Colors.Reset} "
        lines(3) += s"${Colors.White}│   $col$rRight${Colors.White}│${Colors.Reset} "
        lines(4) += s"${Colors.White}└─────┘${Colors.Reset} "
      }
    }
    lines.mkString("\n") + "\n"
  }

  def printBanner(): Unit = {
    println(s"${Colors.Cyan}${Colors.Bold}")
    println("╔═════════════════════════════════════════════════════════════╗")
    println("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║")
    println("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║")
    println("║               Blackjack kifizetés aránya: 3:2               ║")
    println("╚═════════════════════════════════════════════════════════════╝")
    println(Colors.Reset)
  }

  def readLine(prompt: String): Option[String] = {
    print(prompt)
    val line = StdIn.readLine()
    if (line == null) None else Some(line.trim)
  }

  def selectDecks(deck: Deck): Unit = {
    val raw = readLine("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ").getOrElse("1")
    val numDecks = if (raw == "4") 4 else 1
    deck.reset(numDecks)
    println(s"${Colors.Green}Kiválasztva: $numDecks pakli (${numDecks * 52} lap).${Colors.Reset}")
  }

  def showTable(xHand: Hand, player: Hand, zHand: Hand, dealer: Hand, currentBet: Int, hideDealer: Boolean): Unit = {
    println("\n" + "═" * 65)
    if (hideDealer) {
      println(s"${Colors.Bold}Osztó (Dealer) keze:${Colors.Reset} [1 rejtett lap]")
      print(renderCards(dealer.cards, hideSecond = true))
      if (dealer.cards.nonEmpty) {
        val v = dealer.cards.head
        println(s"${Colors.Dim}Látható lap: ${v.rank}${v.symbol} (${v.value} pont)${Colors.Reset}")
      }
    } else {
      println(s"${Colors.Bold}Osztó (Dealer) keze:${Colors.Reset} ${Colors.Yellow}${dealer.score} pont${Colors.Reset}")
      print(renderCards(dealer.cards, hideSecond = false))
    }

    println("-" * 65)
    println(s"${Colors.Bold}X (Gép):${Colors.Reset} ${Colors.Yellow}${xHand.score} pont${Colors.Reset}")
    print(renderCards(xHand.cards))

    println("-" * 65)
    println(s"${Colors.Bold}Játékos (Te) keze:${Colors.Reset} ${Colors.Yellow}${player.score} pont${Colors.Reset}  |  ${Colors.Green}Tét: $$$currentBet${Colors.Reset}")
    print(renderCards(player.cards))

    println("-" * 65)
    println(s"${Colors.Bold}Z (Gép):${Colors.Reset} ${Colors.Yellow}${zHand.score} pont${Colors.Reset}")
    print(renderCards(zHand.cards))
    println("═" * 65)
  }

  def placeBet(chips: Int): Option[(Int, Int)] = {
    println(s"\n${Colors.Bold}Egyenleged (Chips): ${Colors.Green}$$$chips${Colors.Reset}")
    var betOpt: Option[Int] = None
    var quit = false

    while (betOpt.isEmpty && !quit) {
      readLine(s"Add meg a téted (10 - $chips, vagy 'q' kilépéshez) [alapértelmezett: 50]: ") match {
        case None => quit = true
        case Some(raw) if raw.equalsIgnoreCase("q") => quit = true
        case Some("") => betOpt = Some(math.min(50, chips))
        case Some(raw) =>
          scala.util.Try(raw.toInt).toOption match {
            case None => println(s"${Colors.Red}Kérlek érvényes egész számot adj meg!${Colors.Reset}")
            case Some(bet) if bet < 10 => println(s"${Colors.Red}A minimális tét $$10!${Colors.Reset}")
            case Some(bet) if bet > chips => println(s"${Colors.Red}Nincs elegendő zsetonod! Maximális tét: $$$chips${Colors.Reset}")
            case Some(bet) => betOpt = Some(bet)
          }
      }
    }
    betOpt.map(b => (chips - b, b))
  }

  def botPlay(name: String, deck: Deck, hand: Hand, dealerUpcardVal: Int): Unit = {
    println(s"\n${Colors.Yellow}--- $name (Gép) köre ---${Colors.Reset}")
    var done = false
    while (!done && hand.score < 21) {
      val s = hand.score
      val hit = if (s < 12) true else if (s <= 16) dealerUpcardVal >= 7 else false
      if (hit) {
        Thread.sleep(500)
        val c = deck.draw()
        hand.addCard(c)
        println(s"$name lapot húz: ${c.color}$c${Colors.Reset} (Összesen: ${hand.score} pont)")
      } else {
        done = true
      }
    }
    if (hand.isBusted) {
      println(s"${Colors.Red}$name besokallt (${hand.score} pont)!${Colors.Reset}")
    } else {
      println(s"${Colors.Dim}$name megáll (${hand.score} pontnál).${Colors.Reset}")
    }
  }

  def printSeatResult(name: String, hand: Hand, dScore: Int, dBust: Boolean, dBj: Boolean, isHuman: Boolean, chips: Int, bet: Int): Int = {
    val score = hand.score
    val bj = hand.isBlackjack
    if (hand.isBusted) {
      println(s"$name: ${Colors.Red}Besokallt ($score pont) - Vesztett${Colors.Reset}")
      return chips
    }
    if (bj && dBj) {
      println(s"$name: ${Colors.Yellow}Mindkét félnek Blackjackje van! Döntetlen (Push)!${Colors.Reset}")
      if (isHuman) chips + bet else chips
    } else if (bj) {
      val profit = (bet * 1.5).toInt
      println(s"$name: ${Colors.Green}${Colors.Bold}★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!${Colors.Reset}")
      if (isHuman) chips + bet + profit else chips
    } else if (dBj) {
      println(s"$name: ${Colors.Red}Az osztónak Blackjackje van - Vesztett.${Colors.Reset}")
      chips
    } else if (dBust) {
      println(s"$name: ${Colors.Green}Nyert! Az osztó besokallt ($score vs $dScore).${Colors.Reset}")
      if (isHuman) chips + bet * 2 else chips
    } else if (score > dScore) {
      println(s"$name: ${Colors.Green}Nyert! ($score vs $dScore).${Colors.Reset}")
      if (isHuman) chips + bet * 2 else chips
    } else if (dScore > score) {
      println(s"$name: ${Colors.Red}Vesztett ($score vs $dScore).${Colors.Reset}")
      chips
    } else {
      println(s"$name: ${Colors.Yellow}Döntetlen (Push, $score pont egyenlő).${Colors.Reset}")
      if (isHuman) chips + bet else chips
    }
  }

  def playRound(deck: Deck, xHand: Hand, player: Hand, zHand: Hand, dealer: Hand, initialChips: Int): Option[Int] = {
    var chips = initialChips
    if (chips < 10) {
      println(s"\n${Colors.Red}${Colors.Bold}Elfogyott a zsetonod!${Colors.Reset}")
      val rebuy = readLine("Szeretnél újratölteni $1000-t? (i/n) [i]: ").map(_.toLowerCase).getOrElse("n")
      if (Set("", "i", "y", "igen", "yes").contains(rebuy)) {
        chips = 1000
        println(s"${Colors.Green}Egyenleg feltöltve: $$1000!${Colors.Reset}")
      } else {
        return None
      }
    }

    val (afterBetChips, initialBet) = placeBet(chips) match {
      case Some(res) => res
      case None      => return None
    }
    chips = afterBetChips
    var currentBet = initialBet

    xHand.clear()
    player.clear()
    zHand.clear()
    dealer.clear()

    for (_ <- 1 to 2) {
      xHand.addCard(deck.draw())
      player.addCard(deck.draw())
      zHand.addCard(deck.draw())
      dealer.addCard(deck.draw())
    }

    showTable(xHand, player, zHand, dealer, currentBet, hideDealer = true)
    val dealerUpcardVal = dealer.cards.head.value

    botPlay("X", deck, xHand, dealerUpcardVal)

    var canDouble = chips >= currentBet && player.cards.size == 2
    var turnDone = false
    var playerBusted = false

    while (!turnDone) {
      val opts = Seq("(H) Lapkérés [Hit]", "(S) Megállás [Stand]") ++
        (if (canDouble) Seq("(D) Duplázás [Double Down]") else Nil)

      readLine(s"\nMit lépsz? [${opts.mkString("/")}]: ").map(_.toLowerCase) match {
        case None => return None
        case Some("h") | Some("hit") =>
          canDouble = false
          val c = deck.draw()
          player.addCard(c)
          println(s"\nHúzott lapod: ${c.color}$c${Colors.Reset}")
          showTable(xHand, player, zHand, dealer, currentBet, hideDealer = true)
          if (player.isBusted) {
            println(s"\n${Colors.Red}${Colors.Bold}Besokalltál (Bust)! Pontszám: ${player.score}. Vesztettél: -$$$currentBet${Colors.Reset}")
            playerBusted = true
            turnDone = true
          } else if (player.score == 21) {
            println(s"${Colors.Green}Elérted a 21-et! Automatikus megállás.${Colors.Reset}")
            turnDone = true
          }
        case Some("s") | Some("stand") =>
          turnDone = true
        case Some("d") | Some("double") if canDouble =>
          chips -= currentBet
          currentBet *= 2
          println(s"\n${Colors.Yellow}Tét megduplázva! Új téted: $$$currentBet${Colors.Reset}")
          val c = deck.draw()
          player.addCard(c)
          println(s"Húzott lapod: ${c.color}$c${Colors.Reset}")
          showTable(xHand, player, zHand, dealer, currentBet, hideDealer = true)
          if (player.isBusted) {
            println(s"\n${Colors.Red}${Colors.Bold}Besokalltál a duplázás után! Pontszám: ${player.score}. Vesztettél: -$$$currentBet${Colors.Reset}")
            playerBusted = true
          }
          turnDone = true
        case Some("d") | Some("double") =>
          println(s"${Colors.Red}Nem duplázhatsz!${Colors.Reset}")
        case _ =>
          println(s"${Colors.Red}Érvénytelen választás!${Colors.Reset}")
      }
    }

    botPlay("Z", deck, zHand, dealerUpcardVal)

    if (!xHand.isBusted || !playerBusted || !zHand.isBusted) {
      println(s"\n${Colors.Cyan}${Colors.Bold}Az osztó következik...${Colors.Reset}")
      showTable(xHand, player, zHand, dealer, currentBet, hideDealer = false)
      while (dealer.score < 17) {
        Thread.sleep(600)
        val c = deck.draw()
        dealer.addCard(c)
        println(s"Az osztó húz egy lapot: ${c.color}$c${Colors.Reset}")
        showTable(xHand, player, zHand, dealer, currentBet, hideDealer = false)
      }
    } else {
      showTable(xHand, player, zHand, dealer, currentBet, hideDealer = false)
    }

    val dScore = dealer.score
    val dBust = dealer.isBusted
    val dBj = dealer.isBlackjack

    println("\n" + "═" * 25 + " ASZTAL EREDMÉNYEK " + "═" * 25)
    printSeatResult("X (Gép)", xHand, dScore, dBust, dBj, isHuman = false, chips, currentBet)
    chips = printSeatResult("Játékos (Te)", player, dScore, dBust, dBj, isHuman = true, chips, currentBet)
    printSeatResult("Z (Gép)", zHand, dScore, dBust, dBj, isHuman = false, chips, currentBet)

    Some(chips)
  }

  def main(args: Array[String]): Unit = {
    val deck = new Deck(1)
    val xHand = new Hand
    val player = new Hand
    val zHand = new Hand
    val dealer = new Hand
    var chips = 1000

    printBanner()
    selectDecks(deck)

    var keepPlaying = true
    while (keepPlaying) {
      playRound(deck, xHand, player, zHand, dealer, chips) match {
        case None => keepPlaying = false
        case Some(nextChips) =>
          chips = nextChips
          println(s"\n${Colors.Bold}Jelenlegi egyenleged: ${Colors.Green}$$$chips${Colors.Reset}")
          val ans = readLine("\nSzeretnél még egy kört játszani? (i/n) [i]: ").map(_.toLowerCase).getOrElse("n")
          if (Set("n", "nem", "no", "q").contains(ans)) keepPlaying = false
      }
    }

    println(s"\n${Colors.Cyan}Köszönjük a játékot! Végső egyenleged: $$$chips. Viszlát!\n${Colors.Reset}")
  }
}
