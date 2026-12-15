#!/usr/bin/env julia
# -*- coding: utf-8 -*-

"""
==============================================================================
Blackjack (21) - Julia Web GUI Implementation
  - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
  - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
  - Blackjack pays 3:2, Dealer stands on 17+
  - In-process HTTP server via stdlib Sockets
==============================================================================
"""

using Sockets
using Random

struct Card
    rank::String
    suit::String
end

function card_value(c::Card)::Int
    c.rank == "A" && return 11
    c.rank in ["J", "Q", "K"] && return 10
    return parse(Int, c.rank)
end

function card_symbol(c::Card)::String
    c.suit == "Hearts" && return "♥"
    c.suit == "Diamonds" && return "♦"
    c.suit == "Clubs" && return "♣"
    return "♠"
end

card_is_red(c::Card) = c.suit in ["Hearts", "Diamonds"]

function card_to_json(c::Card)::String
    return "{\"rank\":\"$(c.rank)\",\"suit\":\"$(c.suit)\",\"symbol\":\"$(card_symbol(c))\",\"isRed\":$(card_is_red(c))}"
end

mutable struct Shoe
    cards::Vector{Card}
    num_decks::Int

    function Shoe(num_decks::Int=1)
        s = new(Card[], num_decks)
        reset!(s)
        return s
    end
end

function reset!(shoe::Shoe)
    empty!(shoe.cards)
    suits = ["Spades", "Hearts", "Diamonds", "Clubs"]
    ranks = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
    for _ in 1:shoe.num_decks
        for s in suits
            for r in ranks
                push!(shoe.cards, Card(r, s))
            end
        end
    end
    shuffle!(shoe.cards)
end

function draw_card!(shoe::Shoe)::Card
    if length(shoe.cards) < 15
        reset!(shoe)
    end
    return pop!(shoe.cards)
end

function calc_score(hand::Vector{Card})::Int
    total = sum(card_value(c) for c in hand; init=0)
    aces = count(c -> c.rank == "A", hand)
    while total > 21 && aces > 0
        total -= 10
        aces -= 1
    end
    return total
end

is_blackjack(hand::Vector{Card}) = length(hand) == 2 && calc_score(hand) == 21

mutable struct GameState
    shoe::Shoe
    x_hand::Vector{Card}
    player_hand::Vector{Card}
    z_hand::Vector{Card}
    dealer_hand::Vector{Card}
    x_status::String
    x_status_type::String
    p_status::String
    p_status_type::String
    z_status::String
    z_status_type::String
    chips::Int
    current_bet::Int
    in_round::Bool
    hide_dealer::Bool
    game_over::Bool
    message::String
    msg_type::String

    function GameState()
        new(
            Shoe(1), Card[], Card[], Card[], Card[],
            "Várakozik...", "info",
            "Várakozik...", "info",
            "Várakozik...", "info",
            1000, 50, false, true, false,
            "Tegyél tétet és kattints az Osztás gombra!", "info"
        )
    end
end

function action_deck!(g::GameState, count::Int)
    g.in_round && return
    g.shoe.num_decks = (count == 4) ? 4 : 1
    reset!(g.shoe)
    g.message = "Pakli beállítva: $(g.shoe.num_decks) pakli ($(g.shoe.num_decks * 52) lap)."
    g.msg_type = "info"
end

bot_should_hit(sc::Int, d_up::Int) = sc < 12 || (sc >= 12 && sc <= 16 && d_up >= 7)

function play_bot!(hand::Vector{Card}, d_up::Int, shoe::Shoe)::Tuple{String, String}
    is_blackjack(hand) && return ("★ Blackjack!", "win")
    while true
        sc = calc_score(hand)
        sc > 21 && return ("Besokallt ($sc)", "lose")
        if bot_should_hit(sc, d_up)
            push!(hand, draw_card!(shoe))
        else
            return ("Megállt ($sc)", "info")
        end
    end
end

function settle_bot(hand::Vector{Card}, d_score::Int, d_bj::Bool)::Tuple{String, String}
    sc = calc_score(hand)
    bj = is_blackjack(hand)
    sc > 21 && return ("Besokallt ($sc) - Vesztett", "lose")
    bj && d_bj && return ("Döntetlen (Push)", "push")
    bj && return ("★ BLACKJACK! Nyert (3:2)", "win")
    d_bj && return ("Vesztett (Osztó BJ)", "lose")
    (d_score > 21 || sc > d_score) && return ("Nyert ($sc vs $d_score)", "win")
    d_score > sc && return ("Vesztett ($sc vs $d_score)", "lose")
    return ("Döntetlen ($sc)", "push")
end

function action_deal!(g::GameState)
    if g.chips < 10
        g.message = "Nincs elég zsetonod! Kattints az Újratöltés gombra."
        g.msg_type = "lose"
        g.game_over = true
        return
    end
    if g.current_bet > g.chips
        g.current_bet = g.chips
    end
    g.chips -= g.current_bet
    g.in_round = true
    g.hide_dealer = true
    g.game_over = false

    empty!(g.x_hand); empty!(g.player_hand); empty!(g.z_hand); empty!(g.dealer_hand)
    push!(g.x_hand, draw_card!(g.shoe), draw_card!(g.shoe))
    push!(g.player_hand, draw_card!(g.shoe), draw_card!(g.shoe))
    push!(g.z_hand, draw_card!(g.shoe), draw_card!(g.shoe))
    push!(g.dealer_hand, draw_card!(g.shoe), draw_card!(g.shoe))

    d_up = card_value(g.dealer_hand[1])
    g.x_status, g.x_status_type = play_bot!(g.x_hand, d_up, g.shoe)
    g.p_status, g.p_status_type = "Te következel!", "active"
    g.z_status, g.z_status_type = "Várakozik...", "info"
    g.message = "X (Gép) lépett. Te következel: Hit, Stand vagy Double!"
    g.msg_type = "info"

    if calc_score(g.player_hand) == 21
        end_round!(g)
    end
end

function action_hit!(g::GameState)
    !g.in_round && return
    push!(g.player_hand, draw_card!(g.shoe))
    calc_score(g.player_hand) >= 21 && end_round!(g)
end

function action_stand!(g::GameState)
    !g.in_round && return
    end_round!(g)
end

function action_double!(g::GameState)
    if g.in_round && length(g.player_hand) == 2 && g.chips >= g.current_bet
        g.chips -= g.current_bet
        g.current_bet *= 2
        push!(g.player_hand, draw_card!(g.shoe))
        end_round!(g)
    end
end

function action_bet!(g::GameState, delta::Int)
    g.in_round && return
    nxt = max(10, g.current_bet + delta)
    g.current_bet = nxt > g.chips ? max(10, g.chips) : nxt
end

function action_refill!(g::GameState)
    g.chips = 1000
    g.game_over = false
    g.message = "Újratöltve: \$1000! Jó játékot!"
    g.msg_type = "info"
end

function end_round!(g::GameState)
    g.in_round = false
    g.hide_dealer = false

    d_up = card_value(g.dealer_hand[1])
    play_bot!(g.z_hand, d_up, g.shoe)

    x_sc = calc_score(g.x_hand)
    p_sc = calc_score(g.player_hand)
    z_sc = calc_score(g.z_hand)

    if x_sc <= 21 || p_sc <= 21 || z_sc <= 21
        while calc_score(g.dealer_hand) < 17
            push!(g.dealer_hand, draw_card!(g.shoe))
        end
    end

    d_sc = calc_score(g.dealer_hand)
    p_bj = is_blackjack(g.player_hand)
    d_bj = is_blackjack(g.dealer_hand)
    bet = g.current_bet

    g.x_status, g.x_status_type = settle_bot(g.x_hand, d_sc, d_bj)
    g.z_status, g.z_status_type = settle_bot(g.z_hand, d_sc, d_bj)

    if p_sc > 21
        g.p_status = "Besokalltál ($p_sc)! -\$$bet"
        g.p_status_type = "lose"
        g.message = "Besokalltál ($p_sc)! Vesztettél: -\$$bet."
        g.msg_type = "lose"
    elseif p_bj && d_bj
        g.p_status = "Döntetlen (Push)"
        g.p_status_type = "push"
        g.message = "Mindkét félnek Blackjackje van! Döntetlen (Push)!"
        g.msg_type = "push"
        g.chips += bet
    elseif p_bj
        profit = floor(Int, bet * 1.5)
        g.p_status = "★ BLACKJACK! +\$$profit"
        g.p_status_type = "win"
        g.message = "★ BLACKJACK! ★ Nyertél: +\$$profit!"
        g.msg_type = "win"
        g.chips += bet + profit
    elseif d_bj
        g.p_status = "Vesztettél (Osztó BJ) -\$$bet"
        g.p_status_type = "lose"
        g.message = "Az osztónak Blackjackje van! Vesztettél: -\$$bet."
        g.msg_type = "lose"
    elseif d_sc > 21
        g.p_status = "Nyertél! +\$$bet"
        g.p_status_type = "win"
        g.message = "Az osztó besokallt ($d_sc)! Nyertél: +\$$bet!"
        g.msg_type = "win"
        g.chips += bet * 2
    elseif p_sc > d_sc
        g.p_status = "Nyertél ($p_sc vs $d_sc) +\$$bet"
        g.p_status_type = "win"
        g.message = "Nyertél ($p_sc vs $d_sc)! Nyeremény: +\$$bet!"
        g.msg_type = "win"
        g.chips += bet * 2
    elseif d_sc > p_sc
        g.p_status = "Vesztettél ($d_sc vs $p_sc)"
        g.p_status_type = "lose"
        g.message = "Az osztó nyert ($d_sc vs $p_sc)! Vesztettél: -\$$bet."
        g.msg_type = "lose"
    else
        g.p_status = "Döntetlen ($p_sc)"
        g.p_status_type = "push"
        g.message = "Döntetlen (Push, $p_sc pont)! Tét visszajár."
        g.msg_type = "push"
        g.chips += bet
    end
end

function seat_to_json(name::String, hand::Vector{Card}, status::String, status_type::String)::String
    cards = join([card_to_json(c) for c in hand], ",")
    return "{\"name\":\"$name\",\"hand\":[$cards],\"score\":$(calc_score(hand)),\"status\":\"$status\",\"statusType\":\"$status_type\"}"
end

function state_to_json(g::GameState)::String
    if g.hide_dealer && length(g.dealer_hand) >= 2
        d_cards = "$(card_to_json(g.dealer_hand[1])),{\"rank\":\"?\",\"suit\":\"hidden\",\"symbol\":\"?\",\"isRed\":false}"
        d_sc = card_value(g.dealer_hand[1])
    else
        d_cards = join([card_to_json(c) for c in g.dealer_hand], ",")
        d_sc = calc_score(g.dealer_hand)
    end

    return "{\"dealerHand\":[$d_cards],\"dealerScore\":$d_sc," *
           "\"xSeat\":$(seat_to_json("X (Gép)", g.x_hand, g.x_status, g.x_status_type))," *
           "\"playerSeat\":$(seat_to_json("Játékos (Te)", g.player_hand, g.p_status, g.p_status_type))," *
           "\"zSeat\":$(seat_to_json("Z (Gép)", g.z_hand, g.z_status, g.z_status_type))," *
           "\"chips\":$(g.chips),\"currentBet\":$(g.current_bet),\"numDecks\":$(g.shoe.num_decks)," *
           "\"inRound\":$(g.in_round),\"hideDealer\":$(g.hide_dealer),\"gameOver\":$(g.game_over)," *
           "\"message\":\"$(g.message)\",\"msgType\":\"$(g.msg_type)\"}"
end

const HTML_PAGE = raw"""<!DOCTYPE html>
<html lang="hu">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>♠ ♥ Blackjack Kaszinó (21) ♦ ♣ - Julia</title>
<meta name="author" content="Mihaly Nyilas, @dabzse, @mny, @mnyilas">
<style>
  * { box-sizing: border-box; margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, sans-serif; }
  body { background: radial-gradient(circle at center, #0d5c35 0%, #062b19 100%); color: #fff; min-height: 100vh; display: flex; flex-direction: column; align-items: center; padding: 18px; }
  .container { width: 100%; max-width: 1020px; display: flex; flex-direction: column; gap: 16px; }
  .header { display: flex; justify-content: space-between; align-items: center; background: rgba(0,0,0,0.35); padding: 12px 22px; border-radius: 12px; border: 1px solid rgba(255,215,0,0.3); }
  .title { font-size: 20px; font-weight: bold; color: #ffd54f; }
  .stats { display: flex; gap: 18px; font-size: 16px; font-weight: bold; }
  .chips { color: #81c784; }
  .bet { color: #f3e5ab; }
  .deck-select { display: flex; gap: 6px; }
  .deck-btn { padding: 6px 12px; font-size: 13px; border-radius: 6px; border: 1px solid #ffd54f; background: rgba(0,0,0,0.4); color: #fff; cursor: pointer; font-weight: bold; }
  .deck-btn.active { background: #d4af37; color: #000; }
  .deck-btn:disabled { opacity: 0.5; cursor: not-allowed; }
  .table-area { background: rgba(7,46,26,0.72); border: 2px solid #2e7d32; border-radius: 18px; padding: 20px; display: flex; flex-direction: column; gap: 18px; box-shadow: 0 10px 30px rgba(0,0,0,0.5); }
  .dealer-zone { display: flex; flex-direction: column; align-items: center; gap: 10px; }
  .seats-row { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; }
  .seat { background: rgba(0,0,0,0.28); border: 1.5px solid #2e7d32; border-radius: 12px; padding: 12px; display: flex; flex-direction: column; gap: 8px; min-height: 175px; }
  .seat.player { border: 2px solid #d4af37; background: rgba(212,175,55,0.08); }
  .hand-title { font-size: 15px; font-weight: bold; color: #e8f5e9; display: flex; justify-content: space-between; }
  .seat.player .hand-title { color: #ffd54f; }
  .score-badge { background: rgba(0,0,0,0.5); padding: 2px 9px; border-radius: 10px; color: #ffd54f; font-size: 13px; }
  .cards { display: flex; gap: 8px; flex-wrap: wrap; min-height: 100px; align-items: center; }
  .card { width: 68px; height: 100px; background: #fff; border-radius: 8px; box-shadow: 2px 4px 10px rgba(0,0,0,0.45); display: flex; flex-direction: column; justify-content: space-between; padding: 6px; font-weight: bold; color: #212121; }
  .card.red { color: #d32f2f; }
  .card.hidden { background: linear-gradient(135deg, #1a253a 0%, #2c3e50 100%); border: 2px solid #fff; color: #546e7a; align-items: center; justify-content: center; font-size: 28px; }
  .card-rank-top { font-size: 13px; }
  .card-sym { font-size: 24px; text-align: center; }
  .card-rank-bot { font-size: 13px; text-align: right; }
  .seat-status { font-size: 13px; font-weight: bold; min-height: 18px; }
  .seat-status.win { color: #66bb6a; }
  .seat-status.lose { color: #ef5350; }
  .seat-status.push { color: #ffca28; }
  .seat-status.active { color: #4fc3f7; }
  .seat-status.info { color: #b9f6ca; }
  .banner { text-align: center; font-size: 17px; font-weight: bold; padding: 12px; border-radius: 10px; background: rgba(0,0,0,0.4); }
  .banner.win { color: #66bb6a; }
  .banner.lose { color: #ef5350; }
  .banner.push { color: #ffca28; }
  .controls { display: flex; justify-content: center; gap: 12px; flex-wrap: wrap; }
  button { padding: 11px 22px; font-size: 14px; font-weight: bold; border: none; border-radius: 8px; cursor: pointer; transition: 0.15s; box-shadow: 0 3px 6px rgba(0,0,0,0.3); }
  button:hover:not(:disabled) { transform: translateY(-2px); filter: brightness(1.1); }
  button:disabled { opacity: 0.4; cursor: not-allowed; }
  .btn-bet { background: #37474f; color: #fff; }
  .btn-deal { background: #d4af37; color: #000; font-size: 15px; padding: 11px 30px; }
  .btn-hit { background: #2e7d32; color: #fff; }
  .btn-stand { background: #c62828; color: #fff; }
  .btn-double { background: #0277bd; color: #fff; }
</style>
</head>
<body>
<div class="container">
  <div class="header">
    <div class="title">♠ ♥ BLACKJACK (21) ♦ ♣</div>
    <div class="deck-select">
      <button id="btn-deck1" class="deck-btn active" onclick="doAction('deck', 'count=1')">1 pakli (52)</button>
      <button id="btn-deck4" class="deck-btn" onclick="doAction('deck', 'count=4')">4 pakli (208)</button>
    </div>
    <div class="stats">
      <div class="chips" id="chipsText">Zseton: $1000</div>
      <div class="bet" id="betText">Tét: $50</div>
    </div>
  </div>

  <div class="table-area">
    <div class="dealer-zone">
      <div class="hand-title"><span>Osztó (Dealer) keze</span><span class="score-badge" id="dealerScore">0</span></div>
      <div class="cards" id="dealerHand"></div>
    </div>
    <div class="seats-row">
      <div class="seat"><div class="hand-title"><span>X (Gép)</span><span class="score-badge" id="xScore">0</span></div><div class="cards" id="xCards"></div><div class="seat-status info" id="xStatus">Várakozik...</div></div>
      <div class="seat player"><div class="hand-title"><span>Játékos (Te)</span><span class="score-badge" id="pScore">0</span></div><div class="cards" id="pCards"></div><div class="seat-status info" id="pStatus">Várakozik...</div></div>
      <div class="seat"><div class="hand-title"><span>Z (Gép)</span><span class="score-badge" id="zScore">0</span></div><div class="cards" id="zCards"></div><div class="seat-status info" id="zStatus">Várakozik...</div></div>
    </div>
  </div>

  <div class="banner" id="banner">Tegyél tétet és kattints az Osztás gombra!</div>

  <div class="controls" id="betControls">
    <button class="btn-bet" onclick="doAction('bet', 'delta=-25')">-25</button>
    <button class="btn-bet" onclick="doAction('bet', 'delta=25')">+25</button>
    <button class="btn-bet" onclick="doAction('bet', 'delta=100')">+100</button>
    <button class="btn-deal" onclick="doAction('deal')">OSZTÁS</button>
    <button class="btn-bet" id="btnRefill" style="display:none; background:#6a1b9a;" onclick="doAction('refill')">ÚJRATÖLTÉS ($1000)</button>
  </div>

  <div class="controls" id="actionControls" style="display:none;">
    <button class="btn-hit" onclick="doAction('hit')">Lapkérés (Hit)</button>
    <button class="btn-stand" onclick="doAction('stand')">Megállás (Stand)</button>
    <button class="btn-double" id="btnDouble" onclick="doAction('double')">Duplázás (Double)</button>
  </div>
</div>

<script>
function renderCard(c) {
  if (c.rank === '?') return '<div class="card hidden">♠</div>';
  const red = c.isRed ? ' red' : '';
  return `<div class="card${red}"><div class="card-rank-top">${c.rank}${c.symbol}</div><div class="card-sym">${c.symbol}</div><div class="card-rank-bot">${c.rank}${c.symbol}</div></div>`;
}
function renderSeat(seat, cardsId, scoreId, statusId) {
  document.getElementById(cardsId).innerHTML = seat.hand.map(renderCard).join('');
  document.getElementById(scoreId).innerText = seat.score;
  const st = document.getElementById(statusId);
  st.innerText = seat.status;
  st.className = 'seat-status ' + seat.statusType;
}
function updateUI(s) {
  document.getElementById('chipsText').textContent = 'Zseton: $' + s.chips;
  document.getElementById('betText').textContent = 'Tét: $' + s.currentBet;
  const d1 = document.getElementById('btn-deck1');
  const d4 = document.getElementById('btn-deck4');
  d1.className = 'deck-btn' + (s.numDecks === 1 ? ' active' : '');
  d4.className = 'deck-btn' + (s.numDecks === 4 ? ' active' : '');
  d1.disabled = s.inRound;
  d4.disabled = s.inRound;
  document.getElementById('dealerScore').textContent = s.hideDealer && s.dealerHand.length ? (s.dealerScore + ' + ?') : s.dealerScore;
  document.getElementById('dealerHand').innerHTML = s.dealerHand.map(renderCard).join('');
  renderSeat(s.xSeat, 'xCards', 'xScore', 'xStatus');
  renderSeat(s.playerSeat, 'pCards', 'pScore', 'pStatus');
  renderSeat(s.zSeat, 'zCards', 'zScore', 'zStatus');
  const b = document.getElementById('banner');
  b.textContent = s.message;
  b.className = 'banner ' + s.msgType;
  document.getElementById('betControls').style.display = s.inRound ? 'none' : 'flex';
  document.getElementById('actionControls').style.display = s.inRound ? 'flex' : 'none';
  document.getElementById('btnRefill').style.display = s.gameOver ? 'inline-block' : 'none';
  document.getElementById('btnDouble').disabled = !(s.inRound && s.playerSeat.hand.length === 2 && s.chips >= s.currentBet);
}
async function doAction(action, extra) {
  const url = '/api/action?action=' + action + (extra ? '&' + extra : '');
  const res = await fetch(url);
  updateUI(await res.json());
}
fetch('/api/state').then(r => r.json()).then(updateUI);
</script>
</body>
</html>"""

function open_browser(url::String)
    try
        if Sys.islinux()
            run(`/usr/bin/xdg-open $url`, wait=false)
        elseif Sys.isapple()
            run(`/usr/bin/open $url`, wait=false)
        elseif Sys.iswindows()
            run(`cmd /c start $url`, wait=false)
        end
    catch
    end
end

function main()
    game = GameState()
    server = listen(IPv4("127.0.0.1"), 0)
    port = getsockname(server)[2]
    url = "http://127.0.0.1:$port"

    println("♠ ♥ Blackjack Casino (21) ♦ ♣")
    println("Julia GUI elérhető: $url")
    println("Nyomj Ctrl+C billentyűt a kilépéshez.")

    @async begin
        sleep(0.3)
        open_browser(url)
    end

    while isopen(server)
        sock = accept(server)
        @async begin
            try
                line = readline(sock)
                parts = split(line)
                if length(parts) >= 2
                    target = parts[2]
                    path_query = split(target, "?", limit=2)
                    path = path_query[1]
                    query = length(path_query) > 1 ? path_query[2] : ""

                    if path == "/"
                        bytes = Vector{UInt8}(HTML_PAGE)
                        write(sock, "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: $(length(bytes))\r\nConnection: close\r\n\r\n")
                        write(sock, bytes)
                    elseif path == "/api/state"
                        bytes = Vector{UInt8}(state_to_json(game))
                        write(sock, "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: $(length(bytes))\r\nConnection: close\r\n\r\n")
                        write(sock, bytes)
                    elseif path == "/api/action"
                        act = ""
                        delta = 0
                        count = 1
                        for param in split(query, "&")
                            kv = split(param, "=", limit=2)
                            if length(kv) == 2
                                if kv[1] == "action"
                                    act = kv[2]
                                elseif kv[1] == "delta"
                                    p = tryparse(Int, kv[2])
                                    delta = p !== nothing ? p : 0
                                elseif kv[1] == "count"
                                    p = tryparse(Int, kv[2])
                                    count = p !== nothing ? p : 1
                                end
                            end
                        end

                        if act == "deck"
                            action_deck!(game, count)
                        elseif act == "deal"
                            action_deal!(game)
                        elseif act == "hit"
                            action_hit!(game)
                        elseif act == "stand"
                            action_stand!(game)
                        elseif act == "double"
                            action_double!(game)
                        elseif act == "bet"
                            action_bet!(game, delta)
                        elseif act == "refill"
                            action_refill!(game)
                        end

                        bytes = Vector{UInt8}(state_to_json(game))
                        write(sock, "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: $(length(bytes))\r\nConnection: close\r\n\r\n")
                        write(sock, bytes)
                    else
                        write(sock, "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
                    end
                end
            catch
            finally
                close(sock)
            end
        end
    end
end

if abspath(PROGRAM_FILE) == @__FILE__
    main()
end
