//! Blackjack (21) - Rust Web GUI Implementation
//! Casino Multi-Player Table:
//! - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
//! - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
//! - Blackjack pays 3:2, Dealer stands on 17+
//! - Hit, Stand, Double Down
//! - In-process HTTP server using pure std::net::TcpListener (zero external crates)

use std::io::{BufRead, BufReader, Write};
use std::net::{TcpListener, TcpStream};
use std::process::Command;
use std::sync::{Arc, Mutex};
use std::thread;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

// Pseudo-random generator (pure stdlib)

struct Prng {
    state: u64,
}

impl Prng {
    fn new() -> Self {
        let seed = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .map(|d| d.as_nanos() as u64)
            .unwrap_or(0xCAFE_BABE_DEAD_BEEF);
        let mut prng = Self { state: seed ^ 0x5555_5555_5555_5555 };
        for _ in 0..10 {
            prng.next_u64();
        }
        prng
    }

    fn next_u64(&mut self) -> u64 {
        let mut x = self.state;
        x ^= x >> 12;
        x ^= x << 25;
        x ^= x >> 27;
        self.state = x;
        x.wrapping_mul(0x2545_F491_4F6C_DD1D)
    }

    fn gen_range(&mut self, upper: usize) -> usize {
        if upper <= 1 {
            return 0;
        }
        (self.next_u64() % (upper as u64)) as usize
    }
}

// Card & Shoe

#[derive(Clone, Debug)]
struct Card {
    rank: String,
    suit: String,
}

impl Card {
    fn new(rank: &str, suit: &str) -> Self {
        Self {
            rank: rank.to_string(),
            suit: suit.to_string(),
        }
    }

    fn value(&self) -> usize {
        match self.rank.as_str() {
            "J" | "Q" | "K" => 10,
            "A" => 11,
            _ => self.rank.parse().unwrap_or(0),
        }
    }

    fn symbol(&self) -> &'static str {
        match self.suit.as_str() {
            "Hearts" => "♥",
            "Diamonds" => "♦",
            "Clubs" => "♣",
            _ => "♠",
        }
    }

    fn is_red(&self) -> bool {
        self.suit == "Hearts" || self.suit == "Diamonds"
    }

    fn to_json(&self) -> String {
        format!(
            r#"{{"rank":"{}","suit":"{}","symbol":"{}","isRed":{}}}"#,
            self.rank, self.suit, self.symbol(), self.is_red()
        )
    }
}

struct Shoe {
    cards: Vec<Card>,
    prng: Prng,
    num_decks: usize,
}

impl Shoe {
    fn new(num_decks: usize) -> Self {
        let mut shoe = Self {
            cards: Vec::new(),
            prng: Prng::new(),
            num_decks,
        };
        shoe.reset(num_decks);
        shoe
    }

    fn reset(&mut self, num_decks: usize) {
        self.num_decks = num_decks;
        let suits = ["Spades", "Hearts", "Diamonds", "Clubs"];
        let ranks = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"];
        self.cards.clear();

        for _ in 0..self.num_decks {
            for suit in &suits {
                for rank in &ranks {
                    self.cards.push(Card::new(rank, suit));
                }
            }
        }

        for i in (1..self.cards.len()).rev() {
            let j = self.prng.gen_range(i + 1);
            self.cards.swap(i, j);
        }
    }

    fn draw(&mut self) -> Card {
        let threshold = (self.num_decks * 12).max(10);
        if self.cards.len() < threshold {
            let nd = self.num_decks;
            self.reset(nd);
        }
        self.cards.pop().unwrap_or_else(|| Card::new("A", "Spades"))
    }
}

fn calc_score(hand: &[Card]) -> usize {
    let mut total = hand.iter().map(|c| c.value()).sum::<usize>();
    let mut aces = hand.iter().filter(|c| c.rank == "A").count();
    while total > 21 && aces > 0 {
        total -= 10;
        aces -= 1;
    }
    total
}

fn is_blackjack(hand: &[Card]) -> bool {
    hand.len() == 2 && calc_score(hand) == 21
}

fn cards_to_json(hand: &[Card]) -> String {
    hand.iter().map(|c| c.to_json()).collect::<Vec<_>>().join(",")
}

// Game State

struct GameState {
    shoe: Shoe,
    dealer_hand: Vec<Card>,
    x_hand: Vec<Card>,
    player_hand: Vec<Card>,
    z_hand: Vec<Card>,
    chips: usize,
    current_bet: usize,
    num_decks: usize,
    in_round: bool,
    hide_dealer: bool,
    game_over: bool,
    message: String,
    msg_type: String,
    x_status: String,
    x_status_type: String,
    player_status: String,
    player_status_type: String,
    z_status: String,
    z_status_type: String,
}

impl GameState {
    fn new() -> Self {
        Self {
            shoe: Shoe::new(1),
            dealer_hand: Vec::new(),
            x_hand: Vec::new(),
            player_hand: Vec::new(),
            z_hand: Vec::new(),
            chips: 1000,
            current_bet: 50,
            num_decks: 1,
            in_round: false,
            hide_dealer: true,
            game_over: false,
            message: "Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!".to_string(),
            msg_type: "info".to_string(),
            x_status: String::new(),
            x_status_type: String::new(),
            player_status: String::new(),
            player_status_type: String::new(),
            z_status: String::new(),
            z_status_type: String::new(),
        }
    }

    fn bot_play(shoe: &mut Shoe, hand: &mut Vec<Card>, dealer_upcard_val: usize) {
        while calc_score(hand) < 21 {
            let score = calc_score(hand);
            let hit = if score < 12 {
                true
            } else if score <= 16 {
                dealer_upcard_val >= 7
            } else {
                break;
            };
            if hit {
                hand.push(shoe.draw());
            } else {
                break;
            }
        }
    }

    fn evaluate_bot_seat(hand: &[Card], d_score: usize, d_bust: bool, d_bj: bool) -> (String, String) {
        let score = calc_score(hand);
        let bj = is_blackjack(hand);

        if score > 21 {
            return (format!("Besokallt ({}) - Vesztett", score), "lose".to_string());
        }
        if bj && d_bj {
            return ("Blackjack Push!".to_string(), "push".to_string());
        }
        if bj {
            return ("★ Blackjack Nyert! ★".to_string(), "win".to_string());
        }
        if d_bj {
            return ("Osztó BJ - Vesztett".to_string(), "lose".to_string());
        }
        if d_bust || score > d_score {
            return (format!("Nyert ({} vs {})", score, d_score), "win".to_string());
        }
        if d_score > score {
            return (format!("Vesztett ({} vs {})", score, d_score), "lose".to_string());
        }
        (format!("Döntetlen ({})", score), "push".to_string())
    }

    fn action_deck(&mut self, count: usize) {
        if self.in_round {
            return;
        }
        if count == 1 || count == 4 {
            self.num_decks = count;
            self.shoe.reset(count);
            self.message = format!("Pakliméret beállítva: {} pakli ({} lap).", count, count * 52);
            self.msg_type = "info".to_string();
        }
    }

    fn action_deal(&mut self) {
        if self.chips < 10 {
            self.message = "Nincs elég zsetonod! Kattints az Újratöltés gombra.".to_string();
            self.msg_type = "lose".to_string();
            self.game_over = true;
            return;
        }

        if self.current_bet > self.chips {
            self.current_bet = self.chips;
        }
        self.chips -= self.current_bet;
        self.in_round = true;
        self.hide_dealer = true;
        self.game_over = false;

        self.x_hand.clear();
        self.player_hand.clear();
        self.z_hand.clear();
        self.dealer_hand.clear();

        for _ in 0..2 {
            self.x_hand.push(self.shoe.draw());
            self.player_hand.push(self.shoe.draw());
            self.z_hand.push(self.shoe.draw());
            self.dealer_hand.push(self.shoe.draw());
        }

        let dealer_upcard_val = self.dealer_hand[0].value();
        Self::bot_play(&mut self.shoe, &mut self.x_hand, dealer_upcard_val);
        let x_sc = calc_score(&self.x_hand);
        if x_sc > 21 {
            self.x_status = format!("Besokallt ({})", x_sc);
            self.x_status_type = "lose".to_string();
        } else {
            self.x_status = format!("Megállt ({})", x_sc);
            self.x_status_type = "active".to_string();
        }

        self.player_status = "Te lépsz!".to_string();
        self.player_status_type = "active".to_string();
        self.z_status = "Várakozik...".to_string();
        self.z_status_type = "active".to_string();

        self.message = "Te következel! Hit, Stand vagy Double?".to_string();
        self.msg_type = "info".to_string();

        if is_blackjack(&self.player_hand) || is_blackjack(&self.dealer_hand) {
            self.end_round();
        }
    }

    fn action_hit(&mut self) {
        if !self.in_round {
            return;
        }
        self.player_hand.push(self.shoe.draw());
        if calc_score(&self.player_hand) >= 21 {
            self.end_round();
        }
    }

    fn action_stand(&mut self) {
        if !self.in_round {
            return;
        }
        self.end_round();
    }

    fn action_double(&mut self) {
        if !self.in_round || self.player_hand.len() != 2 || self.chips < self.current_bet {
            return;
        }
        self.chips -= self.current_bet;
        self.current_bet *= 2;
        self.player_hand.push(self.shoe.draw());
        self.end_round();
    }

    fn action_bet(&mut self, delta: i32) {
        if self.in_round {
            return;
        }
        let next = (self.current_bet as i32 + delta).max(10) as usize;
        let next = if next > self.chips {
            if self.chips >= 10 { self.chips } else { 10 }
        } else {
            next
        };
        self.current_bet = next;
    }

    fn action_refill(&mut self) {
        self.chips = 1000;
        self.game_over = false;
        self.message = "Újratöltve: $1000! Jó játékot!".to_string();
        self.msg_type = "info".to_string();
    }

    fn end_round(&mut self) {
        self.in_round = false;
        self.hide_dealer = false;

        let dealer_upcard_val = self.dealer_hand[0].value();
        Self::bot_play(&mut self.shoe, &mut self.z_hand, dealer_upcard_val);

        let p_score = calc_score(&self.player_hand);
        let anyone_alive = calc_score(&self.x_hand) <= 21 || p_score <= 21 || calc_score(&self.z_hand) <= 21;
        if anyone_alive {
            while calc_score(&self.dealer_hand) < 17 {
                self.dealer_hand.push(self.shoe.draw());
            }
        }
        let d_score = calc_score(&self.dealer_hand);
        let d_bust = d_score > 21;
        let d_bj = is_blackjack(&self.dealer_hand);

        let (xs, xst) = Self::evaluate_bot_seat(&self.x_hand, d_score, d_bust, d_bj);
        self.x_status = xs;
        self.x_status_type = xst;

        let (zs, zst) = Self::evaluate_bot_seat(&self.z_hand, d_score, d_bust, d_bj);
        self.z_status = zs;
        self.z_status_type = zst;

        let p_bj = is_blackjack(&self.player_hand);

        if p_score > 21 {
            self.message = format!("Besokalltál ({})! Vesztettél: -${}.", p_score, self.current_bet);
            self.msg_type = "lose".to_string();
            self.player_status = format!("Besokallt ({}) - Vesztett", p_score);
            self.player_status_type = "lose".to_string();
        } else if p_bj && d_bj {
            self.message = "Mindkét félnek Blackjackje van! Döntetlen (Push)!".to_string();
            self.msg_type = "push".to_string();
            self.chips += self.current_bet;
            self.player_status = "Blackjack Döntetlen (Push)".to_string();
            self.player_status_type = "push".to_string();
        } else if p_bj {
            let profit = (self.current_bet as f64 * 1.5) as usize;
            self.message = format!("★ BLACKJACK! ★ Nyertél: +${}!", profit);
            self.msg_type = "win".to_string();
            self.chips += self.current_bet + profit;
            self.player_status = "★ BLACKJACK Nyert (3:2) ★".to_string();
            self.player_status_type = "win".to_string();
        } else if d_bj {
            self.message = format!("Az osztónak Blackjackje van! Vesztettél: -${}.", self.current_bet);
            self.msg_type = "lose".to_string();
            self.player_status = "Osztó Blackjack - Vesztett".to_string();
            self.player_status_type = "lose".to_string();
        } else if d_bust {
            self.message = format!("Az osztó besokallt ({})! Nyertél: +${}!", d_score, self.current_bet);
            self.msg_type = "win".to_string();
            self.chips += self.current_bet * 2;
            self.player_status = format!("Nyert! Osztó besokallt ({})", d_score);
            self.player_status_type = "win".to_string();
        } else if p_score > d_score {
            self.message = format!("Nyertél ({} vs {})! Nyeremény: +${}!", p_score, d_score, self.current_bet);
            self.msg_type = "win".to_string();
            self.chips += self.current_bet * 2;
            self.player_status = format!("Nyert ({} vs {})", p_score, d_score);
            self.player_status_type = "win".to_string();
        } else if d_score > p_score {
            self.message = format!("Az osztó nyert ({} vs {})! Vesztettél: -${}.", d_score, p_score, self.current_bet);
            self.msg_type = "lose".to_string();
            self.player_status = format!("Vesztett ({} vs {})", p_score, d_score);
            self.player_status_type = "lose".to_string();
        } else {
            self.message = format!("Döntetlen (Push, {} pont)! Tét visszajár.", p_score);
            self.msg_type = "push".to_string();
            self.chips += self.current_bet;
            self.player_status = format!("Döntetlen Push ({})", p_score);
            self.player_status_type = "push".to_string();
        }

        if self.chips < 10 {
            self.game_over = true;
        }
    }

    fn to_json(&self) -> String {
        let (d_cards, d_score) = if self.hide_dealer && self.dealer_hand.len() >= 2 {
            let first = self.dealer_hand[0].to_json();
            let hidden = r#"{"rank":"?","suit":"hidden","symbol":"?","isRed":false}"#;
            (format!("{},{}", first, hidden), self.dealer_hand[0].value())
        } else {
            (cards_to_json(&self.dealer_hand), calc_score(&self.dealer_hand))
        };

        format!(
            concat!(
                r#"{{"dealerHand":[{}],"dealerScore":{},"#,
                r#""xSeat":{{"name":"X (Gép)","hand":[{}],"score":{},"status":"{}","statusType":"{}"}},"#,
                r#""playerSeat":{{"name":"Játékos (Te)","hand":[{}],"score":{},"status":"{}","statusType":"{}"}},"#,
                r#""zSeat":{{"name":"Z (Gép)","hand":[{}],"score":{},"status":"{}","statusType":"{}"}},"#,
                r#""chips":{},"currentBet":{},"numDecks":{},"inRound":{},"hideDealer":{},"gameOver":{},"message":"{}","msgType":"{}"}}"#
            ),
            d_cards, d_score,
            cards_to_json(&self.x_hand), calc_score(&self.x_hand), self.x_status, self.x_status_type,
            cards_to_json(&self.player_hand), calc_score(&self.player_hand), self.player_status, self.player_status_type,
            cards_to_json(&self.z_hand), calc_score(&self.z_hand), self.z_status, self.z_status_type,
            self.chips, self.current_bet, self.num_decks, self.in_round, self.hide_dealer, self.game_over, self.message, self.msg_type
        )
    }
}

// Embedded HTML Page

const HTML_PAGE: &str = r#"<!DOCTYPE html>
<html lang="hu">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>♠ ♥ Blackjack Casino (21) ♦ ♣</title>
<meta name="author" content="Mihaly Nyilas, @dabzse, @mny, @mnyilas">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; }
  body { font-family: 'Segoe UI', -apple-system, BlinkMacSystemFont, Roboto, sans-serif;
         background: #072e1a; color: #fff;
         display: flex; flex-direction: column; align-items: center; min-height: 100vh; padding: 12px; }
  h1 { color: #f3e5ab; margin: 10px 0 2px; font-size: 1.6em; }
  .subtitle { color: #a3c9a8; font-size: 0.85em; margin-bottom: 8px; }
  .deck-selector { display: flex; gap: 8px; margin-bottom: 12px; align-items: center; }
  .btn-deck { background: #1b4d32; color: #e0e0e0; border: 1px solid #3d7a55; padding: 6px 14px; border-radius: 6px; cursor: pointer; font-size: 0.85em; font-weight: bold; }
  .btn-deck.active { background: #d4af37; color: #000; border-color: #f3e5ab; }
  .table { background: linear-gradient(180deg, #0d4a2b 0%, #072e1a 100%);
           border: 2px solid #d4af37; border-radius: 12px; width: 940px; max-width: 98vw;
           padding: 18px 20px; box-shadow: 0 8px 24px rgba(0,0,0,0.5); margin-bottom: 12px; }
  .dealer-section { display: flex; flex-direction: column; align-items: center; margin-bottom: 16px; border-bottom: 1px dashed rgba(212,175,55,0.3); padding-bottom: 12px; }
  .players-row { display: grid; grid-template-columns: 1fr 1.15fr 1fr; gap: 14px; }
  .player-container { background: rgba(0,0,0,0.2); border: 1px solid #2e593f; border-radius: 8px; padding: 10px; display: flex; flex-direction: column; align-items: center; }
  .player-container.gold-focus { border: 2px solid #d4af37; background: rgba(212,175,55,0.08); box-shadow: 0 0 12px rgba(212,175,55,0.25); }
  .section-label { color: #f3e5ab; font-weight: bold; font-size: 0.95em; margin-bottom: 6px; text-align: center; }
  .hand { display: flex; gap: 8px; flex-wrap: wrap; min-height: 108px; justify-content: center; align-items: center; }
  .card { width: 70px; height: 102px; border-radius: 7px; position: relative; box-shadow: 2px 3px 6px rgba(0,0,0,0.4); flex-shrink: 0; }
  .card.face { background: #fff; border: 1px solid #b0bec5; }
  .card.back { background: #1a253a; border: 2px solid #fff; display: flex; align-items: center; justify-content: center; }
  .card.back .back-sym { font-size: 26px; color: #4a607a; }
  .card .top-left { position: absolute; top: 4px; left: 5px; font-size: 11px; font-weight: bold; line-height: 1.1; }
  .card .center { position: absolute; top: 50%; left: 50%; transform: translate(-50%, -50%); font-size: 24px; }
  .card .bottom-right { position: absolute; bottom: 4px; right: 5px; font-size: 11px; font-weight: bold; transform: rotate(180deg); line-height: 1.1; }
  .card.red { color: #d32f2f; }
  .card.black { color: #212121; }
  .seat-status { font-size: 0.85em; font-weight: bold; margin-top: 6px; min-height: 1.3em; text-align: center; }
  #banner { font-weight: bold; font-size: 1.05em; margin: 8px 0; min-height: 1.5em; text-align: center; }
  .win { color: #66bb6a; } .lose { color: #ef5350; } .push { color: #ffca28; } .info { color: #fff; } .active { color: #81d4fa; }
  .status { display: flex; justify-content: space-between; width: 940px; max-width: 98vw; padding: 0 8px; margin-bottom: 8px; }
  .chips { color: #81c784; font-weight: bold; font-size: 1.05em; }
  .bet-label { color: #f3e5ab; font-weight: bold; font-size: 1.05em; }
  .controls { display: flex; gap: 8px; margin-bottom: 12px; flex-wrap: wrap; justify-content: center; }
  button { font-size: 0.9em; font-weight: bold; padding: 8px 16px; border: none; border-radius: 6px; cursor: pointer; transition: filter 0.15s; }
  button:hover { filter: brightness(1.15); }
  button:disabled { opacity: 0.5; cursor: default; filter: none; }
  .btn-bet { background: #37474f; color: #fff; }
  .btn-deal { background: #d4af37; color: #000; padding: 8px 24px; font-size: 1em; }
  .btn-hit { background: #2e7d32; color: #fff; padding: 8px 20px; }
  .btn-stand { background: #c62828; color: #fff; padding: 8px 20px; }
  .btn-double { background: #0277bd; color: #fff; padding: 8px 20px; }
  .btn-refill { background: #6a1b9a; color: #fff; padding: 8px 20px; }
</style>
</head>
<body>
  <h1>♠ BLACKJACK CASINO ♦</h1>
  <div class="subtitle">Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • Blackjack fizet 3:2 (Rust GUI)</div>
  <div class="deck-selector">
    <span style="font-size:0.85em;color:#f3e5ab;font-weight:bold;">Pakli:</span>
    <button class="btn-deck" id="btnDeck1" onclick="doAction('deck','count=1')">1 pakli (52 lap)</button>
    <button class="btn-deck" id="btnDeck4" onclick="doAction('deck','count=4')">4 pakli (208 lap)</button>
  </div>
  <div class="table">
    <div class="dealer-section">
      <div class="section-label" id="dealerLabel">Osztó keze (? pont):</div>
      <div class="hand" id="dealerHand"></div>
    </div>
    <div class="players-row">
      <div class="player-container">
        <div class="section-label" id="xLabel">X (Gép): 0 pont</div>
        <div class="hand" id="xHand"></div>
        <div class="seat-status" id="xStatus"></div>
      </div>
      <div class="player-container gold-focus">
        <div class="section-label" id="playerLabel">Játékos (Te): 0 pont</div>
        <div class="hand" id="playerHand"></div>
        <div class="seat-status" id="playerStatus"></div>
      </div>
      <div class="player-container">
        <div class="section-label" id="zLabel">Z (Gép): 0 pont</div>
        <div class="hand" id="zHand"></div>
        <div class="seat-status" id="zStatus"></div>
      </div>
    </div>
  </div>
  <div id="banner" class="info">Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!</div>
  <div class="status">
    <span class="chips" id="chipsLabel">Zseton: $1000</span>
    <span class="bet-label" id="betLabel">Tét: $50</span>
  </div>
  <div class="controls" id="betControls">
    <button class="btn-bet" onclick="doAction('bet','delta=-25')">-25</button>
    <button class="btn-bet" onclick="doAction('bet','delta=25')">+25</button>
    <button class="btn-bet" onclick="doAction('bet','delta=100')">+100</button>
    <button class="btn-deal" onclick="doAction('deal')">OSZTÁS</button>
  </div>
  <div class="controls" id="actionControls" style="display:none">
    <button class="btn-hit" onclick="doAction('hit')">Lapkérés (Hit)</button>
    <button class="btn-stand" onclick="doAction('stand')">Megállás (Stand)</button>
    <button class="btn-double" id="btnDouble" onclick="doAction('double')">Duplázás (Double)</button>
  </div>
  <div class="controls" id="refillControls" style="display:none">
    <button class="btn-refill" onclick="doAction('refill')">Újratöltés ($1000)</button>
  </div>
<script>
function renderCard(c) {
  if (c.suit === 'hidden') {
    return '<div class="card back"><span class="back-sym">♠</span></div>';
  }
  const cls = c.isRed ? 'red' : 'black';
  return '<div class="card face ' + cls + '">' +
    '<span class="top-left">' + c.rank + c.symbol + '</span>' +
    '<span class="center">' + c.symbol + '</span>' +
    '<span class="bottom-right">' + c.rank + c.symbol + '</span>' +
  '</div>';
}
function updateUI(s) {
  document.getElementById('dealerHand').innerHTML = (s.dealerHand || []).map(renderCard).join('');
  document.getElementById('xHand').innerHTML = (s.xSeat && s.xSeat.hand ? s.xSeat.hand : []).map(renderCard).join('');
  document.getElementById('playerHand').innerHTML = (s.playerSeat && s.playerSeat.hand ? s.playerSeat.hand : []).map(renderCard).join('');
  document.getElementById('zHand').innerHTML = (s.zSeat && s.zSeat.hand ? s.zSeat.hand : []).map(renderCard).join('');
  document.getElementById('dealerLabel').textContent = 'Osztó keze (' + s.dealerScore + ' pont):';
  document.getElementById('xLabel').textContent = 'X (Gép): ' + (s.xSeat ? s.xSeat.score : 0) + ' pont';
  document.getElementById('playerLabel').textContent = 'Játékos (Te): ' + (s.playerSeat ? s.playerSeat.score : 0) + ' pont';
  document.getElementById('zLabel').textContent = 'Z (Gép): ' + (s.zSeat ? s.zSeat.score : 0) + ' pont';
  const xSt = document.getElementById('xStatus');
  xSt.textContent = s.xSeat ? s.xSeat.status : '';
  xSt.className = 'seat-status ' + (s.xSeat ? s.xSeat.statusType : '');
  const pSt = document.getElementById('playerStatus');
  pSt.textContent = s.playerSeat ? s.playerSeat.status : '';
  pSt.className = 'seat-status ' + (s.playerSeat ? s.playerSeat.statusType : '');
  const zSt = document.getElementById('zStatus');
  zSt.textContent = s.zSeat ? s.zSeat.status : '';
  zSt.className = 'seat-status ' + (s.zSeat ? s.zSeat.statusType : '');
  document.getElementById('chipsLabel').textContent = 'Zseton: $' + s.chips;
  document.getElementById('betLabel').textContent = 'Tét: $' + s.currentBet;
  const banner = document.getElementById('banner');
  banner.textContent = s.message;
  banner.className = s.msgType;
  document.getElementById('btnDeck1').className = 'btn-deck' + (s.numDecks === 1 ? ' active' : '');
  document.getElementById('btnDeck4').className = 'btn-deck' + (s.numDecks === 4 ? ' active' : '');
  document.getElementById('btnDeck1').disabled = s.inRound;
  document.getElementById('btnDeck4').disabled = s.inRound;
  document.getElementById('betControls').style.display = s.inRound ? 'none' : 'flex';
  document.getElementById('actionControls').style.display = s.inRound ? 'flex' : 'none';
  document.getElementById('refillControls').style.display = s.gameOver ? 'flex' : 'none';
  document.getElementById('btnDouble').disabled = s.chips < s.currentBet || (s.playerSeat && s.playerSeat.hand && s.playerSeat.hand.length !== 2);
}
async function doAction(action, extra) {
  const url = '/api/action?action=' + action + (extra ? '&' + extra : '');
  const res = await fetch(url);
  const s = await res.json();
  updateUI(s);
}
fetch('/api/state').then(r => r.json()).then(updateUI);
</script>
</body>
</html>"#;

// Helper: Open Browser

fn open_browser(url: &str) {
    #[cfg(target_os = "linux")]
    let _ = Command::new("/usr/bin/xdg-open").arg(url).spawn();

    #[cfg(target_os = "macos")]
    let _ = Command::new("/usr/bin/open").arg(url).spawn();

    #[cfg(target_os = "windows")]
    let _ = Command::new("cmd").args(["/c", "start", url]).spawn();
}

// HTTP Connection Handler

fn handle_client(mut stream: TcpStream, game: &Arc<Mutex<GameState>>) {
    let mut reader = BufReader::new(&stream);
    let mut request_line = String::new();

    if reader.read_line(&mut request_line).is_err() || request_line.is_empty() {
        return;
    }

    let parts: Vec<&str> = request_line.split_whitespace().collect();
    if parts.len() < 2 {
        return;
    }

    let full_path = parts[1];
    let (path, query) = match full_path.find('?') {
        Some(idx) => (&full_path[..idx], &full_path[idx + 1..]),
        None => (full_path, ""),
    };

    if path == "/" {
        let response = format!(
            "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
            HTML_PAGE.len(),
            HTML_PAGE
        );
        let _ = stream.write_all(response.as_bytes());
        return;
    }

    if path == "/api/state" {
        let json = {
            let g = game.lock().unwrap();
            g.to_json()
        };
        let response = format!(
            "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
            json.len(),
            json
        );
        let _ = stream.write_all(response.as_bytes());
        return;
    }

    if path == "/api/action" {
        let mut action = "";
        let mut delta = 0i32;
        let mut count = 1usize;

        for param in query.split('&') {
            if let Some((k, v)) = param.split_once('=') {
                if k == "action" {
                    action = v;
                } else if k == "delta" {
                    delta = v.parse::<i32>().unwrap_or(0);
                } else if k == "count" {
                    count = v.parse::<usize>().unwrap_or(1);
                }
            }
        }

        let json = {
            let mut g = game.lock().unwrap();
            match action {
                "deck" => g.action_deck(count),
                "deal" => g.action_deal(),
                "hit" => g.action_hit(),
                "stand" => g.action_stand(),
                "double" => g.action_double(),
                "bet" => g.action_bet(delta),
                "refill" => g.action_refill(),
                _ => {}
            }
            g.to_json()
        };

        let response = format!(
            "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {}\r\nConnection: close\r\n\r\n{}",
            json.len(),
            json
        );
        let _ = stream.write_all(response.as_bytes());
        return;
    }

    let response = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";
    let _ = stream.write_all(response.as_bytes());
}

fn main() -> Result<(), Box<dyn std::error::Error>> {
    let listener = TcpListener::bind("127.0.0.1:0")?;
    let port = listener.local_addr()?.port();
    let url = format!("http://127.0.0.1:{}", port);

    println!("♠ ♥ Blackjack Casino (21) ♦ ♣");
    println!("Rust GUI elérhető: {}", url);
    println!("Nyomj Ctrl+C billentyűt a kilépéshez.");

    let browser_url = url.clone();
    thread::spawn(move || {
        thread::sleep(Duration::from_millis(300));
        open_browser(&browser_url);
    });

    let game = Arc::new(Mutex::new(GameState::new()));

    for stream in listener.incoming() {
        if let Ok(stream) = stream {
            let game_clone = Arc::clone(&game);
            thread::spawn(move || {
                handle_client(stream, &game_clone);
            });
        }
    }

    Ok(())
}
