/**
 * Blackjack (21) - Rust CLI Implementation
 * Casino Multi-Player Table:
 * - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 * - ANSI card graphics & bankroll management
 */

use std::io::{self, Write};
use std::thread;
use std::time::{Duration, SystemTime, UNIX_EPOCH};

const RESET: &str = "\x1b[0m";
const BOLD: &str = "\x1b[1m";
const DIM: &str = "\x1b[2m";
const RED: &str = "\x1b[31m";
const GREEN: &str = "\x1b[32m";
const YELLOW: &str = "\x1b[33m";
const CYAN: &str = "\x1b[36m";
const WHITE: &str = "\x1b[37m";
const GRAY: &str = "\x1b[90m";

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

#[derive(Clone, Debug)]
struct Card {
    rank: String,
    suit: String,
}

impl Card {
    fn value(&self) -> i32 {
        match self.rank.as_str() {
            "J" | "Q" | "K" => 10,
            "A" => 11,
            _ => self.rank.parse().unwrap_or(0),
        }
    }

    fn symbol(&self) -> &str {
        match self.suit.as_str() {
            "Spades" => "♠",
            "Hearts" => "♥",
            "Diamonds" => "♦",
            "Clubs" => "♣",
            _ => "?",
        }
    }

    fn color(&self) -> &str {
        match self.suit.as_str() {
            "Hearts" | "Diamonds" => RED,
            _ => WHITE,
        }
    }

    fn display(&self) -> String {
        format!("{}{}", self.rank, self.symbol())
    }
}

struct Deck {
    cards: Vec<Card>,
    num_decks: usize,
    prng: Prng,
}

impl Deck {
    fn new(num_decks: usize) -> Self {
        let mut deck = Self {
            cards: Vec::new(),
            num_decks,
            prng: Prng::new(),
        };
        deck.reset();
        deck
    }

    fn reset(&mut self) {
        self.cards.clear();
        let suits = ["Spades", "Hearts", "Diamonds", "Clubs"];
        let ranks = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"];

        for _ in 0..self.num_decks {
            for suit in &suits {
                for rank in &ranks {
                    self.cards.push(Card {
                        rank: rank.to_string(),
                        suit: suit.to_string(),
                    });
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
            self.reset();
        }
        self.cards.pop().expect("Deck should never be empty")
    }
}

struct Hand {
    cards: Vec<Card>,
}

impl Hand {
    fn new() -> Self {
        Self { cards: Vec::new() }
    }

    fn add_card(&mut self, card: Card) {
        self.cards.push(card);
    }

    fn clear(&mut self) {
        self.cards.clear();
    }

    fn score(&self) -> i32 {
        let mut total: i32 = self.cards.iter().map(|c| c.value()).sum();
        let mut aces = self.cards.iter().filter(|c| c.rank == "A").count();
        while total > 21 && aces > 0 {
            total -= 10;
            aces -= 1;
        }
        total
    }

    fn is_blackjack(&self) -> bool {
        self.cards.len() == 2 && self.score() == 21
    }

    fn is_busted(&self) -> bool {
        self.score() > 21
    }
}

fn render_cards(cards: &[Card], hide_second: bool) -> String {
    if cards.is_empty() {
        return String::new();
    }

    let mut lines = vec![String::new(); 5];
    for (i, card) in cards.iter().enumerate() {
        if i == 1 && hide_second {
            lines[0].push_str(&format!("{GRAY}┌─────┐{RESET} "));
            lines[1].push_str(&format!("{GRAY}│░░░░░│{RESET} "));
            lines[2].push_str(&format!("{GRAY}│░ ? ░│{RESET} "));
            lines[3].push_str(&format!("{GRAY}│░░░░░│{RESET} "));
            lines[4].push_str(&format!("{GRAY}└─────┘{RESET} "));
        } else {
            let col = card.color();
            let r = &card.rank;
            let s = card.symbol();
            let r_left = format!("{:<2}", r);
            let r_right = format!("{:>2}", r);

            lines[0].push_str(&format!("{WHITE}┌─────┐{RESET} "));
            lines[1].push_str(&format!("{WHITE}│{col}{r_left}   {WHITE}│{RESET} "));
            lines[2].push_str(&format!("{WHITE}│  {col}{s}{WHITE}  │{RESET} "));
            lines[3].push_str(&format!("{WHITE}│   {col}{r_right}{WHITE}│{RESET} "));
            lines[4].push_str(&format!("{WHITE}└─────┘{RESET} "));
        }
    }

    lines.join("\n") + "\n"
}

fn print_banner() {
    println!("{CYAN}{BOLD}");
    println!("╔═════════════════════════════════════════════════════════════╗");
    println!("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║");
    println!("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║");
    println!("║               Blackjack kifizetés aránya: 3:2               ║");
    println!("╚═════════════════════════════════════════════════════════════╝");
    println!("{RESET}");
}

fn read_line(prompt: &str) -> Option<String> {
    print!("{prompt}");
    io::stdout().flush().ok()?;
    let mut input = String::new();
    if io::stdin().read_line(&mut input).ok()? == 0 {
        return None;
    }
    Some(input.trim().to_string())
}

fn select_decks() -> Deck {
    let raw = read_line("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ")
        .unwrap_or_default();
    let num_decks = if raw == "4" { 4 } else { 1 };
    println!("{GREEN}Kiválasztva: {num_decks} pakli ({} lap).{RESET}", num_decks * 52);
    Deck::new(num_decks)
}

fn show_table(x_hand: &Hand, player: &Hand, z_hand: &Hand, dealer: &Hand, current_bet: i32, hide_dealer: bool) {
    println!("\n{}", "═".repeat(65));
    if hide_dealer {
        println!("{BOLD}Osztó (Dealer) keze:{RESET} [1 rejtett lap]");
        print!("{}", render_cards(&dealer.cards, true));
        if !dealer.cards.is_empty() {
            let visible = &dealer.cards[0];
            println!("{DIM}Látható lap: {}{} ({} pont){RESET}", visible.rank, visible.symbol(), visible.value());
        }
    } else {
        println!("{BOLD}Osztó (Dealer) keze:{RESET} {YELLOW}{} pont{RESET}", dealer.score());
        print!("{}", render_cards(&dealer.cards, false));
    }

    println!("{}", "-".repeat(65));
    println!("{BOLD}X (Gép):{RESET} {YELLOW}{} pont{RESET}", x_hand.score());
    print!("{}", render_cards(&x_hand.cards, false));

    println!("{}", "-".repeat(65));
    println!("{BOLD}Játékos (Te) keze:{RESET} {YELLOW}{} pont{RESET}  |  {GREEN}Tét: ${current_bet}{RESET}", player.score());
    print!("{}", render_cards(&player.cards, false));

    println!("{}", "-".repeat(65));
    println!("{BOLD}Z (Gép):{RESET} {YELLOW}{} pont{RESET}", z_hand.score());
    print!("{}", render_cards(&z_hand.cards, false));
    println!("{}", "═".repeat(65));
}

fn place_bet(chips: &mut i32, current_bet: &mut i32) -> bool {
    println!("\n{BOLD}Egyenleged (Chips): {GREEN}${chips}{RESET}");
    loop {
        let prompt = format!("Add meg a téted (10 - {chips}, vagy 'q' kilépéshez) [alapértelmezett: 50]: ");
        let raw = match read_line(&prompt) {
            Some(s) => s,
            None => return false,
        };

        if raw.eq_ignore_ascii_case("q") {
            return false;
        }

        if raw.is_empty() {
            *current_bet = (*chips).min(50);
            *chips -= *current_bet;
            return true;
        }

        match raw.parse::<i32>() {
            Ok(bet) => {
                if bet < 10 {
                    println!("{RED}A minimális tét $10!{RESET}");
                } else if bet > *chips {
                    println!("{RED}Nincs elegendő zsetonod! Maximális tét: ${chips}{RESET}");
                } else {
                    *current_bet = bet;
                    *chips -= bet;
                    return true;
                }
            }
            Err(_) => {
                println!("{RED}Kérlek érvényes egész számot adj meg!{RESET}");
            }
        }
    }
}

fn bot_play(name: &str, deck: &mut Deck, hand: &mut Hand, dealer_upcard_val: i32) {
    println!("\n{YELLOW}--- {name} (Gép) köre ---{RESET}");
    while hand.score() < 21 {
        let score = hand.score();
        let hit = if score < 12 {
            true
        } else if score <= 16 {
            dealer_upcard_val >= 7
        } else {
            break;
        };

        if hit {
            thread::sleep(Duration::from_millis(500));
            let card = deck.draw();
            let col = card.color().to_string();
            let disp = card.display();
            hand.add_card(card);
            println!("{name} lapot húz: {col}{disp}{RESET} (Összesen: {} pont)", hand.score());
        } else {
            break;
        }
    }

    if hand.is_busted() {
        println!("{RED}{name} besokallt ({} pont)!{RESET}", hand.score());
    } else {
        println!("{DIM}{name} megáll ({} pontnál).{RESET}", hand.score());
    }
}

fn print_seat_result(name: &str, hand: &Hand, d_score: i32, d_bust: bool, d_bj: bool, is_human: bool, chips: &mut i32, current_bet: i32) {
    let score = hand.score();
    let bj = hand.is_blackjack();

    if hand.is_busted() {
        println!("{name}: {RED}Besokallt ({score} pont) - Vesztett{RESET}");
        return;
    }

    if bj && d_bj {
        println!("{name}: {YELLOW}Mindkét félnek Blackjackje van! Döntetlen (Push)!{RESET}");
        if is_human {
            *chips += current_bet;
        }
    } else if bj {
        let profit = (current_bet as f64 * 1.5) as i32;
        println!("{name}: {GREEN}{BOLD}★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!{RESET}");
        if is_human {
            *chips += current_bet + profit;
        }
    } else if d_bj {
        println!("{name}: {RED}Az osztónak Blackjackje van - Vesztett.{RESET}");
    } else if d_bust {
        println!("{name}: {GREEN}Nyert! Az osztó besokallt ({score} vs {d_score}).{RESET}");
        if is_human {
            *chips += current_bet * 2;
        }
    } else if score > d_score {
        println!("{name}: {GREEN}Nyert! ({score} vs {d_score}).{RESET}");
        if is_human {
            *chips += current_bet * 2;
        }
    } else if d_score > score {
        println!("{name}: {RED}Vesztett ({score} vs {d_score}).{RESET}");
    } else {
        println!("{name}: {YELLOW}Döntetlen (Push, {score} pont egyenlő).{RESET}");
        if is_human {
            *chips += current_bet;
        }
    }
}

fn play_round(deck: &mut Deck, x_hand: &mut Hand, player: &mut Hand, z_hand: &mut Hand, dealer: &mut Hand, chips: &mut i32) -> bool {
    if *chips < 10 {
        println!("\n{RED}{BOLD}Elfogyott a zsetonod!{RESET}");
        let rebuy = match read_line("Szeretnél újratölteni $1000-t? (i/n) [i]: ") {
            Some(s) => s.to_lowercase(),
            None => return false,
        };
        if rebuy.is_empty() || rebuy == "i" || rebuy == "y" || rebuy == "igen" || rebuy == "yes" {
            *chips = 1000;
            println!("{GREEN}Egyenleg feltöltve: $1000!{RESET}");
        } else {
            return false;
        }
    }

    let mut current_bet = 0;
    if !place_bet(chips, &mut current_bet) {
        return false;
    }

    x_hand.clear();
    player.clear();
    z_hand.clear();
    dealer.clear();

    for _ in 0..2 {
        x_hand.add_card(deck.draw());
        player.add_card(deck.draw());
        z_hand.add_card(deck.draw());
        dealer.add_card(deck.draw());
    }

    show_table(x_hand, player, z_hand, dealer, current_bet, true);

    let dealer_upcard_val = dealer.cards[0].value();

    bot_play("X", deck, x_hand, dealer_upcard_val);

    // Player's turn
    let mut can_double = *chips >= current_bet && player.cards.len() == 2;
    let mut player_busted = false;
    loop {
        let mut prompt = String::from("\nMit lépsz? [(H) Lapkérés [Hit]/(S) Megállás [Stand]");
        if can_double {
            prompt.push_str("/(D) Duplázás [Double Down]");
        }
        prompt.push_str("]: ");

        let action = match read_line(&prompt) {
            Some(s) => s.to_lowercase(),
            None => return false,
        };

        if action == "h" || action == "hit" {
            can_double = false;
            let card = deck.draw();
            let c_col = card.color().to_string();
            let c_disp = card.display();
            player.add_card(card);
            println!("\nHúzott lapod: {c_col}{c_disp}{RESET}");
            show_table(x_hand, player, z_hand, dealer, current_bet, true);

            if player.is_busted() {
                println!("\n{RED}{BOLD}Besokalltál (Bust)! Pontszám: {}. Vesztettél: -${current_bet}{RESET}", player.score());
                player_busted = true;
                break;
            }
            if player.score() == 21 {
                println!("{GREEN}Elérted a 21-et! Automatikus megállás.{RESET}");
                break;
            }
        } else if action == "s" || action == "stand" {
            break;
        } else if (action == "d" || action == "double") && can_double {
            *chips -= current_bet;
            current_bet *= 2;
            println!("\n{YELLOW}Tét megduplázva! Új téted: ${current_bet}{RESET}");
            let card = deck.draw();
            let c_col = card.color().to_string();
            let c_disp = card.display();
            player.add_card(card);
            println!("Húzott lapod: {c_col}{c_disp}{RESET}");
            show_table(x_hand, player, z_hand, dealer, current_bet, true);

            if player.is_busted() {
                println!("\n{RED}{BOLD}Besokalltál a duplázás után! Pontszám: {}. Vesztettél: -${current_bet}{RESET}", player.score());
                player_busted = true;
            }
            break;
        } else {
            println!("{RED}Érvénytelen választás!{RESET}");
        }
    }

    bot_play("Z", deck, z_hand, dealer_upcard_val);

    let anyone_alive = !x_hand.is_busted() || !player_busted || !z_hand.is_busted();
    if anyone_alive {
        println!("\n{CYAN}{BOLD}Az osztó következik...{RESET}");
        show_table(x_hand, player, z_hand, dealer, current_bet, false);

        while dealer.score() < 17 {
            thread::sleep(Duration::from_millis(600));
            let card = deck.draw();
            let c_col = card.color().to_string();
            let c_disp = card.display();
            dealer.add_card(card);
            println!("Az osztó húz egy lapot: {c_col}{c_disp}{RESET}");
            show_table(x_hand, player, z_hand, dealer, current_bet, false);
        }
    } else {
        show_table(x_hand, player, z_hand, dealer, current_bet, false);
    }

    let d_score = dealer.score();
    let d_bust = dealer.is_busted();
    let d_bj = dealer.is_blackjack();

    println!("\n{} ASZTAL EREDMÉNYEK {}", "═".repeat(25), "═".repeat(25));
    print_seat_result("X (Gép)", x_hand, d_score, d_bust, d_bj, false, chips, current_bet);
    print_seat_result("Játékos (Te)", player, d_score, d_bust, d_bj, true, chips, current_bet);
    print_seat_result("Z (Gép)", z_hand, d_score, d_bust, d_bj, false, chips, current_bet);

    true
}

fn main() {
    print_banner();
    let mut deck = select_decks();
    let mut x_hand = Hand::new();
    let mut player = Hand::new();
    let mut z_hand = Hand::new();
    let mut dealer = Hand::new();
    let mut chips = 1000;

    loop {
        if !play_round(&mut deck, &mut x_hand, &mut player, &mut z_hand, &mut dealer, &mut chips) {
            break;
        }
        println!("\n{BOLD}Jelenlegi egyenleged: {GREEN}${chips}{RESET}");
        let ans = match read_line("\nSzeretnél még egy kört játszani? (i/n) [i]: ") {
            Some(s) => s.to_lowercase(),
            None => break,
        };
        if ans == "n" || ans == "nem" || ans == "no" || ans == "q" {
            break;
        }
    }

    println!("\n{CYAN}Köszönjük a játékot! Végső egyenleged: ${chips}. Viszlát!{RESET}\n");
}
