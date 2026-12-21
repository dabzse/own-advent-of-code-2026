/**
 * Blackjack (21) - C CLI Implementation
 * Standard C11
 * Casino Multi-Player Table:
 * - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 * - ANSI card graphics & bankroll management
 */

#define _DEFAULT_SOURCE
#define _XOPEN_SOURCE 700

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <time.h>
#include <unistd.h>

#define RESET   "\033[0m"
#define BOLD    "\033[1m"
#define DIM     "\033[2m"
#define RED     "\033[31m"
#define GREEN   "\033[32m"
#define YELLOW  "\033[33m"
#define BLUE    "\033[34m"
#define MAGENTA "\033[35m"
#define CYAN    "\033[36m"
#define WHITE   "\033[37m"
#define GRAY    "\033[90m"

typedef struct {
    char rank[4];
    char suit[16];
} Card;

typedef struct {
    Card cards[260];
    int count;
    int num_decks;
} Deck;

typedef struct {
    Card cards[24];
    int count;
} Hand;

const char *SUITS[] = {"Spades", "Hearts", "Diamonds", "Clubs"};
const char *RANKS[] = {"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"};

int get_card_value(const Card *card) {
    if (strcmp(card->rank, "J") == 0 || strcmp(card->rank, "Q") == 0 || strcmp(card->rank, "K") == 0) {
        return 10;
    }
    if (strcmp(card->rank, "A") == 0) {
        return 11;
    }
    return atoi(card->rank);
}

const char *get_card_symbol(const Card *card) {
    if (strcmp(card->suit, "Spades") == 0) return "♠";
    if (strcmp(card->suit, "Hearts") == 0) return "♥";
    if (strcmp(card->suit, "Diamonds") == 0) return "♦";
    if (strcmp(card->suit, "Clubs") == 0) return "♣";
    return "?";
}

const char *get_card_color(const Card *card) {
    if (strcmp(card->suit, "Hearts") == 0 || strcmp(card->suit, "Diamonds") == 0) {
        return RED;
    }
    return WHITE;
}

void init_deck(Deck *deck, int num_decks) {
    deck->num_decks = num_decks;
    deck->count = 0;
    for (int d = 0; d < num_decks; d++) {
        for (int s = 0; s < 4; s++) {
            for (int r = 0; r < 13; r++) {
                Card *c = &deck->cards[deck->count++];
                strncpy(c->suit, SUITS[s], sizeof(c->suit) - 1);
                c->suit[sizeof(c->suit) - 1] = '\0';
                strncpy(c->rank, RANKS[r], sizeof(c->rank) - 1);
                c->rank[sizeof(c->rank) - 1] = '\0';
            }
        }
    }
    for (int i = deck->count - 1; i > 0; i--) {
        int j = rand() % (i + 1);
        Card temp = deck->cards[i];
        deck->cards[i] = deck->cards[j];
        deck->cards[j] = temp;
    }
}

Card draw_card(Deck *deck) {
    int threshold = deck->num_decks * 12;
    if (threshold < 10) threshold = 10;
    if (deck->count < threshold) {
        init_deck(deck, deck->num_decks);
    }
    return deck->cards[--deck->count];
}

void add_card(Hand *hand, Card card) {
    if (hand->count < 24) {
        hand->cards[hand->count++] = card;
    }
}

void clear_hand(Hand *hand) {
    hand->count = 0;
}

int calculate_score(const Hand *hand) {
    int total = 0;
    int aces = 0;
    for (int i = 0; i < hand->count; i++) {
        total += get_card_value(&hand->cards[i]);
        if (strcmp(hand->cards[i].rank, "A") == 0) {
            aces++;
        }
    }
    while (total > 21 && aces > 0) {
        total -= 10;
        aces--;
    }
    return total;
}

int is_blackjack(const Hand *hand) {
    return (hand->count == 2 && calculate_score(hand) == 21);
}

int is_busted(const Hand *hand) {
    return (calculate_score(hand) > 21);
}

void render_cards(const Hand *hand, int hide_second) {
    if (hand->count == 0) return;

    char lines[5][1024];
    for (int r = 0; r < 5; r++) {
        lines[r][0] = '\0';
    }

    for (int i = 0; i < hand->count; i++) {
        if (i == 1 && hide_second) {
            strcat(lines[0], GRAY "┌─────┐" RESET " ");
            strcat(lines[1], GRAY "│░░░░░│" RESET " ");
            strcat(lines[2], GRAY "│░ ? ░│" RESET " ");
            strcat(lines[3], GRAY "│░░░░░│" RESET " ");
            strcat(lines[4], GRAY "└─────┘" RESET " ");
        } else {
            const Card *c = &hand->cards[i];
            const char *col = get_card_color(c);
            const char *sym = get_card_symbol(c);

            char r_left[4], r_right[4];
            if (strlen(c->rank) == 1) {
                snprintf(r_left, sizeof(r_left), "%s ", c->rank);
                snprintf(r_right, sizeof(r_right), " %s", c->rank);
            } else {
                snprintf(r_left, sizeof(r_left), "%s", c->rank);
                snprintf(r_right, sizeof(r_right), "%s", c->rank);
            }

            char buf[256];
            snprintf(buf, sizeof(buf), WHITE "┌─────┐" RESET " ");
            strcat(lines[0], buf);

            snprintf(buf, sizeof(buf), WHITE "│%s%s   " WHITE "│" RESET " ", col, r_left);
            strcat(lines[1], buf);

            snprintf(buf, sizeof(buf), WHITE "│  %s%s" WHITE "  │" RESET " ", col, sym);
            strcat(lines[2], buf);

            snprintf(buf, sizeof(buf), WHITE "│   %s%s" WHITE "│" RESET " ", col, r_right);
            strcat(lines[3], buf);

            snprintf(buf, sizeof(buf), WHITE "└─────┘" RESET " ");
            strcat(lines[4], buf);
        }
    }

    for (int r = 0; r < 5; r++) {
        printf("%s\n", lines[r]);
    }
}

void print_banner(void) {
    printf("%s%s\n", CYAN, BOLD);
    printf("╔═════════════════════════════════════════════════════════════╗\n");
    printf("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║\n");
    printf("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║\n");
    printf("║               Blackjack kifizetés aránya: 3:2               ║\n");
    printf("╚═════════════════════════════════════════════════════════════╝\n");
    printf("%s\n", RESET);
}

int read_line(char *buffer, int size, const char *prompt) {
    printf("%s", prompt);
    fflush(stdout);
    if (!fgets(buffer, size, stdin)) {
        return 0;
    }
    int len = strlen(buffer);
    while (len > 0 && (buffer[len - 1] == '\n' || buffer[len - 1] == '\r' || buffer[len - 1] == ' ')) {
        buffer[--len] = '\0';
    }
    char *p = buffer;
    while (*p == ' ') p++;
    if (p != buffer) {
        memmove(buffer, p, strlen(p) + 1);
    }
    return 1;
}

void select_decks(Deck *deck) {
    char buf[32];
    read_line(buf, sizeof(buf), "Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ");
    int num_decks = (strcmp(buf, "4") == 0) ? 4 : 1;
    init_deck(deck, num_decks);
    printf("%sKiválasztva: %d pakli (%d lap).%s\n", GREEN, num_decks, num_decks * 52, RESET);
}

void show_table(const Hand *x_hand, const Hand *player, const Hand *z_hand, const Hand *dealer, int current_bet, int hide_dealer) {
    printf("\n═════════════════════════════════════════════════════════════════\n");
    if (hide_dealer) {
        printf("%sOsztó (Dealer) keze:%s [1 rejtett lap]\n", BOLD, RESET);
        render_cards(dealer, 1);
        if (dealer->count >= 1) {
            const Card *v = &dealer->cards[0];
            printf("%sLátható lap: %s%s (%d pont)%s\n", DIM, v->rank, get_card_symbol(v), get_card_value(v), RESET);
        }
    } else {
        printf("%sOsztó (Dealer) keze:%s %s%d pont%s\n", BOLD, RESET, YELLOW, calculate_score(dealer), RESET);
        render_cards(dealer, 0);
    }

    printf("-----------------------------------------------------------------\n");
    printf("%sX (Gép):%s %s%d pont%s\n", BOLD, RESET, YELLOW, calculate_score(x_hand), RESET);
    render_cards(x_hand, 0);

    printf("-----------------------------------------------------------------\n");
    printf("%sJátékos (Te) keze:%s %s%d pont%s  |  %sTét: $%d%s\n", BOLD, RESET, YELLOW, calculate_score(player), RESET, GREEN, current_bet, RESET);
    render_cards(player, 0);

    printf("-----------------------------------------------------------------\n");
    printf("%sZ (Gép):%s %s%d pont%s\n", BOLD, RESET, YELLOW, calculate_score(z_hand), RESET);
    render_cards(z_hand, 0);
    printf("═════════════════════════════════════════════════════════════════\n");
}

int place_bet(int *chips, int *current_bet) {
    printf("\n%sEgyenleged (Chips): %s$%d%s\n", BOLD, GREEN, *chips, RESET);
    char buf[64];
    while (1) {
        char prompt[128];
        snprintf(prompt, sizeof(prompt), "Add meg a téted (10 - %d, vagy 'q' kilépéshez) [alapértelmezett: 50]: ", *chips);
        if (!read_line(buf, sizeof(buf), prompt)) {
            return 0;
        }
        if (strcasecmp(buf, "q") == 0) {
            return 0;
        }
        if (strlen(buf) == 0) {
            *current_bet = (*chips < 50) ? *chips : 50;
            *chips -= *current_bet;
            return 1;
        }

        int bet = atoi(buf);
        if (bet < 10) {
            printf("%sA minimális tét $10!%s\n", RED, RESET);
        } else if (bet > *chips) {
            printf("%sNincs elegendő zsetonod! Maximális tét: $%d%s\n", RED, *chips, RESET);
        } else {
            *current_bet = bet;
            *chips -= bet;
            return 1;
        }
    }
}

void bot_play(const char *name, Deck *deck, Hand *hand, int dealer_upcard_val) {
    printf("\n%s--- %s (Gép) köre ---%s\n", YELLOW, name, RESET);
    while (calculate_score(hand) < 21) {
        int score = calculate_score(hand);
        int hit = 0;
        if (score < 12) {
            hit = 1;
        } else if (score <= 16) {
            hit = (dealer_upcard_val >= 7);
        } else {
            break;
        }

        if (hit) {
            usleep(500000);
            Card c = draw_card(deck);
            add_card(hand, c);
            printf("%s lapot húz: %s%s%s%s (Összesen: %d pont)\n", name, get_card_color(&c), c.rank, get_card_symbol(&c), RESET, calculate_score(hand));
        } else {
            break;
        }
    }

    if (is_busted(hand)) {
        printf("%s%s besokallt (%d pont)!%s\n", RED, name, calculate_score(hand), RESET);
    } else {
        printf("%s%s megáll (%d pontnál).%s\n", DIM, name, calculate_score(hand), RESET);
    }
}

void print_seat_result(const char *name, const Hand *hand, int d_score, int d_bust, int d_bj, int is_human, int *chips, int current_bet) {
    int score = calculate_score(hand);
    int bj = is_blackjack(hand);

    if (is_busted(hand)) {
        printf("%s: %sBesokallt (%d pont) - Vesztett%s\n", name, RED, score, RESET);
        return;
    }

    if (bj && d_bj) {
        printf("%s: %sMindkét félnek Blackjackje van! Döntetlen (Push)!%s\n", name, YELLOW, RESET);
        if (is_human) *chips += current_bet;
    } else if (bj) {
        int profit = (int)(current_bet * 1.5);
        printf("%s: %s%s★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!%s\n", name, GREEN, BOLD, RESET);
        if (is_human) *chips += current_bet + profit;
    } else if (d_bj) {
        printf("%s: %sAz osztónak Blackjackje van - Vesztett.%s\n", name, RED, RESET);
    } else if (d_bust) {
        printf("%s: %sNyert! Az osztó besokallt (%d vs %d).%s\n", name, GREEN, score, d_score, RESET);
        if (is_human) *chips += current_bet * 2;
    } else if (score > d_score) {
        printf("%s: %sNyert! (%d vs %d).%s\n", name, GREEN, score, d_score, RESET);
        if (is_human) *chips += current_bet * 2;
    } else if (d_score > score) {
        printf("%s: %sVesztett (%d vs %d).%s\n", name, RED, score, d_score, RESET);
    } else {
        printf("%s: %sDöntetlen (Push, %d pont egyenlő).%s\n", name, YELLOW, score, RESET);
        if (is_human) *chips += current_bet;
    }
}

int play_round(Deck *deck, Hand *x_hand, Hand *player, Hand *z_hand, Hand *dealer, int *chips) {
    if (*chips < 10) {
        printf("\n%s%sElfogyott a zsetonod!%s\n", RED, BOLD, RESET);
        char buf[32];
        if (!read_line(buf, sizeof(buf), "Szeretnél újratölteni $1000-t? (i/n) [i]: ")) {
            return 0;
        }
        if (strlen(buf) == 0 || strcasecmp(buf, "i") == 0 || strcasecmp(buf, "y") == 0 || strcasecmp(buf, "igen") == 0 || strcasecmp(buf, "yes") == 0) {
            *chips = 1000;
            printf("%sEgyenleg feltöltve: $1000!%s\n", GREEN, RESET);
        } else {
            return 0;
        }
    }

    int current_bet = 0;
    if (!place_bet(chips, &current_bet)) {
        return 0;
    }

    clear_hand(x_hand);
    clear_hand(player);
    clear_hand(z_hand);
    clear_hand(dealer);

    for (int i = 0; i < 2; i++) {
        add_card(x_hand, draw_card(deck));
        add_card(player, draw_card(deck));
        add_card(z_hand, draw_card(deck));
        add_card(dealer, draw_card(deck));
    }

    show_table(x_hand, player, z_hand, dealer, current_bet, 1);

    int dealer_upcard_val = get_card_value(&dealer->cards[0]);
    bot_play("X", deck, x_hand, dealer_upcard_val);

    int can_double = (*chips >= current_bet) && (player->count == 2);
    int player_busted = 0;
    char buf[32];
    while (1) {
        char prompt[160];
        if (can_double) {
            snprintf(prompt, sizeof(prompt), "\nMit lépsz? [(H) Lapkérés [Hit]/(S) Megállás [Stand]/(D) Duplázás [Double Down]]: ");
        } else {
            snprintf(prompt, sizeof(prompt), "\nMit lépsz? [(H) Lapkérés [Hit]/(S) Megállás [Stand]]: ");
        }

        if (!read_line(buf, sizeof(buf), prompt)) {
            return 0;
        }

        if (strcasecmp(buf, "h") == 0 || strcasecmp(buf, "hit") == 0) {
            can_double = 0;
            Card c = draw_card(deck);
            add_card(player, c);
            printf("\nHúzott lapod: %s%s%s%s\n", get_card_color(&c), c.rank, get_card_symbol(&c), RESET);
            show_table(x_hand, player, z_hand, dealer, current_bet, 1);

            if (is_busted(player)) {
                printf("\n%s%sBesokalltál (Bust)! Pontszám: %d. Vesztettél: -$%d%s\n", RED, BOLD, calculate_score(player), current_bet, RESET);
                player_busted = 1;
                break;
            }
            if (calculate_score(player) == 21) {
                printf("%sElérted a 21-et! Automatikus megállás.%s\n", GREEN, RESET);
                break;
            }
        } else if (strcasecmp(buf, "s") == 0 || strcasecmp(buf, "stand") == 0) {
            break;
        } else if ((strcasecmp(buf, "d") == 0 || strcasecmp(buf, "double") == 0) && can_double) {
            *chips -= current_bet;
            current_bet *= 2;
            printf("\n%sTét megduplázva! Új téted: $%d%s\n", YELLOW, current_bet, RESET);
            Card c = draw_card(deck);
            add_card(player, c);
            printf("Húzott lapod: %s%s%s%s\n", get_card_color(&c), c.rank, get_card_symbol(&c), RESET);
            show_table(x_hand, player, z_hand, dealer, current_bet, 1);

            if (is_busted(player)) {
                printf("\n%s%sBesokalltál a duplázás után! Pontszám: %d. Vesztettél: -$%d%s\n", RED, BOLD, calculate_score(player), current_bet, RESET);
                player_busted = 1;
            }
            break;
        } else {
            printf("%sÉrvénytelen választás!%s\n", RED, RESET);
        }
    }

    bot_play("Z", deck, z_hand, dealer_upcard_val);

    int anyone_alive = (!is_busted(x_hand)) || (!player_busted) || (!is_busted(z_hand));
    if (anyone_alive) {
        printf("\n%s%sAz osztó következik...%s\n", CYAN, BOLD, RESET);
        show_table(x_hand, player, z_hand, dealer, current_bet, 0);

        while (calculate_score(dealer) < 17) {
            usleep(600000);
            Card c = draw_card(deck);
            add_card(dealer, c);
            printf("Az osztó húz egy lapot: %s%s%s%s\n", get_card_color(&c), c.rank, get_card_symbol(&c), RESET);
            show_table(x_hand, player, z_hand, dealer, current_bet, 0);
        }
    } else {
        show_table(x_hand, player, z_hand, dealer, current_bet, 0);
    }

    int d_score = calculate_score(dealer);
    int d_bust = is_busted(dealer);
    int d_bj = is_blackjack(dealer);

    printf("\n═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════\n");
    print_seat_result("X (Gép)", x_hand, d_score, d_bust, d_bj, 0, chips, current_bet);
    print_seat_result("Játékos (Te)", player, d_score, d_bust, d_bj, 1, chips, current_bet);
    print_seat_result("Z (Gép)", z_hand, d_score, d_bust, d_bj, 0, chips, current_bet);

    return 1;
}

int main(void) {
    srand((unsigned int)time(NULL));

    Deck deck;
    Hand x_hand, player_hand, z_hand, dealer_hand;
    int chips = 1000;

    print_banner();
    select_decks(&deck);

    while (1) {
        if (!play_round(&deck, &x_hand, &player_hand, &z_hand, &dealer_hand, &chips)) {
            break;
        }
        printf("\n%sJelenlegi egyenleged: %s$%d%s\n", BOLD, GREEN, chips, RESET);
        char buf[32];
        if (!read_line(buf, sizeof(buf), "\nSzeretnél még egy kört játszani? (i/n) [i]: ")) {
            break;
        }
        if (strcasecmp(buf, "n") == 0 || strcasecmp(buf, "nem") == 0 || strcasecmp(buf, "no") == 0 || strcasecmp(buf, "q") == 0) {
            break;
        }
    }

    printf("\n%sKöszönjük a játékot! Végső egyenleged: $%d. Viszlát!%s\n\n", CYAN, chips, RESET);
    return 0;
}
