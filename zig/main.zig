const std = @import("std");

const RESET  = "\x1b[0m";
const BOLD   = "\x1b[1m";
const RED    = "\x1b[31m";
const GREEN  = "\x1b[32m";
const YELLOW = "\x1b[33m";
const CYAN   = "\x1b[36m";
const WHITE  = "\x1b[37m";
const GRAY   = "\x1b[90m";

const Suit = enum(u8) {
    spades = 0,
    hearts = 1,
    diamonds = 2,
    clubs = 3,

    pub fn symbol(self: Suit) []const u8 {
        return switch (self) {
            .spades => "♠",
            .hearts => "♥",
            .diamonds => "♦",
            .clubs => "♣",
        };
    }

    pub fn color(self: Suit) []const u8 {
        return switch (self) {
            .hearts, .diamonds => RED,
            .spades, .clubs => WHITE,
        };
    }
};

const Card = struct {
    rank: u8,
    suit: Suit,

    pub fn value(self: Card) u32 {
        if (self.rank == 1) return 11;
        if (self.rank >= 10) return 10;
        return @as(u32, self.rank);
    }

    pub fn rankStr(self: Card) []const u8 {
        return switch (self.rank) {
            1 => "A",
            2 => "2",
            3 => "3",
            4 => "4",
            5 => "5",
            6 => "6",
            7 => "7",
            8 => "8",
            9 => "9",
            10 => "10",
            11 => "J",
            12 => "Q",
            13 => "K",
            else => "?",
        };
    }
};

const Deck = struct {
    allocator: std.mem.Allocator,
    cards: std.ArrayList(Card),
    rng: std.Random.DefaultPrng,
    num_decks: usize,

    pub fn init(allocator: std.mem.Allocator, seed: u64, num_decks: usize) !Deck {
        var d = Deck{
            .allocator = allocator,
            .cards = .empty,
            .rng = std.Random.DefaultPrng.init(seed),
            .num_decks = num_decks,
        };
        try d.reset();
        return d;
    }

    pub fn deinit(self: *Deck) void {
        self.cards.deinit(self.allocator);
    }

    pub fn reset(self: *Deck) !void {
        self.cards.clearRetainingCapacity();
        var deck_idx: usize = 0;
        while (deck_idx < self.num_decks) : (deck_idx += 1) {
            var s: u8 = 0;
            while (s < 4) : (s += 1) {
                var r: u8 = 1;
                while (r <= 13) : (r += 1) {
                    try self.cards.append(self.allocator, Card{
                        .rank = r,
                        .suit = @enumFromInt(s),
                    });
                }
            }
        }
        self.shuffle();
    }

    pub fn shuffle(self: *Deck) void {
        var random = self.rng.random();
        var i: usize = self.cards.items.len;
        while (i > 1) {
            i -= 1;
            const j = random.uintLessThan(usize, i + 1);
            const tmp = self.cards.items[i];
            self.cards.items[i] = self.cards.items[j];
            self.cards.items[j] = tmp;
        }
    }

    pub fn draw(self: *Deck) !Card {
        if (self.cards.items.len < 15) {
            try self.reset();
        }
        return self.cards.pop() orelse return error.EmptyDeck;
    }
};

const Hand = struct {
    allocator: std.mem.Allocator,
    cards: std.ArrayList(Card),

    pub fn init(allocator: std.mem.Allocator) Hand {
        return Hand{
            .allocator = allocator,
            .cards = .empty,
        };
    }

    pub fn deinit(self: *Hand) void {
        self.cards.deinit(self.allocator);
    }

    pub fn clear(self: *Hand) void {
        self.cards.clearRetainingCapacity();
    }

    pub fn add(self: *Hand, card: Card) !void {
        try self.cards.append(self.allocator, card);
    }

    pub fn score(self: Hand) u32 {
        var total: u32 = 0;
        var aces: u32 = 0;
        for (self.cards.items) |c| {
            total += c.value();
            if (c.rank == 1) aces += 1;
        }
        while (total > 21 and aces > 0) {
            total -= 10;
            aces -= 1;
        }
        return total;
    }

    pub fn isBlackjack(self: Hand) bool {
        return self.cards.items.len == 2 and self.score() == 21;
    }

    pub fn isBust(self: Hand) bool {
        return self.score() > 21;
    }
};

fn printCards(writer: *std.Io.Writer, cards: []const Card, hide_second: bool) !void {
    if (cards.len == 0) return;

    for (cards, 0..) |_, i| {
        if (i == 1 and hide_second) {
            try writer.print("{s}┌─────┐{s} ", .{ GRAY, RESET });
        } else {
            try writer.print("{s}┌─────┐{s} ", .{ WHITE, RESET });
        }
    }
    try writer.print("\n", .{});

    for (cards, 0..) |c, i| {
        if (i == 1 and hide_second) {
            try writer.print("{s}│░░░░░│{s} ", .{ GRAY, RESET });
        } else {
            const r = c.rankStr();
            const col = c.suit.color();
            if (r.len == 2) {
                try writer.print("{s}│{s}{s}   {s}│{s} ", .{ WHITE, col, r, WHITE, RESET });
            } else {
                try writer.print("{s}│{s}{s}    {s}│{s} ", .{ WHITE, col, r, WHITE, RESET });
            }
        }
    }
    try writer.print("\n", .{});

    for (cards, 0..) |c, i| {
        if (i == 1 and hide_second) {
            try writer.print("{s}│░ ? ░│{s} ", .{ GRAY, RESET });
        } else {
            try writer.print("{s}│  {s}{s}{s}  │{s} ", .{ WHITE, c.suit.color(), c.suit.symbol(), WHITE, RESET });
        }
    }
    try writer.print("\n", .{});

    for (cards, 0..) |c, i| {
        if (i == 1 and hide_second) {
            try writer.print("{s}│░░░░░│{s} ", .{ GRAY, RESET });
        } else {
            const r = c.rankStr();
            const col = c.suit.color();
            if (r.len == 2) {
                try writer.print("{s}│   {s}{s}{s}│{s} ", .{ WHITE, col, r, WHITE, RESET });
            } else {
                try writer.print("{s}│    {s}{s}{s}│{s} ", .{ WHITE, col, r, WHITE, RESET });
            }
        }
    }
    try writer.print("\n", .{});

    for (cards, 0..) |_, i| {
        if (i == 1 and hide_second) {
            try writer.print("{s}└─────┘{s} ", .{ GRAY, RESET });
        } else {
            try writer.print("{s}└─────┘{s} ", .{ WHITE, RESET });
        }
    }
    try writer.print("\n", .{});
}

fn renderTable(writer: *std.Io.Writer, x_hand: Hand, p_hand: Hand, z_hand: Hand, d_hand: Hand, hide_dealer: bool, bankroll: i64, bet: i64, num_decks: usize) !void {
    try writer.print("\n{s}{s}═════════════════════════════════════════════════════════════════{s}\n", .{ BOLD, CYAN, RESET });
    try writer.print(" Egyenleg: {s}${d}{s}  |  Tét: {s}${d}{s}  |  Pakli: {d} ({d} lap)\n", .{ GREEN, bankroll, RESET, YELLOW, bet, RESET, num_decks, num_decks * 52 });
    try writer.print("-----------------------------------------------------------------\n", .{});
    if (hide_dealer) {
        const up = d_hand.cards.items[0];
        try writer.print("{s}Osztó (Dealer) keze:{s} [1 rejtett lap] (Látható: {s}{s} = {d} pont)\n", .{ BOLD, RESET, up.rankStr(), up.suit.symbol(), up.value() });
    } else {
        try writer.print("{s}Osztó (Dealer) keze:{s} {s}{d} pont{s}\n", .{ BOLD, RESET, YELLOW, d_hand.score(), RESET });
    }
    try printCards(writer, d_hand.cards.items, hide_dealer);

    try writer.print("-----------------------------------------------------------------\n", .{});
    try writer.print("{s}X (Gép): {d} pont{s}\n", .{ CYAN, x_hand.score(), RESET });
    try printCards(writer, x_hand.cards.items, false);

    try writer.print("-----------------------------------------------------------------\n", .{});
    try writer.print("{s}{s}Játékos (Te) keze: {d} pont  |  Tét: ${d}{s}\n", .{ BOLD, YELLOW, p_hand.score(), bet, RESET });
    try printCards(writer, p_hand.cards.items, false);

    try writer.print("-----------------------------------------------------------------\n", .{});
    try writer.print("{s}Z (Gép): {d} pont{s}\n", .{ CYAN, z_hand.score(), RESET });
    try printCards(writer, z_hand.cards.items, false);
    try writer.print("{s}{s}═════════════════════════════════════════════════════════════════{s}\n\n", .{ BOLD, CYAN, RESET });
}

fn botShouldHit(sc: u32, d_up: u32) bool {
    return sc < 12 or (sc >= 12 and sc <= 16 and d_up >= 7);
}

fn playBotTurn(writer: *std.Io.Writer, name: []const u8, hand: *Hand, d_up: u32, deck: *Deck) !void {
    try writer.print("\n{s}--- {s} (Gép) köre ---{s}\n", .{ BOLD, name, RESET });
    if (hand.isBlackjack()) {
        try writer.print("{s}{s} Blackjackkel kezd! (21 pont){s}\n", .{ YELLOW, name, RESET });
        return;
    }
    while (true) {
        const sc = hand.score();
        if (sc > 21) {
            try writer.print("{s}{s} besokallt ({d} pont)!{s}\n", .{ RED, name, sc, RESET });
            break;
        } else if (botShouldHit(sc, d_up)) {
            const c = try deck.draw();
            try hand.add(c);
            try writer.print("{s}{s} lapot húz: {s}{s} (Összesen: {d} pont){s}\n", .{ CYAN, name, c.rankStr(), c.suit.symbol(), hand.score(), RESET });
        } else {
            try writer.print("{s}{s} megáll ({d} pontnál).{s}\n", .{ GREEN, name, sc, RESET });
            break;
        }
    }
}

fn settleBot(writer: *std.Io.Writer, name: []const u8, hand: Hand, d_score: u32, d_bj: bool) !void {
    const sc = hand.score();
    const bj = hand.isBlackjack();
    if (sc > 21) {
        try writer.print("{s}{s} (Gép): Besokallt ({d} pont) - Vesztett{s}\n", .{ RED, name, sc, RESET });
    } else if (bj and d_bj) {
        try writer.print("{s}{s} (Gép): Döntetlen (Push - mindkettő Blackjack){s}\n", .{ YELLOW, name, RESET });
    } else if (bj) {
        try writer.print("{s}{s} (Gép): ★ BLACKJACK! ★ Nyert (3:2){s}\n", .{ GREEN, name, RESET });
    } else if (d_bj) {
        try writer.print("{s}{s} (Gép): Vesztett az osztó Blackjackje ellen{s}\n", .{ RED, name, RESET });
    } else if (d_score > 21 or sc > d_score) {
        try writer.print("{s}{s} (Gép): Nyert ({d} vs {d}){s}\n", .{ GREEN, name, sc, d_score, RESET });
    } else if (d_score > sc) {
        try writer.print("{s}{s} (Gép): Vesztett ({d} vs {d}){s}\n", .{ RED, name, sc, d_score, RESET });
    } else {
        try writer.print("{s}{s} (Gép): Döntetlen ({d} pont){s}\n", .{ YELLOW, name, sc, RESET });
    }
}

fn readLineTrim(reader: *std.Io.Reader) !?[]const u8 {
    if (try reader.takeDelimiter('\n')) |line| {
        return std.mem.trim(u8, line, " \t\r\n");
    }
    return null;
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    const io = init.io;

    var out_buf: [4096]u8 = undefined;
    var out_w = std.Io.File.stdout().writer(io, &out_buf);
    const stdout = &out_w.interface;

    var in_buf: [4096]u8 = undefined;
    var in_r = std.Io.File.stdin().reader(io, &in_buf);
    const stdin = &in_r.interface;

    try stdout.print("{s}{s}\n╔═════════════════════════════════════════════════════════════╗\n║                     ♠ ♥ BLACKJACK ♦ ♣                       ║\n║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║\n║               Blackjack kifizetés aránya: 3:2               ║\n╚═════════════════════════════════════════════════════════════╝{s}\n\n", .{ BOLD, CYAN, RESET });

    try stdout.print("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ", .{});
    try stdout.flush();
    const d_ans_opt = try readLineTrim(stdin);
    const num_decks: usize = if (d_ans_opt) |ans| (if (std.mem.eql(u8, ans, "4")) 4 else 1) else 1;
    try stdout.print("{s}Kiválasztva: {d} pakli ({d} lap).{s}\n\n", .{ GREEN, num_decks, num_decks * 52, RESET });

    var seed: u64 = undefined;
    io.random(std.mem.asBytes(&seed));
    var deck = try Deck.init(allocator, seed, num_decks);
    defer deck.deinit();

    var x_hand = Hand.init(allocator);
    defer x_hand.deinit();
    var p_hand = Hand.init(allocator);
    defer p_hand.deinit();
    var z_hand = Hand.init(allocator);
    defer z_hand.deinit();
    var d_hand = Hand.init(allocator);
    defer d_hand.deinit();

    var bankroll: i64 = 1000;

    gameLoop: while (true) {
        if (bankroll < 10) {
            try stdout.print("{s}{s}Elfogytak a zsetonjaid!{s}\n", .{ BOLD, RED, RESET });
            try stdout.print("Szeretnél újratölteni $1000 zsetont? (i/n): ", .{});
            try stdout.flush();
            if (try readLineTrim(stdin)) |ans| {
                if (std.ascii.eqlIgnoreCase(ans, "i") or std.ascii.eqlIgnoreCase(ans, "y") or std.ascii.eqlIgnoreCase(ans, "igen")) {
                    bankroll = 1000;
                } else break :gameLoop;
            } else break :gameLoop;
        }

        var bet: i64 = 0;
        while (true) {
            try stdout.print("Egyenleged: {s}${d}{s}. Add meg a téted (10 - {d}, vagy 'q' kilépéshez) [50]: ", .{ GREEN, bankroll, RESET, bankroll });
            try stdout.flush();
            const raw = (try readLineTrim(stdin)) orelse break :gameLoop;
            if (std.ascii.eqlIgnoreCase(raw, "q") or std.ascii.eqlIgnoreCase(raw, "quit")) break :gameLoop;
            if (raw.len == 0) {
                bet = @min(50, bankroll);
                break;
            }
            const val = std.fmt.parseInt(i64, raw, 10) catch {
                try stdout.print("{s}Kérlek érvényes számot adj meg!{s}\n", .{ RED, RESET });
                continue;
            };
            if (val >= 10 and val <= bankroll) {
                bet = val;
                break;
            }
            try stdout.print("{s}Érvénytelen tét! Add meg a 10 és {d} közötti összeget.{s}\n", .{ RED, bankroll, RESET });
        }

        bankroll -= bet;
        x_hand.clear();
        p_hand.clear();
        z_hand.clear();
        d_hand.clear();

        try x_hand.add(try deck.draw());
        try x_hand.add(try deck.draw());
        try p_hand.add(try deck.draw());
        try p_hand.add(try deck.draw());
        try z_hand.add(try deck.draw());
        try z_hand.add(try deck.draw());
        try d_hand.add(try deck.draw());
        try d_hand.add(try deck.draw());

        const d_up = d_hand.cards.items[0].value();

        try playBotTurn(stdout, "X", &x_hand, d_up, &deck);

        if (p_hand.isBlackjack()) {
            try stdout.print("\n{s}{s}★ Játékos (Te) Blackjack (21)! ★{s}\n", .{ BOLD, GREEN, RESET });
        } else {
            while (true) {
                try renderTable(stdout, x_hand, p_hand, z_hand, d_hand, true, bankroll, bet, num_decks);
                const can_double = (p_hand.cards.items.len == 2 and bankroll >= bet);
                if (can_double) {
                    try stdout.print("Mit lépsz? [(H) Lapkérés / (S) Megállás / (D) Duplázás / (Q) Kilépés]: ", .{});
                } else {
                    try stdout.print("Mit lépsz? [(H) Lapkérés / (S) Megállás / (Q) Kilépés]: ", .{});
                }
                try stdout.flush();
                const act = (try readLineTrim(stdin)) orelse break :gameLoop;
                if (std.ascii.eqlIgnoreCase(act, "q") or std.ascii.eqlIgnoreCase(act, "quit")) {
                    break :gameLoop;
                } else if (std.ascii.eqlIgnoreCase(act, "h") or std.ascii.eqlIgnoreCase(act, "hit") or std.ascii.eqlIgnoreCase(act, "l")) {
                    const c = try deck.draw();
                    try p_hand.add(c);
                    try stdout.print("{s}Húztál: {s}{s} ({d} pont){s}\n", .{ GREEN, c.rankStr(), c.suit.symbol(), p_hand.score(), RESET });
                    if (p_hand.score() >= 21) break;
                } else if (std.ascii.eqlIgnoreCase(act, "s") or std.ascii.eqlIgnoreCase(act, "stand") or std.ascii.eqlIgnoreCase(act, "m")) {
                    try stdout.print("{s}Megálltál ({d} pont).{s}\n", .{ CYAN, p_hand.score(), RESET });
                    break;
                } else if (can_double and (std.ascii.eqlIgnoreCase(act, "d") or std.ascii.eqlIgnoreCase(act, "double"))) {
                    bankroll -= bet;
                    bet *= 2;
                    const c = try deck.draw();
                    try p_hand.add(c);
                    try stdout.print("{s}Duplázás! Húzott lap: {s}{s} ({d} pont){s}\n", .{ YELLOW, c.rankStr(), c.suit.symbol(), p_hand.score(), RESET });
                    break;
                } else {
                    try stdout.print("{s}Érvénytelen választás!{s}\n", .{ RED, RESET });
                }
            }
        }

        try playBotTurn(stdout, "Z", &z_hand, d_up, &deck);

        if (!x_hand.isBust() or !p_hand.isBust() or !z_hand.isBust()) {
            try stdout.print("\nAz osztó következik...\n", .{});
            while (d_hand.score() < 17) {
                try d_hand.add(try deck.draw());
            }
        }

        const d_score = d_hand.score();
        const d_bj = d_hand.isBlackjack();
        const p_score = p_hand.score();
        const p_bj = p_hand.isBlackjack();

        try renderTable(stdout, x_hand, p_hand, z_hand, d_hand, false, bankroll, bet, num_decks);
        try stdout.print("{s}{s}═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════{s}\n", .{ BOLD, CYAN, RESET });
        try settleBot(stdout, "X", x_hand, d_score, d_bj);

        if (p_hand.isBust()) {
            try stdout.print("{s}{s}Játékos (Te): Besokalltál ({d} pont)! Elvesztetted a tétet (-${d}).{s}\n", .{ BOLD, RED, p_score, bet, RESET });
        } else if (p_bj and d_bj) {
            try stdout.print("{s}{s}Játékos (Te): Döntetlen (Push)! Mindkét félnek Blackjackje van.{s}\n", .{ BOLD, YELLOW, RESET });
            bankroll += bet;
        } else if (p_bj) {
            const profit = @divFloor(bet * 3, 2);
            try stdout.print("{s}{s}Játékos (Te): ★ BLACKJACK! Nyertél 3:2 arányban! (+${d}){s}\n", .{ BOLD, GREEN, profit, RESET });
            bankroll += bet + profit;
        } else if (d_bj) {
            try stdout.print("{s}{s}Játékos (Te): Az osztónak Blackjackje van! Vesztettél (-${d}).{s}\n", .{ BOLD, RED, bet, RESET });
        } else if (d_hand.isBust()) {
            try stdout.print("{s}{s}Játékos (Te): Az osztó besokallt ({d} pont)! Nyertél! (+${d}){s}\n", .{ BOLD, GREEN, d_score, bet, RESET });
            bankroll += bet * 2;
        } else if (p_score > d_score) {
            try stdout.print("{s}{s}Játékos (Te): Nyertél! ({d} vs {d}) (+${d}){s}\n", .{ BOLD, GREEN, p_score, d_score, bet, RESET });
            bankroll += bet * 2;
        } else if (d_score > p_score) {
            try stdout.print("{s}{s}Játékos (Te): Az osztó nyert ({d} vs {d}). (-${d}){s}\n", .{ BOLD, RED, d_score, p_score, bet, RESET });
        } else {
            try stdout.print("{s}{s}Játékos (Te): Döntetlen (Push, {d} pont)! A tét visszajár.{s}\n", .{ BOLD, YELLOW, p_score, RESET });
            bankroll += bet;
        }

        try settleBot(stdout, "Z", z_hand, d_score, d_bj);
        try stdout.print("\nJelenlegi egyenleged: {s}${d}{s}\n", .{ GREEN, bankroll, RESET });

        try stdout.print("\nSzeretnél még egy kört játszani? (i/n) [i]: ", .{});
        try stdout.flush();
        if (try readLineTrim(stdin)) |cont| {
            if (std.ascii.eqlIgnoreCase(cont, "n") or std.ascii.eqlIgnoreCase(cont, "nem") or
                std.ascii.eqlIgnoreCase(cont, "no") or std.ascii.eqlIgnoreCase(cont, "q"))
            {
                break :gameLoop;
            }
        } else {
            break :gameLoop;
        }
    }

    try stdout.print("\n{s}Köszönjük a játékot! Végső egyenleged: ${d}. Viszlát!{s}\n", .{ CYAN, bankroll, RESET });
    try stdout.flush();
}
