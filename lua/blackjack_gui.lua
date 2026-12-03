#!/usr/bin/env lua

--[[
==============================================================================
Blackjack (21) - Lua Zenity GUI Implementation
  - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
  - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
  - Blackjack pays 3:2, Dealer stands on 17+
  - Hit, Stand, Double Down
  - Native GTK dialogs via Zenity (/usr/bin/zenity)
==============================================================================
]]

local ZENITY_BIN = "/usr/bin/zenity"

local function get_zenity()
    local f = io.open(ZENITY_BIN, "r")
    if f then
        f:close()
        return ZENITY_BIN
    end
    return "zenity"
end

local zenity = get_zenity()

local function run_zenity(args)
    local cmd = zenity .. " " .. args .. " 2>/dev/null"
    local handle = io.popen(cmd)
    if not handle then return "", 1 end
    local output = handle:read("*a") or ""
    local success, _, code = handle:close()
    output = output:gsub("^%s+", ""):gsub("%s+$", "")
    return output, (success and 0 or (code or 1))
end

local function shell_escape(s)
    return "'" .. tostring(s):gsub("'", "'\\''") .. "'"
end

math.randomseed(os.time())
for _ = 1, 5 do math.random() end

local SUITS = {"♠", "♥", "♦", "♣"}
local RANKS = {"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"}

local function card_value(rank)
    if rank == "J" or rank == "Q" or rank == "K" then return 10 end
    if rank == "A" then return 11 end
    return tonumber(rank) or 0
end

local function format_hand(hand)
    local parts = {}
    for _, c in ipairs(hand) do
        table.insert(parts, string.format("[ %s%s ]", c.rank, c.suit))
    end
    return table.concat(parts, " ")
end

local function calc_score(hand)
    local total = 0
    local aces = 0
    for _, c in ipairs(hand) do
        total = total + card_value(c.rank)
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

local Shoe = {}
Shoe.__index = Shoe

function Shoe.new(num_decks)
    local self = setmetatable({}, Shoe)
    self.num_decks = num_decks or 1
    self.cards = {}
    self:reset()
    return self
end

function Shoe:reset()
    self.cards = {}
    for _ = 1, self.num_decks do
        for _, s in ipairs(SUITS) do
            for _, r in ipairs(RANKS) do
                table.insert(self.cards, {rank = r, suit = s})
            end
        end
    end
    for i = #self.cards, 2, -1 do
        local j = math.random(i)
        self.cards[i], self.cards[j] = self.cards[j], self.cards[i]
    end
end

function Shoe:draw()
    if #self.cards < 15 then self:reset() end
    return table.remove(self.cards)
end

local function bot_should_hit(score, d_up)
    return score < 12 or (score >= 12 and score <= 16 and d_up >= 7)
end

local function play_bot(hand, d_up, shoe)
    if is_blackjack(hand) then return "★ Blackjack!" end
    while true do
        local sc = calc_score(hand)
        if sc > 21 then return string.format("Besokallt (%d)", sc) end
        if bot_should_hit(sc, d_up) then
            table.insert(hand, shoe:draw())
        else
            return string.format("Megállt (%d)", sc)
        end
    end
end

local function settle_bot_text(hand, d_score, d_bj)
    local sc = calc_score(hand)
    local bj = is_blackjack(hand)
    if sc > 21 then return string.format("Besokallt (%d) - Vesztett", sc) end
    if bj and d_bj then return "Döntetlen (Push)" end
    if bj then return "★ BLACKJACK! Nyert (3:2)" end
    if d_bj then return "Vesztett (Osztó BJ)" end
    if d_score > 21 or sc > d_score then return string.format("Nyert (%d vs %d)", sc, d_score) end
    if d_score > sc then return string.format("Vesztett (%d vs %d)", sc, d_score) end
    return string.format("Döntetlen (%d)", sc)
end

local function select_deck_count()
    local args = string.format(
        "--list --radiolist --title=%s --text=%s --column=%s --column=%s --column=%s --width=400 --height=220 TRUE '1' %s FALSE '4' %s",
        shell_escape("Pakliméret"),
        shell_escape("Válassz pakliméretet:"),
        shell_escape("Kijelölve"),
        shell_escape("Pakli"),
        shell_escape("Leírás"),
        shell_escape("1 pakli (52 lap - alapértelmezett)"),
        shell_escape("4 pakli (208 lap - kaszinó cipő)")
    )
    local out, code = run_zenity(args)
    if code == 0 and out == "4" then return 4 end
    return 1
end

local num_decks = select_deck_count()
local shoe = Shoe.new(num_decks)
local chips = 1000
local current_bet = 50

local function play_round()
    if chips < 10 then
        local args = string.format(
            "--question --title=%s --text=%s --ok-label=%s --cancel-label=%s",
            shell_escape("Zseton elfogyott"),
            shell_escape("Elfogytak a zsetonjaid!\nSzeretnél újratölteni $1000-t?"),
            shell_escape("Újratöltés ($1000)"),
            shell_escape("Kilépés")
        )
        local _, code = run_zenity(args)
        if code == 0 then chips = 1000 else return false end
    end

    local default_bet = math.min(current_bet, chips)
    local bet_args = string.format(
        "--entry --title=%s --text=%s --entry-text=%s",
        shell_escape("♠ ♥ Blackjack Kaszinó ♦ ♣"),
        shell_escape(string.format("Egyenleged: $%d  |  Pakli: %d (%d lap)\nAdd meg a tétedet (min. $10):", chips, num_decks, num_decks * 52)),
        shell_escape(tostring(default_bet))
    )
    local bet_str, code = run_zenity(bet_args)
    if code ~= 0 then return false end

    local bet_val = tonumber(bet_str)
    if not bet_val then bet_val = default_bet end
    bet_val = math.floor(bet_val)
    if bet_val < 10 then bet_val = 10 end
    if bet_val > chips then bet_val = chips end

    current_bet = bet_val
    chips = chips - current_bet

    local x_hand = { shoe:draw(), shoe:draw() }
    local p_hand = { shoe:draw(), shoe:draw() }
    local z_hand = { shoe:draw(), shoe:draw() }
    local d_hand = { shoe:draw(), shoe:draw() }
    local d_up = card_value(d_hand[1].rank)

    local x_state = play_bot(x_hand, d_up, shoe)
    local can_double = (chips >= current_bet)

    if not is_blackjack(p_hand) then
        while true do
            local p_score = calc_score(p_hand)
            if p_score >= 21 then break end

            local d_up_str = string.format("[ %s%s ] [ ░░ ]", d_hand[1].rank, d_hand[1].suit)
            local text = string.format(
                "<b>Egyenleg:</b> $%d   |   <b>Tét:</b> $%d   |   <b>Pakli:</b> %d\n\n" ..
                "<b>Osztó (Dealer):</b> %s  (Látható: %d)\n" ..
                "<b>X (Gép) (%d pont):</b> %s — %s\n" ..
                "<b>Játékos (Te) (%d pont):</b> %s\n" ..
                "<b>Z (Gép) (%d pont):</b> %s",
                chips, current_bet, num_decks,
                d_up_str, d_up,
                calc_score(x_hand), format_hand(x_hand), x_state,
                p_score, format_hand(p_hand),
                calc_score(z_hand), format_hand(z_hand)
            )

            local options = {
                string.format("TRUE 'Hit' %s", shell_escape("Lapkérés (Hit)")),
                string.format("FALSE 'Stand' %s", shell_escape("Megállás (Stand)"))
            }
            if can_double and #p_hand == 2 then
                table.insert(options, string.format("FALSE 'Double' %s", shell_escape("Duplázás (Double Down)")))
            end

            local action_args = string.format(
                "--list --radiolist --title=%s --text=%s --column=%s --column=%s --column=%s --width=560 --height=360 %s",
                shell_escape("Blackjack - Te következel"),
                shell_escape(text),
                shell_escape("Kijelölve"),
                shell_escape("Kód"),
                shell_escape("Művelet"),
                table.concat(options, " ")
            )

            local action, acode = run_zenity(action_args)
            can_double = false

            if acode ~= 0 or action == "Stand" or action == "" then
                break
            elseif action == "Hit" then
                table.insert(p_hand, shoe:draw())
            elseif action == "Double" then
                chips = chips - current_bet
                current_bet = current_bet * 2
                table.insert(p_hand, shoe:draw())
                break
            end
        end
    end

    play_bot(z_hand, d_up, shoe)

    local x_score = calc_score(x_hand)
    local p_score = calc_score(p_hand)
    local z_score = calc_score(z_hand)

    if x_score <= 21 or p_score <= 21 or z_score <= 21 then
        while calc_score(d_hand) < 17 do
            table.insert(d_hand, shoe:draw())
        end
    end

    local d_score = calc_score(d_hand)
    local p_bj = is_blackjack(p_hand)
    local d_bj = is_blackjack(d_hand)

    local p_res = ""
    if p_score > 21 then
        p_res = string.format("BESOKALLTÁL (%d pont)! Vesztettél: -$%d.", p_score, current_bet)
    elseif p_bj and d_bj then
        p_res = "Döntetlen (Push - mindkettő Blackjack)! Tét visszajár."
        chips = chips + current_bet
    elseif p_bj then
        local profit = math.floor(current_bet * 1.5)
        p_res = string.format("★ BLACKJACK! ★ Nyertél: +$%d!", profit)
        chips = chips + current_bet + profit
    elseif d_bj then
        p_res = string.format("Az osztónak Blackjackje van! Vesztettél: -$%d.", current_bet)
    elseif d_score > 21 then
        p_res = string.format("Az osztó besokallt (%d pont)! Nyertél: +$%d!", d_score, current_bet)
        chips = chips + current_bet * 2
    elseif p_score > d_score then
        p_res = string.format("NYERTÉL (%d vs %d pont)! +$%d!", p_score, d_score, current_bet)
        chips = chips + current_bet * 2
    elseif d_score > p_score then
        p_res = string.format("Az osztó nyert (%d vs %d pont)! Vesztettél: -$%d.", d_score, p_score, current_bet)
    else
        p_res = string.format("Döntetlen (Push, %d egyenlő)! Tét visszajár.", p_score)
        chips = chips + current_bet
    end

    local summary = string.format(
        "<b>Játékos (Te): %s</b>\n\n" ..
        "<b>Osztó (Dealer) (%d pont):</b> %s\n" ..
        "<b>X (Gép) (%d pont):</b> %s — %s\n" ..
        "<b>Játékos (Te) (%d pont):</b> %s\n" ..
        "<b>Z (Gép) (%d pont):</b> %s — %s\n\n" ..
        "<b>Új egyenleged:</b> $%d",
        p_res,
        d_score, format_hand(d_hand),
        x_score, format_hand(x_hand), settle_bot_text(x_hand, d_score, d_bj),
        p_score, format_hand(p_hand),
        z_score, format_hand(z_hand), settle_bot_text(z_hand, d_score, d_bj),
        chips
    )

    run_zenity(string.format("--info --title=%s --text=%s --width=540",
        shell_escape("♠ Kör vége ♦"), shell_escape(summary)))

    local _, qcode = run_zenity(string.format(
        "--question --title=%s --text=%s --ok-label=%s --cancel-label=%s",
        shell_escape("Új kör?"),
        shell_escape(string.format("Szeretnél játszani még egy kört?\nJelenlegi egyenleg: $%d", chips)),
        shell_escape("Új kör"),
        shell_escape("Kilépés")
    ))
    return (qcode == 0)
end

local function main()
    while true do
        if not play_round() then break end
    end
    run_zenity(string.format("--info --title=%s --text=%s",
        shell_escape("Köszönjük a játékot!"),
        shell_escape(string.format("Köszönjük a játékot!\nVégleges egyenleg: $%d", chips))))
end

main()
