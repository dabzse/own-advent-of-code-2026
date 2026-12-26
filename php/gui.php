<?php
declare(strict_types=1);

/**
 * ==============================================================================
 * Blackjack (21) - PHP Web GUI Implementation
 * Casino Multi-Player Table:
 *   - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
 *   - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 *   - Blackjack pays 3:2, Dealer stands on 17+
 *   - Hit, Stand, Double Down
 *   - Web-based UI served via PHP built-in web server
 *   - Run: cd php && php gui.php
 * ==============================================================================
 */

// CLI Launcher Mode
if (php_sapi_name() === 'cli' && realpath($_SERVER['SCRIPT_FILENAME'] ?? '') === realpath(__FILE__)) {
    $sock = stream_socket_server('tcp://127.0.0.1:0', $errno, $errstr);
    if (!$sock) {
        fwrite(STDERR, "Nem sikerült szabad portot találni: $errstr ($errno)\n");
        exit(1);
    }
    $addr = stream_socket_get_name($sock, false);
    fclose($sock);

    $parts = explode(':', $addr);
    $port = end($parts);
    $url = "http://127.0.0.1:$port";

    echo "♠ ♥ Blackjack Casino (21) ♦ ♣\n";
    echo "PHP GUI elérhető: $url\n";
    echo "Nyomj Ctrl+C billentyűt a kilépéshez.\n";

    $os = PHP_OS_FAMILY;
    if ($os === 'Linux') {
        exec("/usr/bin/xdg-open " . escapeshellarg($url) . " >/dev/null 2>&1 &");
    } elseif ($os === 'Darwin') {
        exec("/usr/bin/open " . escapeshellarg($url) . " >/dev/null 2>&1 &");
    } elseif ($os === 'Windows') {
        pclose(popen("start " . escapeshellarg($url), "r"));
    }

    passthru(PHP_BINARY . " -S 127.0.0.1:$port " . escapeshellarg(__FILE__));
    exit(0);
}

// Web Application / API Mode (cli-server)
if (session_status() === PHP_SESSION_NONE) {
    session_save_path(sys_get_temp_dir());
    session_start();
}

class Card {
    public function __construct(
        public readonly string $rank,
        public readonly string $suit
    ) {}

    public function getValue(): int {
        if (in_array($this->rank, ['J', 'Q', 'K'], true)) {
            return 10;
        }
        if ($this->rank === 'A') {
            return 11;
        }
        return (int)$this->rank;
    }

    public function getSymbol(): string {
        return match($this->suit) {
            'Spades'   => '♠',
            'Hearts'   => '♥',
            'Diamonds' => '♦',
            'Clubs'    => '♣',
            default    => '?'
        };
    }

    public function isRed(): bool {
        return in_array($this->suit, ['Hearts', 'Diamonds'], true);
    }

    public function toArray(): array {
        return [
            'rank'   => $this->rank,
            'suit'   => $this->suit,
            'symbol' => $this->getSymbol(),
            'isRed'  => $this->isRed()
        ];
    }
}

class Deck {
    /** @var Card[] */
    private array $cards = [];

    public function __construct(public readonly int $numDecks = 1) {
        $this->reset();
    }

    public function reset(): void {
        $suits = ['Spades', 'Hearts', 'Diamonds', 'Clubs'];
        $ranks = ['2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A'];
        $this->cards = [];

        for ($d = 0; $d < $this->numDecks; $d++) {
            foreach ($suits as $suit) {
                foreach ($ranks as $rank) {
                    $this->cards[] = new Card($rank, $suit);
                }
            }
        }
        shuffle($this->cards);
    }

    public function draw(): Card {
        $threshold = max(10, $this->numDecks * 12);
        if (count($this->cards) < $threshold) {
            $this->reset();
        }
        return array_pop($this->cards);
    }
}

class Hand {
    /** @var Card[] */
    public array $cards = [];

    public function addCard(Card $card): void {
        $this->cards[] = $card;
    }

    public function clear(): void {
        $this->cards = [];
    }

    public function getScore(): int {
        $total = 0;
        $aces = 0;
        foreach ($this->cards as $card) {
            $total += $card->getValue();
            if ($card->rank === 'A') {
                $aces++;
            }
        }
        while ($total > 21 && $aces > 0) {
            $total -= 10;
            $aces--;
        }
        return $total;
    }

    public function isBlackjack(): bool {
        return count($this->cards) === 2 && $this->getScore() === 21;
    }

    public function isBusted(): bool {
        return $this->getScore() > 21;
    }
}

class GameState {
    public Deck $deck;
    public Hand $dealerHand;
    public Hand $xHand;
    public Hand $playerHand;
    public Hand $zHand;
    public int $numDecks = 1;
    public int $chips = 1000;
    public int $currentBet = 50;
    public bool $inRound = false;
    public bool $hideDealer = true;
    public bool $gameOver = false;
    public string $message = 'Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!';
    public string $msgType = 'info';
    public string $xStatus = '';
    public string $xStatusType = '';
    public string $playerStatus = '';
    public string $playerStatusType = '';
    public string $zStatus = '';
    public string $zStatusType = '';

    public function __construct() {
        $this->deck = new Deck(1);
        $this->dealerHand = new Hand();
        $this->xHand = new Hand();
        $this->playerHand = new Hand();
        $this->zHand = new Hand();
    }

    public function actionDeck(int $count): void {
        if ($this->inRound) {
            return;
        }
        if ($count === 1 || $count === 4) {
            $this->numDecks = $count;
            $this->deck = new Deck($count);
            $this->message = sprintf('Pakliméret beállítva: %d pakli (%d lap).', $count, $count * 52);
            $this->msgType = 'info';
        }
    }

    private function botPlay(Hand $hand, int $dealerUpcardVal): void {
        while ($hand->getScore() < 21) {
            $score = $hand->getScore();
            if ($score < 12) {
                $hit = true;
            } elseif ($score <= 16) {
                $hit = ($dealerUpcardVal >= 7);
            } else {
                break;
            }
            if ($hit) {
                $hand->addCard($this->deck->draw());
            } else {
                break;
            }
        }
    }

    public function actionDeal(): void {
        if ($this->chips < 10) {
            $this->message = 'Nincs elég zsetonod! Kattints az Újratöltés gombra.';
            $this->msgType = 'lose';
            $this->gameOver = true;
            return;
        }

        if ($this->currentBet > $this->chips) {
            $this->currentBet = $this->chips;
        }
        $this->chips -= $this->currentBet;
        $this->inRound = true;
        $this->hideDealer = true;
        $this->gameOver = false;
        $this->xStatus = 'Gondolkodik...';
        $this->xStatusType = 'active';
        $this->playerStatus = 'Te lépsz!';
        $this->playerStatusType = 'active';
        $this->zStatus = 'Várakozik...';
        $this->zStatusType = 'active';

        $this->xHand->clear();
        $this->playerHand->clear();
        $this->zHand->clear();
        $this->dealerHand->clear();

        for ($i = 0; $i < 2; $i++) {
            $this->xHand->addCard($this->deck->draw());
            $this->playerHand->addCard($this->deck->draw());
            $this->zHand->addCard($this->deck->draw());
            $this->dealerHand->addCard($this->deck->draw());
        }

        $dealerUpcardVal = $this->dealerHand->cards[0]->getValue();
        $this->botPlay($this->xHand, $dealerUpcardVal);
        if ($this->xHand->isBusted()) {
            $this->xStatus = sprintf('Besokallt (%d)', $this->xHand->getScore());
            $this->xStatusType = 'lose';
        } else {
            $this->xStatus = sprintf('Megállt (%d)', $this->xHand->getScore());
            $this->xStatusType = 'active';
        }

        $this->message = 'Te következel! Hit, Stand vagy Double?';
        $this->msgType = 'info';

        if ($this->playerHand->isBlackjack() || $this->dealerHand->isBlackjack()) {
            $this->endRound();
        }
    }

    public function actionHit(): void {
        if (!$this->inRound) {
            return;
        }
        $this->playerHand->addCard($this->deck->draw());
        if ($this->playerHand->getScore() >= 21) {
            $this->endRound();
        }
    }

    public function actionStand(): void {
        if (!$this->inRound) {
            return;
        }
        $this->endRound();
    }

    public function actionDouble(): void {
        if (!$this->inRound || count($this->playerHand->cards) !== 2 || $this->chips < $this->currentBet) {
            return;
        }
        $this->chips -= $this->currentBet;
        $this->currentBet *= 2;
        $this->playerHand->addCard($this->deck->draw());
        $this->endRound();
    }

    public function actionBet(int $delta): void {
        if ($this->inRound) {
            return;
        }
        $next = $this->currentBet + $delta;
        if ($next < 10) {
            $next = 10;
        }
        if ($next > $this->chips) {
            $next = $this->chips >= 10 ? $this->chips : 10;
        }
        $this->currentBet = $next;
    }

    public function actionRefill(): void {
        $this->chips = 1000;
        $this->gameOver = false;
        $this->message = 'Újratöltve: $1000! Jó játékot!';
        $this->msgType = 'info';
    }

    private function evaluateBot(Hand $hand, int $dScore, bool $dBust, bool $dBj): array {
        $score = $hand->getScore();
        $bj = $hand->isBlackjack();

        if ($hand->isBusted()) {
            $res = [sprintf('Besokallt (%d) - Vesztett', $score), 'lose'];
        } elseif ($bj && $dBj) {
            $res = ['Blackjack Push!', 'push'];
        } elseif ($bj) {
            $res = ['★ Blackjack Nyert! ★', 'win'];
        } elseif ($dBj) {
            $res = ['Osztó BJ - Vesztett', 'lose'];
        } elseif ($dBust || $score > $dScore) {
            $res = [sprintf('Nyert (%d vs %d)', $score, $dScore), 'win'];
        } elseif ($dScore > $score) {
            $res = [sprintf('Vesztett (%d vs %d)', $score, $dScore), 'lose'];
        } else {
            $res = [sprintf('Döntetlen (%d)', $score), 'push'];
        }
        return $res;
    }

    public function endRound(): void {
        $this->inRound = false;
        $this->hideDealer = false;

        $dealerUpcardVal = $this->dealerHand->cards[0]->getValue();
        $this->botPlay($this->zHand, $dealerUpcardVal);

        $anyoneAlive = !$this->xHand->isBusted() || !$this->playerHand->isBusted() || !$this->zHand->isBusted();
        if ($anyoneAlive) {
            while ($this->dealerHand->getScore() < 17) {
                $this->dealerHand->addCard($this->deck->draw());
            }
        }

        $dScore = $this->dealerHand->getScore();
        $dBust = $this->dealerHand->isBusted();
        $dBj = $this->dealerHand->isBlackjack();

        [$this->xStatus, $this->xStatusType] = $this->evaluateBot($this->xHand, $dScore, $dBust, $dBj);
        [$this->zStatus, $this->zStatusType] = $this->evaluateBot($this->zHand, $dScore, $dBust, $dBj);

        $pScore = $this->playerHand->getScore();
        $pBj = $this->playerHand->isBlackjack();

        if ($this->playerHand->isBusted()) {
            $this->message = sprintf('Besokalltál (%d)! Vesztettél: -$%d.', $pScore, $this->currentBet);
            $this->msgType = 'lose';
            $this->playerStatus = sprintf('Besokallt (%d) - Vesztett', $pScore);
            $this->playerStatusType = 'lose';
        } elseif ($pBj && $dBj) {
            $this->message = 'Mindkét félnek Blackjackje van! Döntetlen (Push)!';
            $this->msgType = 'push';
            $this->chips += $this->currentBet;
            $this->playerStatus = 'Blackjack Döntetlen (Push)';
            $this->playerStatusType = 'push';
        } elseif ($pBj) {
            $profit = (int)($this->currentBet * 1.5);
            $this->message = sprintf('★ BLACKJACK! ★ Nyertél: +$%d!', $profit);
            $this->msgType = 'win';
            $this->chips += $this->currentBet + $profit;
            $this->playerStatus = '★ BLACKJACK Nyert (3:2) ★';
            $this->playerStatusType = 'win';
        } elseif ($dBj) {
            $this->message = sprintf('Az osztónak Blackjackje van! Vesztettél: -$%d.', $this->currentBet);
            $this->msgType = 'lose';
            $this->playerStatus = 'Osztó Blackjack - Vesztett';
            $this->playerStatusType = 'lose';
        } elseif ($dBust) {
            $this->message = sprintf('Az osztó besokallt (%d)! Nyertél: +$%d!', $dScore, $this->currentBet);
            $this->msgType = 'win';
            $this->chips += $this->currentBet * 2;
            $this->playerStatus = sprintf('Nyert! Osztó besokallt (%d)', $dScore);
            $this->playerStatusType = 'win';
        } elseif ($pScore > $dScore) {
            $this->message = sprintf('Nyertél (%d vs %d)! Nyeremény: +$%d!', $pScore, $dScore, $this->currentBet);
            $this->msgType = 'win';
            $this->chips += $this->currentBet * 2;
            $this->playerStatus = sprintf('Nyert (%d vs %d)', $pScore, $dScore);
            $this->playerStatusType = 'win';
        } elseif ($dScore > $pScore) {
            $this->message = sprintf('Az osztó nyert (%d vs %d)! Vesztettél: -$%d.', $dScore, $pScore, $this->currentBet);
            $this->msgType = 'lose';
            $this->playerStatus = sprintf('Vesztett (%d vs %d)', $pScore, $dScore);
            $this->playerStatusType = 'lose';
        } else {
            $this->message = sprintf('Döntetlen (Push, %d pont)! Tét visszajár.', $pScore);
            $this->msgType = 'push';
            $this->chips += $this->currentBet;
            $this->playerStatus = sprintf('Döntetlen Push (%d)', $pScore);
            $this->playerStatusType = 'push';
        }

        if ($this->chips < 10) {
            $this->gameOver = true;
        }
    }

    public function snapshot(): array {
        $dCards = [];
        if ($this->hideDealer && count($this->dealerHand->cards) >= 2) {
            $dCards = [
                $this->dealerHand->cards[0]->toArray(),
                ['rank' => '?', 'suit' => 'hidden', 'symbol' => '?', 'isRed' => false]
            ];
            $dScore = $this->dealerHand->cards[0]->getValue();
        } else {
            foreach ($this->dealerHand->cards as $card) {
                $dCards[] = $card->toArray();
            }
            $dScore = $this->dealerHand->getScore();
        }

        $mapHand = static fn(Hand $h): array => array_map(static fn(Card $c): array => $c->toArray(), $h->cards);

        return [
            'dealerHand'  => $dCards,
            'dealerScore' => $dScore,
            'xSeat'       => [
                'name'       => 'X (Gép)',
                'hand'       => $mapHand($this->xHand),
                'score'      => $this->xHand->getScore(),
                'status'     => $this->xStatus,
                'statusType' => $this->xStatusType,
            ],
            'playerSeat'  => [
                'name'       => 'Játékos (Te)',
                'hand'       => $mapHand($this->playerHand),
                'score'      => $this->playerHand->getScore(),
                'status'     => $this->playerStatus,
                'statusType' => $this->playerStatusType,
            ],
            'zSeat'       => [
                'name'       => 'Z (Gép)',
                'hand'       => $mapHand($this->zHand),
                'score'      => $this->zHand->getScore(),
                'status'     => $this->zStatus,
                'statusType' => $this->zStatusType,
            ],
            'chips'       => $this->chips,
            'currentBet'  => $this->currentBet,
            'numDecks'    => $this->numDecks,
            'inRound'     => $this->inRound,
            'hideDealer'  => $this->hideDealer,
            'gameOver'    => $this->gameOver,
            'message'     => $this->message,
            'msgType'     => $this->msgType,
        ];
    }
}

if (!isset($_SESSION['game']) || !($_SESSION['game'] instanceof GameState) || !isset($_SESSION['game']->xHand)) {
    $_SESSION['game'] = new GameState();
}
/** @var GameState $game */
$game = $_SESSION['game'];

$uri = parse_url($_SERVER['REQUEST_URI'] ?? '', PHP_URL_PATH);

if ($uri === '/api/state') {
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode($game->snapshot(), JSON_UNESCAPED_UNICODE);
    exit;
}

if ($uri === '/api/action') {
    $action = $_GET['action'] ?? '';
    switch ($action) {
        case 'deck':
            $game->actionDeck((int)($_GET['count'] ?? 1));
            break;
        case 'deal':
            $game->actionDeal();
            break;
        case 'hit':
            $game->actionHit();
            break;
        case 'stand':
            $game->actionStand();
            break;
        case 'double':
            $game->actionDouble();
            break;
        case 'bet':
            $game->actionBet((int)($_GET['delta'] ?? 0));
            break;
        case 'refill':
            $game->actionRefill();
            break;
        default:
            break;
    }
    $_SESSION['game'] = $game;
    header('Content-Type: application/json; charset=utf-8');
    echo json_encode($game->snapshot(), JSON_UNESCAPED_UNICODE);
    exit;
}

if ($uri === '/' || php_sapi_name() === 'cli-server') {
    header('Content-Type: text/html; charset=utf-8');
?>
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
                display: flex; flex-direction: column; align-items: center; min-height: 100vh; padding: 12px; }
        h1 { color: #f3e5ab; margin: 10px 0 2px; font-size: 1.6em; }
        .subtitle { color: #a3c9a8; font-size: 0.85em; margin-bottom: 8px; }
        .deck-selector { display: flex; gap: 8px; margin-bottom: 12px; align-items: center; }
        .btn-deck { background: #1b4d32; color: #e0e0e0; border: 1px solid #3d7a55; padding: 6px 14px; border-radius: 6px; cursor: pointer; font-size: 0.85em; font-weight: bold; }
        .btn-deck.active { background: #d4af37; color: #000; border-color: #f3e5ab; }
        .table { background: linear-gradient(180deg, #0d4a2b 0%, #072e1a 100%);
                border: 2px solid #d4af37; border-radius: 12px; width: 940px; max-width: 98vw;
                padding: 18px 20px; box-shadow: 0 8px 24px rgba(0,0,0,0.5); margin-bottom: 12px; }
        .dealer-section { display: flex; flex-direction: column; align-items: center; margin-bottom: 16px; border-bottom: 1px dashed rgba(212,175,55,0.3); padding-bottom: 12px; }
        .players-row { display: grid; grid-template-columns: 1fr 1.15fr 1fr; gap: 14px; }
        .player-container { background: rgba(0,0,0,0.2); border: 1px solid #2e593f; border-radius: 8px; padding: 10px; display: flex; flex-direction: column; align-items: center; }
        .player-container.gold-focus { border: 2px solid #d4af37; background: rgba(212,175,55,0.08); box-shadow: 0 0 12px rgba(212,175,55,0.25); }
        .section-label { color: #f3e5ab; font-weight: bold; font-size: 0.95em; margin-bottom: 6px; text-align: center; }
        .hand { display: flex; gap: 8px; flex-wrap: wrap; min-height: 108px; justify-content: center; align-items: center; }
        .card { width: 70px; height: 102px; border-radius: 7px; position: relative; box-shadow: 2px 3px 6px rgba(0,0,0,0.4); flex-shrink: 0; }
        .card.face { background: #fff; border: 1px solid #b0bec5; }
        .card.back { background: #1a253a; border: 2px solid #fff; display: flex; align-items: center; justify-content: center; }
        .card.back .back-sym { font-size: 26px; color: #4a607a; }
        .card .top-left { position: absolute; top: 4px; left: 5px; font-size: 11px; font-weight: bold; line-height: 1.1; }
        .card .center { position: absolute; top: 50%; left: 50%; transform: translate(-50%, -50%); font-size: 24px; }
        .card .bottom-right { position: absolute; bottom: 4px; right: 5px; font-size: 11px; font-weight: bold; transform: rotate(180deg); line-height: 1.1; }
        .card.red { color: #d32f2f; }
        .card.black { color: #212121; }
        .seat-status { font-size: 0.85em; font-weight: bold; margin-top: 6px; min-height: 1.3em; text-align: center; }
        #banner { font-weight: bold; font-size: 1.05em; margin: 8px 0; min-height: 1.5em; text-align: center; }
        .win { color: #66bb6a; } .lose { color: #ef5350; } .push { color: #ffca28; } .info { color: #fff; } .active { color: #81d4fa; }
        .status { display: flex; justify-content: space-between; width: 940px; max-width: 98vw; padding: 0 8px; margin-bottom: 8px; }
        .chips { color: #81c784; font-weight: bold; font-size: 1.05em; }
        .bet-label { color: #f3e5ab; font-weight: bold; font-size: 1.05em; }
        .controls { display: flex; gap: 8px; margin-bottom: 12px; flex-wrap: wrap; justify-content: center; }
        button { font-size: 0.9em; font-weight: bold; padding: 8px 16px; border: none; border-radius: 6px; cursor: pointer; transition: filter 0.15s; }
        button:hover { filter: brightness(1.15); }
        button:disabled { opacity: 0.5; cursor: default; filter: none; }
        .btn-bet { background: #37474f; color: #fff; }
        .btn-deal { background: #d4af37; color: #000; padding: 8px 24px; font-size: 1em; }
        .btn-hit { background: #2e7d32; color: #fff; padding: 8px 20px; }
        .btn-stand { background: #c62828; color: #fff; padding: 8px 20px; }
        .btn-double { background: #0277bd; color: #fff; padding: 8px 20px; }
        .btn-refill { background: #6a1b9a; color: #fff; padding: 8px 20px; }
    </style>
</head>
<body>
    <h1>♠ BLACKJACK CASINO ♦</h1>
    <div class="subtitle">Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • Blackjack fizet 3:2 (PHP GUI)</div>
    <div class="deck-selector">
        <span style="font-size:0.85em;color:#f3e5ab;font-weight:bold;">Pakli:</span>
        <button class="btn-deck" id="btnDeck1" onclick="doAction('deck','count=1')">1 pakli (52 lap)</button>
        <button class="btn-deck" id="btnDeck4" onclick="doAction('deck','count=4')">4 pakli (208 lap)</button>
    </div>
    <div class="table">
        <div class="dealer-section">
            <div class="section-label" id="dealerLabel">Osztó keze (? pont):</div>
            <div class="hand" id="dealerHand"></div>
        </div>
        <div class="players-row">
            <div class="player-container">
                <div class="section-label" id="xLabel">X (Gép): 0 pont</div>
                <div class="hand" id="xHand"></div>
                <div class="seat-status" id="xStatus"></div>
            </div>
            <div class="player-container gold-focus">
                <div class="section-label" id="playerLabel">Játékos (Te): 0 pont</div>
                <div class="hand" id="playerHand"></div>
                <div class="seat-status" id="playerStatus"></div>
            </div>
            <div class="player-container">
                <div class="section-label" id="zLabel">Z (Gép): 0 pont</div>
                <div class="hand" id="zHand"></div>
                <div class="seat-status" id="zStatus"></div>
            </div>
        </div>
    </div>
    <div id="banner" class="info">Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!</div>
    <div class="status">
        <span class="chips" id="chipsLabel">Zseton: $1000</span>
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
        document.getElementById('dealerHand').innerHTML = (s.dealerHand || []).map(renderCard).join('');
        document.getElementById('xHand').innerHTML = (s.xSeat && s.xSeat.hand ? s.xSeat.hand : []).map(renderCard).join('');
        document.getElementById('playerHand').innerHTML = (s.playerSeat && s.playerSeat.hand ? s.playerSeat.hand : []).map(renderCard).join('');
        document.getElementById('zHand').innerHTML = (s.zSeat && s.zSeat.hand ? s.zSeat.hand : []).map(renderCard).join('');
        document.getElementById('dealerLabel').textContent = 'Osztó keze (' + s.dealerScore + ' pont):';
        document.getElementById('xLabel').textContent = 'X (Gép): ' + (s.xSeat ? s.xSeat.score : 0) + ' pont';
        document.getElementById('playerLabel').textContent = 'Játékos (Te): ' + (s.playerSeat ? s.playerSeat.score : 0) + ' pont';
        document.getElementById('zLabel').textContent = 'Z (Gép): ' + (s.zSeat ? s.zSeat.score : 0) + ' pont';
        const xSt = document.getElementById('xStatus');
        xSt.textContent = s.xSeat ? s.xSeat.status : '';
        xSt.className = 'seat-status ' + (s.xSeat ? s.xSeat.statusType : '');
        const pSt = document.getElementById('playerStatus');
        pSt.textContent = s.playerSeat ? s.playerSeat.status : '';
        pSt.className = 'seat-status ' + (s.playerSeat ? s.playerSeat.statusType : '');
        const zSt = document.getElementById('zStatus');
        zSt.textContent = s.zSeat ? s.zSeat.status : '';
        zSt.className = 'seat-status ' + (s.zSeat ? s.zSeat.statusType : '');
        document.getElementById('chipsLabel').textContent = 'Zseton: $' + s.chips;
        document.getElementById('betLabel').textContent = 'Tét: $' + s.currentBet;
        const banner = document.getElementById('banner');
        banner.textContent = s.message;
        banner.className = s.msgType;
        document.getElementById('btnDeck1').className = 'btn-deck' + (s.numDecks === 1 ? ' active' : '');
        document.getElementById('btnDeck4').className = 'btn-deck' + (s.numDecks === 4 ? ' active' : '');
        document.getElementById('btnDeck1').disabled = s.inRound;
        document.getElementById('btnDeck4').disabled = s.inRound;
        document.getElementById('betControls').style.display = s.inRound ? 'none' : 'flex';
        document.getElementById('actionControls').style.display = s.inRound ? 'flex' : 'none';
        document.getElementById('refillControls').style.display = s.gameOver ? 'flex' : 'none';
        document.getElementById('btnDouble').disabled = s.chips < s.currentBet || (s.playerSeat && s.playerSeat.hand && s.playerSeat.hand.length !== 2);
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
<?php
}
