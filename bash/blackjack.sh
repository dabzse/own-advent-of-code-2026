#!/usr/bin/env bash

# Blackjack (21) - Pure Bash CLI Implementation
# Casino Multi-Player Table:
# - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
# - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
# - Blackjack pays 3:2, Dealer stands on 17+

set -u

RESET="\033[0m"
BOLD="\033[1m"
DIM="\033[2m"
RED="\033[31m"
GREEN="\033[32m"
YELLOW="\033[33m"
CYAN="\033[36m"
WHITE="\033[37m"
GRAY="\033[90m"

SUITS=("Spades" "Hearts" "Diamonds" "Clubs")
RANKS=("2" "3" "4" "5" "6" "7" "8" "9" "10" "J" "Q" "K" "A")

declare -a DECK=()
declare -a X_HAND=()
declare -a PLAYER_HAND=()
declare -a Z_HAND=()
declare -a DEALER_HAND=()

NUM_DECKS=1
CHIPS=1000
CURRENT_BET=0
DRAWN_CARD=""

get_symbol() {
    case "$1" in
        Spades)   echo "♠" ;;
        Hearts)   echo "♥" ;;
        Diamonds) echo "♦" ;;
        Clubs)    echo "♣" ;;
        *)        echo "?" ;;
    esac
}

get_color() {
    case "$1" in
        Hearts|Diamonds) echo "$RED" ;;
        *)               echo "$WHITE" ;;
    esac
}

get_card_value() {
    local r="$1"
    case "$r" in
        J|Q|K) echo 10 ;;
        A)     echo 11 ;;
        *)     echo "$r" ;;
    esac
}

init_deck() {
    DECK=()
    for ((d=0; d<NUM_DECKS; d++)); do
        for s in "${SUITS[@]}"; do
            for r in "${RANKS[@]}"; do
                DECK+=("${r}:${s}")
            done
        done
    done

    local n=${#DECK[@]}
    for ((i=n-1; i>0; i--)); do
        local j=$(( RANDOM % (i + 1) ))
        local tmp="${DECK[i]}"
        DECK[i]="${DECK[j]}"
        DECK[j]="$tmp"
    done
}

draw_card() {
    local threshold=$((NUM_DECKS * 12))
    if ((threshold < 10)); then threshold=10; fi
    if ((${#DECK[@]} < threshold)); then
        init_deck
    fi
    DRAWN_CARD="${DECK[-1]}"
    unset 'DECK[-1]'
}

calc_score() {
    local -n _arr_ref=$1
    local total=0
    local aces=0

    for c in "${_arr_ref[@]}"; do
        local r="${c%%:*}"
        local val
        val=$(get_card_value "$r")
        total=$((total + val))
        if [[ "$r" == "A" ]]; then
            aces=$((aces + 1))
        fi
    done

    while (( total > 21 && aces > 0 )); do
        total=$((total - 10))
        aces=$((aces - 1))
    done

    echo "$total"
}

is_blackjack() {
    local -n _h_ref=$1
    if ((${#_h_ref[@]} == 2)); then
        local score
        score=$(calc_score "$1")
        if ((score == 21)); then
            return 0
        fi
    fi
    return 1
}

render_cards() {
    local -n _c_ref=$1
    local hide_second=$2

    local l0="" l1="" l2="" l3="" l4=""
    local idx=0

    for c in "${_c_ref[@]}"; do
        if (( idx == 1 && hide_second == 1 )); then
            l0+="${GRAY}┌─────┐${RESET} "
            l1+="${GRAY}│░░░░░│${RESET} "
            l2+="${GRAY}│░ ? ░│${RESET} "
            l3+="${GRAY}│░░░░░│${RESET} "
            l4+="${GRAY}└─────┘${RESET} "
        else
            local r="${c%%:*}"
            local s="${c##*:}"
            local sym col r_left r_right
            sym=$(get_symbol "$s")
            col=$(get_color "$s")

            if ((${#r} == 1)); then
                r_left="${r} "
                r_right=" ${r}"
            else
                r_left="${r}"
                r_right="${r}"
            fi

            l0+="${WHITE}┌─────┐${RESET} "
            l1+="${WHITE}│${col}${r_left}   ${WHITE}│${RESET} "
            l2+="${WHITE}│  ${col}${sym}${WHITE}  │${RESET} "
            l3+="${WHITE}│   ${col}${r_right}${WHITE}│${RESET} "
            l4+="${WHITE}└─────┘${RESET} "
        fi
        idx=$((idx + 1))
    done

    echo -e "$l0"
    echo -e "$l1"
    echo -e "$l2"
    echo -e "$l3"
    echo -e "$l4"
}

print_banner() {
    echo -e "${CYAN}${BOLD}"
    echo "╔═════════════════════════════════════════════════════════════╗"
    echo "║                     ♠ ♥ BLACKJACK ♦ ♣                       ║"
    echo "║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║"
    echo "║               Blackjack kifizetés aránya: 3:2               ║"
    echo "╚═════════════════════════════════════════════════════════════╝"
    echo -e "${RESET}"
}

select_decks() {
    read -r -p "Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: " raw || raw="1"
    raw="${raw// /}"
    if [[ "$raw" == "4" ]]; then
        NUM_DECKS=4
    else
        NUM_DECKS=1
    fi
    init_deck
    echo -e "${GREEN}Kiválasztva: ${NUM_DECKS} pakli ($((NUM_DECKS * 52)) lap).${RESET}"
}

show_table() {
    local hide_dealer=$1
    local sep="═════════════════════════════════════════════════════════════════"
    local line="-----------------------------------------------------------------"
    echo ""
    echo "$sep"
    if (( hide_dealer == 1 )); then
        echo -e "${BOLD}Osztó (Dealer) keze:${RESET} [1 rejtett lap]"
        render_cards DEALER_HAND 1
        if ((${#DEALER_HAND[@]} >= 1)); then
            local vis="${DEALER_HAND[0]}"
            local vr="${vis%%:*}"
            local vs="${vis##*:}"
            echo -e "${DIM}Látható lap: ${vr}$(get_symbol "$vs") ($(get_card_value "$vr") pont)${RESET}"
        fi
    else
        echo -e "${BOLD}Osztó (Dealer) keze:${RESET} ${YELLOW}$(calc_score DEALER_HAND) pont${RESET}"
        render_cards DEALER_HAND 0
    fi

    echo "$line"
    echo -e "${BOLD}X (Gép):${RESET} ${YELLOW}$(calc_score X_HAND) pont${RESET}"
    render_cards X_HAND 0

    echo "$line"
    echo -e "${BOLD}Játékos (Te) keze:${RESET} ${YELLOW}$(calc_score PLAYER_HAND) pont${RESET}  |  ${GREEN}Tét: \$${CURRENT_BET}${RESET}"
    render_cards PLAYER_HAND 0

    echo "$line"
    echo -e "${BOLD}Z (Gép):${RESET} ${YELLOW}$(calc_score Z_HAND) pont${RESET}"
    render_cards Z_HAND 0
    echo "$sep"
}

place_bet() {
    echo -e "\n${BOLD}Egyenleged (Chips): ${GREEN}\$${CHIPS}${RESET}"
    while true; do
        local raw
        if ! read -r -p "Add meg a téted (10 - $CHIPS, vagy 'q' kilépéshez) [alapértelmezett: 50]: " raw; then
            return 1
        fi
        raw="${raw// /}"
        if [[ "${raw,,}" == "q" ]]; then
            return 1
        fi
        if [[ -z "$raw" ]]; then
            CURRENT_BET=$(( CHIPS < 50 ? CHIPS : 50 ))
            CHIPS=$((CHIPS - CURRENT_BET))
            return 0
        fi
        if ! [[ "$raw" =~ ^[0-9]+$ ]]; then
            echo -e "${RED}Kérlek érvényes egész számot adj meg!${RESET}"
            continue
        fi
        local bet=$raw
        if ((bet < 10)); then
            echo -e "${RED}A minimális tét \$10!${RESET}"
        elif ((bet > CHIPS)); then
            echo -e "${RED}Nincs elegendő zsetonod! Maximális tét: \$${CHIPS}${RESET}"
        else
            CURRENT_BET=$bet
            CHIPS=$((CHIPS - bet))
            return 0
        fi
    done
}

bot_play() {
    local name=$1
    local -n _hand_ref=$2
    local dealer_upcard_val=$3

    echo -e "\n${YELLOW}--- ${name} (Gép) köre ---${RESET}"
    while true; do
        local score
        score=$(calc_score "$2")
        if ((score >= 21)); then break; fi
        local hit=0
        if ((score < 12)); then
            hit=1
        elif ((score <= 16)); then
            ((dealer_upcard_val >= 7)) && hit=1
        else
            break
        fi

        if ((hit == 1)); then
            sleep 0.5
            draw_card
            _hand_ref+=("$DRAWN_CARD")
            local r="${DRAWN_CARD%%:*}"
            local s="${DRAWN_CARD##*:}"
            echo -e "${name} lapot húz: $(get_color "$s")${r}$(get_symbol "$s")${RESET} (Összesen: $(calc_score "$2") pont)"
        else
            break
        fi
    done

    local final_sc
    final_sc=$(calc_score "$2")
    if ((final_sc > 21)); then
        echo -e "${RED}${name} besokallt (${final_sc} pont)!${RESET}"
    else
        echo -e "${DIM}${name} megáll (${final_sc} pontnál).${RESET}"
    fi
}

print_seat_result() {
    local name=$1
    local hand_name=$2
    local d_score=$3
    local d_bust=$4
    local d_bj=$5
    local is_human=$6

    local score
    score=$(calc_score "$hand_name")
    local bj=0
    if is_blackjack "$hand_name"; then bj=1; fi

    if ((score > 21)); then
        echo -e "${name}: ${RED}Besokallt (${score} pont) - Vesztett${RESET}"
        return
    fi

    if ((bj == 1 && d_bj == 1)); then
        echo -e "${name}: ${YELLOW}Mindkét félnek Blackjackje van! Döntetlen (Push)!${RESET}"
        ((is_human == 1)) && CHIPS=$((CHIPS + CURRENT_BET))
    elif ((bj == 1)); then
        local profit=$((CURRENT_BET * 3 / 2))
        echo -e "${name}: ${GREEN}${BOLD}★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!${RESET}"
        ((is_human == 1)) && CHIPS=$((CHIPS + CURRENT_BET + profit))
    elif ((d_bj == 1)); then
        echo -e "${name}: ${RED}Az osztónak Blackjackje van - Vesztett.${RESET}"
    elif ((d_bust == 1)); then
        echo -e "${name}: ${GREEN}Nyert! Az osztó besokallt (${score} vs ${d_score}).${RESET}"
        ((is_human == 1)) && CHIPS=$((CHIPS + CURRENT_BET * 2))
    elif ((score > d_score)); then
        echo -e "${name}: ${GREEN}Nyert! (${score} vs ${d_score}).${RESET}"
        ((is_human == 1)) && CHIPS=$((CHIPS + CURRENT_BET * 2))
    elif ((d_score > score)); then
        echo -e "${name}: ${RED}Vesztett (${score} vs ${d_score}).${RESET}"
    else
        echo -e "${name}: ${YELLOW}Döntetlen (Push, ${score} pont egyenlő).${RESET}"
        ((is_human == 1)) && CHIPS=$((CHIPS + CURRENT_BET))
    fi
}

play_round() {
    if ((CHIPS < 10)); then
        echo -e "\n${RED}${BOLD}Elfogyott a zsetonod!${RESET}"
        local rebuy
        if ! read -r -p "Szeretnél újratölteni \$1000-t? (i/n) [i]: " rebuy; then
            return 1
        fi
        rebuy="${rebuy,,}"
        if [[ -z "$rebuy" || "$rebuy" == "i" || "$rebuy" == "y" || "$rebuy" == "igen" || "$rebuy" == "yes" ]]; then
            CHIPS=1000
            echo -e "${GREEN}Egyenleg feltöltve: \$1000!${RESET}"
        else
            return 1
        fi
    fi

    if ! place_bet; then
        return 1
    fi

    X_HAND=()
    PLAYER_HAND=()
    Z_HAND=()
    DEALER_HAND=()

    for ((i=0; i<2; i++)); do
        draw_card; X_HAND+=("$DRAWN_CARD")
        draw_card; PLAYER_HAND+=("$DRAWN_CARD")
        draw_card; Z_HAND+=("$DRAWN_CARD")
        draw_card; DEALER_HAND+=("$DRAWN_CARD")
    done

    show_table 1
    local dealer_upcard_rank="${DEALER_HAND[0]%%:*}"
    local dealer_upcard_val
    dealer_upcard_val=$(get_card_value "$dealer_upcard_rank")

    bot_play "X" X_HAND "$dealer_upcard_val"

    local can_double=0
    if ((CHIPS >= CURRENT_BET && ${#PLAYER_HAND[@]} == 2)); then can_double=1; fi
    local player_busted=0

    while true; do
        local opts="(H) Lapkérés [Hit]/(S) Megállás [Stand]"
        if ((can_double == 1)); then opts+="/(D) Duplázás [Double Down]"; fi
        local action
        if ! read -r -p $'\n'"Mit lépsz? [$opts]: " action; then
            return 1
        fi
        action="${action,,}"

        if [[ "$action" == "h" || "$action" == "hit" ]]; then
            can_double=0
            draw_card
            PLAYER_HAND+=("$DRAWN_CARD")
            local r="${DRAWN_CARD%%:*}"
            local s="${DRAWN_CARD##*:}"
            echo -e "\nHúzott lapod: $(get_color "$s")${r}$(get_symbol "$s")${RESET}"
            show_table 1
            local sc
            sc=$(calc_score PLAYER_HAND)
            if ((sc > 21)); then
                echo -e "\n${RED}${BOLD}Besokalltál (Bust)! Pontszám: ${sc}. Vesztettél: -\$${CURRENT_BET}${RESET}"
                player_busted=1
                break
            elif ((sc == 21)); then
                echo -e "${GREEN}Elérted a 21-et! Automatikus megállás.${RESET}"
                break
            fi
        elif [[ "$action" == "s" || "$action" == "stand" ]]; then
            break
        elif [[ ("$action" == "d" || "$action" == "double") && $can_double -eq 1 ]]; then
            CHIPS=$((CHIPS - CURRENT_BET))
            CURRENT_BET=$((CURRENT_BET * 2))
            echo -e "\n${YELLOW}Tét megduplázva! Új téted: \$${CURRENT_BET}${RESET}"
            draw_card
            PLAYER_HAND+=("$DRAWN_CARD")
            local r="${DRAWN_CARD%%:*}"
            local s="${DRAWN_CARD##*:}"
            echo -e "Húzott lapod: $(get_color "$s")${r}$(get_symbol "$s")${RESET}"
            show_table 1
            local sc
            sc=$(calc_score PLAYER_HAND)
            if ((sc > 21)); then
                echo -e "\n${RED}${BOLD}Besokalltál a duplázás után! Pontszám: ${sc}. Vesztettél: -\$${CURRENT_BET}${RESET}"
                player_busted=1
            fi
            break
        else
            echo -e "${RED}Érvénytelen választás!${RESET}"
        fi
    done

    bot_play "Z" Z_HAND "$dealer_upcard_val"

    local x_sc z_sc
    x_sc=$(calc_score X_HAND)
    z_sc=$(calc_score Z_HAND)

    if ((x_sc <= 21 || player_busted == 0 || z_sc <= 21)); then
        echo -e "\n${CYAN}${BOLD}Az osztó következik...${RESET}"
        show_table 0
        while (($(calc_score DEALER_HAND) < 17)); do
            sleep 0.6
            draw_card
            DEALER_HAND+=("$DRAWN_CARD")
            local r="${DRAWN_CARD%%:*}"
            local s="${DRAWN_CARD##*:}"
            echo -e "Az osztó húz egy lapot: $(get_color "$s")${r}$(get_symbol "$s")${RESET}"
            show_table 0
        done
    else
        show_table 0
    fi

    local d_score d_bust=0 d_bj=0
    d_score=$(calc_score DEALER_HAND)
    ((d_score > 21)) && d_bust=1
    if is_blackjack DEALER_HAND; then d_bj=1; fi

    echo -e "\n═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════"
    print_seat_result "X (Gép)" X_HAND "$d_score" "$d_bust" "$d_bj" 0
    print_seat_result "Játékos (Te)" PLAYER_HAND "$d_score" "$d_bust" "$d_bj" 1
    print_seat_result "Z (Gép)" Z_HAND "$d_score" "$d_bust" "$d_bj" 0
    return 0
}

print_banner
select_decks

while true; do
    if ! play_round; then
        break
    fi
    echo -e "\n${BOLD}Jelenlegi egyenleged: ${GREEN}\$${CHIPS}${RESET}"
    if ! read -r -p $'\n'"Szeretnél még egy kört játszani? (i/n) [i]: " ans; then
        break
    fi
    ans="${ans,,}"
    if [[ "$ans" == "n" || "$ans" == "nem" || "$ans" == "no" || "$ans" == "q" ]]; then
        break
    fi
done

echo -e "\n${CYAN}Köszönjük a játékot! Végső egyenleged: \$${CHIPS}. Viszlát!\n${RESET}"
