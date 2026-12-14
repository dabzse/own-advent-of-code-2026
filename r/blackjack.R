#!/usr/bin/env Rscript

# Blackjack (21) - R CLI Implementation
# Casino Multi-Player Table:
# - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
# - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
# - Blackjack pays 3:2, Dealer stands on 17+

RESET   <- "\033[0m"
BOLD    <- "\033[1m"
DIM     <- "\033[2m"
RED     <- "\033[31m"
GREEN   <- "\033[32m"
YELLOW  <- "\033[33m"
CYAN    <- "\033[36m"
WHITE   <- "\033[37m"
GRAY    <- "\033[90m"

SUITS <- c("Spades", "Hearts", "Diamonds", "Clubs")
RANKS <- c("2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A")

get_card_symbol <- function(suit) {
  if (suit == "Spades") return("♠")
  if (suit == "Hearts") return("♥")
  if (suit == "Diamonds") return("♦")
  if (suit == "Clubs") return("♣")
  return("?")
}

get_card_color <- function(suit) {
  if (suit %in% c("Hearts", "Diamonds")) return(RED)
  return(WHITE)
}

get_card_value <- function(rank) {
  if (rank %in% c("J", "Q", "K")) return(10L)
  if (rank == "A") return(11L)
  return(as.integer(rank))
}

create_card <- function(rank, suit) {
  list(
    rank = rank,
    suit = suit,
    value = get_card_value(rank),
    symbol = get_card_symbol(suit),
    color = get_card_color(suit)
  )
}

create_deck <- function(num_decks = 1) {
  cards <- list()
  idx <- 1
  for (d in seq_len(num_decks)) {
    for (s in SUITS) {
      for (r in RANKS) {
        cards[[idx]] <- create_card(r, s)
        idx <- idx + 1
      }
    }
  }
  cards[sample(length(cards))]
}

calc_score <- function(hand) {
  if (length(hand) == 0) return(0L)
  total <- sum(sapply(hand, function(c) c$value))
  aces <- sum(sapply(hand, function(c) c$rank == "A"))
  while (total > 21 && aces > 0) {
    total <- total - 10L
    aces <- aces - 1L
  }
  return(as.integer(total))
}

is_blackjack <- function(hand) {
  length(hand) == 2 && calc_score(hand) == 21
}

is_busted <- function(hand) {
  calc_score(hand) > 21
}

render_cards <- function(hand, hide_second = FALSE) {
  if (length(hand) == 0) return("")
  l0 <- ""; l1 <- ""; l2 <- ""; l3 <- ""; l4 <- ""

  for (i in seq_along(hand)) {
    c <- hand[[i]]
    if (i == 2 && hide_second) {
      l0 <- paste0(l0, GRAY, "┌─────┐", RESET, " ")
      l1 <- paste0(l1, GRAY, "│░░░░░│", RESET, " ")
      l2 <- paste0(l2, GRAY, "│░ ? ░│", RESET, " ")
      l3 <- paste0(l3, GRAY, "│░░░░░│", RESET, " ")
      l4 <- paste0(l4, GRAY, "└─────┘", RESET, " ")
    } else {
      r <- c$rank
      col <- c$color
      sym <- c$symbol
      r_left <- sprintf("%-2s", r)
      r_right <- sprintf("%2s", r)

      l0 <- paste0(l0, WHITE, "┌─────┐", RESET, " ")
      l1 <- paste0(l1, WHITE, "│", col, r_left, "   ", WHITE, "│", RESET, " ")
      l2 <- paste0(l2, WHITE, "│  ", col, sym, WHITE, "  │", RESET, " ")
      l3 <- paste0(l3, WHITE, "│   ", col, r_right, WHITE, "│", RESET, " ")
      l4 <- paste0(l4, WHITE, "└─────┘", RESET, " ")
    }
  }
  paste0(l0, "\n", l1, "\n", l2, "\n", l3, "\n", l4, "\n")
}

print_banner <- function() {
  cat(paste0(CYAN, BOLD, "\n"))
  cat("╔═════════════════════════════════════════════════════════════╗\n")
  cat("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║\n")
  cat("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║\n")
  cat("║               Blackjack kifizetés aránya: 3:2               ║\n")
  cat("╚═════════════════════════════════════════════════════════════╝\n")
  cat(paste0(RESET, "\n"))
}

stdin_con <- file("stdin", "r")

read_input <- function(prompt = "") {
  cat(prompt)
  flush.console()
  lines <- readLines(stdin_con, n = 1, warn = FALSE)
  if (length(lines) == 0) return(NULL)
  return(trimws(lines[1]))
}

show_table <- function(x_hand, player, z_hand, dealer, current_bet, hide_dealer = TRUE) {
  cat(paste0("\n", strrep("═", 65), "\n"))
  if (hide_dealer) {
    cat(paste0(BOLD, "Osztó (Dealer) keze:", RESET, " [1 rejtett lap]\n"))
    cat(render_cards(dealer, hide_second = TRUE))
    if (length(dealer) >= 1) {
      v <- dealer[[1]]
      cat(paste0(DIM, "Látható lap: ", v$rank, v$symbol, " (", v$value, " pont)", RESET, "\n"))
    }
  } else {
    cat(paste0(BOLD, "Osztó (Dealer) keze:", RESET, " ", YELLOW, calc_score(dealer), " pont", RESET, "\n"))
    cat(render_cards(dealer, hide_second = FALSE))
  }

  cat(paste0(strrep("-", 65), "\n"))
  cat(paste0(BOLD, "X (Gép):", RESET, " ", YELLOW, calc_score(x_hand), " pont", RESET, "\n"))
  cat(render_cards(x_hand, hide_second = FALSE))

  cat(paste0(strrep("-", 65), "\n"))
  cat(paste0(BOLD, "Játékos (Te) keze:", RESET, " ", YELLOW, calc_score(player), " pont", RESET, "  |  ", GREEN, "Tét: $", current_bet, RESET, "\n"))
  cat(render_cards(player, hide_second = FALSE))

  cat(paste0(strrep("-", 65), "\n"))
  cat(paste0(BOLD, "Z (Gép):", RESET, " ", YELLOW, calc_score(z_hand), " pont", RESET, "\n"))
  cat(render_cards(z_hand, hide_second = FALSE))
  cat(paste0(strrep("═", 65), "\n"))
}

num_decks <- 1L
deck <- list()
chips <- 1000L

draw_card <- function() {
  threshold <- max(10L, num_decks * 12L)
  if (length(deck) < threshold) {
    deck <<- create_deck(num_decks)
  }
  c <- deck[[1]]
  deck <<- deck[-1]
  c
}

select_decks <- function() {
  raw <- read_input("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ")
  if (!is.null(raw) && raw == "4") {
    num_decks <<- 4L
  } else {
    num_decks <<- 1L
  }
  deck <<- create_deck(num_decks)
  cat(paste0(GREEN, "Kiválasztva: ", num_decks, " pakli (", num_decks * 52, " lap).", RESET, "\n"))
}

place_bet <- function() {
  cat(paste0("\n", BOLD, "Egyenleged (Chips): ", GREEN, "$", chips, RESET, "\n"))
  while (TRUE) {
    raw <- read_input(paste0("Add meg a téted (10 - ", chips, ", vagy 'q' kilépéshez) [alapértelmezett: 50]: "))
    if (is.null(raw) || tolower(raw) == "q") return(NULL)
    if (raw == "") {
      bet <- min(50L, chips)
      chips <<- chips - bet
      return(bet)
    }
    if (!grepl("^[0-9]+$", raw)) {
      cat(paste0(RED, "Kérlek érvényes egész számot adj meg!", RESET, "\n"))
      next
    }
    bet <- as.integer(raw)
    if (bet < 10L) {
      cat(paste0(RED, "A minimális tét $10!", RESET, "\n"))
    } else if (bet > chips) {
      cat(paste0(RED, "Nincs elegendő zsetonod! Maximális tét: $", chips, RESET, "\n"))
    } else {
      chips <<- chips - bet
      return(bet)
    }
  }
}

bot_play <- function(name, hand, dealer_upcard_val) {
  cat(paste0("\n", YELLOW, "--- ", name, " (Gép) köre ---", RESET, "\n"))
  while (calc_score(hand) < 21) {
    s <- calc_score(hand)
    hit <- if (s < 12) TRUE else if (s <= 16) dealer_upcard_val >= 7 else FALSE
    if (hit) {
      Sys.sleep(0.5)
      c <- draw_card()
      hand[[length(hand) + 1]] <- c
      cat(paste0(name, " lapot húz: ", c$color, c$rank, c$symbol, RESET, " (Összesen: ", calc_score(hand), " pont)\n"))
    } else {
      break
    }
  }
  if (is_busted(hand)) {
    cat(paste0(RED, name, " besokallt (", calc_score(hand), " pont)!", RESET, "\n"))
  } else {
    cat(paste0(DIM, name, " megáll (", calc_score(hand), " pontnál).", RESET, "\n"))
  }
  hand
}

print_seat_result <- function(name, hand, d_score, d_bust, d_bj, is_human, bet) {
  score <- calc_score(hand)
  bj <- is_blackjack(hand)
  if (is_busted(hand)) {
    cat(paste0(name, ": ", RED, "Besokallt (", score, " pont) - Vesztett", RESET, "\n"))
    return()
  }
  if (bj && d_bj) {
    cat(paste0(name, ": ", YELLOW, "Mindkét félnek Blackjackje van! Döntetlen (Push)!", RESET, "\n"))
    if (is_human) chips <<- chips + bet
  } else if (bj) {
    profit <- as.integer(floor(bet * 1.5))
    cat(paste0(name, ": ", GREEN, BOLD, "★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!", RESET, "\n"))
    if (is_human) chips <<- chips + bet + profit
  } else if (d_bj) {
    cat(paste0(name, ": ", RED, "Az osztónak Blackjackje van - Vesztett.", RESET, "\n"))
  } else if (d_bust) {
    cat(paste0(name, ": ", GREEN, "Nyert! Az osztó besokallt (", score, " vs ", d_score, ").", RESET, "\n"))
    if (is_human) chips <<- chips + bet * 2L
  } else if (score > d_score) {
    cat(paste0(name, ": ", GREEN, "Nyert! (", score, " vs ", d_score, ").", RESET, "\n"))
    if (is_human) chips <<- chips + bet * 2L
  } else if (d_score > score) {
    cat(paste0(name, ": ", RED, "Vesztett (", score, " vs ", d_score, ").", RESET, "\n"))
  } else {
    cat(paste0(name, ": ", YELLOW, "Döntetlen (Push, ", score, " pont egyenlő).", RESET, "\n"))
    if (is_human) chips <<- chips + bet
  }
}

play_round <- function() {
  if (chips < 10L) {
    cat(paste0("\n", RED, BOLD, "Elfogyott a zsetonod!", RESET, "\n"))
    rebuy <- read_input("Szeretnél újratölteni $1000-t? (i/n) [i]: ")
    if (is.null(rebuy)) return(FALSE)
    if (tolower(rebuy) %in% c("", "i", "y", "igen", "yes")) {
      chips <<- 1000L
      cat(paste0(GREEN, "Egyenleg feltöltve: $1000!", RESET, "\n"))
    } else {
      return(FALSE)
    }
  }

  bet <- place_bet()
  if (is.null(bet)) return(FALSE)

  x_hand <- list(draw_card(), draw_card())
  player_hand <- list(draw_card(), draw_card())
  z_hand <- list(draw_card(), draw_card())
  dealer_hand <- list(draw_card(), draw_card())

  show_table(x_hand, player_hand, z_hand, dealer_hand, bet, hide_dealer = TRUE)
  dealer_upcard_val <- dealer_hand[[1]]$value

  x_hand <- bot_play("X", x_hand, dealer_upcard_val)

  can_double <- (chips >= bet) && (length(player_hand) == 2)
  player_busted <- FALSE
  while (TRUE) {
    opts <- c("(H) Lapkérés [Hit]", "(S) Megállás [Stand]")
    if (can_double) opts <- c(opts, "(D) Duplázás [Double Down]")
    act <- read_input(paste0("\nMit lépsz? [", paste(opts, collapse = "/"), "]: "))
    if (is.null(act)) return(FALSE)
    act <- tolower(act)

    if (act %in% c("h", "hit")) {
      can_double <- FALSE
      c <- draw_card()
      player_hand[[length(player_hand) + 1]] <- c
      cat(paste0("\nHúzott lapod: ", c$color, c$rank, c$symbol, RESET, "\n"))
      show_table(x_hand, player_hand, z_hand, dealer_hand, bet, hide_dealer = TRUE)
      if (is_busted(player_hand)) {
        cat(paste0("\n", RED, BOLD, "Besokalltál (Bust)! Pontszám: ", calc_score(player_hand), ". Vesztettél: -$", bet, RESET, "\n"))
        player_busted <- TRUE
        break
      }
      if (calc_score(player_hand) == 21) {
        cat(paste0(GREEN, "Elérted a 21-et! Automatikus megállás.", RESET, "\n"))
        break
      }
    } else if (act %in% c("s", "stand")) {
      break
    } else if (act %in% c("d", "double") && can_double) {
      chips <<- chips - bet
      bet <- bet * 2L
      cat(paste0("\n", YELLOW, "Tét megduplázva! Új téted: $", bet, RESET, "\n"))
      c <- draw_card()
      player_hand[[length(player_hand) + 1]] <- c
      cat(paste0("Húzott lapod: ", c$color, c$rank, c$symbol, RESET, "\n"))
      show_table(x_hand, player_hand, z_hand, dealer_hand, bet, hide_dealer = TRUE)
      if (is_busted(player_hand)) {
        cat(paste0("\n", RED, BOLD, "Besokalltál a duplázás után! Pontszám: ", calc_score(player_hand), ". Vesztettél: -$", bet, RESET, "\n"))
        player_busted <- TRUE
      }
      break
    } else {
      cat(paste0(RED, "Érvénytelen választás!", RESET, "\n"))
    }
  }

  z_hand <- bot_play("Z", z_hand, dealer_upcard_val)

  anyone_alive <- !is_busted(x_hand) || !player_busted || !is_busted(z_hand)
  if (anyone_alive) {
    cat(paste0("\n", CYAN, BOLD, "Az osztó következik...", RESET, "\n"))
    show_table(x_hand, player_hand, z_hand, dealer_hand, bet, hide_dealer = FALSE)
    while (calc_score(dealer_hand) < 17) {
      Sys.sleep(0.6)
      c <- draw_card()
      dealer_hand[[length(dealer_hand) + 1]] <- c
      cat(paste0("Az osztó húz egy lapot: ", c$color, c$rank, c$symbol, RESET, "\n"))
      show_table(x_hand, player_hand, z_hand, dealer_hand, bet, hide_dealer = FALSE)
    }
  } else {
    show_table(x_hand, player_hand, z_hand, dealer_hand, bet, hide_dealer = FALSE)
  }

  d_score <- calc_score(dealer_hand)
  d_bust <- is_busted(dealer_hand)
  d_bj <- is_blackjack(dealer_hand)

  cat(paste0("\n", strrep("═", 25), " ASZTAL EREDMÉNYEK ", strrep("═", 25), "\n"))
  print_seat_result("X (Gép)", x_hand, d_score, d_bust, d_bj, FALSE, bet)
  print_seat_result("Játékos (Te)", player_hand, d_score, d_bust, d_bj, TRUE, bet)
  print_seat_result("Z (Gép)", z_hand, d_score, d_bust, d_bj, FALSE, bet)
  TRUE
}

print_banner()
select_decks()

while (TRUE) {
  if (!play_round()) break
  cat(paste0("\n", BOLD, "Jelenlegi egyenleged: ", GREEN, "$", chips, RESET, "\n"))
  ans <- read_input("\nSzeretnél még egy kört játszani? (i/n) [i]: ")
  if (is.null(ans) || tolower(ans) %in% c("n", "nem", "no", "q")) break
}

cat(paste0("\n", CYAN, "Köszönjük a játékot! Végső egyenleged: $", chips, ". Viszlát!\n", RESET, "\n"))
