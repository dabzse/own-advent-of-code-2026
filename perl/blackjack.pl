#!/usr/bin/env perl

use strict;
use warnings;
use utf8;
use open ':std', ':encoding(UTF-8)';
use List::Util qw(shuffle min max);
use Time::HiRes qw(sleep);

# Blackjack (21) - Perl CLI Implementation
# Casino Multi-Player Table:
# - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
# - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
# - Blackjack pays 3:2, Dealer stands on 17+

my $RESET   = "\033[0m";
my $BOLD    = "\033[1m";
my $DIM     = "\033[2m";
my $RED     = "\033[31m";
my $GREEN   = "\033[32m";
my $YELLOW  = "\033[33m";
my $CYAN    = "\033[36m";
my $WHITE   = "\033[37m";
my $GRAY    = "\033[90m";

my %SUIT_SYMBOLS = (
    Spades   => '♠',
    Hearts   => '♥',
    Diamonds => '♦',
    Clubs    => '♣'
);

my @SUITS = ('Spades', 'Hearts', 'Diamonds', 'Clubs');
my @RANKS = ('2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A');
my $num_decks = 1;

sub get_card_value {
    my ($rank) = @_;
    return 10 if $rank =~ /^[JQK]$/;
    return 11 if $rank eq 'A';
    return int($rank);
}

sub get_card_symbol {
    my ($suit) = @_;
    return $SUIT_SYMBOLS{$suit} // '?';
}

sub get_card_color {
    my ($suit) = @_;
    return ($suit eq 'Hearts' || $suit eq 'Diamonds') ? $RED : $WHITE;
}

sub create_deck {
    my ($decks) = @_;
    $decks //= $num_decks;
    my @deck;
    for (1 .. $decks) {
        for my $s (@SUITS) {
            for my $r (@RANKS) {
                push @deck, { rank => $r, suit => $s };
            }
        }
    }
    @deck = shuffle(@deck);
    return \@deck;
}

sub draw_card {
    my ($deck_ref) = @_;
    my $threshold = max(10, $num_decks * 12);
    if (@$deck_ref < $threshold) {
        @$deck_ref = @{ create_deck($num_decks) };
    }
    return pop @$deck_ref;
}

sub calc_score {
    my ($cards_ref) = @_;
    my $total = 0;
    my $aces  = 0;
    for my $c (@$cards_ref) {
        $total += get_card_value($c->{rank});
        $aces++ if $c->{rank} eq 'A';
    }
    while ($total > 21 && $aces > 0) {
        $total -= 10;
        $aces--;
    }
    return $total;
}

sub is_blackjack {
    my ($cards_ref) = @_;
    return (@$cards_ref == 2 && calc_score($cards_ref) == 21);
}

sub is_busted {
    my ($cards_ref) = @_;
    return (calc_score($cards_ref) > 21);
}

sub render_cards {
    my ($cards_ref, $hide_second) = @_;
    return "" unless @$cards_ref;

    my @lines = ("", "", "", "", "");
    for my $i (0 .. $#$cards_ref) {
        my $c = $cards_ref->[$i];
        if ($i == 1 && $hide_second) {
            $lines[0] .= "${GRAY}┌─────┐${RESET} ";
            $lines[1] .= "${GRAY}│░░░░░│${RESET} ";
            $lines[2] .= "${GRAY}│░ ? ░│${RESET} ";
            $lines[3] .= "${GRAY}│░░░░░│${RESET} ";
            $lines[4] .= "${GRAY}└─────┘${RESET} ";
        } else {
            my $col = get_card_color($c->{suit});
            my $r   = $c->{rank};
            my $sym = get_card_symbol($c->{suit});
            my $r_left  = sprintf("%-2s", $r);
            my $r_right = sprintf("%2s", $r);

            $lines[0] .= "${WHITE}┌─────┐${RESET} ";
            $lines[1] .= "${WHITE}│${col}${r_left}   ${WHITE}│${RESET} ";
            $lines[2] .= "${WHITE}│  ${col}${sym}${WHITE}  │${RESET} ";
            $lines[3] .= "${WHITE}│   ${col}${r_right}${WHITE}│${RESET} ";
            $lines[4] .= "${WHITE}└─────┘${RESET} ";
        }
    }
    return join("\n", @lines) . "\n";
}

sub print_banner {
    print "${CYAN}${BOLD}\n";
    print "╔═════════════════════════════════════════════════════════════╗\n";
    print "║                     ♠ ♥ BLACKJACK ♦ ♣                       ║\n";
    print "║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║\n";
    print "║               Blackjack kifizetés aránya: 3:2               ║\n";
    print "╚═════════════════════════════════════════════════════════════╝\n";
    print "${RESET}\n";
}

sub read_prompt {
    my ($prompt) = @_;
    print $prompt;
    my $line = <STDIN>;
    return undef unless defined $line;
    $line =~ s/^\s+|\s+$//g;
    return $line;
}

sub select_decks {
    my $raw = read_prompt("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ");
    $num_decks = (defined($raw) && $raw eq '4') ? 4 : 1;
    my $total = $num_decks * 52;
    print "${GREEN}Kiválasztva: $num_decks pakli ($total lap).${RESET}\n";
    return create_deck($num_decks);
}

sub show_table {
    my ($x_ref, $player_ref, $z_ref, $dealer_ref, $bet, $hide_dealer) = @_;
    print "\n" . ("═" x 65) . "\n";
    if ($hide_dealer) {
        print "${BOLD}Osztó (Dealer) keze:${RESET} [1 rejtett lap]\n";
        print render_cards($dealer_ref, 1);
        if (@$dealer_ref >= 1) {
            my $v = $dealer_ref->[0];
            my $val = get_card_value($v->{rank});
            my $sym = get_card_symbol($v->{suit});
            print "${DIM}Látható lap: $v->{rank}$sym ($val pont)${RESET}\n";
        }
    } else {
        my $d_score = calc_score($dealer_ref);
        print "${BOLD}Osztó (Dealer) keze:${RESET} ${YELLOW}${d_score} pont${RESET}\n";
        print render_cards($dealer_ref, 0);
    }

    print "-" x 65 . "\n";
    print "${BOLD}X (Gép):${RESET} ${YELLOW}" . calc_score($x_ref) . " pont${RESET}\n";
    print render_cards($x_ref, 0);

    print "-" x 65 . "\n";
    print "${BOLD}Játékos (Te) keze:${RESET} ${YELLOW}" . calc_score($player_ref) . " pont${RESET}  |  ${GREEN}Tét: \$$bet${RESET}\n";
    print render_cards($player_ref, 0);

    print "-" x 65 . "\n";
    print "${BOLD}Z (Gép):${RESET} ${YELLOW}" . calc_score($z_ref) . " pont${RESET}\n";
    print render_cards($z_ref, 0);
    print "═" x 65 . "\n";
}

sub place_bet {
    my ($chips_ref) = @_;
    print "\n${BOLD}Egyenleged (Chips): ${GREEN}\$$$chips_ref${RESET}\n";
    while (1) {
        my $raw = read_prompt("Add meg a téted (10 - $$chips_ref, vagy 'q' kilépéshez) [alapértelmezett: 50]: ");
        return undef unless defined $raw;
        return undef if lc($raw) eq 'q';

        my $bet;
        if ($raw eq '') {
            $bet = min(50, $$chips_ref);
        } elsif ($raw =~ /^\d+$/) {
            $bet = int($raw);
        } else {
            print "${RED}Kérlek érvényes egész számot adj meg!${RESET}\n";
            next;
        }

        if ($bet < 10) {
            print "${RED}A minimális tét \$10!${RESET}\n";
        } elsif ($bet > $$chips_ref) {
            print "${RED}Nincs elegendő zsetonod! Maximális tét: \$$$chips_ref${RESET}\n";
        } else {
            $$chips_ref -= $bet;
            return $bet;
        }
    }
}

sub bot_play {
    my ($name, $deck_ref, $hand_ref, $dealer_upcard_val) = @_;
    print "\n${YELLOW}--- $name (Gép) köre ---${RESET}\n";
    while (calc_score($hand_ref) < 21) {
        my $score = calc_score($hand_ref);
        my $hit = 0;
        if ($score < 12) {
            $hit = 1;
        } elsif ($score <= 16) {
            $hit = ($dealer_upcard_val >= 7);
        } else {
            last;
        }

        if ($hit) {
            sleep(0.5);
            my $card = draw_card($deck_ref);
            push @$hand_ref, $card;
            my $col = get_card_color($card->{suit});
            my $sym = get_card_symbol($card->{suit});
            print "$name lapot húz: ${col}$card->{rank}$sym${RESET} (Összesen: " . calc_score($hand_ref) . " pont)\n";
        } else {
            last;
        }
    }

    if (is_busted($hand_ref)) {
        print "${RED}$name besokallt (" . calc_score($hand_ref) . " pont)!${RESET}\n";
    } else {
        print "${DIM}$name megáll (" . calc_score($hand_ref) . " pontnál).${RESET}\n";
    }
}

sub print_seat_result {
    my ($name, $hand_ref, $d_score, $d_bust, $d_bj, $is_human, $chips_ref, $bet) = @_;
    my $score = calc_score($hand_ref);
    my $bj = is_blackjack($hand_ref);

    if (is_busted($hand_ref)) {
        print "$name: ${RED}Besokallt ($score pont) - Vesztett${RESET}\n";
        return;
    }

    if ($bj && $d_bj) {
        print "$name: ${YELLOW}Mindkét félnek Blackjackje van! Döntetlen (Push)!${RESET}\n";
        $$chips_ref += $bet if $is_human;
    } elsif ($bj) {
        my $profit = int($bet * 1.5);
        print "$name: ${GREEN}${BOLD}★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!${RESET}\n";
        $$chips_ref += $bet + $profit if $is_human;
    } elsif ($d_bj) {
        print "$name: ${RED}Az osztónak Blackjackje van - Vesztett.${RESET}\n";
    } elsif ($d_bust) {
        print "$name: ${GREEN}Nyert! Az osztó besokallt ($score vs $d_score).${RESET}\n";
        $$chips_ref += $bet * 2 if $is_human;
    } elsif ($score > $d_score) {
        print "$name: ${GREEN}Nyert! ($score vs $d_score).${RESET}\n";
        $$chips_ref += $bet * 2 if $is_human;
    } elsif ($d_score > $score) {
        print "$name: ${RED}Vesztett ($score vs $d_score).${RESET}\n";
    } else {
        print "$name: ${YELLOW}Döntetlen (Push, $score pont egyenlő).${RESET}\n";
        $$chips_ref += $bet if $is_human;
    }
}

sub play_round {
    my ($deck_ref, $chips_ref) = @_;
    if ($$chips_ref < 10) {
        print "\n${RED}${BOLD}Elfogyott a zsetonod!${RESET}\n";
        my $rebuy = read_prompt("Szeretnél újratölteni \$1000-t? (i/n) [i]: ");
        return 0 unless defined $rebuy;
        if (lc($rebuy) =~ /^(|i|y|igen|yes)$/) {
            $$chips_ref = 1000;
            print "${GREEN}Egyenleg feltöltve: \$1000!${RESET}\n";
        } else {
            return 0;
        }
    }

    my $bet = place_bet($chips_ref);
    return 0 unless defined $bet;

    my @x_hand;
    my @player_hand;
    my @z_hand;
    my @dealer_hand;

    for (1..2) {
        push @x_hand, draw_card($deck_ref);
        push @player_hand, draw_card($deck_ref);
        push @z_hand, draw_card($deck_ref);
        push @dealer_hand, draw_card($deck_ref);
    }

    show_table(\@x_hand, \@player_hand, \@z_hand, \@dealer_hand, $bet, 1);

    my $dealer_upcard_val = get_card_value($dealer_hand[0]->{rank});
    bot_play('X', $deck_ref, \@x_hand, $dealer_upcard_val);

    my $can_double = ($$chips_ref >= $bet) && (@player_hand == 2);
    my $player_busted = 0;

    while (1) {
        my @opts = ('(H) Lapkérés [Hit]', '(S) Megállás [Stand]');
        push @opts, '(D) Duplázás [Double Down]' if $can_double;
        my $raw = read_prompt("\nMit lépsz? [" . join('/', @opts) . "]: ");
        return 0 unless defined $raw;
        my $action = lc($raw);

        if ($action eq 'h' || $action eq 'hit') {
            $can_double = 0;
            my $card = draw_card($deck_ref);
            push @player_hand, $card;
            my $col = get_card_color($card->{suit});
            my $sym = get_card_symbol($card->{suit});
            print "\nHúzott lapod: ${col}$card->{rank}$sym${RESET}\n";
            show_table(\@x_hand, \@player_hand, \@z_hand, \@dealer_hand, $bet, 1);

            if (is_busted(\@player_hand)) {
                print "\n${RED}${BOLD}Besokalltál (Bust)! Pontszám: " . calc_score(\@player_hand) . ". Vesztettél: -\$$bet${RESET}\n";
                $player_busted = 1;
                last;
            }
            if (calc_score(\@player_hand) == 21) {
                print "${GREEN}Elérted a 21-et! Automatikus megállás.${RESET}\n";
                last;
            }
        } elsif ($action eq 's' || $action eq 'stand') {
            last;
        } elsif (($action eq 'd' || $action eq 'double') && $can_double) {
            $$chips_ref -= $bet;
            $bet *= 2;
            print "\n${YELLOW}Tét megduplázva! Új téted: \$$bet${RESET}\n";
            my $card = draw_card($deck_ref);
            push @player_hand, $card;
            my $col = get_card_color($card->{suit});
            my $sym = get_card_symbol($card->{suit});
            print "Húzott lapod: ${col}$card->{rank}$sym${RESET}\n";
            show_table(\@x_hand, \@player_hand, \@z_hand, \@dealer_hand, $bet, 1);

            if (is_busted(\@player_hand)) {
                print "\n${RED}${BOLD}Besokalltál a duplázás után! Pontszám: " . calc_score(\@player_hand) . ". Vesztettél: -\$$bet${RESET}\n";
                $player_busted = 1;
            }
            last;
        } else {
            print "${RED}Érvénytelen választás!${RESET}\n";
        }
    }

    bot_play('Z', $deck_ref, \@z_hand, $dealer_upcard_val);

    my $anyone_alive = !is_busted(\@x_hand) || !$player_busted || !is_busted(\@z_hand);
    if ($anyone_alive) {
        print "\n${CYAN}${BOLD}Az osztó következik...${RESET}\n";
        show_table(\@x_hand, \@player_hand, \@z_hand, \@dealer_hand, $bet, 0);
        while (calc_score(\@dealer_hand) < 17) {
            sleep(0.6);
            my $card = draw_card($deck_ref);
            push @dealer_hand, $card;
            my $col = get_card_color($card->{suit});
            my $sym = get_card_symbol($card->{suit});
            print "Az osztó húz egy lapot: ${col}$card->{rank}$sym${RESET}\n";
            show_table(\@x_hand, \@player_hand, \@z_hand, \@dealer_hand, $bet, 0);
        }
    } else {
        show_table(\@x_hand, \@player_hand, \@z_hand, \@dealer_hand, $bet, 0);
    }

    my $d_score = calc_score(\@dealer_hand);
    my $d_bust = is_busted(\@dealer_hand);
    my $d_bj = is_blackjack(\@dealer_hand);

    print "\n" . ("═" x 25) . " ASZTAL EREDMÉNYEK " . ("═" x 25) . "\n";
    print_seat_result('X (Gép)', \@x_hand, $d_score, $d_bust, $d_bj, 0, $chips_ref, $bet);
    print_seat_result('Játékos (Te)', \@player_hand, $d_score, $d_bust, $d_bj, 1, $chips_ref, $bet);
    print_seat_result('Z (Gép)', \@z_hand, $d_score, $d_bust, $d_bj, 0, $chips_ref, $bet);
    return 1;
}

print_banner();
my $deck_ref = select_decks();
my $chips = 1000;

while (1) {
    last unless play_round($deck_ref, \$chips);
    print "\n${BOLD}Jelenlegi egyenleged: ${GREEN}\$$chips${RESET}\n";
    my $ans = read_prompt("\nSzeretnél még egy kört játszani? (i/n) [i]: ");
    last unless defined $ans;
    last if lc($ans) =~ /^(n|nem|no|q)$/;
}

print "\n${CYAN}Köszönjük a játékot! Végső egyenleged: \$$chips. Viszlát!\n${RESET}\n";
