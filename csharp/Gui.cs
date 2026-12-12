using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Text;
using System.Text.Json;
using System.Text.Json.Serialization;
using System.Threading;

namespace BlackjackGame;

public class GuiCard
{
    [JsonPropertyName("rank")]
    public string Rank { get; set; }

    [JsonPropertyName("suit")]
    public string Suit { get; set; }

    [JsonPropertyName("symbol")]
    public string Symbol { get; set; }

    [JsonPropertyName("isRed")]
    public bool IsRed { get; set; }

    public GuiCard(string rank, string suit)
    {
        Rank = rank;
        Suit = suit;
        Symbol = suit switch
        {
            "Hearts" => "♥",
            "Diamonds" => "♦",
            "Clubs" => "♣",
            _ => "♠"
        };
        IsRed = suit == "Hearts" || suit == "Diamonds";
    }

    [JsonIgnore]
    public int Value => Rank switch
    {
        "J" or "Q" or "K" => 10,
        "A" => 11,
        _ => int.TryParse(Rank, out int v) ? v : 0
    };
}

public class GuiDeck
{
    private readonly List<GuiCard> _cards = [];
    private readonly Random _rng = new();
    private int _numDecks;

    private static readonly string[] Suits = ["Spades", "Hearts", "Diamonds", "Clubs"];
    private static readonly string[] Ranks = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"];

    public GuiDeck(int numDecks = 1)
    {
        _numDecks = numDecks;
        Reset(numDecks);
    }

    public void Reset(int numDecks)
    {
        _numDecks = numDecks;
        _cards.Clear();
        for (int d = 0; d < _numDecks; d++)
        {
            foreach (var suit in Suits)
            {
                foreach (var rank in Ranks)
                {
                    _cards.Add(new GuiCard(rank, suit));
                }
            }
        }

        for (int i = _cards.Count - 1; i > 0; i--)
        {
            int j = _rng.Next(i + 1);
            (_cards[i], _cards[j]) = (_cards[j], _cards[i]);
        }
    }

    public GuiCard Draw()
    {
        int threshold = Math.Max(10, _numDecks * 12);
        if (_cards.Count < threshold)
        {
            Reset(_numDecks);
        }
        var c = _cards[^1];
        _cards.RemoveAt(_cards.Count - 1);
        return c;
    }
}

public class GuiSeatSnapshot
{
    [JsonPropertyName("name")]
    public string Name { get; set; } = "";

    [JsonPropertyName("hand")]
    public List<GuiCard> Hand { get; set; } = [];

    [JsonPropertyName("score")]
    public int Score { get; set; }

    [JsonPropertyName("status")]
    public string Status { get; set; } = "";

    [JsonPropertyName("statusType")]
    public string StatusType { get; set; } = "";
}

public class GuiSnapshot
{
    [JsonPropertyName("dealerHand")]
    public List<GuiCard> DealerHand { get; set; } = [];

    [JsonPropertyName("dealerScore")]
    public int DealerScore { get; set; }

    [JsonPropertyName("xSeat")]
    public GuiSeatSnapshot XSeat { get; set; } = new();

    [JsonPropertyName("playerSeat")]
    public GuiSeatSnapshot PlayerSeat { get; set; } = new();

    [JsonPropertyName("zSeat")]
    public GuiSeatSnapshot ZSeat { get; set; } = new();

    [JsonPropertyName("chips")]
    public int Chips { get; set; }

    [JsonPropertyName("currentBet")]
    public int CurrentBet { get; set; }

    [JsonPropertyName("numDecks")]
    public int NumDecks { get; set; }

    [JsonPropertyName("inRound")]
    public bool InRound { get; set; }

    [JsonPropertyName("hideDealer")]
    public bool HideDealer { get; set; }

    [JsonPropertyName("gameOver")]
    public bool GameOver { get; set; }

    [JsonPropertyName("message")]
    public string Message { get; set; } = "";

    [JsonPropertyName("msgType")]
    public string MsgType { get; set; } = "info";
}

public class GuiGameState
{
    private readonly System.Threading.Lock _lock = new();
    private readonly GuiDeck _deck = new(1);
    private readonly List<GuiCard> _dealerHand = [];
    private readonly List<GuiCard> _xHand = [];
    private readonly List<GuiCard> _playerHand = [];
    private readonly List<GuiCard> _zHand = [];

    public int Chips { get; private set; } = 1000;
    public int CurrentBet { get; private set; } = 50;
    public int NumDecks { get; private set; } = 1;
    public bool InRound { get; private set; }
    public bool HideDealer { get; private set; } = true;
    public bool GameOver { get; private set; }
    public string Message { get; private set; } = "Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!";
    public string MsgType { get; private set; } = "info";
    private string _xStatus = "";
    private string _xStatusType = "";
    private string _playerStatus = "";
    private string _playerStatusType = "";
    private string _zStatus = "";
    private string _zStatusType = "";

    private static int CalcScore(List<GuiCard> hand)
    {
        int total = hand.Sum(c => c.Value);
        int aces = hand.Count(c => c.Rank == "A");
        while (total > 21 && aces > 0)
        {
            total -= 10;
            aces--;
        }
        return total;
    }

    private static bool IsBlackjack(List<GuiCard> hand) => hand.Count == 2 && CalcScore(hand) == 21;

    private void BotPlay(List<GuiCard> hand, int dealerUpcardVal)
    {
        while (CalcScore(hand) < 21)
        {
            int score = CalcScore(hand);
            bool hit;
            if (score < 12)
            {
                hit = true;
            }
            else if (score <= 16)
            {
                hit = dealerUpcardVal >= 7;
            }
            else
            {
                break;
            }
            if (hit)
            {
                hand.Add(_deck.Draw());
            }
            else
            {
                break;
            }
        }
    }

    private static (string status, string statusType) EvaluateBotSeat(List<GuiCard> hand, int dScore, bool dBust, bool dBj)
    {
        int score = CalcScore(hand);
        bool bj = IsBlackjack(hand);

        if (score > 21) return ($"Besokallt ({score}) - Vesztett", "lose");
        if (bj && dBj) return ("Blackjack Push!", "push");
        if (bj) return ("★ Blackjack Nyert! ★", "win");
        if (dBj) return ("Osztó BJ - Vesztett", "lose");
        if (dBust || score > dScore) return ($"Nyert ({score} vs {dScore})", "win");
        if (dScore > score) return ($"Vesztett ({score} vs {dScore})", "lose");
        return ($"Döntetlen ({score})", "push");
    }

    public void ActionDeck(int count)
    {
        lock (_lock)
        {
            if (InRound || (count != 1 && count != 4)) return;
            NumDecks = count;
            _deck.Reset(count);
            Message = $"Pakliméret beállítva: {count} pakli ({count * 52} lap).";
            MsgType = "info";
        }
    }

    public void ActionDeal()
    {
        lock (_lock)
        {
            if (Chips < 10)
            {
                Message = "Nincs elég zsetonod! Kattints az Újratöltés gombra.";
                MsgType = "lose";
                GameOver = true;
                return;
            }

            if (CurrentBet > Chips)
            {
                CurrentBet = Chips;
            }
            Chips -= CurrentBet;
            InRound = true;
            HideDealer = true;
            GameOver = false;

            _xHand.Clear();
            _playerHand.Clear();
            _zHand.Clear();
            _dealerHand.Clear();

            for (int i = 0; i < 2; i++)
            {
                _xHand.Add(_deck.Draw());
                _playerHand.Add(_deck.Draw());
                _zHand.Add(_deck.Draw());
                _dealerHand.Add(_deck.Draw());
            }

            int dealerUpcardVal = _dealerHand[0].Value;
            BotPlay(_xHand, dealerUpcardVal);
            int xSc = CalcScore(_xHand);
            if (xSc > 21)
            {
                _xStatus = $"Besokallt ({xSc})";
                _xStatusType = "lose";
            }
            else
            {
                _xStatus = $"Megállt ({xSc})";
                _xStatusType = "active";
            }

            _playerStatus = "Te lépsz!";
            _playerStatusType = "active";
            _zStatus = "Várakozik...";
            _zStatusType = "active";

            Message = "Te következel! Hit, Stand vagy Double?";
            MsgType = "info";

            if (IsBlackjack(_playerHand) || IsBlackjack(_dealerHand))
            {
                EndRound();
            }
        }
    }

    public void ActionHit()
    {
        lock (_lock)
        {
            if (!InRound) return;
            _playerHand.Add(_deck.Draw());
            if (CalcScore(_playerHand) >= 21)
            {
                EndRound();
            }
        }
    }

    public void ActionStand()
    {
        lock (_lock)
        {
            if (!InRound) return;
            EndRound();
        }
    }

    public void ActionDouble()
    {
        lock (_lock)
        {
            if (!InRound || _playerHand.Count != 2 || Chips < CurrentBet) return;
            Chips -= CurrentBet;
            CurrentBet *= 2;
            _playerHand.Add(_deck.Draw());
            EndRound();
        }
    }

    public void ActionBet(int delta)
    {
        lock (_lock)
        {
            if (InRound) return;
            int next = Math.Max(10, CurrentBet + delta);
            if (next > Chips)
            {
                next = Chips >= 10 ? Chips : 10;
            }
            CurrentBet = next;
        }
    }

    public void ActionRefill()
    {
        lock (_lock)
        {
            Chips = 1000;
            GameOver = false;
            Message = "Újratöltve: $1000! Jó játékot!";
            MsgType = "info";
        }
    }

    private void EndRound()
    {
        InRound = false;
        HideDealer = false;

        int dealerUpcardVal = _dealerHand[0].Value;
        BotPlay(_zHand, dealerUpcardVal);

        int pScore = CalcScore(_playerHand);
        bool anyoneAlive = CalcScore(_xHand) <= 21 || pScore <= 21 || CalcScore(_zHand) <= 21;
        if (anyoneAlive)
        {
            while (CalcScore(_dealerHand) < 17)
            {
                _dealerHand.Add(_deck.Draw());
            }
        }
        int dScore = CalcScore(_dealerHand);
        bool dBust = dScore > 21;
        bool dBj = IsBlackjack(_dealerHand);

        (_xStatus, _xStatusType) = EvaluateBotSeat(_xHand, dScore, dBust, dBj);
        (_zStatus, _zStatusType) = EvaluateBotSeat(_zHand, dScore, dBust, dBj);

        bool pBj = IsBlackjack(_playerHand);

        if (pScore > 21)
        {
            Message = $"Besokalltál ({pScore})! Vesztettél: -${CurrentBet}.";
            MsgType = "lose";
            _playerStatus = $"Besokallt ({pScore}) - Vesztett";
            _playerStatusType = "lose";
        }
        else if (pBj && dBj)
        {
            Message = "Mindkét félnek Blackjackje van! Döntetlen (Push)!";
            MsgType = "push";
            Chips += CurrentBet;
            _playerStatus = "Blackjack Döntetlen (Push)";
            _playerStatusType = "push";
        }
        else if (pBj)
        {
            int profit = (int)(CurrentBet * 1.5);
            Message = $"★ BLACKJACK! ★ Nyertél: +${profit}!";
            MsgType = "win";
            Chips += CurrentBet + profit;
            _playerStatus = "★ BLACKJACK Nyert (3:2) ★";
            _playerStatusType = "win";
        }
        else if (dBj)
        {
            Message = $"Az osztónak Blackjackje van! Vesztettél: -${CurrentBet}.";
            MsgType = "lose";
            _playerStatus = "Osztó Blackjack - Vesztett";
            _playerStatusType = "lose";
        }
        else if (dBust)
        {
            Message = $"Az osztó besokallt ({dScore})! Nyertél: +${CurrentBet}!";
            MsgType = "win";
            Chips += CurrentBet * 2;
            _playerStatus = $"Nyert! Osztó besokallt ({dScore})";
            _playerStatusType = "win";
        }
        else if (pScore > dScore)
        {
            Message = $"Nyertél ({pScore} vs {dScore})! Nyeremény: +${CurrentBet}!";
            MsgType = "win";
            Chips += CurrentBet * 2;
            _playerStatus = $"Nyert ({pScore} vs {dScore})";
            _playerStatusType = "win";
        }
        else if (dScore > pScore)
        {
            Message = $"Az osztó nyert ({dScore} vs {pScore})! Vesztettél: -${CurrentBet}.";
            MsgType = "lose";
            _playerStatus = $"Vesztett ({pScore} vs {dScore})";
            _playerStatusType = "lose";
        }
        else
        {
            Message = $"Döntetlen (Push, {pScore} pont)! Tét visszajár.";
            MsgType = "push";
            Chips += CurrentBet;
            _playerStatus = $"Döntetlen Push ({pScore})";
            _playerStatusType = "push";
        }

        if (Chips < 10)
        {
            GameOver = true;
        }
    }

    public GuiSnapshot Snapshot()
    {
        lock (_lock)
        {
            var dHand = new List<GuiCard>();
            int dScore;
            if (HideDealer && _dealerHand.Count >= 2)
            {
                dHand.Add(_dealerHand[0]);
                dHand.Add(new GuiCard("?", "hidden"));
                dScore = _dealerHand[0].Value;
            }
            else
            {
                dHand.AddRange(_dealerHand);
                dScore = CalcScore(_dealerHand);
            }

            return new GuiSnapshot
            {
                DealerHand = dHand,
                DealerScore = dScore,
                XSeat = new GuiSeatSnapshot
                {
                    Name = "X (Gép)",
                    Hand = [.. _xHand],
                    Score = CalcScore(_xHand),
                    Status = _xStatus,
                    StatusType = _xStatusType
                },
                PlayerSeat = new GuiSeatSnapshot
                {
                    Name = "Játékos (Te)",
                    Hand = [.. _playerHand],
                    Score = CalcScore(_playerHand),
                    Status = _playerStatus,
                    StatusType = _playerStatusType
                },
                ZSeat = new GuiSeatSnapshot
                {
                    Name = "Z (Gép)",
                    Hand = [.. _zHand],
                    Score = CalcScore(_zHand),
                    Status = _zStatus,
                    StatusType = _zStatusType
                },
                Chips = Chips,
                CurrentBet = CurrentBet,
                NumDecks = NumDecks,
                InRound = InRound,
                HideDealer = HideDealer,
                GameOver = GameOver,
                Message = Message,
                MsgType = MsgType
            };
        }
    }
}

public static class Gui
{
    private const string HtmlPage = """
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
      <div class="subtitle">Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • Blackjack fizet 3:2 (C# GUI)</div>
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
    """;

    private static void OpenBrowser(string url)
    {
        try
        {
            if (OperatingSystem.IsLinux())
            {
                Process.Start("/usr/bin/xdg-open", url);
            }
            else if (OperatingSystem.IsMacOS())
            {
                Process.Start("/usr/bin/open", url);
            }
            else if (OperatingSystem.IsWindows())
            {
                Process.Start(new ProcessStartInfo(url) { UseShellExecute = true });
            }
        }
        catch
        {
            // Silently ignore browser launch errors
        }
    }

    public static void Run()
    {
        var game = new GuiGameState();

        int port;
        using (var socket = new TcpListener(IPAddress.Loopback, 0))
        {
            socket.Start();
            port = ((IPEndPoint)socket.LocalEndpoint).Port;
            socket.Stop();
        }

        var listener = new HttpListener();
        string prefix = $"http://127.0.0.1:{port}/";
        listener.Prefixes.Add(prefix);
        listener.Start();

        Console.WriteLine("♠ ♥ Blackjack Casino (21) ♦ ♣");
        Console.WriteLine($"C# .NET GUI elérhető: {prefix}");
        Console.WriteLine("Nyomj Ctrl+C billentyűt a kilépéshez.");

        new Thread(() =>
        {
            Thread.Sleep(300);
            OpenBrowser(prefix);
        }).Start();

        while (listener.IsListening)
        {
            try
            {
                var context = listener.GetContext();
                ThreadPool.QueueUserWorkItem(_ => HandleRequest(context, game));
            }
            catch (HttpListenerException)
            {
                break;
            }
        }
    }

    private static void HandleRequest(HttpListenerContext context, GuiGameState game)
    {
        try
        {
            var req = context.Request;
            var res = context.Response;
            string path = req.Url?.AbsolutePath ?? "/";

            if (path == "/")
            {
                byte[] htmlBytes = Encoding.UTF8.GetBytes(HtmlPage);
                res.ContentType = "text/html; charset=utf-8";
                res.ContentLength64 = htmlBytes.Length;
                res.OutputStream.Write(htmlBytes, 0, htmlBytes.Length);
                res.OutputStream.Close();
                return;
            }

            if (path == "/api/state")
            {
                byte[] jsonBytes = JsonSerializer.SerializeToUtf8Bytes(game.Snapshot());
                res.ContentType = "application/json; charset=utf-8";
                res.ContentLength64 = jsonBytes.Length;
                res.OutputStream.Write(jsonBytes, 0, jsonBytes.Length);
                res.OutputStream.Close();
                return;
            }

            if (path == "/api/action")
            {
                string action = req.QueryString["action"] ?? "";
                switch (action)
                {
                    case "deck":
                        int.TryParse(req.QueryString["count"] ?? "1", out int count);
                        game.ActionDeck(count);
                        break;
                    case "deal":
                        game.ActionDeal();
                        break;
                    case "hit":
                        game.ActionHit();
                        break;
                    case "stand":
                        game.ActionStand();
                        break;
                    case "double":
                        game.ActionDouble();
                        break;
                    case "bet":
                        int.TryParse(req.QueryString["delta"] ?? "0", out int delta);
                        game.ActionBet(delta);
                        break;
                    case "refill":
                        game.ActionRefill();
                        break;
                    default:
                        break;
                }

                byte[] jsonBytes = JsonSerializer.SerializeToUtf8Bytes(game.Snapshot());
                res.ContentType = "application/json; charset=utf-8";
                res.ContentLength64 = jsonBytes.Length;
                res.OutputStream.Write(jsonBytes, 0, jsonBytes.Length);
                res.OutputStream.Close();
                return;
            }

            res.StatusCode = 404;
            res.Close();
        }
        catch
        {
            // Ignore client disconnect
        }
    }
}
