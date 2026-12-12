using System;
using System.Collections.Generic;
using System.Linq;
using System.Text;
using System.Threading;

namespace BlackjackGame;

public static class Colors
{
    public const string Reset   = "\u001b[0m";
    public const string Bold    = "\u001b[1m";
    public const string Dim     = "\u001b[2m";
    public const string Red     = "\u001b[31m";
    public const string Green   = "\u001b[32m";
    public const string Yellow  = "\u001b[33m";
    public const string Blue    = "\u001b[34m";
    public const string Magenta = "\u001b[35m";
    public const string Cyan    = "\u001b[36m";
    public const string White   = "\u001b[37m";
    public const string Gray    = "\u001b[90m";
}

public class Card
{
    public string Rank { get; }
    public string Suit { get; }

    public Card(string rank, string suit)
    {
        Rank = rank;
        Suit = suit;
    }

    public int Value => Rank switch
    {
        "J" or "Q" or "K" => 10,
        "A" => 11,
        _ => int.Parse(Rank)
    };

    public string Symbol => Suit switch
    {
        "Spades" => "♠",
        "Hearts" => "♥",
        "Diamonds" => "♦",
        "Clubs" => "♣",
        _ => "?"
    };

    public string Color => (Suit == "Hearts" || Suit == "Diamonds") ? Colors.Red : Colors.White;

    public override string ToString() => $"{Rank}{Symbol}";
}

public class Deck
{
    private readonly List<Card> _cards = new();
    private int _numDecks;

    public int NumDecks
    {
        get => _numDecks;
        set
        {
            _numDecks = value;
            Reset();
        }
    }

    public Deck(int numDecks = 1)
    {
        _numDecks = numDecks;
        Reset();
    }

    public void Reset()
    {
        _cards.Clear();
        string[] suits = ["Spades", "Hearts", "Diamonds", "Clubs"];
        string[] ranks = ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"];

        for (int d = 0; d < _numDecks; d++)
        {
            foreach (var suit in suits)
            {
                foreach (var rank in ranks)
                {
                    _cards.Add(new Card(rank, suit));
                }
            }
        }

        int n = _cards.Count;
        while (n > 1)
        {
            n--;
            int k = Random.Shared.Next(n + 1);
            (_cards[k], _cards[n]) = (_cards[n], _cards[k]);
        }
    }

    public Card Draw()
    {
        int threshold = Math.Max(10, _numDecks * 12);
        if (_cards.Count < threshold)
        {
            Reset();
        }
        var card = _cards[^1];
        _cards.RemoveAt(_cards.Count - 1);
        return card;
    }
}

public class Hand
{
    public List<Card> Cards { get; } = new();

    public void AddCard(Card card) => Cards.Add(card);

    public void Clear() => Cards.Clear();

    public int Score
    {
        get
        {
            int total = Cards.Sum(c => c.Value);
            int aces = Cards.Count(c => c.Rank == "A");
            while (total > 21 && aces > 0)
            {
                total -= 10;
                aces--;
            }
            return total;
        }
    }

    public bool IsBlackjack => Cards.Count == 2 && Score == 21;

    public bool IsBusted => Score > 21;
}

public class Game
{
    private int _chips;
    private readonly Deck _deck;
    private readonly Hand _dealerHand = new();
    private readonly Hand _xHand = new();
    private readonly Hand _playerHand = new();
    private readonly Hand _zHand = new();
    private int _currentBet;

    public Game(int startingChips = 1000)
    {
        _chips = startingChips;
        _deck = new Deck(1);
    }

    private static string RenderCards(List<Card> cards, bool hideSecond = false)
    {
        if (cards.Count == 0) return "";

        string[] lines = ["", "", "", "", ""];
        for (int i = 0; i < cards.Count; i++)
        {
            if (i == 1 && hideSecond)
            {
                lines[0] += $"{Colors.Gray}┌─────┐{Colors.Reset} ";
                lines[1] += $"{Colors.Gray}│░░░░░│{Colors.Reset} ";
                lines[2] += $"{Colors.Gray}│░ ? ░│{Colors.Reset} ";
                lines[3] += $"{Colors.Gray}│░░░░░│{Colors.Reset} ";
                lines[4] += $"{Colors.Gray}└─────┘{Colors.Reset} ";
            }
            else
            {
                var card = cards[i];
                string col = card.Color;
                string r = card.Rank;
                string s = card.Symbol;
                string rLeft = r.PadRight(2);
                string rRight = r.PadLeft(2);

                lines[0] += $"{Colors.White}┌─────┐{Colors.Reset} ";
                lines[1] += $"{Colors.White}│{col}{rLeft}   {Colors.White}│{Colors.Reset} ";
                lines[2] += $"{Colors.White}│  {col}{s}{Colors.White}  │{Colors.Reset} ";
                lines[3] += $"{Colors.White}│   {col}{rRight}{Colors.White}│{Colors.Reset} ";
                lines[4] += $"{Colors.White}└─────┘{Colors.Reset} ";
            }
        }
        return string.Join("\n", lines) + "\n";
    }

    private static void PrintBanner()
    {
        Console.WriteLine($"{Colors.Cyan}{Colors.Bold}");
        Console.WriteLine("╔═════════════════════════════════════════════════════════════╗");
        Console.WriteLine("║                     ♠ ♥ BLACKJACK ♦ ♣                       ║");
        Console.WriteLine("║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║");
        Console.WriteLine("║               Blackjack kifizetés aránya: 3:2               ║");
        Console.WriteLine("╚═════════════════════════════════════════════════════════════╝");
        Console.WriteLine(Colors.Reset);
    }

    private void SelectDecks()
    {
        Console.Write("Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ");
        string? raw = Console.ReadLine()?.Trim();
        int numDecks = (raw == "4") ? 4 : 1;
        _deck.NumDecks = numDecks;
        Console.WriteLine($"{Colors.Green}Kiválasztva: {numDecks} pakli ({numDecks * 52} lap).{Colors.Reset}");
    }

    private void ShowTable(bool hideDealer = true)
    {
        Console.WriteLine("\n" + new string('═', 65));
        if (hideDealer)
        {
            Console.WriteLine($"{Colors.Bold}Osztó (Dealer) keze:{Colors.Reset} [1 rejtett lap]");
            Console.Write(RenderCards(_dealerHand.Cards, true));
            if (_dealerHand.Cards.Count >= 1)
            {
                var vis = _dealerHand.Cards[0];
                Console.WriteLine($"{Colors.Dim}Látható lap: {vis.Rank}{vis.Symbol} ({vis.Value} pont){Colors.Reset}");
            }
        }
        else
        {
            Console.WriteLine($"{Colors.Bold}Osztó (Dealer) keze:{Colors.Reset} {Colors.Yellow}{_dealerHand.Score} pont{Colors.Reset}");
            Console.Write(RenderCards(_dealerHand.Cards, false));
        }

        Console.WriteLine(new string('-', 65));
        Console.WriteLine($"{Colors.Bold}X (Gép):{Colors.Reset} {Colors.Yellow}{_xHand.Score} pont{Colors.Reset}");
        Console.Write(RenderCards(_xHand.Cards, false));

        Console.WriteLine(new string('-', 65));
        Console.WriteLine($"{Colors.Bold}Játékos (Te) keze:{Colors.Reset} {Colors.Yellow}{_playerHand.Score} pont{Colors.Reset}  |  {Colors.Green}Tét: ${_currentBet}{Colors.Reset}");
        Console.Write(RenderCards(_playerHand.Cards, false));

        Console.WriteLine(new string('-', 65));
        Console.WriteLine($"{Colors.Bold}Z (Gép):{Colors.Reset} {Colors.Yellow}{_zHand.Score} pont{Colors.Reset}");
        Console.Write(RenderCards(_zHand.Cards, false));
        Console.WriteLine(new string('═', 65));
    }

    private bool CheckRebuy()
    {
        if (_chips < 10)
        {
            Console.WriteLine($"\n{Colors.Red}{Colors.Bold}Elfogyott a zsetonod!{Colors.Reset}");
            Console.Write("Szeretnél újratölteni $1000-t? (i/n) [i]: ");
            string? rebuy = Console.ReadLine()?.Trim().ToLowerInvariant();
            if (rebuy is "" or "i" or "y" or "igen" or "yes")
            {
                _chips = 1000;
                Console.WriteLine($"{Colors.Green}Egyenleg feltöltve: $1000!{Colors.Reset}");
                return true;
            }
            return false;
        }
        return true;
    }

    private bool PlaceBet()
    {
        Console.WriteLine($"\n{Colors.Bold}Egyenleged (Chips): {Colors.Green}${_chips}{Colors.Reset}");
        while (true)
        {
            Console.Write($"Add meg a téted (10 - {_chips}, vagy 'q' kilépéshez) [alapértelmezett: 50]: ");
            string? raw = Console.ReadLine()?.Trim();
            if (raw is null || raw.Equals("q", StringComparison.OrdinalIgnoreCase))
            {
                return false;
            }
            if (string.IsNullOrEmpty(raw))
            {
                _currentBet = Math.Min(50, _chips);
                _chips -= _currentBet;
                return true;
            }
            if (!int.TryParse(raw, out int bet))
            {
                Console.WriteLine($"{Colors.Red}Kérlek érvényes egész számot adj meg!{Colors.Reset}");
                continue;
            }
            if (bet < 10)
            {
                Console.WriteLine($"{Colors.Red}A minimális tét $10!{Colors.Reset}");
            }
            else if (bet > _chips)
            {
                Console.WriteLine($"{Colors.Red}Nincs elegendő zsetonod! Maximális tét: ${_chips}{Colors.Reset}");
            }
            else
            {
                _currentBet = bet;
                _chips -= bet;
                return true;
            }
        }
    }

    private void BotPlay(string name, Hand hand, int dealerUpcardVal)
    {
        Console.WriteLine($"\n{Colors.Yellow}--- {name} (Gép) köre ---{Colors.Reset}");
        while (hand.Score < 21)
        {
            int score = hand.Score;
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
                Thread.Sleep(500);
                var card = _deck.Draw();
                hand.AddCard(card);
                Console.WriteLine($"{name} lapot húz: {card.Color}{card}{Colors.Reset} (Összesen: {hand.Score} pont)");
            }
            else
            {
                break;
            }
        }

        if (hand.IsBusted)
        {
            Console.WriteLine($"{Colors.Red}{name} besokallt ({hand.Score} pont)!{Colors.Reset}");
        }
        else
        {
            Console.WriteLine($"{Colors.Dim}{name} megáll ({hand.Score} pontnál).{Colors.Reset}");
        }
    }

    private bool HandleHit(out bool ended)
    {
        var card = _deck.Draw();
        _playerHand.AddCard(card);
        Console.WriteLine($"\nHúzott lapod: {card.Color}{card}{Colors.Reset}");
        ShowTable(true);

        if (_playerHand.IsBusted)
        {
            Console.WriteLine($"\n{Colors.Red}{Colors.Bold}Besokalltál (Bust)! Pontszám: {_playerHand.Score}. Vesztettél: -${_currentBet}{Colors.Reset}");
            ended = true;
            return true;
        }
        if (_playerHand.Score == 21)
        {
            Console.WriteLine($"{Colors.Green}Elérted a 21-et! Automatikus megállás.{Colors.Reset}");
            ended = true;
            return false;
        }
        ended = false;
        return false;
    }

    private bool HandleDouble()
    {
        _chips -= _currentBet;
        _currentBet *= 2;
        Console.WriteLine($"\n{Colors.Yellow}Tét megduplázva! Új téted: ${_currentBet}{Colors.Reset}");
        var card = _deck.Draw();
        _playerHand.AddCard(card);
        Console.WriteLine($"Húzott lapod: {card.Color}{card}{Colors.Reset}");
        ShowTable(true);

        if (_playerHand.IsBusted)
        {
            Console.WriteLine($"\n{Colors.Red}{Colors.Bold}Besokalltál a duplázás után! Pontszám: {_playerHand.Score}. Vesztettél: -${_currentBet}{Colors.Reset}");
            return true;
        }
        return false;
    }

    private bool PlayerTurn()
    {
        bool canDouble = _chips >= _currentBet && _playerHand.Cards.Count == 2;
        while (true)
        {
            var options = new List<string> { "(H) Lapkérés [Hit]", "(S) Megállás [Stand]" };
            if (canDouble) options.Add("(D) Duplázás [Double Down]");

            Console.Write($"\nMit lépsz? [{string.Join("/", options)}]: ");
            string? action = Console.ReadLine()?.Trim().ToLowerInvariant();

            switch (action)
            {
                case "h":
                case "hit":
                    canDouble = false;
                    bool busted = HandleHit(out bool ended);
                    if (ended) return busted;
                    break;
                case "s":
                case "stand":
                    return false;
                case "d":
                case "double":
                    if (canDouble) return HandleDouble();
                    Console.WriteLine($"{Colors.Red}Nem duplázhatsz!{Colors.Reset}");
                    break;
                default:
                    Console.WriteLine($"{Colors.Red}Érvénytelen választás!{Colors.Reset}");
                    break;
            }
        }
    }

    private void DealerTurn()
    {
        Console.WriteLine($"\n{Colors.Cyan}{Colors.Bold}Az osztó következik...{Colors.Reset}");
        ShowTable(false);

        while (_dealerHand.Score < 17)
        {
            Thread.Sleep(600);
            var card = _deck.Draw();
            _dealerHand.AddCard(card);
            Console.WriteLine($"Az osztó húz egy lapot: {card.Color}{card}{Colors.Reset}");
            ShowTable(false);
        }
    }

    private (string Message, int Payout) ComputeSeatOutcome(int score, bool busted, bool bj, int dScore, bool dBust, bool dBj)
    {
        if (busted)
        {
            return ($"{Colors.Red}Besokallt ({score} pont) - Vesztett{Colors.Reset}", 0);
        }
        if (bj && dBj)
        {
            return ($"{Colors.Yellow}Mindkét félnek Blackjackje van! Döntetlen (Push)!{Colors.Reset}", _currentBet);
        }
        if (bj)
        {
            int profit = (int)(_currentBet * 1.5);
            return ($"{Colors.Green}{Colors.Bold}★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!{Colors.Reset}", _currentBet + profit);
        }
        if (dBj)
        {
            return ($"{Colors.Red}Az osztónak Blackjackje van - Vesztett.{Colors.Reset}", 0);
        }
        if (dBust)
        {
            return ($"{Colors.Green}Nyert! Az osztó besokallt ({score} vs {dScore}).{Colors.Reset}", _currentBet * 2);
        }
        if (score > dScore)
        {
            return ($"{Colors.Green}Nyert! ({score} vs {dScore}).{Colors.Reset}", _currentBet * 2);
        }
        if (dScore > score)
        {
            return ($"{Colors.Red}Vesztett ({score} vs {dScore}).{Colors.Reset}", 0);
        }
        return ($"{Colors.Yellow}Döntetlen (Push, {score} pont egyenlő).{Colors.Reset}", _currentBet);
    }

    private void PrintSeatResult(string name, Hand hand, int dScore, bool dBust, bool dBj, bool isHuman)
    {
        var (message, payout) = ComputeSeatOutcome(
            hand.Score,
            hand.IsBusted,
            hand.IsBlackjack,
            dScore,
            dBust,
            dBj
        );
        Console.WriteLine($"{name}: {message}");
        if (isHuman)
        {
            _chips += payout;
        }
    }

    private void EvaluateRound()
    {
        int dScore = _dealerHand.Score;
        bool dBust = _dealerHand.IsBusted;
        bool dBj = _dealerHand.IsBlackjack;

        Console.WriteLine("\n" + new string('═', 25) + " ASZTAL EREDMÉNYEK " + new string('═', 25));
        PrintSeatResult("X (Gép)", _xHand, dScore, dBust, dBj, false);
        PrintSeatResult("Játékos (Te)", _playerHand, dScore, dBust, dBj, true);
        PrintSeatResult("Z (Gép)", _zHand, dScore, dBust, dBj, false);
    }

    public bool PlayRound()
    {
        if (!CheckRebuy() || !PlaceBet())
        {
            return false;
        }

        _dealerHand.Clear();
        _xHand.Clear();
        _playerHand.Clear();
        _zHand.Clear();

        for (int i = 0; i < 2; i++)
        {
            _xHand.AddCard(_deck.Draw());
            _playerHand.AddCard(_deck.Draw());
            _zHand.AddCard(_deck.Draw());
            _dealerHand.AddCard(_deck.Draw());
        }

        ShowTable(true);

        int dealerUpcardVal = _dealerHand.Cards[0].Value;
        BotPlay("X", _xHand, dealerUpcardVal);
        bool playerBusted = PlayerTurn();
        BotPlay("Z", _zHand, dealerUpcardVal);

        bool anyoneAlive = !_xHand.IsBusted || !playerBusted || !_zHand.IsBusted;
        if (anyoneAlive)
        {
            DealerTurn();
        }
        else
        {
            ShowTable(false);
        }

        EvaluateRound();
        return true;
    }

    public void Start()
    {
        PrintBanner();
        SelectDecks();

        while (true)
        {
            if (!PlayRound())
            {
                break;
            }
            Console.WriteLine($"\n{Colors.Bold}Jelenlegi egyenleged: {Colors.Green}${_chips}{Colors.Reset}");
            Console.Write("\nSzeretnél még egy kört játszani? (i/n) [i]: ");
            string? ans = Console.ReadLine()?.Trim().ToLowerInvariant();
            if (ans is "n" or "nem" or "no" or "q")
            {
                break;
            }
        }
        Console.WriteLine($"\n{Colors.Cyan}Köszönjük a játékot! Végső egyenleged: ${_chips}. Viszlát!\n{Colors.Reset}");
    }
}

public static class Program
{
    public static void Main(string[] args)
    {
        Console.OutputEncoding = Encoding.UTF8;
        if (args.Length > 0 && (args[0] == "--gui" || args[0] == "gui"))
        {
            Gui.Run();
            return;
        }

        var game = new Game();
        game.Start();
    }
}
