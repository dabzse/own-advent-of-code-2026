package blackjack;  // sonarqube(java:S1220)

/**
 * Blackjack (21) - Java CLI Implementation
 * Casino Multi-Player Table:
 * - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 */

import java.util.*;

@SuppressWarnings("java:S106")
public class Blackjack {

    public static class Colors {
        private Colors() {}

        public static final String RESET   = "\033[0m";
        public static final String BOLD    = "\033[1m";
        public static final String DIM     = "\033[2m";
        public static final String RED     = "\033[31m";
        public static final String GREEN   = "\033[32m";
        public static final String YELLOW  = "\033[33m";
        public static final String BLUE    = "\033[34m";
        public static final String MAGENTA = "\033[35m";
        public static final String CYAN    = "\033[36m";
        public static final String WHITE   = "\033[37m";
        public static final String GRAY    = "\033[90m";
    }

    public static class Card {
        public static final String SPADES   = "Spades";
        public static final String HEARTS   = "Hearts";
        public static final String DIAMONDS = "Diamonds";
        public static final String CLUBS    = "Clubs";

        private final String rank;
        private final String suit;

        public Card(String rank, String suit) {
            this.rank = rank;
            this.suit = suit;
        }

        public String getRank() { return rank; }
        public String getSuit() { return suit; }

        public int getValue() {
            if (rank.equals("J") || rank.equals("Q") || rank.equals("K")) return 10;
            if (rank.equals("A")) return 11;
            return Integer.parseInt(rank);
        }

        public String getSymbol() {
            return switch (suit) {
                case SPADES -> "♠";
                case HEARTS -> "♥";
                case DIAMONDS -> "♦";
                case CLUBS -> "♣";
                default -> "?";
            };
        }

        public String getColor() {
            if (suit.equals(HEARTS) || suit.equals(DIAMONDS)) return Colors.RED;
            return Colors.WHITE;
        }

        @Override
        public String toString() { return rank + getSymbol(); }
    }

    public static class Deck {
        private final List<Card> cards = new ArrayList<>();
        private int numDecks;

        public Deck(int numDecks) {
            this.numDecks = numDecks;
            reset();
        }

        public void setNumDecks(int numDecks) {
            this.numDecks = numDecks;
            reset();
        }

        public void reset() {
            cards.clear();
            String[] suits = {Card.SPADES, Card.HEARTS, Card.DIAMONDS, Card.CLUBS};
            String[] ranks = {"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"};

            for (int d = 0; d < numDecks; d++) {
                for (String suit : suits) {
                    for (String rank : ranks) {
                        cards.add(new Card(rank, suit));
                    }
                }
            }
            Collections.shuffle(cards);
        }

        public Card draw() {
            int threshold = Math.max(10, numDecks * 12);
            if (cards.size() < threshold) {
                reset();
            }
            return cards.remove(cards.size() - 1);
        }
    }

    public static class Hand {
        private final List<Card> cards = new ArrayList<>();

        public void addCard(Card card) { cards.add(card); }
        public void clear() { cards.clear(); }
        public List<Card> getCards() { return cards; }

        public int getScore() {
            int total = 0;
            int aces = 0;
            for (Card c : cards) {
                total += c.getValue();
                if (c.getRank().equals("A")) aces++;
            }
            while (total > 21 && aces > 0) {
                total -= 10;
                aces--;
            }
            return total;
        }

        public boolean isBlackjack() { return cards.size() == 2 && getScore() == 21; }
        public boolean isBusted() { return getScore() > 21; }
    }

    private static final String PONT_SUFFIX = " pont";
    private int chips;
    private final Deck deck;
    private final Hand xHand = new Hand();
    private final Hand playerHand = new Hand();
    private final Hand zHand = new Hand();
    private final Hand dealerHand = new Hand();
    private int currentBet = 0;
    private final Scanner scanner = new Scanner(System.in);

    public Blackjack(int startingChips) {
        this.chips = startingChips;
        this.deck = new Deck(1);
    }

    private String renderCards(List<Card> cards, boolean hideSecond) {
        if (cards.isEmpty()) return "";

        StringBuilder[] lines = new StringBuilder[5];
        for (int i = 0; i < 5; i++) lines[i] = new StringBuilder();

        for (int i = 0; i < cards.size(); i++) {
            if (i == 1 && hideSecond) {
                lines[0].append(Colors.GRAY).append("┌─────┐").append(Colors.RESET).append(" ");
                lines[1].append(Colors.GRAY).append("│░░░░░│").append(Colors.RESET).append(" ");
                lines[2].append(Colors.GRAY).append("│░ ? ░│").append(Colors.RESET).append(" ");
                lines[3].append(Colors.GRAY).append("│░░░░░│").append(Colors.RESET).append(" ");
                lines[4].append(Colors.GRAY).append("└─────┘").append(Colors.RESET).append(" ");
            } else {
                Card c = cards.get(i);
                String col = c.getColor();
                String r = c.getRank();
                String s = c.getSymbol();
                String rLeft = String.format("%-2s", r);
                String rRight = String.format("%2s", r);

                lines[0].append(Colors.WHITE).append("┌─────┐").append(Colors.RESET).append(" ");
                lines[1].append(Colors.WHITE).append("│").append(col).append(rLeft).append("   ").append(Colors.WHITE).append("│").append(Colors.RESET).append(" ");
                lines[2].append(Colors.WHITE).append("│  ").append(col).append(s).append(Colors.WHITE).append("  │").append(Colors.RESET).append(" ");
                lines[3].append(Colors.WHITE).append("│   ").append(col).append(rRight).append(Colors.WHITE).append("│").append(Colors.RESET).append(" ");
                lines[4].append(Colors.WHITE).append("└─────┘").append(Colors.RESET).append(" ");
            }
        }
        StringBuilder out = new StringBuilder();
        for (StringBuilder sb : lines) out.append(sb).append("\n");
        return out.toString();
    }

    private void printBanner() {
        System.out.println(Colors.CYAN + Colors.BOLD);
        System.out.println("╔═════════════════════════════════════════════════════════════╗");
        System.out.println("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║");
        System.out.println("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║");
        System.out.println("║               Blackjack kifizetés aránya: 3:2               ║");
        System.out.println("╚═════════════════════════════════════════════════════════════╝");
        System.out.println(Colors.RESET);
    }

    private void selectDecks() {
        System.out.print("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ");
        String raw = scanner.hasNextLine() ? scanner.nextLine().trim() : "1";
        int numDecks = "4".equals(raw) ? 4 : 1;
        deck.setNumDecks(numDecks);
        System.out.printf("%sKiválasztva: %d pakli (%d lap).%s%n", Colors.GREEN, numDecks, numDecks * 52, Colors.RESET);
    }

    private void showTable(boolean hideDealer) {
        System.out.println("\n" + "═".repeat(65));
        if (hideDealer) {
            System.out.println(Colors.BOLD + "Osztó (Dealer) keze:" + Colors.RESET + " [1 rejtett lap]");
            System.out.print(renderCards(dealerHand.getCards(), true));
            if (!dealerHand.getCards().isEmpty()) {
                Card v = dealerHand.getCards().get(0);
                System.out.printf("%sLátható lap: %s%s (%d pont)%s%n", Colors.DIM, v.getRank(), v.getSymbol(), v.getValue(), Colors.RESET);
            }
        } else {
            System.out.println(Colors.BOLD + "Osztó (Dealer) keze:" + Colors.RESET + " " + Colors.YELLOW + dealerHand.getScore() + PONT_SUFFIX + Colors.RESET);
            System.out.print(renderCards(dealerHand.getCards(), false));
        }

        System.out.println("-".repeat(65));
        System.out.println(Colors.BOLD + "X (Gép):" + Colors.RESET + " " + Colors.YELLOW + xHand.getScore() + PONT_SUFFIX + Colors.RESET);
        System.out.print(renderCards(xHand.getCards(), false));

        System.out.println("-".repeat(65));
        System.out.printf("%sJátékos (Te) keze:%s %s%d pont%s  |  %sTét: $%d%s%n",
                Colors.BOLD, Colors.RESET, Colors.YELLOW, playerHand.getScore(), Colors.RESET, Colors.GREEN, currentBet, Colors.RESET);
        System.out.print(renderCards(playerHand.getCards(), false));

        System.out.println("-".repeat(65));
        System.out.println(Colors.BOLD + "Z (Gép):" + Colors.RESET + " " + Colors.YELLOW + zHand.getScore() + PONT_SUFFIX + Colors.RESET);
        System.out.print(renderCards(zHand.getCards(), false));
        System.out.println("═".repeat(65));
    }

    private boolean checkRebuy() {
        if (chips < 10) {
            System.out.println("\n" + Colors.RED + Colors.BOLD + "Elfogyott a zsetonod!" + Colors.RESET);
            System.out.print("Szeretnél újratölteni $1000-t? (i/n) [i]: ");
            String rebuy = scanner.hasNextLine() ? scanner.nextLine().trim().toLowerCase() : "n";
            if (rebuy.isEmpty() || rebuy.equals("i") || rebuy.equals("y") || rebuy.equals("igen") || rebuy.equals("yes")) {
                chips = 1000;
                System.out.println(Colors.GREEN + "Egyenleg feltöltve: $1000!" + Colors.RESET);
                return true;
            }
            return false;
        }
        return true;
    }

    private boolean placeBet() {
        System.out.println("\n" + Colors.BOLD + "Egyenleged (Chips): " + Colors.GREEN + "$" + chips + Colors.RESET);
        while (true) {
            System.out.printf("Add meg a téted (10 - %d, vagy 'q' kilépéshez) [alapértelmezett: 50]: ", chips);
            if (!scanner.hasNextLine()) return false;
            String raw = scanner.nextLine().trim();
            if (raw.equalsIgnoreCase("q")) return false;
            if (raw.isEmpty()) {
                currentBet = Math.min(50, chips);
                chips -= currentBet;
                return true;
            }
            int bet;
            try {
                bet = Integer.parseInt(raw);
            } catch (NumberFormatException e) {
                System.out.println(Colors.RED + "Kérlek érvényes egész számot adj meg!" + Colors.RESET);
                continue;
            }
            if (bet < 10) {
                System.out.println(Colors.RED + "A minimális tét $10!" + Colors.RESET);
            } else if (bet > chips) {
                System.out.println(Colors.RED + "Nincs elegendő zsetonod! Maximális tét: $" + chips + Colors.RESET);
            } else {
                currentBet = bet;
                chips -= bet;
                return true;
            }
        }
    }

    private static boolean shouldBotHit(int score, int dealerUpcardVal) {
        return score < 12 || (score <= 16 && dealerUpcardVal >= 7);
    }

    private void botPlay(String name, Hand hand, int dealerUpcardVal) {
        System.out.printf("%n%s--- %s (Gép) köre ---%s%n", Colors.YELLOW, name, Colors.RESET);
        while (shouldBotHit(hand.getScore(), dealerUpcardVal)) {
            try { Thread.sleep(500); } catch (InterruptedException ignored) { Thread.currentThread().interrupt(); }
            Card card = deck.draw();
            hand.addCard(card);
            System.out.printf("%s lapot húz: %s%s%s (Összesen: %d pont)%n", name, card.getColor(), card, Colors.RESET, hand.getScore());
        }
        if (hand.isBusted()) {
            System.out.printf("%s%s besokallt (%d pont)!%s%n", Colors.RED, name, hand.getScore(), Colors.RESET);
        } else {
            System.out.printf("%s%s megáll (%d pontnál).%s%n", Colors.DIM, name, hand.getScore(), Colors.RESET);
        }
    }

    private String buildTurnPrompt(boolean canDouble) {
        List<String> options = new ArrayList<>();
        options.add("(H) Lapkérés [Hit]");
        options.add("(S) Megállás [Stand]");
        if (canDouble) {
            options.add("(D) Duplázás [Double Down]");
        }
        return "\nMit lépsz? [" + String.join("/", options) + "]: ";
    }

    private boolean continueAfterHit() {
        Card card = deck.draw();
        playerHand.addCard(card);
        System.out.println("\nHúzott lapod: " + card.getColor() + card + Colors.RESET);
        showTable(true);
        if (playerHand.isBusted()) {
            System.out.printf("%n%s%sBesokalltál (Bust)! Pontszám: %d. Vesztettél: -$%d%s%n",
                    Colors.RED, Colors.BOLD, playerHand.getScore(), currentBet, Colors.RESET);
            return false;
        }
        if (playerHand.getScore() == 21) {
            System.out.println(Colors.GREEN + "Elérted a 21-et! Automatikus megállás." + Colors.RESET);
            return false;
        }
        return true;
    }

    private void executeDouble() {
        chips -= currentBet;
        currentBet *= 2;
        System.out.printf("%n%sTét megduplázva! Új téted: $%d%s%n", Colors.YELLOW, currentBet, Colors.RESET);
        Card card = deck.draw();
        playerHand.addCard(card);
        System.out.println("Húzott lapod: " + card.getColor() + card + Colors.RESET);
        showTable(true);
        if (playerHand.isBusted()) {
            System.out.printf("%n%s%sBesokalltál a duplázás után! Pontszám: %d. Vesztettél: -$%d%s%n",
                    Colors.RED, Colors.BOLD, playerHand.getScore(), currentBet, Colors.RESET);
        }
    }

    private boolean playerTurn() {
        boolean canDouble = (chips >= currentBet) && (playerHand.getCards().size() == 2);
        boolean playing = true;
        boolean busted = false;

        while (playing) {
            System.out.print(buildTurnPrompt(canDouble));
            if (!scanner.hasNextLine()) {
                return false;
            }
            String action = scanner.nextLine().trim().toLowerCase();
            switch (action) {
                case "h":
                case "hit":
                    canDouble = false;
                    playing = continueAfterHit();
                    busted = playerHand.isBusted();
                    break;
                case "s":
                case "stand":
                    playing = false;
                    break;
                case "d":
                case "double":
                    if (canDouble) {
                        executeDouble();
                        busted = playerHand.isBusted();
                        playing = false;
                    } else {
                        System.out.println(Colors.RED + "Érvénytelen választás!" + Colors.RESET);
                    }
                    break;
                default:
                    System.out.println(Colors.RED + "Érvénytelen választás!" + Colors.RESET);
                    break;
            }
        }
        return busted;
    }

    private void dealerTurn() {
        System.out.println("\n" + Colors.CYAN + Colors.BOLD + "Az osztó következik..." + Colors.RESET);
        showTable(false);
        while (dealerHand.getScore() < 17) {
            try { Thread.sleep(600); } catch (InterruptedException ignored) { Thread.currentThread().interrupt(); }
            Card card = deck.draw();
            dealerHand.addCard(card);
            System.out.println("Az osztó húz egy lapot: " + card.getColor() + card + Colors.RESET);
            showTable(false);
        }
    }

    private static final class SeatOutcome {
        final String message;
        final int payout;

        SeatOutcome(String message, int payout) {
            this.message = message;
            this.payout = payout;
        }
    }

    private SeatOutcome computeSeatOutcome(int score, boolean busted, boolean bj, int dScore, boolean dBust, boolean dBj) {
        if (busted) {
            return new SeatOutcome(String.format("%sBesokallt (%d pont) - Vesztett%s", Colors.RED, score, Colors.RESET), 0);
        }
        if (bj && dBj) {
            return new SeatOutcome(Colors.YELLOW + "Mindkét félnek Blackjackje van! Döntetlen (Push)!" + Colors.RESET, currentBet);
        }
        if (bj) {
            int profit = (int) (currentBet * 1.5);
            return new SeatOutcome(Colors.GREEN + Colors.BOLD + "★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!" + Colors.RESET, currentBet + profit);
        }
        if (dBj) {
            return new SeatOutcome(Colors.RED + "Az osztónak Blackjackje van - Vesztett." + Colors.RESET, 0);
        }
        if (dBust) {
            return new SeatOutcome(String.format("%sNyert! Az osztó besokallt (%d vs %d).%s", Colors.GREEN, score, dScore, Colors.RESET), currentBet * 2);
        }
        if (score > dScore) {
            return new SeatOutcome(String.format("%sNyert! (%d vs %d).%s", Colors.GREEN, score, dScore, Colors.RESET), currentBet * 2);
        }
        if (dScore > score) {
            return new SeatOutcome(String.format("%sVesztett (%d vs %d).%s", Colors.RED, score, dScore, Colors.RESET), 0);
        }
        return new SeatOutcome(String.format("%sDöntetlen (Push, %d pont egyenlő).%s", Colors.YELLOW, score, Colors.RESET), currentBet);
    }

    private void printSeatResult(String name, Hand hand, int dScore, boolean dBust, boolean dBj, boolean isHuman) {
        SeatOutcome outcome = computeSeatOutcome(
                hand.getScore(),
                hand.isBusted(),
                hand.isBlackjack(),
                dScore,
                dBust,
                dBj
        );
        System.out.printf("%s: %s%n", name, outcome.message);
        if (isHuman) {
            chips += outcome.payout;
        }
    }

    private void evaluateRound() {
        int dScore = dealerHand.getScore();
        boolean dBust = dealerHand.isBusted();
        boolean dBj = dealerHand.isBlackjack();

        System.out.println("\n" + "═".repeat(25) + " ASZTAL EREDMÉNYEK " + "═".repeat(25));
        printSeatResult("X (Gép)", xHand, dScore, dBust, dBj, false);
        printSeatResult("Játékos (Te)", playerHand, dScore, dBust, dBj, true);
        printSeatResult("Z (Gép)", zHand, dScore, dBust, dBj, false);
    }

    public boolean playRound() {
        if (!checkRebuy() || !placeBet()) return false;

        xHand.clear();
        playerHand.clear();
        zHand.clear();
        dealerHand.clear();

        for (int i = 0; i < 2; i++) {
            xHand.addCard(deck.draw());
            playerHand.addCard(deck.draw());
            zHand.addCard(deck.draw());
            dealerHand.addCard(deck.draw());
        }

        showTable(true);
        int dealerUpcardVal = dealerHand.getCards().get(0).getValue();

        botPlay("X", xHand, dealerUpcardVal);
        boolean playerBusted = playerTurn();
        botPlay("Z", zHand, dealerUpcardVal);

        if (!xHand.isBusted() || !playerBusted || !zHand.isBusted()) {
            dealerTurn();
        } else {
            showTable(false);
        }

        evaluateRound();
        return true;
    }

    public void start() {
        printBanner();
        selectDecks();
        boolean keepPlaying = true;
        while (keepPlaying && playRound()) {
            System.out.println("\n" + Colors.BOLD + "Jelenlegi egyenleged: " + Colors.GREEN + "$" + chips + Colors.RESET);
            System.out.print("\nSzeretnél még egy kört játszani? (i/n) [i]: ");
            if (!scanner.hasNextLine()) {
                keepPlaying = false;
            } else {
                String ans = scanner.nextLine().trim().toLowerCase();
                keepPlaying = !(ans.equals("n") || ans.equals("nem") || ans.equals("no") || ans.equals("q"));
            }
        }
        System.out.printf("%n%sKöszönjük a játékot! Végső egyenleged: $%d. Viszlát!%s%n%n", Colors.CYAN, chips, Colors.RESET);
    }

    public static void main(String[] args) {
        new Blackjack(1000).start();
    }
}
