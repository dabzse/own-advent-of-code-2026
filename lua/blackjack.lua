#!/usr/bin/env lua
--[[
    Blackjack (21) - Lua CLI Implementation
    - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
    - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
    - Blackjack pays 3:2, Dealer stands on 17+
    - Hit, Stand, Double Down
]]

math.randomseed(os.time())
for _ = 1, 5 do math.random() end

local Colors = {
    Reset  = "\27[0m",
    Bold   = "\27[1m",
    Red    = "\27[31m",
    Green  = "\27[32m",
    Yellow = "\27[33m",
    Cyan   = "\27[36m",
    White  = "\27[37m",
    Gray   = "\27[90m"
}

local SUIT_SYMBOLS = {
    Spades   = "♠",
    Hearts   = "♥",
    Diamonds = "♦",
    Clubs    = "♣"
}

local SUITS = {"Spades", "Hearts", "Diamonds", "Clubs"}
local RANKS = {"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"}

local function get_card_value(rank)
    if rank == "J" or rank == "Q" or rank == "K" then return 10 end
    if rank == "A" then return 11 end
    return tonumber(rank) or 0
end

local function create_card(rank, suit)
    local color = (suit == "Hearts" or suit == "Diamonds") and Colors.Red or Colors.White
    return {
        rank   = rank,
        suit   = suit,
        value  = get_card_value(rank),
        symbol = SUIT_SYMBOLS[suit] or "?",
        color  = color
    }
end

local function format_card(c)
    return c.rank .. c.symbol
end

local function create_deck(num_decks)
    local deck = { cards = {}, num_decks = num_decks or 1 }

    function deck:reset()
        self.cards = {}
        for _ = 1, self.num_decks do
            for _, suit in ipairs(SUITS) do
                for _, rank in ipairs(RANKS) do
                    table.insert(self.cards, create_card(rank, suit))
                end
            end
        end
        for i = #self.cards, 2, -1 do
            local j = math.random(i)
            self.cards[i], self.cards[j] = self.cards[j], self.cards[i]
        end
    end

    function deck:draw()
        if #self.cards < 15 then self:reset() end
        return table.remove(self.cards)
    end

    deck:reset()
    return deck
end

local function calc_score(hand)
    local total = 0
    local aces = 0
    for _, c in ipairs(hand) do
        total = total + c.value
        if c.rank == "A" then aces = aces + 1 end
    end
    while total > 21 and aces > 0 do
        total = total - 10
        aces = aces - 1
    end
    return total
end

local function is_blackjack(hand)
    return #hand == 2 and calc_score(hand) == 21
end

local function render_cards(hand, hide_second)
    if #hand == 0 then return end
    local l0, l1, l2, l3, l4 = {}, {}, {}, {}, {}
    for i, c in ipairs(hand) do
        if i == 2 and hide_second then
            table.insert(l0, Colors.Gray .. "┌─────┐" .. Colors.Reset)
            table.insert(l1, Colors.Gray .. "│░░░░░│" .. Colors.Reset)
            table.insert(l2, Colors.Gray .. "│░ ? ░│" .. Colors.Reset)
            table.insert(l3, Colors.Gray .. "│░░░░░│" .. Colors.Reset)
            table.insert(l4, Colors.Gray .. "└─────┘" .. Colors.Reset)
        else
            local rl = string.format("%-2s", c.rank)
            local rr = string.format("%2s", c.rank)
            table.insert(l0, Colors.White .. "┌─────┐" .. Colors.Reset)
            table.insert(l1, Colors.White .. "│" .. c.color .. rl .. "   " .. Colors.White .. "│" .. Colors.Reset)
            table.insert(l2, Colors.White .. "│  " .. c.color .. c.symbol .. Colors.White .. "  │" .. Colors.Reset)
            table.insert(l3, Colors.White .. "│   " .. c.color .. rr .. Colors.White .. "│" .. Colors.Reset)
            table.insert(l4, Colors.White .. "└─────┘" .. Colors.Reset)
        end
    end
    print(table.concat(l0, " "))
    print(table.concat(l1, " "))
    print(table.concat(l2, " "))
    print(table.concat(l3, " "))
    print(table.concat(l4, " "))
end

local function read_line(prompt)
    io.write(prompt)
    io.flush()
    local line = io.read("*l")
    if not line then return nil end
    return (line:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function print_banner()
    print(Colors.Cyan .. Colors.Bold)
    print("╔═════════════════════════════════════════════════════════════╗")
    print("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║")
    print("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║")
    print("║               Blackjack kifizetés aránya: 3:2               ║")
    print("╚═════════════════════════════════════════════════════════════╝" .. Colors.Reset)
end

local function show_table(x_hand, p_hand, z_hand, d_hand, hide_dealer, chips, bet, num_decks)
    print("\n" .. Colors.Cyan .. Colors.Bold .. "═════════════════════════════════════════════════════════════════" .. Colors.Reset)
    print(string.format(" Egyenleg: %s$%d%s  |  Tét: %s$%d%s  |  Pakli: %d (%d lap)",
        Colors.Green, chips, Colors.Reset, Colors.Yellow, bet, Colors.Reset, num_decks, num_decks * 52))
    print("-----------------------------------------------------------------")
    if hide_dealer then
        print(string.format("%sOsztó (Dealer) keze:%s [1 rejtett lap] (Látható: %s = %d pont)",
            Colors.Bold, Colors.Reset, format_card(d_hand[1]), d_hand[1].value))
    else
        print(string.format("%sOsztó (Dealer) keze:%s %s%d pont%s",
            Colors.Bold, Colors.Reset, Colors.Yellow, calc_score(d_hand), Colors.Reset))
    end
    render_cards(d_hand, hide_dealer)

    print("-----------------------------------------------------------------")
    print(string.format("%sX (Gép): %d pont%s", Colors.Cyan, calc_score(x_hand), Colors.Reset))
    render_cards(x_hand, false)

    print("-----------------------------------------------------------------")
    print(string.format("%s%sJátékos (Te) keze: %d pont  |  Tét: $%d%s", Colors.Bold, Colors.Yellow, calc_score(p_hand), bet, Colors.Reset))
    render_cards(p_hand, false)

    print("-----------------------------------------------------------------")
    print(string.format("%sZ (Gép): %d pont%s", Colors.Cyan, calc_score(z_hand), Colors.Reset))
    render_cards(z_hand, false)
    print(Colors.Cyan .. Colors.Bold .. "═════════════════════════════════════════════════════════════════" .. Colors.Reset)
end

local function bot_should_hit(score, d_up)
    return score < 12 or (score >= 12 and score <= 16 and d_up >= 7)
end

local function play_bot_turn(name, hand, d_up, deck)
    print(string.format("\n%s--- %s (Gép) köre ---%s", Colors.Bold, name, Colors.Reset))
    if is_blackjack(hand) then
        print(string.format("%s%s Blackjackkel kezd! (21 pont)%s", Colors.Yellow, name, Colors.Reset))
        return
    end
    while true do
        local sc = calc_score(hand)
        if sc > 21 then
            print(string.format("%s%s besokallt (%d pont)!%s", Colors.Red, name, sc, Colors.Reset))
            break
        elseif bot_should_hit(sc, d_up) then
            local c = deck:draw()
            table.insert(hand, c)
            print(string.format("%s%s lapot húz: %s (Összesen: %d pont)%s", Colors.Cyan, name, format_card(c), calc_score(hand), Colors.Reset))
        else
            print(string.format("%s%s megáll (%d pontnál).%s", Colors.Green, name, sc, Colors.Reset))
            break
        end
    end
end

local function get_bet(chips)
    while true do
        local raw = read_line(string.format("\nEgyenleged: %s$%d%s. Add meg a téted (10 - %d, vagy 'q' kilépéshez) [50]: ",
            Colors.Green, chips, Colors.Reset, chips))
        if not raw then return nil end
        local low = string.lower(raw)
        if low == "q" or low == "quit" then return nil end
        if low == "" then return math.min(50, chips) end
        local val = tonumber(raw)
        if val and math.floor(val) == val and val >= 10 and val <= chips then
            return val
        end
        print(Colors.Red .. "Érvénytelen tét! Add meg a 10 és " .. chips .. " közötti összeget." .. Colors.Reset)
    end
end

local function settle_bot(name, hand, d_score, d_bj)
    local sc = calc_score(hand)
    local bj = is_blackjack(hand)
    if sc > 21 then
        print(string.format("%s%s (Gép): Besokallt (%d pont) - Vesztett%s", Colors.Red, name, sc, Colors.Reset))
    elseif bj and d_bj then
        print(string.format("%s%s (Gép): Döntetlen (Push - mindkettő Blackjack)%s", Colors.Yellow, name, Colors.Reset))
    elseif bj then
        print(string.format("%s%s (Gép): ★ BLACKJACK! ★ Nyert (3:2)%s", Colors.Green, name, Colors.Reset))
    elseif d_bj then
        print(string.format("%s%s (Gép): Vesztett az osztó Blackjackje ellen%s", Colors.Red, name, Colors.Reset))
    elseif d_score > 21 or sc > d_score then
        print(string.format("%s%s (Gép): Nyert (%d vs %d)%s", Colors.Green, name, sc, d_score, Colors.Reset))
    elseif d_score > sc then
        print(string.format("%s%s (Gép): Vesztett (%d vs %d)%s", Colors.Red, name, sc, d_score, Colors.Reset))
    else
        print(string.format("%s%s (Gép): Döntetlen (%d pont)%s", Colors.Yellow, name, sc, Colors.Reset))
    end
end

local function play_round(deck, chips)
    if chips < 10 then
        print("\n" .. Colors.Red .. Colors.Bold .. "Elfogytak a zsetonjaid!" .. Colors.Reset)
        local ans = read_line("Szeretnél újratölteni $1000 zsetont? (i/n): ")
        if ans and (string.lower(ans) == "i" or string.lower(ans) == "y" or string.lower(ans) == "igen") then
            chips = 1000
        else
            return nil
        end
    end

    local bet = get_bet(chips)
    if not bet then return nil end
    chips = chips - bet

    local x_hand = { deck:draw(), deck:draw() }
    local p_hand = { deck:draw(), deck:draw() }
    local z_hand = { deck:draw(), deck:draw() }
    local d_hand = { deck:draw(), deck:draw() }
    local d_up = d_hand[1].value

    play_bot_turn("X", x_hand, d_up, deck)

    if is_blackjack(p_hand) then
        print("\n" .. Colors.Green .. Colors.Bold .. "★ Játékos (Te) Blackjack (21)! ★" .. Colors.Reset)
    else
        while true do
            show_table(x_hand, p_hand, z_hand, d_hand, true, chips, bet, deck.num_decks)
            local can_double = (#p_hand == 2 and chips >= bet)
            local prompt = can_double
                and "Mit lépsz? [(H) Lapkérés / (S) Megállás / (D) Duplázás / (Q) Kilépés]: "
                or  "Mit lépsz? [(H) Lapkérés / (S) Megállás / (Q) Kilépés]: "
            local raw = read_line(prompt)
            if not raw then return nil end
            local act = string.lower(raw)
            if act == "q" or act == "quit" then
                return nil
            elseif act == "h" or act == "hit" or act == "l" then
                local c = deck:draw()
                table.insert(p_hand, c)
                local sc = calc_score(p_hand)
                print(Colors.Green .. "Húztál: " .. format_card(c) .. " (" .. sc .. " pont)" .. Colors.Reset)
                if sc >= 21 then break end
            elseif act == "s" or act == "stand" or act == "m" then
                print(Colors.Cyan .. "Megálltál (" .. calc_score(p_hand) .. " pont)." .. Colors.Reset)
                break
            elseif can_double and (act == "d" or act == "double") then
                chips = chips - bet
                bet = bet * 2
                local c = deck:draw()
                table.insert(p_hand, c)
                print(Colors.Yellow .. "Duplázás! Húzott lap: " .. format_card(c) .. " (" .. calc_score(p_hand) .. " pont)" .. Colors.Reset)
                break
            else
                print(Colors.Red .. "Érvénytelen választás!" .. Colors.Reset)
            end
        end
    end

    play_bot_turn("Z", z_hand, d_up, deck)

    if calc_score(x_hand) <= 21 or calc_score(p_hand) <= 21 or calc_score(z_hand) <= 21 then
        print("\nAz osztó következik...")
        while calc_score(d_hand) < 17 do
            table.insert(d_hand, deck:draw())
        end
    end

    local d_score = calc_score(d_hand)
    local d_bj = is_blackjack(d_hand)
    local p_score = calc_score(p_hand)
    local p_bj = is_blackjack(p_hand)

    show_table(x_hand, p_hand, z_hand, d_hand, false, chips, bet, deck.num_decks)
    print(Colors.Cyan .. Colors.Bold .. "═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════" .. Colors.Reset)
    settle_bot("X", x_hand, d_score, d_bj)

    if p_score > 21 then
        print(string.format("%s%sJátékos (Te): Besokalltál (%d pont)! Elvesztetted a tétet (-$%d).%s", Colors.Bold, Colors.Red, p_score, bet, Colors.Reset))
    elseif p_bj and d_bj then
        print(string.format("%s%sJátékos (Te): Döntetlen (Push)! Mindkét félnek Blackjackje van.%s", Colors.Bold, Colors.Yellow, Colors.Reset))
        chips = chips + bet
    elseif p_bj then
        local profit = math.floor(bet * 1.5)
        print(string.format("%s%sJátékos (Te): ★ BLACKJACK! Nyertél 3:2 arányban! (+$%d)%s", Colors.Bold, Colors.Green, profit, Colors.Reset))
        chips = chips + bet + profit
    elseif d_bj then
        print(string.format("%s%sJátékos (Te): Az osztónak Blackjackje van! Vesztettél (-$%d).%s", Colors.Bold, Colors.Red, bet, Colors.Reset))
    elseif d_score > 21 then
        print(string.format("%s%sJátékos (Te): Az osztó besokallt (%d pont)! Nyertél! (+$%d)%s", Colors.Bold, Colors.Green, d_score, bet, Colors.Reset))
        chips = chips + bet * 2
    elseif p_score > d_score then
        print(string.format("%s%sJátékos (Te): Nyertél! (%d vs %d) (+$%d)%s", Colors.Bold, Colors.Green, p_score, d_score, bet, Colors.Reset))
        chips = chips + bet * 2
    elseif d_score > p_score then
        print(string.format("%s%sJátékos (Te): Az osztó nyert (%d vs %d). (-$%d)%s", Colors.Bold, Colors.Red, d_score, p_score, bet, Colors.Reset))
    else
        print(string.format("%s%sJátékos (Te): Döntetlen (Push, %d pont)! A tét visszajár.%s", Colors.Bold, Colors.Yellow, p_score, Colors.Reset))
        chips = chips + bet
    end

    settle_bot("Z", z_hand, d_score, d_bj)
    return chips
end

local function main()
    print_banner()
    local d_ans = read_line("\nVálassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ")
    local num_decks = (d_ans == "4") and 4 or 1
    print(string.format("%sKiválasztva: %d pakli (%d lap).%s\n", Colors.Green, num_decks, num_decks * 52, Colors.Reset))

    local deck = create_deck(num_decks)
    local chips = 1000

    while true do
        local next_chips = play_round(deck, chips)
        if not next_chips then break end
        chips = next_chips
        print("\n" .. Colors.Bold .. "Jelenlegi egyenleged: " .. Colors.Green .. "$" .. chips .. Colors.Reset)
        local ans = read_line("\nSzeretnél még egy kört játszani? (i/n) [i]: ")
        if not ans then break end
        local low = string.lower(ans)
        if low == "n" or low == "nem" or low == "no" or low == "q" then break end
    end

    print("\n" .. Colors.Cyan .. "Köszönjük a játékot! Végső egyenleged: $" .. chips .. ". Viszlát!\n" .. Colors.Reset)
end

main()
