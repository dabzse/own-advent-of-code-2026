#!/usr/bin/env python3

"""
Blackjack (21) - Python Tkinter GUI Implementation
Classic Casino Rules with Multi-player Table:
- Selectable shoe: 1 deck (52 cards, default) or 4 decks (208 cards)
- 3 players at table: X (Bot), You (Player), Z (Bot) vs Dealer
- Blackjack pays 3:2, Dealer stands on 17+
- Hit, Stand, Double Down
- Canvas-rendered cards, chips and bankroll tracking
"""

import random
import tkinter as tk
from tkinter import messagebox

SUIT_SYMBOLS = {
    "Spades": "♠",
    "Hearts": "♥",
    "Diamonds": "♦",
    "Clubs": "♣"
}

RANKS = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
STATUS_WAITING = "Várakozás..."


class Card:
    def __init__(self, rank: str, suit: str):
        self.rank = rank
        self.suit = suit

    @property
    def value(self) -> int:
        if self.rank in ["J", "Q", "K"]:
            return 10
        if self.rank == "A":
            return 11
        return int(self.rank)

    @property
    def is_red(self) -> bool:
        return self.suit in ["Hearts", "Diamonds"]

    @property
    def symbol(self) -> str:
        return SUIT_SYMBOLS.get(self.suit, "?")


class Shoe:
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


def calculate_score(hand: list[Card]) -> int:
    total = sum(c.value for c in hand)
    aces = sum(1 for c in hand if c.rank == "A")
    while total > 21 and aces > 0:
        total -= 10
        aces -= 1
    return total


class BlackjackGUI(tk.Tk):
    def __init__(self):
        super().__init__()
        self.title("♠ ♥ Blackjack Casino (21) ♦ ♣")
        self.geometry("980x740")
        self.minsize(920, 700)
        self.configure(bg="#072e1a")

        self.num_decks = 1
        self.shoe = Shoe(1)
        self.chips = 1000
        self.current_bet = 50

        self.dealer_hand: list[Card] = []
        self.x_hand: list[Card] = []
        self.player_hand: list[Card] = []
        self.z_hand: list[Card] = []

        self.status_x = STATUS_WAITING
        self.status_player = STATUS_WAITING
        self.status_z = STATUS_WAITING

        self.hide_dealer = True
        self.in_round = False

        self._build_ui()
        self._update_status()

    def _build_ui(self):
        # Header
        header = tk.Frame(self, bg="#072e1a")
        header.pack(fill=tk.X, pady=(12, 4))

        title = tk.Label(
            header,
            text="♠ BLACKJACK CASINO ♦",
            font=("Helvetica", 20, "bold"),
            fg="#f3e5ab",
            bg="#072e1a"
        )
        title.pack()

        self.subtitle = tk.Label(
            header,
            text="Osztó 17-nél megáll • Blackjack 3:2-t fizet • 1 pakli (52 lap)",
            font=("Helvetica", 10),
            fg="#a3c9a8",
            bg="#072e1a"
        )
        self.subtitle.pack()

        # Canvas for card table
        self.canvas = tk.Canvas(
            self,
            bg="#0d4a2b",
            highlightthickness=2,
            highlightbackground="#d4af37"
        )
        self.canvas.pack(fill=tk.BOTH, expand=True, padx=16, pady=8)

        # Message Banner
        self.banner = tk.Label(
            self,
            text="Válassz paklit, tegyél tétet és kattints az Osztás gombra!",
            font=("Helvetica", 12, "bold"),
            fg="#ffffff",
            bg="#072e1a"
        )
        self.banner.pack(pady=4)

        # Status Bar (Chips, Deck Selector, Bet)
        status_bar = tk.Frame(self, bg="#072e1a")
        status_bar.pack(fill=tk.X, padx=24, pady=4)

        self.lbl_chips = tk.Label(
            status_bar,
            text=f"Zsetonod: ${self.chips}",
            font=("Helvetica", 13, "bold"),
            fg="#81c784",
            bg="#072e1a"
        )
        self.lbl_chips.pack(side=tk.LEFT)

        # Deck selector in center of status bar
        deck_frame = tk.Frame(status_bar, bg="#072e1a")
        deck_frame.pack(side=tk.LEFT, expand=True)

        tk.Label(
            deck_frame, text="Pakli: ", font=("Helvetica", 11),
            fg="#cfd8dc", bg="#072e1a"
        ).pack(side=tk.LEFT, padx=(0, 4))

        self.btn_deck1 = tk.Button(
            deck_frame, text="1 pakli (52 lap)", font=("Helvetica", 9, "bold"),
            bg="#d4af37", fg="#000", relief=tk.FLAT, cursor="hand2",
            command=lambda: self._set_decks(1)
        )
        self.btn_deck1.pack(side=tk.LEFT, padx=3)

        self.btn_deck4 = tk.Button(
            deck_frame, text="4 pakli (208 lap)", font=("Helvetica", 9, "bold"),
            bg="#37474f", fg="#fff", relief=tk.FLAT, cursor="hand2",
            command=lambda: self._set_decks(4)
        )
        self.btn_deck4.pack(side=tk.LEFT, padx=3)

        self.lbl_bet = tk.Label(
            status_bar,
            text=f"Téted: ${self.current_bet}",
            font=("Helvetica", 13, "bold"),
            fg="#f3e5ab",
            bg="#072e1a"
        )
        self.lbl_bet.pack(side=tk.RIGHT)

        # Controls Container
        self.ctrl_frame = tk.Frame(self, bg="#072e1a")
        self.ctrl_frame.pack(fill=tk.X, pady=(4, 12))

        # Betting controls
        self.bet_frame = tk.Frame(self.ctrl_frame, bg="#072e1a")
        self.bet_frame.pack()

        btn_style = {
            "font": ("Helvetica", 11, "bold"),
            "width": 6,
            "relief": tk.RAISED,
            "cursor": "hand2"
        }

        self.btn_sub25 = tk.Button(
            self.bet_frame, text="-25", bg="#37474f", fg="#fff",
            command=lambda: self._adjust_bet(-25), **btn_style
        )
        self.btn_sub25.pack(side=tk.LEFT, padx=5)

        self.btn_add25 = tk.Button(
            self.bet_frame, text="+25", bg="#37474f", fg="#fff",
            command=lambda: self._adjust_bet(25), **btn_style
        )
        self.btn_add25.pack(side=tk.LEFT, padx=5)

        self.btn_add100 = tk.Button(
            self.bet_frame, text="+100", bg="#37474f", fg="#fff",
            command=lambda: self._adjust_bet(100), **btn_style
        )
        self.btn_add100.pack(side=tk.LEFT, padx=5)

        self.btn_deal = tk.Button(
            self.bet_frame,
            text="OSZTÁS",
            bg="#d4af37",
            fg="#000000",
            font=("Helvetica", 12, "bold"),
            width=12,
            relief=tk.RAISED,
            cursor="hand2",
            command=self._start_round
        )
        self.btn_deal.pack(side=tk.LEFT, padx=15)

        # Action controls (Hit, Stand, Double)
        self.action_frame = tk.Frame(self.ctrl_frame, bg="#072e1a")

        self.btn_hit = tk.Button(
            self.action_frame,
            text="Lapkérés (Hit)",
            bg="#2e7d32",
            fg="#ffffff",
            font=("Helvetica", 11, "bold"),
            width=14,
            cursor="hand2",
            command=self._player_hit
        )
        self.btn_hit.pack(side=tk.LEFT, padx=8)

        self.btn_stand = tk.Button(
            self.action_frame,
            text="Megállás (Stand)",
            bg="#c62828",
            fg="#ffffff",
            font=("Helvetica", 11, "bold"),
            width=14,
            cursor="hand2",
            command=self._player_stand
        )
        self.btn_stand.pack(side=tk.LEFT, padx=8)

        self.btn_double = tk.Button(
            self.action_frame,
            text="Duplázás (Double)",
            bg="#0277bd",
            fg="#ffffff",
            font=("Helvetica", 11, "bold"),
            width=14,
            cursor="hand2",
            command=self._player_double
        )
        self.btn_double.pack(side=tk.LEFT, padx=8)

        self.canvas.bind("<Configure>", lambda e: self._render_table())

    def _set_decks(self, count: int):
        if self.in_round:
            return
        self.num_decks = count
        self.shoe = Shoe(count)
        if count == 1:
            self.btn_deck1.config(bg="#d4af37", fg="#000")
            self.btn_deck4.config(bg="#37474f", fg="#fff")
        else:
            self.btn_deck1.config(bg="#37474f", fg="#fff")
            self.btn_deck4.config(bg="#d4af37", fg="#000")
        self.subtitle.config(text=f"Osztó 17-nél megáll • Blackjack 3:2-t fizet • {count} pakli ({count * 52} lap)")

    def _adjust_bet(self, delta: int):
        if self.in_round:
            return
        new_bet = self.current_bet + delta
        new_bet = max(new_bet, 10)
        if new_bet > self.chips:
            new_bet = max(10, self.chips)
        self.current_bet = new_bet
        self._update_status()

    def _update_status(self):
        self.lbl_chips.config(text=f"Zsetonod: ${self.chips}")
        self.lbl_bet.config(text=f"Téted: ${self.current_bet}")

    def _render_card(self, x: int, y: int, card: Card, hidden: bool = False, small: bool = False):
        w, h = (62, 88) if small else (74, 105)
        # Drop shadow
        self.canvas.create_rectangle(
            x + 3, y + 3, x + w + 3, y + h + 3,
            fill="#051c10", outline=""
        )
        if hidden:
            # Card back pattern
            self.canvas.create_rectangle(
                x, y, x + w, y + h,
                fill="#1a253a", outline="#ffffff", width=2
            )
            self.canvas.create_text(
                x + w // 2, y + h // 2,
                text="♠", font=("Helvetica", 24),
                fill="#4a607a"
            )
            return

        # Card face
        self.canvas.create_rectangle(
            x, y, x + w, y + h,
            fill="#ffffff", outline="#b0bec5", width=1
        )
        color = "#d32f2f" if card.is_red else "#212121"

        # Top-left rank & suit
        self.canvas.create_text(
            x + 8, y + 12,
            text=f"{card.rank}{card.symbol}",
            font=("Helvetica", 9 if small else 10, "bold"),
            fill=color,
            anchor="w"
        )
        # Center symbol
        self.canvas.create_text(
            x + w // 2, y + h // 2,
            text=card.symbol,
            font=("Helvetica", 22 if small else 26),
            fill=color
        )
        # Bottom-right rank
        self.canvas.create_text(
            x + w - 8, y + h - 12,
            text=card.rank,
            font=("Helvetica", 9 if small else 10, "bold"),
            fill=color,
            anchor="e"
        )

    def _render_table(self):
        self.canvas.delete("all")
        width = self.canvas.winfo_width()
        if width < 100:
            return

        # 1. Dealer section (Top center)
        d_score_str = "?"
        if not self.hide_dealer and self.dealer_hand:
            d_score_str = str(calculate_score(self.dealer_hand))
        elif self.dealer_hand:
            d_score_str = str(self.dealer_hand[0].value)

        dealer_cx = width // 2
        self.canvas.create_text(
            dealer_cx, 22,
            text=f"Osztó (Dealer) – {d_score_str} pont",
            font=("Helvetica", 13, "bold"),
            fill="#f3e5ab"
        )

        d_count = len(self.dealer_hand)
        d_start_x = dealer_cx - (d_count * 82) // 2
        for i, card in enumerate(self.dealer_hand):
            is_hid = (i == 1 and self.hide_dealer)
            self._render_card(d_start_x + i * 82, 42, card, is_hid)

        # 2. Bottom Row: 3 Seats (X, Player, Z)
        col_w = (width - 40) // 3
        y_label = 175
        y_cards = 205
        y_status = 325

        # Col 0: X (Gép)
        x_left = 20
        x_score_str = str(calculate_score(self.x_hand)) if self.x_hand else "0"
        self.canvas.create_rectangle(
            x_left, y_label - 10, x_left + col_w - 10, y_status + 30,
            fill="#092515", outline="#4a607a", width=1
        )
        self.canvas.create_text(
            x_left + 15, y_label + 5,
            text=f"X (Gép): {x_score_str} pont",
            font=("Helvetica", 11, "bold"),
            fill="#a3c9a8", anchor="w"
        )
        for i, card in enumerate(self.x_hand):
            self._render_card(x_left + 15 + i * 55, y_cards, card, False, small=True)
        self.canvas.create_text(
            x_left + (col_w - 10) // 2, y_status + 12,
            text=self.status_x,
            font=("Helvetica", 10, "bold"),
            fill="#ffffff"
        )

        # Col 1: Játékos (Te) - Gold highlighted
        p_left = 20 + col_w
        p_score_str = str(calculate_score(self.player_hand)) if self.player_hand else "0"
        self.canvas.create_rectangle(
            p_left, y_label - 10, p_left + col_w - 10, y_status + 30,
            fill="#0d3820", outline="#d4af37", width=2
        )
        self.canvas.create_text(
            p_left + 15, y_label + 5,
            text=f"Játékos (Te): {p_score_str} pont",
            font=("Helvetica", 12, "bold"),
            fill="#f3e5ab", anchor="w"
        )
        for i, card in enumerate(self.player_hand):
            self._render_card(p_left + 15 + i * 58, y_cards, card, False, small=True)
        self.canvas.create_text(
            p_left + (col_w - 10) // 2, y_status + 12,
            text=self.status_player,
            font=("Helvetica", 10, "bold"),
            fill="#f3e5ab"
        )

        # Col 2: Z (Gép)
        z_left = 20 + col_w * 2
        z_score_str = str(calculate_score(self.z_hand)) if self.z_hand else "0"
        self.canvas.create_rectangle(
            z_left, y_label - 10, z_left + col_w - 10, y_status + 30,
            fill="#092515", outline="#4a607a", width=1
        )
        self.canvas.create_text(
            z_left + 15, y_label + 5,
            text=f"Z (Gép): {z_score_str} pont",
            font=("Helvetica", 11, "bold"),
            fill="#a3c9a8", anchor="w"
        )
        for i, card in enumerate(self.z_hand):
            self._render_card(z_left + 15 + i * 55, y_cards, card, False, small=True)
        self.canvas.create_text(
            z_left + (col_w - 10) // 2, y_status + 12,
            text=self.status_z,
            font=("Helvetica", 10, "bold"),
            fill="#ffffff"
        )

    def _play_bot(self, hand: list[Card], dealer_upcard_val: int) -> str:
        while calculate_score(hand) < 21:
            score = calculate_score(hand)
            hit = False
            if score < 12:
                hit = True
            elif score <= 16:
                hit = (dealer_upcard_val >= 7)
            else:
                break

            if hit:
                hand.append(self.shoe.draw())
            else:
                break

        score = calculate_score(hand)
        if score > 21:
            return f"Besokallt ({score})"
        return f"Megállt ({score} pont)"

    def _start_round(self):
        if self.chips < 10:
            if messagebox.askyesno("Elfogyott a pénz", "A zsetonjaid elfogytak! Újratöltesz $1000-t?"):
                self.chips = 1000
                self._update_status()
            else:
                self.destroy()
                return

        self.current_bet = min(self.current_bet, self.chips)
        self.chips -= self.current_bet
        self._update_status()

        self.in_round = True
        self.hide_dealer = True

        # Deal 2 cards each
        self.x_hand = [self.shoe.draw(), self.shoe.draw()]
        self.player_hand = [self.shoe.draw(), self.shoe.draw()]
        self.z_hand = [self.shoe.draw(), self.shoe.draw()]
        self.dealer_hand = [self.shoe.draw(), self.shoe.draw()]

        dealer_upcard_val = self.dealer_hand[0].value

        # Bot X plays turn
        self.status_x = self._play_bot(self.x_hand, dealer_upcard_val)
        self.status_player = "Te következel!"
        self.status_z = STATUS_WAITING

        self.bet_frame.pack_forget()
        self.action_frame.pack()
        self.btn_double.config(state=tk.NORMAL if self.chips >= self.current_bet else tk.DISABLED)

        self.banner.config(text="Te következel! Hit, Stand vagy Double?", fg="#ffffff")
        self._render_table()

        # Check natural blackjacks
        p_bj = calculate_score(self.player_hand) == 21
        d_bj = calculate_score(self.dealer_hand) == 21

        if p_bj or d_bj:
            self._end_round()

    def _player_hit(self):
        if not self.in_round:
            return
        self.player_hand.append(self.shoe.draw())
        self.btn_double.config(state=tk.DISABLED)
        self._render_table()

        score = calculate_score(self.player_hand)
        if score > 21:
            self._end_round()
        elif score == 21:
            self._player_stand()

    def _player_double(self):
        if not self.in_round or self.chips < self.current_bet or len(self.player_hand) != 2:
            return
        self.chips -= self.current_bet
        self.current_bet *= 2
        self._update_status()

        self.player_hand.append(self.shoe.draw())
        self._render_table()
        self._end_round()

    def _player_stand(self):
        if not self.in_round:
            return
        self._end_round()

    def _evaluate_seat(self, hand: list[Card], d_score: int, d_bust: bool, d_bj: bool) -> tuple[str, str]:
        score = calculate_score(hand)
        bj = len(hand) == 2 and score == 21

        if score > 21:
            return f"Besokallt ({score})", "#ef5350"
        if bj and d_bj:
            return "Blackjack! Push", "#ffca28"
        if bj:
            return "★ BLACKJACK! ★", "#66bb6a"
        if d_bj:
            return "Osztó BJ - Vesztett", "#ef5350"
        if d_bust:
            return f"Nyert! ({score})", "#66bb6a"
        if score > d_score:
            return f"Nyert! ({score} vs {d_score})", "#66bb6a"
        if score < d_score:
            return f"Vesztett ({score} vs {d_score})", "#ef5350"
        return f"Döntetlen ({score})", "#ffca28"

    def _end_round(self):
        self.in_round = False
        self.hide_dealer = False

        dealer_upcard_val = self.dealer_hand[0].value
        # Bot Z plays turn
        self.status_z = self._play_bot(self.z_hand, dealer_upcard_val)

        p_score = calculate_score(self.player_hand)
        x_score = calculate_score(self.x_hand)
        z_score = calculate_score(self.z_hand)

        anyone_alive = p_score <= 21 or x_score <= 21 or z_score <= 21
        if anyone_alive:
            while calculate_score(self.dealer_hand) < 17:
                self.dealer_hand.append(self.shoe.draw())

        d_score = calculate_score(self.dealer_hand)
        d_bust = d_score > 21
        d_bj = len(self.dealer_hand) == 2 and d_score == 21
        p_bj = len(self.player_hand) == 2 and p_score == 21

        # Evaluate X
        res_x_text, _ = self._evaluate_seat(self.x_hand, d_score, d_bust, d_bj)
        self.status_x = res_x_text

        # Evaluate Z
        res_z_text, _ = self._evaluate_seat(self.z_hand, d_score, d_bust, d_bj)
        self.status_z = res_z_text

        # Evaluate Player
        if p_score > 21:
            self.banner.config(text=f"Besokalltál ({p_score})! Vesztettél: -${self.current_bet}.", fg="#ef5350")
            self.status_player = f"Besokalltál (-${self.current_bet})"
        elif p_bj and d_bj:
            self.banner.config(text="Mindkét félnek Blackjackje van! Döntetlen (Push)!", fg="#ffca28")
            self.status_player = "Blackjack! Döntetlen"
            self.chips += self.current_bet
        elif p_bj:
            profit = int(self.current_bet * 1.5)
            self.banner.config(text=f"★ BLACKJACK! ★ Nyertél: +${profit}!", fg="#66bb6a")
            self.status_player = f"★ Blackjack! ★ (+${profit})"
            self.chips += self.current_bet + profit
        elif d_bj:
            self.banner.config(text=f"Az osztónak Blackjackje van! Vesztettél: -${self.current_bet}.", fg="#ef5350")
            self.status_player = f"Osztó BJ (-${self.current_bet})"
        elif d_bust:
            self.banner.config(text=f"Az osztó besokallt ({d_score})! Nyertél: +${self.current_bet}!", fg="#66bb6a")
            self.status_player = f"Nyertél! (+${self.current_bet})"
            self.chips += self.current_bet * 2
        elif p_score > d_score:
            self.banner.config(text=f"Nyertél ({p_score} vs {d_score})! Nyeremény: +${self.current_bet}!", fg="#66bb6a")
            self.status_player = f"Nyertél! (+${self.current_bet})"
            self.chips += self.current_bet * 2
        elif d_score > p_score:
            self.banner.config(text=f"Az osztó nyert ({d_score} vs {p_score})! Vesztettél: -${self.current_bet}.", fg="#ef5350")
            self.status_player = f"Vesztettél (-${self.current_bet})"
        else:
            self.banner.config(text=f"Döntetlen (Push, {p_score} pont)! Tét visszajár.", fg="#ffca28")
            self.status_player = "Döntetlen (Push)"
            self.chips += self.current_bet

        self._render_table()
        self._update_status()
        self.action_frame.pack_forget()
        self.bet_frame.pack()


if __name__ == "__main__":
    app = BlackjackGUI()
    app.mainloop()
