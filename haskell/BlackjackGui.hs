{-# LANGUAGE ForeignFunctionInterface #-}

{-
  Blackjack (21) - Haskell Web GUI Implementation
  Casino Multi-Player Table:
  - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
  - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
  - Blackjack pays 3:2, Dealer stands on 17+
  - In-process HTTP server using pure stdlib FFI sockets (base + time only)
-}

module Main where

import Control.Concurrent (MVar, newMVar, modifyMVar, forkIO, threadDelay)
import Control.Monad (forever, when)
import Data.Bits (xor, shiftL, shiftR)
import Data.Char (ord)
import Data.List (intercalate)
import Data.Time.Clock.POSIX (getPOSIXTime)
import Data.Word (Word16, Word32, Word64)
import Foreign (Ptr, castPtr, nullPtr, alloca, allocaBytes, fillBytes, poke, pokeByteOff, peekByteOff)
import Foreign.C.Types (CInt(..), CSize(..))
import Foreign.C.String (CString, withCStringLen, peekCStringLen)
import System.Info (os)
import System.Process (spawnCommand)
import Text.Read (readMaybe)

foreign import ccall "socket" c_socket :: CInt -> CInt -> CInt -> IO CInt
foreign import ccall "bind" c_bind :: CInt -> Ptr () -> CInt -> IO CInt
foreign import ccall "listen" c_listen :: CInt -> CInt -> IO CInt
foreign import ccall "accept" c_accept :: CInt -> Ptr () -> Ptr CInt -> IO CInt
foreign import ccall "getsockname" c_getsockname :: CInt -> Ptr () -> Ptr CInt -> IO CInt
foreign import ccall "close" c_close :: CInt -> IO CInt
foreign import ccall "recv" c_recv :: CInt -> CString -> CSize -> CInt -> IO CInt
foreign import ccall "send" c_send :: CInt -> CString -> CSize -> CInt -> IO CInt

data Suit = Spades | Hearts | Diamonds | Clubs
  deriving (Eq, Show)

data Rank = R2 | R3 | R4 | R5 | R6 | R7 | R8 | R9 | R10 | J | Q | K | A
  deriving (Eq, Show)

data Card = Card { cardRank :: Rank, cardSuit :: Suit }
  deriving (Eq, Show)

rankString :: Rank -> String
rankString R2  = "2"
rankString R3  = "3"
rankString R4  = "4"
rankString R5  = "5"
rankString R6  = "6"
rankString R7  = "7"
rankString R8  = "8"
rankString R9  = "9"
rankString R10 = "10"
rankString J   = "J"
rankString Q   = "Q"
rankString K   = "K"
rankString A   = "A"

suitSymbol :: Suit -> String
suitSymbol Spades   = "♠"
suitSymbol Hearts   = "♥"
suitSymbol Diamonds = "♦"
suitSymbol Clubs    = "♣"

isRed :: Suit -> Bool
isRed Hearts   = True
isRed Diamonds = True
isRed _        = False

cardValue :: Card -> Int
cardValue (Card A _) = 11
cardValue (Card r _) = case r of
  J -> 10; Q -> 10; K -> 10; R10 -> 10; R9 -> 9; R8 -> 8
  R7 -> 7; R6 -> 6; R5 -> 5; R4 -> 4; R3 -> 3; R2 -> 2

calcScore :: [Card] -> Int
calcScore cards =
  let total = sum (map cardValue cards)
      aces  = length (filter (\c -> cardRank c == A) cards)
  in adjustScore total aces
  where
    adjustScore t a
      | t > 21 && a > 0 = adjustScore (t - 10) (a - 1)
      | otherwise       = t

isBlackjack :: [Card] -> Bool
isBlackjack cs = length cs == 2 && calcScore cs == 21

cardToJson :: Card -> String
cardToJson (Card r s) =
  "{\"rank\":\"" ++ rankString r ++ "\",\"suit\":\"" ++ show s ++ "\",\"symbol\":\"" ++ suitSymbol s ++ "\",\"isRed\":" ++ (if isRed s then "true" else "false") ++ "}"

cardsToJson :: [Card] -> String
cardsToJson cs = "[" ++ intercalate "," (map cardToJson cs) ++ "]"

nextU64 :: Word64 -> Word64
nextU64 s =
  let s1 = s `xor` (s `shiftR` 12)
      s2 = s1 `xor` (s1 `shiftL` 25)
      s3 = s2 `xor` (s2 `shiftR` 27)
  in s3 * 0x2545F4914F6CDD1D

shuffleList :: Word64 -> [a] -> ([a], Word64)
shuffleList seed [] = ([], seed)
shuffleList seed xs = go (length xs) xs seed []
  where
    go 0 _ s acc = (acc, s)
    go n list s acc =
      let s' = nextU64 s
          idx = fromIntegral (s' `mod` fromIntegral n)
          (before, item : after) = splitAt idx list
      in go (n - 1) (before ++ after) s' (item : acc)

makeShoe :: Int -> Word64 -> ([Card], Word64)
makeShoe numDecks seed =
  let cards = [Card r s | _ <- [1..numDecks],
                          s <- [Spades, Hearts, Diamonds, Clubs],
                          r <- [R2, R3, R4, R5, R6, R7, R8, R9, R10, J, Q, K, A]]
  in shuffleList seed cards

drawCard :: Int -> ([Card], Word64) -> (Card, ([Card], Word64))
drawCard numDecks ([], s) = drawCard numDecks (makeShoe numDecks s)
drawCard numDecks (c : rest, s)
  | length rest < max 10 (numDecks * 12) =
      let (newCards, s') = makeShoe numDecks s in (c, (newCards, s'))
  | otherwise = (c, (rest, s))

data GameState = GameState
  { gsShoe         :: ([Card], Word64)
  , gsDealerHand   :: [Card]
  , gsXHand        :: [Card]
  , gsPlayerHand   :: [Card]
  , gsZHand        :: [Card]
  , gsNumDecks     :: Int
  , gsChips        :: Int
  , gsCurrentBet   :: Int
  , gsInRound      :: Bool
  , gsHideDealer   :: Bool
  , gsGameOver     :: Bool
  , gsMessage      :: String
  , gsMsgType      :: String
  , gsXStatus      :: (String, String)
  , gsPlayerStatus :: (String, String)
  , gsZStatus      :: (String, String)
  }

initGame :: Word64 -> GameState
initGame seed =
  let (cards, s) = makeShoe 1 seed
  in GameState
    { gsShoe         = (cards, s)
    , gsDealerHand   = []
    , gsXHand        = []
    , gsPlayerHand   = []
    , gsZHand        = []
    , gsNumDecks     = 1
    , gsChips        = 1000
    , gsCurrentBet   = 50
    , gsInRound      = False
    , gsHideDealer   = True
    , gsGameOver     = False
    , gsMessage      = "Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!"
    , gsMsgType      = "info"
    , gsXStatus      = ("", "")
    , gsPlayerStatus = ("", "")
    , gsZStatus      = ("", "")
    }

botPlay :: Int -> ([Card], Word64) -> [Card] -> Int -> ([Card], ([Card], Word64))
botPlay numDecks sh hand dealerUpcardVal
  | s >= 21 = (hand, sh)
  | hit =
      let (c, sh') = drawCard numDecks sh
      in botPlay numDecks sh' (hand ++ [c]) dealerUpcardVal
  | otherwise = (hand, sh)
  where
    s = calcScore hand
    hit = if s < 12 then True else if s <= 16 then dealerUpcardVal >= 7 else False

evalBotSeat :: [Card] -> Int -> Bool -> Bool -> (String, String)
evalBotSeat hand dScore dBust dBj
  | score > 21      = ("Besokallt (" ++ show score ++ ") - Vesztett", "lose")
  | bj && dBj       = ("Blackjack Push!", "push")
  | bj              = ("★ Blackjack Nyert! ★", "win")
  | dBj             = ("Osztó BJ - Vesztett", "lose")
  | dBust || score > dScore = ("Nyert (" ++ show score ++ " vs " ++ show dScore ++ ")", "win")
  | dScore > score  = ("Vesztett (" ++ show score ++ " vs " ++ show dScore ++ ")", "lose")
  | otherwise       = ("Döntetlen (" ++ show score ++ ")", "push")
  where
    score = calcScore hand
    bj    = isBlackjack hand

actionDeck :: Int -> GameState -> GameState
actionDeck count gs
  | gsInRound gs || (count /= 1 && count /= 4) = gs
  | otherwise =
      let (_, seed) = gsShoe gs
          sh' = makeShoe count seed
      in gs
        { gsNumDecks = count
        , gsShoe     = sh'
        , gsMessage  = "Pakliméret beállítva: " ++ show count ++ " pakli (" ++ show (count * 52) ++ " lap)."
        , gsMsgType  = "info"
        }

actionDeal :: GameState -> GameState
actionDeal gs
  | gsChips gs < 10 =
      gs { gsMessage  = "Nincs elég zsetonod! Kattints az Újratöltés gombra."
         , gsMsgType  = "lose"
         , gsGameOver = True
         }
  | otherwise =
      let nd = gsNumDecks gs
          bet = if gsCurrentBet gs > gsChips gs then gsChips gs else gsCurrentBet gs
          chips = gsChips gs - bet
          (x1, s1) = drawCard nd (gsShoe gs)
          (p1, s2) = drawCard nd s1
          (z1, s3) = drawCard nd s2
          (d1, s4) = drawCard nd s3
          (x2, s5) = drawCard nd s4
          (p2, s6) = drawCard nd s5
          (z2, s7) = drawCard nd s6
          (d2, s8) = drawCard nd s7
          xH0 = [x1, x2]
          pH  = [p1, p2]
          zH  = [z1, z2]
          dH  = [d1, d2]
          (xH, s9) = botPlay nd s8 xH0 (cardValue d1)
          xSc = calcScore xH
          xSt = if xSc > 21
                  then ("Besokallt (" ++ show xSc ++ ")", "lose")
                  else ("Megállt (" ++ show xSc ++ ")", "active")
          gs' = gs
            { gsShoe         = s9
            , gsXHand        = xH
            , gsPlayerHand   = pH
            , gsZHand        = zH
            , gsDealerHand   = dH
            , gsChips        = chips
            , gsCurrentBet   = bet
            , gsInRound      = True
            , gsHideDealer   = True
            , gsGameOver     = False
            , gsXStatus      = xSt
            , gsPlayerStatus = ("Te lépsz!", "active")
            , gsZStatus      = ("Várakozik...", "active")
            , gsMessage      = "Te következel! Hit, Stand vagy Double?"
            , gsMsgType      = "info"
            }
      in if isBlackjack pH || isBlackjack dH then endRound gs' else gs'

actionHit :: GameState -> GameState
actionHit gs
  | not (gsInRound gs) = gs
  | otherwise =
      let (card, s') = drawCard (gsNumDecks gs) (gsShoe gs)
          pH = gsPlayerHand gs ++ [card]
          gs' = gs { gsShoe = s', gsPlayerHand = pH }
      in if calcScore pH >= 21 then endRound gs' else gs'

actionStand :: GameState -> GameState
actionStand gs
  | not (gsInRound gs) = gs
  | otherwise = endRound gs

actionDouble :: GameState -> GameState
actionDouble gs
  | not (gsInRound gs) || length (gsPlayerHand gs) /= 2 || gsChips gs < gsCurrentBet gs = gs
  | otherwise =
      let chips = gsChips gs - gsCurrentBet gs
          bet = gsCurrentBet gs * 2
          (card, s') = drawCard (gsNumDecks gs) (gsShoe gs)
          pH = gsPlayerHand gs ++ [card]
          gs' = gs { gsShoe = s', gsChips = chips, gsCurrentBet = bet, gsPlayerHand = pH }
      in endRound gs'

actionBet :: Int -> GameState -> GameState
actionBet delta gs
  | gsInRound gs = gs
  | otherwise =
      let next = max 10 (gsCurrentBet gs + delta)
          bet = if next > gsChips gs then max 10 (gsChips gs) else next
      in gs { gsCurrentBet = bet }

actionRefill :: GameState -> GameState
actionRefill gs =
  gs { gsChips    = 1000
     , gsGameOver = False
     , gsMessage  = "Újratöltve: $1000! Jó játékot!"
     , gsMsgType  = "info"
     }

endRound :: GameState -> GameState
endRound gs =
  let nd = gsNumDecks gs
      dealerUpcardVal = case gsDealerHand gs of (c:_) -> cardValue c; [] -> 0
      (zH, s1) = botPlay nd (gsShoe gs) (gsZHand gs) dealerUpcardVal
      pScore = calcScore (gsPlayerHand gs)
      anyoneAlive = calcScore (gsXHand gs) <= 21 || pScore <= 21 || calcScore zH <= 21
      (dH, s2) = if anyoneAlive
                   then dealerDraw nd (gsDealerHand gs) s1
                   else (gsDealerHand gs, s1)
      dScore = calcScore dH
      dBust = dScore > 21
      dBj = isBlackjack dH
      xSt = evalBotSeat (gsXHand gs) dScore dBust dBj
      zSt = evalBotSeat zH dScore dBust dBj
      pBj = isBlackjack (gsPlayerHand gs)
      bet = gsCurrentBet gs
      (msg, msgT, pSt, chips)
        | pScore > 21 =
            ("Besokalltál (" ++ show pScore ++ ")! Vesztettél: -$" ++ show bet ++ ".", "lose",
             ("Besokallt (" ++ show pScore ++ ") - Vesztett", "lose"), gsChips gs)
        | pBj && dBj =
            ("Mindkét félnek Blackjackje van! Döntetlen (Push)!", "push",
             ("Blackjack Döntetlen (Push)", "push"), gsChips gs + bet)
        | pBj =
            let profit = floor (fromIntegral bet * (1.5 :: Double))
            in ("★ BLACKJACK! ★ Nyertél: +$" ++ show profit ++ "!", "win",
                ("★ BLACKJACK Nyert (3:2) ★", "win"), gsChips gs + bet + profit)
        | dBj =
            ("Az osztónak Blackjackje van! Vesztettél: -$" ++ show bet ++ ".", "lose",
             ("Osztó Blackjack - Vesztett", "lose"), gsChips gs)
        | dBust =
            ("Az osztó besokallt (" ++ show dScore ++ ")! Nyertél: +$" ++ show bet ++ "!", "win",
             ("Nyert! Osztó besokallt (" ++ show dScore ++ ")", "win"), gsChips gs + bet * 2)
        | pScore > dScore =
            ("Nyertél (" ++ show pScore ++ " vs " ++ show dScore ++ ")! Nyeremény: +$" ++ show bet ++ "!", "win",
             ("Nyert (" ++ show pScore ++ " vs " ++ show dScore ++ ")", "win"), gsChips gs + bet * 2)
        | dScore > pScore =
            ("Az osztó nyert (" ++ show dScore ++ " vs " ++ show pScore ++ ")! Vesztettél: -$" ++ show bet ++ ".", "lose",
             ("Vesztett (" ++ show pScore ++ " vs " ++ show dScore ++ ")", "lose"), gsChips gs)
        | otherwise =
            ("Döntetlen (Push, " ++ show pScore ++ " pont)! Tét visszajár.", "push",
             ("Döntetlen Push (" ++ show pScore ++ ")", "push"), gsChips gs + bet)
  in gs
    { gsShoe         = s2
    , gsZHand        = zH
    , gsDealerHand   = dH
    , gsInRound      = False
    , gsHideDealer   = False
    , gsGameOver     = chips < 10
    , gsChips        = chips
    , gsMessage      = msg
    , gsMsgType      = msgT
    , gsXStatus      = xSt
    , gsPlayerStatus = pSt
    , gsZStatus      = zSt
    }
  where
    dealerDraw nd hand sh
      | calcScore hand < 17 =
          let (c, shNext) = drawCard nd sh
          in dealerDraw nd (hand ++ [c]) shNext
      | otherwise = (hand, sh)

seatToJson :: String -> [Card] -> (String, String) -> String
seatToJson name hand (st, stType) =
  "{\"name\":\"" ++ name ++ "\",\"hand\":" ++ cardsToJson hand ++ ",\"score\":" ++ show (calcScore hand)
  ++ ",\"status\":\"" ++ st ++ "\",\"statusType\":\"" ++ stType ++ "\"}"

toJson :: GameState -> String
toJson gs =
  let (dCards, dScore) =
        if gsHideDealer gs && length (gsDealerHand gs) >= 2
          then case gsDealerHand gs of
                 (first : _) ->
                   ("[" ++ cardToJson first ++ ",{\"rank\":\"?\",\"suit\":\"hidden\",\"symbol\":\"?\",\"isRed\":false}]", cardValue first)
                 [] -> ("[]", 0)
          else (cardsToJson (gsDealerHand gs), calcScore (gsDealerHand gs))
  in "{\"dealerHand\":" ++ dCards
     ++ ",\"dealerScore\":" ++ show dScore
     ++ ",\"xSeat\":" ++ seatToJson "X (Gép)" (gsXHand gs) (gsXStatus gs)
     ++ ",\"playerSeat\":" ++ seatToJson "Játékos (Te)" (gsPlayerHand gs) (gsPlayerStatus gs)
     ++ ",\"zSeat\":" ++ seatToJson "Z (Gép)" (gsZHand gs) (gsZStatus gs)
     ++ ",\"chips\":" ++ show (gsChips gs)
     ++ ",\"currentBet\":" ++ show (gsCurrentBet gs)
     ++ ",\"numDecks\":" ++ show (gsNumDecks gs)
     ++ ",\"inRound\":" ++ (if gsInRound gs then "true" else "false")
     ++ ",\"hideDealer\":" ++ (if gsHideDealer gs then "true" else "false")
     ++ ",\"gameOver\":" ++ (if gsGameOver gs then "true" else "false")
     ++ ",\"message\":\"" ++ gsMessage gs ++ "\""
     ++ ",\"msgType\":\"" ++ gsMsgType gs ++ "\"}"

utf8Len :: String -> Int
utf8Len = sum . map charBytes
  where
    charBytes c
      | ord c <= 0x7F     = 1
      | ord c <= 0x7FF    = 2
      | ord c <= 0xFFFF   = 3
      | otherwise         = 4

htmlPage :: String
htmlPage = unlines
  [ "<!DOCTYPE html>"
  , "<html lang=\"hu\">"
  , "<head>"
  , "<meta charset=\"UTF-8\">"
  , "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
  , "<title>♠ ♥ Blackjack Casino (21) ♦ ♣</title>"
  , "<meta name=\"author\" content=\"Mihaly Nyilas, @dabzse, @mny, @mnyilas\">"
  , "<style>"
  , "  * { box-sizing: border-box; margin: 0; padding: 0; }"
  , "  body { font-family: 'Segoe UI', -apple-system, BlinkMacSystemFont, Roboto, sans-serif; background: #072e1a; color: #fff; display: flex; flex-direction: column; align-items: center; min-height: 100vh; padding: 12px; }"
  , "  h1 { color: #f3e5ab; margin: 10px 0 2px; font-size: 1.6em; }"
  , "  .subtitle { color: #a3c9a8; font-size: 0.85em; margin-bottom: 8px; }"
  , "  .deck-selector { display: flex; gap: 8px; margin-bottom: 12px; align-items: center; }"
  , "  .btn-deck { background: #1b4d32; color: #e0e0e0; border: 1px solid #3d7a55; padding: 6px 14px; border-radius: 6px; cursor: pointer; font-size: 0.85em; font-weight: bold; }"
  , "  .btn-deck.active { background: #d4af37; color: #000; border-color: #f3e5ab; }"
  , "  .table { background: linear-gradient(180deg, #0d4a2b 0%, #072e1a 100%); border: 2px solid #d4af37; border-radius: 12px; width: 940px; max-width: 98vw; padding: 18px 20px; box-shadow: 0 8px 24px rgba(0,0,0,0.5); margin-bottom: 12px; }"
  , "  .dealer-section { display: flex; flex-direction: column; align-items: center; margin-bottom: 16px; border-bottom: 1px dashed rgba(212,175,55,0.3); padding-bottom: 12px; }"
  , "  .players-row { display: grid; grid-template-columns: 1fr 1.15fr 1fr; gap: 14px; }"
  , "  .player-container { background: rgba(0,0,0,0.2); border: 1px solid #2e593f; border-radius: 8px; padding: 10px; display: flex; flex-direction: column; align-items: center; }"
  , "  .player-container.gold-focus { border: 2px solid #d4af37; background: rgba(212,175,55,0.08); box-shadow: 0 0 12px rgba(212,175,55,0.25); }"
  , "  .section-label { color: #f3e5ab; font-weight: bold; font-size: 0.95em; margin-bottom: 6px; text-align: center; }"
  , "  .hand { display: flex; gap: 8px; flex-wrap: wrap; min-height: 108px; justify-content: center; align-items: center; }"
  , "  .card { width: 70px; height: 102px; border-radius: 7px; position: relative; box-shadow: 2px 3px 6px rgba(0,0,0,0.4); flex-shrink: 0; }"
  , "  .card.face { background: #fff; border: 1px solid #b0bec5; }"
  , "  .card.back { background: #1a253a; border: 2px solid #fff; display: flex; align-items: center; justify-content: center; }"
  , "  .card.back .back-sym { font-size: 26px; color: #4a607a; }"
  , "  .card .top-left { position: absolute; top: 4px; left: 5px; font-size: 11px; font-weight: bold; line-height: 1.1; }"
  , "  .card .center { position: absolute; top: 50%; left: 50%; transform: translate(-50%, -50%); font-size: 24px; }"
  , "  .card .bottom-right { position: absolute; bottom: 4px; right: 5px; font-size: 11px; font-weight: bold; transform: rotate(180deg); line-height: 1.1; }"
  , "  .card.red { color: #d32f2f; } .card.black { color: #212121; }"
  , "  .seat-status { font-size: 0.85em; font-weight: bold; margin-top: 6px; min-height: 1.3em; text-align: center; }"
  , "  #banner { font-weight: bold; font-size: 1.05em; margin: 8px 0; min-height: 1.5em; text-align: center; }"
  , "  .win { color: #66bb6a; } .lose { color: #ef5350; } .push { color: #ffca28; } .info { color: #fff; } .active { color: #81d4fa; }"
  , "  .status { display: flex; justify-content: space-between; width: 940px; max-width: 98vw; padding: 0 8px; margin-bottom: 8px; }"
  , "  .chips { color: #81c784; font-weight: bold; font-size: 1.05em; } .bet-label { color: #f3e5ab; font-weight: bold; font-size: 1.05em; }"
  , "  .controls { display: flex; gap: 8px; margin-bottom: 12px; flex-wrap: wrap; justify-content: center; }"
  , "  button { font-size: 0.9em; font-weight: bold; padding: 8px 16px; border: none; border-radius: 6px; cursor: pointer; transition: filter 0.15s; }"
  , "  button:hover { filter: brightness(1.15); } button:disabled { opacity: 0.5; cursor: default; filter: none; }"
  , "  .btn-bet { background: #37474f; color: #fff; } .btn-deal { background: #d4af37; color: #000; padding: 8px 24px; font-size: 1em; }"
  , "  .btn-hit { background: #2e7d32; color: #fff; padding: 8px 20px; } .btn-stand { background: #c62828; color: #fff; padding: 8px 20px; }"
  , "  .btn-double { background: #0277bd; color: #fff; padding: 8px 20px; } .btn-refill { background: #6a1b9a; color: #fff; padding: 8px 20px; }"
  , "</style>"
  , "</head>"
  , "<body>"
  , "  <h1>♠ BLACKJACK CASINO ♦</h1>"
  , "  <div class=\"subtitle\">Asztal: [X (Gép)] — [Játékos (Te)] — [Z (Gép)] • Osztó 17-nél áll • Blackjack fizet 3:2 (Haskell GUI)</div>"
  , "  <div class=\"deck-selector\">"
  , "    <span style=\"font-size:0.85em;color:#f3e5ab;font-weight:bold;\">Pakli:</span>"
  , "    <button class=\"btn-deck\" id=\"btnDeck1\" onclick=\"doAction('deck','count=1')\">1 pakli (52 lap)</button>"
  , "    <button class=\"btn-deck\" id=\"btnDeck4\" onclick=\"doAction('deck','count=4')\">4 pakli (208 lap)</button>"
  , "  </div>"
  , "  <div class=\"table\">"
  , "    <div class=\"dealer-section\"><div class=\"section-label\" id=\"dealerLabel\">Osztó keze (? pont):</div><div class=\"hand\" id=\"dealerHand\"></div></div>"
  , "    <div class=\"players-row\">"
  , "      <div class=\"player-container\"><div class=\"section-label\" id=\"xLabel\">X (Gép): 0 pont</div><div class=\"hand\" id=\"xHand\"></div><div class=\"seat-status\" id=\"xStatus\"></div></div>"
  , "      <div class=\"player-container gold-focus\"><div class=\"section-label\" id=\"playerLabel\">Játékos (Te): 0 pont</div><div class=\"hand\" id=\"playerHand\"></div><div class=\"seat-status\" id=\"playerStatus\"></div></div>"
  , "      <div class=\"player-container\"><div class=\"section-label\" id=\"zLabel\">Z (Gép): 0 pont</div><div class=\"hand\" id=\"zHand\"></div><div class=\"seat-status\" id=\"zStatus\"></div></div>"
  , "    </div>"
  , "  </div>"
  , "  <div id=\"banner\" class=\"info\">Válassz paklit, állítsd be a tétet és kattints az Osztás gombra!</div>"
  , "  <div class=\"status\"><span class=\"chips\" id=\"chipsLabel\">Zseton: $1000</span><span class=\"bet-label\" id=\"betLabel\">Tét: $50</span></div>"
  , "  <div class=\"controls\" id=\"betControls\"><button class=\"btn-bet\" onclick=\"doAction('bet','delta=-25')\">-25</button><button class=\"btn-bet\" onclick=\"doAction('bet','delta=25')\">+25</button><button class=\"btn-bet\" onclick=\"doAction('bet','delta=100')\">+100</button><button class=\"btn-deal\" onclick=\"doAction('deal')\">OSZTÁS</button></div>"
  , "  <div class=\"controls\" id=\"actionControls\" style=\"display:none\"><button class=\"btn-hit\" onclick=\"doAction('hit')\">Lapkérés (Hit)</button><button class=\"btn-stand\" onclick=\"doAction('stand')\">Megállás (Stand)</button><button class=\"btn-double\" id=\"btnDouble\" onclick=\"doAction('double')\">Duplázás (Double)</button></div>"
  , "  <div class=\"controls\" id=\"refillControls\" style=\"display:none\"><button class=\"btn-refill\" onclick=\"doAction('refill')\">Újratöltés ($1000)</button></div>"
  , "<script>"
  , "function renderCard(c){if(c.suit==='hidden')return '<div class=\"card back\"><span class=\"back-sym\">♠</span></div>';const cls=c.isRed?'red':'black';return '<div class=\"card face '+cls+'\"><span class=\"top-left\">'+c.rank+c.symbol+'</span><span class=\"center\">'+c.symbol+'</span><span class=\"bottom-right\">'+c.rank+c.symbol+'</span></div>';}"
  , "function updateUI(s){document.getElementById('dealerHand').innerHTML=(s.dealerHand||[]).map(renderCard).join('');document.getElementById('xHand').innerHTML=(s.xSeat&&s.xSeat.hand?s.xSeat.hand:[]).map(renderCard).join('');document.getElementById('playerHand').innerHTML=(s.playerSeat&&s.playerSeat.hand?s.playerSeat.hand:[]).map(renderCard).join('');document.getElementById('zHand').innerHTML=(s.zSeat&&s.zSeat.hand?s.zSeat.hand:[]).map(renderCard).join('');document.getElementById('dealerLabel').textContent='Osztó keze ('+s.dealerScore+' pont):';document.getElementById('xLabel').textContent='X (Gép): '+(s.xSeat?s.xSeat.score:0)+' pont';document.getElementById('playerLabel').textContent='Játékos (Te): '+(s.playerSeat?s.playerSeat.score:0)+' pont';document.getElementById('zLabel').textContent='Z (Gép): '+(s.zSeat?s.zSeat.score:0)+' pont';const xSt=document.getElementById('xStatus');xSt.textContent=s.xSeat?s.xSeat.status:'';xSt.className='seat-status '+(s.xSeat?s.xSeat.statusType:'');const pSt=document.getElementById('playerStatus');pSt.textContent=s.playerSeat?s.playerSeat.status:'';pSt.className='seat-status '+(s.playerSeat?s.playerSeat.statusType:'');const zSt=document.getElementById('zStatus');zSt.textContent=s.zSeat?s.zSeat.status:'';zSt.className='seat-status '+(s.zSeat?s.zSeat.statusType:'');document.getElementById('chipsLabel').textContent='Zseton: $'+s.chips;document.getElementById('betLabel').textContent='Tét: $'+s.currentBet;const banner=document.getElementById('banner');banner.textContent=s.message;banner.className=s.msgType;document.getElementById('btnDeck1').className='btn-deck'+(s.numDecks===1?' active':'');document.getElementById('btnDeck4').className='btn-deck'+(s.numDecks===4?' active':'');document.getElementById('btnDeck1').disabled=s.inRound;document.getElementById('btnDeck4').disabled=s.inRound;document.getElementById('betControls').style.display=s.inRound?'none':'flex';document.getElementById('actionControls').style.display=s.inRound?'flex':'none';document.getElementById('refillControls').style.display=s.gameOver?'flex':'none';document.getElementById('btnDouble').disabled=s.chips<s.currentBet||(s.playerSeat&&s.playerSeat.hand&&s.playerSeat.hand.length!==2);}"
  , "async function doAction(a,e){const u='/api/action?action='+a+(e?'&'+e:'');const r=await fetch(u);updateUI(await r.json());}"
  , "fetch('/api/state').then(r=>r.json()).then(updateUI);"
  , "</script>"
  , "</body>"
  , "</html>"
  ]

openBrowser :: String -> IO ()
openBrowser url = do
  let cmd = case os of
              "linux"  -> "/usr/bin/xdg-open " ++ url
              "darwin" -> "/usr/bin/open " ++ url
              _        -> "cmd /c start " ++ url
  _ <- spawnCommand (cmd ++ " >/dev/null 2>&1")
  return ()

parseParam :: String -> String -> String
parseParam key query =
  let pairs = splitOn '&' query
  in case lookup key (map (breakOn '=') pairs) of
       Just v  -> v
       Nothing -> ""
  where
    splitOn _ "" = []
    splitOn c s =
      let (headS, tailS) = break (== c) s
      in headS : case tailS of
                   []      -> []
                   (_ : t) -> splitOn c t

    breakOn c s =
      let (k, v) = break (== c) s
      in (k, case v of [] -> ""; (_:rest) -> rest)

handleClient :: CInt -> MVar GameState -> IO ()
handleClient clientFd gVar = allocaBytes 2048 $ \buf -> do
  bytesRead <- c_recv clientFd buf 2048 0
  when (bytesRead > 0) $ do
    rawReq <- peekCStringLen (buf, fromIntegral bytesRead)
    case lines rawReq of
      (requestLine : _) -> do
        let parts = words requestLine
        case parts of
          (_ : fullPath : _) -> do
            let (path, query) = case break (== '?') fullPath of
                                  (p, '?' : q) -> (p, q)
                                  (p, _)       -> (p, "")
            case path of
              "/" -> do
                let resp = "HTTP/1.1 200 OK\r\nContent-Type: text/html; charset=utf-8\r\nContent-Length: "
                           ++ show (utf8Len htmlPage) ++ "\r\nConnection: close\r\n\r\n" ++ htmlPage
                sendResponse clientFd resp

              "/api/state" -> do
                json <- modifyMVar gVar (\gs -> return (gs, toJson gs))
                let resp = "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: "
                           ++ show (utf8Len json) ++ "\r\nConnection: close\r\n\r\n" ++ json
                sendResponse clientFd resp

              "/api/action" -> do
                let act = parseParam "action" query
                    delta = case readMaybe (parseParam "delta" query) of
                              Just d  -> d
                              Nothing -> 0
                    count = case readMaybe (parseParam "count" query) of
                              Just c  -> c
                              Nothing -> 1
                json <- modifyMVar gVar $ \gs -> do
                  let gs' = case act of
                              "deck"   -> actionDeck count gs
                              "deal"   -> actionDeal gs
                              "hit"    -> actionHit gs
                              "stand"  -> actionStand gs
                              "double" -> actionDouble gs
                              "bet"    -> actionBet delta gs
                              "refill" -> actionRefill gs
                              _        -> gs
                  return (gs', toJson gs')
                let resp = "HTTP/1.1 200 OK\r\nContent-Type: application/json; charset=utf-8\r\nContent-Length: "
                           ++ show (utf8Len json) ++ "\r\nConnection: close\r\n\r\n" ++ json
                sendResponse clientFd resp

              _ -> do
                let resp = "HTTP/1.1 404 Not Found\r\nContent-Length: 0\r\nConnection: close\r\n\r\n"
                sendResponse clientFd resp

          _ -> return ()
      _ -> return ()
  _ <- c_close clientFd
  return ()

sendResponse :: CInt -> String -> IO ()
sendResponse fd str = withCStringLen str $ \(cStr, byteLen) -> do
  _ <- c_send fd cStr (fromIntegral byteLen) 0
  return ()

main :: IO ()
main = do
  posixTime <- getPOSIXTime
  let seed = floor (posixTime * 1000) :: Word64
  gVar <- newMVar (initGame seed)

  serverFd <- c_socket 2 1 0
  allocaBytes 16 $ \addr -> do
    fillBytes addr 0 16
    pokeByteOff addr 0 (2 :: Word16)
    pokeByteOff addr 2 (0 :: Word16)
    pokeByteOff addr 4 (0x0100007f :: Word32)
    _ <- c_bind serverFd (castPtr addr) 16
    _ <- c_listen serverFd 10

    alloca $ \lenPtr -> do
      poke lenPtr 16
      _ <- c_getsockname serverFd (castPtr addr) lenPtr
      portRaw <- peekByteOff addr 2 :: IO Word16
      let port = (fromIntegral (portRaw `div` 256) + fromIntegral (portRaw `mod` 256) * 256) :: Int
          url = "http://127.0.0.1:" ++ show port

      putStrLn "♠ ♥ Blackjack Casino (21) ♦ ♣"
      putStrLn $ "Haskell GUI elérhető: " ++ url
      putStrLn "Nyomj Ctrl+C billentyűt a kilépéshez."

      _ <- forkIO $ do
        threadDelay 300000
        openBrowser url

      forever $ do
        clientFd <- c_accept serverFd nullPtr nullPtr
        when (clientFd >= 0) $ do
          _ <- forkIO $ handleClient clientFd gVar
          return ()
