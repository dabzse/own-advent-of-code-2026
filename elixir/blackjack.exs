#!/usr/bin/env elixir
# -*- coding: utf-8 -*-

defmodule Blackjack do
  @moduledoc """
  Blackjack (21) - Elixir CLI Implementation
  - Selectable 1-deck (52 cards, default) or 4-deck (208 cards) shoe
  - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
  - Blackjack pays 3:2, Dealer stands on 17+
  - Hit, Stand, Double Down
  """

  @reset  "\e[0m"
  @bold   "\e[1m"
  @red    "\e[31m"
  @green  "\e[32m"
  @yellow "\e[33m"
  @cyan   "\e[36m"
  @white  "\e[37m"
  @gray   "\e[90m"

  defmodule Card do
    defstruct [:rank, :suit]

    def value(%Card{rank: "A"}), do: 11
    def value(%Card{rank: r}) when r in ["J", "Q", "K"], do: 10
    def value(%Card{rank: r}), do: String.to_integer(r)

    def symbol(%Card{suit: "Spades"}), do: "♠"
    def symbol(%Card{suit: "Hearts"}), do: "♥"
    def symbol(%Card{suit: "Diamonds"}), do: "♦"
    def symbol(%Card{suit: "Clubs"}), do: "♣"
    def symbol(_), do: "?"

    def color(%Card{suit: s}) when s in ["Hearts", "Diamonds"], do: "\e[31m"
    def color(_), do: "\e[37m"

    def text(%Card{} = c), do: "#{c.rank}#{symbol(c)}"
  end

  defmodule Deck do
    @ranks ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
    @suits ["Spades", "Hearts", "Diamonds", "Clubs"]

    def new(num_decks \\ 1) do
      cards =
        for _ <- 1..num_decks, suit <- @suits, rank <- @ranks do
          %Card{rank: rank, suit: suit}
        end
        |> Enum.shuffle()

      {cards, num_decks}
    end

    def draw({[], num_decks}), do: draw(new(num_decks))

    def draw({[card | rest], num_decks}) when length(rest) < 15 do
      {card, new(num_decks)}
    end

    def draw({[card | rest], num_decks}), do: {card, {rest, num_decks}}
  end

  def calc_score(cards) do
    total = Enum.reduce(cards, 0, fn c, acc -> acc + Card.value(c) end)
    aces = Enum.count(cards, fn c -> c.rank == "A" end)
    adjust_aces(total, aces)
  end

  defp adjust_aces(total, aces) when total > 21 and aces > 0 do
    adjust_aces(total - 10, aces - 1)
  end

  defp adjust_aces(total, _), do: total

  def is_blackjack(cards), do: length(cards) == 2 and calc_score(cards) == 21
  def is_bust(cards), do: calc_score(cards) > 21

  def print_cards([], _), do: :ok

  def print_cards(cards, hide_dealer) do
    IO.puts(Enum.map_join(cards, " ", fn _ -> "┌─────┐" end))

    IO.puts(
      cards
      |> Enum.with_index()
      |> Enum.map_join(" ", fn {c, i} ->
        if i == 1 and hide_dealer do
          "#{@gray}│░░░░░│#{@reset}"
        else
          r = c.rank
          col = Card.color(c)
          pad = if String.length(r) == 2, do: "   ", else: "    "
          "#{@white}│#{col}#{r}#{pad}#{@white}│#{@reset}"
        end
      end)
    )

    IO.puts(
      cards
      |> Enum.with_index()
      |> Enum.map_join(" ", fn {c, i} ->
        if i == 1 and hide_dealer do
          "#{@gray}│░ ? ░│#{@reset}"
        else
          "#{@white}│  #{Card.color(c)}#{Card.symbol(c)}#{@white}  │#{@reset}"
        end
      end)
    )

    IO.puts(
      cards
      |> Enum.with_index()
      |> Enum.map_join(" ", fn {c, i} ->
        if i == 1 and hide_dealer do
          "#{@gray}│░░░░░│#{@reset}"
        else
          r = c.rank
          col = Card.color(c)
          pad = if String.length(r) == 2, do: "", else: " "
          "#{@white}│   #{pad}#{col}#{r}#{@white}│#{@reset}"
        end
      end)
    )

    IO.puts(Enum.map_join(cards, " ", fn _ -> "└─────┘" end))
  end

  def render_table(x_cards, p_cards, z_cards, d_cards, hide_dealer, bankroll, bet, num_decks) do
    IO.puts("\n#{@bold}#{@cyan}═════════════════════════════════════════════════════════════════#{@reset}")
    IO.puts(" Egyenleg: #{@green}$#{bankroll}#{@reset}  |  Tét: #{@yellow}$#{bet}#{@reset}  |  Pakli: #{num_decks} (#{num_decks * 52} lap)")
    IO.puts("-----------------------------------------------------------------")

    if hide_dealer do
      [first | _] = d_cards
      IO.puts("#{@bold}Osztó (Dealer) keze:#{@reset} [1 rejtett lap] (Látható: #{Card.text(first)} = #{Card.value(first)} pont)")
    else
      IO.puts("#{@bold}Osztó (Dealer) keze:#{@reset} [#{@yellow}#{calc_score(d_cards)} pont#{@reset}]")
    end
    print_cards(d_cards, hide_dealer)

    IO.puts("-----------------------------------------------------------------")
    IO.puts("#{@cyan}X (Gép): #{calc_score(x_cards)} pont#{@reset}")
    print_cards(x_cards, false)

    IO.puts("-----------------------------------------------------------------")
    IO.puts("#{@bold}#{@yellow}Játékos (Te) keze: #{calc_score(p_cards)} pont  |  Tét: $#{bet}#{@reset}")
    print_cards(p_cards, false)

    IO.puts("-----------------------------------------------------------------")
    IO.puts("#{@cyan}Z (Gép): #{calc_score(z_cards)} pont#{@reset}")
    print_cards(z_cards, false)
    IO.puts("#{@bold}#{@cyan}═════════════════════════════════════════════════════════════════#{@reset}\n")
  end

  def read_input(prompt) do
    case IO.gets(prompt) do
      :eof -> nil
      {:error, _} -> nil
      str when is_binary(str) -> String.trim(str)
    end
  end

  def select_deck_count do
    ans = read_input("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ")
    n = if ans == "4", do: 4, else: 1
    IO.puts("#{@green}Kiválasztva: #{n} pakli (#{n * 52} lap).#{@reset}\n")
    n
  end

  def get_bet(bankroll) do
    prompt = "Egyenleg: #{@green}$#{bankroll}#{@reset}. Add meg a tétet (10 - #{bankroll}, vagy 'q' kilépéshez) [50]: "
    case read_input(prompt) do
      nil -> :quit
      q when q in ["q", "Q", "quit", "exit"] -> :quit
      "" -> {:ok, min(50, bankroll)}
      val_str ->
        case Integer.parse(val_str) do
          {val, ""} when val < 10 ->
            IO.puts("#{@red}A minimális tét $10!#{@reset}")
            get_bet(bankroll)
          {val, ""} when val > bankroll ->
            IO.puts("#{@red}Nincs elég zsetonod! Maximális tét: $#{bankroll}#{@reset}")
            get_bet(bankroll)
          {val, ""} -> {:ok, val}
          _ ->
            IO.puts("#{@red}Kérlek érvényes számot adj meg!#{@reset}")
            get_bet(bankroll)
        end
    end
  end

  def bot_should_hit?(score, dealer_up_val) do
    score < 12 or (score >= 12 and score <= 16 and dealer_up_val >= 7)
  end

  def play_bot_turn(name, hand, dealer_up_val, deck) do
    IO.puts("\n#{@bold}--- #{name} (Gép) köre ---#{@reset}")
    if is_blackjack(hand) do
      IO.puts("#{@yellow}#{name} Blackjackkel kezd! (21 pont)#{@reset}")
      {hand, deck}
    else
      bot_loop(name, hand, dealer_up_val, deck)
    end
  end

  defp bot_loop(name, hand, dealer_up_val, deck) do
    sc = calc_score(hand)
    cond do
      sc > 21 ->
        IO.puts("#{@red}#{name} besokallt (#{sc} pont)!#{@reset}")
        {hand, deck}
      bot_should_hit?(sc, dealer_up_val) ->
        {card, next_deck} = Deck.draw(deck)
        nh = hand ++ [card]
        IO.puts("#{@cyan}#{name} lapot húz: #{Card.text(card)} (Összesen: #{calc_score(nh)} pont)#{@reset}")
        bot_loop(name, nh, dealer_up_val, next_deck)
      true ->
        IO.puts("#{@green}#{name} megáll (#{sc} pontnál).#{@reset}")
        {hand, deck}
    end
  end

  def player_turn(x_cards, p_cards, z_cards, d_cards, deck, bankroll, bet, num_decks) do
    if is_blackjack(p_cards) do
      IO.puts("\n#{@bold}#{@green}★ Játékos (Te) Blackjack (21)! ★#{@reset}")
      {:done, p_cards, deck, bankroll, bet}
    else
      player_loop(x_cards, p_cards, z_cards, d_cards, deck, bankroll, bet, num_decks)
    end
  end

  defp player_loop(x_cards, p_cards, z_cards, d_cards, deck, bankroll, bet, num_decks) do
    render_table(x_cards, p_cards, z_cards, d_cards, true, bankroll, bet, num_decks)
    can_double = length(p_cards) == 2 and bankroll >= bet

    prompt =
      if can_double do
        "Mit lépsz? [(H) Lapkérés / (S) Megállás / (D) Duplázás / (Q) Kilépés]: "
      else
        "Mit lépsz? [(H) Lapkérés / (S) Megállás / (Q) Kilépés]: "
      end

    case read_input(prompt) do
      nil -> {:quit, deck, bankroll}
      raw ->
        case String.downcase(raw) do
          q when q in ["q", "quit"] ->
            {:quit, deck, bankroll}

          h when h in ["h", "hit", "l"] ->
            {card, next_deck} = Deck.draw(deck)
            np = p_cards ++ [card]
            sc = calc_score(np)
            IO.puts("#{@green}Húztál: #{Card.text(card)} (#{sc} pont)#{@reset}")
            if sc >= 21 do
              {:done, np, next_deck, bankroll, bet}
            else
              player_loop(x_cards, np, z_cards, d_cards, next_deck, bankroll, bet, num_decks)
            end

          s when s in ["s", "stand", "m"] ->
            IO.puts("#{@cyan}Megálltál (#{calc_score(p_cards)} pont).#{@reset}")
            {:done, p_cards, deck, bankroll, bet}

          d when d in ["d", "double"] and can_double ->
            {card, next_deck} = Deck.draw(deck)
            np = p_cards ++ [card]
            IO.puts("#{@yellow}Duplázás! Húzott lap: #{Card.text(card)} (#{calc_score(np)} pont)#{@reset}")
            {:done, np, next_deck, bankroll - bet, bet * 2}

          _ ->
            IO.puts("#{@red}Érvénytelen választás!#{@reset}")
            player_loop(x_cards, p_cards, z_cards, d_cards, deck, bankroll, bet, num_decks)
        end
    end
  end

  defp dealer_draw(d_cards, deck) do
    if calc_score(d_cards) < 17 do
      {card, next_deck} = Deck.draw(deck)
      dealer_draw(d_cards ++ [card], next_deck)
    else
      {d_cards, deck}
    end
  end

  defp settle_bot(name, hand, d_score, d_bj) do
    sc = calc_score(hand)
    bj = is_blackjack(hand)
    cond do
      sc > 21 -> IO.puts("#{@red}#{name} (Gép): Besokallt (#{sc} pont) - Vesztett#{@reset}")
      bj and d_bj -> IO.puts("#{@yellow}#{name} (Gép): Döntetlen (Push - mindkettő Blackjack)#{@reset}")
      bj -> IO.puts("#{@green}#{name} (Gép): ★ BLACKJACK! ★ Nyert (3:2)#{@reset}")
      d_bj -> IO.puts("#{@red}#{name} (Gép): Vesztett az osztó Blackjackje ellen#{@reset}")
      d_score > 21 -> IO.puts("#{@green}#{name} (Gép): Nyert! Az osztó besokallt (#{sc} vs #{d_score})#{@reset}")
      sc > d_score -> IO.puts("#{@green}#{name} (Gép): Nyert (#{sc} vs #{d_score})#{@reset}")
      d_score > sc -> IO.puts("#{@red}#{name} (Gép): Vesztett (#{sc} vs #{d_score})#{@reset}")
      true -> IO.puts("#{@yellow}#{name} (Gép): Döntetlen (#{sc} pont)#{@reset}")
    end
  end

  defp settle_player(p_cards, d_score, d_bj, bankroll, bet) do
    sc = calc_score(p_cards)
    bj = is_blackjack(p_cards)
    cond do
      sc > 21 ->
        IO.puts("#{@bold}#{@red}Játékos (Te): Besokalltál (#{sc} pont)! Elvesztetted a tétet (-$#{bet}).#{@reset}")
        bankroll
      bj and d_bj ->
        IO.puts("#{@bold}#{@yellow}Játékos (Te): Döntetlen (Push)! Mindkét félnek Blackjackje van.#{@reset}")
        bankroll + bet
      bj ->
        profit = div(bet * 3, 2)
        IO.puts("#{@bold}#{@green}Játékos (Te): ★ BLACKJACK! Nyertél 3:2 arányban! (+$#{profit})#{@reset}")
        bankroll + bet + profit
      d_bj ->
        IO.puts("#{@bold}#{@red}Játékos (Te): Az osztónak Blackjackje van! Vesztettél (-$#{bet}).#{@reset}")
        bankroll
      d_score > 21 ->
        IO.puts("#{@bold}#{@green}Játékos (Te): Az osztó besokallt (#{d_score} pont)! Nyertél! (+$#{bet})#{@reset}")
        bankroll + bet * 2
      sc > d_score ->
        IO.puts("#{@bold}#{@green}Játékos (Te): Nyertél! (#{sc} vs #{d_score}) (+$#{bet})#{@reset}")
        bankroll + bet * 2
      d_score > sc ->
        IO.puts("#{@bold}#{@red}Játékos (Te): Az osztó nyert (#{d_score} vs #{sc}). (-$#{bet})#{@reset}")
        bankroll
      true ->
        IO.puts("#{@bold}#{@yellow}Játékos (Te): Döntetlen (Push, #{sc} pont)! A tét visszajár.#{@reset}")
        bankroll + bet
    end
  end

  def play_game(deck, bankroll, num_decks) do
    if bankroll < 10 do
      IO.puts("#{@bold}#{@red}Elfogytak a zsetonjaid!#{@reset}")
      ans = read_input("Szeretnél újratölteni $1,000 zsetont? (i/n): ")
      if ans && String.downcase(ans) in ["i", "y", "igen", "yes"] do
        IO.puts("#{@green}Sikeresen újratöltöttél $1,000-t!#{@reset}\n")
        play_game(deck, 1000, num_decks)
      else
        IO.puts("\n#{@green}Köszönjük a játékot! Végső egyenleged: $#{bankroll}#{@reset}")
      end
    else
      case get_bet(bankroll) do
        :quit ->
          IO.puts("\n#{@green}Köszönjük a játékot! Végső egyenleged: $#{bankroll}#{@reset}")

        {:ok, bet} ->
          rem_bank = bankroll - bet
          {x1, d1} = Deck.draw(deck)
          {p1, d2} = Deck.draw(d1)
          {z1, d3} = Deck.draw(d2)
          {dl1, d4} = Deck.draw(d3)
          {x2, d5} = Deck.draw(d4)
          {p2, d6} = Deck.draw(d5)
          {z2, d7} = Deck.draw(d6)
          {dl2, d8} = Deck.draw(d7)

          x_cards = [x1, x2]
          p_cards = [p1, p2]
          z_cards = [z1, z2]
          d_cards = [dl1, dl2]
          d_up = Card.value(dl1)

          {x_final, d9} = play_bot_turn("X", x_cards, d_up, d8)

          case player_turn(x_final, p_cards, z_cards, d_cards, d9, rem_bank, bet, num_decks) do
            {:quit, _, final_bank} ->
              IO.puts("\n#{@green}Köszönjük a játékot! Végső egyenleged: $#{final_bank}#{@reset}")

            {:done, p_final, d10, b_after, bet_final} ->
              {z_final, d11} = play_bot_turn("Z", z_cards, d_up, d10)

              any_alive = calc_score(x_final) <= 21 or calc_score(p_final) <= 21 or calc_score(z_final) <= 21
              {d_final, d12} =
                if any_alive do
                  IO.puts("\nAz osztó következik...")
                  dealer_draw(d_cards, d11)
                else
                  {d_cards, d11}
                end

              d_score = calc_score(d_final)
              d_bj = is_blackjack(d_final)

              render_table(x_final, p_final, z_final, d_final, false, b_after, bet_final, num_decks)
              IO.puts("#{@bold}#{@cyan}═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════#{@reset}")
              settle_bot("X", x_final, d_score, d_bj)
              next_bank = settle_player(p_final, d_score, d_bj, b_after, bet_final)
              settle_bot("Z", z_final, d_score, d_bj)
              IO.puts("\nJelenlegi egyenleged: #{@green}$#{next_bank}#{@reset}")

              case read_input("\nSzeretnél még egy kört játszani? (i/n) [i]: ") do
                n when n in ["n", "N", "no", "nem", "q", "Q", "quit", "exit"] ->
                  IO.puts("\n#{@green}Köszönjük a játékot! Végső egyenleged: $#{next_bank}#{@reset}")
                _ ->
                  play_game(d12, next_bank, num_decks)
              end
          end
      end
    end
  end

  def start do
    IO.write("\e[2J\e[H")
    IO.puts("#{@bold}#{@cyan}╔═════════════════════════════════════════════════════════════╗#{@reset}")
    IO.puts("#{@bold}#{@cyan}║                     ♠ ♥ BLACKJACK ♦ ♣                       ║#{@reset}")
    IO.puts("#{@bold}#{@cyan}║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║#{@reset}")
    IO.puts("#{@bold}#{@cyan}║               Blackjack kifizetés aránya: 3:2               ║#{@reset}")
    IO.puts("#{@bold}#{@cyan}╚═════════════════════════════════════════════════════════════╝#{@reset}\n")

    num_decks = select_deck_count()
    deck = Deck.new(num_decks)
    play_game(deck, 1000, num_decks)
  end
end

Blackjack.start()
