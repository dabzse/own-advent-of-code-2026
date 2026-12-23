/**
 * Blackjack (21) - C++ GTK3 GUI Implementation
 * Modern C++20 + GTK3/Cairo
 * Casino Multi-Player Table:
 * - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 */

#include <gtk/gtk.h>
#include <algorithm>
#include <cstdio>
#include <numbers>
#include <random>
#include <string>
#include <vector>

struct Card {
    std::string rank;
    std::string suit;

    int getValue() const {
        if (rank == "J" || rank == "Q" || rank == "K") return 10;
        if (rank == "A") return 11;
        return std::stoi(rank);
    }

    bool isRed() const {
        return suit == "Hearts" || suit == "Diamonds";
    }
};

class Shoe {
public:
    explicit Shoe(int numDecks = 1) : numDecks_(numDecks), rng_(std::random_device{}()) {
        reset(numDecks);
    }

    void reset(int numDecks) {
        numDecks_ = numDecks;
        static const std::string suits[] = {"Spades", "Hearts", "Diamonds", "Clubs"};
        static const std::string ranks[] = {"2","3","4","5","6","7","8","9","10","J","Q","K","A"};
        cards_.clear();
        cards_.reserve(static_cast<size_t>(numDecks_) * 52);
        for (int d = 0; d < numDecks_; ++d)
            for (const auto &s : suits)
                for (const auto &r : ranks)
                    cards_.push_back({r, s});
        std::shuffle(cards_.begin(), cards_.end(), rng_);
    }

    Card draw() {
        size_t threshold = static_cast<size_t>(std::max(10, numDecks_ * 12));
        if (cards_.size() < threshold) reset(numDecks_);
        Card c = cards_.back();
        cards_.pop_back();
        return c;
    }

    int numDecks() const { return numDecks_; }

private:
    int numDecks_;
    std::vector<Card> cards_;
    std::mt19937 rng_;
};

static int calcScore(const std::vector<Card> &hand) {
    int total = 0, aces = 0;
    for (const auto &c : hand) {
        total += c.getValue();
        if (c.rank == "A") ++aces;
    }
    while (total > 21 && aces > 0) { total -= 10; --aces; }
    return total;
}

static bool isBlackjack(const std::vector<Card> &hand) {
    return hand.size() == 2 && calcScore(hand) == 21;
}

struct AppState {
    Shoe shoe{1};
    std::vector<Card> xHand;
    std::vector<Card> playerHand;
    std::vector<Card> zHand;
    std::vector<Card> dealerHand;
    int chips      = 1000;
    int currentBet = 50;
    bool inRound   = false;
    bool hideDealer = true;
    std::string xStatus;
    std::string playerStatus;
    std::string zStatus;

    GtkWidget *window    = nullptr;
    GtkWidget *drawArea  = nullptr;
    GtkWidget *lblSub    = nullptr;
    GtkWidget *lblChips  = nullptr;
    GtkWidget *lblBet    = nullptr;
    GtkWidget *lblBanner = nullptr;
    GtkWidget *btnDeck1  = nullptr;
    GtkWidget *btnDeck4  = nullptr;
    GtkWidget *betBox    = nullptr;
    GtkWidget *actionBox = nullptr;
    GtkWidget *btnDouble = nullptr;
};

static AppState g;

static void updateStatusLabels() {
    gtk_label_set_text(GTK_LABEL(g.lblChips), ("Zseton: $" + std::to_string(g.chips)).c_str());
    gtk_label_set_text(GTK_LABEL(g.lblBet), ("Tét: $" + std::to_string(g.currentBet)).c_str());

    std::string sub = "<span font='10' foreground='#a3c9a8'>Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • "
        + std::to_string(g.shoe.numDecks()) + " pakli (" + std::to_string(g.shoe.numDecks() * 52) + " lap)</span>";
    gtk_label_set_markup(GTK_LABEL(g.lblSub), sub.c_str());

    gtk_button_set_label(GTK_BUTTON(g.btnDeck1), g.shoe.numDecks() == 1 ? "[✓] 1 pakli (52 lap)" : "1 pakli (52 lap)");
    gtk_button_set_label(GTK_BUTTON(g.btnDeck4), g.shoe.numDecks() == 4 ? "[✓] 4 pakli (208 lap)" : "4 pakli (208 lap)");
    gtk_widget_set_sensitive(g.btnDeck1, !g.inRound);
    gtk_widget_set_sensitive(g.btnDeck4, !g.inRound);
}

static void drawRoundedRect(cairo_t *cr, double x, double y, double w, double h, double r) {
    constexpr double pi = std::numbers::pi;
    constexpr double piHalf = pi / 2.0;
    cairo_new_sub_path(cr);
    cairo_arc(cr, x + w - r, y + r,     r, -piHalf, 0);
    cairo_arc(cr, x + w - r, y + h - r, r, 0,       piHalf);
    cairo_arc(cr, x + r,     y + h - r, r, piHalf,  pi);
    cairo_arc(cr, x + r,     y + r,     r, pi,      3.0 * piHalf);
    cairo_close_path(cr);
}

static void drawHeart(cairo_t *cr, double cx, double cy, double r) {
    cairo_new_path(cr);
    cairo_move_to(cr, cx, cy + r);
    cairo_curve_to(cr, cx - r * 1.5, cy, cx - r * 1.5, cy - r, cx, cy - r * 0.4);
    cairo_curve_to(cr, cx + r * 1.5, cy - r, cx + r * 1.5, cy, cx, cy + r);
    cairo_close_path(cr);
    cairo_fill(cr);
}

static void drawDiamond(cairo_t *cr, double cx, double cy, double w, double h) {
    cairo_new_path(cr);
    cairo_move_to(cr, cx, cy - h);
    cairo_line_to(cr, cx + w, cy);
    cairo_line_to(cr, cx, cy + h);
    cairo_line_to(cr, cx - w, cy);
    cairo_close_path(cr);
    cairo_fill(cr);
}

static void drawSpade(cairo_t *cr, double cx, double cy, double r) {
    cairo_new_path(cr);
    cairo_move_to(cr, cx, cy - r * 1.1);
    cairo_curve_to(cr, cx - r * 1.5, cy - r * 0.1, cx - r * 1.5, cy + r * 0.75, cx, cy + r * 0.25);
    cairo_curve_to(cr, cx + r * 1.5, cy + r * 0.75, cx + r * 1.5, cy - r * 0.1, cx, cy - r * 1.1);
    cairo_close_path(cr);
    cairo_fill(cr);
    cairo_move_to(cr, cx, cy + r * 0.2);
    cairo_line_to(cr, cx - r * 0.35, cy + r * 1.05);
    cairo_line_to(cr, cx + r * 0.35, cy + r * 1.05);
    cairo_close_path(cr);
    cairo_fill(cr);
}

static void drawClub(cairo_t *cr, double cx, double cy, double r) {
    constexpr double twoPi = 2.0 * std::numbers::pi;
    cairo_arc(cr, cx, cy - r * 0.45, r * 0.42, 0, twoPi); cairo_fill(cr);
    cairo_arc(cr, cx - r * 0.42, cy + r * 0.18, r * 0.42, 0, twoPi); cairo_fill(cr);
    cairo_arc(cr, cx + r * 0.42, cy + r * 0.18, r * 0.42, 0, twoPi); cairo_fill(cr);
    cairo_move_to(cr, cx, cy + r * 0.1);
    cairo_line_to(cr, cx - r * 0.35, cy + r * 1.05);
    cairo_line_to(cr, cx + r * 0.35, cy + r * 1.05);
    cairo_close_path(cr);
    cairo_fill(cr);
}

static void drawSuitShape(cairo_t *cr, double cx, double cy, double r, const std::string &suit) {
    if      (suit == "Hearts")   drawHeart(cr, cx, cy, r * 0.85);
    else if (suit == "Diamonds") drawDiamond(cr, cx, cy, r * 0.8, r * 1.1);
    else if (suit == "Clubs")    drawClub(cr, cx, cy, r * 0.9);
    else                         drawSpade(cr, cx, cy, r * 0.95);
}

static void renderCard(cairo_t *cr, double x, double y, const Card &c, bool hidden) {
    constexpr double w = 68.0, h = 98.0, r = 7.0;

    cairo_set_source_rgba(cr, 0.0, 0.0, 0.0, 0.35);
    drawRoundedRect(cr, x + 2.5, y + 2.5, w, h, r);
    cairo_fill(cr);

    if (hidden) {
        cairo_set_source_rgb(cr, 0.1, 0.15, 0.25);
        drawRoundedRect(cr, x, y, w, h, r);
        cairo_fill_preserve(cr);
        cairo_set_source_rgb(cr, 1.0, 1.0, 1.0);
        cairo_set_line_width(cr, 1.5);
        cairo_stroke(cr);
        cairo_set_source_rgb(cr, 0.35, 0.45, 0.6);
        drawSpade(cr, x + w / 2.0, y + h / 2.0, 15.0);
        return;
    }

    cairo_set_source_rgb(cr, 1.0, 1.0, 1.0);
    drawRoundedRect(cr, x, y, w, h, r);
    cairo_fill_preserve(cr);
    cairo_set_source_rgb(cr, 0.7, 0.75, 0.8);
    cairo_set_line_width(cr, 1.0);
    cairo_stroke(cr);

    if (c.isRed()) cairo_set_source_rgb(cr, 0.83, 0.18, 0.18);
    else           cairo_set_source_rgb(cr, 0.13, 0.13, 0.13);

    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
    cairo_set_font_size(cr, 12.0);
    cairo_move_to(cr, x + 6.0, y + 16.0);
    cairo_show_text(cr, c.rank.c_str());

    cairo_text_extents_t ext;
    cairo_text_extents(cr, c.rank.c_str(), &ext);
    drawSuitShape(cr, x + 8.0 + ext.x_advance + 4.0, y + 11.5, 4.2, c.suit);

    drawSuitShape(cr, x + w / 2.0, y + h / 2.0, 15.0, c.suit);

    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
    cairo_set_font_size(cr, 12.0);
    cairo_text_extents(cr, c.rank.c_str(), &ext);
    cairo_move_to(cr, x + w - ext.x_advance - 6.0, y + h - 7.0);
    cairo_show_text(cr, c.rank.c_str());
}

static void drawSeatBox(cairo_t *cr, double bx, double by, double bw, double bh, bool isGold,
                        const std::string &title, const std::vector<Card> &hand, const std::string &status) {
    if (isGold) {
        cairo_set_source_rgba(cr, 0.83, 0.69, 0.22, 0.08);
        drawRoundedRect(cr, bx, by, bw, bh, 8.0);
        cairo_fill_preserve(cr);
        cairo_set_source_rgb(cr, 0.83, 0.69, 0.22);
        cairo_set_line_width(cr, 2.0);
        cairo_stroke(cr);
    } else {
        cairo_set_source_rgba(cr, 0.0, 0.0, 0.0, 0.22);
        drawRoundedRect(cr, bx, by, bw, bh, 8.0);
        cairo_fill_preserve(cr);
        cairo_set_source_rgb(cr, 0.18, 0.35, 0.25);
        cairo_set_line_width(cr, 1.0);
        cairo_stroke(cr);
    }

    std::string label = title + ": " + std::to_string(calcScore(hand)) + " pont";
    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
    cairo_set_font_size(cr, 13.0);
    cairo_set_source_rgb(cr, 0.95, 0.90, 0.67);
    cairo_move_to(cr, bx + 12.0, by + 22.0);
    cairo_show_text(cr, label.c_str());

    double step = (hand.size() > 3) ? 42.0 : 58.0;
    for (size_t i = 0; i < hand.size(); ++i) {
        renderCard(cr, bx + 12.0 + static_cast<double>(i) * step, by + 35.0, hand[i], false);
    }

    if (!status.empty()) {
        cairo_set_font_size(cr, 12.0);
        cairo_set_source_rgb(cr, 0.6, 0.88, 0.95);
        cairo_move_to(cr, bx + 12.0, by + bh - 12.0);
        cairo_show_text(cr, status.c_str());
    }
}

static gboolean onDraw(GtkWidget *widget, cairo_t *cr, gpointer) {
    int width  = gtk_widget_get_allocated_width(widget);
    int height = gtk_widget_get_allocated_height(widget);

    cairo_pattern_t *pat = cairo_pattern_create_linear(0, 0, 0, height);
    cairo_pattern_add_color_stop_rgb(pat, 0.0, 0.05, 0.29, 0.17);
    cairo_pattern_add_color_stop_rgb(pat, 1.0, 0.03, 0.18, 0.10);
    cairo_set_source(cr, pat);
    cairo_paint(cr);
    cairo_pattern_destroy(pat);

    cairo_set_source_rgb(cr, 0.83, 0.69, 0.22);
    cairo_set_line_width(cr, 2.0);
    cairo_rectangle(cr, 1, 1, width - 2, height - 2);
    cairo_stroke(cr);

    std::string dText;
    if (!g.hideDealer && !g.dealerHand.empty()) {
        dText = "Osztó keze (" + std::to_string(calcScore(g.dealerHand)) + " pont):";
    } else if (!g.dealerHand.empty()) {
        dText = "Osztó keze (" + std::to_string(g.dealerHand[0].getValue()) + " pont):";
    } else {
        dText = "Osztó keze (? pont):";
    }

    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
    cairo_set_font_size(cr, 14.0);
    cairo_set_source_rgb(cr, 0.95, 0.90, 0.67);
    cairo_move_to(cr, 30.0, 28.0);
    cairo_show_text(cr, dText.c_str());

    for (size_t i = 0; i < g.dealerHand.size(); ++i) {
        renderCard(cr, 30.0 + static_cast<double>(i) * 78.0, 38.0, g.dealerHand[i], i == 1 && g.hideDealer);
    }

    double colW = (width - 60.0) / 3.0;
    double seatY = 165.0;
    double seatH = height - seatY - 18.0;
    drawSeatBox(cr, 16.0, seatY, colW, seatH, false, "X (Gép)", g.xHand, g.xStatus);
    drawSeatBox(cr, 30.0 + colW, seatY, colW, seatH, true, "Játékos (Te)", g.playerHand, g.playerStatus);
    drawSeatBox(cr, 44.0 + colW * 2.0, seatY, colW, seatH, false, "Z (Gép)", g.zHand, g.zStatus);

    return FALSE;
}

static void botPlay(std::vector<Card> &hand, int dealerUpcardVal) {
    while (calcScore(hand) < 21) {
        int score = calcScore(hand);
        bool hit = false;
        if (score < 12) hit = true;
        else if (score <= 16) hit = (dealerUpcardVal >= 7);
        else break;

        if (hit) hand.push_back(g.shoe.draw());
        else break;
    }
}

static std::string evalBotSeat(const std::vector<Card> &hand, int dScore, bool dBust, bool dBj) {
    int score = calcScore(hand);
    bool bj = isBlackjack(hand);
    if (score > 21) return "Besokallt (" + std::to_string(score) + ") - Vesztett";
    if (bj && dBj) return "Blackjack Push!";
    if (bj) return "★ Blackjack Nyert! ★";
    if (dBj) return "Osztó BJ - Vesztett";
    if (dBust || score > dScore) return "Nyert (" + std::to_string(score) + " vs " + std::to_string(dScore) + ")";
    if (dScore > score) return "Vesztett (" + std::to_string(score) + " vs " + std::to_string(dScore) + ")";
    return "Döntetlen (" + std::to_string(score) + ")";
}

static void endRound() {
    g.inRound = false;
    g.hideDealer = false;

    int dealerUpcardVal = g.dealerHand[0].getValue();
    botPlay(g.zHand, dealerUpcardVal);

    int pScore = calcScore(g.playerHand);
    if (calcScore(g.xHand) <= 21 || pScore <= 21 || calcScore(g.zHand) <= 21) {
        while (calcScore(g.dealerHand) < 17) {
            g.dealerHand.push_back(g.shoe.draw());
        }
    }

    int dScore = calcScore(g.dealerHand);
    bool dBust = dScore > 21;
    bool dBj = isBlackjack(g.dealerHand);

    g.xStatus = evalBotSeat(g.xHand, dScore, dBust, dBj);
    g.zStatus = evalBotSeat(g.zHand, dScore, dBust, dBj);

    bool pBj = isBlackjack(g.playerHand);
    std::string msg;

    if (pScore > 21) {
        msg = "Besokalltál (" + std::to_string(pScore) + ")! Vesztettél: -$" + std::to_string(g.currentBet) + ".";
        g.playerStatus = "Besokallt (" + std::to_string(pScore) + ") - Vesztett";
    } else if (pBj && dBj) {
        msg = "Mindkét félnek Blackjackje van! Döntetlen (Push)!";
        g.playerStatus = "Blackjack Push";
        g.chips += g.currentBet;
    } else if (pBj) {
        int profit = static_cast<int>(g.currentBet * 1.5);
        msg = "★ BLACKJACK! ★ Nyertél: +$" + std::to_string(profit) + "!";
        g.playerStatus = "★ BLACKJACK Nyert (3:2) ★";
        g.chips += g.currentBet + profit;
    } else if (dBj) {
        msg = "Az osztónak Blackjackje van! Vesztettél: -$" + std::to_string(g.currentBet) + ".";
        g.playerStatus = "Osztó BJ - Vesztett";
    } else if (dBust) {
        msg = "Az osztó besokallt (" + std::to_string(dScore) + ")! Nyertél: +$" + std::to_string(g.currentBet) + "!";
        g.playerStatus = "Nyert! Osztó besokallt";
        g.chips += g.currentBet * 2;
    } else if (pScore > dScore) {
        msg = "Nyertél (" + std::to_string(pScore) + " vs " + std::to_string(dScore) + ")! Nyeremény: +$" + std::to_string(g.currentBet) + "!";
        g.playerStatus = "Nyert (" + std::to_string(pScore) + " vs " + std::to_string(dScore) + ")";
        g.chips += g.currentBet * 2;
    } else if (dScore > pScore) {
        msg = "Az osztó nyert (" + std::to_string(dScore) + " vs " + std::to_string(pScore) + ")! Vesztettél: -$" + std::to_string(g.currentBet) + ".";
        g.playerStatus = "Vesztett (" + std::to_string(pScore) + " vs " + std::to_string(dScore) + ")";
    } else {
        msg = "Döntetlen (Push, " + std::to_string(pScore) + " pont)! Tét visszajár.";
        g.playerStatus = "Döntetlen Push (" + std::to_string(pScore) + ")";
        g.chips += g.currentBet;
    }

    gtk_label_set_text(GTK_LABEL(g.lblBanner), msg.c_str());
    updateStatusLabels();
    gtk_widget_queue_draw(g.drawArea);

    gtk_widget_set_visible(g.actionBox, FALSE);
    gtk_widget_set_visible(g.betBox, TRUE);
}

static void onDeckSelect(GtkButton *, gpointer data) {
    if (g.inRound) return;
    int count = GPOINTER_TO_INT(data);
    g.shoe.reset(count);
    std::string msg = "Pakliméret beállítva: " + std::to_string(count) + " pakli (" + std::to_string(count * 52) + " lap).";
    gtk_label_set_text(GTK_LABEL(g.lblBanner), msg.c_str());
    updateStatusLabels();
}

static void onHitClicked(GtkButton *, gpointer) {
    if (!g.inRound) return;
    g.playerHand.push_back(g.shoe.draw());
    gtk_widget_set_sensitive(g.btnDouble, FALSE);
    gtk_widget_queue_draw(g.drawArea);
    if (calcScore(g.playerHand) >= 21) endRound();
}

static void onStandClicked(GtkButton *, gpointer) {
    if (!g.inRound) return;
    endRound();
}

static void onDoubleClicked(GtkButton *, gpointer) {
    if (!g.inRound || g.playerHand.size() != 2 || g.chips < g.currentBet) return;
    g.chips -= g.currentBet;
    g.currentBet *= 2;
    updateStatusLabels();
    g.playerHand.push_back(g.shoe.draw());
    gtk_widget_queue_draw(g.drawArea);
    endRound();
}

static void onDealClicked(GtkButton *, gpointer) {
    if (g.chips < 10) {
        GtkWidget *dialog = gtk_message_dialog_new(
            GTK_WINDOW(g.window), GTK_DIALOG_MODAL,
            GTK_MESSAGE_QUESTION, GTK_BUTTONS_YES_NO,
            "A zsetonjaid elfogytak! Újratöltesz $1000-t?");
        int res = gtk_dialog_run(GTK_DIALOG(dialog));
        gtk_widget_destroy(dialog);
        if (res == GTK_RESPONSE_YES) {
            g.chips = 1000;
        } else {
            gtk_main_quit();
            return;
        }
    }

    if (g.currentBet > g.chips) g.currentBet = g.chips;
    g.chips -= g.currentBet;

    g.inRound = true;
    g.hideDealer = true;
    g.xHand.clear();
    g.playerHand.clear();
    g.zHand.clear();
    g.dealerHand.clear();

    for (int i = 0; i < 2; ++i) {
        g.xHand.push_back(g.shoe.draw());
        g.playerHand.push_back(g.shoe.draw());
        g.zHand.push_back(g.shoe.draw());
        g.dealerHand.push_back(g.shoe.draw());
    }

    botPlay(g.xHand, g.dealerHand[0].getValue());
    int xSc = calcScore(g.xHand);
    g.xStatus = (xSc > 21) ? ("Besokallt (" + std::to_string(xSc) + ")") : ("Megállt (" + std::to_string(xSc) + ")");
    g.playerStatus = "Te lépsz!";
    g.zStatus = "Várakozik...";

    updateStatusLabels();
    gtk_widget_set_visible(g.betBox, FALSE);
    gtk_widget_set_visible(g.actionBox, TRUE);
    gtk_widget_set_sensitive(g.btnDouble, g.chips >= g.currentBet);

    gtk_label_set_text(GTK_LABEL(g.lblBanner), "Te következel! Hit, Stand vagy Double?");
    gtk_widget_queue_draw(g.drawArea);

    if (isBlackjack(g.playerHand) || isBlackjack(g.dealerHand)) {
        endRound();
    }
}

static void onBetAdjust(GtkButton *, gpointer data) {
    if (g.inRound) return;
    int delta = GPOINTER_TO_INT(data);
    int next = std::max(10, g.currentBet + delta);
    if (next > g.chips) next = (g.chips >= 10) ? g.chips : 10;
    g.currentBet = next;
    updateStatusLabels();
}

int main(int argc, char *argv[]) {
    gtk_init(&argc, &argv);

    g.window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
    gtk_window_set_title(GTK_WINDOW(g.window), "♠ ♥ Blackjack Casino (21) ♦ ♣");
    gtk_window_set_default_size(GTK_WINDOW(g.window), 940, 700);
    gtk_window_set_position(GTK_WINDOW(g.window), GTK_WIN_POS_CENTER);
    g_signal_connect(g.window, "destroy", G_CALLBACK(gtk_main_quit), nullptr);

    GtkWidget *vbox = gtk_box_new(GTK_ORIENTATION_VERTICAL, 8);
    gtk_container_set_border_width(GTK_CONTAINER(vbox), 15);
    gtk_container_add(GTK_CONTAINER(g.window), vbox);

    GtkWidget *lblTitle = gtk_label_new(nullptr);
    gtk_label_set_markup(GTK_LABEL(lblTitle),
        "<span font='20' weight='bold' foreground='#f3e5ab'>♠ BLACKJACK CASINO ♦</span>");
    gtk_box_pack_start(GTK_BOX(vbox), lblTitle, FALSE, FALSE, 0);

    g.lblSub = gtk_label_new(nullptr);
    gtk_box_pack_start(GTK_BOX(vbox), g.lblSub, FALSE, FALSE, 0);

    GtkWidget *deckBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 10);
    gtk_widget_set_halign(deckBox, GTK_ALIGN_CENTER);
    g.btnDeck1 = gtk_button_new_with_label("[✓] 1 pakli (52 lap)");
    g_signal_connect(g.btnDeck1, "clicked", G_CALLBACK(onDeckSelect), GINT_TO_POINTER(1));
    gtk_box_pack_start(GTK_BOX(deckBox), g.btnDeck1, FALSE, FALSE, 0);

    g.btnDeck4 = gtk_button_new_with_label("4 pakli (208 lap)");
    g_signal_connect(g.btnDeck4, "clicked", G_CALLBACK(onDeckSelect), GINT_TO_POINTER(4));
    gtk_box_pack_start(GTK_BOX(deckBox), g.btnDeck4, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(vbox), deckBox, FALSE, FALSE, 2);

    g.drawArea = gtk_drawing_area_new();
    gtk_widget_set_size_request(g.drawArea, 900, 400);
    g_signal_connect(g.drawArea, "draw", G_CALLBACK(onDraw), nullptr);
    gtk_box_pack_start(GTK_BOX(vbox), g.drawArea, TRUE, TRUE, 5);

    g.lblBanner = gtk_label_new("Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!");
    gtk_box_pack_start(GTK_BOX(vbox), g.lblBanner, FALSE, FALSE, 2);

    GtkWidget *statusBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 20);
    g.lblChips = gtk_label_new("");
    g.lblBet   = gtk_label_new("");
    gtk_box_pack_start(GTK_BOX(statusBox), g.lblChips, FALSE, FALSE, 10);
    gtk_box_pack_end(GTK_BOX(statusBox), g.lblBet, FALSE, FALSE, 10);
    gtk_box_pack_start(GTK_BOX(vbox), statusBox, FALSE, FALSE, 5);
    updateStatusLabels();

    g.betBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 10);
    gtk_widget_set_halign(g.betBox, GTK_ALIGN_CENTER);

    GtkWidget *btnM25 = gtk_button_new_with_label("-25");
    g_signal_connect(btnM25, "clicked", G_CALLBACK(onBetAdjust), GINT_TO_POINTER(-25));
    gtk_box_pack_start(GTK_BOX(g.betBox), btnM25, FALSE, FALSE, 0);

    GtkWidget *btnP25 = gtk_button_new_with_label("+25");
    g_signal_connect(btnP25, "clicked", G_CALLBACK(onBetAdjust), GINT_TO_POINTER(25));
    gtk_box_pack_start(GTK_BOX(g.betBox), btnP25, FALSE, FALSE, 0);

    GtkWidget *btnP100 = gtk_button_new_with_label("+100");
    g_signal_connect(btnP100, "clicked", G_CALLBACK(onBetAdjust), GINT_TO_POINTER(100));
    gtk_box_pack_start(GTK_BOX(g.betBox), btnP100, FALSE, FALSE, 0);

    GtkWidget *btnDeal = gtk_button_new_with_label("OSZTÁS");
    g_signal_connect(btnDeal, "clicked", G_CALLBACK(onDealClicked), nullptr);
    gtk_box_pack_start(GTK_BOX(g.betBox), btnDeal, FALSE, FALSE, 10);
    gtk_box_pack_start(GTK_BOX(vbox), g.betBox, FALSE, FALSE, 5);

    g.actionBox = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 15);
    gtk_widget_set_halign(g.actionBox, GTK_ALIGN_CENTER);

    GtkWidget *btnHit = gtk_button_new_with_label("Lapkérés (Hit)");
    g_signal_connect(btnHit, "clicked", G_CALLBACK(onHitClicked), nullptr);
    gtk_box_pack_start(GTK_BOX(g.actionBox), btnHit, FALSE, FALSE, 0);

    GtkWidget *btnStand = gtk_button_new_with_label("Megállás (Stand)");
    g_signal_connect(btnStand, "clicked", G_CALLBACK(onStandClicked), nullptr);
    gtk_box_pack_start(GTK_BOX(g.actionBox), btnStand, FALSE, FALSE, 0);

    g.btnDouble = gtk_button_new_with_label("Duplázás (Double)");
    g_signal_connect(g.btnDouble, "clicked", G_CALLBACK(onDoubleClicked), nullptr);
    gtk_box_pack_start(GTK_BOX(g.actionBox), g.btnDouble, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(vbox), g.actionBox, FALSE, FALSE, 5);

    gtk_widget_show_all(g.window);
    gtk_widget_set_visible(g.actionBox, FALSE);

    gtk_main();
    return 0;
}
