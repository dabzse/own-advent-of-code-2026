program BlackjackGUI;

{$mode objfpc}{$H+}

uses
  SysUtils, Classes, Math, Sockets, Unix;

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

  TSeatState = record
    Name: string;
    Hand: TCardList;
    Score: Integer;
    Status: string;
    StatusType: string;
  end;

  TGameState = class
  private
    FDeck: TDeck;
    FDealerHand: THand;
    FXHand: THand;
    FPlayerHand: THand;
    FZHand: THand;
    FChips: Integer;
    FCurrentBet: Integer;
    FNumDecks: Integer;
    FInRound: Boolean;
    FHideDealer: Boolean;
    FGameOver: Boolean;
    FMessage: string;
    FMsgType: string;
    FXStatus: string;
    FXStatusType: string;
    FPlayerStatus: string;
    FPlayerStatusType: string;
    FZStatus: string;
    FZStatusType: string;

    function CardValue(const C: TCard): Integer;
    function CardSymbol(const C: TCard): string;
    function CardIsRed(const C: TCard): Boolean;
    function CardToJson(const C: TCard): string;
    function CardsToJson(const AHand: THand; HideFirst: Boolean = False): string;
    procedure BotPlay(const Name: string; AHand: THand; DealerUpcardVal: Integer);
    procedure EndRound;
  public
    constructor Create;
    destructor Destroy; override;

    procedure ActionSetDecks(Count: Integer);
    procedure ActionBet(Delta: Integer);
    procedure ActionDeal;
    procedure ActionHit;
    procedure ActionStand;
    procedure ActionDouble;
    procedure ActionRefill;

    function ToJson: string;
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
begin
  SetLength(FCards, FNumDecks * 52);
  I := 0;
  for D := 0 to FNumDecks - 1 do
    for S := 0 to 3 do
      for R := 0 to 12 do
      begin
        FCards[I].Suit := Suits[S];
        FCards[I].Rank := Ranks[R];
        Inc(I);
      end;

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
  Idx, Threshold: Integer;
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

{ --- TGameState Implementation --- }

constructor TGameState.Create;
begin
  Randomize;
  FNumDecks := 1;
  FDeck := TDeck.Create(1);
  FDealerHand := THand.Create;
  FXHand := THand.Create;
  FPlayerHand := THand.Create;
  FZHand := THand.Create;
  FChips := 1000;
  FCurrentBet := 50;
  FInRound := False;
  FHideDealer := True;
  FGameOver := False;
  FMessage := 'Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!';
  FMsgType := 'info';
  FXStatus := '';
  FXStatusType := '';
  FPlayerStatus := '';
  FPlayerStatusType := '';
  FZStatus := '';
  FZStatusType := '';
end;

destructor TGameState.Destroy;
begin
  FDeck.Free;
  FDealerHand.Free;
  FXHand.Free;
  FPlayerHand.Free;
  FZHand.Free;
  inherited Destroy;
end;

function TGameState.CardValue(const C: TCard): Integer;
begin
  if (C.Rank = 'J') or (C.Rank = 'Q') or (C.Rank = 'K') then
    Result := 10
  else if C.Rank = 'A' then
    Result := 11
  else
    Result := StrToIntDef(C.Rank, 0);
end;

function TGameState.CardSymbol(const C: TCard): string;
begin
  if C.Suit = 'Spades' then Result := '♠'
  else if C.Suit = 'Hearts' then Result := '♥'
  else if C.Suit = 'Diamonds' then Result := '♦'
  else if C.Suit = 'Clubs' then Result := '♣'
  else Result := '?';
end;

function TGameState.CardIsRed(const C: TCard): Boolean;
begin
  Result := (C.Suit = 'Hearts') or (C.Suit = 'Diamonds');
end;

function TGameState.CardToJson(const C: TCard): string;
var
  RedStr: string;
begin
  if CardIsRed(C) then RedStr := 'true' else RedStr := 'false';
  Result := Format('{"rank":"%s","suit":"%s","symbol":"%s","isRed":%s}',
    [C.Rank, C.Suit, CardSymbol(C), RedStr]);
end;

function TGameState.CardsToJson(const AHand: THand; HideFirst: Boolean): string;
var
  I: Integer;
  Parts: array of string;
begin
  if AHand.Count = 0 then
    Exit('[]');

  SetLength(Parts, AHand.Count);
  for I := 0 to AHand.Count - 1 do
  begin
    if (I = 1) and HideFirst then
      Parts[I] := '{"rank":"?","suit":"hidden","symbol":"?","isRed":false}'
    else
      Parts[I] := CardToJson(AHand.GetCard(I));
  end;

  Result := '[' + string.Join(',', Parts) + ']';
end;

procedure TGameState.ActionSetDecks(Count: Integer);
begin
  if FInRound then Exit;
  if (Count = 1) or (Count = 4) then
  begin
    FNumDecks := Count;
    FDeck.NumDecks := Count;
    FDeck.Reset;
    FMessage := Format('Pakliméret beállítva: %d pakli (%d lap).', [Count, Count * 52]);
    FMsgType := 'info';
  end;
end;

procedure TGameState.ActionBet(Delta: Integer);
var
  NextBet: Integer;
begin
  if FInRound then Exit;
  NextBet := FCurrentBet + Delta;
  if NextBet < 10 then NextBet := 10;
  if NextBet > FChips then
  begin
    if FChips >= 10 then NextBet := FChips else NextBet := 10;
  end;
  FCurrentBet := NextBet;
end;

procedure TGameState.ActionRefill;
begin
  FChips := 1000;
  FGameOver := False;
  FMessage := 'Újratöltve: $1000! Sok szerencsét!';
  FMsgType := 'info';
end;

procedure TGameState.BotPlay(const Name: string; AHand: THand; DealerUpcardVal: Integer);
var
  Hit: Boolean;
begin
  while AHand.Score < 21 do
  begin
    if AHand.Score < 12 then
      Hit := True
    else if AHand.Score <= 16 then
      Hit := (DealerUpcardVal >= 7)
    else
      Break;

    if Hit then
      AHand.AddCard(FDeck.Draw)
    else
      Break;
  end;
end;

procedure TGameState.ActionDeal;
var
  DealerUpcardVal: Integer;
begin
  if FChips < 10 then
  begin
    FMessage := 'Nincs elég zsetonod! Kattints az Újratöltés gombra.';
    FMsgType := 'lose';
    FGameOver := True;
    Exit;
  end;

  if FCurrentBet > FChips then
    FCurrentBet := FChips;

  Dec(FChips, FCurrentBet);
  FInRound := True;
  FHideDealer := True;
  FGameOver := False;
  FXStatus := 'Gondolkodik...';
  FXStatusType := 'active';
  FPlayerStatus := 'Te lépsz!';
  FPlayerStatusType := 'active';
  FZStatus := 'Várakozik...';
  FZStatusType := 'active';

  FXHand.Clear;
  FPlayerHand.Clear;
  FZHand.Clear;
  FDealerHand.Clear;

  // Deal 2 cards each: X, Player, Z, Dealer
  FXHand.AddCard(FDeck.Draw);
  FPlayerHand.AddCard(FDeck.Draw);
  FZHand.AddCard(FDeck.Draw);
  FDealerHand.AddCard(FDeck.Draw);

  FXHand.AddCard(FDeck.Draw);
  FPlayerHand.AddCard(FDeck.Draw);
  FZHand.AddCard(FDeck.Draw);
  FDealerHand.AddCard(FDeck.Draw);

  DealerUpcardVal := CardValue(FDealerHand.GetCard(0));

  // Bot X plays immediately
  BotPlay('X', FXHand, DealerUpcardVal);
  if FXHand.IsBusted then
  begin
    FXStatus := Format('Besokallt (%d)', [FXHand.Score]);
    FXStatusType := 'lose';
  end
  else
  begin
    FXStatus := Format('Megállt (%d)', [FXHand.Score]);
    FXStatusType := 'active';
  end;

  FMessage := 'Te következel! Hit, Stand vagy Double?';
  FMsgType := 'info';

  if FPlayerHand.IsBlackjack or FDealerHand.IsBlackjack then
    EndRound;
end;

procedure TGameState.ActionHit;
begin
  if not FInRound then Exit;
  FPlayerHand.AddCard(FDeck.Draw);
  if FPlayerHand.Score >= 21 then
    EndRound;
end;

procedure TGameState.ActionStand;
begin
  if not FInRound then Exit;
  EndRound;
end;

procedure TGameState.ActionDouble;
begin
  if (not FInRound) or (FPlayerHand.Count <> 2) or (FChips < FCurrentBet) then
    Exit;

  Dec(FChips, FCurrentBet);
  FCurrentBet := FCurrentBet * 2;
  FPlayerHand.AddCard(FDeck.Draw);
  EndRound;
end;

procedure TGameState.EndRound;
var
  DealerUpcardVal, DScore, PScore, XScore, ZScore, Profit: Integer;
  PBj, DBj, XBj, ZBj, AnyoneAlive: Boolean;
begin
  FInRound := False;
  FHideDealer := False;

  DealerUpcardVal := CardValue(FDealerHand.GetCard(0));

  // Bot Z plays now
  BotPlay('Z', FZHand, DealerUpcardVal);
  if FZHand.IsBusted then
  begin
    FZStatus := Format('Besokallt (%d)', [FZHand.Score]);
    FZStatusType := 'lose';
  end
  else
  begin
    FZStatus := Format('Megállt (%d)', [FZHand.Score]);
    FZStatusType := 'active';
  end;

  PScore := FPlayerHand.Score;
  AnyoneAlive := (not FXHand.IsBusted) or (not FPlayerHand.IsBusted) or (not FZHand.IsBusted);

  if AnyoneAlive then
  begin
    while FDealerHand.Score < 17 do
      FDealerHand.AddCard(FDeck.Draw);
  end;

  DScore := FDealerHand.Score;
  DBj := FDealerHand.IsBlackjack;

  // Evaluate X
  XScore := FXHand.Score;
  XBj := FXHand.IsBlackjack;
  if FXHand.IsBusted then
  begin
    FXStatus := Format('Besokallt (%d) - Vesztett', [XScore]);
    FXStatusType := 'lose';
  end
  else if XBj and DBj then
  begin
    FXStatus := 'Blackjack Push!';
    FXStatusType := 'push';
  end
  else if XBj then
  begin
    FXStatus := '★ Blackjack Nyert! ★';
    FXStatusType := 'win';
  end
  else if DBj then
  begin
    FXStatus := 'Osztó BJ - Vesztett';
    FXStatusType := 'lose';
  end
  else if FDealerHand.IsBusted or (XScore > DScore) then
  begin
    FXStatus := Format('Nyert (%d vs %d)', [XScore, DScore]);
    FXStatusType := 'win';
  end
  else if DScore > XScore then
  begin
    FXStatus := Format('Vesztett (%d vs %d)', [XScore, DScore]);
    FXStatusType := 'lose';
  end
  else
  begin
    FXStatus := Format('Döntetlen (%d)', [XScore]);
    FXStatusType := 'push';
  end;

  // Evaluate Player
  PBj := FPlayerHand.IsBlackjack;
  if FPlayerHand.IsBusted then
  begin
    FMessage := Format('Besokalltál (%d)! Vesztettél: -$%d.', [PScore, FCurrentBet]);
    FMsgType := 'lose';
    FPlayerStatus := Format('Besokallt (%d) - Vesztett', [PScore]);
    FPlayerStatusType := 'lose';
  end
  else if PBj and DBj then
  begin
    FMessage := 'Mindkét félnek Blackjackje van! Döntetlen (Push)!';
    FMsgType := 'push';
    Inc(FChips, FCurrentBet);
    FPlayerStatus := 'Blackjack Döntetlen (Push)';
    FPlayerStatusType := 'push';
  end
  else if PBj then
  begin
    Profit := Trunc(FCurrentBet * 1.5);
    FMessage := Format('★ BLACKJACK! ★ Nyertél: +$%d!', [Profit]);
    FMsgType := 'win';
    Inc(FChips, FCurrentBet + Profit);
    FPlayerStatus := '★ BLACKJACK! Nyert (3:2) ★';
    FPlayerStatusType := 'win';
  end
  else if DBj then
  begin
    FMessage := Format('Az osztónak Blackjackje van! Vesztettél: -$%d.', [FCurrentBet]);
    FMsgType := 'lose';
    FPlayerStatus := 'Osztó Blackjack - Vesztett';
    FPlayerStatusType := 'lose';
  end
  else if FDealerHand.IsBusted then
  begin
    FMessage := Format('Az osztó besokallt (%d)! Nyertél: +$%d!', [DScore, FCurrentBet]);
    FMsgType := 'win';
    Inc(FChips, FCurrentBet * 2);
    FPlayerStatus := Format('Nyert! Osztó besokallt (%d)', [DScore]);
    FPlayerStatusType := 'win';
  end
  else if PScore > DScore then
  begin
    FMessage := Format('Nyertél (%d vs %d)! Nyeremény: +$%d!', [PScore, DScore, FCurrentBet]);
    FMsgType := 'win';
    Inc(FChips, FCurrentBet * 2);
    FPlayerStatus := Format('Nyert (%d vs %d)', [PScore, DScore]);
    FPlayerStatusType := 'win';
  end
  else if DScore > PScore then
  begin
    FMessage := Format('Az osztó nyert (%d vs %d)! Vesztettél: -$%d.', [DScore, PScore, FCurrentBet]);
    FMsgType := 'lose';
    FPlayerStatus := Format('Vesztett (%d vs %d)', [PScore, DScore]);
    FPlayerStatusType := 'lose';
  end
  else
  begin
    FMessage := Format('Döntetlen (Push, %d pont)! Tét visszajár.', [PScore]);
    FMsgType := 'push';
    Inc(FChips, FCurrentBet);
    FPlayerStatus := Format('Döntetlen Push (%d)', [PScore]);
    FPlayerStatusType := 'push';
  end;

  // Evaluate Z
  ZScore := FZHand.Score;
  ZBj := FZHand.IsBlackjack;
  if FZHand.IsBusted then
  begin
    FZStatus := Format('Besokallt (%d) - Vesztett', [ZScore]);
    FZStatusType := 'lose';
  end
  else if ZBj and DBj then
  begin
    FZStatus := 'Blackjack Push!';
    FZStatusType := 'push';
  end
  else if ZBj then
  begin
    FZStatus := '★ Blackjack Nyert! ★';
    FZStatusType := 'win';
  end
  else if DBj then
  begin
    FZStatus := 'Osztó BJ - Vesztett';
    FZStatusType := 'lose';
  end
  else if FDealerHand.IsBusted or (ZScore > DScore) then
  begin
    FZStatus := Format('Nyert (%d vs %d)', [ZScore, DScore]);
    FZStatusType := 'win';
  end
  else if DScore > ZScore then
  begin
    FZStatus := Format('Vesztett (%d vs %d)', [ZScore, DScore]);
    FZStatusType := 'lose';
  end
  else
  begin
    FZStatus := Format('Döntetlen (%d)', [ZScore]);
    FZStatusType := 'push';
  end;

  if FChips < 10 then
    FGameOver := True;
end;

function TGameState.ToJson: string;
var
  DScore: Integer;
  InRoundStr, HideDealerStr, GameOverStr: string;
begin
  if FHideDealer and (FDealerHand.Count >= 2) then
    DScore := CardValue(FDealerHand.GetCard(0))
  else
    DScore := FDealerHand.Score;

  if FInRound then InRoundStr := 'true' else InRoundStr := 'false';
  if FHideDealer then HideDealerStr := 'true' else HideDealerStr := 'false';
  if FGameOver then GameOverStr := 'true' else GameOverStr := 'false';

  Result := '{' +
    '"dealerHand":' + CardsToJson(FDealerHand, FHideDealer) + ',' +
    '"dealerScore":' + IntToStr(DScore) + ',' +
    '"xSeat":{' +
      '"name":"X (Gép)",' +
      '"hand":' + CardsToJson(FXHand) + ',' +
      '"score":' + IntToStr(FXHand.Score) + ',' +
      '"status":"' + FXStatus + '",' +
      '"statusType":"' + FXStatusType + '"' +
    '},' +
    '"playerSeat":{' +
      '"name":"Játékos (Te)",' +
      '"hand":' + CardsToJson(FPlayerHand) + ',' +
      '"score":' + IntToStr(FPlayerHand.Score) + ',' +
      '"status":"' + FPlayerStatus + '",' +
      '"statusType":"' + FPlayerStatusType + '"' +
    '},' +
    '"zSeat":{' +
      '"name":"Z (Gép)",' +
      '"hand":' + CardsToJson(FZHand) + ',' +
      '"score":' + IntToStr(FZHand.Score) + ',' +
      '"status":"' + FZStatus + '",' +
      '"statusType":"' + FZStatusType + '"' +
    '},' +
    '"chips":' + IntToStr(FChips) + ',' +
    '"currentBet":' + IntToStr(FCurrentBet) + ',' +
    '"numDecks":' + IntToStr(FNumDecks) + ',' +
    '"inRound":' + InRoundStr + ',' +
    '"hideDealer":' + HideDealerStr + ',' +
    '"gameOver":' + GameOverStr + ',' +
    '"message":"' + FMessage + '",' +
    '"msgType":"' + FMsgType + '"' +
  '}';
end;

{ --- Embedded Web Frontend HTML --- }

const
  HTML_PAGE =
'<!DOCTYPE html>' + LineEnding +
'<html lang="hu">' + LineEnding +
'<head>' + LineEnding +
'<meta charset="UTF-8">' + LineEnding +
'<meta name="viewport" content="width=device-width, initial-scale=1">' + LineEnding +
'<title>♠ ♥ Blackjack Casino (21) ♦ ♣</title>' + LineEnding +
'<meta name="author" content="Mihaly Nyilas, @dabzse, @mny, @mnyilas">' + LineEnding +
'<style>' + LineEnding +
'  * { box-sizing: border-box; margin: 0; padding: 0; }' + LineEnding +
'  body { font-family: ''Segoe UI'', -apple-system, BlinkMacSystemFont, Roboto, sans-serif;' + LineEnding +
'         background: #072e1a; color: #fff;' + LineEnding +
'         display: flex; flex-direction: column; align-items: center; min-height: 100vh; padding: 12px; }' + LineEnding +
'  h1 { color: #f3e5ab; margin: 10px 0 2px; font-size: 1.6em; }' + LineEnding +
'  .subtitle { color: #a3c9a8; font-size: 0.85em; margin-bottom: 8px; }' + LineEnding +
'  .deck-selector { display: flex; gap: 8px; margin-bottom: 12px; align-items: center; }' + LineEnding +
'  .btn-deck { background: #1b4d32; color: #e0e0e0; border: 1px solid #3d7a55; padding: 6px 14px; border-radius: 6px; cursor: pointer; font-size: 0.85em; font-weight: bold; }' + LineEnding +
'  .btn-deck.active { background: #d4af37; color: #000; border-color: #f3e5ab; }' + LineEnding +
'  .table { background: linear-gradient(180deg, #0d4a2b 0%, #072e1a 100%);' + LineEnding +
'           border: 2px solid #d4af37; border-radius: 12px; width: 940px; max-width: 98vw;' + LineEnding +
'           padding: 18px 20px; box-shadow: 0 8px 24px rgba(0,0,0,0.5); margin-bottom: 12px; }' + LineEnding +
'  .dealer-section { display: flex; flex-direction: column; align-items: center; margin-bottom: 16px; border-bottom: 1px dashed rgba(212,175,55,0.3); padding-bottom: 12px; }' + LineEnding +
'  .players-row { display: grid; grid-template-columns: 1fr 1.15fr 1fr; gap: 14px; }' + LineEnding +
'  .player-container { background: rgba(0,0,0,0.2); border: 1px solid #2e593f; border-radius: 8px; padding: 10px; display: flex; flex-direction: column; align-items: center; }' + LineEnding +
'  .player-container.gold-focus { border: 2px solid #d4af37; background: rgba(212,175,55,0.08); box-shadow: 0 0 12px rgba(212,175,55,0.25); }' + LineEnding +
'  .section-label { color: #f3e5ab; font-weight: bold; font-size: 0.95em; margin-bottom: 6px; text-align: center; }' + LineEnding +
'  .hand { display: flex; gap: 8px; flex-wrap: wrap; min-height: 108px; justify-content: center; align-items: center; }' + LineEnding +
'  .card { width: 70px; height: 102px; border-radius: 7px; position: relative; box-shadow: 2px 3px 6px rgba(0,0,0,0.4); flex-shrink: 0; }' + LineEnding +
'  .card.face { background: #fff; border: 1px solid #b0bec5; }' + LineEnding +
'  .card.back { background: #1a253a; border: 2px solid #fff; display: flex; align-items: center; justify-content: center; }' + LineEnding +
'  .card.back .back-sym { font-size: 26px; color: #4a607a; }' + LineEnding +
'  .card .top-left { position: absolute; top: 4px; left: 5px; font-size: 11px; font-weight: bold; line-height: 1.1; }' + LineEnding +
'  .card .center { position: absolute; top: 50%; left: 50%; transform: translate(-50%, -50%); font-size: 24px; }' + LineEnding +
'  .card .bottom-right { position: absolute; bottom: 4px; right: 5px; font-size: 11px; font-weight: bold; transform: rotate(180deg); line-height: 1.1; }' + LineEnding +
'  .card.red { color: #d32f2f; }' + LineEnding +
'  .card.black { color: #212121; }' + LineEnding +
'  .seat-status { font-size: 0.85em; font-weight: bold; margin-top: 6px; min-height: 1.3em; text-align: center; }' + LineEnding +
'  #banner { font-weight: bold; font-size: 1.05em; margin: 8px 0; min-height: 1.5em; text-align: center; }' + LineEnding +
'  .win { color: #66bb6a; } .lose { color: #ef5350; } .push { color: #ffca28; } .info { color: #fff; } .active { color: #81d4fa; }' + LineEnding +
'  .status { display: flex; justify-content: space-between; width: 940px; max-width: 98vw; padding: 0 8px; margin-bottom: 8px; }' + LineEnding +
'  .chips { color: #81c784; font-weight: bold; font-size: 1.05em; }' + LineEnding +
'  .bet-label { color: #f3e5ab; font-weight: bold; font-size: 1.05em; }' + LineEnding +
'  .controls { display: flex; gap: 8px; margin-bottom: 12px; flex-wrap: wrap; justify-content: center; }' + LineEnding +
'  button { font-size: 0.9em; font-weight: bold; padding: 8px 16px; border: none; border-radius: 6px; cursor: pointer; transition: filter 0.15s; }' + LineEnding +
'  button:hover { filter: brightness(1.15); }' + LineEnding +
'  button:disabled { opacity: 0.5; cursor: default; filter: none; }' + LineEnding +
'  .btn-bet { background: #37474f; color: #fff; }' + LineEnding +
'  .btn-deal { background: #d4af37; color: #000; padding: 8px 24px; font-size: 1em; }' + LineEnding +
'  .btn-hit { background: #2e7d32; color: #fff; padding: 8px 20px; }' + LineEnding +
'  .btn-stand { background: #c62828; color: #fff; padding: 8px 20px; }' + LineEnding +
'  .btn-double { background: #0277bd; color: #fff; padding: 8px 20px; }' + LineEnding +
'  .btn-refill { background: #6a1b9a; color: #fff; padding: 8px 20px; }' + LineEnding +
'</style>' + LineEnding +
'</head>' + LineEnding +
'<body>' + LineEnding +
'  <h1>♠ BLACKJACK CASINO ♦</h1>' + LineEnding +
'  <div class="subtitle">Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • Blackjack fizet 3:2</div>' + LineEnding +
'  <div class="deck-selector">' + LineEnding +
'    <span style="font-size:0.85em;color:#f3e5ab;font-weight:bold;">Pakli:</span>' + LineEnding +
'    <button class="btn-deck" id="btnDeck1" onclick="doAction(''deck'',''count=1'')">1 pakli (52 lap)</button>' + LineEnding +
'    <button class="btn-deck" id="btnDeck4" onclick="doAction(''deck'',''count=4'')">4 pakli (208 lap)</button>' + LineEnding +
'  </div>' + LineEnding +
'  <div class="table">' + LineEnding +
'    <div class="dealer-section">' + LineEnding +
'      <div class="section-label" id="dealerLabel">Osztó keze (? pont):</div>' + LineEnding +
'      <div class="hand" id="dealerHand"></div>' + LineEnding +
'    </div>' + LineEnding +
'    <div class="players-row">' + LineEnding +
'      <div class="player-container">' + LineEnding +
'        <div class="section-label" id="xLabel">X (Gép): 0 pont</div>' + LineEnding +
'        <div class="hand" id="xHand"></div>' + LineEnding +
'        <div class="seat-status" id="xStatus"></div>' + LineEnding +
'      </div>' + LineEnding +
'      <div class="player-container gold-focus">' + LineEnding +
'        <div class="section-label" id="playerLabel">Játékos (Te): 0 pont</div>' + LineEnding +
'        <div class="hand" id="playerHand"></div>' + LineEnding +
'        <div class="seat-status" id="playerStatus"></div>' + LineEnding +
'      </div>' + LineEnding +
'      <div class="player-container">' + LineEnding +
'        <div class="section-label" id="zLabel">Z (Gép): 0 pont</div>' + LineEnding +
'        <div class="hand" id="zHand"></div>' + LineEnding +
'        <div class="seat-status" id="zStatus"></div>' + LineEnding +
'      </div>' + LineEnding +
'    </div>' + LineEnding +
'  </div>' + LineEnding +
'  <div id="banner" class="info">Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!</div>' + LineEnding +
'  <div class="status">' + LineEnding +
'    <span class="chips" id="chipsLabel">Zseton: $1000</span>' + LineEnding +
'    <span class="bet-label" id="betLabel">Tét: $50</span>' + LineEnding +
'  </div>' + LineEnding +
'  <div class="controls" id="betControls">' + LineEnding +
'    <button class="btn-bet" onclick="doAction(''bet'',''delta=-25'')">-25</button>' + LineEnding +
'    <button class="btn-bet" onclick="doAction(''bet'',''delta=25'')">+25</button>' + LineEnding +
'    <button class="btn-bet" onclick="doAction(''bet'',''delta=100'')">+100</button>' + LineEnding +
'    <button class="btn-deal" onclick="doAction(''deal'')">OSZTÁS</button>' + LineEnding +
'  </div>' + LineEnding +
'  <div class="controls" id="actionControls" style="display:none">' + LineEnding +
'    <button class="btn-hit" onclick="doAction(''hit'')">Lapkérés (Hit)</button>' + LineEnding +
'    <button class="btn-stand" onclick="doAction(''stand'')">Megállás (Stand)</button>' + LineEnding +
'    <button class="btn-double" id="btnDouble" onclick="doAction(''double'')">Duplázás (Double)</button>' + LineEnding +
'  </div>' + LineEnding +
'  <div class="controls" id="refillControls" style="display:none">' + LineEnding +
'    <button class="btn-refill" onclick="doAction(''refill'')">Újratöltés ($1000)</button>' + LineEnding +
'  </div>' + LineEnding +
'<script>' + LineEnding +
'function renderCard(c) {' + LineEnding +
'  if (c.suit === ''hidden'') {' + LineEnding +
'    return ''<div class="card back"><span class="back-sym">♠</span></div>'';' + LineEnding +
'  }' + LineEnding +
'  const cls = c.isRed ? ''red'' : ''black'';' + LineEnding +
'  return ''<div class="card face '' + cls + ''">'' +' + LineEnding +
'    ''<span class="top-left">'' + c.rank + c.symbol + ''</span>'' +' + LineEnding +
'    ''<span class="center">'' + c.symbol + ''</span>'' +' + LineEnding +
'    ''<span class="bottom-right">'' + c.rank + c.symbol + ''</span>'' +' + LineEnding +
'  ''</div>'';' + LineEnding +
'}' + LineEnding +
'function updateUI(s) {' + LineEnding +
'  document.getElementById(''dealerHand'').innerHTML = (s.dealerHand || []).map(renderCard).join('''');' + LineEnding +
'  document.getElementById(''xHand'').innerHTML = (s.xSeat && s.xSeat.hand ? s.xSeat.hand : []).map(renderCard).join('''');' + LineEnding +
'  document.getElementById(''playerHand'').innerHTML = (s.playerSeat && s.playerSeat.hand ? s.playerSeat.hand : []).map(renderCard).join('''');' + LineEnding +
'  document.getElementById(''zHand'').innerHTML = (s.zSeat && s.zSeat.hand ? s.zSeat.hand : []).map(renderCard).join('''');' + LineEnding +
'  document.getElementById(''dealerLabel'').textContent = ''Osztó keze ('' + s.dealerScore + '' pont):'';' + LineEnding +
'  document.getElementById(''xLabel'').textContent = ''X (Gép): '' + (s.xSeat ? s.xSeat.score : 0) + '' pont'';' + LineEnding +
'  document.getElementById(''playerLabel'').textContent = ''Játékos (Te): '' + (s.playerSeat ? s.playerSeat.score : 0) + '' pont'';' + LineEnding +
'  document.getElementById(''zLabel'').textContent = ''Z (Gép): '' + (s.zSeat ? s.zSeat.score : 0) + '' pont'';' + LineEnding +
'  const xSt = document.getElementById(''xStatus'');' + LineEnding +
'  xSt.textContent = s.xSeat ? s.xSeat.status : '''';' + LineEnding +
'  xSt.className = ''seat-status '' + (s.xSeat ? s.xSeat.statusType : '''');' + LineEnding +
'  const pSt = document.getElementById(''playerStatus'');' + LineEnding +
'  pSt.textContent = s.playerSeat ? s.playerSeat.status : '''';' + LineEnding +
'  pSt.className = ''seat-status '' + (s.playerSeat ? s.playerSeat.statusType : '''');' + LineEnding +
'  const zSt = document.getElementById(''zStatus'');' + LineEnding +
'  zSt.textContent = s.zSeat ? s.zSeat.status : '''';' + LineEnding +
'  zSt.className = ''seat-status '' + (s.zSeat ? s.zSeat.statusType : '''');' + LineEnding +
'  document.getElementById(''chipsLabel'').textContent = ''Zseton: $'' + s.chips;' + LineEnding +
'  document.getElementById(''betLabel'').textContent = ''Tét: $'' + s.currentBet;' + LineEnding +
'  const banner = document.getElementById(''banner'');' + LineEnding +
'  banner.textContent = s.message;' + LineEnding +
'  banner.className = s.msgType;' + LineEnding +
'  document.getElementById(''btnDeck1'').className = ''btn-deck'' + (s.numDecks === 1 ? '' active'' : '''');' + LineEnding +
'  document.getElementById(''btnDeck4'').className = ''btn-deck'' + (s.numDecks === 4 ? '' active'' : '''');' + LineEnding +
'  document.getElementById(''btnDeck1'').disabled = s.inRound;' + LineEnding +
'  document.getElementById(''btnDeck4'').disabled = s.inRound;' + LineEnding +
'  document.getElementById(''betControls'').style.display = s.inRound ? ''none'' : ''flex'';' + LineEnding +
'  document.getElementById(''actionControls'').style.display = s.inRound ? ''flex'' : ''none'';' + LineEnding +
'  document.getElementById(''refillControls'').style.display = s.gameOver ? ''flex'' : ''none'';' + LineEnding +
'  document.getElementById(''btnDouble'').disabled = s.chips < s.currentBet || (s.playerSeat && s.playerSeat.hand && s.playerSeat.hand.length !== 2);' + LineEnding +
'}' + LineEnding +
'async function doAction(action, extra) {' + LineEnding +
'  const url = ''/api/action?action='' + action + (extra ? ''&'' + extra : '''');' + LineEnding +
'  const res = await fetch(url);' + LineEnding +
'  const s = await res.json();' + LineEnding +
'  updateUI(s);' + LineEnding +
'}' + LineEnding +
'fetch(''/api/state'').then(r => r.json()).then(updateUI);' + LineEnding +
'</script>' + LineEnding +
'</body>' + LineEnding +
'</html>';

{ --- HTTP Server Implementation --- }

function ExtractUrlParam(const Query, Key: string): string;
var
  Parts, Sub: TStringArray;
  P, K, V: string;
begin
  Result := '';
  Parts := Query.Split(['&']);
  for P in Parts do
  begin
    Sub := P.Split(['=']);
    if Length(Sub) = 2 then
    begin
      K := Sub[0];
      V := Sub[1];
      if K = Key then
        Exit(V);
    end;
  end;
end;

procedure RunServer;
var
  ListenSock, ClientSock: LongInt;
  ServerAddr, ClientAddr: TInetSockAddr;
  AddrLen: LongInt;
  Port: Word;
  Url: string;
  Buffer: array[0..8191] of Char;
  BytesRead: LongInt;
  ReqStr, RequestLine, Path, Query, Action: string;
  LineParts, UrlParts: TStringArray;
  Game: TGameState;
  ResponseHeader, ResponseBody: string;
begin
  ListenSock := fpSocket(AF_INET, SOCK_STREAM, 0);
  if ListenSock < 0 then
  begin
    WriteLn(StdErr, 'Hiba: Nem sikerült a socket létrehozása!');
    Halt(1);
  end;

  FillChar(ServerAddr, SizeOf(ServerAddr), 0);
  ServerAddr.sin_family := AF_INET;
  ServerAddr.sin_port := htons(0); // auto-port
  ServerAddr.sin_addr := StrToNetAddr('127.0.0.1');

  if fpBind(ListenSock, @ServerAddr, SizeOf(ServerAddr)) < 0 then
  begin
    WriteLn(StdErr, 'Hiba: Nem sikerült a socket bindolása!');
    CloseSocket(ListenSock);
    Halt(1);
  end;

  AddrLen := SizeOf(ServerAddr);
  fpGetSockName(ListenSock, @ServerAddr, @AddrLen);
  Port := ntohs(ServerAddr.sin_port);
  Url := 'http://127.0.0.1:' + IntToStr(Port);

  if fpListen(ListenSock, 16) < 0 then
  begin
    WriteLn(StdErr, 'Hiba: Nem sikerült a listen indítása!');
    CloseSocket(ListenSock);
    Halt(1);
  end;

  WriteLn('♠ ♥ Blackjack Casino (21) ♦ ♣');
  WriteLn('Pascal Web GUI elérhető: ' + Url);
  WriteLn('A böngésző automatikusan megnyílik. Nyomj Ctrl+C billentyűt a leállításhoz.');

  // Open browser using absolute path
  if FileExists('/usr/bin/xdg-open') then
    fpsystem(PChar('/usr/bin/xdg-open ' + Url + ' >/dev/null 2>&1 &'))
  else if FileExists('/usr/bin/open') then
    fpsystem(PChar('/usr/bin/open ' + Url + ' >/dev/null 2>&1 &'));

  Game := TGameState.Create;
  try
    while True do
    begin
      AddrLen := SizeOf(ClientAddr);
      ClientSock := fpAccept(ListenSock, @ClientAddr, @AddrLen);
      if ClientSock < 0 then
        Continue;

      FillChar(Buffer, SizeOf(Buffer), 0);
      BytesRead := fpRecv(ClientSock, @Buffer, SizeOf(Buffer) - 1, 0);
      if BytesRead > 0 then
      begin
        ReqStr := Buffer;
        LineParts := ReqStr.Split([#13#10, #10]);
        if Length(LineParts) > 0 then
        begin
          RequestLine := LineParts[0];
          LineParts := RequestLine.Split([' ']);
          if Length(LineParts) >= 2 then
          begin
            Path := LineParts[1];
            Query := '';
            UrlParts := Path.Split(['?']);
            if Length(UrlParts) = 2 then
            begin
              Path := UrlParts[0];
              Query := UrlParts[1];
            end;

            if Path = '/api/state' then
            begin
              ResponseBody := Game.ToJson;
              ResponseHeader := 'HTTP/1.1 200 OK'#13#10 +
                                'Content-Type: application/json; charset=utf-8'#13#10 +
                                'Content-Length: ' + IntToStr(Length(ResponseBody)) + #13#10 +
                                'Connection: close'#13#10#13#10;
              fpSend(ClientSock, PChar(ResponseHeader), Length(ResponseHeader), 0);
              fpSend(ClientSock, PChar(ResponseBody), Length(ResponseBody), 0);
            end
            else if Path = '/api/action' then
            begin
              Action := ExtractUrlParam(Query, 'action');
              if Action = 'deal' then Game.ActionDeal
              else if Action = 'hit' then Game.ActionHit
              else if Action = 'stand' then Game.ActionStand
              else if Action = 'double' then Game.ActionDouble
              else if Action = 'refill' then Game.ActionRefill
              else if Action = 'bet' then Game.ActionBet(StrToIntDef(ExtractUrlParam(Query, 'delta'), 0))
              else if Action = 'deck' then Game.ActionSetDecks(StrToIntDef(ExtractUrlParam(Query, 'count'), 1));

              ResponseBody := Game.ToJson;
              ResponseHeader := 'HTTP/1.1 200 OK'#13#10 +
                                'Content-Type: application/json; charset=utf-8'#13#10 +
                                'Content-Length: ' + IntToStr(Length(ResponseBody)) + #13#10 +
                                'Connection: close'#13#10#13#10;
              fpSend(ClientSock, PChar(ResponseHeader), Length(ResponseHeader), 0);
              fpSend(ClientSock, PChar(ResponseBody), Length(ResponseBody), 0);
            end
            else
            begin
              ResponseBody := HTML_PAGE;
              ResponseHeader := 'HTTP/1.1 200 OK'#13#10 +
                                'Content-Type: text/html; charset=utf-8'#13#10 +
                                'Content-Length: ' + IntToStr(Length(ResponseBody)) + #13#10 +
                                'Connection: close'#13#10#13#10;
              fpSend(ClientSock, PChar(ResponseHeader), Length(ResponseHeader), 0);
              fpSend(ClientSock, PChar(ResponseBody), Length(ResponseBody), 0);
            end;
          end;
        end;
      end;
      CloseSocket(ClientSock);
    end;
  finally
    Game.Free;
    CloseSocket(ListenSock);
  end;
end;

begin
  RunServer;
end.
