#!/usr/bin/env elixir
# -*- coding: utf-8 -*-

defmodule BlackjackGui do
  @moduledoc """
  Blackjack (21) - Elixir Web GUI Implementation
  - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
  - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
  - Blackjack pays 3:2, Dealer stands on 17+
  - In-process HTTP server served via :gen_tcp
  """

  defmodule Card do
    defstruct [:rank, :suit]

    def value(%Card{rank: "A"}), do: 11
    def value(%Card{rank: r}) when r in ["J", "Q", "K"], do: 10
    def value(%Card{rank: r}), do: String.to_integer(r)

    def symbol(%Card{suit: "Hearts"}), do: "♥"
    def symbol(%Card{suit: "Diamonds"}), do: "♦"
    def symbol(%Card{suit: "Clubs"}), do: "♣"
    def symbol(_), do: "♠"

    def is_red(%Card{suit: s}), do: s in ["Hearts", "Diamonds"]

    def to_json(%Card{} = c) do
      "{\"rank\":\"#{c.rank}\",\"suit\":\"#{c.suit}\",\"symbol\":\"#{symbol(c)}\",\"isRed\":#{is_red(c)}}"
    end
  end

  defmodule Shoe do
    def new(num_decks \\ 1), do: reset(num_decks)

    def reset(num_decks \\ 1) do
      suits = ["Spades", "Hearts", "Diamonds", "Clubs"]
      ranks = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]

      for _d <- 1..num_decks, s <- suits, r <- ranks do
        %Card{rank: r, suit: s}
      end
      |> Enum.shuffle()
    end

    def draw(cards, num_decks) when length(cards) < 15 do
      [c | rest] = reset(num_decks)
      {c, rest}
    end

    def draw([c | rest], _num_decks), do: {c, rest}
    def draw([], num_decks), do: draw(reset(num_decks), num_decks)
  end

  defmodule Game do
    defstruct [
      num_decks: 1,
      shoe: [],
      x_hand: [],
      player_hand: [],
      z_hand: [],
      dealer_hand: [],
      x_status: "Várakozik...",
      x_status_type: "info",
      p_status: "Várakozik...",
      p_status_type: "info",
      z_status: "Várakozik...",
      z_status_type: "info",
      chips: 1000,
      current_bet: 50,
      in_round: false,
      hide_dealer: true,
      game_over: false,
      message: "Tegyél tétet és kattints az Osztás gombra!",
      msg_type: "info"
    ]

    def new do
      %Game{num_decks: 1, shoe: Shoe.new(1)}
    end

    def calc_score(hand) do
      total = Enum.reduce(hand, 0, fn c, acc -> acc + Card.value(c) end)
      aces = Enum.count(hand, fn c -> c.rank == "A" end)
      adjust_score(total, aces)
    end

    defp adjust_score(total, aces) when total > 21 and aces > 0, do: adjust_score(total - 10, aces - 1)
    defp adjust_score(total, _), do: total

    def is_bj(hand), do: length(hand) == 2 and calc_score(hand) == 21

    def set_decks(%Game{in_round: true} = g, _), do: g
    def set_decks(%Game{} = g, count) do
      n = if count == 4, do: 4, else: 1
      %{g |
        num_decks: n,
        shoe: Shoe.new(n),
        message: "Pakli beállítva: #{n} pakli (#{n * 52} lap).",
        msg_type: "info"
      }
    end

    defp bot_should_hit?(sc, d_up), do: sc < 12 or (sc >= 12 and sc <= 16 and d_up >= 7)

    defp play_bot(hand, d_up, shoe, num_decks) do
      if is_bj(hand) do
        {hand, shoe, "★ Blackjack!", "win"}
      else
        bot_loop(hand, d_up, shoe, num_decks)
      end
    end

    defp bot_loop(hand, d_up, shoe, num_decks) do
      sc = calc_score(hand)
      cond do
        sc > 21 -> {hand, shoe, "Besokallt (#{sc})", "lose"}
        bot_should_hit?(sc, d_up) ->
          {c, s_next} = Shoe.draw(shoe, num_decks)
          bot_loop(hand ++ [c], d_up, s_next, num_decks)
        true -> {hand, shoe, "Megállt (#{sc})", "info"}
      end
    end

    def deal(%Game{chips: chips} = g) when chips < 10 do
      %{g | message: "Nincs elég zsetonod! Kattints az Újratöltés gombra.", msg_type: "lose", game_over: true}
    end

    def deal(%Game{} = g) do
      bet = min(g.current_bet, g.chips)
      chips = g.chips - bet
      n = g.num_decks

      {x1, s1} = Shoe.draw(g.shoe, n)
      {x2, s2} = Shoe.draw(s1, n)
      {p1, s3} = Shoe.draw(s2, n)
      {p2, s4} = Shoe.draw(s3, n)
      {z1, s5} = Shoe.draw(s4, n)
      {z2, s6} = Shoe.draw(s5, n)
      {d1, s7} = Shoe.draw(s6, n)
      {d2, s8} = Shoe.draw(s7, n)

      x_h0 = [x1, x2]
      p_h = [p1, p2]
      z_h = [z1, z2]
      d_h = [d1, d2]
      d_up = Card.value(d1)

      {x_h, s9, x_msg, x_st} = play_bot(x_h0, d_up, s8, n)

      g_new = %{g |
        shoe: s9,
        x_hand: x_h,
        player_hand: p_h,
        z_hand: z_h,
        dealer_hand: d_h,
        x_status: x_msg,
        x_status_type: x_st,
        p_status: "Te következel!",
        p_status_type: "active",
        z_status: "Várakozik...",
        z_status_type: "info",
        chips: chips,
        current_bet: bet,
        in_round: true,
        hide_dealer: true,
        game_over: false,
        message: "X (Gép) lépett. Te következel: Hit, Stand vagy Double!",
        msg_type: "info"
      }

      if calc_score(p_h) == 21 do
        end_round(g_new)
      else
        g_new
      end
    end

    def hit(%Game{in_round: false} = g), do: g
    def hit(%Game{} = g) do
      {c, s_next} = Shoe.draw(g.shoe, g.num_decks)
      p_h = g.player_hand ++ [c]
      g_new = %{g | player_hand: p_h, shoe: s_next}
      if calc_score(p_h) >= 21, do: end_round(g_new), else: g_new
    end

    def stand(%Game{in_round: false} = g), do: g
    def stand(%Game{} = g), do: end_round(g)

    def double(%Game{in_round: true, chips: chips, current_bet: bet, player_hand: p_h} = g)
        when length(p_h) == 2 and chips >= bet do
      {c, s_next} = Shoe.draw(g.shoe, g.num_decks)
      g_new = %{g | chips: chips - bet, current_bet: bet * 2, player_hand: p_h ++ [c], shoe: s_next}
      end_round(g_new)
    end
    def double(g), do: g

    def set_bet(%Game{in_round: true} = g, _), do: g
    def set_bet(%Game{} = g, delta) do
      next = max(10, g.current_bet + delta)
      bet = if next > g.chips, do: max(10, g.chips), else: next
      %{g | current_bet: bet}
    end

    def refill(%Game{} = g) do
      %{g | chips: 1000, game_over: false, message: "Újratöltve: $1000! Jó játékot!", msg_type: "info"}
    end

    defp settle_bot(hand, d_score, d_bj) do
      sc = calc_score(hand)
      bj = is_bj(hand)
      cond do
        sc > 21 -> {"Besokallt (#{sc}) - Vesztett", "lose"}
        bj and d_bj -> {"Döntetlen (Push)", "push"}
        bj -> {"★ BLACKJACK! Nyert (3:2)", "win"}
        d_bj -> {"Vesztett (Osztó BJ)", "lose"}
        d_score > 21 -> {"Nyert (#{sc} vs #{d_score})", "win"}
        sc > d_score -> {"Nyert (#{sc} vs #{d_score})", "win"}
        d_score > sc -> {"Vesztett (#{sc} vs #{d_score})", "lose"}
        true -> {"Döntetlen (#{sc})", "push"}
      end
    end

    def end_round(%Game{} = g) do
      d_up = Card.value(hd(g.dealer_hand))
      {z_final, s1, _, _} = play_bot(g.z_hand, d_up, g.shoe, g.num_decks)

      x_score = calc_score(g.x_hand)
      p_score = calc_score(g.player_hand)
      z_score = calc_score(z_final)

      {d_final, s2} =
        if x_score <= 21 or p_score <= 21 or z_score <= 21 do
          dealer_loop(g.dealer_hand, s1, g.num_decks)
        else
          {g.dealer_hand, s1}
        end

      d_score = calc_score(d_final)
      p_bj = is_bj(g.player_hand)
      d_bj = is_bj(d_final)
      bet = g.current_bet

      {x_msg, x_st} = settle_bot(g.x_hand, d_score, d_bj)
      {z_msg, z_st} = settle_bot(z_final, d_score, d_bj)

      {p_msg, p_st, banner, msg_t, chips_new} =
        cond do
          p_score > 21 ->
            {"Besokalltál (#{p_score})! -$#{bet}", "lose", "Besokalltál (#{p_score})! Vesztettél: -$#{bet}.", "lose", g.chips}
          p_bj and d_bj ->
            {"Döntetlen (Push)", "push", "Mindkét félnek Blackjackje van! Döntetlen (Push)!", "push", g.chips + bet}
          p_bj ->
            profit = floor(bet * 1.5)
            {"★ BLACKJACK! +$#{profit}", "win", "★ BLACKJACK! ★ Nyertél: +$#{profit}!", "win", g.chips + bet + profit}
          d_bj ->
            {"Vesztettél (Osztó BJ) -$#{bet}", "lose", "Az osztónak Blackjackje van! Vesztettél: -$#{bet}.", "lose", g.chips}
          d_score > 21 ->
            {"Nyertél! +$#{bet}", "win", "Az osztó besokallt (#{d_score})! Nyertél: +$#{bet}!", "win", g.chips + bet * 2}
          p_score > d_score ->
            {"Nyertél (#{p_score} vs #{d_score}) +$#{bet}", "win", "Nyertél (#{p_score} vs #{d_score})! Nyeremény: +$#{bet}!", "win", g.chips + bet * 2}
          d_score > p_score ->
            {"Vesztettél (#{d_score} vs #{p_score})", "lose", "Az osztó nyert (#{d_score} vs #{p_score})! Vesztettél: -$#{bet}.", "lose", g.chips}
          true ->
            {"Döntetlen (#{p_score})", "push", "Döntetlen (Push, #{p_score} pont)! Tét visszajár.", "push", g.chips + bet}
        end

      %{g |
        shoe: s2,
        z_hand: z_final,
        dealer_hand: d_final,
        x_status: x_msg,
        x_status_type: x_st,
        p_status: p_msg,
        p_status_type: p_st,
        z_status: z_msg,
        z_status_type: z_st,
        in_round: false,
        hide_dealer: false,
        chips: chips_new,
        message: banner,
        msg_type: msg_t
      }
    end

    defp dealer_loop(dH, shoe, num_decks) do
      if calc_score(dH) < 17 do
        {c, s_next} = Shoe.draw(shoe, num_decks)
        dealer_loop(dH ++ [c], s_next, num_decks)
      else
        {dH, shoe}
      end
    end

    defp seat_json(name, hand, status, status_type) do
      cards = Enum.map_join(hand, ",", &Card.to_json/1)
      sc = calc_score(hand)
      "{\"name\":\"#{name}\",\"hand\":[#{cards}],\"score\":#{sc},\"status\":\"#{status}\",\"statusType\":\"#{status_type}\"}"
    end

    def to_json(%Game{} = g) do
      {d_cards, d_score} =
        if g.hide_dealer and length(g.dealer_hand) >= 2 do
          [first | _] = g.dealer_hand
          hidden = "{\"rank\":\"?\",\"suit\":\"hidden\",\"symbol\":\"?\",\"isRed\":false}"
          {"#{Card.to_json(first)},#{hidden}", Card.value(first)}
        else
          {Enum.map_join(g.dealer_hand, ",", &Card.to_json/1), calc_score(g.dealer_hand)}
        end

      "{\"dealerHand\":[#{d_cards}],\"dealerScore\":#{d_score}," <>
      "\"xSeat\":#{seat_json("X (Gép)", g.x_hand, g.x_status, g.x_status_type)}," <>
      "\"playerSeat\":#{seat_json("Játékos (Te)", g.player_hand, g.p_status, g.p_status_type)}," <>
      "\"zSeat\":#{seat_json("Z (Gép)", g.z_hand, g.z_status, g.z_status_type)}," <>
      "\"chips\":#{g.chips},\"currentBet\":#{g.current_bet},\"numDecks\":#{g.num_decks}," <>
      "\"inRound\":#{g.in_round},\"hideDealer\":#{g.hide_dealer},\"gameOver\":#{g.game_over}," <>
      "\"message\":\"#{g.message}\",\"msgType\":\"#{g.msg_type}\"}"
    end
  end

  @html_page """
  <!DOCTYPE html>
  <html lang="hu">
  <head>
  <meta charset="UTF-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>♠ ♥ Blackjack Casino (21) ♦ ♣ - Elixir</title>
  <meta name="author" content="Mihaly Nyilas, @dabzse, @mny, @mnyilas">
  <style>
    * { box-sizing: border-box; margin: 0; padding: 0; font-family: 'Segoe UI', Tahoma, Geneva, Verdana, sans-serif; }
    body { background: radial-gradient(circle at center, #0d5c35 0%, #062b19 100%); color: #fff; min-height: 100vh; display: flex; flex-direction: column; align-items: center; padding: 18px; }
    .container { width: 100%; max-width: 1020px; display: flex; flex-direction: column; gap: 16px; }
    .header { display: flex; justify-content: space-between; align-items: center; background: rgba(0, 0, 0, 0.35); padding: 12px 22px; border-radius: 12px; border: 1px solid rgba(255, 215, 0, 0.3); }
    .title { font-size: 20px; font-weight: bold; color: #ffd54f; }
    .stats { display: flex; gap: 18px; font-size: 16px; font-weight: bold; align-items: center; }
    .chips { color: #81c784; }
    .bet { color: #f3e5ab; }
    .deck-select { display: flex; gap: 6px; }
    .deck-btn { padding: 6px 12px; font-size: 13px; border-radius: 6px; border: 1px solid #ffd54f; background: rgba(0,0,0,0.4); color: #fff; cursor: pointer; font-weight: bold; }
    .deck-btn.active { background: #d4af37; color: #000; }
    .deck-btn:disabled { opacity: 0.5; cursor: not-allowed; }
    .table-area { background: rgba(7, 46, 26, 0.72); border: 2px solid #2e7d32; border-radius: 18px; padding: 20px; display: flex; flex-direction: column; gap: 18px; box-shadow: 0 10px 30px rgba(0,0,0,0.5); }
    .dealer-zone { display: flex; flex-direction: column; align-items: center; gap: 10px; }
    .seats-row { display: grid; grid-template-columns: repeat(3, 1fr); gap: 14px; }
    .seat { background: rgba(0,0,0,0.28); border: 1.5px solid #2e7d32; border-radius: 12px; padding: 12px; display: flex; flex-direction: column; gap: 8px; min-height: 175px; }
    .seat.player { border: 2px solid #d4af37; background: rgba(212, 175, 55, 0.08); }
    .hand-title { font-size: 15px; font-weight: bold; color: #e8f5e9; display: flex; justify-content: space-between; }
    .seat.player .hand-title { color: #ffd54f; }
    .score-badge { background: rgba(0,0,0,0.5); padding: 2px 9px; border-radius: 10px; color: #ffd54f; font-size: 13px; }
    .cards { display: flex; gap: 8px; flex-wrap: wrap; min-height: 100px; align-items: center; }
    .card { width: 68px; height: 100px; background: #fff; border-radius: 8px; box-shadow: 2px 4px 10px rgba(0,0,0,0.45); display: flex; flex-direction: column; justify-content: space-between; padding: 6px; font-weight: bold; color: #212121; position: relative; }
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
        <button id="btn-deck1" class="deck-btn active" onclick="act('deck', 'count=1')">1 pakli (52)</button>
        <button id="btn-deck4" class="deck-btn" onclick="act('deck', 'count=4')">4 pakli (208)</button>
      </div>
      <div class="stats">
        <div class="chips" id="lbl-chips">Zseton: $1000</div>
        <div class="bet" id="lbl-bet">Tét: $50</div>
      </div>
    </div>

    <div class="table-area">
      <div class="dealer-zone">
        <div class="hand-title"><span>Osztó (Dealer) keze</span><span class="score-badge" id="dealer-score">0</span></div>
        <div class="cards" id="dealer-cards"></div>
      </div>
      <div class="seats-row">
        <div class="seat" id="seat-x">
          <div class="hand-title"><span>X (Gép)</span><span class="score-badge" id="x-score">0</span></div>
          <div class="cards" id="x-cards"></div>
          <div class="seat-status info" id="x-status">Várakozik...</div>
        </div>
        <div class="seat player" id="seat-p">
          <div class="hand-title"><span>Játékos (Te)</span><span class="score-badge" id="p-score">0</span></div>
          <div class="cards" id="p-cards"></div>
          <div class="seat-status info" id="p-status">Várakozik...</div>
        </div>
        <div class="seat" id="seat-z">
          <div class="hand-title"><span>Z (Gép)</span><span class="score-badge" id="z-score">0</span></div>
          <div class="cards" id="z-cards"></div>
          <div class="seat-status info" id="z-status">Várakozik...</div>
        </div>
      </div>
    </div>

    <div class="banner" id="lbl-banner">Tegyél tétet és kattints az Osztás gombra!</div>

    <div class="controls" id="bet-controls">
      <button class="btn-bet" onclick="act('bet', 'delta=-25')">-25</button>
      <button class="btn-bet" onclick="act('bet', 'delta=25')">+25</button>
      <button class="btn-bet" onclick="act('bet', 'delta=100')">+100</button>
      <button class="btn-deal" id="btn-deal" onclick="act('deal')">OSZTÁS</button>
      <button class="btn-bet" id="btn-refill" style="display:none; background:#6a1b9a;" onclick="act('refill')">ÚJRATÖLTÉS ($1000)</button>
    </div>

    <div class="controls" id="action-controls" style="display:none;">
      <button class="btn-hit" onclick="act('hit')">Lapkérés (Hit)</button>
      <button class="btn-stand" onclick="act('stand')">Megállás (Stand)</button>
      <button class="btn-double" id="btn-double" onclick="act('double')">Duplázás (Double)</button>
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
    document.getElementById('lbl-chips').innerText = 'Zseton: $' + s.chips;
    document.getElementById('lbl-bet').innerText = 'Tét: $' + s.currentBet;
    const d1 = document.getElementById('btn-deck1');
    const d4 = document.getElementById('btn-deck4');
    d1.className = 'deck-btn' + (s.numDecks === 1 ? ' active' : '');
    d4.className = 'deck-btn' + (s.numDecks === 4 ? ' active' : '');
    d1.disabled = s.inRound;
    d4.disabled = s.inRound;
    document.getElementById('dealer-score').innerText = s.hideDealer && s.dealerHand.length ? (s.dealerScore + ' + ?') : s.dealerScore;
    document.getElementById('dealer-cards').innerHTML = s.dealerHand.map(renderCard).join('');
    renderSeat(s.xSeat, 'x-cards', 'x-score', 'x-status');
    renderSeat(s.playerSeat, 'p-cards', 'p-score', 'p-status');
    renderSeat(s.zSeat, 'z-cards', 'z-score', 'z-status');
    const b = document.getElementById('lbl-banner');
    b.innerText = s.message;
    b.className = 'banner ' + s.msgType;
    document.getElementById('bet-controls').style.display = s.inRound ? 'none' : 'flex';
    document.getElementById('action-controls').style.display = s.inRound ? 'flex' : 'none';
    document.getElementById('btn-refill').style.display = s.gameOver ? 'inline-block' : 'none';
    document.getElementById('btn-double').disabled = !(s.inRound && s.playerSeat.hand.length === 2 && s.chips >= s.currentBet);
  }
  async function act(action, extra = '') {
    const url = '/api/action?action=' + action + (extra ? '&' + extra : '');
    const res = await fetch(url);
    updateUI(await res.json());
  }
  fetch('/api/state').then(r => r.json()).then(updateUI);
  </script>
  </body>
  </html>
  """

  def open_browser(url) do
    cond do
      :os.type() == {:unix, :linux} -> System.cmd("/usr/bin/xdg-open", [url], stderr_to_stdout: true)
      :os.type() == {:unix, :darwin} -> System.cmd("/usr/bin/open", [url], stderr_to_stdout: true)
      true -> System.cmd("cmd", ["/c", "start", url], stderr_to_stdout: true)
    end
  rescue
    _ -> :ok
  end

  def start do
    {:ok, socket} = :gen_tcp.listen(0, [:binary, packet: :line, active: false, reuseaddr: true, ip: {127, 0, 0, 1}])
    {:ok, port} = :inet.port(socket)
    url = "http://127.0.0.1:#{port}"

    IO.puts("♠ ♥ Blackjack Casino (21) ♦ ♣")
    IO.puts("Elixir GUI elérhető: #{url}")
    IO.puts("Nyomj Ctrl+C billentyűt a kilépéshez.")

    spawn(fn ->
      Process.sleep(300)
      open_browser(url)
    end)

    {:ok, agent} = Agent.start_link(fn -> Game.new() end)
    loop_accept(socket, agent)
  end

  defp loop_accept(listen_socket, agent) do
    case :gen_tcp.accept(listen_socket) do
      {:ok, client} ->
        spawn(fn -> handle_request(client, agent) end)
        loop_accept(listen_socket, agent)
      {:error, _} ->
        :ok
    end
  end

  defp handle_request(client, agent) do
    case :gen_tcp.recv(client, 0, 5000) do
      {:ok, line} ->
        parts = String.split(line)
        if length(parts) >= 2 do
          target = Enum.at(parts, 1)
          [path | query_list] = String.split(target, "?", parts: 2)
          query = if query_list == [], do: "", else: hd(query_list)

          cond do
            path == "/" ->
              resp = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: #{byte_size(@html_page)}\r\nConnection: close\r\n\r\n#{@html_page}"
              :gen_tcp.send(client, resp)

            path == "/api/state" ->
              json = Agent.get(agent, fn g -> Game.to_json(g) end)
              resp = "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: #{byte_size(json)}\r\nConnection: close\r\n\r\n#{json}"
              :gen_tcp.send(client, resp)

            path == "/api/action" ->
              params = URI.decode_query(query)
              action = Map.get(params, "action", "")
              delta = String.to_integer(Map.get(params, "delta", "0"))
              deck_count = String.to_integer(Map.get(params, "count", "1"))

              json = Agent.get_and_update(agent, fn g ->
                g_new = case action do
                  "deck"   -> Game.set_decks(g, deck_count)
                  "deal"   -> Game.deal(g)
                  "hit"    -> Game.hit(g)
                  "stand"  -> Game.stand(g)
                  "double" -> Game.double(g)
                  "bet"    -> Game.set_bet(g, delta)
                  "refill" -> Game.refill(g)
                  _        -> g
                end
                {Game.to_json(g_new), g_new}
              end)

              resp = "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: #{byte_size(json)}\r\nConnection: close\r\n\r\n#{json}"
              :gen_tcp.send(client, resp)

            true ->
              :gen_tcp.send(client, "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n")
          end
        end
      _ -> :ok
    end
    :gen_tcp.close(client)
  end
end

BlackjackGui.start()
