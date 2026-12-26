#!/usr/bin/env ruby
# frozen_string_literal: true

# ==============================================================================
# Blackjack (21) - Ruby Web GUI Implementation
# Classic Casino Rules with Multi-player Table:
#   - Selectable shoe: 1 deck (52 cards, default) or 4 decks (208 cards)
#   - 3 players at table: X (Bot), You (Player), Z (Bot) vs Dealer
#   - Blackjack pays 3:2, Dealer stands on 17+
#   - Hit, Stand, Double Down
#   - In-process HTTP server served via standard library WEBrick
#   - Run: cd ruby && ruby gui.rb
#   - Open: http://localhost:<port>
# ==============================================================================

require 'webrick'
require 'json'
require 'rbconfig'

# Card & Deck

class Card
  attr_reader :rank, :suit

  def initialize(rank, suit)
    @rank = rank
    @suit = suit
  end

  def value
    case @rank
    when 'J', 'Q', 'K' then 10
    when 'A' then 11
    else @rank.to_i
    end
  end

  def symbol
    case @suit
    when 'Spades'   then '♠'
    when 'Hearts'   then '♥'
    when 'Diamonds' then '♦'
    when 'Clubs'    then '♣'
    else '?'
    end
  end

  def red?
    %w[Hearts Diamonds].include?(@suit)
  end

  def to_h
    {
      rank: @rank,
      suit: @suit,
      symbol: symbol,
      isRed: red?
    }
  end
end

class Deck
  attr_accessor :num_decks

  def initialize(num_decks = 1)
    @num_decks = num_decks
    reset
  end

  def reset
    suits = %w[Spades Hearts Diamonds Clubs]
    ranks = %w[2 3 4 5 6 7 8 9 10 J Q K A]
    @cards = []
    @num_decks.times do
      suits.each do |suit|
        ranks.each do |rank|
          @cards << Card.new(rank, suit)
        end
      end
    end
    @cards.shuffle!
  end

  def draw
    min_cards = @num_decks == 1 ? 15 : 20
    reset if @cards.size < min_cards
    @cards.pop
  end
end

class Hand
  attr_reader :cards

  def initialize
    @cards = []
  end

  def add(card)
    @cards << card
  end

  def clear
    @cards.clear
  end

  def score
    total = @cards.sum(&:value)
    aces = @cards.count { |c| c.rank == 'A' }
    while total > 21 && aces > 0
      total -= 10
      aces -= 1
    end
    total
  end

  def blackjack?
    @cards.size == 2 && score == 21
  end

  def busted?
    score > 21
  end
end

# Game State

class GameState
  attr_reader :chips, :current_bet, :num_decks, :in_round, :hide_dealer, :message, :msg_type, :game_over

  def initialize
    @num_decks = 1
    @deck = Deck.new(1)
    @dealer_hand = Hand.new
    @x_hand = Hand.new
    @player_hand = Hand.new
    @z_hand = Hand.new

    @status_x = 'Várakozás...'
    @status_x_type = ''
    @status_player = 'Várakozás...'
    @status_player_type = ''
    @status_z = 'Várakozás...'
    @status_z_type = ''

    @chips = 1000
    @current_bet = 50
    @in_round = false
    @hide_dealer = true
    @game_over = false
    @message = 'Válassz paklit, tegyél tétet és kattints az Osztás gombra!'
    @msg_type = 'info'
    @mutex = Mutex.new
  end

  def synchronize(&block)
    @mutex.synchronize(&block)
  end

  def set_decks(count)
    return if @in_round

    @num_decks = count == 4 ? 4 : 1
    @deck = Deck.new(@num_decks)
    @message = "Beállítva: #{@num_decks} pakli (#{@num_decks * 52} lap)."
    @msg_type = 'info'
  end

  def action_deal
    if @chips < 10
      @message = 'Nincs elég zsetonod! Kattints az Újratöltés gombra.'
      @msg_type = 'lose'
      @game_over = true
      return
    end

    @current_bet = @chips if @current_bet > @chips
    @chips -= @current_bet
    @in_round = true
    @hide_dealer = true
    @game_over = false

    @dealer_hand.clear
    @x_hand.clear
    @player_hand.clear
    @z_hand.clear

    2.times do
      @x_hand.add(@deck.draw)
      @player_hand.add(@deck.draw)
      @z_hand.add(@deck.draw)
      @dealer_hand.add(@deck.draw)
    end

    dealer_upcard_val = @dealer_hand.cards[0].value
    play_bot(@x_hand, dealer_upcard_val)

    x_sc = @x_hand.score
    if x_sc > 21
      @status_x = "Besokallt (#{x_sc})"
      @status_x_type = 'lose'
    else
      @status_x = "Megállt (#{x_sc} pont)"
      @status_x_type = ''
    end

    @status_player = 'Te következel!'
    @status_player_type = 'active'
    @status_z = 'Várakozás...'
    @status_z_type = ''

    @message = 'Te következel! Hit, Stand vagy Double?'
    @msg_type = 'info'

    end_round if @player_hand.blackjack? || @dealer_hand.blackjack?
  end

  def play_bot(hand, dealer_upcard_val)
    while hand.score < 21
      score = hand.score
      hit = false
      if score < 12
        hit = true
      elsif score <= 16
        hit = (dealer_upcard_val >= 7)
      else
        break
      end

      if hit
        hand.add(@deck.draw)
      else
        break
      end
    end
  end

  def action_hit
    return unless @in_round

    @player_hand.add(@deck.draw)
    end_round if @player_hand.score >= 21
  end

  def action_stand
    return unless @in_round

    end_round
  end

  def action_double
    return unless @in_round && @player_hand.cards.size == 2 && @chips >= @current_bet

    @chips -= @current_bet
    @current_bet *= 2
    @player_hand.add(@deck.draw)
    end_round
  end

  def action_bet(delta)
    return if @in_round

    next_bet = @current_bet + delta.to_i
    next_bet = 10 if next_bet < 10
    if next_bet > @chips
      next_bet = @chips > 10 ? @chips : 10
    end
    @current_bet = next_bet
  end

  def action_refill
    @chips = 1000
    @game_over = false
    @message = 'Újratöltve: $1000! Jó játékot!'
    @msg_type = 'info'
  end

  def evaluate_seat(hand, d_score, d_bust, d_bj)
    score = hand.score
    bj = hand.blackjack?

    if hand.busted?
      return ["Besokallt (#{score})", 'lose']
    end
    if bj && d_bj
      return ['Blackjack! Döntetlen', 'push']
    end
    if bj
      return ['★ BLACKJACK! ★', 'win']
    end
    if d_bj
      return ['Osztó BJ – Vesztett', 'lose']
    end
    if d_bust
      return ["Nyert! (#{score})", 'win']
    end
    if score > d_score
      return ["Nyert! (#{score} vs #{d_score})", 'win']
    end
    if score < d_score
      return ["Vesztett (#{score} vs #{d_score})", 'lose']
    end

    ["Döntetlen (#{score})", 'push']
  end

  def end_round
    @in_round = false
    @hide_dealer = false

    dealer_upcard_val = @dealer_hand.cards[0].value
    play_bot(@z_hand, dealer_upcard_val)

    p_score = @player_hand.score
    x_score = @x_hand.score
    z_score = @z_hand.score

    any_alive = p_score <= 21 || x_score <= 21 || z_score <= 21
    if any_alive
      @dealer_hand.add(@deck.draw) while @dealer_hand.score < 17
    end

    d_score = @dealer_hand.score
    d_bust = @dealer_hand.busted?
    d_bj = @dealer_hand.blackjack?
    p_bj = @player_hand.blackjack?

    # Evaluate X
    res_x_text, res_x_type = evaluate_seat(@x_hand, d_score, d_bust, d_bj)
    @status_x = res_x_text
    @status_x_type = res_x_type

    # Evaluate Z
    res_z_text, res_z_type = evaluate_seat(@z_hand, d_score, d_bust, d_bj)
    @status_z = res_z_text
    @status_z_type = res_z_type

    # Evaluate Player
    if p_score > 21
      @message = "Besokalltál (#{p_score})! Vesztettél: -$#{@current_bet}."
      @msg_type = 'lose'
      @status_player = "Besokalltál (-$#{@current_bet})"
      @status_player_type = 'lose'
    elsif p_bj && d_bj
      @message = 'Mindkét félnek Blackjackje van! Döntetlen (Push)!'
      @msg_type = 'push'
      @status_player = 'Blackjack! Döntetlen'
      @status_player_type = 'push'
      @chips += @current_bet
    elsif p_bj
      profit = (@current_bet * 1.5).to_i
      @message = "★ BLACKJACK! ★ Nyertél: +$#{profit}!"
      @msg_type = 'win'
      @status_player = "★ Blackjack! ★ (+#{profit})"
      @status_player_type = 'win'
      @chips += @current_bet + profit
    elsif d_bj
      @message = "Az osztónak Blackjackje van! Vesztettél: -$#{@current_bet}."
      @msg_type = 'lose'
      @status_player = "Osztó BJ (-$#{@current_bet})"
      @status_player_type = 'lose'
    elsif d_bust
      @message = "Az osztó besokallt (#{d_score})! Nyertél: +$#{@current_bet}!"
      @msg_type = 'win'
      @status_player = "Nyertél! (+$#{@current_bet})"
      @status_player_type = 'win'
      @chips += @current_bet * 2
    elsif p_score > d_score
      @message = "Nyertél (#{p_score} vs #{d_score})! Nyeremény: +$#{@current_bet}!"
      @msg_type = 'win'
      @status_player = "Nyertél! (+$#{@current_bet})"
      @status_player_type = 'win'
      @chips += @current_bet * 2
    elsif d_score > p_score
      @message = "Az osztó nyert (#{d_score} vs #{p_score})! Vesztettél: -$#{@current_bet}."
      @msg_type = 'lose'
      @status_player = "Vesztettél (-$#{@current_bet})"
      @status_player_type = 'lose'
    else
      @message = "Döntetlen (Push, #{p_score} pont)! Tét visszajár."
      @msg_type = 'push'
      @status_player = 'Döntetlen (Push)'
      @status_player_type = 'push'
      @chips += @current_bet
    end

    @game_over = true if @chips < 10
  end

  def to_h
    d_cards = if @hide_dealer && @dealer_hand.cards.size >= 2
                [
                  @dealer_hand.cards[0].to_h,
                  { rank: '?', suit: 'hidden', symbol: '?', isRed: false }
                ]
              else
                @dealer_hand.cards.map(&:to_h)
              end

    d_score = if @hide_dealer && @dealer_hand.cards.size >= 2
                @dealer_hand.cards[0].value
              else
                @dealer_hand.score
              end

    {
      dealerHand: d_cards,
      dealerScore: d_score,
      xSeat: {
        name: 'X (Gép)',
        hand: @x_hand.cards.map(&:to_h),
        score: @x_hand.score,
        status: @status_x,
        statusType: @status_x_type
      },
      playerSeat: {
        name: 'Játékos (Te)',
        hand: @player_hand.cards.map(&:to_h),
        score: @player_hand.score,
        status: @status_player,
        statusType: @status_player_type
      },
      zSeat: {
        name: 'Z (Gép)',
        hand: @z_hand.cards.map(&:to_h),
        score: @z_hand.score,
        status: @status_z,
        statusType: @status_z_type
      },
      chips: @chips,
      currentBet: @current_bet,
      numDecks: @num_decks,
      inRound: @in_round,
      hideDealer: @hide_dealer,
      gameOver: @game_over,
      message: @message,
      msgType: @msg_type
    }
  end
end

# Embedded HTML Page

HTML_PAGE = <<~HTML
  <!DOCTYPE html>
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
           display: flex; flex-direction: column; align-items: center; min-height: 100vh; padding: 16px; }
    h1 { color: #f3e5ab; margin: 12px 0 4px; font-size: 1.6em; }
    .subtitle { color: #a3c9a8; font-size: 0.85em; margin-bottom: 12px; }

    .table { background: linear-gradient(180deg, #0d4a2b 0%, #072e1a 100%);
             border: 2px solid #d4af37; border-radius: 12px; width: 960px; max-width: 96vw;
             padding: 16px 20px; min-height: 380px; box-shadow: 0 8px 24px rgba(0,0,0,0.5);
             display: flex; flex-direction: column; gap: 16px; }

    .dealer-container { align-self: center; width: 100%; max-width: 440px; background: rgba(0,0,0,0.25);
                        border: 1px solid rgba(212,175,55,0.35); border-radius: 10px; padding: 10px 16px; }
    .section-label { color: #f3e5ab; font-weight: bold; font-size: 0.95em; margin-bottom: 6px; }
    .hand { display: flex; gap: 8px; flex-wrap: wrap; min-height: 100px; align-items: flex-start; }

    .players-row { display: grid; grid-template-columns: 1fr 1.15fr 1fr; gap: 12px; width: 100%; }
    @media (max-width: 768px) { .players-row { grid-template-columns: 1fr; } }

    .seat-box { background: rgba(0,0,0,0.25); border: 1px solid rgba(255,255,255,0.2);
                border-radius: 10px; padding: 10px 14px; min-height: 150px; display: flex;
                flex-direction: column; justify-content: space-between; }
    .seat-box.player-box { border: 2px solid #d4af37; background: rgba(212,175,55,0.08); box-shadow: 0 0 12px rgba(212,175,55,0.2); }

    .seat-status { font-size: 0.82rem; font-weight: bold; min-height: 1.2em; margin-top: 6px; text-align: center; color: #cfd8dc; }
    .seat-status.win { color: #81c784; }
    .seat-status.lose { color: #ef5350; }
    .seat-status.push { color: #ffca28; }
    .seat-status.active { color: #4fc3f7; }

    .card { width: 64px; height: 92px; border-radius: 6px; position: relative;
            box-shadow: 2px 3px 6px rgba(0,0,0,0.4); flex-shrink: 0; }
    .card.face { background: #fff; border: 1px solid #b0bec5; }
    .card.back { background: #1a253a; border: 2px solid #fff; display: flex;
                 align-items: center; justify-content: center; }
    .card.back .back-sym { font-size: 24px; color: #4a607a; }
    .card .top-left { position: absolute; top: 4px; left: 6px; font-size: 11px; font-weight: bold; line-height: 1.1; }
    .card .center { position: absolute; top: 50%; left: 50%; transform: translate(-50%, -50%);
                    font-size: 24px; }
    .card .bottom-right { position: absolute; bottom: 4px; right: 6px; font-size: 11px;
                          font-weight: bold; transform: rotate(180deg); line-height: 1.1; }
    .card.red { color: #d32f2f; }
    .card.black { color: #212121; }

    #banner { font-weight: bold; font-size: 1.05em; margin: 10px 0; min-height: 1.5em; text-align: center; }
    .win { color: #66bb6a; } .lose { color: #ef5350; } .push { color: #ffca28; } .info { color: #fff; }

    .status { display: flex; justify-content: space-between; align-items: center; width: 960px; max-width: 96vw;
              padding: 0 8px; margin-bottom: 8px; flex-wrap: wrap; gap: 8px; }
    .chips { color: #81c784; font-weight: bold; font-size: 1em; }
    .bet-label { color: #f3e5ab; font-weight: bold; font-size: 1em; }

    .deck-selector { display: flex; align-items: center; gap: 6px; }
    .deck-selector span { font-size: 0.85rem; color: #cfd8dc; }
    .btn-deck { background: rgba(0,0,0,0.45); border: 1px solid #d4af37; color: #fff; padding: 4px 12px;
                border-radius: 14px; cursor: pointer; font-size: 0.8rem; }
    .btn-deck.active { background: #d4af37; color: #000; font-weight: bold; }

    .controls { display: flex; gap: 8px; margin-bottom: 14px; flex-wrap: wrap; justify-content: center; }
    button { font-size: 0.9em; font-weight: bold; padding: 8px 16px; border: none; border-radius: 6px;
             cursor: pointer; transition: filter 0.15s; }
    button:hover { filter: brightness(1.15); }
    button:disabled { opacity: 0.45; cursor: default; filter: none; }
    .btn-bet { background: #37474f; color: #fff; }
    .btn-deal { background: #d4af37; color: #000; padding: 8px 24px; }
    .btn-hit { background: #2e7d32; color: #fff; padding: 8px 20px; }
    .btn-stand { background: #c62828; color: #fff; padding: 8px 20px; }
    .btn-double { background: #0277bd; color: #fff; padding: 8px 20px; }
    .btn-refill { background: #6a1b9a; color: #fff; padding: 8px 24px; }
  </style>
  </head>
  <body>
    <h1>♠ BLACKJACK CASINO ♦</h1>
    <div class="subtitle" id="subtitle">Osztó 17-nél megáll • Blackjack 3:2 • Asztal: [X] - [Te] - [Z]</div>

    <div class="table">
      <div class="dealer-container">
        <div class="section-label" id="dealerLabel">Osztó keze (? pont):</div>
        <div class="hand" id="dealerHand"></div>
      </div>

      <div class="players-row">
        <div class="seat-box" id="seatX">
          <div class="section-label" id="labelX">X (Gép) - 0 pont:</div>
          <div class="hand" id="handX"></div>
          <div class="seat-status" id="statusX">Várakozás...</div>
        </div>

        <div class="seat-box player-box" id="seatPlayer">
          <div class="section-label" id="labelPlayer">Játékos (Te) - 0 pont:</div>
          <div class="hand" id="handPlayer"></div>
          <div class="seat-status" id="statusPlayer">Várakozás...</div>
        </div>

        <div class="seat-box" id="seatZ">
          <div class="section-label" id="labelZ">Z (Gép) - 0 pont:</div>
          <div class="hand" id="handZ"></div>
          <div class="seat-status" id="statusZ">Várakozás...</div>
        </div>
      </div>
    </div>

    <div id="banner" class="info">Válassz paklit, tegyél tétet és kattints az Osztás gombra!</div>

    <div class="status">
      <span class="chips" id="chipsLabel">Zseton: $1000</span>
      <div class="deck-selector">
        <span>Pakli:</span>
        <button class="btn-deck active" id="btnDeck1" onclick="doAction('deck','count=1')">1 pakli (52)</button>
        <button class="btn-deck" id="btnDeck4" onclick="doAction('deck','count=4')">4 pakli (208)</button>
      </div>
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
    // Dealer
    document.getElementById('dealerHand').innerHTML = (s.dealerHand || []).map(renderCard).join('');
    document.getElementById('dealerLabel').textContent = 'Osztó keze (' + s.dealerScore + ' pont):';

    // Seats
    document.getElementById('handX').innerHTML = (s.xSeat.hand || []).map(renderCard).join('');
    document.getElementById('labelX').textContent = 'X (Gép) - ' + s.xSeat.score + ' pont:';
    document.getElementById('statusX').textContent = s.xSeat.status;
    document.getElementById('statusX').className = 'seat-status ' + s.xSeat.statusType;

    document.getElementById('handPlayer').innerHTML = (s.playerSeat.hand || []).map(renderCard).join('');
    document.getElementById('labelPlayer').textContent = 'Játékos (Te) - ' + s.playerSeat.score + ' pont:';
    document.getElementById('statusPlayer').textContent = s.playerSeat.status;
    document.getElementById('statusPlayer').className = 'seat-status ' + s.playerSeat.statusType;

    document.getElementById('handZ').innerHTML = (s.zSeat.hand || []).map(renderCard).join('');
    document.getElementById('labelZ').textContent = 'Z (Gép) - ' + s.zSeat.score + ' pont:';
    document.getElementById('statusZ').textContent = s.zSeat.status;
    document.getElementById('statusZ').className = 'seat-status ' + s.zSeat.statusType;

    // Status
    document.getElementById('chipsLabel').textContent = 'Zseton: $' + s.chips;
    document.getElementById('betLabel').textContent = 'Tét: $' + s.currentBet;

    document.getElementById('btnDeck1').className = 'btn-deck' + (s.numDecks === 1 ? ' active' : '');
    document.getElementById('btnDeck4').className = 'btn-deck' + (s.numDecks === 4 ? ' active' : '');
    document.getElementById('subtitle').textContent = 'Osztó 17-nél megáll • Blackjack 3:2 • ' + s.numDecks + ' pakli (' + (s.numDecks * 52) + ' lap)';

    const banner = document.getElementById('banner');
    banner.textContent = s.message;
    banner.className = s.msgType;

    document.getElementById('betControls').style.display = s.inRound ? 'none' : 'flex';
    document.getElementById('actionControls').style.display = s.inRound ? 'flex' : 'none';
    document.getElementById('refillControls').style.display = s.gameOver ? 'flex' : 'none';
    document.getElementById('btnDouble').disabled = s.chips < s.currentBet || (s.playerSeat.hand && s.playerSeat.hand.length !== 2);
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
  </html>
HTML

# Server and Browser Launch

def open_browser(url)
  host_os = RbConfig::CONFIG['host_os']
  cmd = case host_os
        when /linux|bsd/
          "/usr/bin/xdg-open '#{url}'"
        when /darwin/
          "/usr/bin/open '#{url}'"
        when /mswin|mingw|cygwin/
          "cmd.exe /c start '' '#{url}'"
        end
  system(cmd) if cmd
end

def main
  game = GameState.new

  server = WEBrick::HTTPServer.new(
    Port: 0,
    BindAddress: '127.0.0.1',
    Logger: WEBrick::Log.new(File::NULL),
    AccessLog: []
  )

  port = server.config[:Port]
  url = "http://127.0.0.1:#{port}"

  server.mount_proc '/' do |req, res|
    res['Content-Type'] = 'text/html; charset=utf-8'
    res.body = HTML_PAGE
  end

  server.mount_proc '/api/state' do |req, res|
    res['Content-Type'] = 'application/json; charset=utf-8'
    res.body = game.synchronize { game.to_h.to_json }
  end

  server.mount_proc '/api/action' do |req, res|
    action = req.query['action']
    delta = req.query['delta']
    count = req.query['count']

    game.synchronize do
      case action
      when 'deal'   then game.action_deal
      when 'hit'    then game.action_hit
      when 'stand'  then game.action_stand
      when 'double' then game.action_double
      when 'bet'    then game.action_bet(delta)
      when 'deck'   then game.set_decks(count.to_i)
      when 'refill' then game.action_refill
      end
    end

    res['Content-Type'] = 'application/json; charset=utf-8'
    res.body = game.synchronize { game.to_h.to_json }
  end

  puts '♠ ♥ Blackjack Casino (21) ♦ ♣'
  puts "Ruby GUI elérhető: #{url}"
  puts 'Nyomj Ctrl+C billentyűt a kilépéshez.'

  Thread.new do
    sleep 0.3
    open_browser(url)
  end

  trap('INT') { server.shutdown }
  trap('TERM') { server.shutdown }

  server.start
end

main if __FILE__ == $PROGRAM_NAME
