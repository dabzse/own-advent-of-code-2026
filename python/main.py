#!/usr/bin/env python3

"""
Blackjack (21) - Python CLI Implementation
Classic Casino Rules with Multi-player Table:
- Selectable shoe: 1 deck (52 cards, default) or 4 decks (208 cards)
- 3 players at table: X (Bot), You (Player), Z (Bot) vs Dealer
- Blackjack pays 3:2, Dealer stands on 17+
- Hit, Stand, Double Down
- ANSI card visuals & bankroll tracking
"""

import random
import time

# ANSI Color Codes
RESET = "\033[0m"
BOLD = "\033[1m"
DIM = "\033[2m"
RED = "\033[31m"
GREEN = "\033[32m"
YELLOW = "\033[33m"
BLUE = "\033[34m"
MAGENTA = "\033[35m"
CYAN = "\033[36m"
WHITE = "\033[37m"
GRAY = "\033[90m"

SUIT_SYMBOLS = {
    "Spades": "♠",
    "Hearts": "♥",
    "Diamonds": "♦",
    "Clubs": "♣"
}

SUIT_COLORS = {
    "Spades": WHITE,
    "Clubs": WHITE,
    "Hearts": RED,
    "Diamonds": RED
}

RANKS = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]


class Card:
    def __init__(self, rank: str, suit: str):
        self.rank = rank
        self.suit = suit

    @property
    def value(self) -> int:
        if self.rank in ["J", "Q", "K"]:
            return 10
        elif self.rank == "A":
            return 11
        else:
            return int(self.rank)

    @property
    def symbol(self) -> str:
        return SUIT_SYMBOLS.get(self.suit, "?")

    @property
    def color(self) -> str:
        return SUIT_COLORS.get(self.suit, WHITE)

    def __str__(self) -> str:
        return f"{self.rank}{self.symbol}"


class Deck:
    def __init__(self, num_decks: int = 1):
        self.num_decks = num_decks
        self.cards: list[Card] = []
        self.reset()

    def reset(self):
        self.cards = [
            Card(rank, suit)
            for _ in range(self.num_decks)
            for suit in SUIT_SYMBOLS
            for rank in RANKS
        ]
        random.SystemRandom().shuffle(self.cards)

    def draw(self) -> Card:
        min_cards = 15 if self.num_decks == 1 else 20
        if len(self.cards) < min_cards:
            self.reset()
        return self.cards.pop()


class Hand:
    def __init__(self):
        self.cards: list[Card] = []

    def add_card(self, card: Card):
        self.cards.append(card)

    def clear(self):
        self.cards = []

    @property
    def score(self) -> int:
        total = sum(c.value for c in self.cards)
        aces = sum(1 for c in self.cards if c.rank == "A")
        while total > 21 and aces > 0:
            total -= 10
            aces -= 1
        return total

    @property
    def is_blackjack(self) -> bool:
        return len(self.cards) == 2 and self.score == 21

    @property
    def is_busted(self) -> bool:
        return self.score > 21


def render_cards(cards: list[Card], hide_first: bool = False) -> str:
    """Renders cards horizontally as ASCII art."""
    if not cards:
        return ""

    lines = ["", "", "", "", ""]
    for i, card in enumerate(cards):
        if i == 1 and hide_first:
            lines[0] += f"{GRAY}┌─────┐{RESET} "
            lines[1] += f"{GRAY}│░░░░░│{RESET} "
            lines[2] += f"{GRAY}│░ ? ░│{RESET} "
            lines[3] += f"{GRAY}│░░░░░│{RESET} "
            lines[4] += f"{GRAY}└─────┘{RESET} "
        else:
            c = card.color
            r = card.rank
            s = card.symbol
            r_left = f"{r:<2}"
            r_right = f"{r:>2}"
            lines[0] += f"{WHITE}┌─────┐{RESET} "
            lines[1] += f"{WHITE}│{c}{r_left}   {WHITE}│{RESET} "
            lines[2] += f"{WHITE}│  {c}{s}{WHITE}  │{RESET} "
            lines[3] += f"{WHITE}│   {c}{r_right}{WHITE}│{RESET} "
            lines[4] += f"{WHITE}└─────┘{RESET} "

    return "\n".join(lines)


class BlackjackGame:
    def __init__(self, starting_chips: int = 1000):
        self.chips = starting_chips
        self.num_decks = 1
        self.deck = Deck(num_decks=1)
        self.dealer_hand = Hand()
        self.x_hand = Hand()
        self.player_hand = Hand()
        self.z_hand = Hand()
        self.current_bet = 0

    def print_banner(self):
        print(f"{CYAN}{BOLD}")
        print("╔═════════════════════════════════════════════════════════════╗")
        print("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║")
        print("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║")
        print("║               Blackjack kifizetés aránya: 3:2               ║")
        print("╚═════════════════════════════════════════════════════════════╝")
        print(f"{RESET}")

    def select_decks(self):
        raw = input("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ").strip()
        self.num_decks = 4 if raw == "4" else 1
        self.deck = Deck(num_decks=self.num_decks)
        print(f"{GREEN}Kiválasztva: {self.num_decks} pakli ({self.num_decks * 52} lap).{RESET}")

    def show_table(self, hide_dealer: bool = True):
        print("\n" + "═" * 65)
        # Dealer hand
        if hide_dealer:
            print(f"{BOLD}Osztó (Dealer) keze:{RESET} [1 rejtett lap]")
            print(render_cards(self.dealer_hand.cards, hide_first=True))
            if len(self.dealer_hand.cards) >= 1:
                visible_card = self.dealer_hand.cards[0]
                print(f"{DIM}Látható lap: {visible_card.rank}{visible_card.symbol} ({visible_card.value} pont){RESET}")
        else:
            print(f"{BOLD}Osztó (Dealer) keze:{RESET} {YELLOW}{self.dealer_hand.score} pont{RESET}")
            print(render_cards(self.dealer_hand.cards, hide_first=False))

        print("-" * 65)
        # X (Bot) hand
        print(f"{BOLD}X (Gép):{RESET} {YELLOW}{self.x_hand.score} pont{RESET}")
        print(render_cards(self.x_hand.cards, hide_first=False))

        print("-" * 65)
        # Player hand
        print(f"{BOLD}Játékos (Te) keze:{RESET} {YELLOW}{self.player_hand.score} pont{RESET}  |  {GREEN}Tét: ${self.current_bet}{RESET}")
        print(render_cards(self.player_hand.cards, hide_first=False))

        print("-" * 65)
        # Z (Bot) hand
        print(f"{BOLD}Z (Gép):{RESET} {YELLOW}{self.z_hand.score} pont{RESET}")
        print(render_cards(self.z_hand.cards, hide_first=False))
        print("═" * 65)

    def place_bet(self) -> bool:
        print(f"\n{BOLD}Egyenleged (Chips): {GREEN}${self.chips}{RESET}")
        while True:
            try:
                raw = input(f"Add meg a téted (10 - {self.chips}, vagy 'q' kilépéshez) [alapértelmezett: 50]: ").strip()
                if raw.lower() == 'q':
                    return False
                if raw == "":
                    bet = min(50, self.chips)
                else:
                    bet = int(raw)

                if bet < 10:
                    print(f"{RED}A minimális tét $10!{RESET}")
                elif bet > self.chips:
                    print(f"{RED}Nincs elegendő zsetonod! Maximális tét: ${self.chips}{RESET}")
                else:
                    self.current_bet = bet
                    self.chips -= bet
                    return True
            except ValueError:
                print(f"{RED}Kérlek érvényes egész számot adj meg!{RESET}")

    def check_rebuy(self) -> bool:
        if self.chips < 10:
            print(f"\n{RED}{BOLD}Elfogyott a zsetonod!{RESET}")
            rebuy = input("Szeretnél újratölteni $1000-t? (i/n) [i]: ").strip().lower()
            if rebuy in ['', 'i', 'y', 'igen', 'yes']:
                self.chips = 1000
                print(f"{GREEN}Egyenleg feltöltve: $1000!{RESET}")
                return True
            return False
        return True

    def bot_play(self, name: str, hand: Hand, dealer_upcard_val: int):
        print(f"\n{YELLOW}--- {name} (Gép) köre ---{RESET}")
        while hand.score < 21:
            score = hand.score
            hit = False
            if score < 12:
                hit = True
            elif score <= 16:
                hit = (dealer_upcard_val >= 7)
            else:
                break

            if hit:
                time.sleep(0.5)
                card = self.deck.draw()
                hand.add_card(card)
                print(f"{name} lapot húz: {card.color}{card}{RESET} (Összesen: {hand.score} pont)")
            else:
                break

        if hand.is_busted:
            print(f"{RED}{name} besokallt ({hand.score} pont)!{RESET}")
        else:
            print(f"{DIM}{name} megáll ({hand.score} pontnál).{RESET}")

    def handle_hit(self) -> dict:
        card = self.deck.draw()
        self.player_hand.add_card(card)
        print(f"\nHúzott lapod: {card.color}{card}{RESET}")
        self.show_table(hide_dealer=True)

        if self.player_hand.is_busted:
            print(f"\n{RED}{BOLD}Besokalltál (Bust)! Pontszám: {self.player_hand.score}. Vesztettél: -${self.current_bet}{RESET}")
            return {"ended": True, "busted": True}
        if self.player_hand.score == 21:
            print(f"{GREEN}Elérted a 21-et! Automatikus megállás.{RESET}")
            return {"ended": True, "busted": False}
        return {"ended": False, "busted": False}

    def handle_double(self) -> bool:
        self.chips -= self.current_bet
        self.current_bet *= 2
        print(f"\n{YELLOW}Tét megduplázva! Új téted: ${self.current_bet}{RESET}")
        card = self.deck.draw()
        self.player_hand.add_card(card)
        print(f"Húzott lapod: {card.color}{card}{RESET}")
        self.show_table(hide_dealer=True)

        if self.player_hand.is_busted:
            print(f"\n{RED}{BOLD}Besokalltál a duplázás után! Pontszám: {self.player_hand.score}. Vesztettél: -${self.current_bet}{RESET}")
            return True
        return False

    def player_turn(self) -> bool:
        can_double = self.chips >= self.current_bet and len(self.player_hand.cards) == 2
        while True:
            options = ["(H) Lapkérés [Hit]", "(S) Megállás [Stand]"]
            if can_double:
                options.append("(D) Duplázás [Double Down]")

            prompt = f"\nMit lépsz? [{'/'.join(options)}]: "
            action = input(prompt).strip().lower()

            if action in ['h', 'hit']:
                can_double = False
                res = self.handle_hit()
                if res["ended"]:
                    return res["busted"]
            elif action in ['s', 'stand']:
                return False
            elif action in ['d', 'double'] and can_double:
                return self.handle_double()
            else:
                print(f"{RED}Érvénytelen választás!{RESET}")

    def dealer_turn(self):
        print(f"\n{CYAN}{BOLD}Az osztó következik...{RESET}")
        self.show_table(hide_dealer=False)

        while self.dealer_hand.score < 17:
            time.sleep(0.6)
            card = self.deck.draw()
            self.dealer_hand.add_card(card)
            print(f"Az osztó húz egy lapot: {card.color}{card}{RESET}")
            self.show_table(hide_dealer=False)

    def evaluate_round(self):
        d_score = self.dealer_hand.score
        d_bust = self.dealer_hand.is_busted
        d_bj = self.dealer_hand.is_blackjack

        print("\n" + "═" * 25 + " ASZTAL EREDMÉNYEK " + "═" * 25)
        self._print_seat_result("X (Gép)", self.x_hand, d_score, d_bust, d_bj, is_human=False)
        self._print_seat_result("Játékos (Te)", self.player_hand, d_score, d_bust, d_bj, is_human=True)
        self._print_seat_result("Z (Gép)", self.z_hand, d_score, d_bust, d_bj, is_human=False)

    def _compute_seat_outcome(
        self, score: int, is_busted: bool, is_bj: bool, d_score: int, d_bust: bool, d_bj: bool
    ) -> tuple[str, int]:
        if is_busted:
            return f"{RED}Besokallt ({score} pont) - Vesztett{RESET}", 0
        if is_bj and d_bj:
            return f"{YELLOW}Mindkét félnek Blackjackje van! Döntetlen (Push)!{RESET}", self.current_bet
        if is_bj:
            profit = int(self.current_bet * 1.5)
            return f"{GREEN}{BOLD}★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!{RESET}", self.current_bet + profit
        if d_bj:
            return f"{RED}Az osztónak Blackjackje van - Vesztett.{RESET}", 0
        if d_bust:
            return f"{GREEN}Nyert! Az osztó besokallt ({score} vs {d_score}).{RESET}", self.current_bet * 2
        if score > d_score:
            return f"{GREEN}Nyert! ({score} vs {d_score}).{RESET}", self.current_bet * 2
        if d_score > score:
            return f"{RED}Vesztett ({score} vs {d_score}).{RESET}", 0
        return f"{YELLOW}Döntetlen (Push, {score} pont egyenlő).{RESET}", self.current_bet

    def _print_seat_result(self, name: str, hand: Hand, d_score: int, d_bust: bool, d_bj: bool, is_human: bool):
        message, payout = self._compute_seat_outcome(
            hand.score, hand.is_busted, hand.is_blackjack, d_score, d_bust, d_bj
        )
        print(f"{name}: {message}")
        if is_human:
            self.chips += payout

    def play_round(self) -> bool:
        if not self.check_rebuy() or not self.place_bet():
            return False

        self.dealer_hand.clear()
        self.x_hand.clear()
        self.player_hand.clear()
        self.z_hand.clear()

        # Deal 2 cards each
        self.x_hand.add_card(self.deck.draw())
        self.player_hand.add_card(self.deck.draw())
        self.z_hand.add_card(self.deck.draw())
        self.dealer_hand.add_card(self.deck.draw())

        self.x_hand.add_card(self.deck.draw())
        self.player_hand.add_card(self.deck.draw())
        self.z_hand.add_card(self.deck.draw())
        self.dealer_hand.add_card(self.deck.draw())

        self.show_table(hide_dealer=True)

        dealer_upcard_val = self.dealer_hand.cards[0].value

        # Bot X plays turn
        self.bot_play("X", self.x_hand, dealer_upcard_val)

        # Player plays turn
        player_busted = self.player_turn()

        # Bot Z plays turn
        self.bot_play("Z", self.z_hand, dealer_upcard_val)

        # Dealer turn if anyone is alive
        anyone_alive = not self.x_hand.is_busted or not player_busted or not self.z_hand.is_busted
        if anyone_alive:
            self.dealer_turn()
        else:
            self.show_table(hide_dealer=False)

        self.evaluate_round()
        return True

    def start(self):
        self.print_banner()
        self.select_decks()

        while True:
            if not self.play_round():
                break
            print(f"\n{BOLD}Jelenlegi egyenleged: {GREEN}${self.chips}{RESET}")
            ans = input("\nSzeretnél még egy kört játszani? (i/n) [i]: ").strip().lower()
            if ans in ['n', 'nem', 'no', 'q']:
                break
        print(f"\n{CYAN}Köszönjük a játékot! Végső egyenleged: ${self.chips}. Viszlát!\n{RESET}")


if __name__ == "__main__":
    game = BlackjackGame()
    game.start()
