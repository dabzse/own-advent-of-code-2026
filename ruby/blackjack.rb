#!/usr/bin/env ruby
# frozen_string_literal: true

# ==============================================================================
# Blackjack (21) - Ruby CLI Implementation
# Classic Casino Rules with Multi-player Table:
# - Selectable shoe: 1 deck (52 cards, default) or 4 decks (208 cards)
# - 3 players at table: X (Bot), You (Player), Z (Bot) vs Dealer
# - Blackjack pays 3:2, Dealer stands on 17+
# - Hit, Stand, Double Down
# - ANSI card graphics & bankroll management
# ==============================================================================

module Colors
  RESET   = "\e[0m"
  BOLD    = "\e[1m"
  DIM     = "\e[2m"
  RED     = "\e[31m"
  GREEN   = "\e[32m"
  YELLOW  = "\e[33m"
  CYAN    = "\e[36m"
  WHITE   = "\e[37m"
  GRAY    = "\e[90m"
end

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
    when 'Spades' then '♠'
    when 'Hearts' then '♥'
    when 'Diamonds' then '♦'
    when 'Clubs' then '♣'
    else '?'
    end
  end

  def color
    %w[Hearts Diamonds].include?(@suit) ? Colors::RED : Colors::WHITE
  end

  def to_s
    "#{@rank}#{symbol}"
  end
end

class Deck
  attr_reader :num_decks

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

  def add_card(card)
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

class BlackjackGame
  def initialize(starting_chips = 1000)
    @chips = starting_chips
    @num_decks = 1
    @deck = Deck.new(1)
    @dealer_hand = Hand.new
    @x_hand = Hand.new
    @player_hand = Hand.new
    @z_hand = Hand.new
    @current_bet = 0
  end

  def render_cards(cards, hide_first = false)
    return '' if cards.empty?

    lines = ['', '', '', '', '']
    cards.each_with_index do |card, i|
      if i == 1 && hide_first
        lines[0] += "#{Colors::GRAY}┌─────┐#{Colors::RESET} "
        lines[1] += "#{Colors::GRAY}│░░░░░│#{Colors::RESET} "
        lines[2] += "#{Colors::GRAY}│░ ? ░│#{Colors::RESET} "
        lines[3] += "#{Colors::GRAY}│░░░░░│#{Colors::RESET} "
        lines[4] += "#{Colors::GRAY}└─────┘#{Colors::RESET} "
      else
        c = card.color
        r = card.rank
        s = card.symbol
        r_left = r.ljust(2)
        r_right = r.rjust(2)

        lines[0] += "#{Colors::WHITE}┌─────┐#{Colors::RESET} "
        lines[1] += "#{Colors::WHITE}│#{c}#{r_left}   #{Colors::WHITE}│#{Colors::RESET} "
        lines[2] += "#{Colors::WHITE}│  #{c}#{s}#{Colors::WHITE}  │#{Colors::RESET} "
        lines[3] += "#{Colors::WHITE}│   #{c}#{r_right}#{Colors::WHITE}│#{Colors::RESET} "
        lines[4] += "#{Colors::WHITE}└─────┘#{Colors::RESET} "
      end
    end

    lines.join("\n") + "\n"
  end

  def print_banner
    puts "#{Colors::CYAN}#{Colors::BOLD}"
    puts '╔═════════════════════════════════════════════════════════════╗'
    puts '║                     ♠ ♥ BLACKJACK ♦ ♣                       ║'
    puts '║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║'
    puts '║               Blackjack kifizetés aránya: 3:2               ║'
    puts '╚═════════════════════════════════════════════════════════════╝'
    puts Colors::RESET
  end

  def select_decks
    print 'Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: '
    ans = gets&.strip
    @num_decks = ans == '4' ? 4 : 1
    @deck = Deck.new(@num_decks)
    puts "#{Colors::GREEN}Kiválasztva: #{@num_decks} pakli (#{@num_decks * 52} lap).#{Colors::RESET}"
  end

  def show_table(hide_dealer = true)
    puts "\n#{'═' * 65}"
    if hide_dealer
      puts "#{Colors::BOLD}Osztó (Dealer) keze:#{Colors::RESET} [1 rejtett lap]"
      print render_cards(@dealer_hand.cards, true)
      if @dealer_hand.cards.size >= 1
        visible = @dealer_hand.cards[0]
        puts "#{Colors::DIM}Látható lap: #{visible.rank}#{visible.symbol} (#{visible.value} pont)#{Colors::RESET}"
      end
    else
      puts "#{Colors::BOLD}Osztó (Dealer) keze:#{Colors::RESET} #{Colors::YELLOW}#{@dealer_hand.score} pont#{Colors::RESET}"
      print render_cards(@dealer_hand.cards, false)
    end

    puts '-' * 65
    puts "#{Colors::BOLD}X (Gép):#{Colors::RESET} #{Colors::YELLOW}#{@x_hand.score} pont#{Colors::RESET}"
    print render_cards(@x_hand.cards, false)

    puts '-' * 65
    puts "#{Colors::BOLD}Játékos (Te) keze:#{Colors::RESET} #{Colors::YELLOW}#{@player_hand.score} pont#{Colors::RESET}  |  #{Colors::GREEN}Tét: $#{@current_bet}#{Colors::RESET}"
    print render_cards(@player_hand.cards, false)

    puts '-' * 65
    puts "#{Colors::BOLD}Z (Gép):#{Colors::RESET} #{Colors::YELLOW}#{@z_hand.score} pont#{Colors::RESET}"
    print render_cards(@z_hand.cards, false)
    puts '═' * 65
  end

  def place_bet
    puts "\n#{Colors::BOLD}Egyenleged (Chips): #{Colors::GREEN}$#{@chips}#{Colors::RESET}"
    loop do
      print "Add meg a téted (10 - #{@chips}, vagy 'q' kilépéshez) [alapértelmezett: 50]: "
      raw = gets&.strip
      return false if raw.nil? || raw.downcase == 'q'

      if raw.empty?
        @current_bet = [50, @chips].min
        @chips -= @current_bet
        return true
      end

      bet = Integer(raw, exception: false)
      if bet.nil?
        puts "#{Colors::RED}Kérlek érvényes egész számot adj meg!#{Colors::RESET}"
      elsif bet < 10
        puts "#{Colors::RED}A minimális tét $10!#{Colors::RESET}"
      elsif bet > @chips
        puts "#{Colors::RED}Nincs elegendő zsetonod! Maximális tét: $#{@chips}#{Colors::RESET}"
      else
        @current_bet = bet
        @chips -= bet
        return true
      end
    end
  end

  def check_rebuy
    if @chips < 10
      puts "\n#{Colors::RED}#{Colors::BOLD}Elfogyott a zsetonod!#{Colors::RESET}"
      print 'Szeretnél újratölteni $1000-t? (i/n) [i]: '
      rebuy = gets&.strip&.downcase
      if ['', 'i', 'y', 'igen', 'yes'].include?(rebuy)
        @chips = 1000
        puts "#{Colors::GREEN}Egyenleg feltöltve: $1000!#{Colors::RESET}"
        return true
      end
      return false
    end
    true
  end

  def bot_play(name, hand, dealer_upcard_val)
    puts "\n#{Colors::YELLOW}--- #{name} (Gép) köre ---#{Colors::RESET}"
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
        sleep 0.5
        card = @deck.draw
        hand.add_card(card)
        puts "#{name} lapot húz: #{card.color}#{card}#{Colors::RESET} (Összesen: #{hand.score} pont)"
      else
        break
      end
    end

    if hand.busted?
      puts "#{Colors::RED}#{name} besokallt (#{hand.score} pont)!#{Colors::RESET}"
    else
      puts "#{Colors::DIM}#{name} megáll (#{hand.score} pontnál).#{Colors::RESET}"
    end
  end

  def handle_hit
    card = @deck.draw
    @player_hand.add_card(card)
    puts "\nHúzott lapod: #{card.color}#{card}#{Colors::RESET}"
    show_table(true)

    if @player_hand.busted?
      puts "\n#{Colors::RED}#{Colors::BOLD}Besokalltál (Bust)! Pontszám: #{@player_hand.score}. Vesztettél: -$#{@current_bet}#{Colors::RESET}"
      return { ended: true, busted: true }
    end
    if @player_hand.score == 21
      puts "#{Colors::GREEN}Elérted a 21-et! Automatikus megállás.#{Colors::RESET}"
      return { ended: true, busted: false }
    end
    { ended: false, busted: false }
  end

  def handle_double
    @chips -= @current_bet
    @current_bet *= 2
    puts "\n#{Colors::YELLOW}Tét megduplázva! Új téted: $#{@current_bet}#{Colors::RESET}"
    card = @deck.draw
    @player_hand.add_card(card)
    puts "Húzott lapod: #{card.color}#{card}#{Colors::RESET}"
    show_table(true)

    if @player_hand.busted?
      puts "\n#{Colors::RED}#{Colors::BOLD}Besokalltál a duplázás után! Pontszám: #{@player_hand.score}. Vesztettél: -$#{@current_bet}#{Colors::RESET}"
      return true
    end
    false
  end

  def player_turn
    can_double = @chips >= @current_bet && @player_hand.cards.size == 2
    loop do
      options = ['(H) Lapkérés [Hit]', '(S) Megállás [Stand]']
      options << '(D) Duplázás [Double Down]' if can_double

      print "\nMit lépsz? [#{options.join('/')}]: "
      action = gets&.strip&.downcase

      case action
      when 'h', 'hit'
        can_double = false
        res = handle_hit
        return res[:busted] if res[:ended]
      when 's', 'stand'
        return false
      when 'd', 'double'
        return handle_double if can_double

        puts "#{Colors::RED}Nem duplázhatsz!#{Colors::RESET}"
      else
        puts "#{Colors::RED}Érvénytelen választás!#{Colors::RESET}"
      end
    end
  end

  def dealer_turn
    puts "\n#{Colors::CYAN}#{Colors::BOLD}Az osztó következik...#{Colors::RESET}"
    show_table(false)

    while @dealer_hand.score < 17
      sleep 0.6
      card = @deck.draw
      @dealer_hand.add_card(card)
      puts "Az osztó húz egy lapot: #{card.color}#{card}#{Colors::RESET}"
      show_table(false)
    end
  end

  def evaluate_round
    d_score = @dealer_hand.score
    d_bust = @dealer_hand.busted?
    d_bj = @dealer_hand.blackjack?

    puts "\n#{'═' * 25} ASZTAL EREDMÉNYEK #{'═' * 25}"
    print_seat_result('X (Gép)', @x_hand, d_score, d_bust, d_bj, false)
    print_seat_result('Játékos (Te)', @player_hand, d_score, d_bust, d_bj, true)
    print_seat_result('Z (Gép)', @z_hand, d_score, d_bust, d_bj, false)
  end

  def print_seat_result(name, hand, d_score, d_bust, d_bj, is_human)
    score = hand.score
    bj = hand.blackjack?

    if hand.busted?
      puts "#{name}: #{Colors::RED}Besokallt (#{score} pont) - Vesztett#{Colors::RESET}"
      return
    end

    if bj && d_bj
      puts "#{name}: #{Colors::YELLOW}Mindkét félnek Blackjackje van! Döntetlen (Push)!#{Colors::RESET}"
      @chips += @current_bet if is_human
    elsif bj
      profit = (@current_bet * 1.5).to_i
      puts "#{name}: #{Colors::GREEN}#{Colors::BOLD}★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!#{Colors::RESET}"
      @chips += @current_bet + profit if is_human
    elsif d_bj
      puts "#{name}: #{Colors::RED}Az osztónak Blackjackje van - Vesztett.#{Colors::RESET}"
    elsif d_bust
      puts "#{name}: #{Colors::GREEN}Nyert! Az osztó besokallt (#{score} vs #{d_score}).#{Colors::RESET}"
      @chips += @current_bet * 2 if is_human
    elsif score > d_score
      puts "#{name}: #{Colors::GREEN}Nyert! (#{score} vs #{d_score}).#{Colors::RESET}"
      @chips += @current_bet * 2 if is_human
    elsif d_score > score
      puts "#{name}: #{Colors::RED}Vesztett (#{score} vs #{d_score}).#{Colors::RESET}"
    else
      puts "#{name}: #{Colors::YELLOW}Döntetlen (Push, #{score} pont egyenlő).#{Colors::RESET}"
      @chips += @current_bet if is_human
    end
  end

  def play_round
    return false unless check_rebuy && place_bet

    @dealer_hand.clear
    @x_hand.clear
    @player_hand.clear
    @z_hand.clear

    # Deal 2 cards each
    @x_hand.add_card(@deck.draw)
    @player_hand.add_card(@deck.draw)
    @z_hand.add_card(@deck.draw)
    @dealer_hand.add_card(@deck.draw)

    @x_hand.add_card(@deck.draw)
    @player_hand.add_card(@deck.draw)
    @z_hand.add_card(@deck.draw)
    @dealer_hand.add_card(@deck.draw)

    show_table(true)

    dealer_upcard_val = @dealer_hand.cards[0].value

    # Bot X plays turn
    bot_play('X', @x_hand, dealer_upcard_val)

    # Player plays turn
    player_busted = player_turn

    # Bot Z plays turn
    bot_play('Z', @z_hand, dealer_upcard_val)

    # Dealer plays turn if anyone is alive
    anyone_alive = !@x_hand.busted? || !player_busted || !@z_hand.busted?
    if anyone_alive
      dealer_turn
    else
      show_table(false)
    end

    evaluate_round
    true
  end

  def start
    print_banner
    select_decks

    loop do
      break unless play_round

      puts "\n#{Colors::BOLD}Jelenlegi egyenleged: #{Colors::GREEN}$#{@chips}#{Colors::RESET}"
      print "\nSzeretnél még egy kört játszani? (i/n) [i]: "
      ans = gets&.strip&.downcase
      break if %w[n nem no q].include?(ans)
    end
    puts "\n#{Colors::CYAN}Köszönjük a játékot! Végső egyenleged: $#{@chips}. Viszlát!\n#{Colors::RESET}"
  end
end

BlackjackGame.new.start if __FILE__ == $PROGRAM_NAME
