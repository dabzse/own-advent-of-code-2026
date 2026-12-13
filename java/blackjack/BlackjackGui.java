package blackjack;

import java.awt.BorderLayout;
import java.awt.Color;
import java.awt.Cursor;
import java.awt.Dimension;
import java.awt.FlowLayout;
import java.awt.Font;
import java.awt.FontMetrics;
import java.awt.GradientPaint;
import java.awt.Graphics;
import java.awt.Graphics2D;
import java.awt.Rectangle;
import java.awt.RenderingHints;
import java.security.SecureRandom;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import javax.swing.BorderFactory;
import javax.swing.Box;
import javax.swing.BoxLayout;
import javax.swing.JButton;
import javax.swing.JFrame;
import javax.swing.JLabel;
import javax.swing.JOptionPane;
import javax.swing.JPanel;
import javax.swing.SwingConstants;
import javax.swing.SwingUtilities;
import javax.swing.WindowConstants;

@SuppressWarnings({"java:S106", "java:S2184", "java:S1905"})
public class BlackjackGui extends JFrame {

    private static final String FONT_SANS = "SansSerif";
    private static final String BUST_PREFIX = "Besokallt (";
    private static final String SUIT_HEARTS = "Hearts";
    private static final String SUIT_DIAMONDS = "Diamonds";
    private static final String[] SUITS = {"Spades", SUIT_HEARTS, SUIT_DIAMONDS, "Clubs"};
    private static final String[] RANKS = {"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"};
    private static final SecureRandom PRNG = new SecureRandom();

    private final List<Card> shoe = new ArrayList<>();
    private final List<Card> xHand = new ArrayList<>();
    private final List<Card> playerHand = new ArrayList<>();
    private final List<Card> zHand = new ArrayList<>();
    private final List<Card> dealerHand = new ArrayList<>();

    private int numDecks = 1;
    private int chips = 1000;
    private int currentBet = 50;
    private boolean inRound = false;
    private boolean hideDealer = true;

    private String xStatus = "";
    private String playerStatus = "";
    private String zStatus = "";

    private JLabel subtitle;
    private JLabel lblChips;
    private JLabel lblBet;
    private JLabel lblBanner;
    private JButton btnDeck1;
    private JButton btnDeck4;
    private JPanel betPanel;
    private JPanel actionPanel;
    private JButton btnDouble;
    private TablePanel tablePanel;

    public static class Card {
        final String rank;
        final String suit;

        public Card(String rank, String suit) {
            this.rank = rank;
            this.suit = suit;
        }

        public int getValue() {
            if ("J".equals(rank) || "Q".equals(rank) || "K".equals(rank)) return 10;
            if ("A".equals(rank)) return 11;
            return Integer.parseInt(rank);
        }

        public boolean isRed() {
            return SUIT_HEARTS.equals(suit) || SUIT_DIAMONDS.equals(suit);
        }

        public String getSymbol() {
            return switch (suit) {
                case SUIT_HEARTS -> "♥";
                case SUIT_DIAMONDS -> "♦";
                case "Clubs" -> "♣";
                default -> "♠";
            };
        }
    }

    public BlackjackGui() {
        super("♠ ♥ Blackjack Casino (21) ♦ ♣");
        setDefaultCloseOperation(WindowConstants.EXIT_ON_CLOSE);
        setSize(980, 740);
        setMinimumSize(new Dimension(880, 680));
        setLocationRelativeTo(null);

        initShoe();
        buildUI();
        updateStatus();
    }

    private void initShoe() {
        shoe.clear();
        for (int d = 0; d < numDecks; d++) {
            for (String s : SUITS) {
                for (String r : RANKS) {
                    shoe.add(new Card(r, s));
                }
            }
        }
        Collections.shuffle(shoe, PRNG);
    }

    private Card drawCard() {
        int threshold = Math.max(10, numDecks * 12);
        if (shoe.size() < threshold) {
            initShoe();
        }
        return shoe.remove(shoe.size() - 1);
    }

    private int calcScore(List<Card> hand) {
        int total = 0;
        int aces = 0;
        for (Card c : hand) {
            total += c.getValue();
            if ("A".equals(c.rank)) aces++;
        }
        while (total > 21 && aces > 0) {
            total -= 10;
            aces--;
        }
        return total;
    }

    private boolean isBlackjack(List<Card> hand) {
        return hand.size() == 2 && calcScore(hand) == 21;
    }

    private void buildUI() {
        JPanel main = new JPanel(new BorderLayout());
        main.setBackground(new Color(7, 46, 26));

        JPanel header = new JPanel();
        header.setLayout(new BoxLayout(header, BoxLayout.Y_AXIS));
        header.setBackground(new Color(7, 46, 26));
        header.setBorder(BorderFactory.createEmptyBorder(10, 10, 8, 10));

        JLabel title = new JLabel("♠ BLACKJACK CASINO ♦", SwingConstants.CENTER);
        title.setAlignmentX(CENTER_ALIGNMENT);
        title.setFont(new Font(FONT_SANS, Font.BOLD, 22));
        title.setForeground(new Color(243, 229, 171));

        subtitle = new JLabel("Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • 1 pakli (52 lap)", SwingConstants.CENTER);
        subtitle.setAlignmentX(CENTER_ALIGNMENT);
        subtitle.setFont(new Font(FONT_SANS, Font.PLAIN, 12));
        subtitle.setForeground(new Color(163, 201, 168));

        JPanel deckRow = new JPanel(new FlowLayout(FlowLayout.CENTER, 10, 4));
        deckRow.setOpaque(false);
        btnDeck1 = createDeckButton("1 pakli (52 lap)", 1);
        btnDeck4 = createDeckButton("4 pakli (208 lap)", 4);
        deckRow.add(btnDeck1);
        deckRow.add(btnDeck4);

        header.add(title);
        header.add(Box.createVerticalStrut(4));
        header.add(subtitle);
        header.add(Box.createVerticalStrut(4));
        header.add(deckRow);
        main.add(header, BorderLayout.NORTH);

        tablePanel = new TablePanel();
        main.add(tablePanel, BorderLayout.CENTER);

        JPanel bottom = new JPanel();
        bottom.setLayout(new BoxLayout(bottom, BoxLayout.Y_AXIS));
        bottom.setBackground(new Color(7, 46, 26));
        bottom.setBorder(BorderFactory.createEmptyBorder(10, 20, 15, 20));

        lblBanner = new JLabel("Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!", SwingConstants.CENTER);
        lblBanner.setAlignmentX(CENTER_ALIGNMENT);
        lblBanner.setFont(new Font(FONT_SANS, Font.BOLD, 14));
        lblBanner.setForeground(Color.WHITE);
        bottom.add(lblBanner);
        bottom.add(Box.createVerticalStrut(8));

        JPanel statusBar = new JPanel(new BorderLayout());
        statusBar.setOpaque(false);

        lblChips = new JLabel("Zseton: $1000");
        lblChips.setFont(new Font(FONT_SANS, Font.BOLD, 15));
        lblChips.setForeground(new Color(129, 199, 132));

        lblBet = new JLabel("Tét: $50");
        lblBet.setFont(new Font(FONT_SANS, Font.BOLD, 15));
        lblBet.setForeground(new Color(243, 229, 171));

        statusBar.add(lblChips, BorderLayout.WEST);
        statusBar.add(lblBet, BorderLayout.EAST);
        bottom.add(statusBar);
        bottom.add(Box.createVerticalStrut(10));

        betPanel = new JPanel(new FlowLayout(FlowLayout.CENTER, 10, 0));
        betPanel.setOpaque(false);

        JButton btnSub25 = createButton("-25", new Color(55, 71, 79), Color.WHITE);
        btnSub25.addActionListener(e -> adjustBet(-25));
        JButton btnAdd25 = createButton("+25", new Color(55, 71, 79), Color.WHITE);
        btnAdd25.addActionListener(e -> adjustBet(25));
        JButton btnAdd100 = createButton("+100", new Color(55, 71, 79), Color.WHITE);
        btnAdd100.addActionListener(e -> adjustBet(100));

        JButton btnDeal = createButton("OSZTÁS", new Color(212, 175, 55), Color.BLACK);
        btnDeal.setFont(new Font(FONT_SANS, Font.BOLD, 13));
        btnDeal.setPreferredSize(new Dimension(130, 38));
        btnDeal.addActionListener(e -> startRound());

        betPanel.add(btnSub25);
        betPanel.add(btnAdd25);
        betPanel.add(btnAdd100);
        betPanel.add(btnDeal);

        actionPanel = new JPanel(new FlowLayout(FlowLayout.CENTER, 15, 0));
        actionPanel.setOpaque(false);
        actionPanel.setVisible(false);

        JButton btnHit = createButton("Lapkérés (Hit)", new Color(46, 125, 50), Color.WHITE);
        btnHit.setPreferredSize(new Dimension(145, 38));
        btnHit.addActionListener(e -> playerHit());

        JButton btnStand = createButton("Megállás (Stand)", new Color(198, 40, 40), Color.WHITE);
        btnStand.setPreferredSize(new Dimension(145, 38));
        btnStand.addActionListener(e -> playerStand());

        btnDouble = createButton("Duplázás (Double)", new Color(2, 119, 189), Color.WHITE);
        btnDouble.setPreferredSize(new Dimension(150, 38));
        btnDouble.addActionListener(e -> playerDouble());

        actionPanel.add(btnHit);
        actionPanel.add(btnStand);
        actionPanel.add(btnDouble);

        JPanel controlsContainer = new JPanel(new FlowLayout(FlowLayout.CENTER, 0, 0));
        controlsContainer.setOpaque(false);
        controlsContainer.add(betPanel);
        controlsContainer.add(actionPanel);
        bottom.add(controlsContainer);

        main.add(bottom, BorderLayout.SOUTH);
        setContentPane(main);
    }

    private JButton createDeckButton(String label, int decks) {
        JButton btn = new JButton(label);
        btn.setFont(new Font(FONT_SANS, Font.BOLD, 12));
        btn.setFocusPainted(false);
        btn.setCursor(new Cursor(Cursor.HAND_CURSOR));
        btn.addActionListener(e -> setDecks(decks));
        return btn;
    }

    private JButton createButton(String text, Color bg, Color fg) {
        JButton btn = new JButton(text);
        btn.setFont(new Font(FONT_SANS, Font.BOLD, 12));
        btn.setBackground(bg);
        btn.setForeground(fg);
        btn.setFocusPainted(false);
        btn.setCursor(new Cursor(Cursor.HAND_CURSOR));
        btn.setPreferredSize(new Dimension(75, 36));
        return btn;
    }

    private void setDecks(int decks) {
        if (inRound) return;
        numDecks = decks;
        initShoe();
        lblBanner.setText("Pakliméret beállítva: " + decks + " pakli (" + (decks * 52) + " lap).");
        lblBanner.setForeground(Color.WHITE);
        updateStatus();
    }

    private void adjustBet(int delta) {
        if (inRound) return;
        int next = currentBet + delta;
        if (next < 10) next = 10;
        if (next > chips) next = Math.max(10, chips);
        currentBet = next;
        updateStatus();
    }

    private void updateStatus() {
        lblChips.setText("Zseton: $" + chips);
        lblBet.setText("Tét: $" + currentBet);
        subtitle.setText("Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • "
                + numDecks + " pakli (" + (numDecks * 52) + " lap)");

        btnDeck1.setBackground(numDecks == 1 ? new Color(212, 175, 55) : new Color(27, 77, 50));
        btnDeck1.setForeground(numDecks == 1 ? Color.BLACK : Color.WHITE);
        btnDeck4.setBackground(numDecks == 4 ? new Color(212, 175, 55) : new Color(27, 77, 50));
        btnDeck4.setForeground(numDecks == 4 ? Color.BLACK : Color.WHITE);
        btnDeck1.setEnabled(!inRound);
        btnDeck4.setEnabled(!inRound);
    }

    private static boolean shouldBotHit(int score, int dealerUpcardVal) {
        return score < 12 || (score <= 16 && dealerUpcardVal >= 7);
    }

    private void botPlay(List<Card> hand, int dealerUpcardVal) {
        while (shouldBotHit(calcScore(hand), dealerUpcardVal)) {
            hand.add(drawCard());
        }
    }

    private String evalBotSeat(List<Card> hand, int dScore, boolean dBust, boolean dBj) {
        int score = calcScore(hand);
        boolean bj = isBlackjack(hand);
        if (score > 21) return BUST_PREFIX + score + ") - Vesztett";
        if (bj && dBj) return "Blackjack Push!";
        if (bj) return "★ Blackjack Nyert! ★";
        if (dBj) return "Osztó BJ - Vesztett";
        if (dBust || score > dScore) return "Nyert (" + score + " vs " + dScore + ")";
        if (dScore > score) return "Vesztett (" + score + " vs " + dScore + ")";
        return "Döntetlen (" + score + ")";
    }

    private void startRound() {
        if (chips < 10) {
            int res = JOptionPane.showConfirmDialog(
                this,
                "A zsetonjaid elfogytak! Szeretnél újratölteni $1000-t?",
                "Zseton feltöltés",
                JOptionPane.YES_NO_OPTION
            );
            if (res == JOptionPane.YES_OPTION) {
                chips = 1000;
            } else {
                dispose();
                return;
            }
        }

        if (currentBet > chips) currentBet = chips;
        chips -= currentBet;

        inRound = true;
        hideDealer = true;
        xHand.clear();
        playerHand.clear();
        zHand.clear();
        dealerHand.clear();

        for (int i = 0; i < 2; i++) {
            xHand.add(drawCard());
            playerHand.add(drawCard());
            zHand.add(drawCard());
            dealerHand.add(drawCard());
        }

        botPlay(xHand, dealerHand.get(0).getValue());
        int xSc = calcScore(xHand);
        xStatus = (xSc > 21) ? BUST_PREFIX + xSc + ")" : "Megállt (" + xSc + ")";
        playerStatus = "Te lépsz!";
        zStatus = "Várakozik...";

        updateStatus();
        betPanel.setVisible(false);
        actionPanel.setVisible(true);
        btnDouble.setEnabled(chips >= currentBet && playerHand.size() == 2);

        lblBanner.setText("Te következel! Hit, Stand vagy Double?");
        lblBanner.setForeground(Color.WHITE);
        tablePanel.repaint();

        if (isBlackjack(playerHand) || isBlackjack(dealerHand)) {
            endRound();
        }
    }

    private void playerHit() {
        if (!inRound) return;
        playerHand.add(drawCard());
        btnDouble.setEnabled(false);
        tablePanel.repaint();

        int score = calcScore(playerHand);
        if (score >= 21) {
            endRound();
        }
    }

    private void playerDouble() {
        if (!inRound || playerHand.size() != 2 || chips < currentBet) return;
        chips -= currentBet;
        currentBet *= 2;
        updateStatus();

        playerHand.add(drawCard());
        tablePanel.repaint();
        endRound();
    }

    private void playerStand() {
        if (!inRound) return;
        endRound();
    }

    private void endRound() {
        inRound = false;
        hideDealer = false;

        botPlay(zHand, dealerHand.get(0).getValue());

        int pScore = calcScore(playerHand);
        if (calcScore(xHand) <= 21 || pScore <= 21 || calcScore(zHand) <= 21) {
            while (calcScore(dealerHand) < 17) {
                dealerHand.add(drawCard());
            }
        }

        int dScore = calcScore(dealerHand);
        boolean dBust = dScore > 21;
        boolean dBj = isBlackjack(dealerHand);

        xStatus = evalBotSeat(xHand, dScore, dBust, dBj);
        zStatus = evalBotSeat(zHand, dScore, dBust, dBj);

        boolean pBj = isBlackjack(playerHand);

        if (pScore > 21) {
            lblBanner.setText("Besokalltál (" + pScore + ")! Vesztettél: -$" + currentBet + ".");
            lblBanner.setForeground(new Color(239, 83, 80));
            playerStatus = BUST_PREFIX + pScore + ") - Vesztett";
        } else if (pBj && dBj) {
            lblBanner.setText("Mindkét félnek Blackjackje van! Döntetlen (Push)!");
            lblBanner.setForeground(new Color(255, 202, 40));
            chips += currentBet;
            playerStatus = "Blackjack Push";
        } else if (pBj) {
            int profit = (int) (currentBet * 1.5);
            lblBanner.setText("★ BLACKJACK! ★ Nyertél: +$" + profit + "!");
            lblBanner.setForeground(new Color(102, 187, 106));
            chips += currentBet + profit;
            playerStatus = "★ BLACKJACK Nyert (3:2) ★";
        } else if (dBj) {
            lblBanner.setText("Az osztónak Blackjackje van! Vesztettél: -$" + currentBet + ".");
            lblBanner.setForeground(new Color(239, 83, 80));
            playerStatus = "Osztó BJ - Vesztett";
        } else if (dBust) {
            lblBanner.setText("Az osztó besokallt (" + dScore + ")! Nyertél: +$" + currentBet + "!");
            lblBanner.setForeground(new Color(102, 187, 106));
            chips += currentBet * 2;
            playerStatus = "Nyert! Osztó besokallt";
        } else if (pScore > dScore) {
            lblBanner.setText("Nyertél (" + pScore + " vs " + dScore + ")! Nyeremény: +$" + currentBet + "!");
            lblBanner.setForeground(new Color(102, 187, 106));
            chips += currentBet * 2;
            playerStatus = "Nyert (" + pScore + " vs " + dScore + ")";
        } else if (dScore > pScore) {
            lblBanner.setText("Az osztó nyert (" + dScore + " vs " + pScore + ")! Vesztettél: -$" + currentBet + ".");
            lblBanner.setForeground(new Color(239, 83, 80));
            playerStatus = "Vesztett (" + pScore + " vs " + dScore + ")";
        } else {
            lblBanner.setText("Döntetlen (Push, " + pScore + " pont)! Tét visszajár.");
            lblBanner.setForeground(new Color(255, 202, 40));
            chips += currentBet;
            playerStatus = "Döntetlen Push (" + pScore + ")";
        }

        updateStatus();
        actionPanel.setVisible(false);
        betPanel.setVisible(true);
        tablePanel.repaint();
    }

    private class TablePanel extends JPanel {
        public TablePanel() {
            setBackground(new Color(13, 74, 43));
            setBorder(BorderFactory.createLineBorder(new Color(212, 175, 55), 2));
        }

        @Override
        @SuppressWarnings("java:S2184")
        protected void paintComponent(Graphics g) {
            super.paintComponent(g);
            Graphics2D g2 = (Graphics2D) g;
            g2.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
            g2.setRenderingHint(RenderingHints.KEY_TEXT_ANTIALIASING, RenderingHints.VALUE_TEXT_ANTIALIAS_ON);

            int w = getWidth();
            int h = getHeight();

            GradientPaint gp = new GradientPaint(0.0f, 0.0f, new Color(13, 74, 43), 0.0f, (float) h, new Color(7, 46, 26));
            g2.setPaint(gp);
            g2.fillRect(0, 0, w, h);

            String dScore = "?";
            if (!hideDealer && !dealerHand.isEmpty()) {
                dScore = String.valueOf(calcScore(dealerHand));
            } else if (!dealerHand.isEmpty()) {
                dScore = String.valueOf(dealerHand.get(0).getValue());
            }

            g2.setFont(new Font(FONT_SANS, Font.BOLD, 14));
            g2.setColor(new Color(243, 229, 171));
            g2.drawString("Osztó keze (" + dScore + " pont):", 30, 28);

            for (int i = 0; i < dealerHand.size(); i++) {
                paintCard(g2, 30 + i * 78, 38, dealerHand.get(i), i == 1 && hideDealer);
            }

            int colW = (w - 60) / 3;
            int seatY = 165;
            int seatH = h - seatY - 18;
            drawSeatBox(g2, new Rectangle(16, seatY, colW, seatH), false, "X (Gép)", xHand, xStatus);
            drawSeatBox(g2, new Rectangle(30 + colW, seatY, colW, seatH), true, "Játékos (Te)", playerHand, playerStatus);
            drawSeatBox(g2, new Rectangle(44 + colW * 2, seatY, colW, seatH), false, "Z (Gép)", zHand, zStatus);
        }

        private void drawSeatBox(Graphics2D g2, Rectangle bounds, boolean isGold,
                                 String title, List<Card> hand, String status) {
            if (isGold) {
                g2.setColor(new Color(212, 175, 55, 22));
                g2.fillRoundRect(bounds.x, bounds.y, bounds.width, bounds.height, 10, 10);
                g2.setColor(new Color(212, 175, 55));
            } else {
                g2.setColor(new Color(0, 0, 0, 55));
                g2.fillRoundRect(bounds.x, bounds.y, bounds.width, bounds.height, 10, 10);
                g2.setColor(new Color(46, 89, 63));
            }
            g2.drawRoundRect(bounds.x, bounds.y, bounds.width, bounds.height, 10, 10);

            g2.setFont(new Font(FONT_SANS, Font.BOLD, 13));
            g2.setColor(new Color(243, 229, 171));
            g2.drawString(title + ": " + calcScore(hand) + " pont", bounds.x + 12, bounds.y + 22);

            int step = hand.size() > 3 ? 42 : 58;
            for (int i = 0; i < hand.size(); i++) {
                paintCard(g2, bounds.x + 12 + i * step, bounds.y + 35, hand.get(i), false);
            }

            if (status != null && !status.isEmpty()) {
                g2.setFont(new Font(FONT_SANS, Font.BOLD, 12));
                g2.setColor(new Color(129, 212, 250));
                g2.drawString(status, bounds.x + 12, bounds.y + bounds.height - 12);
            }
        }

        private void paintCard(Graphics2D g2, int x, int y, Card card, boolean hidden) {
            int cardW = 68;
            int cardH = 98;

            g2.setColor(new Color(0, 0, 0, 90));
            g2.fillRoundRect(x + 2, y + 2, cardW, cardH, 8, 8);

            if (hidden) {
                g2.setColor(new Color(26, 37, 58));
                g2.fillRoundRect(x, y, cardW, cardH, 8, 8);
                g2.setColor(Color.WHITE);
                g2.drawRoundRect(x, y, cardW, cardH, 8, 8);
                g2.setColor(new Color(74, 96, 122));
                g2.setFont(new Font("Serif", Font.BOLD, 28));
                FontMetrics fm = g2.getFontMetrics();
                int tx = x + (cardW - fm.stringWidth("♠")) / 2;
                int ty = y + (cardH - fm.getHeight()) / 2 + fm.getAscent();
                g2.drawString("♠", tx, ty);
                return;
            }

            g2.setColor(Color.WHITE);
            g2.fillRoundRect(x, y, cardW, cardH, 8, 8);
            g2.setColor(new Color(176, 190, 197));
            g2.drawRoundRect(x, y, cardW, cardH, 8, 8);

            g2.setColor(card.isRed() ? new Color(211, 47, 47) : new Color(33, 33, 33));
            g2.setFont(new Font(FONT_SANS, Font.BOLD, 11));
            g2.drawString(card.rank + card.getSymbol(), x + 6, y + 16);

            g2.setFont(new Font("Serif", Font.PLAIN, 28));
            FontMetrics fm = g2.getFontMetrics();
            int cx = x + (cardW - fm.stringWidth(card.getSymbol())) / 2;
            int cy = y + (cardH - fm.getHeight()) / 2 + fm.getAscent();
            g2.drawString(card.getSymbol(), cx, cy);

            g2.setFont(new Font(FONT_SANS, Font.BOLD, 11));
            FontMetrics rFm = g2.getFontMetrics();
            g2.drawString(card.rank, x + cardW - rFm.stringWidth(card.rank) - 6, y + cardH - 7);
        }
    }

    public static void main(String[] args) {
        SwingUtilities.invokeLater(() -> {
            BlackjackGui frame = new BlackjackGui();
            frame.setVisible(true);
        });
    }
}
