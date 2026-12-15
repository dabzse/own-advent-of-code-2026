#!/usr/bin/env julia
# -*- coding: utf-8 -*-

"""
Blackjack (21) - Julia CLI Implementation
  - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
  - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
  - Blackjack pays 3:2, Dealer stands on 17+
  - Hit, Stand, Double Down
"""

using Random

const RESET  = "\e[0m"
const BOLD   = "\e[1m"
const RED    = "\e[31m"
const GREEN  = "\e[32m"
const YELLOW = "\e[33m"
const CYAN   = "\e[36m"
const WHITE  = "\e[37m"
const GRAY   = "\e[90m"

struct Card
    rank::String
    suit::String
end

function card_value(c::Card)::Int
    if c.rank == "A"
        return 11
    elseif c.rank in ["J", "Q", "K"]
        return 10
    else
        return parse(Int, c.rank)
    end
end

function suit_symbol(c::Card)::String
    if c.suit == "Spades"; return "♠"
    elseif c.suit == "Hearts"; return "♥"
    elseif c.suit == "Diamonds"; return "♦"
    elseif c.suit == "Clubs"; return "♣"
    else return "?"
    end
end

function card_color(c::Card)::String
    return (c.suit in ["Hearts", "Diamonds"]) ? RED : WHITE
end

card_text(c::Card) = "$(c.rank)$(suit_symbol(c))"

mutable struct Deck
    cards::Vector{Card}
    num_decks::Int
end

function reset_deck!(d::Deck)
    empty!(d.cards)
    ranks = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
    suits = ["Spades", "Hearts", "Diamonds", "Clubs"]
    for _ in 1:d.num_decks
        for s in suits
            for r in ranks
                push!(d.cards, Card(r, s))
            end
        end
    end
    shuffle!(d.cards)
end

function create_deck(num_decks::Int=1)::Deck
    d = Deck(Card[], num_decks)
    reset_deck!(d)
    return d
end

function draw_card!(d::Deck)::Card
    if length(d.cards) < 15
        reset_deck!(d)
    end
    return pop!(d.cards)
end

function calc_score(cards::Vector{Card})::Int
    isempty(cards) && return 0
    total = sum(card_value(c) for c in cards)
    aces = count(c -> c.rank == "A", cards)
    while total > 21 && aces > 0
        total -= 10
        aces -= 1
    end
    return total
end

is_blackjack(cards::Vector{Card}) = length(cards) == 2 && calc_score(cards) == 21
is_busted(cards::Vector{Card}) = calc_score(cards) > 21

function render_cards(cards::Vector{Card}, hide_second::Bool=false)
    isempty(cards) && return
    l0, l1, l2, l3, l4 = String[], String[], String[], String[], String[]
    for (i, c) in enumerate(cards)
        if i == 2 && hide_second
            push!(l0, "$(GRAY)┌─────┐$(RESET)")
            push!(l1, "$(GRAY)│░░░░░│$(RESET)")
            push!(l2, "$(GRAY)│░ ? ░│$(RESET)")
            push!(l3, "$(GRAY)│░░░░░│$(RESET)")
            push!(l4, "$(GRAY)└─────┘$(RESET)")
        else
            rl = length(c.rank) == 2 ? c.rank : "$(c.rank) "
            rr = length(c.rank) == 2 ? c.rank : " $(c.rank)"
            col = card_color(c)
            push!(l0, "$(WHITE)┌─────┐$(RESET)")
            push!(l1, "$(WHITE)│$(col)$(rl)   $(WHITE)│$(RESET)")
            push!(l2, "$(WHITE)│  $(col)$(suit_symbol(c))$(WHITE)  │$(RESET)")
            push!(l3, "$(WHITE)│   $(col)$(rr)$(WHITE)│$(RESET)")
            push!(l4, "$(WHITE)└─────┘$(RESET)")
        end
    end
    println(join(l0, " "))
    println(join(l1, " "))
    println(join(l2, " "))
    println(join(l3, " "))
    println(join(l4, " "))
end

function read_input(prompt::String)::Union{String, Nothing}
    print(prompt)
    flush(stdout)
    eof(stdin) && return nothing
    return strip(readline(stdin))
end

function print_banner()
    println("$(CYAN)$(BOLD)")
    println("╔═════════════════════════════════════════════════════════════╗")
    println("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║")
    println("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║")
    println("║               Blackjack kifizetés aránya: 3:2               ║")
    println("╚═════════════════════════════════════════════════════════════╝$(RESET)\n")
end

function show_table(x_hand::Vector{Card}, p_hand::Vector{Card}, z_hand::Vector{Card}, d_hand::Vector{Card},
                    hide_dealer::Bool, chips::Int, bet::Int, num_decks::Int)
    println("\n$(CYAN)$(BOLD)═════════════════════════════════════════════════════════════════$(RESET)")
    println(" Egyenleg: $(GREEN)\$$chips$(RESET)  |  Tét: $(YELLOW)\$$bet$(RESET)  |  Pakli: $(num_decks) ($(num_decks * 52) lap)")
    println("-----------------------------------------------------------------")
    if hide_dealer
        up = d_hand[1]
        println("$(BOLD)Osztó (Dealer) keze:$(RESET) [1 rejtett lap] (Látható: $(card_text(up)) = $(card_value(up)) pont)")
    else
        println("$(BOLD)Osztó (Dealer) keze:$(RESET) $(YELLOW)$(calc_score(d_hand)) pont$(RESET)")
    end
    render_cards(d_hand, hide_dealer)

    println("-----------------------------------------------------------------")
    println("$(CYAN)X (Gép): $(calc_score(x_hand)) pont$(RESET)")
    render_cards(x_hand, false)

    println("-----------------------------------------------------------------")
    println("$(BOLD)$(YELLOW)Játékos (Te) keze: $(calc_score(p_hand)) pont  |  Tét: \$$bet$(RESET)")
    render_cards(p_hand, false)

    println("-----------------------------------------------------------------")
    println("$(CYAN)Z (Gép): $(calc_score(z_hand)) pont$(RESET)")
    render_cards(z_hand, false)
    println("$(CYAN)$(BOLD)═════════════════════════════════════════════════════════════════$(RESET)\n")
end

bot_should_hit(sc::Int, d_up::Int) = sc < 12 || (sc >= 12 && sc <= 16 && d_up >= 7)

function play_bot_turn!(name::String, hand::Vector{Card}, d_up::Int, deck::Deck)
    println("\n$(BOLD)--- $(name) (Gép) köre ---$(RESET)")
    if is_blackjack(hand)
        println("$(YELLOW)$(name) Blackjackkel kezd! (21 pont)$(RESET)")
        return
    end
    while true
        sc = calc_score(hand)
        if sc > 21
            println("$(RED)$(name) besokallt ($(sc) pont)!$(RESET)")
            break
        elseif bot_should_hit(sc, d_up)
            c = draw_card!(deck)
            push!(hand, c)
            println("$(CYAN)$(name) lapot húz: $(card_text(c)) (Összesen: $(calc_score(hand)) pont)$(RESET)")
        else
            println("$(GREEN)$(name) megáll ($(sc) pontnál).$(RESET)")
            break
        end
    end
end

function settle_bot(name::String, hand::Vector{Card}, d_score::Int, d_bj::Bool)
    sc = calc_score(hand)
    bj = is_blackjack(hand)
    if sc > 21
        println("$(RED)$(name) (Gép): Besokallt ($(sc) pont) - Vesztett$(RESET)")
    elseif bj && d_bj
        println("$(YELLOW)$(name) (Gép): Döntetlen (Push - mindkettő Blackjack)$(RESET)")
    elseif bj
        println("$(GREEN)$(name) (Gép): ★ BLACKJACK! ★ Nyert (3:2)$(RESET)")
    elseif d_bj
        println("$(RED)$(name) (Gép): Vesztett az osztó Blackjackje ellen$(RESET)")
    elseif d_score > 21 || sc > d_score
        println("$(GREEN)$(name) (Gép): Nyert ($(sc) vs $(d_score))$(RESET)")
    elseif d_score > sc
        println("$(RED)$(name) (Gép): Vesztett ($(sc) vs $(d_score))$(RESET)")
    else
        println("$(YELLOW)$(name) (Gép): Döntetlen ($(sc) pont)$(RESET)")
    end
end

function get_bet(chips::Int)::Union{Int, Nothing}
    while true
        raw = read_input("Egyenleged: $(GREEN)\$$chips$(RESET). Add meg a téted (10 - $chips, vagy 'q' kilépéshez) [50]: ")
        raw === nothing && return nothing
        low = lowercase(raw)
        (low == "q" || low == "quit") && return nothing
        isempty(low) && return min(50, chips)
        val = tryparse(Int, raw)
        if val !== nothing && val >= 10 && val <= chips
            return val
        end
        println("$(RED)Érvénytelen tét! Add meg a 10 és $chips közötti összeget.$(RESET)")
    end
end

function main()
    print_banner()
    d_ans = read_input("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ")
    num_decks = (d_ans == "4") ? 4 : 1
    println("$(GREEN)Kiválasztva: $(num_decks) pakli ($(num_decks * 52) lap).$(RESET)\n")

    deck = create_deck(num_decks)
    chips = 1000

    while true
        if chips < 10
            println("$(RED)$(BOLD)Elfogytak a zsetonjaid!$(RESET)")
            ans = read_input("Szeretnél újratölteni \$1000 zsetont? (i/n): ")
            if ans !== nothing && lowercase(ans) in ["i", "y", "igen", "yes"]
                chips = 1000
            else
                break
            end
        end

        bet_opt = get_bet(chips)
        bet_opt === nothing && break
        bet = bet_opt
        chips -= bet

        x_hand = [draw_card!(deck), draw_card!(deck)]
        p_hand = [draw_card!(deck), draw_card!(deck)]
        z_hand = [draw_card!(deck), draw_card!(deck)]
        d_hand = [draw_card!(deck), draw_card!(deck)]
        d_up = card_value(d_hand[1])

        play_bot_turn!("X", x_hand, d_up, deck)

        quit_mid = false
        if is_blackjack(p_hand)
            println("\n$(GREEN)$(BOLD)★ Játékos (Te) Blackjack (21)! ★$(RESET)")
        else
            while true
                show_table(x_hand, p_hand, z_hand, d_hand, true, chips, bet, num_decks)
                can_double = length(p_hand) == 2 && chips >= bet
                prompt = can_double ?
                    "Mit lépsz? [(H) Lapkérés / (S) Megállás / (D) Duplázás / (Q) Kilépés]: " :
                    "Mit lépsz? [(H) Lapkérés / (S) Megállás / (Q) Kilépés]: "
                raw = read_input(prompt)
                if raw === nothing
                    quit_mid = true
                    break
                end
                act = lowercase(raw)
                if act in ["q", "quit"]
                    quit_mid = true
                    break
                elseif act in ["h", "hit", "l"]
                    c = draw_card!(deck)
                    push!(p_hand, c)
                    println("$(GREEN)Húztál: $(card_text(c)) ($(calc_score(p_hand)) pont)$(RESET)")
                    calc_score(p_hand) >= 21 && break
                elseif act in ["s", "stand", "m"]
                    println("$(CYAN)Megálltál ($(calc_score(p_hand)) pont).$(RESET)")
                    break
                elseif can_double && act in ["d", "double"]
                    chips -= bet
                    bet *= 2
                    c = draw_card!(deck)
                    push!(p_hand, c)
                    println("$(YELLOW)Duplázás! Húzott lap: $(card_text(c)) ($(calc_score(p_hand)) pont)$(RESET)")
                    break
                else
                    println("$(RED)Érvénytelen választás!$(RESET)")
                end
            end
        end

        quit_mid && break

        play_bot_turn!("Z", z_hand, d_up, deck)

        if !is_busted(x_hand) || !is_busted(p_hand) || !is_busted(z_hand)
            println("\nAz osztó következik...")
            while calc_score(d_hand) < 17
                push!(d_hand, draw_card!(deck))
            end
        end

        d_score = calc_score(d_hand)
        d_bj = is_blackjack(d_hand)
        p_score = calc_score(p_hand)
        p_bj = is_blackjack(p_hand)

        show_table(x_hand, p_hand, z_hand, d_hand, false, chips, bet, num_decks)
        println("$(CYAN)$(BOLD)═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════$(RESET)")
        settle_bot("X", x_hand, d_score, d_bj)

        if is_busted(p_hand)
            println("$(BOLD)$(RED)Játékos (Te): Besokalltál ($p_score pont)! Elvesztetted a tétet (-\$$bet).$(RESET)")
        elseif p_bj && d_bj
            println("$(BOLD)$(YELLOW)Játékos (Te): Döntetlen (Push)! Mindkét félnek Blackjackje van.$(RESET)")
            chips += bet
        elseif p_bj
            profit = floor(Int, bet * 1.5)
            println("$(BOLD)$(GREEN)Játékos (Te): ★ BLACKJACK! Nyertél 3:2 arányban! (+\$$profit)$(RESET)")
            chips += bet + profit
        elseif d_bj
            println("$(BOLD)$(RED)Játékos (Te): Az osztónak Blackjackje van! Vesztettél (-\$$bet).$(RESET)")
        elseif is_busted(d_hand)
            println("$(BOLD)$(GREEN)Játékos (Te): Az osztó besokallt ($d_score pont)! Nyertél! (+\$$bet)$(RESET)")
            chips += bet * 2
        elseif p_score > d_score
            println("$(BOLD)$(GREEN)Játékos (Te): Nyertél! ($p_score vs $d_score) (+\$$bet)$(RESET)")
            chips += bet * 2
        elseif d_score > p_score
            println("$(BOLD)$(RED)Játékos (Te): Az osztó nyert ($d_score vs $p_score). (-\$$bet)$(RESET)")
        else
            println("$(BOLD)$(YELLOW)Játékos (Te): Döntetlen (Push, $p_score pont)! A tét visszajár.$(RESET)")
            chips += bet
        end

        settle_bot("Z", z_hand, d_score, d_bj)
        println("\nJelenlegi egyenleged: $(GREEN)\$$chips$(RESET)")

        cont = read_input("\nSzeretnél még egy kört játszani? (i/n) [i]: ")
        (cont === nothing || lowercase(cont) in ["n", "nem", "no", "q", "quit"]) && break
    end

    println("\n$(CYAN)Köszönjük a játékot! Végső egyenleged: \$$chips. Viszlát!\n$(RESET)")
end

if abspath(PROGRAM_FILE) == @__FILE__
    main()
end
