/**
 * Blackjack (21) - Scala Swing GUI Implementation
 * Casino Multi-Player Table:
 * - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 */

import java.awt.{BorderLayout, Color, Cursor, Dimension, FlowLayout, Font,
  GradientPaint, Graphics, Graphics2D, RenderingHints}
import java.security.SecureRandom
import javax.swing.{BorderFactory, Box, BoxLayout, JButton, JFrame, JLabel,
  JOptionPane, JPanel, SwingConstants, SwingUtilities, WindowConstants}

case class GuiCard(rank: String, suit: String) {
  def value: Int = rank match {
    case "J" | "Q" | "K" => 10
    case "A"             => 11
    case _               => rank.toInt
  }

  def isRed: Boolean = suit == "Hearts" || suit == "Diamonds"

  def symbol: String = suit match {
    case "Hearts"   => "♥"
    case "Diamonds" => "♦"
    case "Clubs"    => "♣"
    case _          => "♠"
  }
}

class Shoe(var numDecks: Int = 1) {
  private val prng = new SecureRandom()
  private var cards: List[GuiCard] = Nil
  reset(numDecks)

  def reset(decks: Int = numDecks): Unit = {
    numDecks = decks
    val suits = List("Spades", "Hearts", "Diamonds", "Clubs")
    val ranks = List("2","3","4","5","6","7","8","9","10","J","Q","K","A")
    val deck = for (_ <- 1 to numDecks; s <- suits; r <- ranks) yield GuiCard(r, s)
    cards = scala.util.Random.shuffle(deck.toList)
  }

  def draw(): GuiCard = {
    val threshold = math.max(10, numDecks * 12)
    if (cards.size < threshold) reset(numDecks)
    val c = cards.head
    cards = cards.tail
    c
  }
}

object Score {
  def calc(hand: List[GuiCard]): Int = {
    var total = hand.map(_.value).sum
    var aces  = hand.count(_.rank == "A")
    while (total > 21 && aces > 0) { total -= 10; aces -= 1 }
    total
  }

  def isBlackjack(hand: List[GuiCard]): Boolean = hand.size == 2 && calc(hand) == 21
}

object BlackjackGui {
  private val FontSans = "SansSerif"

  private val shoe = new Shoe(1)
  private var xHand:      List[GuiCard] = Nil
  private var playerHand: List[GuiCard] = Nil
  private var zHand:      List[GuiCard] = Nil
  private var dealerHand: List[GuiCard] = Nil
  private var chips      = 1000
  private var currentBet = 50
  private var inRound    = false
  private var hideDealer = true

  private var xStatus      = ""
  private var playerStatus = ""
  private var zStatus      = ""

  private var lblSub:      JLabel  = _
  private var lblChips:    JLabel  = _
  private var lblBet:      JLabel  = _
  private var lblBanner:   JLabel  = _
  private var btnDeck1:    JButton = _
  private var btnDeck4:    JButton = _
  private var betPanel:    JPanel  = _
  private var actionPanel: JPanel  = _
  private var btnDouble:   JButton = _
  private var tablePanel:  JPanel  = _

  private def updateStatus(): Unit = {
    lblChips.setText(s"Zseton: $$$chips")
    lblBet.setText(s"Tét: $$$currentBet")
    lblSub.setText(s"Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • ${shoe.numDecks} pakli (${shoe.numDecks * 52} lap)")
    btnDeck1.setBackground(if (shoe.numDecks == 1) new Color(212, 175, 55) else new Color(27, 77, 50))
    btnDeck1.setForeground(if (shoe.numDecks == 1) Color.BLACK else Color.WHITE)
    btnDeck4.setBackground(if (shoe.numDecks == 4) new Color(212, 175, 55) else new Color(27, 77, 50))
    btnDeck4.setForeground(if (shoe.numDecks == 4) Color.BLACK else Color.WHITE)
    btnDeck1.setEnabled(!inRound)
    btnDeck4.setEnabled(!inRound)
  }

  private def mkButton(text: String, bg: Color, fg: Color, w: Int = 75, h: Int = 36)(action: => Unit): JButton = {
    val btn = new JButton(text)
    btn.setFont(new Font(FontSans, Font.BOLD, 12))
    btn.setBackground(bg)
    btn.setForeground(fg)
    btn.setFocusPainted(false)
    btn.setCursor(new Cursor(Cursor.HAND_CURSOR))
    btn.setPreferredSize(new Dimension(w, h))
    btn.addActionListener(new java.awt.event.ActionListener {
      def actionPerformed(e: java.awt.event.ActionEvent): Unit = action
    })
    btn
  }

  private def setDecks(decks: Int): Unit = {
    if (inRound) return
    shoe.reset(decks)
    lblBanner.setText(s"Pakliméret beállítva: $decks pakli (${decks * 52} lap).")
    lblBanner.setForeground(Color.WHITE)
    updateStatus()
  }

  private def adjustBet(delta: Int): Unit = {
    if (inRound) return
    var next = currentBet + delta
    if (next < 10) next = 10
    if (next > chips) next = math.max(10, chips)
    currentBet = next
    updateStatus()
  }

  private def botPlay(hand: List[GuiCard], dealerUpcardVal: Int): List[GuiCard] = {
    var h = hand
    var done = false
    while (!done && Score.calc(h) < 21) {
      val s = Score.calc(h)
      val hit = if (s < 12) true else if (s <= 16) dealerUpcardVal >= 7 else false
      if (hit) h = h :+ shoe.draw() else done = true
    }
    h
  }

  private def evalBotSeat(hand: List[GuiCard], dScore: Int, dBust: Boolean, dBj: Boolean): String = {
    val score = Score.calc(hand)
    val bj = Score.isBlackjack(hand)
    if (score > 21) s"Besokallt ($score) - Vesztett"
    else if (bj && dBj) "Blackjack Push!"
    else if (bj) "★ Blackjack Nyert! ★"
    else if (dBj) "Osztó BJ - Vesztett"
    else if (dBust || score > dScore) s"Nyert ($score vs $dScore)"
    else if (dScore > score) s"Vesztett ($score vs $dScore)"
    else s"Döntetlen ($score)"
  }

  private def endRound(): Unit = {
    inRound = false
    hideDealer = false

    zHand = botPlay(zHand, dealerHand.head.value)

    val pScore = Score.calc(playerHand)
    if (Score.calc(xHand) <= 21 || pScore <= 21 || Score.calc(zHand) <= 21) {
      while (Score.calc(dealerHand) < 17) {
        dealerHand = dealerHand :+ shoe.draw()
      }
    }

    val dScore = Score.calc(dealerHand)
    val dBust = dScore > 21
    val dBj = Score.isBlackjack(dealerHand)

    xStatus = evalBotSeat(xHand, dScore, dBust, dBj)
    zStatus = evalBotSeat(zHand, dScore, dBust, dBj)

    val pBj = Score.isBlackjack(playerHand)
    if (pScore > 21) {
      lblBanner.setText(s"Besokalltál ($pScore)! Vesztettél: -$$$currentBet.")
      lblBanner.setForeground(new Color(239, 83, 80))
      playerStatus = s"Besokallt ($pScore) - Vesztett"
    } else if (pBj && dBj) {
      lblBanner.setText("Mindkét félnek Blackjackje van! Döntetlen (Push)!")
      lblBanner.setForeground(new Color(255, 202, 40))
      chips += currentBet
      playerStatus = "Blackjack Push"
    } else if (pBj) {
      val profit = (currentBet * 1.5).toInt
      lblBanner.setText(s"★ BLACKJACK! ★ Nyertél: +$$$profit!")
      lblBanner.setForeground(new Color(102, 187, 106))
      chips += currentBet + profit
      playerStatus = "★ BLACKJACK Nyert (3:2) ★"
    } else if (dBj) {
      lblBanner.setText(s"Az osztónak Blackjackje van! Vesztettél: -$$$currentBet.")
      lblBanner.setForeground(new Color(239, 83, 80))
      playerStatus = "Osztó BJ - Vesztett"
    } else if (dBust) {
      lblBanner.setText(s"Az osztó besokallt ($dScore)! Nyertél: +$$$currentBet!")
      lblBanner.setForeground(new Color(102, 187, 106))
      chips += currentBet * 2
      playerStatus = "Nyert! Osztó besokallt"
    } else if (pScore > dScore) {
      lblBanner.setText(s"Nyertél ($pScore vs $dScore)! Nyeremény: +$$$currentBet!")
      lblBanner.setForeground(new Color(102, 187, 106))
      chips += currentBet * 2
      playerStatus = s"Nyert ($pScore vs $dScore)"
    } else if (dScore > pScore) {
      lblBanner.setText(s"Az osztó nyert ($dScore vs $pScore)! Vesztettél: -$$$currentBet.")
      lblBanner.setForeground(new Color(239, 83, 80))
      playerStatus = s"Vesztett ($pScore vs $dScore)"
    } else {
      lblBanner.setText(s"Döntetlen (Push, $pScore pont)! Tét visszajár.")
      lblBanner.setForeground(new Color(255, 202, 40))
      chips += currentBet
      playerStatus = s"Döntetlen Push ($pScore)"
    }

    updateStatus()
    actionPanel.setVisible(false)
    betPanel.setVisible(true)
    tablePanel.repaint()
  }

  private def startRound(frame: JFrame): Unit = {
    if (chips < 10) {
      val res = JOptionPane.showConfirmDialog(
        frame,
        "A zsetonjaid elfogytak! Szeretnél újratölteni $1000-t?",
        "Zseton feltöltés",
        JOptionPane.YES_NO_OPTION
      )
      if (res == JOptionPane.YES_OPTION) chips = 1000
      else { frame.dispose(); return }
    }

    if (currentBet > chips) currentBet = chips
    chips -= currentBet

    inRound = true
    hideDealer = true
    xHand = List(shoe.draw(), shoe.draw())
    playerHand = List(shoe.draw(), shoe.draw())
    zHand = List(shoe.draw(), shoe.draw())
    dealerHand = List(shoe.draw(), shoe.draw())

    xHand = botPlay(xHand, dealerHand.head.value)
    val xSc = Score.calc(xHand)
    xStatus = if (xSc > 21) s"Besokallt ($xSc)" else s"Megállt ($xSc)"
    playerStatus = "Te lépsz!"
    zStatus = "Várakozik..."

    updateStatus()
    betPanel.setVisible(false)
    actionPanel.setVisible(true)
    btnDouble.setEnabled(chips >= currentBet && playerHand.size == 2)

    lblBanner.setText("Te következel! Hit, Stand vagy Double?")
    lblBanner.setForeground(Color.WHITE)
    tablePanel.repaint()

    if (Score.isBlackjack(playerHand) || Score.isBlackjack(dealerHand)) {
      endRound()
    }
  }

  private def playerHit(): Unit = {
    if (!inRound) return
    playerHand = playerHand :+ shoe.draw()
    btnDouble.setEnabled(false)
    tablePanel.repaint()
    if (Score.calc(playerHand) >= 21) endRound()
  }

  private def playerDouble(): Unit = {
    if (!inRound || playerHand.size != 2 || chips < currentBet) return
    chips -= currentBet
    currentBet *= 2
    updateStatus()
    playerHand = playerHand :+ shoe.draw()
    tablePanel.repaint()
    endRound()
  }

  private def playerStand(): Unit = {
    if (!inRound) return
    endRound()
  }

  private class TablePanel extends JPanel {
    setBackground(new Color(13, 74, 43))
    setBorder(BorderFactory.createLineBorder(new Color(212, 175, 55), 2))

    override protected def paintComponent(g: Graphics): Unit = {
      super.paintComponent(g)
      val g2 = g.asInstanceOf[Graphics2D]
      g2.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON)
      g2.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_ON)

      val w = getWidth
      val h = getHeight

      g2.setPaint(new GradientPaint(0f, 0f, new Color(13, 74, 43), 0f, h.toFloat, new Color(7, 46, 26)))
      g2.fillRect(0, 0, w, h)

      val dScore =
        if (!hideDealer && dealerHand.nonEmpty) Score.calc(dealerHand).toString
        else if (dealerHand.nonEmpty) dealerHand.head.value.toString
        else "?"

      g2.setFont(new Font(FontSans, Font.BOLD, 14))
      g2.setColor(new Color(243, 229, 171))
      g2.drawString(s"Osztó keze ($dScore pont):", 30, 28)

      dealerHand.zipWithIndex.foreach { case (c, idx) =>
        paintCard(g2, 30 + idx * 78, 38, c, idx == 1 && hideDealer)
      }

      val colW = (w - 60) / 3
      val seatY = 165
      val seatH = h - seatY - 18
      drawSeatBox(g2, 16, seatY, colW, seatH, isGold = false, "X (Gép)", xHand, xStatus)
      drawSeatBox(g2, 30 + colW, seatY, colW, seatH, isGold = true, "Játékos (Te)", playerHand, playerStatus)
      drawSeatBox(g2, 44 + colW * 2, seatY, colW, seatH, isGold = false, "Z (Gép)", zHand, zStatus)
    }

    private def drawSeatBox(g2: Graphics2D, bx: Int, by: Int, bw: Int, bh: Int, isGold: Boolean,
                            title: String, hand: List[GuiCard], status: String): Unit = {
      if (isGold) {
        g2.setColor(new Color(212, 175, 55, 22))
        g2.fillRoundRect(bx, by, bw, bh, 10, 10)
        g2.setColor(new Color(212, 175, 55))
      } else {
        g2.setColor(new Color(0, 0, 0, 55))
        g2.fillRoundRect(bx, by, bw, bh, 10, 10)
        g2.setColor(new Color(46, 89, 63))
      }
      g2.drawRoundRect(bx, by, bw, bh, 10, 10)

      g2.setFont(new Font(FontSans, Font.BOLD, 13))
      g2.setColor(new Color(243, 229, 171))
      g2.drawString(s"$title: ${Score.calc(hand)} pont", bx + 12, by + 22)

      val step = if (hand.size > 3) 42 else 58
      hand.zipWithIndex.foreach { case (c, idx) =>
        paintCard(g2, bx + 12 + idx * step, by + 35, c, hidden = false)
      }

      if (status.nonEmpty) {
        g2.setFont(new Font(FontSans, Font.BOLD, 12))
        g2.setColor(new Color(129, 212, 250))
        g2.drawString(status, bx + 12, by + bh - 12)
      }
    }

    private def paintCard(g2: Graphics2D, x: Int, y: Int, card: GuiCard, hidden: Boolean): Unit = {
      val cardW = 68
      val cardH = 98

      g2.setColor(new Color(0, 0, 0, 90))
      g2.fillRoundRect(x + 2, y + 2, cardW, cardH, 8, 8)

      if (hidden) {
        g2.setColor(new Color(26, 37, 58))
        g2.fillRoundRect(x, y, cardW, cardH, 8, 8)
        g2.setColor(Color.WHITE)
        g2.drawRoundRect(x, y, cardW, cardH, 8, 8)
        g2.setColor(new Color(74, 96, 122))
        g2.setFont(new Font("Serif", Font.BOLD, 28))
        val fm = g2.getFontMetrics
        g2.drawString("♠", x + (cardW - fm.stringWidth("♠")) / 2, y + (cardH - fm.getHeight) / 2 + fm.getAscent)
        return
      }

      g2.setColor(Color.WHITE)
      g2.fillRoundRect(x, y, cardW, cardH, 8, 8)
      g2.setColor(new Color(176, 190, 197))
      g2.drawRoundRect(x, y, cardW, cardH, 8, 8)

      g2.setColor(if (card.isRed) new Color(211, 47, 47) else new Color(33, 33, 33))
      g2.setFont(new Font(FontSans, Font.BOLD, 11))
      g2.drawString(card.rank + card.symbol, x + 6, y + 16)

      g2.setFont(new Font("Serif", Font.PLAIN, 28))
      val fm = g2.getFontMetrics
      g2.drawString(card.symbol, x + (cardW - fm.stringWidth(card.symbol)) / 2, y + (cardH - fm.getHeight) / 2 + fm.getAscent)

      g2.setFont(new Font(FontSans, Font.BOLD, 11))
      val rFm = g2.getFontMetrics
      g2.drawString(card.rank, x + cardW - rFm.stringWidth(card.rank) - 6, y + cardH - 7)
    }
  }

  def main(args: Array[String]): Unit = {
    SwingUtilities.invokeLater(() => {
      val frame = new JFrame("♠ ♥ Blackjack Casino (21) ♦ ♣")
      frame.setDefaultCloseOperation(WindowConstants.EXIT_ON_CLOSE)
      frame.setSize(980, 740)
      frame.setMinimumSize(new Dimension(880, 680))
      frame.setLocationRelativeTo(null)

      val main = new JPanel(new BorderLayout())
      main.setBackground(new Color(7, 46, 26))

      val header = new JPanel()
      header.setLayout(new BoxLayout(header, BoxLayout.Y_AXIS))
      header.setBackground(new Color(7, 46, 26))
      header.setBorder(BorderFactory.createEmptyBorder(10, 10, 8, 10))

      val title = new JLabel("♠ BLACKJACK CASINO ♦", SwingConstants.CENTER)
      title.setAlignmentX(0.5f)
      title.setFont(new Font(FontSans, Font.BOLD, 22))
      title.setForeground(new Color(243, 229, 171))

      lblSub = new JLabel("Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • 1 pakli (52 lap)", SwingConstants.CENTER)
      lblSub.setAlignmentX(0.5f)
      lblSub.setFont(new Font(FontSans, Font.PLAIN, 12))
      lblSub.setForeground(new Color(163, 201, 168))

      val deckRow = new JPanel(new FlowLayout(FlowLayout.CENTER, 10, 4))
      deckRow.setOpaque(false)
      btnDeck1 = mkButton("1 pakli (52 lap)", new Color(212, 175, 55), Color.BLACK, 140, 28) { setDecks(1) }
      btnDeck4 = mkButton("4 pakli (208 lap)", new Color(27, 77, 50), Color.WHITE, 140, 28) { setDecks(4) }
      deckRow.add(btnDeck1)
      deckRow.add(btnDeck4)

      header.add(title)
      header.add(Box.createVerticalStrut(4))
      header.add(lblSub)
      header.add(Box.createVerticalStrut(4))
      header.add(deckRow)
      main.add(header, BorderLayout.NORTH)

      tablePanel = new TablePanel()
      main.add(tablePanel, BorderLayout.CENTER)

      val bottom = new JPanel()
      bottom.setLayout(new BoxLayout(bottom, BoxLayout.Y_AXIS))
      bottom.setBackground(new Color(7, 46, 26))
      bottom.setBorder(BorderFactory.createEmptyBorder(10, 20, 15, 20))

      lblBanner = new JLabel("Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!", SwingConstants.CENTER)
      lblBanner.setAlignmentX(0.5f)
      lblBanner.setFont(new Font(FontSans, Font.BOLD, 14))
      lblBanner.setForeground(Color.WHITE)
      bottom.add(lblBanner)
      bottom.add(Box.createVerticalStrut(8))

      val statusBar = new JPanel(new BorderLayout())
      statusBar.setOpaque(false)
      lblChips = new JLabel("Zseton: $1000")
      lblChips.setFont(new Font(FontSans, Font.BOLD, 15))
      lblChips.setForeground(new Color(129, 199, 132))
      lblBet = new JLabel("Tét: $50")
      lblBet.setFont(new Font(FontSans, Font.BOLD, 15))
      lblBet.setForeground(new Color(243, 229, 171))
      statusBar.add(lblChips, BorderLayout.WEST)
      statusBar.add(lblBet, BorderLayout.EAST)
      bottom.add(statusBar)
      bottom.add(Box.createVerticalStrut(10))

      betPanel = new JPanel(new FlowLayout(FlowLayout.CENTER, 10, 0))
      betPanel.setOpaque(false)
      betPanel.add(mkButton("-25", new Color(55, 71, 79), Color.WHITE) { adjustBet(-25) })
      betPanel.add(mkButton("+25", new Color(55, 71, 79), Color.WHITE) { adjustBet(25) })
      betPanel.add(mkButton("+100", new Color(55, 71, 79), Color.WHITE) { adjustBet(100) })
      betPanel.add(mkButton("OSZTÁS", new Color(212, 175, 55), Color.BLACK, 130, 38) { startRound(frame) })

      actionPanel = new JPanel(new FlowLayout(FlowLayout.CENTER, 15, 0))
      actionPanel.setOpaque(false)
      actionPanel.setVisible(false)
      btnDouble = mkButton("Duplázás (Double)", new Color(2, 119, 189), Color.WHITE, 150, 38) { playerDouble() }
      actionPanel.add(mkButton("Lapkérés (Hit)", new Color(46, 125, 50), Color.WHITE, 145, 38) { playerHit() })
      actionPanel.add(mkButton("Megállás (Stand)", new Color(198, 40, 40), Color.WHITE, 145, 38) { playerStand() })
      actionPanel.add(btnDouble)

      val controlsContainer = new JPanel(new FlowLayout(FlowLayout.CENTER, 0, 0))
      controlsContainer.setOpaque(false)
      controlsContainer.add(betPanel)
      controlsContainer.add(actionPanel)
      bottom.add(controlsContainer)
      main.add(bottom, BorderLayout.SOUTH)

      frame.setContentPane(main)
      updateStatus()
      frame.setVisible(true)
    })
  }
}
