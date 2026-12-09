unit MainForm;

{$mode objfpc}{$H+}

interface

uses
  Classes, SysUtils, Forms, Controls, Graphics, Dialogs, StdCtrls, ExtCtrls, Math;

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

  { TMainForm }

  TMainForm = class(TForm)
    PanelTop: TPanel;
    PanelTable: TPanel;
    PanelControls: TPanel;
    LabelTitle: TLabel;
    LabelSubtitle: TLabel;
    LabelDecks: TLabel;
    BtnDeck1: TButton;
    BtnDeck4: TButton;
    LabelChips: TLabel;
    LabelBet: TLabel;
    LabelBanner: TLabel;
    PanelDealer: TPanel;
    LabelDealer: TLabel;
    MemoDealer: TMemo;
    PanelPlayers: TPanel;
    PanelX: TPanel;
    LabelX: TLabel;
    MemoX: TMemo;
    LabelXStatus: TLabel;
    PanelPlayer: TPanel;
    LabelPlayer: TLabel;
    MemoPlayer: TMemo;
    LabelPlayerStatus: TLabel;
    PanelZ: TPanel;
    LabelZ: TLabel;
    MemoZ: TMemo;
    LabelZStatus: TLabel;
    BtnBetMinus25: TButton;
    BtnBetPlus25: TButton;
    BtnBetPlus100: TButton;
    BtnDeal: TButton;
    BtnHit: TButton;
    BtnStand: TButton;
    BtnDouble: TButton;
    BtnRefill: TButton;
    procedure FormCreate(Sender: TObject);
    procedure FormDestroy(Sender: TObject);
    procedure BtnDeck1Click(Sender: TObject);
    procedure BtnDeck4Click(Sender: TObject);
    procedure BtnBetMinus25Click(Sender: TObject);
    procedure BtnBetPlus25Click(Sender: TObject);
    procedure BtnBetPlus100Click(Sender: TObject);
    procedure BtnDealClick(Sender: TObject);
    procedure BtnHitClick(Sender: TObject);
    procedure BtnStandClick(Sender: TObject);
    procedure BtnDoubleClick(Sender: TObject);
    procedure BtnRefillClick(Sender: TObject);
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

    function CardValue(const C: TCard): Integer;
    function CardSymbol(const C: TCard): string;
    function CardToString(const C: TCard): string;
    function HandToString(AHand: THand; HideFirst: Boolean = False): string;
    procedure BotPlay(const Name: string; AHand: THand; DealerUpcardVal: Integer);
    procedure EndRound;
    procedure UpdateUI;
  public
  end;

var
  MainForm: TMainForm;

implementation

{$R *.lfm}

{ TDeck }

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

{ THand }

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

{ TMainForm }

procedure TMainForm.FormCreate(Sender: TObject);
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

  LabelBanner.Caption := 'Válassz pakliméretet, állítsd be a tétet és kattints az Osztás gombra!';
  UpdateUI;
end;

procedure TMainForm.FormDestroy(Sender: TObject);
begin
  FDeck.Free;
  FDealerHand.Free;
  FXHand.Free;
  FPlayerHand.Free;
  FZHand.Free;
end;

function TMainForm.CardValue(const C: TCard): Integer;
begin
  if (C.Rank = 'J') or (C.Rank = 'Q') or (C.Rank = 'K') then
    Result := 10
  else if C.Rank = 'A' then
    Result := 11
  else
    Result := StrToIntDef(C.Rank, 0);
end;

function TMainForm.CardSymbol(const C: TCard): string;
begin
  if C.Suit = 'Spades' then Result := '♠'
  else if C.Suit = 'Hearts' then Result := '♥'
  else if C.Suit = 'Diamonds' then Result := '♦'
  else if C.Suit = 'Clubs' then Result := '♣'
  else Result := '?';
end;

function TMainForm.CardToString(const C: TCard): string;
begin
  Result := C.Rank + CardSymbol(C);
end;

function TMainForm.HandToString(AHand: THand; HideFirst: Boolean): string;
var
  I: Integer;
  Res: string;
begin
  if AHand.Count = 0 then Exit('(Üres)');
  Res := '';
  for I := 0 to AHand.Count - 1 do
  begin
    if (I = 1) and HideFirst then
      Res := Res + '[Rejtett lap]  '
    else
      Res := Res + '[' + CardToString(AHand.GetCard(I)) + ']  ';
  end;
  Result := Trim(Res);
end;

procedure TMainForm.BtnDeck1Click(Sender: TObject);
begin
  if FInRound then Exit;
  FNumDecks := 1;
  FDeck.NumDecks := 1;
  FDeck.Reset;
  LabelBanner.Caption := '1 pakli (52 lap) kiválasztva.';
  UpdateUI;
end;

procedure TMainForm.BtnDeck4Click(Sender: TObject);
begin
  if FInRound then Exit;
  FNumDecks := 4;
  FDeck.NumDecks := 4;
  FDeck.Reset;
  LabelBanner.Caption := '4 pakli (208 lap) kiválasztva.';
  UpdateUI;
end;

procedure TMainForm.BtnBetMinus25Click(Sender: TObject);
begin
  if FInRound then Exit;
  FCurrentBet := Max(10, FCurrentBet - 25);
  UpdateUI;
end;

procedure TMainForm.BtnBetPlus25Click(Sender: TObject);
begin
  if FInRound then Exit;
  if FChips >= 10 then
    FCurrentBet := Max(10, Min(FChips, FCurrentBet + 25))
  else
    FCurrentBet := 10;
  UpdateUI;
end;

procedure TMainForm.BtnBetPlus100Click(Sender: TObject);
begin
  if FInRound then Exit;
  if FChips >= 10 then
    FCurrentBet := Max(10, Min(FChips, FCurrentBet + 100))
  else
    FCurrentBet := 10;
  UpdateUI;
end;

procedure TMainForm.BotPlay(const Name: string; AHand: THand; DealerUpcardVal: Integer);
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

procedure TMainForm.BtnDealClick(Sender: TObject);
var
  DealerUpcardVal: Integer;
begin
  if FChips < 10 then
  begin
    LabelBanner.Caption := 'Nincs elég zsetonod! Kattints az Újratöltés gombra.';
    Exit;
  end;

  if FCurrentBet > FChips then
    FCurrentBet := FChips;

  Dec(FChips, FCurrentBet);
  FInRound := True;
  FHideDealer := True;

  FXHand.Clear;
  FPlayerHand.Clear;
  FZHand.Clear;
  FDealerHand.Clear;

  FXHand.AddCard(FDeck.Draw);
  FPlayerHand.AddCard(FDeck.Draw);
  FZHand.AddCard(FDeck.Draw);
  FDealerHand.AddCard(FDeck.Draw);

  FXHand.AddCard(FDeck.Draw);
  FPlayerHand.AddCard(FDeck.Draw);
  FZHand.AddCard(FDeck.Draw);
  FDealerHand.AddCard(FDeck.Draw);

  DealerUpcardVal := CardValue(FDealerHand.GetCard(0));
  BotPlay('X', FXHand, DealerUpcardVal);

  if FXHand.IsBusted then
    LabelXStatus.Caption := Format('Besokallt (%d)', [FXHand.Score])
  else
    LabelXStatus.Caption := Format('Megállt (%d)', [FXHand.Score]);

  LabelPlayerStatus.Caption := 'Te következel!';
  LabelZStatus.Caption := 'Várakozik...';
  LabelBanner.Caption := 'Mit lépsz? Lapkérés (Hit), Megállás (Stand) vagy Duplázás (Double)?';

  if FPlayerHand.IsBlackjack or FDealerHand.IsBlackjack then
    EndRound;

  UpdateUI;
end;

procedure TMainForm.BtnHitClick(Sender: TObject);
begin
  if not FInRound then Exit;
  FPlayerHand.AddCard(FDeck.Draw);
  if FPlayerHand.Score >= 21 then
    EndRound
  else
    UpdateUI;
end;

procedure TMainForm.BtnStandClick(Sender: TObject);
begin
  if not FInRound then Exit;
  EndRound;
end;

procedure TMainForm.BtnDoubleClick(Sender: TObject);
begin
  if (not FInRound) or (FPlayerHand.Count <> 2) or (FChips < FCurrentBet) then Exit;
  Dec(FChips, FCurrentBet);
  FCurrentBet := FCurrentBet * 2;
  FPlayerHand.AddCard(FDeck.Draw);
  EndRound;
end;

procedure TMainForm.BtnRefillClick(Sender: TObject);
begin
  FChips := 1000;
  LabelBanner.Caption := 'Egyenleg újratöltve: $1000! Jó játékot!';
  UpdateUI;
end;

procedure TMainForm.EndRound;
var
  DealerUpcardVal, DScore, PScore, XScore, ZScore, Profit: Integer;
  AnyoneAlive, PBj, DBj, XBj, ZBj: Boolean;
begin
  FInRound := False;
  FHideDealer := False;

  DealerUpcardVal := CardValue(FDealerHand.GetCard(0));
  BotPlay('Z', FZHand, DealerUpcardVal);

  PScore := FPlayerHand.Score;
  AnyoneAlive := (not FXHand.IsBusted) or (not FPlayerHand.IsBusted) or (not FZHand.IsBusted);
  if AnyoneAlive then
  begin
    while FDealerHand.Score < 17 do
      FDealerHand.AddCard(FDeck.Draw);
  end;

  DScore := FDealerHand.Score;
  DBj := FDealerHand.IsBlackjack;

  // X Evaluation
  XScore := FXHand.Score;
  XBj := FXHand.IsBlackjack;
  if FXHand.IsBusted then
    LabelXStatus.Caption := Format('Besokallt (%d) - Vesztett', [XScore])
  else if XBj and DBj then
    LabelXStatus.Caption := 'Blackjack Push!'
  else if XBj then
    LabelXStatus.Caption := '★ Blackjack Nyert! ★'
  else if DBj then
    LabelXStatus.Caption := 'Osztó BJ - Vesztett'
  else if FDealerHand.IsBusted or (XScore > DScore) then
    LabelXStatus.Caption := Format('Nyert (%d vs %d)', [XScore, DScore])
  else if DScore > XScore then
    LabelXStatus.Caption := Format('Vesztett (%d vs %d)', [XScore, DScore])
  else
    LabelXStatus.Caption := Format('Döntetlen (%d)', [XScore]);

  // Z Evaluation
  ZScore := FZHand.Score;
  ZBj := FZHand.IsBlackjack;
  if FZHand.IsBusted then
    LabelZStatus.Caption := Format('Besokallt (%d) - Vesztett', [ZScore])
  else if ZBj and DBj then
    LabelZStatus.Caption := 'Blackjack Push!'
  else if ZBj then
    LabelZStatus.Caption := '★ Blackjack Nyert! ★'
  else if DBj then
    LabelZStatus.Caption := 'Osztó BJ - Vesztett'
  else if FDealerHand.IsBusted or (ZScore > DScore) then
    LabelZStatus.Caption := Format('Nyert (%d vs %d)', [ZScore, DScore])
  else if DScore > ZScore then
    LabelZStatus.Caption := Format('Vesztett (%d vs %d)', [ZScore, DScore])
  else
    LabelZStatus.Caption := Format('Döntetlen (%d)', [ZScore]);

  // Player Evaluation
  PBj := FPlayerHand.IsBlackjack;
  if FPlayerHand.IsBusted then
  begin
    LabelBanner.Caption := Format('Besokalltál (%d)! Vesztettél: -$%d.', [PScore, FCurrentBet]);
    LabelPlayerStatus.Caption := Format('Besokallt (%d) - Vesztett', [PScore]);
  end
  else if PBj and DBj then
  begin
    LabelBanner.Caption := 'Mindkét félnek Blackjackje van! Döntetlen (Push)!';
    Inc(FChips, FCurrentBet);
    LabelPlayerStatus.Caption := 'Blackjack Push';
  end
  else if PBj then
  begin
    Profit := Trunc(FCurrentBet * 1.5);
    LabelBanner.Caption := Format('★ BLACKJACK! ★ Nyertél: +$%d!', [Profit]);
    Inc(FChips, FCurrentBet + Profit);
    LabelPlayerStatus.Caption := '★ BLACKJACK Nyert (3:2) ★';
  end
  else if DBj then
  begin
    LabelBanner.Caption := Format('Az osztónak Blackjackje van! Vesztettél: -$%d.', [FCurrentBet]);
    LabelPlayerStatus.Caption := 'Osztó BJ - Vesztett';
  end
  else if FDealerHand.IsBusted then
  begin
    LabelBanner.Caption := Format('Az osztó besokallt (%d)! Nyertél: +$%d!', [DScore, FCurrentBet]);
    Inc(FChips, FCurrentBet * 2);
    LabelPlayerStatus.Caption := Format('Nyert! Osztó besokallt (%d)', [DScore]);
  end
  else if PScore > DScore then
  begin
    LabelBanner.Caption := Format('Nyertél (%d vs %d)! Nyeremény: +$%d!', [PScore, DScore, FCurrentBet]);
    Inc(FChips, FCurrentBet * 2);
    LabelPlayerStatus.Caption := Format('Nyert (%d vs %d)', [PScore, DScore]);
  end
  else if DScore > PScore then
  begin
    LabelBanner.Caption := Format('Az osztó nyert (%d vs %d)! Vesztettél: -$%d.', [DScore, PScore, FCurrentBet]);
    LabelPlayerStatus.Caption := Format('Vesztett (%d vs %d)', [PScore, DScore]);
  end
  else
  begin
    LabelBanner.Caption := Format('Döntetlen (Push, %d pont)! Tét visszajár.', [PScore]);
    Inc(FChips, FCurrentBet);
    LabelPlayerStatus.Caption := Format('Döntetlen Push (%d)', [PScore]);
  end;

  UpdateUI;
end;

procedure TMainForm.UpdateUI;
var
  DScoreText: string;
begin
  if FHideDealer and (FDealerHand.Count >= 2) then
    DScoreText := Format('%d+?', [CardValue(FDealerHand.GetCard(0))])
  else
    DScoreText := IntToStr(FDealerHand.Score);

  LabelDealer.Caption := Format('Osztó keze (%s pont):', [DScoreText]);
  MemoDealer.Text := HandToString(FDealerHand, FHideDealer);

  LabelX.Caption := Format('X (Gép): %d pont', [FXHand.Score]);
  MemoX.Text := HandToString(FXHand);

  LabelPlayer.Caption := Format('Játékos (Te): %d pont', [FPlayerHand.Score]);
  MemoPlayer.Text := HandToString(FPlayerHand);

  LabelZ.Caption := Format('Z (Gép): %d pont', [FZHand.Score]);
  MemoZ.Text := HandToString(FZHand);

  LabelChips.Caption := Format('Zseton: $%d', [FChips]);
  LabelBet.Caption := Format('Tét: $%d', [FCurrentBet]);

  if FNumDecks = 1 then
  begin
    BtnDeck1.Caption := '[✓] 1 pakli (52 lap)';
    BtnDeck4.Caption := '4 pakli (208 lap)';
  end
  else
  begin
    BtnDeck1.Caption := '1 pakli (52 lap)';
    BtnDeck4.Caption := '[✓] 4 pakli (208 lap)';
  end;

  BtnDeck1.Enabled := not FInRound;
  BtnDeck4.Enabled := not FInRound;

  BtnBetMinus25.Visible := not FInRound;
  BtnBetPlus25.Visible := not FInRound;
  BtnBetPlus100.Visible := not FInRound;
  BtnDeal.Visible := not FInRound;

  BtnHit.Visible := FInRound;
  BtnStand.Visible := FInRound;
  BtnDouble.Visible := FInRound;
  BtnDouble.Enabled := (FChips >= FCurrentBet) and (FPlayerHand.Count = 2);

  BtnRefill.Visible := (not FInRound) and (FChips < 10);
end;

end.
