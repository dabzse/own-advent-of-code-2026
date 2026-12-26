/**
 * ==============================================================================
 * Blackjack (21) - TypeScript Web GUI Implementation
 * Classic Casino Rules with Multi-player Table:
 *   - Selectable shoe: 1 deck (52 cards, default) or 4 decks (208 cards)
 *   - 3 players at table: X (Bot), You (Player), Z (Bot) vs Dealer
 *   - Blackjack pays 3:2, Dealer stands on 17+
 *   - Hit, Stand, Double Down
 *   - In-process HTTP server served via standard library node:http
 *   - Run: cd typescript && tsc && node dist/gui.js
 *   - Open: http://localhost:<port>
 * ==============================================================================
 */

import * as http from 'node:http';
import { exec } from 'node:child_process';
import process from 'node:process';

type Suit = 'Spades' | 'Hearts' | 'Diamonds' | 'Clubs';
type Rank = '2' | '3' | '4' | '5' | '6' | '7' | '8' | '9' | '10' | 'J' | 'Q' | 'K' | 'A';

const SUIT_SYMBOLS: Record<Suit, string> = {
    Spades: '♠',
    Hearts: '♥',
    Diamonds: '♦',
    Clubs: '♣',
};

const SUITS: Suit[] = ['Spades', 'Hearts', 'Diamonds', 'Clubs'];
const RANKS: Rank[] = ['2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A'];

interface CardData {
    rank: string;
    suit: string;
    symbol: string;
    isRed: boolean;
}

class Card {
    constructor(public readonly rank: Rank, public readonly suit: Suit) {}

    get value(): number {
        if (this.rank === 'J' || this.rank === 'Q' || this.rank === 'K') {
            return 10;
        }
        if (this.rank === 'A') {
            return 11;
        }
        return Number.parseInt(this.rank, 10);
    }

    get symbol(): string {
        return SUIT_SYMBOLS[this.suit];
    }

    get isRed(): boolean {
        return this.suit === 'Hearts' || this.suit === 'Diamonds';
    }

    toJSON(): CardData {
        return {
            rank: this.rank,
            suit: this.suit,
            symbol: this.symbol,
            isRed: this.isRed,
        };
    }
}

class Deck {
    private cards: Card[] = [];

    constructor(public numDecks: number = 1) {
        this.reset();
    }

    reset(): void {
        this.cards = [];
        for (let d = 0; d < this.numDecks; d++) {
            for (const suit of SUITS) {
                for (const rank of RANKS) {
                    this.cards.push(new Card(rank, suit));
                }
            }
        }

        // Fisher-Yates shuffle
        for (let i = this.cards.length - 1; i > 0; i--) {
            const j = Math.floor(Math.random() * (i + 1));
            const temp = this.cards[i]!;
            this.cards[i] = this.cards[j]!;
            this.cards[j] = temp;
        }
    }

    draw(): Card {
        const minCards = this.numDecks === 1 ? 15 : 20;
        if (this.cards.length < minCards) {
            this.reset();
        }
        return this.cards.pop()!;
    }
}

class Hand {
    public cards: Card[] = [];

    add(card: Card): void {
        this.cards.push(card);
    }

    clear(): void {
        this.cards = [];
    }

    get score(): number {
        let total = 0;
        let aces = 0;
        for (const c of this.cards) {
            total += c.value;
            if (c.rank === 'A') {
                aces++;
            }
        }
        while (total > 21 && aces > 0) {
            total -= 10;
            aces--;
        }
        return total;
    }

    get isBlackjack(): boolean {
        return this.cards.length === 2 && this.score === 21;
    }

    get isBusted(): boolean {
        return this.score > 21;
    }
}

type SeatStatusType = 'win' | 'lose' | 'push' | 'active' | '';
type MessageType = 'win' | 'lose' | 'push' | 'info';

interface SeatData {
    name: string;
    hand: CardData[];
    score: number;
    status: string;
    statusType: SeatStatusType;
}

interface GameSnapshot {
    dealerHand: CardData[];
    dealerScore: number;
    xSeat: SeatData;
    playerSeat: SeatData;
    zSeat: SeatData;
    chips: number;
    currentBet: number;
    numDecks: number;
    inRound: boolean;
    hideDealer: boolean;
    gameOver: boolean;
    message: string;
    msgType: MessageType;
}

class GameState {
    public numDecks = 1;
    public deck = new Deck(1);
    public readonly dealerHand = new Hand();
    public readonly xHand = new Hand();
    public readonly playerHand = new Hand();
    public readonly zHand = new Hand();

    public statusX = 'Várakozás...';
    public statusXType: SeatStatusType = '';
    public statusPlayer = 'Várakozás...';
    public statusPlayerType: SeatStatusType = '';
    public statusZ = 'Várakozás...';
    public statusZType: SeatStatusType = '';

    public chips = 1000;
    public currentBet = 50;
    public inRound = false;
    public hideDealer = true;
    public gameOver = false;
    public message = 'Válassz paklit, tegyél tétet és kattints az Osztás gombra!';
    public msgType: MessageType = 'info';

    setDecks(count: number): void {
        if (this.inRound) return;
        this.numDecks = count === 4 ? 4 : 1;
        this.deck = new Deck(this.numDecks);
        this.message = `Beállítva: ${this.numDecks} pakli (${this.numDecks * 52} lap).`;
        this.msgType = 'info';
    }

    actionDeal(): void {
        if (this.chips < 10) {
            this.message = 'Nincs elég zsetonod! Kattints az Újratöltés gombra.';
            this.msgType = 'lose';
            this.gameOver = true;
            return;
        }

        if (this.currentBet > this.chips) {
            this.currentBet = this.chips;
        }
        this.chips -= this.currentBet;
        this.inRound = true;
        this.hideDealer = true;
        this.gameOver = false;

        this.dealerHand.clear();
        this.xHand.clear();
        this.playerHand.clear();
        this.zHand.clear();

        // Deal 2 cards each
        this.xHand.add(this.deck.draw());
        this.playerHand.add(this.deck.draw());
        this.zHand.add(this.deck.draw());
        this.dealerHand.add(this.deck.draw());

        this.xHand.add(this.deck.draw());
        this.playerHand.add(this.deck.draw());
        this.zHand.add(this.deck.draw());
        this.dealerHand.add(this.deck.draw());

        const dealerUpcardVal = this.dealerHand.cards[0]!.value;
        this.playBot(this.xHand, dealerUpcardVal);

        const xScore = this.xHand.score;
        if (xScore > 21) {
            this.statusX = `Besokallt (${xScore})`;
            this.statusXType = 'lose';
        } else {
            this.statusX = `Megállt (${xScore} pont)`;
            this.statusXType = '';
        }

        this.statusPlayer = 'Te következel!';
        this.statusPlayerType = 'active';
        this.statusZ = 'Várakozás...';
        this.statusZType = '';

        this.message = 'Te következel! Hit, Stand vagy Double?';
        this.msgType = 'info';

        if (this.playerHand.isBlackjack || this.dealerHand.isBlackjack) {
            this.endRound();
        }
    }

    private playBot(hand: Hand, dealerUpcardValue: number): void {
        while (hand.score < 21) {
            const score = hand.score;
            let hit = false;
            if (score < 12) {
                hit = true;
            } else if (score <= 16) {
                hit = (dealerUpcardValue >= 7);
            } else {
                break;
            }

            if (hit) {
                hand.add(this.deck.draw());
            } else {
                break;
            }
        }
    }

    actionHit(): void {
        if (!this.inRound) return;

        this.playerHand.add(this.deck.draw());
        if (this.playerHand.score >= 21) {
            this.endRound();
        }
    }

    actionStand(): void {
        if (!this.inRound) return;
        this.endRound();
    }

    actionDouble(): void {
        if (!this.inRound || this.playerHand.cards.length !== 2 || this.chips < this.currentBet) {
            return;
        }
        this.chips -= this.currentBet;
        this.currentBet *= 2;
        this.playerHand.add(this.deck.draw());
        this.endRound();
    }

    actionBet(delta: number): void {
        if (this.inRound) return;

        let next = Math.max(10, this.currentBet + delta);
        if (next > this.chips) {
            next = Math.max(10, this.chips);
        }
        this.currentBet = next;
    }

    actionRefill(): void {
        this.chips = 1000;
        this.gameOver = false;
        this.message = 'Újratöltve: $1000! Jó játékot!';
        this.msgType = 'info';
    }

    private evaluateSeat(hand: Hand, dScore: number, dBust: boolean, dBj: boolean): { text: string; type: 'win' | 'lose' | 'push' } {
        const score = hand.score;
        const bj = hand.isBlackjack;

        if (hand.isBusted) {
            return { text: `Besokallt (${score})`, type: 'lose' };
        }
        if (bj && dBj) {
            return { text: 'Blackjack! Döntetlen', type: 'push' };
        }
        if (bj) {
            return { text: '★ BLACKJACK! ★', type: 'win' };
        }
        if (dBj) {
            return { text: 'Osztó BJ – Vesztett', type: 'lose' };
        }
        if (dBust) {
            return { text: `Nyert! (${score})`, type: 'win' };
        }
        if (score > dScore) {
            return { text: `Nyert! (${score} vs ${dScore})`, type: 'win' };
        }
        if (score < dScore) {
            return { text: `Vesztett (${score} vs ${dScore})`, type: 'lose' };
        }
        return { text: `Döntetlen (${score})`, type: 'push' };
    }

    endRound(): void {
        this.inRound = false;
        this.hideDealer = false;

        const dealerUpcardVal = this.dealerHand.cards[0]!.value;
        this.playBot(this.zHand, dealerUpcardVal);

        const pScore = this.playerHand.score;
        const xScore = this.xHand.score;
        const zScore = this.zHand.score;

        const anyAlive = pScore <= 21 || xScore <= 21 || zScore <= 21;
        if (anyAlive) {
            while (this.dealerHand.score < 17) {
                this.dealerHand.add(this.deck.draw());
            }
        }

        const dScore = this.dealerHand.score;
        const dBust = this.dealerHand.isBusted;
        const dBj = this.dealerHand.isBlackjack;
        const pBj = this.playerHand.isBlackjack;

        // Evaluate X
        const resX = this.evaluateSeat(this.xHand, dScore, dBust, dBj);
        this.statusX = resX.text;
        this.statusXType = resX.type;

        // Evaluate Z
        const resZ = this.evaluateSeat(this.zHand, dScore, dBust, dBj);
        this.statusZ = resZ.text;
        this.statusZType = resZ.type;

        // Evaluate Player
        if (pScore > 21) {
            this.message = `Besokalltál (${pScore})! Vesztettél: -$${this.currentBet}.`;
            this.msgType = 'lose';
            this.statusPlayer = `Besokalltál (-$${this.currentBet})`;
            this.statusPlayerType = 'lose';
        } else if (pBj && dBj) {
            this.message = 'Mindkét félnek Blackjackje van! Döntetlen (Push)!';
            this.msgType = 'push';
            this.statusPlayer = 'Blackjack! Döntetlen';
            this.statusPlayerType = 'push';
            this.chips += this.currentBet;
        } else if (pBj) {
            const profit = Math.floor(this.currentBet * 1.5);
            this.message = `★ BLACKJACK! ★ Nyertél: +$${profit}!`;
            this.msgType = 'win';
            this.statusPlayer = `★ Blackjack! ★ (+${profit})`;
            this.statusPlayerType = 'win';
            this.chips += this.currentBet + profit;
        } else if (dBj) {
            this.message = `Az osztónak Blackjackje van! Vesztettél: -$${this.currentBet}.`;
            this.msgType = 'lose';
            this.statusPlayer = `Osztó BJ (-$${this.currentBet})`;
            this.statusPlayerType = 'lose';
        } else if (dBust) {
            this.message = `Az osztó besokallt (${dScore})! Nyertél: +$${this.currentBet}!`;
            this.msgType = 'win';
            this.statusPlayer = `Nyertél! (+$${this.currentBet})`;
            this.statusPlayerType = 'win';
            this.chips += this.currentBet * 2;
        } else if (pScore > dScore) {
            this.message = `Nyertél (${pScore} vs ${dScore})! Nyeremény: +$${this.currentBet}!`;
            this.msgType = 'win';
            this.statusPlayer = `Nyertél! (+$${this.currentBet})`;
            this.statusPlayerType = 'win';
            this.chips += this.currentBet * 2;
        } else if (dScore > pScore) {
            this.message = `Az osztó nyert (${dScore} vs ${pScore})! Vesztettél: -$${this.currentBet}.`;
            this.msgType = 'lose';
            this.statusPlayer = `Vesztettél (-$${this.currentBet})`;
            this.statusPlayerType = 'lose';
        } else {
            this.message = `Döntetlen (Push, ${pScore} pont)! Tét visszajár.`;
            this.msgType = 'push';
            this.statusPlayer = 'Döntetlen (Push)';
            this.statusPlayerType = 'push';
            this.chips += this.currentBet;
        }

        if (this.chips < 10) {
            this.gameOver = true;
        }
    }

    snapshot(): GameSnapshot {
        let dCards: CardData[] = [];
        let dScore = 0;

        if (this.hideDealer && this.dealerHand.cards.length >= 2) {
            dCards = [
                this.dealerHand.cards[0]!.toJSON(),
                { rank: '?', suit: 'hidden', symbol: '?', isRed: false },
            ];
            dScore = this.dealerHand.cards[0]!.value;
        } else {
            dCards = this.dealerHand.cards.map((c) => c.toJSON());
            dScore = this.dealerHand.score;
        }

        return {
            dealerHand: dCards,
            dealerScore: dScore,
            xSeat: {
                name: 'X (Gép)',
                hand: this.xHand.cards.map((c) => c.toJSON()),
                score: this.xHand.score,
                status: this.statusX,
                statusType: this.statusXType,
            },
            playerSeat: {
                name: 'Játékos (Te)',
                hand: this.playerHand.cards.map((c) => c.toJSON()),
                score: this.playerHand.score,
                status: this.statusPlayer,
                statusType: this.statusPlayerType,
            },
            zSeat: {
                name: 'Z (Gép)',
                hand: this.zHand.cards.map((c) => c.toJSON()),
                score: this.zHand.score,
                status: this.statusZ,
                statusType: this.statusZType,
            },
            chips: this.chips,
            currentBet: this.currentBet,
            numDecks: this.numDecks,
            inRound: this.inRound,
            hideDealer: this.hideDealer,
            gameOver: this.gameOver,
            message: this.message,
            msgType: this.msgType,
        };
    }
}

// Embedded HTML Page

const HTML_PAGE = `<!DOCTYPE html>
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
         display: flex; flex-direction: column; align-items: center; min-height: 100vh; padding: 16px; }
  h1 { color: #f3e5ab; margin: 12px 0 4px; font-size: 1.6em; }
  .subtitle { color: #a3c9a8; font-size: 0.85em; margin-bottom: 12px; }

  .table { background: linear-gradient(180deg, #0d4a2b 0%, #072e1a 100%);
           border: 2px solid #d4af37; border-radius: 12px; width: 960px; max-width: 96vw;
           padding: 16px 20px; min-height: 380px; box-shadow: 0 8px 24px rgba(0,0,0,0.5);
           display: flex; flex-direction: column; gap: 16px; }
  
  .dealer-container { align-self: center; width: 100%; max-width: 440px; background: rgba(0,0,0,0.25);
                      border: 1px solid rgba(212,175,55,0.35); border-radius: 10px; padding: 10px 16px; }
  .section-label { color: #f3e5ab; font-weight: bold; font-size: 0.95em; margin-bottom: 6px; }
  .hand { display: flex; gap: 8px; flex-wrap: wrap; min-height: 100px; align-items: flex-start; }

  .players-row { display: grid; grid-template-columns: 1fr 1.15fr 1fr; gap: 12px; width: 100%; }
  @media (max-width: 768px) { .players-row { grid-template-columns: 1fr; } }

  .seat-box { background: rgba(0,0,0,0.25); border: 1px solid rgba(255,255,255,0.2);
              border-radius: 10px; padding: 10px 14px; min-height: 150px; display: flex;
              flex-direction: column; justify-content: space-between; }
  .seat-box.player-box { border: 2px solid #d4af37; background: rgba(212,175,55,0.08); box-shadow: 0 0 12px rgba(212,175,55,0.2); }

  .seat-status { font-size: 0.82rem; font-weight: bold; min-height: 1.2em; margin-top: 6px; text-align: center; color: #cfd8dc; }
  .seat-status.win { color: #81c784; }
  .seat-status.lose { color: #ef5350; }
  .seat-status.push { color: #ffca28; }
  .seat-status.active { color: #4fc3f7; }

  .card { width: 64px; height: 92px; border-radius: 6px; position: relative;
          box-shadow: 2px 3px 6px rgba(0,0,0,0.4); flex-shrink: 0; }
  .card.face { background: #fff; border: 1px solid #b0bec5; }
  .card.back { background: #1a253a; border: 2px solid #fff; display: flex;
               align-items: center; justify-content: center; }
  .card.back .back-sym { font-size: 24px; color: #4a607a; }
  .card .top-left { position: absolute; top: 4px; left: 6px; font-size: 11px; font-weight: bold; line-height: 1.1; }
  .card .center { position: absolute; top: 50%; left: 50%; transform: translate(-50%, -50%);
                  font-size: 24px; }
  .card .bottom-right { position: absolute; bottom: 4px; right: 6px; font-size: 11px;
                        font-weight: bold; transform: rotate(180deg); line-height: 1.1; }
  .card.red { color: #d32f2f; }
  .card.black { color: #212121; }

  #banner { font-weight: bold; font-size: 1.05em; margin: 10px 0; min-height: 1.5em; text-align: center; }
  .win { color: #66bb6a; } .lose { color: #ef5350; } .push { color: #ffca28; } .info { color: #fff; }

  .status { display: flex; justify-content: space-between; align-items: center; width: 960px; max-width: 96vw;
            padding: 0 8px; margin-bottom: 8px; flex-wrap: wrap; gap: 8px; }
  .chips { color: #81c784; font-weight: bold; font-size: 1em; }
  .bet-label { color: #f3e5ab; font-weight: bold; font-size: 1em; }

  .deck-selector { display: flex; align-items: center; gap: 6px; }
  .deck-selector span { font-size: 0.85rem; color: #cfd8dc; }
  .btn-deck { background: rgba(0,0,0,0.45); border: 1px solid #d4af37; color: #fff; padding: 4px 12px;
              border-radius: 14px; cursor: pointer; font-size: 0.8rem; }
  .btn-deck.active { background: #d4af37; color: #000; font-weight: bold; }

  .controls { display: flex; gap: 8px; margin-bottom: 14px; flex-wrap: wrap; justify-content: center; }
  button { font-size: 0.9em; font-weight: bold; padding: 8px 16px; border: none; border-radius: 6px;
           cursor: pointer; transition: filter 0.15s; }
  button:hover { filter: brightness(1.15); }
  button:disabled { opacity: 0.45; cursor: default; filter: none; }
  .btn-bet { background: #37474f; color: #fff; }
  .btn-deal { background: #d4af37; color: #000; padding: 8px 24px; }
  .btn-hit { background: #2e7d32; color: #fff; padding: 8px 20px; }
  .btn-stand { background: #c62828; color: #fff; padding: 8px 20px; }
  .btn-double { background: #0277bd; color: #fff; padding: 8px 20px; }
  .btn-refill { background: #6a1b9a; color: #fff; padding: 8px 24px; }
</style>
</head>
<body>
  <h1>♠ BLACKJACK CASINO ♦</h1>
  <div class="subtitle" id="subtitle">Osztó 17-nél megáll • Blackjack 3:2 • Asztal: [X] - [Te] - [Z]</div>

  <div class="table">
    <div class="dealer-container">
      <div class="section-label" id="dealerLabel">Osztó keze (? pont):</div>
      <div class="hand" id="dealerHand"></div>
    </div>

    <div class="players-row">
      <div class="seat-box" id="seatX">
        <div class="section-label" id="labelX">X (Gép) - 0 pont:</div>
        <div class="hand" id="handX"></div>
        <div class="seat-status" id="statusX">Várakozás...</div>
      </div>

      <div class="seat-box player-box" id="seatPlayer">
        <div class="section-label" id="labelPlayer">Játékos (Te) - 0 pont:</div>
        <div class="hand" id="handPlayer"></div>
        <div class="seat-status" id="statusPlayer">Várakozás...</div>
      </div>

      <div class="seat-box" id="seatZ">
        <div class="section-label" id="labelZ">Z (Gép) - 0 pont:</div>
        <div class="hand" id="handZ"></div>
        <div class="seat-status" id="statusZ">Várakozás...</div>
      </div>
    </div>
  </div>

  <div id="banner" class="info">Válassz paklit, tegyél tétet és kattints az Osztás gombra!</div>

  <div class="status">
    <span class="chips" id="chipsLabel">Zseton: $1000</span>
    <div class="deck-selector">
      <span>Pakli:</span>
      <button class="btn-deck active" id="btnDeck1" onclick="doAction('deck','count=1')">1 pakli (52)</button>
      <button class="btn-deck" id="btnDeck4" onclick="doAction('deck','count=4')">4 pakli (208)</button>
    </div>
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
  // Dealer
  document.getElementById('dealerHand').innerHTML = (s.dealerHand || []).map(renderCard).join('');
  document.getElementById('dealerLabel').textContent = 'Osztó keze (' + s.dealerScore + ' pont):';

  // Seats
  document.getElementById('handX').innerHTML = (s.xSeat.hand || []).map(renderCard).join('');
  document.getElementById('labelX').textContent = 'X (Gép) - ' + s.xSeat.score + ' pont:';
  document.getElementById('statusX').textContent = s.xSeat.status;
  document.getElementById('statusX').className = 'seat-status ' + s.xSeat.statusType;

  document.getElementById('handPlayer').innerHTML = (s.playerSeat.hand || []).map(renderCard).join('');
  document.getElementById('labelPlayer').textContent = 'Játékos (Te) - ' + s.playerSeat.score + ' pont:';
  document.getElementById('statusPlayer').textContent = s.playerSeat.status;
  document.getElementById('statusPlayer').className = 'seat-status ' + s.playerSeat.statusType;

  document.getElementById('handZ').innerHTML = (s.zSeat.hand || []).map(renderCard).join('');
  document.getElementById('labelZ').textContent = 'Z (Gép) - ' + s.zSeat.score + ' pont:';
  document.getElementById('statusZ').textContent = s.zSeat.status;
  document.getElementById('statusZ').className = 'seat-status ' + s.zSeat.statusType;

  // Status
  document.getElementById('chipsLabel').textContent = 'Zseton: $' + s.chips;
  document.getElementById('betLabel').textContent = 'Tét: $' + s.currentBet;

  document.getElementById('btnDeck1').className = 'btn-deck' + (s.numDecks === 1 ? ' active' : '');
  document.getElementById('btnDeck4').className = 'btn-deck' + (s.numDecks === 4 ? ' active' : '');
  document.getElementById('subtitle').textContent = 'Osztó 17-nél megáll • Blackjack 3:2 • ' + s.numDecks + ' pakli (' + (s.numDecks * 52) + ' lap)';

  const banner = document.getElementById('banner');
  banner.textContent = s.message;
  banner.className = s.msgType;

  document.getElementById('betControls').style.display = s.inRound ? 'none' : 'flex';
  document.getElementById('actionControls').style.display = s.inRound ? 'flex' : 'none';
  document.getElementById('refillControls').style.display = s.gameOver ? 'flex' : 'none';
  document.getElementById('btnDouble').disabled = s.chips < s.currentBet || (s.playerSeat.hand && s.playerSeat.hand.length !== 2);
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
</html>`;

function getOpenCommand(platform: string, url: string): string | null {
    if (platform === 'linux') {
        return `/usr/bin/xdg-open "${url}"`;
    }
    if (platform === 'darwin') {
        return `/usr/bin/open "${url}"`;
    }
    if (platform === 'win32') {
        return `cmd.exe /c start "" "${url}"`;
    }
    return null;
}

function openBrowser(url: string): void {
    const cmd = getOpenCommand(process.platform, url);
    if (!cmd) return;
    exec(cmd, () => {});
}

function parseQuery(urlStr: string): URLSearchParams {
    const qIndex = urlStr.indexOf('?');
    if (qIndex === -1) {
        return new URLSearchParams();
    }
    return new URLSearchParams(urlStr.substring(qIndex));
}

function getPath(urlStr: string): string {
    const qIndex = urlStr.indexOf('?');
    if (qIndex === -1) {
        return urlStr;
    }
    return urlStr.substring(0, qIndex);
}

const HEADER_CONTENT_TYPE = 'Content-Type';
const MIME_JSON = 'application/json; charset=utf-8';
const MIME_HTML = 'text/html; charset=utf-8';

function main(): void {
    const game = new GameState();

    const server = http.createServer((req, res) => {
        const urlStr = req.url ?? '/';
        const pathname = getPath(urlStr);

        if (pathname === '/') {
            res.writeHead(200, { [HEADER_CONTENT_TYPE]: MIME_HTML });
            res.end(HTML_PAGE);
            return;
        }

        if (pathname === '/api/state') {
            res.writeHead(200, { [HEADER_CONTENT_TYPE]: MIME_JSON });
            res.end(JSON.stringify(game.snapshot()));
            return;
        }

        if (pathname === '/api/action') {
            const query = parseQuery(urlStr);
            const action = query.get('action') ?? '';

            switch (action) {
                case 'deal':
                    game.actionDeal();
                    break;
                case 'hit':
                    game.actionHit();
                    break;
                case 'stand':
                    game.actionStand();
                    break;
                case 'double':
                    game.actionDouble();
                    break;
                case 'bet': {
                    const delta = Number.parseInt(query.get('delta') ?? '0', 10);
                    game.actionBet(Number.isNaN(delta) ? 0 : delta);
                    break;
                }
                case 'deck': {
                    const count = Number.parseInt(query.get('count') ?? '1', 10);
                    game.setDecks(count);
                    break;
                }
                case 'refill':
                    game.actionRefill();
                    break;
                default:
                    break;
            }

            res.writeHead(200, { [HEADER_CONTENT_TYPE]: MIME_JSON });
            res.end(JSON.stringify(game.snapshot()));
            return;
        }

        res.writeHead(404);
        res.end('Not Found');
    });

    server.listen(0, '127.0.0.1', () => {
        const addr = server.address();
        if (typeof addr === 'object' && addr !== null) {
            const url = `http://127.0.0.1:${addr.port}`;
            console.log('♠ ♥ Blackjack Casino (21) ♦ ♣');
            console.log(`TypeScript GUI elérhető: ${url}`);
            console.log('Nyomj Ctrl+C billentyűt a kilépéshez.');
            setTimeout(() => openBrowser(url), 300);
        }
    });
}

main();
