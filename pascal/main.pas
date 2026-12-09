program BlackjackCLI;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, Math;

const
  COLOR_RESET   = #27'[0m';
  COLOR_BOLD    = #27'[1m';
  COLOR_DIM     = #27'[2m';
  COLOR_RED     = #27'[31m';
  COLOR_GREEN   = #27'[32m';
  COLOR_YELLOW  = #27'[33m';
  COLOR_CYAN    = #27'[36m';
  COLOR_WHITE   = #27'[37m';
  COLOR_GRAY    = #27'[90m';

type
  TCard = record
    Rank: string;
    Suit: string;
  end;

  TCardList = array of TCard;

  TDeck = class
  private
    FCards: TCardList;
    FNumDecks: Integer;
  public
    constructor Create(ANumDecks: Integer = 1);
    procedure Reset;
    function Draw: TCard;
    property NumDecks: Integer read FNumDecks write FNumDecks;
  end;

  THand = class
  private
    FCards: TCardList;
  public
    constructor Create;
    procedure Clear;
    procedure AddCard(const ACard: TCard);
    function Count: Integer;
    function GetCard(Index: Integer): TCard;
    function Score: Integer;
    function IsBlackjack: Boolean;
    function IsBusted: Boolean;
  end;

  TBlackjackGame = class
  private
    FChips: Integer;
    FNumDecks: Integer;
    FCurrentBet: Integer;
    FDeck: TDeck;
    FDealerHand: THand;
    FXHand: THand;
    FPlayerHand: THand;
    FZHand: THand;

    function CardValue(const C: TCard): Integer;
    function CardSymbol(const C: TCard): string;
    function CardColor(const C: TCard): string;
    function CardToString(const C: TCard): string;
    function RepeatStr(const S: string; Count: Integer): string;
    function RenderCards(const AHand: THand; HideFirst: Boolean = False): string;
    function ReadInput(const Prompt: string): string;
    procedure PrintBanner;
    procedure SelectDecks;
    procedure ShowTable(HideDealer: Boolean = True);
    function PlaceBet: Boolean;
    function CheckRebuy: Boolean;
    procedure BotPlay(const Name: string; AHand: THand; DealerUpcardVal: Integer);
    function HandleHit(out Ended, Busted: Boolean): Boolean;
    function HandleDouble: Boolean;
    function PlayerTurn: Boolean;
    procedure DealerTurn;
    procedure PrintSeatResult(const Name: string; AHand: THand; DScore: Integer; DBust, DBj, IsHuman: Boolean);
    procedure EvaluateRound;
    function PlayRound: Boolean;
  public
    constructor Create(StartingChips: Integer = 1000);
    destructor Destroy; override;
    procedure Start;
  end;

{ --- TDeck Implementation --- }

constructor TDeck.Create(ANumDecks: Integer);
begin
  FNumDecks := ANumDecks;
  Reset;
end;

procedure TDeck.Reset;
const
  Suits: array[0..3] of string = ('Spades', 'Hearts', 'Diamonds', 'Clubs');
  Ranks: array[0..12] of string = ('2', '3', '4', '5', '6', '7', '8', '9', '10', 'J', 'Q', 'K', 'A');
var
  D, S, R, I, J: Integer;
  Temp: TCard;
  TotalCards: Integer;
begin
  TotalCards := FNumDecks * 52;
  SetLength(FCards, TotalCards);
  I := 0;
  for D := 0 to FNumDecks - 1 do
    for S := 0 to 3 do
      for R := 0 to 12 do
      begin
        FCards[I].Suit := Suits[S];
        FCards[I].Rank := Ranks[R];
        Inc(I);
      end;

  // Fisher-Yates shuffle
  for I := High(FCards) downto 1 do
  begin
    J := Random(I + 1);
    Temp := FCards[I];
    FCards[I] := FCards[J];
    FCards[J] := Temp;
  end;
end;

function TDeck.Draw: TCard;
var
  Idx: Integer;
  Threshold: Integer;
begin
  Threshold := Max(10, FNumDecks * 12);
  if Length(FCards) < Threshold then
    Reset;

  Idx := High(FCards);
  Result := FCards[Idx];
  SetLength(FCards, Idx);
end;

{ --- THand Implementation --- }

constructor THand.Create;
begin
  SetLength(FCards, 0);
end;

procedure THand.Clear;
begin
  SetLength(FCards, 0);
end;

procedure THand.AddCard(const ACard: TCard);
var
  OldLen: Integer;
begin
  OldLen := Length(FCards);
  SetLength(FCards, OldLen + 1);
  FCards[OldLen] := ACard;
end;

function THand.Count: Integer;
begin
  Result := Length(FCards);
end;

function THand.GetCard(Index: Integer): TCard;
begin
  Result := FCards[Index];
end;

function THand.Score: Integer;
var
  I, Total, Aces, Val: Integer;
  R: string;
begin
  Total := 0;
  Aces := 0;
  for I := 0 to High(FCards) do
  begin
    R := FCards[I].Rank;
    if (R = 'J') or (R = 'Q') or (R = 'K') then
      Val := 10
    else if R = 'A' then
    begin
      Val := 11;
      Inc(Aces);
    end
    else
      Val := StrToIntDef(R, 0);
    Inc(Total, Val);
  end;

  while (Total > 21) and (Aces > 0) do
  begin
    Dec(Total, 10);
    Dec(Aces);
  end;
  Result := Total;
end;

function THand.IsBlackjack: Boolean;
begin
  Result := (Length(FCards) = 2) and (Score = 21);
end;

function THand.IsBusted: Boolean;
begin
  Result := Score > 21;
end;

{ --- TBlackjackGame Implementation --- }

constructor TBlackjackGame.Create(StartingChips: Integer);
begin
  Randomize;
  FChips := StartingChips;
  FNumDecks := 1;
  FCurrentBet := 0;
  FDeck := TDeck.Create(1);
  FDealerHand := THand.Create;
  FXHand := THand.Create;
  FPlayerHand := THand.Create;
  FZHand := THand.Create;
end;

destructor TBlackjackGame.Destroy;
begin
  FDeck.Free;
  FDealerHand.Free;
  FXHand.Free;
  FPlayerHand.Free;
  FZHand.Free;
  inherited Destroy;
end;

function TBlackjackGame.CardValue(const C: TCard): Integer;
begin
  if (C.Rank = 'J') or (C.Rank = 'Q') or (C.Rank = 'K') then
    Result := 10
  else if C.Rank = 'A' then
    Result := 11
  else
    Result := StrToIntDef(C.Rank, 0);
end;

function TBlackjackGame.CardSymbol(const C: TCard): string;
begin
  if C.Suit = 'Spades' then Result := '♠'
  else if C.Suit = 'Hearts' then Result := '♥'
  else if C.Suit = 'Diamonds' then Result := '♦'
  else if C.Suit = 'Clubs' then Result := '♣'
  else Result := '?';
end;

function TBlackjackGame.CardColor(const C: TCard): string;
begin
  if (C.Suit = 'Hearts') or (C.Suit = 'Diamonds') then
    Result := COLOR_RED
  else
    Result := COLOR_WHITE;
end;

function TBlackjackGame.CardToString(const C: TCard): string;
begin
  Result := C.Rank + CardSymbol(C);
end;

function TBlackjackGame.RepeatStr(const S: string; Count: Integer): string;
var
  I: Integer;
begin
  Result := '';
  for I := 1 to Count do
    Result := Result + S;
end;

function TBlackjackGame.RenderCards(const AHand: THand; HideFirst: Boolean): string;
var
  Lines: array[0..4] of string;
  I: Integer;
  C: TCard;
  Col, Sym, RLeft, RRight: string;
begin
  if AHand.Count = 0 then
    Exit('');

  for I := 0 to 4 do
    Lines[I] := '';

  for I := 0 to AHand.Count - 1 do
  begin
    if (I = 1) and HideFirst then
    begin
      Lines[0] := Lines[0] + COLOR_GRAY + '┌─────┐' + COLOR_RESET + ' ';
      Lines[1] := Lines[1] + COLOR_GRAY + '│░░░░░│' + COLOR_RESET + ' ';
      Lines[2] := Lines[2] + COLOR_GRAY + '│░ ? ░│' + COLOR_RESET + ' ';
      Lines[3] := Lines[3] + COLOR_GRAY + '│░░░░░│' + COLOR_RESET + ' ';
      Lines[4] := Lines[4] + COLOR_GRAY + '└─────┘' + COLOR_RESET + ' ';
    end
    else
    begin
      C := AHand.GetCard(I);
      Col := CardColor(C);
      Sym := CardSymbol(C);
      if Length(C.Rank) = 1 then
      begin
        RLeft := C.Rank + ' ';
        RRight := ' ' + C.Rank;
      end
      else
      begin
        RLeft := C.Rank;
        RRight := C.Rank;
      end;

      Lines[0] := Lines[0] + COLOR_WHITE + '┌─────┐' + COLOR_RESET + ' ';
      Lines[1] := Lines[1] + COLOR_WHITE + '│' + Col + RLeft + '   ' + COLOR_WHITE + '│' + COLOR_RESET + ' ';
      Lines[2] := Lines[2] + COLOR_WHITE + '│  ' + Col + Sym + COLOR_WHITE + '  │' + COLOR_RESET + ' ';
      Lines[3] := Lines[3] + COLOR_WHITE + '│   ' + Col + RRight + COLOR_WHITE + '│' + COLOR_RESET + ' ';
      Lines[4] := Lines[4] + COLOR_WHITE + '└─────┘' + COLOR_RESET + ' ';
    end;
  end;

  Result := Lines[0] + LineEnding +
            Lines[1] + LineEnding +
            Lines[2] + LineEnding +
            Lines[3] + LineEnding +
            Lines[4] + LineEnding;
end;

function TBlackjackGame.ReadInput(const Prompt: string): string;
begin
  Write(Prompt);
  ReadLn(Result);
  Result := Trim(Result);
end;

procedure TBlackjackGame.PrintBanner;
begin
  WriteLn(COLOR_CYAN + COLOR_BOLD);
  WriteLn('╔═════════════════════════════════════════════════════════════╗');
  WriteLn('║                     ♠ ♥ BLACKJACK ♦ ♣                       ║');
  WriteLn('║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║');
  WriteLn('║               Blackjack kifizetés aránya: 3:2               ║');
  WriteLn('╚═════════════════════════════════════════════════════════════╝');
  WriteLn(COLOR_RESET);
end;

procedure TBlackjackGame.SelectDecks;
var
  Raw: string;
  TotalCards: Integer;
begin
  Raw := ReadInput('Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ');
  if Raw = '4' then
    FNumDecks := 4
  else
    FNumDecks := 1;

  FDeck.NumDecks := FNumDecks;
  FDeck.Reset;
  TotalCards := FNumDecks * 52;
  WriteLn(COLOR_GREEN + Format('Kiválasztva: %d pakli (%d lap).', [FNumDecks, TotalCards]) + COLOR_RESET);
end;

procedure TBlackjackGame.ShowTable(HideDealer: Boolean);
var
  VisCard: TCard;
begin
  WriteLn;
  WriteLn(RepeatStr('═', 65));
  if HideDealer then
  begin
    WriteLn(COLOR_BOLD + 'Osztó (Dealer) keze:' + COLOR_RESET + ' [1 rejtett lap]');
    Write(RenderCards(FDealerHand, True));
    if FDealerHand.Count >= 1 then
    begin
      VisCard := FDealerHand.GetCard(0);
      WriteLn(COLOR_DIM + Format('Látható lap: %s (%d pont)', [CardToString(VisCard), CardValue(VisCard)]) + COLOR_RESET);
    end;
  end
  else
  begin
    WriteLn(COLOR_BOLD + 'Osztó (Dealer) keze:' + COLOR_RESET + ' ' + COLOR_YELLOW + IntToStr(FDealerHand.Score) + ' pont' + COLOR_RESET);
    Write(RenderCards(FDealerHand, False));
  end;

  WriteLn(RepeatStr('-', 65));
  WriteLn(COLOR_BOLD + 'X (Gép):' + COLOR_RESET + ' ' + COLOR_YELLOW + IntToStr(FXHand.Score) + ' pont' + COLOR_RESET);
  Write(RenderCards(FXHand, False));

  WriteLn(RepeatStr('-', 65));
  WriteLn(COLOR_BOLD + 'Játékos (Te) keze:' + COLOR_RESET + ' ' + COLOR_YELLOW + IntToStr(FPlayerHand.Score) + ' pont' + COLOR_RESET +
          '  |  ' + COLOR_GREEN + Format('Tét: $%d', [FCurrentBet]) + COLOR_RESET);
  Write(RenderCards(FPlayerHand, False));

  WriteLn(RepeatStr('-', 65));
  WriteLn(COLOR_BOLD + 'Z (Gép):' + COLOR_RESET + ' ' + COLOR_YELLOW + IntToStr(FZHand.Score) + ' pont' + COLOR_RESET);
  Write(RenderCards(FZHand, False));
  WriteLn(RepeatStr('═', 65));
end;

function TBlackjackGame.PlaceBet: Boolean;
var
  Raw: string;
  Bet: Integer;
begin
  WriteLn;
  WriteLn(COLOR_BOLD + Format('Egyenleged (Chips): %s$%d%s', [COLOR_GREEN, FChips, COLOR_RESET]));
  while True do
  begin
    Raw := ReadInput(Format('Add meg a téted (10 - %d, vagy ''q'' kilépéshez) [alapértelmezett: 50]: ', [FChips]));
    if LowerCase(Raw) = 'q' then
      Exit(False);

    if Raw = '' then
      Bet := Min(50, FChips)
    else if not TryStrToInt(Raw, Bet) then
    begin
      WriteLn(COLOR_RED + 'Kérlek érvényes egész számot adj meg!' + COLOR_RESET);
      Continue;
    end;

    if Bet < 10 then
      WriteLn(COLOR_RED + 'A minimális tét $10!' + COLOR_RESET)
    else if Bet > FChips then
      WriteLn(COLOR_RED + Format('Nincs elegendő zsetonod! Maximális tét: $%d', [FChips]) + COLOR_RESET)
    else
    begin
      FCurrentBet := Bet;
      Dec(FChips, Bet);
      Exit(True);
    end;
  end;
end;

function TBlackjackGame.CheckRebuy: Boolean;
var
  Rebuy: string;
begin
  if FChips < 10 then
  begin
    WriteLn;
    WriteLn(COLOR_RED + COLOR_BOLD + 'Elfogyott a zsetonod!' + COLOR_RESET);
    Rebuy := LowerCase(ReadInput('Szeretnél újratölteni $1000-t? (i/n) [i]: '));
    if (Rebuy = '') or (Rebuy = 'i') or (Rebuy = 'y') or (Rebuy = 'igen') or (Rebuy = 'yes') then
    begin
      FChips := 1000;
      WriteLn(COLOR_GREEN + 'Egyenleg feltöltve: $1000!' + COLOR_RESET);
      Exit(True);
    end;
    Exit(False);
  end;
  Result := True;
end;

procedure TBlackjackGame.BotPlay(const Name: string; AHand: THand; DealerUpcardVal: Integer);
var
  Hit: Boolean;
  Card: TCard;
begin
  WriteLn;
  WriteLn(COLOR_YELLOW + Format('--- %s (Gép) köre ---', [Name]) + COLOR_RESET);
  while AHand.Score < 21 do
  begin
    if AHand.Score < 12 then
      Hit := True
    else if AHand.Score <= 16 then
      Hit := (DealerUpcardVal >= 7)
    else
      Break;

    if Hit then
    begin
      Sleep(500);
      Card := FDeck.Draw;
      AHand.AddCard(Card);
      WriteLn(Format('%s lapot húz: %s%s%s (Összesen: %d pont)',
        [Name, CardColor(Card), CardToString(Card), COLOR_RESET, AHand.Score]));
    end
    else
      Break;
  end;

  if AHand.IsBusted then
    WriteLn(COLOR_RED + Format('%s besokallt (%d pont)!', [Name, AHand.Score]) + COLOR_RESET)
  else
    WriteLn(COLOR_DIM + Format('%s megáll (%d pontnál).', [Name, AHand.Score]) + COLOR_RESET);
end;

function TBlackjackGame.HandleHit(out Ended, Busted: Boolean): Boolean;
var
  Card: TCard;
begin
  Card := FDeck.Draw;
  FPlayerHand.AddCard(Card);
  WriteLn;
  WriteLn(Format('Húzott lapod: %s%s%s', [CardColor(Card), CardToString(Card), COLOR_RESET]));
  ShowTable(True);

  if FPlayerHand.IsBusted then
  begin
    WriteLn;
    WriteLn(COLOR_RED + COLOR_BOLD + Format('Besokalltál (Bust)! Pontszám: %d. Vesztettél: -$%d',
      [FPlayerHand.Score, FCurrentBet]) + COLOR_RESET);
    Ended := True;
    Busted := True;
    Exit(True);
  end;

  if FPlayerHand.Score = 21 then
  begin
    WriteLn(COLOR_GREEN + 'Elérted a 21-et! Automatikus megállás.' + COLOR_RESET);
    Ended := True;
    Busted := False;
    Exit(False);
  end;

  Ended := False;
  Busted := False;
  Result := False;
end;

function TBlackjackGame.HandleDouble: Boolean;
var
  Card: TCard;
begin
  Dec(FChips, FCurrentBet);
  FCurrentBet := FCurrentBet * 2;
  WriteLn;
  WriteLn(COLOR_YELLOW + Format('Tét megduplázva! Új téted: $%d', [FCurrentBet]) + COLOR_RESET);
  Card := FDeck.Draw;
  FPlayerHand.AddCard(Card);
  WriteLn(Format('Húzott lapod: %s%s%s', [CardColor(Card), CardToString(Card), COLOR_RESET]));
  ShowTable(True);

  if FPlayerHand.IsBusted then
  begin
    WriteLn;
    WriteLn(COLOR_RED + COLOR_BOLD + Format('Besokalltál a duplázás után! Pontszám: %d. Vesztettél: -$%d',
      [FPlayerHand.Score, FCurrentBet]) + COLOR_RESET);
    Exit(True);
  end;
  Result := False;
end;

function TBlackjackGame.PlayerTurn: Boolean;
var
  CanDouble, Ended, Busted: Boolean;
  Prompt, Action: string;
begin
  CanDouble := (FChips >= FCurrentBet) and (FPlayerHand.Count = 2);
  while True do
  begin
    Prompt := '(H) Lapkérés [Hit]/(S) Megállás [Stand]';
    if CanDouble then
      Prompt := Prompt + '/(D) Duplázás [Double Down]';

    Action := LowerCase(ReadInput(LineEnding + 'Mit lépsz? [' + Prompt + ']: '));

    if (Action = 'h') or (Action = 'hit') then
    begin
      CanDouble := False;
      HandleHit(Ended, Busted);
      if Ended then
        Exit(Busted);
    end
    else if (Action = 's') or (Action = 'stand') then
      Exit(False)
    else if (Action = 'd') or (Action = 'double') then
    begin
      if CanDouble then
        Exit(HandleDouble);
      WriteLn(COLOR_RED + 'Nem duplázhatsz!' + COLOR_RESET);
    end
    else
      WriteLn(COLOR_RED + 'Érvénytelen választás!' + COLOR_RESET);
  end;
end;

procedure TBlackjackGame.DealerTurn;
var
  Card: TCard;
begin
  WriteLn;
  WriteLn(COLOR_CYAN + COLOR_BOLD + 'Az osztó következik...' + COLOR_RESET);
  ShowTable(False);

  while FDealerHand.Score < 17 do
  begin
    Sleep(600);
    Card := FDeck.Draw;
    FDealerHand.AddCard(Card);
    WriteLn(Format('Az osztó húz egy lapot: %s%s%s', [CardColor(Card), CardToString(Card), COLOR_RESET]));
    ShowTable(False);
  end;
end;

procedure TBlackjackGame.PrintSeatResult(const Name: string; AHand: THand; DScore: Integer; DBust, DBj, IsHuman: Boolean);
var
  Score, Profit: Integer;
  Bj: Boolean;
begin
  Score := AHand.Score;
  Bj := AHand.IsBlackjack;

  if AHand.IsBusted then
  begin
    WriteLn(Format('%s: %sBesokallt (%d pont) - Vesztett%s', [Name, COLOR_RED, Score, COLOR_RESET]));
    Exit;
  end;

  if Bj and DBj then
  begin
    WriteLn(Format('%s: %sMindkét félnek Blackjackje van! Döntetlen (Push)!%s', [Name, COLOR_YELLOW, COLOR_RESET]));
    if IsHuman then Inc(FChips, FCurrentBet);
  end
  else if Bj then
  begin
    Profit := Trunc(FCurrentBet * 1.5);
    WriteLn(Format('%s: %s%s★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!%s', [Name, COLOR_GREEN, COLOR_BOLD, COLOR_RESET]));
    if IsHuman then Inc(FChips, FCurrentBet + Profit);
  end
  else if DBj then
  begin
    WriteLn(Format('%s: %sAz osztónak Blackjackje van - Vesztett.%s', [Name, COLOR_RED, COLOR_RESET]));
  end
  else if DBust then
  begin
    WriteLn(Format('%s: %sNyert! Az osztó besokallt (%d vs %d).%s', [Name, COLOR_GREEN, Score, DScore, COLOR_RESET]));
    if IsHuman then Inc(FChips, FCurrentBet * 2);
  end
  else if Score > DScore then
  begin
    WriteLn(Format('%s: %sNyert! (%d vs %d).%s', [Name, COLOR_GREEN, Score, DScore, COLOR_RESET]));
    if IsHuman then Inc(FChips, FCurrentBet * 2);
  end
  else if DScore > Score then
  begin
    WriteLn(Format('%s: %sVesztett (%d vs %d).%s', [Name, COLOR_RED, Score, DScore, COLOR_RESET]));
  end
  else
  begin
    WriteLn(Format('%s: %sDöntetlen (Push, %d pont egyenlő).%s', [Name, COLOR_YELLOW, Score, COLOR_RESET]));
    if IsHuman then Inc(FChips, FCurrentBet);
  end;
end;

procedure TBlackjackGame.EvaluateRound;
var
  DScore: Integer;
  DBust, DBj: Boolean;
begin
  DScore := FDealerHand.Score;
  DBust := FDealerHand.IsBusted;
  DBj := FDealerHand.IsBlackjack;

  WriteLn;
  WriteLn(RepeatStr('═', 25) + ' ASZTAL EREDMÉNYEK ' + RepeatStr('═', 25));
  PrintSeatResult('X (Gép)', FXHand, DScore, DBust, DBj, False);
  PrintSeatResult('Játékos (Te)', FPlayerHand, DScore, DBust, DBj, True);
  PrintSeatResult('Z (Gép)', FZHand, DScore, DBust, DBj, False);
end;

function TBlackjackGame.PlayRound: Boolean;
var
  DealerUpcardVal: Integer;
  PlayerBusted, AnyoneAlive: Boolean;
begin
  if not CheckRebuy or not PlaceBet then
    Exit(False);

  FDealerHand.Clear;
  FXHand.Clear;
  FPlayerHand.Clear;
  FZHand.Clear;

  // Deal 2 cards each: X, Player, Z, Dealer
  FXHand.AddCard(FDeck.Draw);
  FPlayerHand.AddCard(FDeck.Draw);
  FZHand.AddCard(FDeck.Draw);
  FDealerHand.AddCard(FDeck.Draw);

  FXHand.AddCard(FDeck.Draw);
  FPlayerHand.AddCard(FDeck.Draw);
  FZHand.AddCard(FDeck.Draw);
  FDealerHand.AddCard(FDeck.Draw);

  ShowTable(True);

  DealerUpcardVal := CardValue(FDealerHand.GetCard(0));

  // Bot X plays
  BotPlay('X', FXHand, DealerUpcardVal);

  // Player plays
  PlayerBusted := PlayerTurn;

  // Bot Z plays
  BotPlay('Z', FZHand, DealerUpcardVal);

  // Dealer plays if anyone is alive
  AnyoneAlive := (not FXHand.IsBusted) or (not PlayerBusted) or (not FZHand.IsBusted);
  if AnyoneAlive then
    DealerTurn
  else
    ShowTable(False);

  EvaluateRound;
  Result := True;
end;

procedure TBlackjackGame.Start;
var
  Ans: string;
begin
  PrintBanner;
  SelectDecks;

  while True do
  begin
    if not PlayRound then
      Break;

    WriteLn;
    WriteLn(COLOR_BOLD + Format('Jelenlegi egyenleged: %s$%d%s', [COLOR_GREEN, FChips, COLOR_RESET]));
    Ans := LowerCase(ReadInput(LineEnding + 'Szeretnél még egy kört játszani? (i/n) [i]: '));
    if (Ans = 'n') or (Ans = 'nem') or (Ans = 'no') or (Ans = 'q') then
      Break;
  end;

  WriteLn;
  WriteLn(COLOR_CYAN + Format('Köszönjük a játékot! Végső egyenleged: $%d. Viszlát!', [FChips]) + LineEnding + COLOR_RESET);
end;

var
  Game: TBlackjackGame;
begin
  Game := TBlackjackGame.Create(1000);
  try
    Game.Start;
  finally
    Game.Free;
  end;
end.
