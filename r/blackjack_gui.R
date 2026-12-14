#!/usr/bin/env Rscript

# ==============================================================================
# Blackjack (21) - R TclTk GUI Implementation
# Casino Multi-Player Table:
# - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
# - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
# - Native Tcl/Tk Canvas & GUI controls
# ==============================================================================

suppressPackageStartupMessages(library(tcltk))

SUITS <- c("Spades", "Hearts", "Diamonds", "Clubs")
RANKS <- c("2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A")

get_card_symbol <- function(suit) {
  if (suit == "Hearts") return("♥")
  if (suit == "Diamonds") return("♦")
  if (suit == "Clubs") return("♣")
  return("♠")
}

get_card_value <- function(rank) {
  if (rank %in% c("J", "Q", "K")) return(10)
  if (rank == "A") return(11)
  return(as.integer(rank))
}

create_card <- function(rank, suit) {
  list(
    rank = rank,
    suit = suit,
    value = get_card_value(rank),
    symbol = get_card_symbol(suit),
    is_red = (suit %in% c("Hearts", "Diamonds"))
  )
}

init_shoe <- function(num_decks) {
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
  sample(cards)
}

calc_score <- function(hand) {
  if (length(hand) == 0) return(0)
  vals <- sapply(hand, function(c) c$value)
  total <- sum(vals)
  aces <- sum(sapply(hand, function(c) c$rank == "A"))
  while (total > 21 && aces > 0) {
    total <- total - 10
    aces <- aces - 1
  }
  total
}

is_blackjack <- function(hand) {
  length(hand) == 2 && calc_score(hand) == 21
}

num_decks <- 1
shoe <- init_shoe(1)
chips <- 1000
current_bet <- 50
x_hand <- list()
player_hand <- list()
z_hand <- list()
dealer_hand <- list()
in_round <- FALSE
hide_dealer <- TRUE
x_status <- ""
player_status <- ""
z_status <- ""

draw_card <- function() {
  threshold <- max(10, num_decks * 12)
  if (length(shoe) < threshold) {
    shoe <<- init_shoe(num_decks)
  }
  card <- shoe[[1]]
  shoe <<- shoe[-1]
  card
}

tt <- tktoplevel(bg = "#072e1a")
tkwm.title(tt, "♠ ♥ Blackjack Casino (21) ♦ ♣")
tkwm.geometry(tt, "980x740")

header_frame <- tkframe(tt, bg = "#072e1a")
tkpack(header_frame, fill = "x", pady = c(10, 4))
tkpack(tklabel(
  header_frame, text = "♠ BLACKJACK CASINO ♦",
  font = "Helvetica 18 bold", fg = "#f3e5ab", bg = "#072e1a"
))

sub_var <- tclVar("Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • 1 pakli (52 lap)")
tkpack(tklabel(header_frame, textvariable = sub_var, font = "Helvetica 10", fg = "#a3c9a8", bg = "#072e1a"))

deck_frame <- tkframe(header_frame, bg = "#072e1a")
tkpack(deck_frame, pady = 4)

canvas <- tkcanvas(
  tt, width = 920, height = 400, bg = "#0d4a2b",
  highlightthickness = 2, highlightbackground = "#d4af37"
)
tkpack(canvas, fill = "both", expand = TRUE, padx = 20, pady = 6)

banner_var <- tclVar("Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!")
tkpack(tklabel(tt, textvariable = banner_var, font = "Helvetica 12 bold", fg = "#ffffff", bg = "#072e1a"), pady = 4)

status_frame <- tkframe(tt, bg = "#072e1a")
tkpack(status_frame, fill = "x", padx = 30, pady = 4)

chips_var <- tclVar(paste0("Zseton: $", chips))
tkpack(tklabel(status_frame, textvariable = chips_var, font = "Helvetica 13 bold", fg = "#81c784", bg = "#072e1a"), side = "left")

bet_var <- tclVar(paste0("Tét: $", current_bet))
tkpack(tklabel(status_frame, textvariable = bet_var, font = "Helvetica 13 bold", fg = "#f3e5ab", bg = "#072e1a"), side = "right")

ctrl_container <- tkframe(tt, bg = "#072e1a")
tkpack(ctrl_container, fill = "x", pady = c(4, 14))

bet_frame <- tkframe(ctrl_container, bg = "#072e1a")
action_frame <- tkframe(ctrl_container, bg = "#072e1a")
tkpack(bet_frame, side = "top")

set_decks <- function(d) {
  if (in_round) return()
  num_decks <<- d
  shoe <<- init_shoe(d)
  tclvalue(banner_var) <- paste0("Pakliméret beállítva: ", d, " pakli (", d * 52, " lap).")
  update_status()
}

btn_deck1 <- tkbutton(deck_frame, text = "1 pakli (52 lap)", command = function() set_decks(1), font = "Helvetica 9 bold", bg = "#d4af37", fg = "black")
btn_deck4 <- tkbutton(deck_frame, text = "4 pakli (208 lap)", command = function() set_decks(4), font = "Helvetica 9 bold", bg = "#1b4d32", fg = "white")
tkpack(btn_deck1, side = "left", padx = 5)
tkpack(btn_deck4, side = "left", padx = 5)

update_status <- function() {
  tclvalue(chips_var) <- paste0("Zseton: $", chips)
  tclvalue(bet_var) <- paste0("Tét: $", current_bet)
  tclvalue(sub_var) <- paste0("Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • ", num_decks, " pakli (", num_decks * 52, " lap)")
  tkconfigure(btn_deck1, bg = if (num_decks == 1) "#d4af37" else "#1b4d32", fg = if (num_decks == 1) "black" else "white", state = if (in_round) "disabled" else "normal")
  tkconfigure(btn_deck4, bg = if (num_decks == 4) "#d4af37" else "#1b4d32", fg = if (num_decks == 4) "black" else "white", state = if (in_round) "disabled" else "normal")
}

render_card <- function(x, y, card, is_hidden = FALSE) {
  w <- 68; h <- 98
  tkcreate(canvas, "rectangle", x + 2, y + 2, x + w + 2, y + h + 2, fill = "#051c10", outline = "")
  if (is_hidden) {
    tkcreate(canvas, "rectangle", x, y, x + w, y + h, fill = "#1a253a", outline = "#ffffff", width = 2)
    tkcreate(canvas, "text", x + w / 2, y + h / 2, text = "♠", font = "Helvetica 24", fill = "#4a607a")
    return()
  }
  tkcreate(canvas, "rectangle", x, y, x + w, y + h, fill = "#ffffff", outline = "#b0bec5", width = 1)
  col <- if (card$is_red) "#d32f2f" else "#212121"
  tkcreate(canvas, "text", x + 7, y + 13, text = paste0(card$rank, card$symbol), font = "Helvetica 9 bold", fill = col, anchor = "w")
  tkcreate(canvas, "text", x + w / 2, y + h / 2, text = card$symbol, font = "Helvetica 24", fill = col)
  tkcreate(canvas, "text", x + w - 7, y + h - 13, text = card$rank, font = "Helvetica 9 bold", fill = col, anchor = "e")
}

draw_seat_box <- function(bx, by, bw, bh, is_gold, title, hand, status) {
  tkcreate(
    canvas, "rectangle", bx, by, bx + bw, by + bh,
    fill = if (is_gold) "#145834" else "#0a3a21",
    outline = if (is_gold) "#d4af37" else "#2e593f",
    width = if (is_gold) 2 else 1
  )
  tkcreate(canvas, "text", bx + 12, by + 18, text = paste0(title, ": ", calc_score(hand), " pont"), font = "Helvetica 11 bold", fill = "#f3e5ab", anchor = "w")
  step <- if (length(hand) > 3) 40 else 54
  if (length(hand) > 0) {
    for (i in seq_along(hand)) {
      render_card(bx + 12 + (i - 1) * step, by + 34, hand[[i]], FALSE)
    }
  }
  if (status != "") {
    tkcreate(canvas, "text", bx + 12, by + bh - 14, text = status, font = "Helvetica 10 bold", fill = "#81d4fa", anchor = "w")
  }
}

render_table <- function() {
  tkdelete(canvas, "all")
  d_score_str <- "?"
  if (!hide_dealer && length(dealer_hand) > 0) {
    d_score_str <- as.character(calc_score(dealer_hand))
  } else if (length(dealer_hand) > 0) {
    d_score_str <- as.character(dealer_hand[[1]]$value)
  }

  tkcreate(canvas, "text", 30, 24, text = paste0("Osztó keze (", d_score_str, " pont):"), font = "Helvetica 12 bold", fill = "#f3e5ab", anchor = "w")
  if (length(dealer_hand) > 0) {
    for (i in seq_along(dealer_hand)) {
      render_card(30 + (i - 1) * 78, 38, dealer_hand[[i]], (i == 2 && hide_dealer))
    }
  }

  col_w <- 285
  seat_y <- 160
  seat_h <- 220
  draw_seat_box(16, seat_y, col_w, seat_h, FALSE, "X (Gép)", x_hand, x_status)
  draw_seat_box(16 + col_w + 14, seat_y, col_w, seat_h, TRUE, "Játékos (Te)", player_hand, player_status)
  draw_seat_box(16 + (col_w + 14) * 2, seat_y, col_w, seat_h, FALSE, "Z (Gép)", z_hand, z_status)
}

bot_play <- function(hand, dealer_upcard_val) {
  while (calc_score(hand) < 21) {
    s <- calc_score(hand)
    hit <- if (s < 12) TRUE else if (s <= 16) dealer_upcard_val >= 7 else FALSE
    if (hit) hand[[length(hand) + 1]] <- draw_card() else break
  }
  hand
}

eval_bot_seat <- function(hand, d_score, d_bust, d_bj) {
  s <- calc_score(hand)
  bj <- is_blackjack(hand)
  if (s > 21) return(paste0("Besokallt (", s, ") - Vesztett"))
  if (bj && d_bj) return("Blackjack Push!")
  if (bj) return("★ Blackjack Nyert! ★")
  if (d_bj) return("Osztó BJ - Vesztett")
  if (d_bust || s > d_score) return(paste0("Nyert (", s, " vs ", d_score, ")"))
  if (d_score > s) return(paste0("Vesztett (", s, " vs ", d_score, ")"))
  paste0("Döntetlen (", s, ")")
}

adjust_bet <- function(delta) {
  if (in_round) return()
  next_bet <- max(10, current_bet + delta)
  if (next_bet > chips) next_bet <- max(10, chips)
  current_bet <<- next_bet
  update_status()
}

end_round <- function() {
  in_round <<- FALSE
  hide_dealer <<- FALSE

  z_hand <<- bot_play(z_hand, dealer_hand[[1]]$value)

  p_score <- calc_score(player_hand)
  if (calc_score(x_hand) <= 21 || p_score <= 21 || calc_score(z_hand) <= 21) {
    while (calc_score(dealer_hand) < 17) {
      dealer_hand[[length(dealer_hand) + 1]] <<- draw_card()
    }
  }

  d_score <- calc_score(dealer_hand)
  d_bust <- d_score > 21
  d_bj <- is_blackjack(dealer_hand)

  x_status <<- eval_bot_seat(x_hand, d_score, d_bust, d_bj)
  z_status <<- eval_bot_seat(z_hand, d_score, d_bust, d_bj)

  p_bj <- is_blackjack(player_hand)
  if (p_score > 21) {
    tclvalue(banner_var) <- paste0("Besokalltál (", p_score, ")! Vesztettél: -$", current_bet, ".")
    player_status <<- paste0("Besokallt (", p_score, ") - Vesztett")
  } else if (p_bj && d_bj) {
    tclvalue(banner_var) <- "Mindkét félnek Blackjackje van! Döntetlen (Push)!"
    chips <<- chips + current_bet
    player_status <<- "Blackjack Push"
  } else if (p_bj) {
    profit <- floor(current_bet * 1.5)
    tclvalue(banner_var) <- paste0("★ BLACKJACK! ★ Nyertél: +$", profit, "!")
    chips <<- chips + current_bet + profit
    player_status <<- "★ BLACKJACK Nyert (3:2) ★"
  } else if (d_bj) {
    tclvalue(banner_var) <- paste0("Az osztónak Blackjackje van! Vesztettél: -$", current_bet, ".")
    player_status <<- "Osztó BJ - Vesztett"
  } else if (d_bust) {
    tclvalue(banner_var) <- paste0("Az osztó besokallt (", d_score, ")! Nyertél: +$", current_bet, "!")
    chips <<- chips + current_bet * 2
    player_status <<- "Nyert! Osztó besokallt"
  } else if (p_score > d_score) {
    tclvalue(banner_var) <- paste0("Nyertél (", p_score, " vs ", d_score, ")! Nyeremény: +$", current_bet, "!")
    chips <<- chips + current_bet * 2
    player_status <<- paste0("Nyert (", p_score, " vs ", d_score, ")")
  } else if (d_score > p_score) {
    tclvalue(banner_var) <- paste0("Az osztó nyert (", d_score, " vs ", p_score, ")! Vesztettél: -$", current_bet, ".")
    player_status <<- paste0("Vesztett (", p_score, " vs ", d_score, ")")
  } else {
    tclvalue(banner_var) <- paste0("Döntetlen (Push, ", p_score, " pont)! Tét visszajár.")
    chips <<- chips + current_bet
    player_status <<- paste0("Döntetlen Push (", p_score, ")")
  }

  update_status()
  render_table()
  tkpack.forget(action_frame)
  tkpack(bet_frame, side = "top")
}

player_hit <- function() {
  if (!in_round) return()
  player_hand[[length(player_hand) + 1]] <<- draw_card()
  tkconfigure(btn_double, state = "disabled")
  render_table()
  if (calc_score(player_hand) >= 21) end_round()
}

player_stand <- function() {
  if (!in_round) return()
  end_round()
}

player_double <- function() {
  if (!in_round || length(player_hand) != 2 || chips < current_bet) return()
  chips <<- chips - current_bet
  current_bet <<- current_bet * 2
  update_status()
  player_hand[[length(player_hand) + 1]] <<- draw_card()
  render_table()
  end_round()
}

start_round <- function() {
  if (chips < 10) {
    res <- tkmessageBox(type = "yesno", message = "A zsetonjaid elfogytak! Újratöltesz $1000-t?", title = "Zseton újratöltés")
    if (tclvalue(res) == "yes") chips <<- 1000 else { tkdestroy(tt); return() }
  }

  if (current_bet > chips) current_bet <<- chips
  chips <<- chips - current_bet

  in_round <<- TRUE
  hide_dealer <<- TRUE
  x_hand <<- list(draw_card(), draw_card())
  player_hand <<- list(draw_card(), draw_card())
  z_hand <<- list(draw_card(), draw_card())
  dealer_hand <<- list(draw_card(), draw_card())

  x_hand <<- bot_play(x_hand, dealer_hand[[1]]$value)
  x_sc <- calc_score(x_hand)
  x_status <<- if (x_sc > 21) paste0("Besokallt (", x_sc, ")") else paste0("Megállt (", x_sc, ")")
  player_status <<- "Te lépsz!"
  z_status <<- "Várakozik..."

  update_status()
  tkpack.forget(bet_frame)
  tkpack(action_frame, side = "top")
  tkconfigure(btn_double, state = if (chips >= current_bet) "normal" else "disabled")
  tclvalue(banner_var) <- "Te következel! Hit, Stand vagy Double?"
  render_table()

  if (is_blackjack(player_hand) || is_blackjack(dealer_hand)) {
    end_round()
  }
}

tkpack(tkbutton(bet_frame, text = "-25", width = 5, command = function() adjust_bet(-25), bg = "#37474f", fg = "white"), side = "left", padx = 4)
tkpack(tkbutton(bet_frame, text = "+25", width = 5, command = function() adjust_bet(25), bg = "#37474f", fg = "white"), side = "left", padx = 4)
tkpack(tkbutton(bet_frame, text = "+100", width = 5, command = function() adjust_bet(100), bg = "#37474f", fg = "white"), side = "left", padx = 4)
tkpack(tkbutton(bet_frame, text = "OSZTÁS", width = 12, command = start_round, bg = "#d4af37", fg = "black", font = "Helvetica 11 bold"), side = "left", padx = 12)

tkpack(tkbutton(action_frame, text = "Lapkérés (Hit)", width = 16, command = player_hit, bg = "#2e7d32", fg = "white", font = "Helvetica 10 bold"), side = "left", padx = 6)
tkpack(tkbutton(action_frame, text = "Megállás (Stand)", width = 16, command = player_stand, bg = "#c62828", fg = "white", font = "Helvetica 10 bold"), side = "left", padx = 6)
btn_double <- tkbutton(action_frame, text = "Duplázás (Double)", width = 16, command = player_double, bg = "#0277bd", fg = "white", font = "Helvetica 10 bold")
tkpack(btn_double, side = "left", padx = 6)

update_status()
render_table()
tkwait.window(tt)
