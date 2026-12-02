const SUITS = ["Spades", "Hearts", "Diamonds", "Clubs"];
const RANKS = [
    "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"
];
const SYMBOLS = { Spades: "♠", Hearts: "♥", Diamonds: "♦", Clubs: "♣" };

let numDecks = 1;
let chips = 1000;
let currentBet = 50;
let deck = [];

let xHand = [];
let playerHand = [];
let zHand = [];
let dealerHand = [];
let isRoundOver = true;

function buildDeck() {
    deck = [];
    for (let d = 0; d < numDecks; d++) {
        for (const s of SUITS) {
            for (const r of RANKS) {
                let val = Number.parseInt(r, 10);
                if (["J", "Q", "K"].includes(r)) val = 10;
                if (r === "A") val = 11;
                deck.push({ rank: r, suit: s, value: val, symbol: SYMBOLS[s] });
            }
        }
    }
    for (let i = deck.length - 1; i > 0; i--) {
        const j = Math.floor(Math.random() * (i + 1));
        [deck[i], deck[j]] = [deck[j], deck[i]];
    }
}

function drawCard() {
    const minCards = numDecks === 1 ? 15 : 20;
    if (deck.length < minCards) {
        buildDeck();
    }
    return deck.pop();
}

function calcScore(hand) {
    let total = hand.reduce((s, c) => s + c.value, 0);
    let aces = hand.filter((c) => c.rank === "A").length;
    while (total > 21 && aces > 0) {
        total -= 10;
        aces--;
    }
    return total;
}

function setDecks(count) {
    if (!isRoundOver) return;
    numDecks = count;
    document.getElementById("btnDeck1").classList.toggle("active", count === 1);
    document.getElementById("btnDeck4").classList.toggle("active", count === 4);
    const subtitle = document.getElementById("headerSubtitle");
    if (subtitle) {
        subtitle.innerText = `Osztó 17-nél megáll • Blackjack 3:2-t fizet • ${count} pakli (${count * 52} lap)`;
    }
    buildDeck();
}

function adjustBet(delta) {
    if (!isRoundOver) return;
    currentBet = Math.max(10, Math.min(chips, currentBet + delta));
    document.getElementById("betDisplay").innerText = `$${currentBet}`;
}

function refillChips() {
    chips = 1000;
    document.getElementById("chipDisplay").innerText = `$${chips}`;
    document.getElementById("refillControls").style.display = "none";
    document.getElementById("betControls").style.display = "flex";
    document.getElementById("messageBanner").innerText = "Zseton újratöltve: $1000! Jó játékot!";
}

function renderCardHTML(card, isHidden = false) {
    if (isHidden) {
        return `<div class="card hidden"></div>`;
    }
    const isRed = card.suit === "Hearts" || card.suit === "Diamonds";
    const colClass = isRed ? "red" : "black";
    return `
        <div class="card ${colClass}">
            <div class="card-top">${card.rank}${card.symbol}</div>
            <div class="card-mid">${card.symbol}</div>
            <div class="card-bot">${card.rank}</div>
        </div>
    `;
}

function updateUI(hideDealer = true) {
    document.getElementById("chipDisplay").innerText = `$${chips}`;
    document.getElementById("betDisplay").innerText = `$${currentBet}`;

    // Dealer
    const dCards = document.getElementById("dealerCards");
    if (hideDealer && dealerHand.length >= 2) {
        dCards.innerHTML =
            renderCardHTML(dealerHand[0]) + renderCardHTML(dealerHand[1], true);
        document.getElementById("dealerScore").innerText = dealerHand[0].value;
    } else {
        dCards.innerHTML = dealerHand.map((c) => renderCardHTML(c)).join("");
        document.getElementById("dealerScore").innerText = calcScore(dealerHand);
    }

    // X (Bot)
    document.getElementById("cardsX").innerHTML = xHand.map((c) => renderCardHTML(c)).join("");
    document.getElementById("scoreX").innerText = calcScore(xHand);

    // Player (You)
    document.getElementById("playerCards").innerHTML = playerHand.map((c) => renderCardHTML(c)).join("");
    document.getElementById("playerScore").innerText = calcScore(playerHand);

    // Z (Bot)
    document.getElementById("cardsZ").innerHTML = zHand.map((c) => renderCardHTML(c)).join("");
    document.getElementById("scoreZ").innerText = calcScore(zHand);
}

function playBotTurn(hand, dealerUpcardValue) {
    while (calcScore(hand) < 21) {
        const score = calcScore(hand);
        let hit = false;
        if (score < 12) {
            hit = true;
        } else if (score <= 16) {
            hit = dealerUpcardValue >= 7;
        } else {
            break;
        }

        if (hit) {
            hand.push(drawCard());
        } else {
            break;
        }
    }
}

function evaluateSeat(hand, dealerScore, dealerBust, dealerBj) {
    const score = calcScore(hand);
    const bj = hand.length === 2 && score === 21;

    if (score > 21) {
        return { text: `Besokallt (${score})`, status: "lose" };
    }
    if (bj && dealerBj) {
        return { text: "Blackjack! Döntetlen", status: "push" };
    }
    if (bj) {
        return { text: "★ BLACKJACK! ★", status: "win" };
    }
    if (dealerBj) {
        return { text: "Osztó BJ – Vesztett", status: "lose" };
    }
    if (dealerBust) {
        return { text: `Nyert! (${score})`, status: "win" };
    }
    if (score > dealerScore) {
        return { text: `Nyert! (${score} vs ${dealerScore})`, status: "win" };
    }
    if (score < dealerScore) {
        return { text: `Vesztett (${score} vs ${dealerScore})`, status: "lose" };
    }
    return { text: `Döntetlen (${score})`, status: "push" };
}

function startRound() {
    if (chips < 10) {
        document.getElementById("betControls").style.display = "none";
        document.getElementById("refillControls").style.display = "flex";
        document.getElementById("messageBanner").innerText = "Nincs elég zsetonod az induláshoz! Kattints az Újratöltésre.";
        return;
    }

    if (currentBet > chips) currentBet = chips;
    chips -= currentBet;
    isRoundOver = false;

    // Reset hands
    xHand = [drawCard(), drawCard()];
    playerHand = [drawCard(), drawCard()];
    zHand = [drawCard(), drawCard()];
    dealerHand = [drawCard(), drawCard()];

    document.getElementById("statusX").innerText = "Gondolkodik...";
    document.getElementById("statusX").className = "seat-status active";
    document.getElementById("statusPlayer").innerText = "Te következel!";
    document.getElementById("statusPlayer").className = "seat-status active";
    document.getElementById("statusZ").innerText = "Várakozás...";
    document.getElementById("statusZ").className = "seat-status";

    document.getElementById("betControls").style.display = "none";
    document.getElementById("actionControls").style.display = "flex";
    document.getElementById("btnDouble").disabled = chips < currentBet;
    document.getElementById("messageBanner").innerText = "Te következel! Hit, Stand vagy Double?";

    updateUI(true);

    // Bot X plays its turn immediately
    const dealerUpcardVal = dealerHand[0].value;
    playBotTurn(xHand, dealerUpcardVal);
    const xScore = calcScore(xHand);
    if (xScore > 21) {
        document.getElementById("statusX").innerText = `Besokallt (${xScore})`;
        document.getElementById("statusX").className = "seat-status lose";
    } else {
        document.getElementById("statusX").innerText = `Megállt (${xScore} pont)`;
        document.getElementById("statusX").className = "seat-status";
    }
    updateUI(true);

    const pScore = calcScore(playerHand);
    const dScore = calcScore(dealerHand);

    // Check immediate naturals
    if (pScore === 21 || dScore === 21) {
        endRound();
    }
}

function playerHit() {
    if (isRoundOver) return;
    playerHand.push(drawCard());
    document.getElementById("btnDouble").disabled = true;
    updateUI(true);

    const score = calcScore(playerHand);
    if (score > 21) {
        endRound();
    } else if (score === 21) {
        playerStand();
    }
}

function playerDouble() {
    if (isRoundOver || chips < currentBet || playerHand.length !== 2) return;
    chips -= currentBet;
    currentBet *= 2;
    playerHand.push(drawCard());
    updateUI(true);
    endRound();
}

function playerStand() {
    if (isRoundOver) return;
    endRound();
}

function resolvePlayerOutcome(pScore, pBj, dScore, dealerBust, dBj) {
    if (pScore > 21) {
        return {
            bannerText: `Besokalltál (${pScore})! Vesztettél: -$${currentBet}.`,
            statusText: `Besokalltál (-$${currentBet})`,
            statusClass: "seat-status lose",
            payout: 0
        };
    }
    if (pBj && dBj) {
        return {
            bannerText: "Mindkét félnek Blackjackje van! Döntetlen (Push)!",
            statusText: "Blackjack! Döntetlen",
            statusClass: "seat-status push",
            payout: currentBet
        };
    }
    if (pBj) {
        const profit = Math.floor(currentBet * 1.5);
        return {
            bannerText: `★ BLACKJACK! ★ Nyertél: +$${profit}!`,
            statusText: `★ Blackjack! ★ (+$${profit})`,
            statusClass: "seat-status win",
            payout: currentBet + profit
        };
    }
    if (dBj) {
        return {
            bannerText: `Az osztónak Blackjackje van! Vesztettél: -$${currentBet}.`,
            statusText: `Osztó BJ (-$${currentBet})`,
            statusClass: "seat-status lose",
            payout: 0
        };
    }
    if (dealerBust) {
        return {
            bannerText: `Az osztó besokallt (${dScore})! Nyertél: +$${currentBet}!`,
            statusText: `Nyertél! (+$${currentBet})`,
            statusClass: "seat-status win",
            payout: currentBet * 2
        };
    }
    if (pScore > dScore) {
        return {
            bannerText: `Nyertél (${pScore} vs ${dScore})! Nyeremény: +$${currentBet}!`,
            statusText: `Nyertél! (+$${currentBet})`,
            statusClass: "seat-status win",
            payout: currentBet * 2
        };
    }
    if (dScore > pScore) {
        return {
            bannerText: `Az osztó nyert (${dScore} vs ${pScore})! Vesztettél: -$${currentBet}.`,
            statusText: `Vesztettél (-$${currentBet})`,
            statusClass: "seat-status lose",
            payout: 0
        };
    }
    return {
        bannerText: `Döntetlen (Push, ${pScore} egyenlő)! Tét visszajár.`,
        statusText: "Döntetlen (Push)",
        statusClass: "seat-status push",
        payout: currentBet
    };
}

function updateEndRoundControls() {
    document.getElementById("actionControls").style.display = "none";
    if (chips < 10) {
        document.getElementById("betControls").style.display = "none";
        document.getElementById("refillControls").style.display = "flex";
    } else {
        document.getElementById("betControls").style.display = "flex";
    }
}

function applySeatResult(elemId, res) {
    const el = document.getElementById(elemId);
    el.innerText = res.text;
    el.className = `seat-status ${res.status}`;
}

function endRound() {
    isRoundOver = true;

    const dealerUpcardVal = dealerHand[0].value;
    playBotTurn(zHand, dealerUpcardVal);
    const zScore = calcScore(zHand);
    applySeatResult("statusZ", zScore > 21
        ? { text: `Besokallt (${zScore})`, status: "lose" }
        : { text: `Megállt (${zScore} pont)`, status: "" });

    const pScore = calcScore(playerHand);
    const xSc = calcScore(xHand);
    const anyPlayerAlive = pScore <= 21 || xSc <= 21 || zScore <= 21;

    if (anyPlayerAlive) {
        while (calcScore(dealerHand) < 17) {
            dealerHand.push(drawCard());
        }
    }

    updateUI(false);

    const dScore = calcScore(dealerHand);
    const dealerBust = dScore > 21;
    const dBj = dealerHand.length === 2 && dScore === 21;
    const pBj = playerHand.length === 2 && pScore === 21;

    applySeatResult("statusX", evaluateSeat(xHand, dScore, dealerBust, dBj));
    applySeatResult("statusZ", evaluateSeat(zHand, dScore, dealerBust, dBj));

    const outcome = resolvePlayerOutcome(pScore, pBj, dScore, dealerBust, dBj);
    document.getElementById("messageBanner").innerText = outcome.bannerText;
    const statusP = document.getElementById("statusPlayer");
    statusP.innerText = outcome.statusText;
    statusP.className = outcome.statusClass;
    chips += outcome.payout;

    updateEndRoundControls();
    updateUI(false);
}

// Initial build
buildDeck();
