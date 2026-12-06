/**
 * Blackjack (21) - TypeScript CLI Implementation
 * Classic Casino Rules with Multi-player Table:
 * - Selectable shoe: 1 deck (52 cards, default) or 4 decks (208 cards)
 * - 3 players at table: X (Bot), You (Player), Z (Bot) vs Dealer
 * - Blackjack pays 3:2, Dealer stands on 17+
 * - Hit, Stand, Double Down
 * - ANSI card graphics & bankroll management
 */

import { stdin as input, stdout as output } from 'node:process';

// ANSI color codes
const Colors = {
    Reset: "\x1b[0m",
    Bold: "\x1b[1m",
    Dim: "\x1b[2m",
    Red: "\x1b[31m",
    Green: "\x1b[32m",
    Yellow: "\x1b[33m",
    Cyan: "\x1b[36m",
    White: "\x1b[37m",
    Gray: "\x1b[90m"
} as const;

type Suit = "Spades" | "Hearts" | "Diamonds" | "Clubs";
type Rank = "2" | "3" | "4" | "5" | "6" | "7" | "8" | "9" | "10" | "J" | "Q" | "K" | "A";

const SUIT_SYMBOLS: Record<Suit, string> = {
    Spades: "♠",
    Hearts: "♥",
    Diamonds: "♦",
    Clubs: "♣"
};

const SUITS: Suit[] = ["Spades", "Hearts", "Diamonds", "Clubs"];
const RANKS: Rank[] = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"];

class Card {
    constructor(public readonly rank: Rank, public readonly suit: Suit) {}

    get value(): number {
        if (this.rank === "J" || this.rank === "Q" || this.rank === "K") {
            return 10;
        }
        if (this.rank === "A") {
            return 11;
        }
        return Number.parseInt(this.rank, 10);
    }

    get symbol(): string {
        return SUIT_SYMBOLS[this.suit];
    }

    get color(): string {
        return (this.suit === "Hearts" || this.suit === "Diamonds") ? Colors.Red : Colors.White;
    }

    toString(): string {
        return `${this.rank}${this.symbol}`;
    }
}

class Deck {
    private cards: Card[] = [];

    constructor(public numDecks = 1) {
        this.reset();
    }

    setDecks(numDecks: number): void {
        this.numDecks = numDecks;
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
            if (c.rank === "A") {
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

function renderCards(cards: Card[], hideFirst = false): string {
    if (cards.length === 0) return "";

    const lines = ["", "", "", "", ""];
    for (let i = 0; i < cards.length; i++) {
        const card = cards[i]!;
        if (i === 1 && hideFirst) {
            lines[0] += `${Colors.Gray}┌─────┐${Colors.Reset} `;
            lines[1] += `${Colors.Gray}│░░░░░│${Colors.Reset} `;
            lines[2] += `${Colors.Gray}│░ ? ░│${Colors.Reset} `;
            lines[3] += `${Colors.Gray}│░░░░░│${Colors.Reset} `;
            lines[4] += `${Colors.Gray}└─────┘${Colors.Reset} `;
        } else {
            const col = card.color;
            const r = card.rank;
            const s = card.symbol;
            const rLeft = r.padEnd(2, " ");
            const rRight = r.padStart(2, " ");

            lines[0] += `${Colors.White}┌─────┐${Colors.Reset} `;
            lines[1] += `${Colors.White}│${col}${rLeft}   ${Colors.White}│${Colors.Reset} `;
            lines[2] += `${Colors.White}│  ${col}${s}${Colors.White}  │${Colors.Reset} `;
            lines[3] += `${Colors.White}│   ${col}${rRight}${Colors.White}│${Colors.Reset} `;
            lines[4] += `${Colors.White}└─────┘${Colors.Reset} `;
        }
    }

    return lines.join("\n") + "\n";
}

const sleep = (ms: number) => new Promise(resolve => setTimeout(resolve, ms));

class LineReader {
    private buffer = "";
    private readonly queue: string[] = [];
    private pending: ((line: string) => void) | null = null;
    private ended = false;

    constructor() {
        input.setEncoding("utf8");
        input.on("data", (chunk: string) => this.handleData(chunk));
        input.on("end", () => this.handleEnd());
    }

    private handleData(chunk: string): void {
        this.buffer += chunk;
        const parts = this.buffer.split(/\r?\n/);
        this.buffer = parts.pop() ?? "";
        for (const line of parts) {
            if (this.pending) {
                const resolve = this.pending;
                this.pending = null;
                resolve(line);
            } else {
                this.queue.push(line);
            }
        }
    }

    private handleEnd(): void {
        this.ended = true;
        if (this.buffer.length > 0) {
            this.queue.push(this.buffer);
            this.buffer = "";
        }
        if (this.pending) {
            const resolve = this.pending;
            this.pending = null;
            resolve(this.queue.shift() ?? "");
        }
    }

    question(prompt: string): Promise<string> {
        output.write(prompt);
        if (this.queue.length > 0) {
            return Promise.resolve(this.queue.shift()!);
        }
        if (this.ended) {
            return Promise.resolve("");
        }
        return new Promise((resolve) => {
            this.pending = resolve;
        });
    }

    close(): void {
        input.pause();
    }
}

class BlackjackGame {
    private chips: number;
    private numDecks = 1;
    private readonly deck = new Deck(1);
    private readonly dealerHand = new Hand();
    private readonly xHand = new Hand();
    private readonly playerHand = new Hand();
    private readonly zHand = new Hand();
    private currentBet = 0;
    private readonly rl = new LineReader();

    constructor(startingChips = 1000) {
        this.chips = startingChips;
    }

    printBanner(): void {
        console.log(`${Colors.Cyan}${Colors.Bold}`);
        console.log("╔═════════════════════════════════════════════════════════════╗");
        console.log("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║");
        console.log("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║");
        console.log("║               Blackjack kifizetés aránya: 3:2               ║");
        console.log("╚═════════════════════════════════════════════════════════════╝");
        console.log(Colors.Reset);
    }

    async selectDecks(): Promise<void> {
        const ans = (await this.rl.question(`Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: `)).trim();
        this.numDecks = ans === "4" ? 4 : 1;
        this.deck.setDecks(this.numDecks);
        console.log(`${Colors.Green}Kiválasztva: ${this.numDecks} pakli (${this.numDecks * 52} lap).${Colors.Reset}`);
    }

    showTable(hideDealer = true): void {
        console.log("\n" + "═".repeat(65));
        if (hideDealer) {
            console.log(`${Colors.Bold}Osztó (Dealer) keze:${Colors.Reset} [1 rejtett lap]`);
            process.stdout.write(renderCards(this.dealerHand.cards, true));
            if (this.dealerHand.cards.length >= 1) {
                const visible = this.dealerHand.cards[0]!;
                console.log(`${Colors.Dim}Látható lap: ${visible.rank}${visible.symbol} (${visible.value} pont)${Colors.Reset}`);
            }
        } else {
            console.log(`${Colors.Bold}Osztó (Dealer) keze:${Colors.Reset} ${Colors.Yellow}${this.dealerHand.score} pont${Colors.Reset}`);
            process.stdout.write(renderCards(this.dealerHand.cards, false));
        }

        console.log("-".repeat(65));
        console.log(`${Colors.Bold}X (Gép):${Colors.Reset} ${Colors.Yellow}${this.xHand.score} pont${Colors.Reset}`);
        process.stdout.write(renderCards(this.xHand.cards, false));

        console.log("-".repeat(65));
        console.log(`${Colors.Bold}Játékos (Te) keze:${Colors.Reset} ${Colors.Yellow}${this.playerHand.score} pont${Colors.Reset}  |  ${Colors.Green}Tét: $${this.currentBet}${Colors.Reset}`);
        process.stdout.write(renderCards(this.playerHand.cards, false));

        console.log("-".repeat(65));
        console.log(`${Colors.Bold}Z (Gép):${Colors.Reset} ${Colors.Yellow}${this.zHand.score} pont${Colors.Reset}`);
        process.stdout.write(renderCards(this.zHand.cards, false));
        console.log("═".repeat(65));
    }

    async promptBet(): Promise<boolean> {
        const raw = (await this.rl.question(`Add meg a téted (10 - ${this.chips}, vagy 'q' kilépéshez) [alapértelmezett: 50]: `)).trim();
        if (raw.toLowerCase() === "q") return false;
        if (raw === "") {
            this.currentBet = Math.min(50, this.chips);
            this.chips -= this.currentBet;
            return true;
        }

        const bet = Number.parseInt(raw, 10);
        if (Number.isNaN(bet)) {
            console.log(`${Colors.Red}Kérlek érvényes egész számot adj meg!${Colors.Reset}`);
            return this.promptBet();
        }
        if (bet < 10) {
            console.log(`${Colors.Red}A minimális tét $10!${Colors.Reset}`);
            return this.promptBet();
        }
        if (bet > this.chips) {
            console.log(`${Colors.Red}Nincs elegendő zsetonod! Maximális tét: $${this.chips}${Colors.Reset}`);
            return this.promptBet();
        }
        this.currentBet = bet;
        this.chips -= bet;
        return true;
    }

    async placeBet(): Promise<boolean> {
        console.log(`\n${Colors.Bold}Egyenleged (Chips): ${Colors.Green}$${this.chips}${Colors.Reset}`);
        return this.promptBet();
    }

    async checkRebuy(): Promise<boolean> {
        if (this.chips < 10) {
            console.log(`\n${Colors.Red}${Colors.Bold}Elfogyott a zsetonod!${Colors.Reset}`);
            const rebuy = (await this.rl.question("Szeretnél újratölteni $1000-t? (i/n) [i]: ")).trim().toLowerCase();
            if (["", "i", "y", "igen", "yes"].includes(rebuy)) {
                this.chips = 1000;
                console.log(`${Colors.Green}Egyenleg feltöltve: $1000!${Colors.Reset}`);
                return true;
            }
            return false;
        }
        return true;
    }

    private shouldBotHit(score: number, dealerUpcardValue: number): boolean {
        return score < 12 || (score <= 16 && dealerUpcardValue >= 7);
    }

    private async botPlayStep(name: string, hand: Hand, dealerUpcardValue: number): Promise<void> {
        const score = hand.score;
        if (score >= 21 || !this.shouldBotHit(score, dealerUpcardValue)) {
            return;
        }
        await sleep(500);
        const card = this.deck.draw();
        hand.add(card);
        console.log(`${name} lapot húz: ${card.color}${card}${Colors.Reset} (Összesen: ${hand.score} pont)`);
        await this.botPlayStep(name, hand, dealerUpcardValue);
    }

    async botPlay(name: string, hand: Hand, dealerUpcardValue: number): Promise<void> {
        console.log(`\n${Colors.Yellow}--- ${name} (Gép) köre ---${Colors.Reset}`);
        await this.botPlayStep(name, hand, dealerUpcardValue);

        if (hand.isBusted) {
            console.log(`${Colors.Red}${name} besokallt (${hand.score} pont)!${Colors.Reset}`);
        } else {
            console.log(`${Colors.Dim}${name} megáll (${hand.score} pontnál).${Colors.Reset}`);
        }
    }

    handleHit(): { ended: boolean; busted: boolean } {
        const card = this.deck.draw();
        this.playerHand.add(card);
        console.log(`\nHúzott lapod: ${card.color}${card}${Colors.Reset}`);
        this.showTable(true);

        if (this.playerHand.isBusted) {
            console.log(`\n${Colors.Red}${Colors.Bold}Besokalltál (Bust)! Pontszám: ${this.playerHand.score}. Vesztettél: -$${this.currentBet}${Colors.Reset}`);
            return { ended: true, busted: true };
        }
        if (this.playerHand.score === 21) {
            console.log(`${Colors.Green}Elérted a 21-et! Automatikus megállás.${Colors.Reset}`);
            return { ended: true, busted: false };
        }
        return { ended: false, busted: false };
    }

    handleDouble(): boolean {
        this.chips -= this.currentBet;
        this.currentBet *= 2;
        console.log(`\n${Colors.Yellow}Tét megduplázva! Új téted: $${this.currentBet}${Colors.Reset}`);
        const card = this.deck.draw();
        this.playerHand.add(card);
        console.log(`Húzott lapod: ${card.color}${card}${Colors.Reset}`);
        this.showTable(true);

        if (this.playerHand.isBusted) {
            console.log(`\n${Colors.Red}${Colors.Bold}Besokalltál a duplázás után! Pontszám: ${this.playerHand.score}. Vesztettél: -$${this.currentBet}${Colors.Reset}`);
            return true;
        }
        return false;
    }

    async playerTurn(canDouble = this.chips >= this.currentBet && this.playerHand.cards.length === 2): Promise<boolean> {
        const options = ["(H) Lapkérés [Hit]", "(S) Megállás [Stand]"];
        if (canDouble) options.push("(D) Duplázás [Double Down]");
        const prompt = `\nMit lépsz? [${options.join("/")}]: `;
        const action = (await this.rl.question(prompt)).trim().toLowerCase();

        switch (action) {
            case "h":
            case "hit": {
                const { ended, busted } = this.handleHit();
                if (ended) return busted;
                return this.playerTurn(false);
            }
            case "s":
            case "stand":
                return false;
            case "d":
            case "double":
                if (canDouble) {
                    return this.handleDouble();
                }
                console.log(`${Colors.Red}Érvénytelen választás!${Colors.Reset}`);
                return this.playerTurn(canDouble);
            default:
                console.log(`${Colors.Red}Érvénytelen választás!${Colors.Reset}`);
                return this.playerTurn(canDouble);
        }
    }

    private async dealerDrawStep(): Promise<void> {
        if (this.dealerHand.score >= 17) {
            return;
        }
        await sleep(600);
        const card = this.deck.draw();
        this.dealerHand.add(card);
        console.log(`Az osztó húz egy lapot: ${card.color}${card}${Colors.Reset}`);
        this.showTable(false);
        await this.dealerDrawStep();
    }

    async dealerTurn(): Promise<void> {
        console.log(`\n${Colors.Cyan}${Colors.Bold}Az osztó következik...${Colors.Reset}`);
        this.showTable(false);
        await this.dealerDrawStep();
    }

    evaluateRound(): void {
        const dScore = this.dealerHand.score;
        const dBust = this.dealerHand.isBusted;
        const dBj = this.dealerHand.isBlackjack;

        console.log("\n" + "═".repeat(25) + " ASZTAL EREDMÉNYEK " + "═".repeat(25));
        this.printSeatResult("X (Gép)", this.xHand, dScore, dBust, dBj, false);
        this.printSeatResult("Játékos (Te)", this.playerHand, dScore, dBust, dBj, true);
        this.printSeatResult("Z (Gép)", this.zHand, dScore, dBust, dBj, false);
    }

    private computeSeatOutcome(
        score: number,
        isBusted: boolean,
        bj: boolean,
        dScore: number,
        dBust: boolean,
        dBj: boolean
    ): { message: string; payout: number } {
        if (isBusted) {
            return { message: `${Colors.Red}Besokallt (${score} pont) - Vesztett${Colors.Reset}`, payout: 0 };
        }
        if (bj && dBj) {
            return { message: `${Colors.Yellow}Mindkét félnek Blackjackje van! Döntetlen (Push)!${Colors.Reset}`, payout: this.currentBet };
        }
        if (bj) {
            const profit = Math.floor(this.currentBet * 1.5);
            return { message: `${Colors.Green}${Colors.Bold}★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!${Colors.Reset}`, payout: this.currentBet + profit };
        }
        if (dBj) {
            return { message: `${Colors.Red}Az osztónak Blackjackje van - Vesztett.${Colors.Reset}`, payout: 0 };
        }
        if (dBust) {
            return { message: `${Colors.Green}Nyert! Az osztó besokallt (${score} vs ${dScore}).${Colors.Reset}`, payout: this.currentBet * 2 };
        }
        if (score > dScore) {
            return { message: `${Colors.Green}Nyert! (${score} vs ${dScore}).${Colors.Reset}`, payout: this.currentBet * 2 };
        }
        if (dScore > score) {
            return { message: `${Colors.Red}Vesztett (${score} vs ${dScore}).${Colors.Reset}`, payout: 0 };
        }
        return { message: `${Colors.Yellow}Döntetlen (Push, ${score} pont egyenlő).${Colors.Reset}`, payout: this.currentBet };
    }

    private printSeatResult(name: string, hand: Hand, dScore: number, dBust: boolean, dBj: boolean, isHuman: boolean): void {
        const { message, payout } = this.computeSeatOutcome(
            hand.score, hand.isBusted, hand.isBlackjack, dScore, dBust, dBj
        );
        console.log(`${name}: ${message}`);
        if (isHuman) {
            this.chips += payout;
        }
    }

    async playRound(): Promise<boolean> {
        if (!(await this.checkRebuy()) || !(await this.placeBet())) return false;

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

        this.showTable(true);

        const dealerUpcardVal = this.dealerHand.cards[0]!.value;

        // Bot X plays turn
        await this.botPlay("X", this.xHand, dealerUpcardVal);

        // Player plays turn
        const playerBusted = await this.playerTurn();

        // Bot Z plays turn
        await this.botPlay("Z", this.zHand, dealerUpcardVal);

        // Dealer plays turn if anyone is alive
        const anyoneAlive = !this.xHand.isBusted || !playerBusted || !this.zHand.isBusted;
        if (anyoneAlive) {
            await this.dealerTurn();
        } else {
            this.showTable(false);
        }

        this.evaluateRound();
        return true;
    }

    private async runGameLoop(): Promise<void> {
        const continueGame = await this.playRound();
        if (!continueGame) return;
        console.log(`\n${Colors.Bold}Jelenlegi egyenleged: ${Colors.Green}$${this.chips}${Colors.Reset}`);
        const ans = (await this.rl.question("\nSzeretnél még egy kört játszani? (i/n) [i]: ")).trim().toLowerCase();
        if (!["n", "nem", "no", "q"].includes(ans)) {
            await this.runGameLoop();
        }
    }

    async start(): Promise<void> {
        this.printBanner();
        await this.selectDecks();
        await this.runGameLoop();
        console.log(`\n${Colors.Cyan}Köszönjük a játékot! Végső egyenleged: $${this.chips}. Viszlát!\n${Colors.Reset}`);
        this.rl.close();
    }
}

const game = new BlackjackGame();
await game.start();
