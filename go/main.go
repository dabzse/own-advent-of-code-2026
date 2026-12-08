package main

import (
	"bufio"
	"fmt"
	"math/rand"
	"os"
	"strconv"
	"strings"
	"time"
)

// ANSI color codes
const (
	Reset  = "\033[0m"
	Bold   = "\033[1m"
	Dim    = "\033[2m"
	Red    = "\033[31m"
	Green  = "\033[32m"
	Yellow = "\033[33m"
	Cyan   = "\033[36m"
	White  = "\033[37m"
	Gray   = "\033[90m"
)

type Card struct {
	Rank string
	Suit string
}

func (c Card) Value() int {
	switch c.Rank {
	case "J", "Q", "K":
		return 10
	case "A":
		return 11
	default:
		v, _ := strconv.Atoi(c.Rank)
		return v
	}
}

func (c Card) Symbol() string {
	switch c.Suit {
	case "Spades":
		return "♠"
	case "Hearts":
		return "♥"
	case "Diamonds":
		return "♦"
	case "Clubs":
		return "♣"
	default:
		return "?"
	}
}

func (c Card) Color() string {
	if c.Suit == "Hearts" || c.Suit == "Diamonds" {
		return Red
	}
	return White
}

func (c Card) String() string {
	return c.Rank + c.Symbol()
}

type Deck struct {
	cards    []Card
	numDecks int
	rng      *rand.Rand
}

func NewDeck(numDecks int) *Deck {
	d := &Deck{
		numDecks: numDecks,
		rng:      rand.New(rand.NewSource(time.Now().UnixNano())),
	}
	d.Reset()
	return d
}

func (d *Deck) Reset() {
	d.cards = nil
	suits := []string{"Spades", "Hearts", "Diamonds", "Clubs"}
	ranks := []string{"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"}

	for i := 0; i < d.numDecks; i++ {
		for _, s := range suits {
			for _, r := range ranks {
				d.cards = append(d.cards, Card{Rank: r, Suit: s})
			}
		}
	}

	d.rng.Shuffle(len(d.cards), func(i, j int) {
		d.cards[i], d.cards[j] = d.cards[j], d.cards[i]
	})
}

func (d *Deck) Draw() Card {
	threshold := max(10, d.numDecks*12)
	if len(d.cards) < threshold {
		d.Reset()
	}
	card := d.cards[len(d.cards)-1]
	d.cards = d.cards[:len(d.cards)-1]
	return card
}

type Hand struct {
	cards []Card
}

func (h *Hand) Add(card Card) {
	h.cards = append(h.cards, card)
}

func (h *Hand) Clear() {
	h.cards = nil
}

func (h *Hand) Score() int {
	total := 0
	aces := 0
	for _, c := range h.cards {
		total += c.Value()
		if c.Rank == "A" {
			aces++
		}
	}
	for total > 21 && aces > 0 {
		total -= 10
		aces--
	}
	return total
}

func (h *Hand) IsBlackjack() bool {
	return len(h.cards) == 2 && h.Score() == 21
}

func (h *Hand) IsBusted() bool {
	return h.Score() > 21
}

func renderCards(cards []Card, hideSecond bool) string {
	if len(cards) == 0 {
		return ""
	}

	lines := make([]string, 5)
	for i, c := range cards {
		if i == 1 && hideSecond {
			lines[0] += fmt.Sprintf("%s┌─────┐%s ", Gray, Reset)
			lines[1] += fmt.Sprintf("%s│░░░░░│%s ", Gray, Reset)
			lines[2] += fmt.Sprintf("%s│░ ? ░│%s ", Gray, Reset)
			lines[3] += fmt.Sprintf("%s│░░░░░│%s ", Gray, Reset)
			lines[4] += fmt.Sprintf("%s└─────┘%s ", Gray, Reset)
		} else {
			col := c.Color()
			r := c.Rank
			s := c.Symbol()
			rLeft := fmt.Sprintf("%-2s", r)
			rRight := fmt.Sprintf("%2s", r)

			lines[0] += fmt.Sprintf("%s┌─────┐%s ", White, Reset)
			lines[1] += fmt.Sprintf("%s│%s%s   %s│%s ", White, col, rLeft, White, Reset)
			lines[2] += fmt.Sprintf("%s│  %s%s%s  │%s ", White, col, s, White, Reset)
			lines[3] += fmt.Sprintf("%s│   %s%s%s│%s ", White, col, rRight, White, Reset)
			lines[4] += fmt.Sprintf("%s└─────┘%s ", White, Reset)
		}
	}

	return strings.Join(lines, "\n") + "\n"
}

func printBanner() {
	fmt.Printf("%s%s\n", Cyan, Bold)
	fmt.Println("╔═════════════════════════════════════════════════════════════╗")
	fmt.Println("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║")
	fmt.Println("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║")
	fmt.Println("║               Blackjack kifizetés aránya: 3:2               ║")
	fmt.Println("╚═════════════════════════════════════════════════════════════╝")
	fmt.Println(Reset)
}

func readLine(reader *bufio.Reader, prompt string) string {
	fmt.Print(prompt)
	text, err := reader.ReadString('\n')
	if err != nil {
		return "q"
	}
	return strings.TrimSpace(text)
}

func selectDecks(reader *bufio.Reader) *Deck {
	raw := readLine(reader, "Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ")
	numDecks := 1
	if raw == "4" {
		numDecks = 4
	}
	fmt.Printf("%sKiválasztva: %d pakli (%d lap).%s\n", Green, numDecks, numDecks*52, Reset)
	return NewDeck(numDecks)
}

type DealerResult struct {
	score     int
	bust      bool
	blackjack bool
}

type Table struct {
	deck       *Deck
	xHand      *Hand
	player     *Hand
	zHand      *Hand
	dealer     *Hand
	chips      int
	currentBet int
}

func (t *Table) showTable(hideDealer bool) {
	fmt.Println("\n" + strings.Repeat("═", 65))
	if hideDealer {
		fmt.Printf("%sOsztó (Dealer) keze:%s [1 rejtett lap]\n", Bold, Reset)
		fmt.Print(renderCards(t.dealer.cards, true))
		if len(t.dealer.cards) >= 1 {
			v := t.dealer.cards[0]
			fmt.Printf("%sLátható lap: %s%s (%d pont)%s\n", Dim, v.Rank, v.Symbol(), v.Value(), Reset)
		}
	} else {
		fmt.Printf("%sOsztó (Dealer) keze:%s %s%d pont%s\n", Bold, Reset, Yellow, t.dealer.Score(), Reset)
		fmt.Print(renderCards(t.dealer.cards, false))
	}

	fmt.Println(strings.Repeat("-", 65))
	fmt.Printf("%sX (Gép):%s %s%d pont%s\n", Bold, Reset, Yellow, t.xHand.Score(), Reset)
	fmt.Print(renderCards(t.xHand.cards, false))

	fmt.Println(strings.Repeat("-", 65))
	fmt.Printf("%sJátékos (Te) keze:%s %s%d pont%s  |  %sTét: $%d%s\n", Bold, Reset, Yellow, t.player.Score(), Reset, Green, t.currentBet, Reset)
	fmt.Print(renderCards(t.player.cards, false))

	fmt.Println(strings.Repeat("-", 65))
	fmt.Printf("%sZ (Gép):%s %s%d pont%s\n", Bold, Reset, Yellow, t.zHand.Score(), Reset)
	fmt.Print(renderCards(t.zHand.cards, false))
	fmt.Println(strings.Repeat("═", 65))
}

func (t *Table) placeBet(reader *bufio.Reader) bool {
	fmt.Printf("\n%sEgyenleged (Chips): %s$%d%s\n", Bold, Green, t.chips, Reset)
	for {
		prompt := fmt.Sprintf("Add meg a téted (10 - %d, vagy 'q' kilépéshez) [alapértelmezett: 50]: ", t.chips)
		raw := readLine(reader, prompt)
		if strings.EqualFold(raw, "q") {
			return false
		}
		if raw == "" {
			t.currentBet = 50
			if t.chips < 50 {
				t.currentBet = t.chips
			}
			t.chips -= t.currentBet
			return true
		}

		bet, err := strconv.Atoi(raw)
		if err != nil {
			fmt.Printf("%sKérlek érvényes egész számot adj meg!%s\n", Red, Reset)
			continue
		}

		if bet < 10 {
			fmt.Printf("%sA minimális tét $10!%s\n", Red, Reset)
		} else if bet > t.chips {
			fmt.Printf("%sNincs elegendő zsetonod! Maximális tét: $%d%s\n", Red, t.chips, Reset)
		} else {
			t.currentBet = bet
			t.chips -= bet
			return true
		}
	}
}

func (t *Table) checkRebuy(reader *bufio.Reader) bool {
	if t.chips < 10 {
		fmt.Printf("\n%s%sElfogyott a zsetonod!%s\n", Red, Bold, Reset)
		rebuy := strings.ToLower(readLine(reader, "Szeretnél újratölteni $1000-t? (i/n) [i]: "))
		if rebuy == "" || rebuy == "i" || rebuy == "y" || rebuy == "igen" || rebuy == "yes" {
			t.chips = 1000
			fmt.Printf("%sEgyenleg feltöltve: $1000!%s\n", Green, Reset)
			return true
		}
		return false
	}
	return true
}

func botPlay(name string, deck *Deck, hand *Hand, dealerUpcardVal int) {
	fmt.Printf("\n%s--- %s (Gép) köre ---%s\n", Yellow, name, Reset)
	for hand.Score() < 21 {
		score := hand.Score()
		hit := false
		if score < 12 {
			hit = true
		} else if score <= 16 {
			hit = dealerUpcardVal >= 7
		} else {
			break
		}

		if hit {
			time.Sleep(500 * time.Millisecond)
			card := deck.Draw()
			hand.Add(card)
			fmt.Printf("%s lapot húz: %s%s%s (Összesen: %d pont)\n", name, card.Color(), card, Reset, hand.Score())
		} else {
			break
		}
	}

	if hand.IsBusted() {
		fmt.Printf("%s%s besokallt (%d pont)!%s\n", Red, name, hand.Score(), Reset)
	} else {
		fmt.Printf("%s%s megáll (%d pontnál).%s\n", Dim, name, hand.Score(), Reset)
	}
}

func (t *Table) handleHit() (bool, bool) {
	card := t.deck.Draw()
	t.player.Add(card)
	fmt.Printf("\nHúzott lapod: %s%s%s\n", card.Color(), card, Reset)
	t.showTable(true)

	if t.player.IsBusted() {
		fmt.Printf("\n%s%sBesokalltál (Bust)! Pontszám: %d. Vesztettél: -$%d%s\n", Red, Bold, t.player.Score(), t.currentBet, Reset)
		return true, true
	}
	if t.player.Score() == 21 {
		fmt.Printf("%sElérted a 21-et! Automatikus megállás.%s\n", Green, Reset)
		return true, false
	}
	return false, false
}

func (t *Table) handleDouble() bool {
	t.chips -= t.currentBet
	t.currentBet *= 2
	fmt.Printf("\n%sTét megduplázva! Új téted: $%d%s\n", Yellow, t.currentBet, Reset)
	card := t.deck.Draw()
	t.player.Add(card)
	fmt.Printf("Húzott lapod: %s%s%s\n", card.Color(), card, Reset)
	t.showTable(true)

	if t.player.IsBusted() {
		fmt.Printf("\n%s%sBesokalltál a duplázás után! Pontszám: %d. Vesztettél: -$%d%s\n", Red, Bold, t.player.Score(), t.currentBet, Reset)
		return true
	}
	return false
}

func buildTurnPrompt(canDouble bool) string {
	options := []string{"(H) Lapkérés [Hit]", "(S) Megállás [Stand]"}
	if canDouble {
		options = append(options, "(D) Duplázás [Double Down]")
	}
	return fmt.Sprintf("\nMit lépsz? [%s]: ", strings.Join(options, "/"))
}

func (t *Table) playerTurn(reader *bufio.Reader) bool {
	canDouble := (t.chips >= t.currentBet) && len(t.player.cards) == 2
	for {
		action := strings.ToLower(readLine(reader, buildTurnPrompt(canDouble)))
		switch action {
		case "h", "hit":
			canDouble = false
			ended, busted := t.handleHit()
			if ended {
				return busted
			}
		case "s", "stand":
			return false
		case "d", "double":
			if canDouble {
				return t.handleDouble()
			}
			fmt.Printf("%sÉrvénytelen választás!%s\n", Red, Reset)
		default:
			fmt.Printf("%sÉrvénytelen választás!%s\n", Red, Reset)
		}
	}
}

func (t *Table) dealerTurn() {
	fmt.Printf("\n%s%sAz osztó következik...%s\n", Cyan, Bold, Reset)
	t.showTable(false)

	for t.dealer.Score() < 17 {
		time.Sleep(600 * time.Millisecond)
		card := t.deck.Draw()
		t.dealer.Add(card)
		fmt.Printf("Az osztó húz egy lapot: %s%s%s\n", card.Color(), card, Reset)
		t.showTable(false)
	}
}

func seatOutcome(hand *Hand, d DealerResult, currentBet int) (string, int) {
	score := hand.Score()
	bj := hand.IsBlackjack()

	if hand.IsBusted() {
		return fmt.Sprintf("%sBesokallt (%d pont) - Vesztett%s", Red, score, Reset), 0
	}
	if bj && d.blackjack {
		return fmt.Sprintf("%sMindkét félnek Blackjackje van! Döntetlen (Push)!%s", Yellow, Reset), currentBet
	}
	if bj {
		profit := int(float64(currentBet) * 1.5)
		return fmt.Sprintf("%s%s★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!%s", Green, Bold, Reset), currentBet + profit
	}
	if d.blackjack {
		return fmt.Sprintf("%sAz osztónak Blackjackje van - Vesztett.%s", Red, Reset), 0
	}
	if d.bust {
		return fmt.Sprintf("%sNyert! Az osztó besokallt (%d vs %d).%s", Green, score, d.score, Reset), currentBet * 2
	}
	if score > d.score {
		return fmt.Sprintf("%sNyert! (%d vs %d).%s", Green, score, d.score, Reset), currentBet * 2
	}
	if d.score > score {
		return fmt.Sprintf("%sVesztett (%d vs %d).%s", Red, score, d.score, Reset), 0
	}
	return fmt.Sprintf("%sDöntetlen (Push, %d pont egyenlő).%s", Yellow, score, Reset), currentBet
}

func (t *Table) printSeatResult(name string, hand *Hand, d DealerResult, isHuman bool) {
	outcome, payout := seatOutcome(hand, d, t.currentBet)
	fmt.Printf("%s: %s\n", name, outcome)
	if isHuman {
		t.chips += payout
	}
}

func (t *Table) evaluateRound() {
	d := DealerResult{
		score:     t.dealer.Score(),
		bust:      t.dealer.IsBusted(),
		blackjack: t.dealer.IsBlackjack(),
	}

	fmt.Println("\n" + strings.Repeat("═", 25) + " ASZTAL EREDMÉNYEK " + strings.Repeat("═", 25))
	t.printSeatResult("X (Gép)", t.xHand, d, false)
	t.printSeatResult("Játékos (Te)", t.player, d, true)
	t.printSeatResult("Z (Gép)", t.zHand, d, false)
}

func (t *Table) playRound(reader *bufio.Reader) bool {
	if !t.checkRebuy(reader) {
		return false
	}

	t.currentBet = 0
	if !t.placeBet(reader) {
		return false
	}

	t.xHand.Clear()
	t.player.Clear()
	t.zHand.Clear()
	t.dealer.Clear()

	for i := 0; i < 2; i++ {
		t.xHand.Add(t.deck.Draw())
		t.player.Add(t.deck.Draw())
		t.zHand.Add(t.deck.Draw())
		t.dealer.Add(t.deck.Draw())
	}

	t.showTable(true)

	dealerUpcardVal := t.dealer.cards[0].Value()

	botPlay("X", t.deck, t.xHand, dealerUpcardVal)
	playerBusted := t.playerTurn(reader)
	botPlay("Z", t.deck, t.zHand, dealerUpcardVal)

	anyoneAlive := !t.xHand.IsBusted() || !playerBusted || !t.zHand.IsBusted()
	if anyoneAlive {
		t.dealerTurn()
	} else {
		t.showTable(false)
	}

	t.evaluateRound()
	return true
}

func main() {
	reader := bufio.NewReader(os.Stdin)

	printBanner()
	table := &Table{
		deck:   selectDecks(reader),
		xHand:  &Hand{},
		player: &Hand{},
		zHand:  &Hand{},
		dealer: &Hand{},
		chips:  1000,
	}

	for {
		if !table.playRound(reader) {
			break
		}
		fmt.Printf("\n%sJelenlegi egyenleged: %s$%d%s\n", Bold, Green, table.chips, Reset)
		ans := strings.ToLower(readLine(reader, "\nSzeretnél még egy kört játszani? (i/n) [i]: "))
		if ans == "n" || ans == "nem" || ans == "no" || ans == "q" {
			break
		}
	}

	fmt.Printf("\n%sKöszönjük a játékot! Végső egyenleged: $%d. Viszlát!%s\n\n", Cyan, table.chips, Reset)
}
