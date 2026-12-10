/**
 * Blackjack (21) - Kotlin Swing GUI Implementation
 * Casino Multi-Player Table:
 * - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 */

import java.awt.BorderLayout
import java.awt.Color
import java.awt.Cursor
import java.awt.Dimension
import java.awt.FlowLayout
import java.awt.Font
import java.awt.GradientPaint
import java.awt.Graphics
import java.awt.Graphics2D
import java.awt.RenderingHints
import java.security.SecureRandom
import javax.swing.BorderFactory
import javax.swing.Box
import javax.swing.BoxLayout
import javax.swing.JButton
import javax.swing.JFrame
import javax.swing.JLabel
import javax.swing.JOptionPane
import javax.swing.JPanel
import javax.swing.SwingConstants
import javax.swing.SwingUtilities
import javax.swing.WindowConstants
import kotlin.math.max

data class GuiCard(val rank: String, val suit: String) {
    val value: Int get() = when (rank) {
        "J", "Q", "K" -> 10
        "A"           -> 11
        else          -> rank.toInt()
    }

    val isRed: Boolean get() = suit == "Hearts" || suit == "Diamonds"

    val symbol: String get() = when (suit) {
        "Hearts"   -> "♥"
        "Diamonds" -> "♦"
        "Clubs"    -> "♣"
        else       -> "♠"
    }
}

class Shoe(var numDecks: Int = 1) {
    private val cards = mutableListOf<GuiCard>()
    private val prng = SecureRandom()

    init { reset(numDecks) }

    fun reset(decks: Int = numDecks) {
        numDecks = decks
        cards.clear()
        val suits = listOf("Spades", "Hearts", "Diamonds", "Clubs")
        val ranks = listOf("2","3","4","5","6","7","8","9","10","J","Q","K","A")
        repeat(numDecks) {
            for (s in suits) for (r in ranks) cards.add(GuiCard(r, s))
        }
        cards.shuffle(prng)
    }

    fun draw(): GuiCard {
        val threshold = max(10, numDecks * 12)
        if (cards.size < threshold) reset(numDecks)
        return cards.removeAt(cards.lastIndex)
    }
}

fun calcScore(hand: List<GuiCard>): Int {
    var total = hand.map { it.value }.sum()
    var aces  = hand.count { it.rank == "A" }
    while (total > 21 && aces > 0) {
        total -= 10
        aces--
    }
    return total
}

fun isBlackjack(hand: List<GuiCard>): Boolean = hand.size == 2 && calcScore(hand) == 21

class BlackjackGui : JFrame("♠ ♥ Blackjack Casino (21) ♦ ♣") {

    companion object {
        private const val FONT_SANS = "SansSerif"
    }

    private val shoe = Shoe(1)
    private val xHand = mutableListOf<GuiCard>()
    private val playerHand = mutableListOf<GuiCard>()
    private val zHand = mutableListOf<GuiCard>()
    private val dealerHand = mutableListOf<GuiCard>()

    private var chips      = 1000
    private var currentBet = 50
    private var inRound    = false
    private var hideDealer = true

    private var xStatus = ""
    private var playerStatus = ""
    private var zStatus = ""

    private lateinit var lblSub:     JLabel
    private lateinit var lblChips:   JLabel
    private lateinit var lblBet:     JLabel
    private lateinit var lblBanner:  JLabel
    private lateinit var btnDeck1:   JButton
    private lateinit var btnDeck4:   JButton
    private lateinit var betPanel:   JPanel
    private lateinit var actionPanel: JPanel
    private lateinit var btnDouble:  JButton
    private lateinit var tablePanel: TablePanel

    init {
        defaultCloseOperation = WindowConstants.EXIT_ON_CLOSE
        size = Dimension(980, 740)
        minimumSize = Dimension(880, 680)
        setLocationRelativeTo(null)
        buildUI()
        updateStatus()
    }

    private fun buildUI() {
        val main = JPanel(BorderLayout()).apply {
            background = Color(7, 46, 26)
        }

        val header = JPanel().apply {
            layout = BoxLayout(this, BoxLayout.Y_AXIS)
            background = Color(7, 46, 26)
            border = BorderFactory.createEmptyBorder(10, 10, 8, 10)
        }
        val title = JLabel("♠ BLACKJACK CASINO ♦", SwingConstants.CENTER).apply {
            alignmentX = CENTER_ALIGNMENT
            font = Font(FONT_SANS, Font.BOLD, 22)
            foreground = Color(243, 229, 171)
        }
        lblSub = JLabel("Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • 1 pakli (52 lap)", SwingConstants.CENTER).apply {
            alignmentX = CENTER_ALIGNMENT
            font = Font(FONT_SANS, Font.PLAIN, 12)
            foreground = Color(163, 201, 168)
        }
        val deckRow = JPanel(FlowLayout(FlowLayout.CENTER, 10, 4)).apply { isOpaque = false }
        btnDeck1 = JButton("1 pakli (52 lap)").apply {
            font = Font(FONT_SANS, Font.BOLD, 12)
            isFocusPainted = false
            cursor = Cursor(Cursor.HAND_CURSOR)
            addActionListener { setDecks(1) }
        }
        btnDeck4 = JButton("4 pakli (208 lap)").apply {
            font = Font(FONT_SANS, Font.BOLD, 12)
            isFocusPainted = false
            cursor = Cursor(Cursor.HAND_CURSOR)
            addActionListener { setDecks(4) }
        }
        deckRow.add(btnDeck1)
        deckRow.add(btnDeck4)

        header.add(title)
        header.add(Box.createVerticalStrut(4))
        header.add(lblSub)
        header.add(Box.createVerticalStrut(4))
        header.add(deckRow)
        main.add(header, BorderLayout.NORTH)

        tablePanel = TablePanel()
        main.add(tablePanel, BorderLayout.CENTER)

        val bottom = JPanel().apply {
            layout = BoxLayout(this, BoxLayout.Y_AXIS)
            background = Color(7, 46, 26)
            border = BorderFactory.createEmptyBorder(10, 20, 15, 20)
        }

        lblBanner = JLabel("Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!", SwingConstants.CENTER).apply {
            alignmentX = CENTER_ALIGNMENT
            font = Font(FONT_SANS, Font.BOLD, 14)
            foreground = Color.WHITE
        }
        bottom.add(lblBanner)
        bottom.add(Box.createVerticalStrut(8))

        val statusBar = JPanel(BorderLayout()).apply { isOpaque = false }
        lblChips = JLabel("Zseton: $1000").apply {
            font = Font(FONT_SANS, Font.BOLD, 15)
            foreground = Color(129, 199, 132)
        }
        lblBet = JLabel("Tét: $50").apply {
            font = Font(FONT_SANS, Font.BOLD, 15)
            foreground = Color(243, 229, 171)
        }
        statusBar.add(lblChips, BorderLayout.WEST)
        statusBar.add(lblBet, BorderLayout.EAST)
        bottom.add(statusBar)
        bottom.add(Box.createVerticalStrut(10))

        betPanel = JPanel(FlowLayout(FlowLayout.CENTER, 10, 0)).apply { isOpaque = false }
        betPanel.add(makeBtn("-25", Color(55, 71, 79), Color.WHITE) { adjustBet(-25) })
        betPanel.add(makeBtn("+25", Color(55, 71, 79), Color.WHITE) { adjustBet(25) })
        betPanel.add(makeBtn("+100", Color(55, 71, 79), Color.WHITE) { adjustBet(100) })
        betPanel.add(makeBtn("OSZTÁS", Color(212, 175, 55), Color.BLACK, 130, 38) { startRound() })

        actionPanel = JPanel(FlowLayout(FlowLayout.CENTER, 15, 0)).apply {
            isOpaque = false
            isVisible = false
        }
        btnDouble = makeBtn("Duplázás (Double)", Color(2, 119, 189), Color.WHITE, 150, 38) { playerDouble() }
        actionPanel.add(makeBtn("Lapkérés (Hit)", Color(46, 125, 50), Color.WHITE, 145, 38) { playerHit() })
        actionPanel.add(makeBtn("Megállás (Stand)", Color(198, 40, 40), Color.WHITE, 145, 38) { playerStand() })
        actionPanel.add(btnDouble)

        val controlsContainer = JPanel(FlowLayout(FlowLayout.CENTER, 0, 0)).apply {
            isOpaque = false
            add(betPanel)
            add(actionPanel)
        }
        bottom.add(controlsContainer)
        main.add(bottom, BorderLayout.SOUTH)

        contentPane = main
    }

    private fun makeBtn(text: String, bg: Color, fg: Color, w: Int = 75, h: Int = 36, onClick: () -> Unit): JButton =
        JButton(text).apply {
            font = Font(FONT_SANS, Font.BOLD, 12)
            background = bg
            foreground = fg
            isFocusPainted = false
            cursor = Cursor(Cursor.HAND_CURSOR)
            preferredSize = Dimension(w, h)
            addActionListener { onClick() }
        }

    private fun setDecks(decks: Int) {
        if (inRound) return
        shoe.reset(decks)
        lblBanner.text = "Pakliméret beállítva: $decks pakli (${decks * 52} lap)."
        lblBanner.foreground = Color.WHITE
        updateStatus()
    }

    private fun adjustBet(delta: Int) {
        if (inRound) return
        var next = currentBet + delta
        if (next < 10) next = 10
        if (next > chips) next = max(10, chips)
        currentBet = next
        updateStatus()
    }

    private fun updateStatus() {
        lblChips.text = "Zseton: $$chips"
        lblBet.text   = "Tét: $$currentBet"
        lblSub.text = "Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • ${shoe.numDecks} pakli (${shoe.numDecks * 52} lap)"

        btnDeck1.background = if (shoe.numDecks == 1) Color(212, 175, 55) else Color(27, 77, 50)
        btnDeck1.foreground = if (shoe.numDecks == 1) Color.BLACK else Color.WHITE
        btnDeck4.background = if (shoe.numDecks == 4) Color(212, 175, 55) else Color(27, 77, 50)
        btnDeck4.foreground = if (shoe.numDecks == 4) Color.BLACK else Color.WHITE
        btnDeck1.isEnabled = !inRound
        btnDeck4.isEnabled = !inRound
    }

    private fun botPlay(hand: MutableList<GuiCard>, dealerUpcardVal: Int) {
        while (calcScore(hand) < 21) {
            val score = calcScore(hand)
            val hit = when {
                score < 12 -> true
                score <= 16 -> dealerUpcardVal >= 7
                else -> false
            }
            if (hit) hand.add(shoe.draw()) else break
        }
    }

    private fun evalBotSeat(hand: List<GuiCard>, dScore: Int, dBust: Boolean, dBj: Boolean): String {
        val score = calcScore(hand)
        val bj = isBlackjack(hand)
        return when {
            score > 21 -> "Besokallt ($score) - Vesztett"
            bj && dBj -> "Blackjack Push!"
            bj -> "★ Blackjack Nyert! ★"
            dBj -> "Osztó BJ - Vesztett"
            dBust || score > dScore -> "Nyert ($score vs $dScore)"
            dScore > score -> "Vesztett ($score vs $dScore)"
            else -> "Döntetlen ($score)"
        }
    }

    private fun startRound() {
        if (chips < 10) {
            val res = JOptionPane.showConfirmDialog(
                this,
                "A zsetonjaid elfogytak! Szeretnél újratölteni $1000-t?",
                "Zseton feltöltés",
                JOptionPane.YES_NO_OPTION
            )
            if (res == JOptionPane.YES_OPTION) chips = 1000 else { dispose(); return }
        }

        if (currentBet > chips) currentBet = chips
        chips -= currentBet

        inRound = true
        hideDealer = true
        xHand.clear()
        playerHand.clear()
        zHand.clear()
        dealerHand.clear()

        repeat(2) {
            xHand.add(shoe.draw())
            playerHand.add(shoe.draw())
            zHand.add(shoe.draw())
            dealerHand.add(shoe.draw())
        }

        botPlay(xHand, dealerHand[0].value)
        val xSc = calcScore(xHand)
        xStatus = if (xSc > 21) "Besokallt ($xSc)" else "Megállt ($xSc)"
        playerStatus = "Te lépsz!"
        zStatus = "Várakozik..."

        updateStatus()
        betPanel.isVisible = false
        actionPanel.isVisible = true
        btnDouble.isEnabled = chips >= currentBet && playerHand.size == 2

        lblBanner.text = "Te következel! Hit, Stand vagy Double?"
        lblBanner.foreground = Color.WHITE
        tablePanel.repaint()

        if (isBlackjack(playerHand) || isBlackjack(dealerHand)) {
            endRound()
        }
    }

    private fun playerHit() {
        if (!inRound) return
        playerHand.add(shoe.draw())
        btnDouble.isEnabled = false
        tablePanel.repaint()

        val score = calcScore(playerHand)
        if (score >= 21) endRound()
    }

    private fun playerDouble() {
        if (!inRound || playerHand.size != 2 || chips < currentBet) return
        chips -= currentBet
        currentBet *= 2
        updateStatus()
        playerHand.add(shoe.draw())
        tablePanel.repaint()
        endRound()
    }

    private fun playerStand() {
        if (!inRound) return
        endRound()
    }

    private fun endRound() {
        inRound = false
        hideDealer = false

        botPlay(zHand, dealerHand[0].value)

        val pScore = calcScore(playerHand)
        if (calcScore(xHand) <= 21 || pScore <= 21 || calcScore(zHand) <= 21) {
            while (calcScore(dealerHand) < 17) dealerHand.add(shoe.draw())
        }

        val dScore = calcScore(dealerHand)
        val dBust = dScore > 21
        val dBj = isBlackjack(dealerHand)

        xStatus = evalBotSeat(xHand, dScore, dBust, dBj)
        zStatus = evalBotSeat(zHand, dScore, dBust, dBj)

        val pBj = isBlackjack(playerHand)
        when {
            pScore > 21 -> {
                lblBanner.text = "Besokalltál ($pScore)! Vesztettél: -$$currentBet."
                lblBanner.foreground = Color(239, 83, 80)
                playerStatus = "Besokallt ($pScore) - Vesztett"
            }
            pBj && dBj -> {
                lblBanner.text = "Mindkét félnek Blackjackje van! Döntetlen (Push)!"
                lblBanner.foreground = Color(255, 202, 40)
                chips += currentBet
                playerStatus = "Blackjack Push"
            }
            pBj -> {
                val profit = (currentBet * 1.5).toInt()
                lblBanner.text = "★ BLACKJACK! ★ Nyertél: +$$profit!"
                lblBanner.foreground = Color(102, 187, 106)
                chips += currentBet + profit
                playerStatus = "★ BLACKJACK Nyert (3:2) ★"
            }
            dBj -> {
                lblBanner.text = "Az osztónak Blackjackje van! Vesztettél: -$$currentBet."
                lblBanner.foreground = Color(239, 83, 80)
                playerStatus = "Osztó BJ - Vesztett"
            }
            dBust -> {
                lblBanner.text = "Az osztó besokallt ($dScore)! Nyertél: +$$currentBet!"
                lblBanner.foreground = Color(102, 187, 106)
                chips += currentBet * 2
                playerStatus = "Nyert! Osztó besokallt"
            }
            pScore > dScore -> {
                lblBanner.text = "Nyertél ($pScore vs $dScore)! Nyeremény: +$$currentBet!"
                lblBanner.foreground = Color(102, 187, 106)
                chips += currentBet * 2
                playerStatus = "Nyert ($pScore vs $dScore)"
            }
            dScore > pScore -> {
                lblBanner.text = "Az osztó nyert ($dScore vs $pScore)! Vesztettél: -$$currentBet."
                lblBanner.foreground = Color(239, 83, 80)
                playerStatus = "Vesztett ($pScore vs $dScore)"
            }
            else -> {
                lblBanner.text = "Döntetlen (Push, $pScore pont)! Tét visszajár."
                lblBanner.foreground = Color(255, 202, 40)
                chips += currentBet
                playerStatus = "Döntetlen Push ($pScore)"
            }
        }

        updateStatus()
        actionPanel.isVisible = false
        betPanel.isVisible = true
        tablePanel.repaint()
    }

    private inner class TablePanel : JPanel() {
        init {
            background = Color(13, 74, 43)
            border = BorderFactory.createLineBorder(Color(212, 175, 55), 2)
        }

        override fun paintComponent(g: Graphics) {
            super.paintComponent(g)
            val g2 = g as Graphics2D
            g2.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON)
            g2.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_ON)

            val w = width
            val h = height

            g2.paint = GradientPaint(0f, 0f, Color(13, 74, 43), 0f, h.toFloat(), Color(7, 46, 26))
            g2.fillRect(0, 0, w, h)

            val dScore = when {
                !hideDealer && dealerHand.isNotEmpty() -> calcScore(dealerHand).toString()
                dealerHand.isNotEmpty()                -> dealerHand[0].value.toString()
                else                                   -> "?"
            }

            g2.font = Font(FONT_SANS, Font.BOLD, 14)
            g2.color = Color(243, 229, 171)
            g2.drawString("Osztó keze ($dScore pont):", 30, 28)

            dealerHand.forEachIndexed { idx, card ->
                paintCard(g2, 30 + idx * 78, 38, card, idx == 1 && hideDealer)
            }

            val colW = (w - 60) / 3
            val seatY = 165
            val seatH = h - seatY - 18
            drawSeatBox(g2, 16, seatY, colW, seatH, false, "X (Gép)", xHand, xStatus)
            drawSeatBox(g2, 30 + colW, seatY, colW, seatH, true, "Játékos (Te)", playerHand, playerStatus)
            drawSeatBox(g2, 44 + colW * 2, seatY, colW, seatH, false, "Z (Gép)", zHand, zStatus)
        }

        private fun drawSeatBox(
            g2: Graphics2D, bx: Int, by: Int, bw: Int, bh: Int,
            isGold: Boolean, title: String, hand: List<GuiCard>, status: String
        ) {
            if (isGold) {
                g2.color = Color(212, 175, 55, 22)
                g2.fillRoundRect(bx, by, bw, bh, 10, 10)
                g2.color = Color(212, 175, 55)
            } else {
                g2.color = Color(0, 0, 0, 55)
                g2.fillRoundRect(bx, by, bw, bh, 10, 10)
                g2.color = Color(46, 89, 63)
            }
            g2.drawRoundRect(bx, by, bw, bh, 10, 10)

            g2.font = Font(FONT_SANS, Font.BOLD, 13)
            g2.color = Color(243, 229, 171)
            g2.drawString("$title: ${calcScore(hand)} pont", bx + 12, by + 22)

            val step = if (hand.size > 3) 42 else 58
            hand.forEachIndexed { idx, card ->
                paintCard(g2, bx + 12 + idx * step, by + 35, card, false)
            }

            if (status.isNotEmpty()) {
                g2.font = Font(FONT_SANS, Font.BOLD, 12)
                g2.color = Color(129, 212, 250)
                g2.drawString(status, bx + 12, by + bh - 12)
            }
        }

        private fun paintCard(g2: Graphics2D, x: Int, y: Int, card: GuiCard, hidden: Boolean) {
            val cardW = 68
            val cardH = 98

            g2.color = Color(0, 0, 0, 90)
            g2.fillRoundRect(x + 2, y + 2, cardW, cardH, 8, 8)

            if (hidden) {
                g2.color = Color(26, 37, 58)
                g2.fillRoundRect(x, y, cardW, cardH, 8, 8)
                g2.color = Color.WHITE
                g2.drawRoundRect(x, y, cardW, cardH, 8, 8)
                g2.color = Color(74, 96, 122)
                g2.font = Font("Serif", Font.BOLD, 28)
                val fm = g2.fontMetrics
                g2.drawString("♠", x + (cardW - fm.stringWidth("♠")) / 2, y + (cardH - fm.height) / 2 + fm.ascent)
                return
            }

            g2.color = Color.WHITE
            g2.fillRoundRect(x, y, cardW, cardH, 8, 8)
            g2.color = Color(176, 190, 197)
            g2.drawRoundRect(x, y, cardW, cardH, 8, 8)

            g2.color = if (card.isRed) Color(211, 47, 47) else Color(33, 33, 33)
            g2.font = Font(FONT_SANS, Font.BOLD, 11)
            g2.drawString(card.rank + card.symbol, x + 6, y + 16)

            g2.font = Font("Serif", Font.PLAIN, 28)
            val fm = g2.fontMetrics
            g2.drawString(card.symbol, x + (cardW - fm.stringWidth(card.symbol)) / 2, y + (cardH - fm.height) / 2 + fm.ascent)

            g2.font = Font(FONT_SANS, Font.BOLD, 11)
            val rFm = g2.fontMetrics
            g2.drawString(card.rank, x + cardW - rFm.stringWidth(card.rank) - 6, y + cardH - 7)
        }
    }
}

fun main() {
    SwingUtilities.invokeLater {
        BlackjackGui().isVisible = true
    }
}
