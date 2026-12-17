#!/usr/bin/env perl

# ==============================================================================
# Blackjack (21) - Perl/Tk GUI Implementation
# Casino Multi-Player Table:
# - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
# - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
# - Blackjack pays 3:2, Dealer stands on 17+
# ==============================================================================

use strict;
use warnings;
use utf8;
use Tk;
use Tk::Canvas;
use List::Util qw(shuffle max);
use POSIX qw(floor);

binmode STDOUT, ':utf8';

my @SUITS = ('Spades', 'Hearts', 'Diamonds', 'Clubs');
my @RANKS = ('2','3','4','5','6','7','8','9','10','J','Q','K','A');

my %SUIT_SYMBOL = (
    Spades   => "\x{2660}",
    Hearts   => "\x{2665}",
    Diamonds => "\x{2666}",
    Clubs    => "\x{2663}",
);

sub card_value {
    my ($rank) = @_;
    return 10 if $rank =~ /^[JQK]$/;
    return 11 if $rank eq 'A';
    return int($rank);
}

sub card_is_red {
    my ($suit) = @_;
    return ($suit eq 'Hearts' || $suit eq 'Diamonds');
}

my @shoe;
my $num_decks = 1;

sub init_shoe {
    @shoe = ();
    for my $d (1 .. $num_decks) {
        for my $s (@SUITS) {
            for my $r (@RANKS) {
                push @shoe, { rank => $r, suit => $s };
            }
        }
    }
    @shoe = shuffle(@shoe);
}

sub draw_card {
    my $threshold = max(10, $num_decks * 12);
    init_shoe() if @shoe < $threshold;
    return pop @shoe;
}

sub calc_score {
    my ($hand_ref) = @_;
    my $total = 0;
    my $aces  = 0;
    for my $c (@$hand_ref) {
        $total += card_value($c->{rank});
        $aces++ if $c->{rank} eq 'A';
    }
    while ($total > 21 && $aces > 0) {
        $total -= 10;
        $aces--;
    }
    return $total;
}

sub is_blackjack {
    my ($hand_ref) = @_;
    return (@$hand_ref == 2 && calc_score($hand_ref) == 21);
}

my @x_hand;
my @player_hand;
my @z_hand;
my @dealer_hand;
my $chips       = 1000;
my $current_bet = 50;
my $in_round    = 0;
my $hide_dealer = 1;

my $x_status      = '';
my $player_status = '';
my $z_status      = '';

my ($mw, $canvas, $lbl_sub, $lbl_chips, $lbl_bet, $lbl_banner);
my ($btn_deck1, $btn_deck4, $bet_frame, $action_frame, $btn_double);

sub update_status {
    $lbl_chips->configure(-text => "Zseton: \$$chips");
    $lbl_bet->configure(-text   => "T\x{00e9}t: \$$current_bet");
    my $total = $num_decks * 52;
    $lbl_sub->configure(-text => "Asztal: [X (G\x{00e9}p)] \x{2014} [J\x{00e1}t\x{00e9}kos (Te)] \x{2014} [Z (G\x{00e9}p)] \x{2022} Oszt\x{00f3} 17-n\x{00e9}l \x{00e1}ll \x{2022} $num_decks pakli ($total lap)");
    $btn_deck1->configure(
        -bg    => ($num_decks == 1 ? '#d4af37' : '#1b4d32'),
        -fg    => ($num_decks == 1 ? 'black' : 'white'),
        -state => ($in_round ? 'disabled' : 'normal'),
    );
    $btn_deck4->configure(
        -bg    => ($num_decks == 4 ? '#d4af37' : '#1b4d32'),
        -fg    => ($num_decks == 4 ? 'black' : 'white'),
        -state => ($in_round ? 'disabled' : 'normal'),
    );
}

sub render_card {
    my ($x, $y, $card, $hidden) = @_;
    my $w = 68;
    my $h = 98;

    $canvas->createRectangle(
        $x + 2, $y + 2, $x + $w + 2, $y + $h + 2,
        -fill => '#051c10', -outline => ''
    );

    if ($hidden) {
        $canvas->createRectangle($x, $y, $x + $w, $y + $h, -fill => '#1a253a', -outline => '#ffffff', -width => 2);
        $canvas->createText($x + $w/2, $y + $h/2, -text => $SUIT_SYMBOL{Spades}, -font => ['Helvetica', 24], -fill => '#4a607a');
        return;
    }

    $canvas->createRectangle($x, $y, $x + $w, $y + $h, -fill => '#ffffff', -outline => '#b0bec5', -width => 1);

    my $color = card_is_red($card->{suit}) ? '#d32f2f' : '#212121';
    my $sym   = $SUIT_SYMBOL{$card->{suit}} // '?';

    $canvas->createText($x + 8, $y + 13, -text => "$card->{rank}$sym", -font => ['Helvetica', 9, 'bold'], -fill => $color, -anchor => 'w');
    $canvas->createText($x + $w/2, $y + $h/2, -text => $sym, -font => ['Helvetica', 24], -fill => $color);
    $canvas->createText($x + $w - 8, $y + $h - 13, -text => $card->{rank}, -font => ['Helvetica', 9, 'bold'], -fill => $color, -anchor => 'e');
}

sub draw_seat_box {
    my ($bx, $by, $bw, $bh, $is_gold, $title, $hand_ref, $status) = @_;
    $canvas->createRectangle(
        $bx, $by, $bx + $bw, $by + $bh,
        -fill    => ($is_gold ? '#145834' : '#0a3a21'),
        -outline => ($is_gold ? '#d4af37' : '#2e593f'),
        -width   => ($is_gold ? 2 : 1),
    );
    my $score = @$hand_ref ? calc_score($hand_ref) : 0;
    $canvas->createText($bx + 12, $by + 18, -text => "$title: $score pont", -font => ['Helvetica', 11, 'bold'], -fill => '#f3e5ab', -anchor => 'w');

    my $step = (@$hand_ref > 3) ? 40 : 54;
    for my $i (0 .. $#$hand_ref) {
        render_card($bx + 12 + $i * $step, $by + 34, $hand_ref->[$i], 0);
    }

    if ($status ne '') {
        $canvas->createText($bx + 12, $by + $bh - 14, -text => $status, -font => ['Helvetica', 10, 'bold'], -fill => '#81d4fa', -anchor => 'w');
    }
}

sub render_table {
    $canvas->delete('all');

    my $d_score_str = '?';
    if (!$hide_dealer && @dealer_hand > 0) {
        $d_score_str = calc_score(\@dealer_hand);
    } elsif (@dealer_hand > 0) {
        $d_score_str = card_value($dealer_hand[0]{rank});
    }

    $canvas->createText(30, 24, -text => "Oszt\x{00f3} keze ($d_score_str pont):", -font => ['Helvetica', 12, 'bold'], -fill => '#f3e5ab', -anchor => 'w');
    for my $i (0 .. $#dealer_hand) {
        render_card(30 + $i * 78, 38, $dealer_hand[$i], ($i == 1 && $hide_dealer));
    }

    my $w = $canvas->width() > 100 ? $canvas->width() : 900;
    my $h = $canvas->height() > 100 ? $canvas->height() : 400;
    my $col_w = int(($w - 60) / 3);
    my $seat_y = 160;
    my $seat_h = $h - $seat_y - 16;

    draw_seat_box(16, $seat_y, $col_w, $seat_h, 0, "X (G\x{00e9}p)", \@x_hand, $x_status);
    draw_seat_box(30 + $col_w, $seat_y, $col_w, $seat_h, 1, "J\x{00e1}t\x{00e9}kos (Te)", \@player_hand, $player_status);
    draw_seat_box(44 + $col_w * 2, $seat_y, $col_w, $seat_h, 0, "Z (G\x{00e9}p)", \@z_hand, $z_status);
}

sub bot_play {
    my ($hand_ref, $dealer_upcard_val) = @_;
    while (calc_score($hand_ref) < 21 && @$hand_ref < 21) {
        my $s = calc_score($hand_ref);
        my $hit = ($s < 12) ? 1 : ($s <= 16 ? ($dealer_upcard_val >= 7) : 0);
        last unless $hit;
        push @$hand_ref, draw_card();
    }
}

sub eval_bot_seat {
    my ($hand_ref, $d_score, $d_bust, $d_bj) = @_;
    my $s = calc_score($hand_ref);
    my $bj = is_blackjack($hand_ref);
    return "Besokallt ($s) - Vesztett" if $s > 21;
    return "Blackjack Push!" if $bj && $d_bj;
    return "\x{2605} Blackjack Nyert! \x{2605}" if $bj;
    return "Oszt\x{00f3} BJ - Vesztett" if $d_bj;
    return "Nyert ($s vs $d_score)" if $d_bust || $s > $d_score;
    return "Vesztett ($s vs $d_score)" if $d_score > $s;
    return "D\x{00f6}ntetlen ($s)";
}

sub end_round {
    $in_round    = 0;
    $hide_dealer = 0;

    bot_play(\@z_hand, card_value($dealer_hand[0]{rank}));

    my $p_score = calc_score(\@player_hand);
    if (calc_score(\@x_hand) <= 21 || $p_score <= 21 || calc_score(\@z_hand) <= 21) {
        while (calc_score(\@dealer_hand) < 17 && @dealer_hand < 21) {
            push @dealer_hand, draw_card();
        }
    }

    my $d_score = calc_score(\@dealer_hand);
    my $d_bust = $d_score > 21;
    my $d_bj = is_blackjack(\@dealer_hand);

    $x_status = eval_bot_seat(\@x_hand, $d_score, $d_bust, $d_bj);
    $z_status = eval_bot_seat(\@z_hand, $d_score, $d_bust, $d_bj);

    my $p_bj = is_blackjack(\@player_hand);
    my $msg;
    if ($p_score > 21) {
        $msg = "Besokallt\x{00e1}l ($p_score)! Vesztett\x{00e9}l: -\$$current_bet.";
        $player_status = "Besokallt ($p_score) - Vesztett";
    } elsif ($p_bj && $d_bj) {
        $msg = "Mindk\x{00e9}t f\x{00e9}lnek Blackjackje van! D\x{00f6}ntetlen (Push)!";
        $chips += $current_bet;
        $player_status = "Blackjack Push";
    } elsif ($p_bj) {
        my $profit = floor($current_bet * 1.5);
        $msg = "\x{2605} BLACKJACK! \x{2605} Nyert\x{00e9}l: +\$$profit!";
        $chips += $current_bet + $profit;
        $player_status = "\x{2605} BLACKJACK Nyert (3:2) \x{2605}";
    } elsif ($d_bj) {
        $msg = "Az oszt\x{00f3}nak Blackjackje van! Vesztett\x{00e9}l: -\$$current_bet.";
        $player_status = "Oszt\x{00f3} BJ - Vesztett";
    } elsif ($d_bust) {
        $msg = "Az oszt\x{00f3} besokallt ($d_score)! Nyert\x{00e9}l: +\$$current_bet!";
        $chips += $current_bet * 2;
        $player_status = "Nyert! Oszt\x{00f3} besokallt";
    } elsif ($p_score > $d_score) {
        $msg = "Nyert\x{00e9}l ($p_score vs $d_score)! Nyerem\x{00e9}ny: +\$$current_bet!";
        $chips += $current_bet * 2;
        $player_status = "Nyert ($p_score vs $d_score)";
    } elsif ($d_score > $p_score) {
        $msg = "Az oszt\x{00f3} nyert ($d_score vs $p_score)! Vesztett\x{00e9}l: -\$$current_bet.";
        $player_status = "Vesztett ($p_score vs $d_score)";
    } else {
        $msg = "D\x{00f6}ntetlen (Push, $p_score pont)! T\x{00e9}t visszaj\x{00e1}r.";
        $chips += $current_bet;
        $player_status = "D\x{00f6}ntetlen Push ($p_score)";
    }

    $lbl_banner->configure(-text => $msg);
    update_status();
    render_table();

    $action_frame->packForget();
    $bet_frame->pack(-side => 'top');
}

sub set_decks {
    my ($decks) = @_;
    return if $in_round;
    $num_decks = $decks;
    init_shoe();
    my $total = $num_decks * 52;
    $lbl_banner->configure(-text => "Paklim\x{00e9}ret be\x{00e1}ll\x{00ed}tva: $num_decks pakli ($total lap).");
    update_status();
}

sub player_hit {
    return unless $in_round;
    push @player_hand, draw_card();
    $btn_double->configure(-state => 'disabled');
    render_table();

    end_round() if calc_score(\@player_hand) >= 21;
}

sub player_stand {
    return unless $in_round;
    end_round();
}

sub player_double {
    return unless $in_round && @player_hand == 2 && $chips >= $current_bet;
    $chips -= $current_bet;
    $current_bet *= 2;
    update_status();
    push @player_hand, draw_card();
    render_table();
    end_round();
}

sub start_round {
    if ($chips < 10) {
        my $res = $mw->messageBox(
            -type    => 'YesNo',
            -message => "A zsetonjaid elfogytak! \x{00da}jrat\x{00f6}ltesz \$1000-t?",
            -title   => "Zseton \x{00fa}jrat\x{00f6}lt\x{00e9}s",
            -icon    => 'question',
        );
        if (lc($res) eq 'yes') {
            $chips = 1000;
        } else {
            $mw->destroy();
            return;
        }
    }

    $current_bet = $chips if $current_bet > $chips;
    $chips -= $current_bet;

    $in_round    = 1;
    $hide_dealer = 1;
    @x_hand = ();
    @player_hand = ();
    @z_hand = ();
    @dealer_hand = ();

    for (1..2) {
        push @x_hand, draw_card();
        push @player_hand, draw_card();
        push @z_hand, draw_card();
        push @dealer_hand, draw_card();
    }

    bot_play(\@x_hand, card_value($dealer_hand[0]{rank}));
    my $x_sc = calc_score(\@x_hand);
    $x_status = ($x_sc > 21) ? "Besokallt ($x_sc)" : "Meg\x{00e1}llt ($x_sc)";
    $player_status = "Te l\x{00e9}psz!";
    $z_status = "V\x{00e1}rakozik...";

    update_status();
    $bet_frame->packForget();
    $action_frame->pack(-side => 'top');
    $btn_double->configure(-state => ($chips >= $current_bet ? 'normal' : 'disabled'));

    $lbl_banner->configure(-text => "Te k\x{00f6}vetkezel! Hit, Stand vagy Double?");
    render_table();

    end_round() if is_blackjack(\@player_hand) || is_blackjack(\@dealer_hand);
}

sub adjust_bet {
    my ($delta) = @_;
    return if $in_round;
    my $next = $current_bet + $delta;
    $next = 10 if $next < 10;
    $next = ($chips >= 10 ? $chips : 10) if $next > $chips;
    $current_bet = $next;
    update_status();
}

init_shoe();

$mw = MainWindow->new(-title => "\x{2660} \x{2665} Blackjack Casino (21) \x{2666} \x{2663}");
$mw->configure(-bg => '#072e1a');
$mw->geometry('960x720');

my $header = $mw->Frame(-bg => '#072e1a')->pack(-fill => 'x', -pady => [10, 4]);
$header->Label(-text => "\x{2660} BLACKJACK CASINO \x{2666}", -font => ['Helvetica', 18, 'bold'], -fg => '#f3e5ab', -bg => '#072e1a')->pack();
$lbl_sub = $header->Label(-text => '', -font => ['Helvetica', 10], -fg => '#a3c9a8', -bg => '#072e1a')->pack();

my $deck_frame = $header->Frame(-bg => '#072e1a')->pack(-pady => 4);
$btn_deck1 = $deck_frame->Button(-text => '1 pakli (52 lap)', -command => sub { set_decks(1) }, -font => ['Helvetica', 9, 'bold'])->pack(-side => 'left', -padx => 5);
$btn_deck4 = $deck_frame->Button(-text => '4 pakli (208 lap)', -command => sub { set_decks(4) }, -font => ['Helvetica', 9, 'bold'])->pack(-side => 'left', -padx => 5);

$canvas = $mw->Canvas(-width => 900, -height => 400, -bg => '#0d4a2b', -highlightthickness => 2, -highlightbackground => '#d4af37')->pack(-fill => 'both', -expand => 1, -padx => 20, -pady => 8);

$lbl_banner = $mw->Label(-text => "V\x{00e1}lassz paklit, \x{00e1}ll\x{00ed}tsd be a t\x{00e9}tet \x{00e9}s kattints az Oszt\x{00e1}s gombra!", -font => ['Helvetica', 12, 'bold'], -fg => '#ffffff', -bg => '#072e1a')->pack(-pady => 4);

my $status_frame = $mw->Frame(-bg => '#072e1a')->pack(-fill => 'x', -padx => 30, -pady => 4);
$lbl_chips = $status_frame->Label(-text => "Zseton: \$$chips", -font => ['Helvetica', 13, 'bold'], -fg => '#81c784', -bg => '#072e1a')->pack(-side => 'left');
$lbl_bet = $status_frame->Label(-text => "T\x{00e9}t: \$$current_bet", -font => ['Helvetica', 13, 'bold'], -fg => '#f3e5ab', -bg => '#072e1a')->pack(-side => 'right');

my $ctrl_container = $mw->Frame(-bg => '#072e1a')->pack(-fill => 'x', -pady => [4, 15]);
$bet_frame = $ctrl_container->Frame(-bg => '#072e1a')->pack(-side => 'top');
$bet_frame->Button(-text => '-25', -width => 5, -command => sub { adjust_bet(-25) }, -bg => '#37474f', -fg => 'white')->pack(-side => 'left', -padx => 4);
$bet_frame->Button(-text => '+25', -width => 5, -command => sub { adjust_bet(25) }, -bg => '#37474f', -fg => 'white')->pack(-side => 'left', -padx => 4);
$bet_frame->Button(-text => '+100', -width => 5, -command => sub { adjust_bet(100) }, -bg => '#37474f', -fg => 'white')->pack(-side => 'left', -padx => 4);
$bet_frame->Button(-text => "OSZT\x{00c1}S", -width => 12, -command => \&start_round, -bg => '#d4af37', -fg => 'black', -font => ['Helvetica', 11, 'bold'])->pack(-side => 'left', -padx => 12);

$action_frame = $ctrl_container->Frame(-bg => '#072e1a');
$action_frame->Button(-text => "Lapk\x{00e9}r\x{00e9}s (Hit)", -width => 16, -command => \&player_hit, -bg => '#2e7d32', -fg => 'white', -font => ['Helvetica', 10, 'bold'])->pack(-side => 'left', -padx => 6);
$action_frame->Button(-text => "Meg\x{00e1}ll\x{00e1}s (Stand)", -width => 16, -command => \&player_stand, -bg => '#c62828', -fg => 'white', -font => ['Helvetica', 10, 'bold'])->pack(-side => 'left', -padx => 6);
$btn_double = $action_frame->Button(-text => "Dupl\x{00e1}z\x{00e1}s (Double)", -width => 16, -command => \&player_double, -bg => '#0277bd', -fg => 'white', -font => ['Helvetica', 10, 'bold']);
$btn_double->pack(-side => 'left', -padx => 6);

update_status();
render_table();

MainLoop;
