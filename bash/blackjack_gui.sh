#!/usr/bin/env bash

# ==============================================================================
# Blackjack (21) - Bash Zenity GUI Implementation
# Casino Multi-Player Table:
# - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
# - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
# - Natural Blackjack 3:2 payout, dealer stands on 17+
# ==============================================================================

set -euo pipefail

NUM_DECKS=1
CHIPS=1000
BET=50
SHOE=()
X_HAND=()
PLAYER_HAND=()
Z_HAND=()
DEALER_HAND=()

SUITS=("♠" "♥" "♦" "♣")
RANKS=("2" "3" "4" "5" "6" "7" "8" "9" "10" "J" "Q" "K" "A")

init_shoe() {
    SHOE=()
    for ((d = 0; d < NUM_DECKS; d++)); do
        for s in "${SUITS[@]}"; do
            for r in "${RANKS[@]}"; do
                SHOE+=("${r}${s}")
            done
        done
    done
    local n=${#SHOE[@]}
    for ((i = n - 1; i > 0; i--)); do
        local j=$((RANDOM % (i + 1)))
        local tmp="${SHOE[i]}"
        SHOE[i]="${SHOE[j]}"
        SHOE[j]="$tmp"
    done
}

draw_to() {
    local -n _target=$1
    local threshold=$((NUM_DECKS * 12))
    if ((threshold < 10)); then threshold=10; fi
    if ((${#SHOE[@]} < threshold)); then
        init_shoe
    fi
    _target+=("${SHOE[0]}")
    SHOE=("${SHOE[@]:1}")
}

get_card_val() {
    local card="$1"
    local rank="${card%[♠♥♦♣]}"
    case "$rank" in
        J|Q|K) echo 10 ;;
        A) echo 11 ;;
        *) echo "$rank" ;;
    esac
}

calc_score() {
    local -a hand=("$@")
    local total=0
    local aces=0
    for card in "${hand[@]}"; do
        local rank="${card%[♠♥♦♣]}"
        local val
        val=$(get_card_val "$card")
        total=$((total + val))
        if [[ "$rank" == "A" ]]; then
            aces=$((aces + 1))
        fi
    done
    while ((total > 21 && aces > 0)); do
        total=$((total - 10))
        aces=$((aces - 1))
    done
    echo "$total"
}

format_hand() {
    local -a hand=("$@")
    local str=""
    for c in "${hand[@]}"; do
        str+="[ $c ] "
    done
    echo "$str"
}

select_deck_dialog() {
    local chosen
    chosen=$(zenity --list --radiolist \
        --title="♠ Blackjack Kaszinó - Pakliválasztás ♦" \
        --text="Válassz pakliméretet a játékhoz:" \
        --column="Kijelölés" --column="Kód" --column="Pakli" \
        TRUE "1" "1 pakli (52 lap - alapértelmezett)" \
        FALSE "4" "4 pakli (208 lapos cipő)" \
        --height=240 --width=400 2>/dev/null || echo "1")
    if [[ "$chosen" == "4" ]]; then
        NUM_DECKS=4
    else
        NUM_DECKS=1
    fi
    init_shoe
}

bet_dialog() {
    if ((CHIPS < 10)); then
        if zenity --question --title="Zseton elfogyott" \
            --text="A zsetonjaid elfogytak!\nSzeretnél újratölteni \$1000-t?" \
            --ok-label="Újratöltés" --cancel-label="Kilépés"; then
            CHIPS=1000
        else
            exit 0
        fi
    fi

    if ((BET > CHIPS)); then
        BET=$CHIPS
    fi

    local chosen_bet
    chosen_bet=$(zenity --list --radiolist \
        --title="♠ Blackjack Kaszinó - Tét Kiválasztása ♦" \
        --text="Pakli: ${NUM_DECKS} pakli ($((NUM_DECKS * 52)) lap)\nEgyenleged: \$$CHIPS\nVálassz tétet a következő körre:" \
        --column="Kijelölés" --column="Tét (\$) " \
        TRUE "$BET" \
        FALSE "10" \
        FALSE "25" \
        FALSE "50" \
        FALSE "100" \
        FALSE "200" \
        FALSE "$CHIPS" \
        --height=340 --width=400 2>/dev/null || true)

    if [[ -z "$chosen_bet" ]]; then
        exit 0
    fi
    BET="$chosen_bet"
}

bot_play() {
    local hand_name=$1
    local dealer_upcard_val=$2
    local -n _bref=$1
    while true; do
        local s
        s=$(calc_score "${_bref[@]}")
        if ((s >= 21)); then break; fi
        local hit=0
        if ((s < 12)); then
            hit=1
        elif ((s <= 16)); then
            ((dealer_upcard_val >= 7)) && hit=1
        else
            break
        fi
        if ((hit == 1)); then
            draw_to "$hand_name"
        else
            break
        fi
    done
}

eval_bot_seat() {
    local count=$1
    local score=$2
    local d_score=$3
    local d_bj=$4
    local bj=0
    ((count == 2 && score == 21)) && bj=1

    if ((score > 21)); then echo "Besokallt ($score) - Vesztett"
    elif ((bj == 1 && d_bj == 1)); then echo "Blackjack Push!"
    elif ((bj == 1)); then echo "★ Blackjack Nyert! ★"
    elif ((d_bj == 1)); then echo "Osztó BJ - Vesztett"
    elif ((d_score > 21 || score > d_score)); then echo "Nyert ($score vs $d_score)"
    elif ((d_score > score)); then echo "Vesztett ($score vs $d_score)"
    else echo "Döntetlen ($score)"
    fi
}

play_round() {
    bet_dialog
    CHIPS=$((CHIPS - BET))

    X_HAND=()
    PLAYER_HAND=()
    Z_HAND=()
    DEALER_HAND=()

    for ((i = 0; i < 2; i++)); do
        draw_to X_HAND
        draw_to PLAYER_HAND
        draw_to Z_HAND
        draw_to DEALER_HAND
    done

    local d_upcard_val
    d_upcard_val=$(get_card_val "${DEALER_HAND[0]}")
    bot_play X_HAND "$d_upcard_val"

    local p_score d_score
    p_score=$(calc_score "${PLAYER_HAND[@]}")
    d_score=$(calc_score "${DEALER_HAND[@]}")

    local can_double=0
    if ((CHIPS >= BET && ${#PLAYER_HAND[@]} == 2)); then
        can_double=1
    fi

    if ((p_score == 21 || d_score == 21)); then
        evaluate_and_show "$d_upcard_val"
        return
    fi

    while true; do
        p_score=$(calc_score "${PLAYER_HAND[@]}")
        if ((p_score >= 21)); then
            break
        fi

        local d_visible="[ ${DEALER_HAND[0]} ] [ ? ] (Látható: ${d_upcard_val} pont)"
        local x_cards x_sc p_cards z_cards z_sc
        x_cards=$(format_hand "${X_HAND[@]}")
        x_sc=$(calc_score "${X_HAND[@]}")
        p_cards=$(format_hand "${PLAYER_HAND[@]}")
        z_cards=$(format_hand "${Z_HAND[@]}")
        z_sc=$(calc_score "${Z_HAND[@]}")

        local options=(TRUE "Hit" "Lapkérés (Hit)" FALSE "Stand" "Megállás (Stand)")
        if ((can_double == 1 && ${#PLAYER_HAND[@]} == 2)); then
            options+=(FALSE "Double" "Duplázás (Double Down - \$$BET)")
        fi

        local action
        action=$(zenity --list --radiolist \
            --title="♠ BLACKJACK - Döntési Kör ♦" \
            --text="<b>Egyenleg:</b> \$$CHIPS  |  <b>Tét:</b> \$$BET  |  <b>Pakli:</b> ${NUM_DECKS}\n\n<b>Osztó keze:</b>\n$d_visible\n\n<b>X (Gép, $x_sc pont):</b> $x_cards\n<b>Te kezed ($p_score pont):</b> $p_cards\n<b>Z (Gép, várakozik - $z_sc pont):</b> $z_cards\n\nMit lépsz?" \
            --column="Kiválasztva" --column="Kód" --column="Művelet" \
            "${options[@]}" \
            --height=460 --width=540 2>/dev/null || echo "Stand")

        can_double=0

        case "$action" in
            "Hit")
                draw_to PLAYER_HAND
                ;;
            "Double")
                CHIPS=$((CHIPS - BET))
                BET=$((BET * 2))
                draw_to PLAYER_HAND
                break
                ;;
            *)
                break
                ;;
        esac
    done

    evaluate_and_show "$d_upcard_val"
}

evaluate_and_show() {
    local d_upcard_val=$1
    bot_play Z_HAND "$d_upcard_val"

    local x_score p_score z_score
    x_score=$(calc_score "${X_HAND[@]}")
    p_score=$(calc_score "${PLAYER_HAND[@]}")
    z_score=$(calc_score "${Z_HAND[@]}")

    if ((x_score <= 21 || p_score <= 21 || z_score <= 21)); then
        while (($(calc_score "${DEALER_HAND[@]}") < 17)); do
            draw_to DEALER_HAND
        done
    fi

    local d_score
    d_score=$(calc_score "${DEALER_HAND[@]}")
    local p_bj=0 d_bj=0
    ((${#PLAYER_HAND[@]} == 2 && p_score == 21)) && p_bj=1
    ((${#DEALER_HAND[@]} == 2 && d_score == 21)) && d_bj=1

    local x_res z_res
    x_res=$(eval_bot_seat "${#X_HAND[@]}" "$x_score" "$d_score" "$d_bj")
    z_res=$(eval_bot_seat "${#Z_HAND[@]}" "$z_score" "$d_score" "$d_bj")

    local title="♠ Kör vége ♦"
    local result_msg=""

    if ((p_score > 21)); then
        result_msg="BESOKALLTÁL ($p_score pont)!\nVesztettél: -\$$BET."
    elif ((p_bj == 1 && d_bj == 1)); then
        result_msg="Mindkét félnek Blackjackje van! Döntetlen (Push)!\nTét visszajár."
        CHIPS=$((CHIPS + BET))
    elif ((p_bj == 1)); then
        local profit=$((BET * 3 / 2))
        result_msg="★ BLACKJACK! ★\nNyertél: +\$$profit!"
        CHIPS=$((CHIPS + BET + profit))
    elif ((d_bj == 1)); then
        result_msg="Az osztónak Blackjackje van!\nVesztettél: -\$$BET."
    elif ((d_score > 21)); then
        result_msg="Az osztó besokallt ($d_score pont)!\nNyertél: +\$$BET!"
        CHIPS=$((CHIPS + BET * 2))
    elif ((p_score > d_score)); then
        result_msg="NYERTÉL ($p_score vs $d_score pont)!\nNyeremény: +\$$BET!"
        CHIPS=$((CHIPS + BET * 2))
    elif ((d_score > p_score)); then
        result_msg="Az osztó nyert ($d_score vs $p_score pont)!\nVesztettél: -\$$BET."
    else
        result_msg="Döntetlen (Push, $p_score egyenlő)!\nTét visszajár."
        CHIPS=$((CHIPS + BET))
    fi

    local d_cards x_cards p_cards z_cards
    d_cards=$(format_hand "${DEALER_HAND[@]}")
    x_cards=$(format_hand "${X_HAND[@]}")
    p_cards=$(format_hand "${PLAYER_HAND[@]}")
    z_cards=$(format_hand "${Z_HAND[@]}")

    zenity --info --title="$title" \
        --text="<b>$result_msg</b>\n\n--------------------------------------------\n<b>Osztó keze ($d_score pont):</b> $d_cards\n\n<b>X (Gép - $x_score pont):</b> $x_cards\n→ $x_res\n\n<b>Játékos (Te - $p_score pont):</b> $p_cards\n\n<b>Z (Gép - $z_score pont):</b> $z_cards\n→ $z_res\n--------------------------------------------\n<b>Új egyenleged:</b> \$$CHIPS" \
        --width=520 2>/dev/null || true
}

select_deck_dialog
while true; do
    play_round
    if ! zenity --question --title="Új kör?" --text="Szeretnél játszani még egy kört?\nJelenlegi egyenleg: \$$CHIPS" \
        --ok-label="Új kör" --cancel-label="Kilépés" 2>/dev/null; then
        break
    fi
done

zenity --info --title="Köszönjük a játékot!" --text="Köszönjük a játékot!\nVégleges egyenleg: \$$CHIPS" 2>/dev/null || true
