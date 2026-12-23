/**
 * Blackjack (21) - C++ CLI Implementation
 * Modern C++20
 * Casino Multi-Player Table:
 * - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 * - ANSI card graphics & bankroll management
 */

#include <algorithm>
#include <chrono>
#include <iostream>
#include <random>
#include <string>
#include <thread>
#include <vector>

namespace Colors {
    const std::string RESET   = "\033[0m";
    const std::string BOLD    = "\033[1m";
    const std::string DIM     = "\033[2m";
    const std::string RED     = "\033[31m";
    const std::string GREEN   = "\033[32m";
    const std::string YELLOW  = "\033[33m";
    const std::string BLUE    = "\033[34m";
    const std::string MAGENTA = "\033[35m";
    const std::string CYAN    = "\033[36m";
    const std::string WHITE   = "\033[37m";
    const std::string GRAY    = "\033[90m";
}

struct Card {
    std::string rank;
    std::string suit;

    int getValue() const {
        if (rank == "J" || rank == "Q" || rank == "K") return 10;
        if (rank == "A") return 11;
        return std::stoi(rank);
    }

    std::string getSymbol() const {
        if (suit == "Spades") return "♠";
        if (suit == "Hearts") return "♥";
        if (suit == "Diamonds") return "♦";
        if (suit == "Clubs") return "♣";
        return "?";
    }

    std::string getColor() const {
        if (suit == "Hearts" || suit == "Diamonds") return Colors::RED;
        return Colors::WHITE;
    }

    std::string toString() const {
        return rank + getSymbol();
    }
};

class Deck {
private:
    std::vector<Card> cards;
    int numDecks;
    std::mt19937 rng;

public:
    explicit Deck(int decks = 1) : numDecks(decks), rng(std::random_device{}()) {
        reset(decks);
    }

    void reset(int decks) {
        numDecks = decks;
        cards.clear();
        static const std::string suits[] = {"Spades", "Hearts", "Diamonds", "Clubs"};
        static const std::string ranks[] = {"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"};

        for (int d = 0; d < numDecks; ++d) {
            for (const auto& suit : suits) {
                for (const auto& rank : ranks) {
                    cards.push_back(Card{rank, suit});
                }
            }
        }
        std::shuffle(cards.begin(), cards.end(), rng);
    }

    Card draw() {
        size_t threshold = static_cast<size_t>(std::max(10, numDecks * 12));
        if (cards.size() < threshold) {
            reset(numDecks);
        }
        Card c = cards.back();
        cards.pop_back();
        return c;
    }
};

class Hand {
private:
    std::vector<Card> cards;

public:
    void addCard(const Card& c) { cards.push_back(c); }
    void clear() { cards.clear(); }
    const std::vector<Card>& getCards() const { return cards; }

    int getScore() const {
        int total = 0;
        int aces = 0;
        for (const auto& c : cards) {
            total += c.getValue();
            if (c.rank == "A") ++aces;
        }
        while (total > 21 && aces > 0) {
            total -= 10;
            --aces;
        }
        return total;
    }

    bool isBlackjack() const { return cards.size() == 2 && getScore() == 21; }
    bool isBusted() const { return getScore() > 21; }
};

static std::string trim(const std::string& s) {
    auto start = s.find_first_not_of(" \t\r\n");
    if (start == std::string::npos) return "";
    auto end = s.find_last_not_of(" \t\r\n");
    return s.substr(start, end - start + 1);
}

static std::string toLower(std::string s) {
    std::transform(s.begin(), s.end(), s.begin(), [](unsigned char c) { return static_cast<char>(std::tolower(c)); });
    return s;
}

class BlackjackGame {
private:
    int chips;
    Deck deck;
    Hand xHand;
    Hand playerHand;
    Hand zHand;
    Hand dealerHand;
    int currentBet = 0;

    static std::string renderCards(const std::vector<Card>& cards, bool hideSecond = false) {
        if (cards.empty()) return "";
        std::string lines[5];
        for (size_t i = 0; i < cards.size(); ++i) {
            if (i == 1 && hideSecond) {
                lines[0] += Colors::GRAY + "┌─────┐" + Colors::RESET + " ";
                lines[1] += Colors::GRAY + "│░░░░░│" + Colors::RESET + " ";
                lines[2] += Colors::GRAY + "│░ ? ░│" + Colors::RESET + " ";
                lines[3] += Colors::GRAY + "│░░░░░│" + Colors::RESET + " ";
                lines[4] += Colors::GRAY + "└─────┘" + Colors::RESET + " ";
            } else {
                const auto& c = cards[i];
                std::string col = c.getColor();
                std::string s = c.getSymbol();
                std::string rLeft = (c.rank.size() == 1) ? c.rank + " " : c.rank;
                std::string rRight = (c.rank.size() == 1) ? " " + c.rank : c.rank;

                lines[0] += Colors::WHITE + "┌─────┐" + Colors::RESET + " ";
                lines[1] += Colors::WHITE + "│" + col + rLeft + "   " + Colors::WHITE + "│" + Colors::RESET + " ";
                lines[2] += Colors::WHITE + "│  " + col + s + Colors::WHITE + "  │" + Colors::RESET + " ";
                lines[3] += Colors::WHITE + "│   " + col + rRight + Colors::WHITE + "│" + Colors::RESET + " ";
                lines[4] += Colors::WHITE + "└─────┘" + Colors::RESET + " ";
            }
        }
        return lines[0] + "\n" + lines[1] + "\n" + lines[2] + "\n" + lines[3] + "\n" + lines[4] + "\n";
    }

    static std::string readLine(const std::string& prompt) {
        std::cout << prompt << std::flush;
        std::string line;
        if (!std::getline(std::cin, line)) return "q";
        return trim(line);
    }

    static void printBanner() {
        std::cout << Colors::CYAN << Colors::BOLD << "\n";
        std::cout << "╔═════════════════════════════════════════════════════════════╗\n";
        std::cout << "║                     ♠ ♥ BLACKJACK ♦ ♣                       ║\n";
        std::cout << "║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║\n";
        std::cout << "║               Blackjack kifizetés aránya: 3:2               ║\n";
        std::cout << "╚═════════════════════════════════════════════════════════════╝\n";
        std::cout << Colors::RESET << "\n";
    }

    void selectDecks() {
        std::string raw = readLine("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ");
        int numDecks = (raw == "4") ? 4 : 1;
        deck.reset(numDecks);
        std::cout << Colors::GREEN << "Kiválasztva: " << numDecks << " pakli (" << (numDecks * 52) << " lap).\n" << Colors::RESET;
    }

    void showTable(bool hideDealer = true) const {
        std::cout << "\n═════════════════════════════════════════════════════════════════\n";
        if (hideDealer) {
            std::cout << Colors::BOLD << "Osztó (Dealer) keze:" << Colors::RESET << " [1 rejtett lap]\n";
            std::cout << renderCards(dealerHand.getCards(), true);
            if (!dealerHand.getCards().empty()) {
                const auto& v = dealerHand.getCards()[0];
                std::cout << Colors::DIM << "Látható lap: " << v.toString() << " (" << v.getValue() << " pont)" << Colors::RESET << "\n";
            }
        } else {
            std::cout << Colors::BOLD << "Osztó (Dealer) keze:" << Colors::RESET << " " << Colors::YELLOW << dealerHand.getScore() << " pont" << Colors::RESET << "\n";
            std::cout << renderCards(dealerHand.getCards(), false);
        }

        std::cout << "-----------------------------------------------------------------\n";
        std::cout << Colors::BOLD << "X (Gép):" << Colors::RESET << " " << Colors::YELLOW << xHand.getScore() << " pont" << Colors::RESET << "\n";
        std::cout << renderCards(xHand.getCards(), false);

        std::cout << "-----------------------------------------------------------------\n";
        std::cout << Colors::BOLD << "Játékos (Te) keze:" << Colors::RESET << " " << Colors::YELLOW << playerHand.getScore() << " pont" << Colors::RESET
                  << "  |  " << Colors::GREEN << "Tét: $" << currentBet << Colors::RESET << "\n";
        std::cout << renderCards(playerHand.getCards(), false);

        std::cout << "-----------------------------------------------------------------\n";
        std::cout << Colors::BOLD << "Z (Gép):" << Colors::RESET << " " << Colors::YELLOW << zHand.getScore() << " pont" << Colors::RESET << "\n";
        std::cout << renderCards(zHand.getCards(), false);
        std::cout << "═════════════════════════════════════════════════════════════════\n";
    }

    bool checkRebuy() {
        if (chips < 10) {
            std::cout << "\n" << Colors::RED << Colors::BOLD << "Elfogyott a zsetonod!" << Colors::RESET << "\n";
            std::string rebuy = toLower(readLine("Szeretnél újratölteni $1000-t? (i/n) [i]: "));
            if (rebuy.empty() || rebuy == "i" || rebuy == "y" || rebuy == "igen" || rebuy == "yes") {
                chips = 1000;
                std::cout << Colors::GREEN << "Egyenleg feltöltve: $1000!" << Colors::RESET << "\n";
                return true;
            }
            return false;
        }
        return true;
    }

    bool placeBet() {
        std::cout << "\n" << Colors::BOLD << "Egyenleged (Chips): " << Colors::GREEN << "$" << chips << Colors::RESET << "\n";
        while (true) {
            std::string raw = readLine("Add meg a téted (10 - " + std::to_string(chips) + ", vagy 'q' kilépéshez) [alapértelmezett: 50]: ");
            if (toLower(raw) == "q") return false;
            int bet = 0;
            if (raw.empty()) {
                bet = std::min(50, chips);
            } else {
                try {
                    size_t pos = 0;
                    bet = std::stoi(raw, &pos);
                    if (pos != raw.size()) throw std::invalid_argument("trailing");
                } catch (...) {
                    std::cout << Colors::RED << "Kérlek érvényes egész számot adj meg!" << Colors::RESET << "\n";
                    continue;
                }
            }
            if (bet < 10) {
                std::cout << Colors::RED << "A minimális tét $10!" << Colors::RESET << "\n";
            } else if (bet > chips) {
                std::cout << Colors::RED << "Nincs elegendő zsetonod! Maximális tét: $" << chips << Colors::RESET << "\n";
            } else {
                currentBet = bet;
                chips -= bet;
                return true;
            }
        }
    }

    void botPlay(const std::string& name, Hand& hand, int dealerUpcardVal) {
        std::cout << "\n" << Colors::YELLOW << "--- " << name << " (Gép) köre ---" << Colors::RESET << "\n";
        while (hand.getScore() < 21) {
            int score = hand.getScore();
            bool hit = false;
            if (score < 12) {
                hit = true;
            } else if (score <= 16) {
                hit = (dealerUpcardVal >= 7);
            } else {
                break;
            }

            if (hit) {
                std::this_thread::sleep_for(std::chrono::milliseconds(500));
                Card c = deck.draw();
                hand.addCard(c);
                std::cout << name << " lapot húz: " << c.getColor() << c.toString() << Colors::RESET
                          << " (Összesen: " << hand.getScore() << " pont)\n";
            } else {
                break;
            }
        }
        if (hand.isBusted()) {
            std::cout << Colors::RED << name << " besokallt (" << hand.getScore() << " pont)!" << Colors::RESET << "\n";
        } else {
            std::cout << Colors::DIM << name << " megáll (" << hand.getScore() << " pontnál)." << Colors::RESET << "\n";
        }
    }

    bool playerTurn() {
        bool canDouble = (chips >= currentBet) && (playerHand.getCards().size() == 2);
        while (true) {
            std::string prompt = "\nMit lépsz? [(H) Lapkérés [Hit]/(S) Megállás [Stand]";
            if (canDouble) prompt += "/(D) Duplázás [Double Down]";
            prompt += "]: ";
            std::string action = toLower(readLine(prompt));

            if (action == "h" || action == "hit") {
                canDouble = false;
                Card c = deck.draw();
                playerHand.addCard(c);
                std::cout << "\nHúzott lapod: " << c.getColor() << c.toString() << Colors::RESET << "\n";
                showTable(true);
                if (playerHand.isBusted()) {
                    std::cout << "\n" << Colors::RED << Colors::BOLD << "Besokalltál (Bust)! Pontszám: "
                              << playerHand.getScore() << ". Vesztettél: -$" << currentBet << Colors::RESET << "\n";
                    return true;
                }
                if (playerHand.getScore() == 21) {
                    std::cout << Colors::GREEN << "Elérted a 21-et! Automatikus megállás." << Colors::RESET << "\n";
                    return false;
                }
            } else if (action == "s" || action == "stand") {
                return false;
            } else if ((action == "d" || action == "double") && canDouble) {
                chips -= currentBet;
                currentBet *= 2;
                std::cout << "\n" << Colors::YELLOW << "Tét megduplázva! Új téted: $" << currentBet << Colors::RESET << "\n";
                Card c = deck.draw();
                playerHand.addCard(c);
                std::cout << "Húzott lapod: " << c.getColor() << c.toString() << Colors::RESET << "\n";
                showTable(true);
                if (playerHand.isBusted()) {
                    std::cout << "\n" << Colors::RED << Colors::BOLD << "Besokalltál a duplázás után! Pontszám: "
                              << playerHand.getScore() << ". Vesztettél: -$" << currentBet << Colors::RESET << "\n";
                    return true;
                }
                return false;
            } else {
                std::cout << Colors::RED << "Érvénytelen választás!" << Colors::RESET << "\n";
            }
        }
    }

    void dealerTurn() {
        std::cout << "\n" << Colors::CYAN << Colors::BOLD << "Az osztó következik..." << Colors::RESET << "\n";
        showTable(false);
        while (dealerHand.getScore() < 17) {
            std::this_thread::sleep_for(std::chrono::milliseconds(600));
            Card c = deck.draw();
            dealerHand.addCard(c);
            std::cout << "Az osztó húz egy lapot: " << c.getColor() << c.toString() << Colors::RESET << "\n";
            showTable(false);
        }
    }

    void printSeatResult(const std::string& name, const Hand& hand, int dScore, bool dBust, bool dBj, bool isHuman) {
        int score = hand.getScore();
        bool bj = hand.isBlackjack();
        if (hand.isBusted()) {
            std::cout << name << ": " << Colors::RED << "Besokallt (" << score << " pont) - Vesztett" << Colors::RESET << "\n";
            return;
        }
        if (bj && dBj) {
            std::cout << name << ": " << Colors::YELLOW << "Mindkét félnek Blackjackje van! Döntetlen (Push)!" << Colors::RESET << "\n";
            if (isHuman) chips += currentBet;
        } else if (bj) {
            int profit = static_cast<int>(currentBet * 1.5);
            std::cout << name << ": " << Colors::GREEN << Colors::BOLD << "★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!" << Colors::RESET << "\n";
            if (isHuman) chips += currentBet + profit;
        } else if (dBj) {
            std::cout << name << ": " << Colors::RED << "Az osztónak Blackjackje van - Vesztett." << Colors::RESET << "\n";
        } else if (dBust) {
            std::cout << name << ": " << Colors::GREEN << "Nyert! Az osztó besokallt (" << score << " vs " << dScore << ")." << Colors::RESET << "\n";
            if (isHuman) chips += currentBet * 2;
        } else if (score > dScore) {
            std::cout << name << ": " << Colors::GREEN << "Nyert! (" << score << " vs " << dScore << ")." << Colors::RESET << "\n";
            if (isHuman) chips += currentBet * 2;
        } else if (dScore > score) {
            std::cout << name << ": " << Colors::RED << "Vesztett (" << score << " vs " << dScore << ")." << Colors::RESET << "\n";
        } else {
            std::cout << name << ": " << Colors::YELLOW << "Döntetlen (Push, " << score << " pont egyenlő)." << Colors::RESET << "\n";
            if (isHuman) chips += currentBet;
        }
    }

    void evaluateRound() {
        int dScore = dealerHand.getScore();
        bool dBust = dealerHand.isBusted();
        bool dBj = dealerHand.isBlackjack();

        std::cout << "\n═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════\n";
        printSeatResult("X (Gép)", xHand, dScore, dBust, dBj, false);
        printSeatResult("Játékos (Te)", playerHand, dScore, dBust, dBj, true);
        printSeatResult("Z (Gép)", zHand, dScore, dBust, dBj, false);
    }

    bool playRound() {
        if (!checkRebuy() || !placeBet()) return false;

        xHand.clear();
        playerHand.clear();
        zHand.clear();
        dealerHand.clear();

        for (int i = 0; i < 2; ++i) {
            xHand.addCard(deck.draw());
            playerHand.addCard(deck.draw());
            zHand.addCard(deck.draw());
            dealerHand.addCard(deck.draw());
        }

        showTable(true);
        int dealerUpcardVal = dealerHand.getCards()[0].getValue();

        botPlay("X", xHand, dealerUpcardVal);
        bool playerBusted = playerTurn();
        botPlay("Z", zHand, dealerUpcardVal);

        if (!xHand.isBusted() || !playerBusted || !zHand.isBusted()) {
            dealerTurn();
        } else {
            showTable(false);
        }

        evaluateRound();
        return true;
    }

public:
    explicit BlackjackGame(int startingChips = 1000) : chips(startingChips) {}

    void start() {
        printBanner();
        selectDecks();
        while (true) {
            if (!playRound()) break;
            std::cout << "\n" << Colors::BOLD << "Jelenlegi egyenleged: " << Colors::GREEN << "$" << chips << Colors::RESET << "\n";
            std::string ans = toLower(readLine("\nSzeretnél még egy kört játszani? (i/n) [i]: "));
            if (ans == "n" || ans == "nem" || ans == "no" || ans == "q") break;
        }
        std::cout << "\n" << Colors::CYAN << "Köszönjük a játékot! Végső egyenleged: $" << chips << ". Viszlát!\n" << Colors::RESET << "\n";
    }
};

int main() {
    BlackjackGame game;
    game.start();
    return 0;
}
