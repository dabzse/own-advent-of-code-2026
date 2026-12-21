#include <gtk/gtk.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#define MAX_SHOE_CARDS (4 * 52)
#define MAX_HAND 21

typedef struct {
    const char *rank;
    const char *suit;
    const char *symbol;
    int is_red;
    int value;
} Card;

static const char *RANKS[] = {"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"};
static const char *SUITS[] = {"Spades", "Hearts", "Diamonds", "Clubs"};
static const char *SYMBOLS[] = {"♠", "♥", "♦", "♣"};

typedef struct {
    Card cards[MAX_SHOE_CARDS];
    int top;
    int num_decks;
} Shoe;

static Shoe g_shoe;
static Card g_x_hand[MAX_HAND];
static int g_x_count = 0;
static Card g_player_hand[MAX_HAND];
static int g_player_count = 0;
static Card g_z_hand[MAX_HAND];
static int g_z_count = 0;
static Card g_dealer_hand[MAX_HAND];
static int g_dealer_count = 0;

static int g_chips = 1000;
static int g_current_bet = 50;
static int g_in_round = 0;
static int g_hide_dealer = 1;
static char g_x_status[96] = "";
static char g_player_status[96] = "";
static char g_z_status[96] = "";

/* GTK Widgets */
static GtkWidget *g_window = NULL;
static GtkWidget *g_drawing_area = NULL;
static GtkWidget *g_lbl_sub = NULL;
static GtkWidget *g_lbl_chips = NULL;
static GtkWidget *g_lbl_bet = NULL;
static GtkWidget *g_lbl_banner = NULL;
static GtkWidget *g_btn_deck1 = NULL;
static GtkWidget *g_btn_deck4 = NULL;
static GtkWidget *g_bet_box = NULL;
static GtkWidget *g_action_box = NULL;
static GtkWidget *g_btn_double = NULL;

static void init_shoe(Shoe *shoe, int num_decks) {
    shoe->num_decks = num_decks;
    int total = num_decks * 52;
    int idx = 0;
    for (int d = 0; d < num_decks; d++) {
        for (int s = 0; s < 4; s++) {
            for (int r = 0; r < 13; r++) {
                int val = r + 2;
                if (r >= 8 && r <= 11) val = 10;
                if (r == 12) val = 11;
                shoe->cards[idx].rank = RANKS[r];
                shoe->cards[idx].suit = SUITS[s];
                shoe->cards[idx].symbol = SYMBOLS[s];
                shoe->cards[idx].is_red = (s == 1 || s == 2);
                shoe->cards[idx].value = val;
                idx++;
            }
        }
    }
    shoe->top = total;
    for (int i = total - 1; i > 0; i--) {
        int j = rand() % (i + 1);
        Card tmp = shoe->cards[i];
        shoe->cards[i] = shoe->cards[j];
        shoe->cards[j] = tmp;
    }
}

static Card draw_card(Shoe *shoe) {
    int threshold = shoe->num_decks * 12;
    if (threshold < 10) threshold = 10;
    if (shoe->top < threshold) {
        init_shoe(shoe, shoe->num_decks);
    }
    return shoe->cards[--shoe->top];
}

static int calc_score(const Card *hand, int count) {
    int total = 0;
    int aces = 0;
    for (int i = 0; i < count; i++) {
        total += hand[i].value;
        if (strcmp(hand[i].rank, "A") == 0) aces++;
    }
    while (total > 21 && aces > 0) {
        total -= 10;
        aces--;
    }
    return total;
}

static int is_blackjack(const Card *hand, int count) {
    return (count == 2 && calc_score(hand, count) == 21);
}

static void update_status_labels(void) {
    char buf[256];
    snprintf(buf, sizeof(buf), "Zseton: $%d", g_chips);
    gtk_label_set_text(GTK_LABEL(g_lbl_chips), buf);

    snprintf(buf, sizeof(buf), "Tét: $%d", g_current_bet);
    gtk_label_set_text(GTK_LABEL(g_lbl_bet), buf);

    snprintf(buf, sizeof(buf),
             "<span font='10' foreground='#a3c9a8'>Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • %d pakli (%d lap)</span>",
             g_shoe.num_decks, g_shoe.num_decks * 52);
    gtk_label_set_markup(GTK_LABEL(g_lbl_sub), buf);

    gtk_button_set_label(GTK_BUTTON(g_btn_deck1), g_shoe.num_decks == 1 ? "[✓] 1 pakli (52 lap)" : "1 pakli (52 lap)");
    gtk_button_set_label(GTK_BUTTON(g_btn_deck4), g_shoe.num_decks == 4 ? "[✓] 4 pakli (208 lap)" : "4 pakli (208 lap)");
    gtk_widget_set_sensitive(g_btn_deck1, !g_in_round);
    gtk_widget_set_sensitive(g_btn_deck4, !g_in_round);
}

static void draw_rounded_rect(cairo_t *cr, double x, double y, double w, double h, double r) {
    cairo_new_sub_path(cr);
    cairo_arc(cr, x + w - r, y + r, r, -G_PI_2, 0);
    cairo_arc(cr, x + w - r, y + h - r, r, 0, G_PI_2);
    cairo_arc(cr, x + r, y + h - r, r, G_PI_2, G_PI);
    cairo_arc(cr, x + r, y + r, r, G_PI, 3 * G_PI_2);
    cairo_close_path(cr);
}

static void draw_heart(cairo_t *cr, double cx, double cy, double r) {
    cairo_new_path(cr);
    cairo_move_to(cr, cx, cy + r);
    cairo_curve_to(cr, cx - r * 1.5, cy, cx - r * 1.5, cy - r, cx, cy - r * 0.4);
    cairo_curve_to(cr, cx + r * 1.5, cy - r, cx + r * 1.5, cy, cx, cy + r);
    cairo_close_path(cr);
    cairo_fill(cr);
}

static void draw_diamond(cairo_t *cr, double cx, double cy, double w, double h) {
    cairo_new_path(cr);
    cairo_move_to(cr, cx, cy - h);
    cairo_line_to(cr, cx + w, cy);
    cairo_line_to(cr, cx, cy + h);
    cairo_line_to(cr, cx - w, cy);
    cairo_close_path(cr);
    cairo_fill(cr);
}

static void draw_spade(cairo_t *cr, double cx, double cy, double r) {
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

static void draw_club(cairo_t *cr, double cx, double cy, double r) {
    cairo_arc(cr, cx, cy - r * 0.45, r * 0.42, 0, 2 * G_PI);
    cairo_fill(cr);
    cairo_arc(cr, cx - r * 0.42, cy + r * 0.18, r * 0.42, 0, 2 * G_PI);
    cairo_fill(cr);
    cairo_arc(cr, cx + r * 0.42, cy + r * 0.18, r * 0.42, 0, 2 * G_PI);
    cairo_fill(cr);
    cairo_move_to(cr, cx, cy + r * 0.1);
    cairo_line_to(cr, cx - r * 0.35, cy + r * 1.05);
    cairo_line_to(cr, cx + r * 0.35, cy + r * 1.05);
    cairo_close_path(cr);
    cairo_fill(cr);
}

static void draw_suit_shape(cairo_t *cr, double cx, double cy, double r, const char *suit) {
    if (strcmp(suit, "Hearts") == 0) {
        draw_heart(cr, cx, cy, r * 0.85);
    } else if (strcmp(suit, "Diamonds") == 0) {
        draw_diamond(cr, cx, cy, r * 0.8, r * 1.1);
    } else if (strcmp(suit, "Clubs") == 0) {
        draw_club(cr, cx, cy, r * 0.9);
    } else {
        draw_spade(cr, cx, cy, r * 0.95);
    }
}

static void render_single_card(cairo_t *cr, double x, double y, const Card *c, int hidden) {
    double w = 68.0, h = 98.0, r = 7.0;

    cairo_set_source_rgba(cr, 0.0, 0.0, 0.0, 0.35);
    draw_rounded_rect(cr, x + 2.5, y + 2.5, w, h, r);
    cairo_fill(cr);

    if (hidden) {
        cairo_set_source_rgb(cr, 0.1, 0.15, 0.25);
        draw_rounded_rect(cr, x, y, w, h, r);
        cairo_fill_preserve(cr);
        cairo_set_source_rgb(cr, 1.0, 1.0, 1.0);
        cairo_set_line_width(cr, 1.5);
        cairo_stroke(cr);

        cairo_set_source_rgb(cr, 0.35, 0.45, 0.6);
        draw_spade(cr, x + w / 2.0, y + h / 2.0, 15.0);
        return;
    }

    cairo_set_source_rgb(cr, 1.0, 1.0, 1.0);
    draw_rounded_rect(cr, x, y, w, h, r);
    cairo_fill_preserve(cr);
    cairo_set_source_rgb(cr, 0.7, 0.75, 0.8);
    cairo_set_line_width(cr, 1.0);
    cairo_stroke(cr);

    if (c->is_red) {
        cairo_set_source_rgb(cr, 0.83, 0.18, 0.18);
    } else {
        cairo_set_source_rgb(cr, 0.13, 0.13, 0.13);
    }

    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
    cairo_set_font_size(cr, 12.0);
    cairo_move_to(cr, x + 6.0, y + 16.0);
    cairo_show_text(cr, c->rank);

    cairo_text_extents_t ext;
    cairo_text_extents(cr, c->rank, &ext);
    draw_suit_shape(cr, x + 8.0 + ext.x_advance + 4.0, y + 11.5, 4.2, c->suit);

    draw_suit_shape(cr, x + w / 2.0, y + h / 2.0, 15.0, c->suit);

    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
    cairo_set_font_size(cr, 12.0);
    cairo_text_extents(cr, c->rank, &ext);
    cairo_move_to(cr, x + w - ext.x_advance - 6.0, y + h - 7.0);
    cairo_show_text(cr, c->rank);
}

static void draw_seat_box(cairo_t *cr, double bx, double by, double bw, double bh, int is_gold,
                          const char *title, const Card *hand, int count, const char *status) {
    if (is_gold) {
        cairo_set_source_rgba(cr, 0.83, 0.69, 0.22, 0.08);
        draw_rounded_rect(cr, bx, by, bw, bh, 8.0);
        cairo_fill_preserve(cr);
        cairo_set_source_rgb(cr, 0.83, 0.69, 0.22);
        cairo_set_line_width(cr, 2.0);
        cairo_stroke(cr);
    } else {
        cairo_set_source_rgba(cr, 0.0, 0.0, 0.0, 0.22);
        draw_rounded_rect(cr, bx, by, bw, bh, 8.0);
        cairo_fill_preserve(cr);
        cairo_set_source_rgb(cr, 0.18, 0.35, 0.25);
        cairo_set_line_width(cr, 1.0);
        cairo_stroke(cr);
    }

    char label[96];
    snprintf(label, sizeof(label), "%s: %d pont", title, calc_score(hand, count));
    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
    cairo_set_font_size(cr, 13.0);
    cairo_set_source_rgb(cr, 0.95, 0.90, 0.67);
    cairo_move_to(cr, bx + 12.0, by + 22.0);
    cairo_show_text(cr, label);

    double step = (count > 3) ? 42.0 : 58.0;
    for (int i = 0; i < count; i++) {
        render_single_card(cr, bx + 12.0 + i * step, by + 35.0, &hand[i], 0);
    }

    if (status && status[0] != '\0') {
        cairo_set_font_size(cr, 12.0);
        cairo_set_source_rgb(cr, 0.6, 0.88, 0.95);
        cairo_move_to(cr, bx + 12.0, by + bh - 12.0);
        cairo_show_text(cr, status);
    }
}

static gboolean on_draw_event(GtkWidget *widget, cairo_t *cr, gpointer user_data) {
    (void)widget;
    (void)user_data;

    int width = gtk_widget_get_allocated_width(widget);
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

    /* Dealer Section */
    char d_text[64];
    if (!g_hide_dealer && g_dealer_count > 0) {
        snprintf(d_text, sizeof(d_text), "Osztó keze (%d pont):", calc_score(g_dealer_hand, g_dealer_count));
    } else if (g_dealer_count > 0) {
        snprintf(d_text, sizeof(d_text), "Osztó keze (%d pont):", g_dealer_hand[0].value);
    } else {
        snprintf(d_text, sizeof(d_text), "Osztó keze (? pont):");
    }

    cairo_select_font_face(cr, "Sans", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
    cairo_set_font_size(cr, 14.0);
    cairo_set_source_rgb(cr, 0.95, 0.90, 0.67);
    cairo_move_to(cr, 30.0, 28.0);
    cairo_show_text(cr, d_text);

    for (int i = 0; i < g_dealer_count; i++) {
        int hid = (i == 1 && g_hide_dealer);
        render_single_card(cr, 30.0 + i * 78.0, 38.0, &g_dealer_hand[i], hid);
    }

    /* 3 Player Seats */
    double col_w = (width - 60.0) / 3.0;
    double seat_y = 165.0;
    double seat_h = height - seat_y - 18.0;
    draw_seat_box(cr, 16.0, seat_y, col_w, seat_h, 0, "X (Gép)", g_x_hand, g_x_count, g_x_status);
    draw_seat_box(cr, 30.0 + col_w, seat_y, col_w, seat_h, 1, "Játékos (Te)", g_player_hand, g_player_count, g_player_status);
    draw_seat_box(cr, 44.0 + col_w * 2.0, seat_y, col_w, seat_h, 0, "Z (Gép)", g_z_hand, g_z_count, g_z_status);

    return FALSE;
}

static void bot_play(Card *hand, int *count, int dealer_upcard_val) {
    while (calc_score(hand, *count) < 21 && *count < MAX_HAND) {
        int score = calc_score(hand, *count);
        int hit = 0;
        if (score < 12) {
            hit = 1;
        } else if (score <= 16) {
            hit = (dealer_upcard_val >= 7);
        } else {
            break;
        }
        if (hit) {
            hand[(*count)++] = draw_card(&g_shoe);
        } else {
            break;
        }
    }
}

static void eval_bot_seat(const Card *hand, int count, int d_score, int d_bust, int d_bj, char *out, size_t out_sz) {
    int score = calc_score(hand, count);
    int bj = is_blackjack(hand, count);
    if (score > 21) snprintf(out, out_sz, "Besokallt (%d) - Vesztett", score);
    else if (bj && d_bj) snprintf(out, out_sz, "Blackjack Push!");
    else if (bj) snprintf(out, out_sz, "★ Blackjack Nyert! ★");
    else if (d_bj) snprintf(out, out_sz, "Osztó BJ - Vesztett");
    else if (d_bust || score > d_score) snprintf(out, out_sz, "Nyert (%d vs %d)", score, d_score);
    else if (d_score > score) snprintf(out, out_sz, "Vesztett (%d vs %d)", score, d_score);
    else snprintf(out, out_sz, "Döntetlen (%d)", score);
}

static void end_round(void) {
    g_in_round = 0;
    g_hide_dealer = 0;

    int dealer_upcard_val = g_dealer_hand[0].value;
    bot_play(g_z_hand, &g_z_count, dealer_upcard_val);

    int p_score = calc_score(g_player_hand, g_player_count);
    int x_score = calc_score(g_x_hand, g_x_count);
    int z_score = calc_score(g_z_hand, g_z_count);
    if (x_score <= 21 || p_score <= 21 || z_score <= 21) {
        while (calc_score(g_dealer_hand, g_dealer_count) < 17 && g_dealer_count < MAX_HAND) {
            g_dealer_hand[g_dealer_count++] = draw_card(&g_shoe);
        }
    }

    int d_score = calc_score(g_dealer_hand, g_dealer_count);
    int d_bust = d_score > 21;
    int d_bj = is_blackjack(g_dealer_hand, g_dealer_count);

    eval_bot_seat(g_x_hand, g_x_count, d_score, d_bust, d_bj, g_x_status, sizeof(g_x_status));
    eval_bot_seat(g_z_hand, g_z_count, d_score, d_bust, d_bj, g_z_status, sizeof(g_z_status));

    int p_bj = is_blackjack(g_player_hand, g_player_count);
    char msg[128];

    if (p_score > 21) {
        snprintf(msg, sizeof(msg), "Besokalltál (%d)! Vesztettél: -$%d.", p_score, g_current_bet);
        snprintf(g_player_status, sizeof(g_player_status), "Besokallt (%d) - Vesztett", p_score);
    } else if (p_bj && d_bj) {
        snprintf(msg, sizeof(msg), "Mindkét félnek Blackjackje van! Döntetlen (Push)!");
        snprintf(g_player_status, sizeof(g_player_status), "Blackjack Push");
        g_chips += g_current_bet;
    } else if (p_bj) {
        int profit = (int)(g_current_bet * 1.5);
        snprintf(msg, sizeof(msg), "★ BLACKJACK! ★ Nyertél: +$%d!", profit);
        snprintf(g_player_status, sizeof(g_player_status), "★ BLACKJACK Nyert (3:2) ★");
        g_chips += g_current_bet + profit;
    } else if (d_bj) {
        snprintf(msg, sizeof(msg), "Az osztónak Blackjackje van! Vesztettél: -$%d.", g_current_bet);
        snprintf(g_player_status, sizeof(g_player_status), "Osztó BJ - Vesztett");
    } else if (d_bust) {
        snprintf(msg, sizeof(msg), "Az osztó besokallt (%d)! Nyertél: +$%d!", d_score, g_current_bet);
        snprintf(g_player_status, sizeof(g_player_status), "Nyert! Osztó besokallt");
        g_chips += g_current_bet * 2;
    } else if (p_score > d_score) {
        snprintf(msg, sizeof(msg), "Nyertél (%d vs %d)! Nyeremény: +$%d!", p_score, d_score, g_current_bet);
        snprintf(g_player_status, sizeof(g_player_status), "Nyert (%d vs %d)", p_score, d_score);
        g_chips += g_current_bet * 2;
    } else if (d_score > p_score) {
        snprintf(msg, sizeof(msg), "Az osztó nyert (%d vs %d)! Vesztettél: -$%d.", d_score, p_score, g_current_bet);
        snprintf(g_player_status, sizeof(g_player_status), "Vesztett (%d vs %d)", p_score, d_score);
    } else {
        snprintf(msg, sizeof(msg), "Döntetlen (Push, %d pont)! Tét visszajár.", p_score);
        snprintf(g_player_status, sizeof(g_player_status), "Döntetlen Push (%d)", p_score);
        g_chips += g_current_bet;
    }

    gtk_label_set_text(GTK_LABEL(g_lbl_banner), msg);
    update_status_labels();
    gtk_widget_queue_draw(g_drawing_area);

    gtk_widget_set_visible(g_action_box, FALSE);
    gtk_widget_set_visible(g_bet_box, TRUE);
}

static void on_deck_select(GtkButton *btn, gpointer user_data) {
    (void)btn;
    if (g_in_round) return;
    int count = GPOINTER_TO_INT(user_data);
    init_shoe(&g_shoe, count);
    char msg[96];
    snprintf(msg, sizeof(msg), "Pakliméret beállítva: %d pakli (%d lap).", count, count * 52);
    gtk_label_set_text(GTK_LABEL(g_lbl_banner), msg);
    update_status_labels();
}

static void on_hit_clicked(GtkButton *btn, gpointer user_data) {
    (void)btn;
    (void)user_data;
    if (!g_in_round) return;

    if (g_player_count < MAX_HAND) {
        g_player_hand[g_player_count++] = draw_card(&g_shoe);
    }
    gtk_widget_set_sensitive(g_btn_double, FALSE);
    gtk_widget_queue_draw(g_drawing_area);

    if (calc_score(g_player_hand, g_player_count) >= 21) {
        end_round();
    }
}

static void on_stand_clicked(GtkButton *btn, gpointer user_data) {
    (void)btn;
    (void)user_data;
    if (!g_in_round) return;
    end_round();
}

static void on_double_clicked(GtkButton *btn, gpointer user_data) {
    (void)btn;
    (void)user_data;
    if (!g_in_round || g_player_count != 2 || g_chips < g_current_bet) return;

    g_chips -= g_current_bet;
    g_current_bet *= 2;
    update_status_labels();

    if (g_player_count < MAX_HAND) {
        g_player_hand[g_player_count++] = draw_card(&g_shoe);
    }
    gtk_widget_queue_draw(g_drawing_area);
    end_round();
}

static void on_deal_clicked(GtkButton *btn, gpointer user_data) {
    (void)btn;
    (void)user_data;

    if (g_chips < 10) {
        GtkWidget *dialog = gtk_message_dialog_new(
            GTK_WINDOW(g_window),
            GTK_DIALOG_MODAL,
            GTK_MESSAGE_QUESTION,
            GTK_BUTTONS_YES_NO,
            "A zsetonjaid elfogytak! Újratöltesz $1000-t?"
        );
        int res = gtk_dialog_run(GTK_DIALOG(dialog));
        gtk_widget_destroy(dialog);
        if (res == GTK_RESPONSE_YES) {
            g_chips = 1000;
        } else {
            gtk_main_quit();
            return;
        }
    }

    if (g_current_bet > g_chips) g_current_bet = g_chips;
    g_chips -= g_current_bet;

    g_in_round = 1;
    g_hide_dealer = 1;
    g_x_count = 0;
    g_player_count = 0;
    g_z_count = 0;
    g_dealer_count = 0;

    for (int i = 0; i < 2; i++) {
        g_x_hand[g_x_count++] = draw_card(&g_shoe);
        g_player_hand[g_player_count++] = draw_card(&g_shoe);
        g_z_hand[g_z_count++] = draw_card(&g_shoe);
        g_dealer_hand[g_dealer_count++] = draw_card(&g_shoe);
    }

    bot_play(g_x_hand, &g_x_count, g_dealer_hand[0].value);
    int x_sc = calc_score(g_x_hand, g_x_count);
    if (x_sc > 21) snprintf(g_x_status, sizeof(g_x_status), "Besokallt (%d)", x_sc);
    else snprintf(g_x_status, sizeof(g_x_status), "Megállt (%d)", x_sc);

    snprintf(g_player_status, sizeof(g_player_status), "Te lépsz!");
    snprintf(g_z_status, sizeof(g_z_status), "Várakozik...");

    update_status_labels();
    gtk_widget_set_visible(g_bet_box, FALSE);
    gtk_widget_set_visible(g_action_box, TRUE);
    gtk_widget_set_sensitive(g_btn_double, g_chips >= g_current_bet);

    gtk_label_set_text(GTK_LABEL(g_lbl_banner), "Te következel! Hit, Stand vagy Double?");
    gtk_widget_queue_draw(g_drawing_area);

    if (is_blackjack(g_player_hand, g_player_count) || is_blackjack(g_dealer_hand, g_dealer_count)) {
        end_round();
    }
}

static void on_bet_adjust(GtkButton *btn, gpointer user_data) {
    (void)btn;
    int delta = GPOINTER_TO_INT(user_data);
    if (g_in_round) return;

    int next = g_current_bet + delta;
    if (next < 10) next = 10;
    if (next > g_chips) next = (g_chips >= 10) ? g_chips : 10;
    g_current_bet = next;
    update_status_labels();
}

int main(int argc, char *argv[]) {
    srand((unsigned int)time(NULL));
    init_shoe(&g_shoe, 1);

    gtk_init(&argc, &argv);

    g_window = gtk_window_new(GTK_WINDOW_TOPLEVEL);
    gtk_window_set_title(GTK_WINDOW(g_window), "♠ ♥ Blackjack Casino (21) ♦ ♣");
    gtk_window_set_default_size(GTK_WINDOW(g_window), 940, 700);
    gtk_window_set_position(GTK_WINDOW(g_window), GTK_WIN_POS_CENTER);
    g_signal_connect(g_window, "destroy", G_CALLBACK(gtk_main_quit), NULL);

    GtkWidget *vbox = gtk_box_new(GTK_ORIENTATION_VERTICAL, 8);
    gtk_container_set_border_width(GTK_CONTAINER(vbox), 15);
    gtk_container_add(GTK_CONTAINER(g_window), vbox);

    GtkWidget *lbl_title = gtk_label_new(NULL);
    gtk_label_set_markup(GTK_LABEL(lbl_title), "<span font='20' weight='bold' foreground='#f3e5ab'>♠ BLACKJACK CASINO ♦</span>");
    gtk_box_pack_start(GTK_BOX(vbox), lbl_title, FALSE, FALSE, 0);

    g_lbl_sub = gtk_label_new(NULL);
    gtk_box_pack_start(GTK_BOX(vbox), g_lbl_sub, FALSE, FALSE, 0);

    /* Deck selector row */
    GtkWidget *deck_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 10);
    gtk_widget_set_halign(deck_box, GTK_ALIGN_CENTER);
    g_btn_deck1 = gtk_button_new_with_label("[✓] 1 pakli (52 lap)");
    g_signal_connect(g_btn_deck1, "clicked", G_CALLBACK(on_deck_select), GINT_TO_POINTER(1));
    gtk_box_pack_start(GTK_BOX(deck_box), g_btn_deck1, FALSE, FALSE, 0);

    g_btn_deck4 = gtk_button_new_with_label("4 pakli (208 lap)");
    g_signal_connect(g_btn_deck4, "clicked", G_CALLBACK(on_deck_select), GINT_TO_POINTER(4));
    gtk_box_pack_start(GTK_BOX(deck_box), g_btn_deck4, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(vbox), deck_box, FALSE, FALSE, 2);

    g_drawing_area = gtk_drawing_area_new();
    gtk_widget_set_size_request(g_drawing_area, 900, 400);
    g_signal_connect(g_drawing_area, "draw", G_CALLBACK(on_draw_event), NULL);
    gtk_box_pack_start(GTK_BOX(vbox), g_drawing_area, TRUE, TRUE, 5);

    g_lbl_banner = gtk_label_new("Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!");
    gtk_box_pack_start(GTK_BOX(vbox), g_lbl_banner, FALSE, FALSE, 2);

    GtkWidget *status_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 20);
    g_lbl_chips = gtk_label_new("");
    g_lbl_bet = gtk_label_new("");
    gtk_box_pack_start(GTK_BOX(status_box), g_lbl_chips, FALSE, FALSE, 10);
    gtk_box_pack_end(GTK_BOX(status_box), g_lbl_bet, FALSE, FALSE, 10);
    gtk_box_pack_start(GTK_BOX(vbox), status_box, FALSE, FALSE, 5);
    update_status_labels();

    g_bet_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 10);
    gtk_widget_set_halign(g_bet_box, GTK_ALIGN_CENTER);

    GtkWidget *btn_m25 = gtk_button_new_with_label("-25");
    g_signal_connect(btn_m25, "clicked", G_CALLBACK(on_bet_adjust), GINT_TO_POINTER(-25));
    gtk_box_pack_start(GTK_BOX(g_bet_box), btn_m25, FALSE, FALSE, 0);

    GtkWidget *btn_p25 = gtk_button_new_with_label("+25");
    g_signal_connect(btn_p25, "clicked", G_CALLBACK(on_bet_adjust), GINT_TO_POINTER(25));
    gtk_box_pack_start(GTK_BOX(g_bet_box), btn_p25, FALSE, FALSE, 0);

    GtkWidget *btn_p100 = gtk_button_new_with_label("+100");
    g_signal_connect(btn_p100, "clicked", G_CALLBACK(on_bet_adjust), GINT_TO_POINTER(100));
    gtk_box_pack_start(GTK_BOX(g_bet_box), btn_p100, FALSE, FALSE, 0);

    GtkWidget *btn_deal = gtk_button_new_with_label("OSZTÁS");
    g_signal_connect(btn_deal, "clicked", G_CALLBACK(on_deal_clicked), NULL);
    gtk_box_pack_start(GTK_BOX(g_bet_box), btn_deal, FALSE, FALSE, 10);
    gtk_box_pack_start(GTK_BOX(vbox), g_bet_box, FALSE, FALSE, 5);

    g_action_box = gtk_box_new(GTK_ORIENTATION_HORIZONTAL, 15);
    gtk_widget_set_halign(g_action_box, GTK_ALIGN_CENTER);

    GtkWidget *btn_hit = gtk_button_new_with_label("Lapkérés (Hit)");
    g_signal_connect(btn_hit, "clicked", G_CALLBACK(on_hit_clicked), NULL);
    gtk_box_pack_start(GTK_BOX(g_action_box), btn_hit, FALSE, FALSE, 0);

    GtkWidget *btn_stand = gtk_button_new_with_label("Megállás (Stand)");
    g_signal_connect(btn_stand, "clicked", G_CALLBACK(on_stand_clicked), NULL);
    gtk_box_pack_start(GTK_BOX(g_action_box), btn_stand, FALSE, FALSE, 0);

    g_btn_double = gtk_button_new_with_label("Duplázás (Double)");
    g_signal_connect(g_btn_double, "clicked", G_CALLBACK(on_double_clicked), NULL);
    gtk_box_pack_start(GTK_BOX(g_action_box), g_btn_double, FALSE, FALSE, 0);
    gtk_box_pack_start(GTK_BOX(vbox), g_action_box, FALSE, FALSE, 5);

    gtk_widget_show_all(g_window);
    gtk_widget_set_visible(g_action_box, FALSE);

    gtk_main();
    return 0;
}
