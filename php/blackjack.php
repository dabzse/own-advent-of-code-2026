<?php
declare(strict_types=1);

/**
 * Blackjack (21) - PHP CLI Implementation
 * Casino Multi-Player Table:
 * - 1 deck (52 cards) or 4 decks (208 cards) selectable
 * - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
 * - Dealer stands on 17+, Blackjack pays 3:2
 * - Hit, Stand, Double Down
 * - ANSI card graphics & bankroll management
 */

class Colors {
    public const RESET   = "\033[0m";
    public const BOLD    = "\033[1m";
    public const DIM     = "\033[2m";
    public const RED     = "\033[31m";
    public const GREEN   = "\033[32m";
    public const YELLOW  = "\033[33m";
    public const BLUE    = "\033[34m";
    public const MAGENTA = "\033[35m";
    public const CYAN    = "\033[36m";
    public const WHITE   = "\033[37m";
    public const GRAY    = "\033[90m";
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

    public function getColor(): string {
        return in_array($this->suit, ['Hearts', 'Diamonds'], true)
            ? Colors::RED
            : Colors::WHITE;
    }

    public function __toString(): string {
        return $this->rank . $this->getSymbol();
    }
}

class Deck {
    /** @var Card[] */
    private array $cards = [];

    public function __construct(public readonly int $numDecks = 1) {
        $this->reset();
    }

    public function reset(): void {
        $this->cards = [];
        $suits = ['Spades', 'Hearts', 'Diamonds', 'Clubs'];
        $ranks = ['2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A'];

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
    private array $cards = [];

    public function addCard(Card $card): void {
        $this->cards[] = $card;
    }

    public function clear(): void {
        $this->cards = [];
    }

    /** @return Card[] */
    public function getCards(): array {
        return $this->cards;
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

class BlackjackGame {
    private const PONT_SUFFIX = ' pont';

    private int $chips;
    private int $numDecks = 1;
    private Deck $deck;
    private Hand $dealerHand;
    private Hand $xHand;
    private Hand $playerHand;
    private Hand $zHand;
    private int $currentBet = 0;

    public function __construct(int $startingChips = 1000) {
        $this->chips = $startingChips;
        $this->deck = new Deck(1);
        $this->dealerHand = new Hand();
        $this->xHand = new Hand();
        $this->playerHand = new Hand();
        $this->zHand = new Hand();
    }

    private function readInput(string $prompt = ''): string {
        if (function_exists('readline')) {
            $input = readline($prompt);
            return $input !== false ? trim($input) : '';
        }
        echo $prompt;
        $line = fgets(STDIN);
        return $line !== false ? trim($line) : '';
    }

    private function renderCards(array $cards, bool $hideFirst = false): string {
        if (empty($cards)) {
            return '';
        }
        $lines = ['', '', '', '', ''];
        foreach ($cards as $i => $card) {
            if ($i === 1 && $hideFirst) {
                $lines[0] .= Colors::GRAY . "┌─────┐" . Colors::RESET . " ";
                $lines[1] .= Colors::GRAY . "│░░░░░│" . Colors::RESET . " ";
                $lines[2] .= Colors::GRAY . "│░ ? ░│" . Colors::RESET . " ";
                $lines[3] .= Colors::GRAY . "│░░░░░│" . Colors::RESET . " ";
                $lines[4] .= Colors::GRAY . "└─────┘" . Colors::RESET . " ";
            } else {
                $c = $card->getColor();
                $r = $card->rank;
                $s = $card->getSymbol();
                $rLeft = str_pad($r, 2, ' ', STR_PAD_RIGHT);
                $rRight = str_pad($r, 2, ' ', STR_PAD_LEFT);

                $lines[0] .= Colors::WHITE . "┌─────┐" . Colors::RESET . " ";
                $lines[1] .= Colors::WHITE . "│{$c}{$rLeft}   " . Colors::WHITE . "│" . Colors::RESET . " ";
                $lines[2] .= Colors::WHITE . "│  {$c}{$s}" . Colors::WHITE . "  │" . Colors::RESET . " ";
                $lines[3] .= Colors::WHITE . "│   {$c}{$rRight}" . Colors::WHITE . "│" . Colors::RESET . " ";
                $lines[4] .= Colors::WHITE . "└─────┘" . Colors::RESET . " ";
            }
        }
        return implode("\n", $lines);
    }

    public function printBanner(): void {
        echo Colors::CYAN . Colors::BOLD . "\n";
        echo "╔═════════════════════════════════════════════════════════════╗\n";
        echo "║                     ♠ ♥ BLACKJACK ♦ ♣                       ║\n";
        echo "║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║\n";
        echo "║               Blackjack kifizetés aránya: 3:2               ║\n";
        echo "╚═════════════════════════════════════════════════════════════╝\n";
        echo Colors::RESET . "\n";
    }

    public function selectDecks(): void {
        $raw = $this->readInput("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ");
        $this->numDecks = ($raw === '4') ? 4 : 1;
        $this->deck = new Deck($this->numDecks);
        $totalCards = $this->numDecks * 52;
        echo Colors::GREEN . "Kiválasztva: {$this->numDecks} pakli ({$totalCards} lap).\n" . Colors::RESET;
    }

    public function showTable(bool $hideDealer = true): void {
        echo "\n" . str_repeat("═", 65) . "\n";
        // Dealer hand
        if ($hideDealer) {
            echo Colors::BOLD . "Osztó (Dealer) keze:" . Colors::RESET . " [1 rejtett lap]\n";
            echo $this->renderCards($this->dealerHand->getCards(), true) . "\n";
            $cards = $this->dealerHand->getCards();
            if (!empty($cards)) {
                $visible = $cards[0];
                echo Colors::DIM . "Látható lap: {$visible->rank}{$visible->getSymbol()} ({$visible->getValue()} pont)" . Colors::RESET . "\n";
            }
        } else {
            echo Colors::BOLD . "Osztó (Dealer) keze:" . Colors::RESET . " " . Colors::YELLOW . $this->dealerHand->getScore() . self::PONT_SUFFIX . Colors::RESET . "\n";
            echo $this->renderCards($this->dealerHand->getCards(), false) . "\n";
        }

        echo str_repeat("-", 65) . "\n";
        // X hand
        echo Colors::BOLD . "X (Gép):" . Colors::RESET . " " . Colors::YELLOW . $this->xHand->getScore() . self::PONT_SUFFIX . Colors::RESET . "\n";
        echo $this->renderCards($this->xHand->getCards(), false) . "\n";

        echo str_repeat("-", 65) . "\n";
        // Player hand
        echo Colors::BOLD . "Játékos (Te) keze:" . Colors::RESET . " " . Colors::YELLOW . $this->playerHand->getScore() . self::PONT_SUFFIX . Colors::RESET . "  |  " . Colors::GREEN . "Tét: \${$this->currentBet}" . Colors::RESET . "\n";
        echo $this->renderCards($this->playerHand->getCards(), false) . "\n";

        echo str_repeat("-", 65) . "\n";
        // Z hand
        echo Colors::BOLD . "Z (Gép):" . Colors::RESET . " " . Colors::YELLOW . $this->zHand->getScore() . self::PONT_SUFFIX . Colors::RESET . "\n";
        echo $this->renderCards($this->zHand->getCards(), false) . "\n";

        echo str_repeat("═", 65) . "\n";
    }

    private function placeBet(): bool {
        echo "\n" . Colors::BOLD . "Egyenleged (Chips): " . Colors::GREEN . "\${$this->chips}" . Colors::RESET . "\n";
        while (true) {
            $raw = $this->readInput("Add meg a téted (10 - {$this->chips}, vagy 'q' kilépéshez) [alapértelmezett: 50]: ");
            if (strtolower($raw) === 'q') {
                return false;
            }
            if ($raw === '') {
                $bet = min(50, $this->chips);
            } elseif (!ctype_digit($raw)) {
                echo Colors::RED . "Kérlek érvényes egész számot adj meg!" . Colors::RESET . "\n";
                continue;
            } else {
                $bet = (int)$raw;
            }

            if ($bet < 10) {
                echo Colors::RED . "A minimális tét \$10!" . Colors::RESET . "\n";
            } elseif ($bet > $this->chips) {
                echo Colors::RED . "Nincs elegendő zsetonod! Maximális tét: \${$this->chips}" . Colors::RESET . "\n";
            } else {
                $this->currentBet = $bet;
                $this->chips -= $bet;
                return true;
            }
        }
    }

    private function checkRebuy(): bool {
        if ($this->chips < 10) {
            echo "\n" . Colors::RED . Colors::BOLD . "Elfogyott a zsetonod!" . Colors::RESET . "\n";
            $rebuy = strtolower($this->readInput("Szeretnél újratölteni \$1000-t? (i/n) [i]: "));
            if (in_array($rebuy, ['', 'i', 'y', 'igen', 'yes'], true)) {
                $this->chips = 1000;
                echo Colors::GREEN . "Egyenleg feltöltve: \$1000!\n" . Colors::RESET;
                return true;
            }
            return false;
        }
        return true;
    }

    private function botPlay(string $name, Hand $hand, int $dealerUpcardVal): void {
        echo "\n" . Colors::YELLOW . "--- {$name} (Gép) köre ---" . Colors::RESET . "\n";
        while ($hand->getScore() < 21) {
            $score = $hand->getScore();
            $hit = false;
            if ($score < 12) {
                $hit = true;
            } elseif ($score <= 16) {
                $hit = ($dealerUpcardVal >= 7);
            } else {
                break;
            }

            if ($hit) {
                usleep(500000);
                $card = $this->deck->draw();
                $hand->addCard($card);
                echo "{$name} lapot húz: " . $card->getColor() . (string)$card . Colors::RESET . " (Összesen: {$hand->getScore()} pont)\n";
            } else {
                break;
            }
        }

        if ($hand->isBusted()) {
            echo Colors::RED . "{$name} besokallt ({$hand->getScore()} pont)!\n" . Colors::RESET;
        } else {
            echo Colors::DIM . "{$name} megáll ({$hand->getScore()} pontnál).\n" . Colors::RESET;
        }
    }

    private function handleHit(): array {
        $card = $this->deck->draw();
        $this->playerHand->addCard($card);
        echo "\nHúzott lapod: " . $card->getColor() . (string)$card . Colors::RESET . "\n";
        $this->showTable(true);

        if ($this->playerHand->isBusted()) {
            echo "\n" . Colors::RED . Colors::BOLD . "Besokalltál (Bust)! Pontszám: {$this->playerHand->getScore()}. Vesztettél: -\${$this->currentBet}" . Colors::RESET . "\n";
            return ['ended' => true, 'busted' => true];
        }
        if ($this->playerHand->getScore() === 21) {
            echo Colors::GREEN . "Elérted a 21-et! Automatikus megállás.\n" . Colors::RESET;
            return ['ended' => true, 'busted' => false];
        }
        return ['ended' => false, 'busted' => false];
    }

    private function handleDouble(): bool {
        $this->chips -= $this->currentBet;
        $this->currentBet *= 2;
        echo "\n" . Colors::YELLOW . "Tét megduplázva! Új téted: \${$this->currentBet}" . Colors::RESET . "\n";
        $card = $this->deck->draw();
        $this->playerHand->addCard($card);
        echo "Húzott lapod: " . $card->getColor() . (string)$card . Colors::RESET . "\n";
        $this->showTable(true);

        if ($this->playerHand->isBusted()) {
            echo "\n" . Colors::RED . Colors::BOLD . "Besokalltál a duplázás után! Pontszám: {$this->playerHand->getScore()}. Vesztettél: -\${$this->currentBet}" . Colors::RESET . "\n";
            return true;
        }
        return false;
    }

    private function playerTurn(): bool {
        $canDouble = ($this->chips >= $this->currentBet) && (count($this->playerHand->getCards()) === 2);
        while (true) {
            $options = ['(H) Lapkérés [Hit]', '(S) Megállás [Stand]'];
            if ($canDouble) {
                $options[] = '(D) Duplázás [Double Down]';
            }

            $action = strtolower($this->readInput("\nMit lépsz? [" . implode('/', $options) . "]: "));

            switch ($action) {
                case 'h':
                case 'hit':
                    $canDouble = false;
                    $res = $this->handleHit();
                    if ($res['ended']) {
                        return $res['busted'];
                    }
                    break;
                case 's':
                case 'stand':
                    return false;
                case 'd':
                case 'double':
                    if ($canDouble) {
                        return $this->handleDouble();
                    }
                    echo Colors::RED . "Nem duplázhatsz!\n" . Colors::RESET;
                    break;
                default:
                    echo Colors::RED . "Érvénytelen választás!\n" . Colors::RESET;
                    break;
            }
        }
    }

    private function dealerTurn(): void {
        echo "\n" . Colors::CYAN . Colors::BOLD . "Az osztó következik...\n" . Colors::RESET;
        $this->showTable(false);

        while ($this->dealerHand->getScore() < 17) {
            usleep(600000);
            $card = $this->deck->draw();
            $this->dealerHand->addCard($card);
            echo "Az osztó húz egy lapot: " . $card->getColor() . (string)$card . Colors::RESET . "\n";
            $this->showTable(false);
        }
    }

    /**
     * @return array{0: string, 1: int}
     */
    private function computeSeatOutcome(int $score, bool $busted, bool $bj, int $dScore, bool $dBust, bool $dBj): array {
        if ($busted) {
            $outcome = [Colors::RED . "Besokallt ({$score} pont) - Vesztett" . Colors::RESET, 0];
        } elseif ($bj && $dBj) {
            $outcome = [Colors::YELLOW . "Mindkét félnek Blackjackje van! Döntetlen (Push)!" . Colors::RESET, $this->currentBet];
        } elseif ($bj) {
            $profit = (int)($this->currentBet * 1.5);
            $outcome = [Colors::GREEN . Colors::BOLD . "★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!" . Colors::RESET, $this->currentBet + $profit];
        } elseif ($dBj) {
            $outcome = [Colors::RED . "Az osztónak Blackjackje van - Vesztett." . Colors::RESET, 0];
        } elseif ($dBust) {
            $outcome = [Colors::GREEN . "Nyert! Az osztó besokallt ({$score} vs {$dScore})." . Colors::RESET, $this->currentBet * 2];
        } elseif ($score > $dScore) {
            $outcome = [Colors::GREEN . "Nyert! ({$score} vs {$dScore})." . Colors::RESET, $this->currentBet * 2];
        } elseif ($dScore > $score) {
            $outcome = [Colors::RED . "Vesztett ({$score} vs {$dScore})." . Colors::RESET, 0];
        } else {
            $outcome = [Colors::YELLOW . "Döntetlen (Push, {$score} pont egyenlő)." . Colors::RESET, $this->currentBet];
        }
        return $outcome;
    }

    private function printSeatResult(string $name, Hand $hand, int $dScore, bool $dBust, bool $dBj, bool $isHuman): void {
        [$message, $payout] = $this->computeSeatOutcome(
            $hand->getScore(),
            $hand->isBusted(),
            $hand->isBlackjack(),
            $dScore,
            $dBust,
            $dBj
        );
        echo "{$name}: {$message}\n";
        if ($isHuman) {
            $this->chips += $payout;
        }
    }

    private function evaluateRound(): void {
        $dScore = $this->dealerHand->getScore();
        $dBust = $this->dealerHand->isBusted();
        $dBj = $this->dealerHand->isBlackjack();

        echo "\n" . str_repeat("═", 25) . " ASZTAL EREDMÉNYEK " . str_repeat("═", 25) . "\n";
        $this->printSeatResult('X (Gép)', $this->xHand, $dScore, $dBust, $dBj, false);
        $this->printSeatResult('Játékos (Te)', $this->playerHand, $dScore, $dBust, $dBj, true);
        $this->printSeatResult('Z (Gép)', $this->zHand, $dScore, $dBust, $dBj, false);
    }

    public function playRound(): bool {
        if (!$this->checkRebuy() || !$this->placeBet()) {
            return false;
        }

        $this->dealerHand->clear();
        $this->xHand->clear();
        $this->playerHand->clear();
        $this->zHand->clear();

        // Deal 2 cards each: X, Player, Z, Dealer
        $this->xHand->addCard($this->deck->draw());
        $this->playerHand->addCard($this->deck->draw());
        $this->zHand->addCard($this->deck->draw());
        $this->dealerHand->addCard($this->deck->draw());

        $this->xHand->addCard($this->deck->draw());
        $this->playerHand->addCard($this->deck->draw());
        $this->zHand->addCard($this->deck->draw());
        $this->dealerHand->addCard($this->deck->draw());

        $this->showTable(true);

        $dealerUpcardVal = $this->dealerHand->getCards()[0]->getValue();

        // Bot X plays turn
        $this->botPlay('X', $this->xHand, $dealerUpcardVal);

        // Player plays turn
        $playerBusted = $this->playerTurn();

        // Bot Z plays turn
        $this->botPlay('Z', $this->zHand, $dealerUpcardVal);

        // Dealer plays turn if anyone is alive
        $anyoneAlive = !$this->xHand->isBusted() || !$playerBusted || !$this->zHand->isBusted();
        if ($anyoneAlive) {
            $this->dealerTurn();
        } else {
            $this->showTable(false);
        }

        $this->evaluateRound();
        return true;
    }

    public function start(): void {
        $this->printBanner();
        $this->selectDecks();

        while (true) {
            if (!$this->playRound()) {
                break;
            }

            echo "\n" . Colors::BOLD . "Jelenlegi egyenleged: " . Colors::GREEN . "\${$this->chips}" . Colors::RESET . "\n";
            $ans = strtolower($this->readInput("\nSzeretnél még egy kört játszani? (i/n) [i]: "));
            if (in_array($ans, ['n', 'nem', 'no', 'q'], true)) {
                break;
            }
        }
        echo "\n" . Colors::CYAN . "Köszönjük a játékot! Végső egyenleged: \${$this->chips}. Viszlát!\n" . Colors::RESET . "\n";
    }
}

if (php_sapi_name() === 'cli' && realpath($_SERVER['SCRIPT_FILENAME'] ?? '') === realpath(__FILE__)) {
    (new BlackjackGame())->start();
}
