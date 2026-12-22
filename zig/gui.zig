const std = @import("std");

// ==============================================================================
// Blackjack (21) - Zig Web GUI Implementation (Zig 0.17+)
//   - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
//   - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
//   - Blackjack pays 3:2, Dealer stands on 17+
//   - In-process HTTP server via std.Io.net
// ==============================================================================

const HEADER_HTML = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: {d}\r\nConnection: close\r\n\r\n";
const HEADER_JSON = "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: {d}\r\nConnection: close\r\n\r\n";
const HEADER_NOT_FOUND = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n";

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

    pub fn name(self: Suit) []const u8 {
        return switch (self) {
            .spades => "Spades",
            .hearts => "Hearts",
            .diamonds => "Diamonds",
            .clubs => "Clubs",
        };
    }

    pub fn isRed(self: Suit) bool {
        return self == .hearts or self == .diamonds;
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

    pub fn isRed(self: Card) bool {
        return self.suit.isRed();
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

fn calcScore(cards: []const Card) u32 {
    var total: u32 = 0;
    var aces: u32 = 0;
    for (cards) |c| {
        total += c.value();
        if (c.rank == 1) aces += 1;
    }
    while (total > 21 and aces > 0) {
        total -= 10;
        aces -= 1;
    }
    return total;
}

fn isBlackjack(cards: []const Card) bool {
    return cards.len == 2 and calcScore(cards) == 21;
}

const Deck = struct {
    allocator: std.mem.Allocator,
    cards: std.ArrayList(Card),
    prng: std.Random.DefaultPrng,
    num_decks: usize,

    pub fn init(allocator: std.mem.Allocator, seed: u64) !Deck {
        var d = Deck{
            .allocator = allocator,
            .cards = .empty,
            .prng = std.Random.DefaultPrng.init(seed),
            .num_decks = 1,
        };
        try d.reset();
        return d;
    }

    pub fn deinit(self: *Deck) void {
        self.cards.deinit(self.allocator);
    }

    pub fn setDecks(self: *Deck, n: usize) !void {
        self.num_decks = if (n == 4) 4 else 1;
        try self.reset();
    }

    pub fn reset(self: *Deck) !void {
        self.cards.clearRetainingCapacity();
        var d_idx: usize = 0;
        while (d_idx < self.num_decks) : (d_idx += 1) {
            var s: u8 = 0;
            while (s < 4) : (s += 1) {
                var r: u8 = 1;
                while (r <= 13) : (r += 1) {
                    try self.cards.append(self.allocator, Card{ .rank = r, .suit = @enumFromInt(s) });
                }
            }
        }
        self.shuffle();
    }

    pub fn shuffle(self: *Deck) void {
        var random = self.prng.random();
        var i = self.cards.items.len;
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

const SeatStatus = struct {
    buf: [96]u8 = undefined,
    len: usize = 0,
    kind: []const u8 = "info",

    pub fn set(self: *SeatStatus, kind: []const u8, comptime fmt: []const u8, args: anytype) void {
        const s = std.fmt.bufPrint(&self.buf, fmt, args) catch "";
        self.len = s.len;
        self.kind = kind;
    }

    pub fn text(self: *const SeatStatus) []const u8 {
        return self.buf[0..self.len];
    }
};

const GameState = struct {
    allocator: std.mem.Allocator,
    deck: Deck,
    x_hand: std.ArrayList(Card),
    player_hand: std.ArrayList(Card),
    z_hand: std.ArrayList(Card),
    dealer_hand: std.ArrayList(Card),
    x_status: SeatStatus,
    p_status: SeatStatus,
    z_status: SeatStatus,
    banner: SeatStatus,
    chips: i32,
    current_bet: i32,
    in_round: bool,
    hide_dealer: bool,
    game_over: bool,

    pub fn init(allocator: std.mem.Allocator, seed: u64) !GameState {
        var g = GameState{
            .allocator = allocator,
            .deck = try Deck.init(allocator, seed),
            .x_hand = .empty,
            .player_hand = .empty,
            .z_hand = .empty,
            .dealer_hand = .empty,
            .x_status = .{},
            .p_status = .{},
            .z_status = .{},
            .banner = .{},
            .chips = 1000,
            .current_bet = 50,
            .in_round = false,
            .hide_dealer = true,
            .game_over = false,
        };
        g.x_status.set("info", "Várakozik...", .{});
        g.p_status.set("info", "Várakozik...", .{});
        g.z_status.set("info", "Várakozik...", .{});
        g.banner.set("info", "Tegyél tétet és kattints az Osztás gombra!", .{});
        return g;
    }

    pub fn deinit(self: *GameState) void {
        self.deck.deinit();
        self.x_hand.deinit(self.allocator);
        self.player_hand.deinit(self.allocator);
        self.z_hand.deinit(self.allocator);
        self.dealer_hand.deinit(self.allocator);
    }

    pub fn actionDeck(self: *GameState, count: usize) !void {
        if (self.in_round) return;
        try self.deck.setDecks(count);
        self.banner.set("info", "Pakli beállítva: {d} pakli ({d} lap).", .{ self.deck.num_decks, self.deck.num_decks * 52 });
    }

    fn botShouldHit(sc: u32, d_up: u32) bool {
        return sc < 12 or (sc >= 12 and sc <= 16 and d_up >= 7);
    }

    fn playBot(self: *GameState, hand: *std.ArrayList(Card), status: *SeatStatus, d_up: u32) !void {
        if (isBlackjack(hand.items)) {
            status.set("win", "★ Blackjack!", .{});
            return;
        }
        while (true) {
            const sc = calcScore(hand.items);
            if (sc > 21) {
                status.set("lose", "Besokallt ({d})", .{sc});
                return;
            }
            if (botShouldHit(sc, d_up)) {
                try hand.append(self.allocator, try self.deck.draw());
            } else {
                status.set("info", "Megállt ({d})", .{sc});
                return;
            }
        }
    }

    fn settleBot(hand: []const Card, status: *SeatStatus, d_score: u32, d_bj: bool) void {
        const sc = calcScore(hand);
        const bj = isBlackjack(hand);
        if (sc > 21) {
            status.set("lose", "Besokallt ({d}) - Vesztett", .{sc});
        } else if (bj and d_bj) {
            status.set("push", "Döntetlen (Push)", .{});
        } else if (bj) {
            status.set("win", "★ BLACKJACK! Nyert (3:2)", .{});
        } else if (d_bj) {
            status.set("lose", "Vesztett (Osztó BJ)", .{});
        } else if (d_score > 21 or sc > d_score) {
            status.set("win", "Nyert ({d} vs {d})", .{ sc, d_score });
        } else if (d_score > sc) {
            status.set("lose", "Vesztett ({d} vs {d})", .{ sc, d_score });
        } else {
            status.set("push", "Döntetlen ({d})", .{sc});
        }
    }

    pub fn actionDeal(self: *GameState) !void {
        if (self.chips < 10) {
            self.banner.set("lose", "Nincs elég zsetonod! Kattints az Újratöltés gombra.", .{});
            self.game_over = true;
            return;
        }
        if (self.current_bet > self.chips) {
            self.current_bet = self.chips;
        }
        self.chips -= self.current_bet;
        self.in_round = true;
        self.hide_dealer = true;
        self.game_over = false;

        self.x_hand.clearRetainingCapacity();
        self.player_hand.clearRetainingCapacity();
        self.z_hand.clearRetainingCapacity();
        self.dealer_hand.clearRetainingCapacity();

        try self.x_hand.append(self.allocator, try self.deck.draw());
        try self.x_hand.append(self.allocator, try self.deck.draw());
        try self.player_hand.append(self.allocator, try self.deck.draw());
        try self.player_hand.append(self.allocator, try self.deck.draw());
        try self.z_hand.append(self.allocator, try self.deck.draw());
        try self.z_hand.append(self.allocator, try self.deck.draw());
        try self.dealer_hand.append(self.allocator, try self.deck.draw());
        try self.dealer_hand.append(self.allocator, try self.deck.draw());

        const d_up = self.dealer_hand.items[0].value();
        try self.playBot(&self.x_hand, &self.x_status, d_up);
        self.p_status.set("active", "Te következel!", .{});
        self.z_status.set("info", "Várakozik...", .{});
        self.banner.set("info", "X (Gép) lépett. Te következel: Hit, Stand vagy Double!", .{});

        if (calcScore(self.player_hand.items) == 21) {
            try self.endRound();
        }
    }

    pub fn actionHit(self: *GameState) !void {
        if (!self.in_round) return;
        try self.player_hand.append(self.allocator, try self.deck.draw());
        if (calcScore(self.player_hand.items) >= 21) {
            try self.endRound();
        }
    }

    pub fn actionStand(self: *GameState) !void {
        if (!self.in_round) return;
        try self.endRound();
    }

    pub fn actionDouble(self: *GameState) !void {
        if (!self.in_round or self.player_hand.items.len != 2 or self.chips < self.current_bet) return;
        self.chips -= self.current_bet;
        self.current_bet *= 2;
        try self.player_hand.append(self.allocator, try self.deck.draw());
        try self.endRound();
    }

    pub fn actionBet(self: *GameState, delta: i32) void {
        if (self.in_round) return;
        var nxt = self.current_bet + delta;
        if (nxt < 10) nxt = 10;
        if (nxt > self.chips) nxt = if (self.chips >= 10) self.chips else 10;
        self.current_bet = nxt;
    }

    pub fn actionRefill(self: *GameState) void {
        self.chips = 1000;
        self.game_over = false;
        self.banner.set("info", "Újratöltve: $1000! Jó játékot!", .{});
    }

    pub fn endRound(self: *GameState) !void {
        self.in_round = false;
        self.hide_dealer = false;

        const d_up = self.dealer_hand.items[0].value();
        try self.playBot(&self.z_hand, &self.z_status, d_up);

        const x_sc = calcScore(self.x_hand.items);
        const p_sc = calcScore(self.player_hand.items);
        const z_sc = calcScore(self.z_hand.items);

        if (x_sc <= 21 or p_sc <= 21 or z_sc <= 21) {
            while (calcScore(self.dealer_hand.items) < 17) {
                try self.dealer_hand.append(self.allocator, try self.deck.draw());
            }
        }

        const d_sc = calcScore(self.dealer_hand.items);
        const p_bj = isBlackjack(self.player_hand.items);
        const d_bj = isBlackjack(self.dealer_hand.items);
        const bet = self.current_bet;

        settleBot(self.x_hand.items, &self.x_status, d_sc, d_bj);
        settleBot(self.z_hand.items, &self.z_status, d_sc, d_bj);

        if (p_sc > 21) {
            self.p_status.set("lose", "Besokalltál ({d})! -${d}", .{ p_sc, bet });
            self.banner.set("lose", "Besokalltál ({d})! Vesztettél: -${d}.", .{ p_sc, bet });
        } else if (p_bj and d_bj) {
            self.p_status.set("push", "Döntetlen (Push)", .{});
            self.banner.set("push", "Mindkét félnek Blackjackje van! Döntetlen (Push)!", .{});
            self.chips += bet;
        } else if (p_bj) {
            const profit = @divFloor(bet * 3, 2);
            self.p_status.set("win", "★ BLACKJACK! +${d}", .{profit});
            self.banner.set("win", "★ BLACKJACK! ★ Nyertél: +${d}!", .{profit});
            self.chips += bet + profit;
        } else if (d_bj) {
            self.p_status.set("lose", "Vesztettél (Osztó BJ) -${d}", .{bet});
            self.banner.set("lose", "Az osztónak Blackjackje van! Vesztettél: -${d}.", .{bet});
        } else if (d_sc > 21) {
            self.p_status.set("win", "Nyertél! +${d}", .{bet});
            self.banner.set("win", "Az osztó besokallt ({d})! Nyertél: +${d}!", .{ d_sc, bet });
            self.chips += bet * 2;
        } else if (p_sc > d_sc) {
            self.p_status.set("win", "Nyertél ({d} vs {d}) +${d}", .{ p_sc, d_sc, bet });
            self.banner.set("win", "Nyertél ({d} vs {d})! Nyeremény: +${d}!", .{ p_sc, d_sc, bet });
            self.chips += bet * 2;
        } else if (d_sc > p_sc) {
            self.p_status.set("lose", "Vesztettél ({d} vs {d})", .{ d_sc, p_sc });
            self.banner.set("lose", "Az osztó nyert ({d} vs {d})! Vesztettél: -${d}.", .{ d_sc, p_sc, bet });
        } else {
            self.p_status.set("push", "Döntetlen ({d})", .{p_sc});
            self.banner.set("push", "Döntetlen (Push, {d} pont)! Tét visszajár.", .{p_sc});
            self.chips += bet;
        }

        if (self.chips < 10) {
            self.game_over = true;
        }
    }
};

fn writeJsonString(writer: *std.Io.Writer, s: []const u8) !void {
    try writer.writeByte('"');
    for (s) |ch| {
        switch (ch) {
            '"' => try writer.writeAll("\\\""),
            '\\' => try writer.writeAll("\\\\"),
            '\n' => try writer.writeAll("\\n"),
            '\r' => try writer.writeAll("\\r"),
            '\t' => try writer.writeAll("\\t"),
            else => try writer.writeByte(ch),
        }
    }
    try writer.writeByte('"');
}

fn writeCardsJson(writer: *std.Io.Writer, cards: []const Card) !void {
    try writer.writeByte('[');
    for (cards, 0..) |c, i| {
        if (i > 0) try writer.writeByte(',');
        try writer.print("{{\"rank\":\"{s}\",\"suit\":\"{s}\",\"symbol\":\"{s}\",\"isRed\":{s}}}", .{
            c.rankStr(), c.suit.name(), c.suit.symbol(), if (c.isRed()) "true" else "false",
        });
    }
    try writer.writeByte(']');
}

fn writeSeatJson(writer: *std.Io.Writer, name: []const u8, cards: []const Card, status: *const SeatStatus) !void {
    try writer.writeAll("{\"name\":");
    try writeJsonString(writer, name);
    try writer.writeAll(",\"hand\":");
    try writeCardsJson(writer, cards);
    try writer.print(",\"score\":{d},\"status\":", .{calcScore(cards)});
    try writeJsonString(writer, status.text());
    try writer.writeAll(",\"statusType\":");
    try writeJsonString(writer, status.kind);
    try writer.writeByte('}');
}

fn stateToJson(state: *const GameState, allocator: std.mem.Allocator) ![]u8 {
    var json_out = std.Io.Writer.Allocating.init(allocator);
    errdefer json_out.deinit();
    const writer = &json_out.writer;

    try writer.writeAll("{\"dealerHand\":");
    if (state.hide_dealer and state.dealer_hand.items.len >= 2) {
        const c = state.dealer_hand.items[0];
        try writer.print("[{{\"rank\":\"{s}\",\"suit\":\"{s}\",\"symbol\":\"{s}\",\"isRed\":{s}}},{{\"rank\":\"?\",\"suit\":\"hidden\",\"symbol\":\"?\",\"isRed\":false}}]", .{
            c.rankStr(), c.suit.name(), c.suit.symbol(), if (c.isRed()) "true" else "false",
        });
    } else {
        try writeCardsJson(writer, state.dealer_hand.items);
    }

    const d_score = if (state.hide_dealer and state.dealer_hand.items.len >= 2)
        state.dealer_hand.items[0].value()
    else
        calcScore(state.dealer_hand.items);

    try writer.print(",\"dealerScore\":{d},\"xSeat\":", .{d_score});
    try writeSeatJson(writer, "X (Gép)", state.x_hand.items, &state.x_status);
    try writer.writeAll(",\"playerSeat\":");
    try writeSeatJson(writer, "Játékos (Te)", state.player_hand.items, &state.p_status);
    try writer.writeAll(",\"zSeat\":");
    try writeSeatJson(writer, "Z (Gép)", state.z_hand.items, &state.z_status);

    try writer.print(",\"chips\":{d},\"currentBet\":{d},\"numDecks\":{d},\"inRound\":{s},\"hideDealer\":{s},\"gameOver\":{s},\"message\":", .{
        state.chips,
        state.current_bet,
        state.deck.num_decks,
        if (state.in_round) "true" else "false",
        if (state.hide_dealer) "true" else "false",
        if (state.game_over) "true" else "false",
    });
    try writeJsonString(writer, state.banner.text());
    try writer.writeAll(",\"msgType\":");
    try writeJsonString(writer, state.banner.kind);
    try writer.writeByte('}');

    return json_out.toOwnedSlice();
}

const HTML_PAGE =
    \\<!DOCTYPE html>
    \\<html lang="hu">
    \\<head>
    \\<meta charset="UTF-8">
    \\<meta name="viewport" content="width=device-width, initial-scale=1.0">
    \\<title>♠ ♥ Blackjack Kaszinó (21) ♦ ♣ - Zig</title>
    \\<meta name="author" content="Mihaly Nyilas, @dabzse, @mny, @mnyilas">
    \\<style>
    \\  * { box-sizing: border-box; margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, sans-serif; }
    \\  body { background: radial-gradient(circle at center, #0d5c35 0%, #062b19 100%); color: #fff; min-height: 100vh; display: flex; flex-direction: column; align-items: center; padding: 18px; }
    \\  .container { width: 100%; max-width: 1020px; display: flex; flex-direction: column; gap: 16px; }
    \\  .header { display: flex; justify-content: space-between; align-items: center; background: rgba(0,0,0,0.35); padding: 12px 22px; border-radius: 12px; border: 1px solid rgba(255,215,0,0.3); }
    \\  .title { font-size: 20px; font-weight: bold; color: #ffd54f; }
    \\  .stats { display: flex; gap: 18px; font-size: 16px; font-weight: bold; }
    \\  .chips { color: #81c784; }
    \\  .bet { color: #f3e5ab; }
    \\  .deck-select { display: flex; gap: 6px; }
    \\  .deck-btn { padding: 6px 12px; font-size: 13px; border-radius: 6px; border: 1px solid #ffd54f; background: rgba(0,0,0,0.4); color: #fff; cursor: pointer; font-weight: bold; }
    \\  .deck-btn.active { background: #d4af37; color: #000; }
    \\  .deck-btn:disabled { opacity: 0.5; cursor: not-allowed; }
    \\  .table-area { background: rgba(7,46,26,0.72); border: 2px solid #2e7d32; border-radius: 18px; padding: 20px; display: flex; flex-direction: column; gap: 18px; box-shadow: 0 10px 30px rgba(0,0,0,0.5); }
    \\  .dealer-zone { display: flex; flex-direction: column; align-items: center; gap: 10px; }
    \\  .seats-row { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; }
    \\  .seat { background: rgba(0,0,0,0.28); border: 1.5px solid #2e7d32; border-radius: 12px; padding: 12px; display: flex; flex-direction: column; gap: 8px; min-height: 175px; }
    \\  .seat.player { border: 2px solid #d4af37; background: rgba(212,175,55,0.08); }
    \\  .hand-title { font-size: 15px; font-weight: bold; color: #e8f5e9; display: flex; justify-content: space-between; }
    \\  .seat.player .hand-title { color: #ffd54f; }
    \\  .score-badge { background: rgba(0,0,0,0.5); padding: 2px 9px; border-radius: 10px; color: #ffd54f; font-size: 13px; }
    \\  .cards { display: flex; gap: 8px; flex-wrap: wrap; min-height: 100px; align-items: center; }
    \\  .card { width: 68px; height: 100px; background: #fff; border-radius: 8px; box-shadow: 2px 4px 10px rgba(0,0,0,0.45); display: flex; flex-direction: column; justify-content: space-between; padding: 6px; font-weight: bold; color: #212121; }
    \\  .card.red { color: #d32f2f; }
    \\  .card.hidden { background: linear-gradient(135deg, #1a253a 0%, #2c3e50 100%); border: 2px solid #fff; color: #546e7a; align-items: center; justify-content: center; font-size: 28px; }
    \\  .card-rank-top { font-size: 13px; }
    \\  .card-sym { font-size: 24px; text-align: center; }
    \\  .card-rank-bot { font-size: 13px; text-align: right; }
    \\  .seat-status { font-size: 13px; font-weight: bold; min-height: 18px; }
    \\  .seat-status.win { color: #66bb6a; }
    \\  .seat-status.lose { color: #ef5350; }
    \\  .seat-status.push { color: #ffca28; }
    \\  .seat-status.active { color: #4fc3f7; }
    \\  .seat-status.info { color: #b9f6ca; }
    \\  .banner { text-align: center; font-size: 17px; font-weight: bold; padding: 12px; border-radius: 10px; background: rgba(0,0,0,0.4); }
    \\  .banner.win { color: #66bb6a; }
    \\  .banner.lose { color: #ef5350; }
    \\  .banner.push { color: #ffca28; }
    \\  .controls { display: flex; justify-content: center; gap: 12px; flex-wrap: wrap; }
    \\  button { padding: 11px 22px; font-size: 14px; font-weight: bold; border: none; border-radius: 8px; cursor: pointer; transition: 0.15s; box-shadow: 0 3px 6px rgba(0,0,0,0.3); }
    \\  button:hover:not(:disabled) { transform: translateY(-2px); filter: brightness(1.1); }
    \\  button:disabled { opacity: 0.4; cursor: not-allowed; }
    \\  .btn-bet { background: #37474f; color: #fff; }
    \\  .btn-deal { background: #d4af37; color: #000; font-size: 15px; padding: 11px 30px; }
    \\  .btn-hit { background: #2e7d32; color: #fff; }
    \\  .btn-stand { background: #c62828; color: #fff; }
    \\  .btn-double { background: #0277bd; color: #fff; }
    \\</style>
    \\</head>
    \\<body>
    \\<div class="container">
    \\  <div class="header">
    \\    <div class="title">♠ ♥ BLACKJACK (21) ♦ ♣</div>
    \\    <div class="deck-select">
    \\      <button id="btn-deck1" class="deck-btn active" onclick="doAction('deck', 'count=1')">1 pakli (52)</button>
    \\      <button id="btn-deck4" class="deck-btn" onclick="doAction('deck', 'count=4')">4 pakli (208)</button>
    \\    </div>
    \\    <div class="stats">
    \\      <div class="chips" id="chipsText">Zseton: $1000</div>
    \\      <div class="bet" id="betText">Tét: $50</div>
    \\    </div>
    \\  </div>
    \\  <div class="table-area">
    \\    <div class="dealer-zone">
    \\      <div class="hand-title"><span>Osztó (Dealer) keze</span><span class="score-badge" id="dealerScore">0</span></div>
    \\      <div class="cards" id="dealerHand"></div>
    \\    </div>
    \\    <div class="seats-row">
    \\      <div class="seat"><div class="hand-title"><span>X (Gép)</span><span class="score-badge" id="xScore">0</span></div><div class="cards" id="xCards"></div><div class="seat-status info" id="xStatus">Várakozik...</div></div>
    \\      <div class="seat player"><div class="hand-title"><span>Játékos (Te)</span><span class="score-badge" id="pScore">0</span></div><div class="cards" id="pCards"></div><div class="seat-status info" id="pStatus">Várakozik...</div></div>
    \\      <div class="seat"><div class="hand-title"><span>Z (Gép)</span><span class="score-badge" id="zScore">0</span></div><div class="cards" id="zCards"></div><div class="seat-status info" id="zStatus">Várakozik...</div></div>
    \\    </div>
    \\  </div>
    \\  <div class="banner" id="banner">Tegyél tétet és kattints az Osztás gombra!</div>
    \\  <div class="controls" id="betControls">
    \\    <button class="btn-bet" onclick="doAction('bet', 'delta=-25')">-25</button>
    \\    <button class="btn-bet" onclick="doAction('bet', 'delta=25')">+25</button>
    \\    <button class="btn-bet" onclick="doAction('bet', 'delta=100')">+100</button>
    \\    <button class="btn-deal" onclick="doAction('deal')">OSZTÁS</button>
    \\    <button class="btn-bet" id="btnRefill" style="display:none; background:#6a1b9a;" onclick="doAction('refill')">ÚJRATÖLTÉS ($1000)</button>
    \\  </div>
    \\  <div class="controls" id="actionControls" style="display:none;">
    \\    <button class="btn-hit" onclick="doAction('hit')">Lapkérés (Hit)</button>
    \\    <button class="btn-stand" onclick="doAction('stand')">Megállás (Stand)</button>
    \\    <button class="btn-double" id="btnDouble" onclick="doAction('double')">Duplázás (Double)</button>
    \\  </div>
    \\</div>
    \\<script>
    \\function renderCard(c) {
    \\  if (c.rank === '?') return '<div class="card hidden">♠</div>';
    \\  const red = c.isRed ? ' red' : '';
    \\  return `<div class="card${red}"><div class="card-rank-top">${c.rank}${c.symbol}</div><div class="card-sym">${c.symbol}</div><div class="card-rank-bot">${c.rank}${c.symbol}</div></div>`;
    \\}
    \\function renderSeat(seat, cardsId, scoreId, statusId) {
    \\  document.getElementById(cardsId).innerHTML = seat.hand.map(renderCard).join('');
    \\  document.getElementById(scoreId).innerText = seat.score;
    \\  const st = document.getElementById(statusId);
    \\  st.innerText = seat.status;
    \\  st.className = 'seat-status ' + seat.statusType;
    \\}
    \\function updateUI(s) {
    \\  document.getElementById('chipsText').textContent = 'Zseton: $' + s.chips;
    \\  document.getElementById('betText').textContent = 'Tét: $' + s.currentBet;
    \\  const d1 = document.getElementById('btn-deck1');
    \\  const d4 = document.getElementById('btn-deck4');
    \\  d1.className = 'deck-btn' + (s.numDecks === 1 ? ' active' : '');
    \\  d4.className = 'deck-btn' + (s.numDecks === 4 ? ' active' : '');
    \\  d1.disabled = s.inRound;
    \\  d4.disabled = s.inRound;
    \\  document.getElementById('dealerScore').textContent = s.hideDealer && s.dealerHand.length ? (s.dealerScore + ' + ?') : s.dealerScore;
    \\  document.getElementById('dealerHand').innerHTML = s.dealerHand.map(renderCard).join('');
    \\  renderSeat(s.xSeat, 'xCards', 'xScore', 'xStatus');
    \\  renderSeat(s.playerSeat, 'pCards', 'pScore', 'pStatus');
    \\  renderSeat(s.zSeat, 'zCards', 'zScore', 'zStatus');
    \\  const b = document.getElementById('banner');
    \\  b.textContent = s.message;
    \\  b.className = 'banner ' + s.msgType;
    \\  document.getElementById('betControls').style.display = s.inRound ? 'none' : 'flex';
    \\  document.getElementById('actionControls').style.display = s.inRound ? 'flex' : 'none';
    \\  document.getElementById('btnRefill').style.display = s.gameOver ? 'inline-block' : 'none';
    \\  document.getElementById('btnDouble').disabled = !(s.inRound && s.playerSeat.hand.length === 2 && s.chips >= s.currentBet);
    \\}
    \\async function doAction(action, extra) {
    \\  const url = '/api/action?action=' + action + (extra ? '&' + extra : '');
    \\  const res = await fetch(url);
    \\  updateUI(await res.json());
    \\}
    \\fetch('/api/state').then(r => r.json()).then(updateUI);
    \\</script>
    \\</body>
    \\</html>
;

fn openBrowser(io: std.Io, url: []const u8) void {
    const xdg_cmd = [_][]const u8{ "/usr/bin/xdg-open", url };
    _ = std.process.spawn(io, .{ .argv = &xdg_cmd }) catch {
        const mac_cmd = [_][]const u8{ "/usr/bin/open", url };
        _ = std.process.spawn(io, .{ .argv = &mac_cmd }) catch {};
    };
}

fn handleConnection(allocator: std.mem.Allocator, io: std.Io, game: *GameState, stream: std.Io.net.Stream) !void {
    defer stream.close(io);

    var read_buf: [4096]u8 = undefined;
    var r = stream.reader(io, &read_buf);
    const first_line = (try r.interface.takeDelimiter('\n')) orelse return;
    const trimmed = std.mem.trim(u8, first_line, "\r\n");

    var parts = std.mem.tokenizeScalar(u8, trimmed, ' ');
    _ = parts.next() orelse return;
    const target = parts.next() orelse return;

    var path: []const u8 = target;
    var query: []const u8 = "";
    if (std.mem.indexOfScalar(u8, target, '?')) |q_idx| {
        path = target[0..q_idx];
        query = target[q_idx + 1 ..];
    }

    var write_buf: [4096]u8 = undefined;
    var w = stream.writer(io, &write_buf);
    const out = &w.interface;

    if (std.mem.eql(u8, path, "/")) {
        var header_buf: [256]u8 = undefined;
        const header = try std.fmt.bufPrint(&header_buf, HEADER_HTML, .{HTML_PAGE.len});
        try out.writeAll(header);
        try out.writeAll(HTML_PAGE);
    } else if (std.mem.eql(u8, path, "/api/state")) {
        const json_bytes = try stateToJson(game, allocator);
        defer allocator.free(json_bytes);

        var header_buf: [256]u8 = undefined;
        const header = try std.fmt.bufPrint(&header_buf, HEADER_JSON, .{json_bytes.len});
        try out.writeAll(header);
        try out.writeAll(json_bytes);
    } else if (std.mem.eql(u8, path, "/api/action")) {
        var act: []const u8 = "";
        var delta: i32 = 0;
        var count: usize = 1;
        var param_iter = std.mem.splitScalar(u8, query, '&');
        while (param_iter.next()) |param| {
            if (std.mem.startsWith(u8, param, "action=")) {
                act = param["action=".len..];
            } else if (std.mem.startsWith(u8, param, "delta=")) {
                delta = std.fmt.parseInt(i32, param["delta=".len..], 10) catch 0;
            } else if (std.mem.startsWith(u8, param, "count=")) {
                count = std.fmt.parseInt(usize, param["count=".len..], 10) catch 1;
            }
        }

        if (std.mem.eql(u8, act, "deck")) {
            try game.actionDeck(count);
        } else if (std.mem.eql(u8, act, "deal")) {
            try game.actionDeal();
        } else if (std.mem.eql(u8, act, "hit")) {
            try game.actionHit();
        } else if (std.mem.eql(u8, act, "stand")) {
            try game.actionStand();
        } else if (std.mem.eql(u8, act, "double")) {
            try game.actionDouble();
        } else if (std.mem.eql(u8, act, "bet")) {
            game.actionBet(delta);
        } else if (std.mem.eql(u8, act, "refill")) {
            game.actionRefill();
        }

        const json_bytes = try stateToJson(game, allocator);
        defer allocator.free(json_bytes);

        var header_buf: [256]u8 = undefined;
        const header = try std.fmt.bufPrint(&header_buf, HEADER_JSON, .{json_bytes.len});
        try out.writeAll(header);
        try out.writeAll(json_bytes);
    } else {
        try out.writeAll(HEADER_NOT_FOUND);
    }
    try out.flush();
}

pub fn main(init: std.process.Init) !void {
    const allocator = init.gpa;
    const io = init.io;

    var seed: u64 = undefined;
    io.random(std.mem.asBytes(&seed));

    var game = try GameState.init(allocator, seed);
    defer game.deinit();

    const address = try std.Io.net.IpAddress.parseIp4("127.0.0.1", 0);
    var server = try address.listen(io, .{ .reuse_address = true });
    defer server.deinit(io);

    const port = server.socket.address.getPort();
    var out_buf: [1024]u8 = undefined;
    var out_w = std.Io.File.stdout().writer(io, &out_buf);
    const stdout = &out_w.interface;
    try stdout.print("♠ ♥ Blackjack Casino (21) ♦ ♣\n", .{});
    try stdout.print("Zig Web GUI elérhető: http://127.0.0.1:{d}\n", .{port});
    try stdout.print("Nyomj Ctrl+C billentyűt a kilépéshez.\n", .{});
    try stdout.flush();

    var url_buf: [64]u8 = undefined;
    const url = try std.fmt.bufPrint(&url_buf, "http://127.0.0.1:{d}", .{port});
    openBrowser(io, url);

    while (true) {
        const stream = try server.accept(io);
        handleConnection(allocator, io, &game, stream) catch |err| {
            std.debug.print("Hiba a kérés során: {any}\n", .{err});
        };
    }
}
