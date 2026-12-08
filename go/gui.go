//go:build ignore

/*
Blackjack (21) - Go Web GUI Implementation
Casino Multi-Player Table:
  - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
  - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
  - Blackjack pays 3:2, Dealer stands on 17+
  - Hit, Stand, Double Down
  - Web-based UI served via Go stdlib net/http
  - Run: cd go && go run gui.go
*/

package main

import (
	"encoding/json"
	"fmt"
	"log"
	"math/rand"
	"net"
	"net/http"
	"os/exec"
	"runtime"
	"strconv"
	"sync"
	"time"
)

// Card & Shoe

type card struct {
	Rank   string `json:"rank"`
	Suit   string `json:"suit"`
	Symbol string `json:"symbol"`
	IsRed  bool   `json:"isRed"`
}

func newCard(rank, suit string) card {
	sym := "♠"
	switch suit {
	case "Hearts":
		sym = "♥"
	case "Diamonds":
		sym = "♦"
	case "Clubs":
		sym = "♣"
	}
	return card{
		Rank:   rank,
		Suit:   suit,
		Symbol: sym,
		IsRed:  suit == "Hearts" || suit == "Diamonds",
	}
}

func (c card) value() int {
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

type shoe struct {
	cards    []card
	numDecks int
	rng      *rand.Rand
}

func newShoe(numDecks int) *shoe {
	s := &shoe{numDecks: numDecks, rng: rand.New(rand.NewSource(time.Now().UnixNano()))}
	s.reset(numDecks)
	return s
}

func (s *shoe) reset(numDecks int) {
	s.numDecks = numDecks
	suits := []string{"Spades", "Hearts", "Diamonds", "Clubs"}
	ranks := []string{"2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"}
	s.cards = make([]card, 0, numDecks*52)
	for d := 0; d < numDecks; d++ {
		for _, su := range suits {
			for _, r := range ranks {
				s.cards = append(s.cards, newCard(r, su))
			}
		}
	}
	s.rng.Shuffle(len(s.cards), func(i, j int) { s.cards[i], s.cards[j] = s.cards[j], s.cards[i] })
}

func (s *shoe) draw() card {
	threshold := max(10, s.numDecks*12)
	if len(s.cards) < threshold {
		s.reset(s.numDecks)
	}
	c := s.cards[len(s.cards)-1]
	s.cards = s.cards[:len(s.cards)-1]
	return c
}

func calcScore(hand []card) int {
	total, aces := 0, 0
	for _, c := range hand {
		total += c.value()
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

func isBlackjack(hand []card) bool {
	return len(hand) == 2 && calcScore(hand) == 21
}

// Game state

type seatSnapshot struct {
	Name       string `json:"name"`
	Hand       []card `json:"hand"`
	Score      int    `json:"score"`
	Status     string `json:"status"`
	StatusType string `json:"statusType"`
}

type gameState struct {
	mu               sync.Mutex
	sh               *shoe
	DealerHand       []card
	XHand            []card
	PlayerHand       []card
	ZHand            []card
	NumDecks         int
	Chips            int
	CurrentBet       int
	InRound          bool
	HideDealer       bool
	Message          string
	MsgType          string
	GameOver         bool
	XStatus          string
	XStatusType      string
	PlayerStatus     string
	PlayerStatusType string
	ZStatus          string
	ZStatusType      string
}

type gameSnapshot struct {
	DealerHand  []card       `json:"dealerHand"`
	DealerScore int          `json:"dealerScore"`
	XSeat       seatSnapshot `json:"xSeat"`
	PlayerSeat  seatSnapshot `json:"playerSeat"`
	ZSeat       seatSnapshot `json:"zSeat"`
	Chips       int          `json:"chips"`
	CurrentBet  int          `json:"currentBet"`
	NumDecks    int          `json:"numDecks"`
	InRound     bool         `json:"inRound"`
	HideDealer  bool         `json:"hideDealer"`
	Message     string       `json:"message"`
	MsgType     string       `json:"msgType"`
	GameOver    bool         `json:"gameOver"`
}

var game = &gameState{
	sh:         newShoe(1),
	NumDecks:   1,
	Chips:      1000,
	CurrentBet: 50,
	Message:    "Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!",
	MsgType:    "info",
}

func nonNilCards(cards []card) []card {
	if cards == nil {
		return []card{}
	}
	return append([]card(nil), cards...)
}

func (g *gameState) snapshot() gameSnapshot {
	snap := gameSnapshot{
		XSeat: seatSnapshot{
			Name:       "X (Gép)",
			Hand:       nonNilCards(g.XHand),
			Score:      calcScore(g.XHand),
			Status:     g.XStatus,
			StatusType: g.XStatusType,
		},
		PlayerSeat: seatSnapshot{
			Name:       "Játékos (Te)",
			Hand:       nonNilCards(g.PlayerHand),
			Score:      calcScore(g.PlayerHand),
			Status:     g.PlayerStatus,
			StatusType: g.PlayerStatusType,
		},
		ZSeat: seatSnapshot{
			Name:       "Z (Gép)",
			Hand:       nonNilCards(g.ZHand),
			Score:      calcScore(g.ZHand),
			Status:     g.ZStatus,
			StatusType: g.ZStatusType,
		},
		Chips:      g.Chips,
		CurrentBet: g.CurrentBet,
		NumDecks:   g.NumDecks,
		InRound:    g.InRound,
		HideDealer: g.HideDealer,
		Message:    g.Message,
		MsgType:    g.MsgType,
		GameOver:   g.GameOver,
	}
	if g.HideDealer && len(g.DealerHand) >= 2 {
		snap.DealerHand = []card{g.DealerHand[0], {Rank: "?", Suit: "hidden", Symbol: "?", IsRed: false}}
		snap.DealerScore = g.DealerHand[0].value()
	} else {
		snap.DealerHand = nonNilCards(g.DealerHand)
		snap.DealerScore = calcScore(g.DealerHand)
	}
	return snap
}

func (g *gameState) botPlay(hand *[]card, dealerUpcardVal int) {
	for calcScore(*hand) < 21 {
		score := calcScore(*hand)
		hit := false
		if score < 12 {
			hit = true
		} else if score <= 16 {
			hit = dealerUpcardVal >= 7
		} else {
			break
		}
		if hit {
			*hand = append(*hand, g.sh.draw())
		} else {
			break
		}
	}
}

func evaluateBotSeat(hand []card, dScore int, dBust, dBj bool) (string, string) {
	score := calcScore(hand)
	bj := isBlackjack(hand)

	if score > 21 {
		return fmt.Sprintf("Besokallt (%d) - Vesztett", score), "lose"
	}
	if bj && dBj {
		return "Blackjack Push!", "push"
	}
	if bj {
		return "★ Blackjack Nyert! ★", "win"
	}
	if dBj {
		return "Osztó BJ - Vesztett", "lose"
	}
	if dBust || score > dScore {
		return fmt.Sprintf("Nyert (%d vs %d)", score, dScore), "win"
	}
	if dScore > score {
		return fmt.Sprintf("Vesztett (%d vs %d)", score, dScore), "lose"
	}
	return fmt.Sprintf("Döntetlen (%d)", score), "push"
}

func (g *gameState) endRound() {
	g.InRound = false
	g.HideDealer = false

	dealerUpcardVal := g.DealerHand[0].value()
	g.botPlay(&g.ZHand, dealerUpcardVal)

	anyoneAlive := calcScore(g.XHand) <= 21 || calcScore(g.PlayerHand) <= 21 || calcScore(g.ZHand) <= 21
	if anyoneAlive {
		for calcScore(g.DealerHand) < 17 {
			g.DealerHand = append(g.DealerHand, g.sh.draw())
		}
	}

	dScore := calcScore(g.DealerHand)
	dBust := dScore > 21
	dBj := isBlackjack(g.DealerHand)

	g.XStatus, g.XStatusType = evaluateBotSeat(g.XHand, dScore, dBust, dBj)
	g.ZStatus, g.ZStatusType = evaluateBotSeat(g.ZHand, dScore, dBust, dBj)

	pScore := calcScore(g.PlayerHand)
	pBj := isBlackjack(g.PlayerHand)

	switch {
	case pScore > 21:
		g.Message = fmt.Sprintf("Besokalltál (%d)! Vesztettél: -$%d.", pScore, g.CurrentBet)
		g.MsgType = "lose"
		g.PlayerStatus = fmt.Sprintf("Besokallt (%d) - Vesztett", pScore)
		g.PlayerStatusType = "lose"
	case pBj && dBj:
		g.Message = "Mindkét félnek Blackjackje van! Döntetlen (Push)!"
		g.MsgType = "push"
		g.Chips += g.CurrentBet
		g.PlayerStatus = "Blackjack Döntetlen (Push)"
		g.PlayerStatusType = "push"
	case pBj:
		profit := int(float64(g.CurrentBet) * 1.5)
		g.Message = fmt.Sprintf("★ BLACKJACK! ★ Nyertél: +$%d!", profit)
		g.MsgType = "win"
		g.Chips += g.CurrentBet + profit
		g.PlayerStatus = "★ BLACKJACK Nyert (3:2) ★"
		g.PlayerStatusType = "win"
	case dBj:
		g.Message = fmt.Sprintf("Az osztónak Blackjackje van! Vesztettél: -$%d.", g.CurrentBet)
		g.MsgType = "lose"
		g.PlayerStatus = "Osztó Blackjack - Vesztett"
		g.PlayerStatusType = "lose"
	case dBust:
		g.Message = fmt.Sprintf("Az osztó besokallt (%d)! Nyertél: +$%d!", dScore, g.CurrentBet)
		g.MsgType = "win"
		g.Chips += g.CurrentBet * 2
		g.PlayerStatus = fmt.Sprintf("Nyert! Osztó besokallt (%d)", dScore)
		g.PlayerStatusType = "win"
	case pScore > dScore:
		g.Message = fmt.Sprintf("Nyertél (%d vs %d)! Nyeremény: +$%d!", pScore, dScore, g.CurrentBet)
		g.MsgType = "win"
		g.Chips += g.CurrentBet * 2
		g.PlayerStatus = fmt.Sprintf("Nyert (%d vs %d)", pScore, dScore)
		g.PlayerStatusType = "win"
	case dScore > pScore:
		g.Message = fmt.Sprintf("Az osztó nyert (%d vs %d)! Vesztettél: -$%d.", dScore, pScore, g.CurrentBet)
		g.MsgType = "lose"
		g.PlayerStatus = fmt.Sprintf("Vesztett (%d vs %d)", pScore, dScore)
		g.PlayerStatusType = "lose"
	default:
		g.Message = fmt.Sprintf("Döntetlen (Push, %d pont)! Tét visszajár.", pScore)
		g.MsgType = "push"
		g.Chips += g.CurrentBet
		g.PlayerStatus = fmt.Sprintf("Döntetlen Push (%d)", pScore)
		g.PlayerStatusType = "push"
	}

	if g.Chips < 10 {
		g.GameOver = true
	}
}

// HTTP handlers & Actions

const (
	headerContentType = "Content-Type"
	appJSON           = "application/json"
)

func writeJSON(w http.ResponseWriter, data any) {
	w.Header().Set(headerContentType, appJSON)
	json.NewEncoder(w).Encode(data)
}

func (g *gameState) actionDeck(countStr string) {
	if g.InRound {
		return
	}
	count, err := strconv.Atoi(countStr)
	if err != nil || (count != 1 && count != 4) {
		return
	}
	g.NumDecks = count
	g.sh.reset(count)
	g.Message = fmt.Sprintf("Pakliméret beállítva: %d pakli (%d lap).", count, count*52)
	g.MsgType = "info"
}

func (g *gameState) actionDeal() {
	if g.Chips < 10 {
		g.Message = "Nincs elég zsetonod! Kattints az Újratöltés gombra."
		g.MsgType = "lose"
		g.GameOver = true
		return
	}
	if g.CurrentBet > g.Chips {
		g.CurrentBet = g.Chips
	}
	g.Chips -= g.CurrentBet
	g.InRound = true
	g.HideDealer = true
	g.GameOver = false

	g.XHand = []card{g.sh.draw(), g.sh.draw()}
	g.PlayerHand = []card{g.sh.draw(), g.sh.draw()}
	g.ZHand = []card{g.sh.draw(), g.sh.draw()}
	g.DealerHand = []card{g.sh.draw(), g.sh.draw()}

	dealerUpcardVal := g.DealerHand[0].value()
	g.botPlay(&g.XHand, dealerUpcardVal)
	xSc := calcScore(g.XHand)
	if xSc > 21 {
		g.XStatus = fmt.Sprintf("Besokallt (%d)", xSc)
		g.XStatusType = "lose"
	} else {
		g.XStatus = fmt.Sprintf("Megállt (%d)", xSc)
		g.XStatusType = "active"
	}

	g.PlayerStatus = "Te lépsz!"
	g.PlayerStatusType = "active"
	g.ZStatus = "Várakozik..."
	g.ZStatusType = "active"

	g.Message = "Te következel! Hit, Stand vagy Double?"
	g.MsgType = "info"

	if isBlackjack(g.PlayerHand) || isBlackjack(g.DealerHand) {
		g.endRound()
	}
}

func (g *gameState) actionHit() {
	if !g.InRound {
		return
	}
	g.PlayerHand = append(g.PlayerHand, g.sh.draw())
	if calcScore(g.PlayerHand) >= 21 {
		g.endRound()
	}
}

func (g *gameState) actionStand() {
	if !g.InRound {
		return
	}
	g.endRound()
}

func (g *gameState) actionDouble() {
	if !g.InRound || len(g.PlayerHand) != 2 || g.Chips < g.CurrentBet {
		return
	}
	g.Chips -= g.CurrentBet
	g.CurrentBet *= 2
	g.PlayerHand = append(g.PlayerHand, g.sh.draw())
	g.endRound()
}

func (g *gameState) actionBet(deltaStr string) {
	if g.InRound {
		return
	}
	delta, _ := strconv.Atoi(deltaStr)
	next := g.CurrentBet + delta
	if next < 10 {
		next = 10
	}
	if next > g.Chips {
		if g.Chips >= 10 {
			next = g.Chips
		} else {
			next = 10
		}
	}
	g.CurrentBet = next
}

func (g *gameState) actionRefill() {
	g.Chips = 1000
	g.GameOver = false
	g.Message = "Újratöltve: $1000! Jó játékot!"
	g.MsgType = "info"
}

func handleState(w http.ResponseWriter, r *http.Request) {
	game.mu.Lock()
	defer game.mu.Unlock()
	writeJSON(w, game.snapshot())
}

func handleAction(w http.ResponseWriter, r *http.Request) {
	game.mu.Lock()
	defer game.mu.Unlock()

	switch r.URL.Query().Get("action") {
	case "deck":
		game.actionDeck(r.URL.Query().Get("count"))
	case "deal":
		game.actionDeal()
	case "hit":
		game.actionHit()
	case "stand":
		game.actionStand()
	case "double":
		game.actionDouble()
	case "bet":
		game.actionBet(r.URL.Query().Get("delta"))
	case "refill":
		game.actionRefill()
	}

	writeJSON(w, game.snapshot())
}

func openBrowser(url string) {
	var cmd string
	var args []string
	switch runtime.GOOS {
	case "linux":
		cmd = "/usr/bin/xdg-open"
		args = []string{url}
	case "darwin":
		cmd = "/usr/bin/open"
		args = []string{url}
	default:
		cmd = "cmd"
		args = []string{"/c", "start", url}
	}
	exec.Command(cmd, args...).Start()
}

func main() {
	http.HandleFunc("/", func(w http.ResponseWriter, r *http.Request) {
		w.Header().Set(headerContentType, "text/html; charset=utf-8")
		fmt.Fprint(w, htmlPage)
	})
	http.HandleFunc("/api/state", handleState)
	http.HandleFunc("/api/action", handleAction)

	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		log.Fatal(err)
	}
	url := fmt.Sprintf("http://%s", ln.Addr().String())
	fmt.Printf("♠ ♥ Blackjack Casino (21) ♦ ♣\n")
	fmt.Printf("Go Web GUI elérhető itt: %s\n", url)
	fmt.Println("Nyomj Ctrl+C billentyűt a kilépéshez.")

	go openBrowser(url)
	log.Fatal(http.Serve(ln, nil))
}

const htmlPage = `<!DOCTYPE html>
<html lang="hu">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>♠ ♥ Blackjack Casino (21) ♦ ♣</title>
<meta name="author" content="Mihaly Nyilas, @dabzse, @mnyilas, @mny">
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
  <div class="subtitle">Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • Blackjack fizet 3:2 (Go GUI)</div>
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
</html>`
