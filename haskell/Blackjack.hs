{-
  Blackjack (21) - Haskell CLI Implementation
  Casino Multi-Player Table:
  - Selectable 1 deck (52 cards, default) or 4 decks (208 cards)
  - 3 seats: Seat 1: X (Gép), Seat 2: Játékos (Te), Seat 3: Z (Gép)
  - Blackjack pays 3:2, Dealer stands on 17+
  - Hit, Stand, Double Down
  - Zero external package dependencies (base + time only)
-}

module Main where

import Control.Concurrent (threadDelay)
import Data.Bits (xor, shiftL, shiftR)
import Data.Char (toLower, isSpace)
import Data.List (intercalate)
import Data.Time.Clock.POSIX (getPOSIXTime)
import Data.Word (Word64)
import System.IO (hFlush, stdout, isEOF)
import Text.Read (readMaybe)

reset, bold, dim, red, green, yellow, cyan, white, gray :: String
reset  = "\ESC[0m"
bold   = "\ESC[1m"
dim    = "\ESC[2m"
red    = "\ESC[31m"
green  = "\ESC[32m"
yellow = "\ESC[33m"
cyan   = "\ESC[36m"
white  = "\ESC[37m"
gray   = "\ESC[90m"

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

cardValue :: Card -> Int
cardValue (Card r _) = case r of
  J   -> 10
  Q   -> 10
  K   -> 10
  A   -> 11
  R2  -> 2
  R3  -> 3
  R4  -> 4
  R5  -> 5
  R6  -> 6
  R7  -> 7
  R8  -> 8
  R9  -> 9
  R10 -> 10

cardColor :: Card -> String
cardColor (Card _ Hearts)   = red
cardColor (Card _ Diamonds) = red
cardColor _                 = white

displayCard :: Card -> String
displayCard c = cardColor c ++ rankString (cardRank c) ++ suitSymbol (cardSuit c) ++ reset

handScore :: [Card] -> Int
handScore cards = adjustAces rawTotal numAces
  where
    rawTotal = sum (map cardValue cards)
    numAces  = length (filter (\c -> cardRank c == A) cards)

    adjustAces total aces
      | total > 21 && aces > 0 = adjustAces (total - 10) (aces - 1)
      | otherwise              = total

isBlackjack :: [Card] -> Bool
isBlackjack cs = length cs == 2 && handScore cs == 21

isBusted :: [Card] -> Bool
isBusted cs = handScore cs > 21

type Seed = Word64

nextRandom :: Seed -> (Word64, Seed)
nextRandom s0 = (result, s3)
  where
    s1 = s0 `xor` (s0 `shiftR` 12)
    s2 = s1 `xor` (s1 `shiftL` 25)
    s3 = s2 `xor` (s2 `shiftR` 27)
    result = s3 * 0x2545F4914F6CDD1D

shuffleList :: Seed -> [a] -> ([a], Seed)
shuffleList seed [] = ([], seed)
shuffleList seed xs = go seed (length xs) xs []
  where
    go s 0 _ acc = (acc, s)
    go s n list acc =
      let (r, s') = nextRandom s
          idx = fromIntegral (r `mod` fromIntegral n)
          (before, elem' : after) = splitAt idx list
      in go s' (n - 1) (before ++ after) (elem' : acc)

allSuits :: [Suit]
allSuits = [Spades, Hearts, Diamonds, Clubs]

allRanks :: [Rank]
allRanks = [R2, R3, R4, R5, R6, R7, R8, R9, R10, J, Q, K, A]

makeShoe :: Int -> Seed -> ([Card], Seed)
makeShoe numDecks seed =
  let cards = [Card r s | _ <- [1..numDecks], s <- allSuits, r <- allRanks]
  in shuffleList seed cards

drawCard :: Int -> [Card] -> Seed -> (Card, [Card], Seed)
drawCard numDecks deck seed =
  let threshold = max 10 (numDecks * 12)
      (curDeck, curSeed) = if length deck < threshold then makeShoe numDecks seed else (deck, seed)
  in case curDeck of
       (c : rest) -> (c, rest, curSeed)
       [] -> let (d2, s2) = makeShoe numDecks curSeed
             in case d2 of
                  (c : rest) -> (c, rest, s2)
                  [] -> (Card A Spades, [], s2)

renderCards :: [Card] -> Bool -> String
renderCards [] _ = ""
renderCards cards hideSecond = intercalate "\n" [l0, l1, l2, l3, l4] ++ "\n"
  where
    rows = zipWith renderCard [0..] cards
    l0 = intercalate " " (map (!! 0) rows)
    l1 = intercalate " " (map (!! 1) rows)
    l2 = intercalate " " (map (!! 2) rows)
    l3 = intercalate " " (map (!! 3) rows)
    l4 = intercalate " " (map (!! 4) rows)

    renderCard 1 _ | hideSecond =
      [ gray ++ "┌─────┐" ++ reset
      , gray ++ "│░░░░░│" ++ reset
      , gray ++ "│░ ? ░│" ++ reset
      , gray ++ "│░░░░░│" ++ reset
      , gray ++ "└─────┘" ++ reset
      ]
    renderCard _ c =
      let col = cardColor c
          r   = rankString (cardRank c)
          sym = suitSymbol (cardSuit c)
          rL  = if length r == 1 then r ++ " " else r
          rR  = if length r == 1 then " " ++ r else r
      in
      [ white ++ "┌─────┐" ++ reset
      , white ++ "│" ++ col ++ rL ++ "   " ++ white ++ "│" ++ reset
      , white ++ "│  " ++ col ++ sym ++ white ++ "  │" ++ reset
      , white ++ "│   " ++ col ++ rR ++ white ++ "│" ++ reset
      , white ++ "└─────┘" ++ reset
      ]

printBanner :: IO ()
printBanner = do
  putStrLn $ cyan ++ bold
  putStrLn "╔═════════════════════════════════════════════════════════════╗"
  putStrLn "║                     ♠ ♥ BLACKJACK ♦ ♣                       ║"
  putStrLn "║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║"
  putStrLn "║               Blackjack kifizetés aránya: 3:2               ║"
  putStrLn "╚═════════════════════════════════════════════════════════════╝"
  putStrLn reset

readLinePrompt :: String -> IO (Maybe String)
readLinePrompt prompt = do
  putStr prompt
  hFlush stdout
  eof <- isEOF
  if eof
    then return Nothing
    else do
      line <- getLine
      return $ Just (dropWhile isSpace (reverse (dropWhile isSpace (reverse line))))

selectDecks :: IO Int
selectDecks = do
  mRaw <- readLinePrompt "Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: "
  let numDecks = case mRaw of
                   Just "4" -> 4
                   _        -> 1
  putStrLn $ green ++ "Kiválasztva: " ++ show numDecks ++ " pakli (" ++ show (numDecks * 52) ++ " lap)." ++ reset
  return numDecks

showTable :: [Card] -> [Card] -> [Card] -> [Card] -> Int -> Bool -> IO ()
showTable xHand player zHand dealer currentBet hideDealer = do
  putStrLn $ "\n" ++ replicate 65 '═'
  if hideDealer
    then do
      putStrLn $ bold ++ "Osztó (Dealer) keze:" ++ reset ++ " [1 rejtett lap]"
      putStr $ renderCards dealer True
      case dealer of
        (visible : _) -> do
          let vStr = rankString (cardRank visible) ++ suitSymbol (cardSuit visible)
          putStrLn $ dim ++ "Látható lap: " ++ vStr ++ " (" ++ show (cardValue visible) ++ " pont)" ++ reset
        _ -> return ()
    else do
      putStrLn $ bold ++ "Osztó (Dealer) keze:" ++ reset ++ " " ++ yellow ++ show (handScore dealer) ++ " pont" ++ reset
      putStr $ renderCards dealer False

  putStrLn $ replicate 65 '-'
  putStrLn $ bold ++ "X (Gép):" ++ reset ++ " " ++ yellow ++ show (handScore xHand) ++ " pont" ++ reset
  putStr $ renderCards xHand False

  putStrLn $ replicate 65 '-'
  putStrLn $ bold ++ "Játékos (Te) keze:" ++ reset ++ " " ++ yellow ++ show (handScore player) ++ " pont" ++ reset
             ++ "  |  " ++ green ++ "Tét: $" ++ show currentBet ++ reset
  putStr $ renderCards player False

  putStrLn $ replicate 65 '-'
  putStrLn $ bold ++ "Z (Gép):" ++ reset ++ " " ++ yellow ++ show (handScore zHand) ++ " pont" ++ reset
  putStr $ renderCards zHand False
  putStrLn $ replicate 65 '═'

placeBet :: Int -> IO (Maybe (Int, Int))
placeBet chips = do
  putStrLn $ "\n" ++ bold ++ "Egyenleged (Chips): " ++ green ++ "$" ++ show chips ++ reset
  let loop = do
        mRaw <- readLinePrompt ("Add meg a téted (10 - " ++ show chips ++ ", vagy 'q' kilépéshez) [alapértelmezett: 50]: ")
        case mRaw of
          Nothing -> return Nothing
          Just raw ->
            let lower = map toLower raw
            in if lower == "q"
              then return Nothing
              else if null raw
                then let bet = min 50 chips in return $ Just (bet, chips - bet)
                else case readMaybe raw :: Maybe Int of
                  Nothing -> do
                    putStrLn $ red ++ "Kérlek érvényes egész számot adj meg!" ++ reset
                    loop
                  Just bet
                    | bet < 10 -> do
                        putStrLn $ red ++ "A minimális tét $10!" ++ reset
                        loop
                    | bet > chips -> do
                        putStrLn $ red ++ "Nincs elegendő zsetonod! Maximális tét: $" ++ show chips ++ reset
                        loop
                    | otherwise -> return $ Just (bet, chips - bet)
  loop

botPlay :: String -> Int -> [Card] -> Seed -> [Card] -> Int -> IO ([Card], [Card], Seed)
botPlay name numDecks deck seed hand dealerUpcardVal = do
  putStrLn $ "\n" ++ yellow ++ "--- " ++ name ++ " (Gép) köre ---" ++ reset
  go deck seed hand
  where
    go curDeck curSeed curHand
      | handScore curHand >= 21 = finish curDeck curSeed curHand
      | otherwise =
          let s = handScore curHand
              hit = if s < 12 then True else if s <= 16 then dealerUpcardVal >= 7 else False
          in if hit
               then do
                 threadDelay 500000
                 let (c, d', s') = drawCard numDecks curDeck curSeed
                 let nextHand = curHand ++ [c]
                 putStrLn $ name ++ " lapot húz: " ++ displayCard c ++ " (Összesen: " ++ show (handScore nextHand) ++ " pont)"
                 go d' s' nextHand
               else finish curDeck curSeed curHand
    finish curDeck curSeed curHand = do
      if isBusted curHand
        then putStrLn $ red ++ name ++ " besokallt (" ++ show (handScore curHand) ++ " pont)!" ++ reset
        else putStrLn $ dim ++ name ++ " megáll (" ++ show (handScore curHand) ++ " pontnál)." ++ reset
      return (curHand, curDeck, curSeed)

printSeatResult :: String -> [Card] -> Int -> Bool -> Bool -> Bool -> Int -> Int -> IO Int
printSeatResult name hand dScore dBust dBj isHuman chips bet
  | isBusted hand = do
      putStrLn $ name ++ ": " ++ red ++ "Besokallt (" ++ show score ++ " pont) - Vesztett" ++ reset
      return chips
  | bj && dBj = do
      putStrLn $ name ++ ": " ++ yellow ++ "Mindkét félnek Blackjackje van! Döntetlen (Push)!" ++ reset
      return (if isHuman then chips + bet else chips)
  | bj = do
      let profit = floor (fromIntegral bet * (1.5 :: Double))
      putStrLn $ name ++ ": " ++ green ++ bold ++ "★ BLACKJACK! ★ Nyert 3:2 kifizetéssel!" ++ reset
      return (if isHuman then chips + bet + profit else chips)
  | dBj = do
      putStrLn $ name ++ ": " ++ red ++ "Az osztónak Blackjackje van - Vesztett." ++ reset
      return chips
  | dBust = do
      putStrLn $ name ++ ": " ++ green ++ "Nyert! Az osztó besokallt (" ++ show score ++ " vs " ++ show dScore ++ ")." ++ reset
      return (if isHuman then chips + bet * 2 else chips)
  | score > dScore = do
      putStrLn $ name ++ ": " ++ green ++ "Nyert! (" ++ show score ++ " vs " ++ show dScore ++ ")." ++ reset
      return (if isHuman then chips + bet * 2 else chips)
  | dScore > score = do
      putStrLn $ name ++ ": " ++ red ++ "Vesztett (" ++ show score ++ " vs " ++ show dScore ++ ")." ++ reset
      return chips
  | otherwise = do
      putStrLn $ name ++ ": " ++ yellow ++ "Döntetlen (Push, " ++ show score ++ " pont egyenlő)." ++ reset
      return (if isHuman then chips + bet else chips)
  where
    score = handScore hand
    bj    = isBlackjack hand

data RoundResult = RoundFinished Int | RoundQuit

playRound :: Int -> [Card] -> Seed -> Int -> IO ([Card], Seed, RoundResult)
playRound numDecks deck seed chips
  | chips < 10 = do
      putStrLn $ "\n" ++ red ++ bold ++ "Elfogyott a zsetonod!" ++ reset
      mRebuy <- readLinePrompt "Szeretnél újratölteni $1000-t? (i/n) [i]: "
      case mRebuy of
        Nothing -> return (deck, seed, RoundQuit)
        Just rebuy ->
          if map toLower rebuy `elem` ["", "i", "y", "igen", "yes"]
            then do
              putStrLn $ green ++ "Egyenleg feltöltve: $1000!" ++ reset
              playRound numDecks deck seed 1000
            else return (deck, seed, RoundQuit)
  | otherwise = do
      betRes <- placeBet chips
      case betRes of
        Nothing -> return (deck, seed, RoundQuit)
        Just (bet, remChips) -> do
          let (x1, d1, s1) = drawCard numDecks deck seed
              (p1, d2, s2) = drawCard numDecks d1 s1
              (z1, d3, s3) = drawCard numDecks d2 s2
              (o1, d4, s4) = drawCard numDecks d3 s3
              (x2, d5, s5) = drawCard numDecks d4 s4
              (p2, d6, s6) = drawCard numDecks d5 s5
              (z2, d7, s7) = drawCard numDecks d6 s6
              (o2, d8, s8) = drawCard numDecks d7 s7
              xH = [x1, x2]
              pH = [p1, p2]
              zH = [z1, z2]
              oH = [o1, o2]

          showTable xH pH zH oH bet True
          let dealerUpcardVal = cardValue o1

          (xFinal, d9, s9) <- botPlay "X" numDecks d8 s8 xH dealerUpcardVal
          (d10, s10, pFinal, finalBet, finalRemChips, pBusted, didQuit) <-
            playerTurn numDecks d9 s9 xFinal pH zH oH bet remChips (remChips >= bet)

          if didQuit
            then return (d10, s10, RoundQuit)
            else do
              (zFinal, d11, s11) <- botPlay "Z" numDecks d10 s10 zH dealerUpcardVal

              let anyoneAlive = not (isBusted xFinal) || not pBusted || not (isBusted zFinal)
              (dFinal, sFinal, oFinal) <-
                if anyoneAlive
                  then do
                    putStrLn $ "\n" ++ cyan ++ bold ++ "Az osztó következik..." ++ reset
                    showTable xFinal pFinal zFinal oH finalBet False
                    dealerTurn numDecks d11 s11 xFinal pFinal zFinal oH finalBet
                  else do
                    showTable xFinal pFinal zFinal oH finalBet False
                    return (d11, s11, oH)

              let dScore = handScore oFinal
                  dBust  = isBusted oFinal
                  dBj    = isBlackjack oFinal

              putStrLn $ "\n" ++ replicate 25 '═' ++ " ASZTAL EREDMÉNYEK " ++ replicate 25 '═'
              _ <- printSeatResult "X (Gép)" xFinal dScore dBust dBj False finalRemChips finalBet
              endChips <- printSeatResult "Játékos (Te)" pFinal dScore dBust dBj True finalRemChips finalBet
              _ <- printSeatResult "Z (Gép)" zFinal dScore dBust dBj False endChips finalBet
              return (dFinal, sFinal, RoundFinished endChips)

playerTurn :: Int -> [Card] -> Seed -> [Card] -> [Card] -> [Card] -> [Card] -> Int -> Int -> Bool
           -> IO ([Card], Seed, [Card], Int, Int, Bool, Bool)
playerTurn numDecks curDeck curSeed xH pH zH dH curBet curChips canDouble = do
  let opts = ["(H) Lapkérés [Hit]", "(S) Megállás [Stand]"] ++ [ "(D) Duplázás [Double Down]" | canDouble ]
  mAct <- readLinePrompt ("\nMit lépsz? [" ++ intercalate "/" opts ++ "]: ")
  case mAct of
    Nothing -> return (curDeck, curSeed, pH, curBet, curChips, False, True)
    Just action ->
      case map toLower action of
        a | a `elem` ["h", "hit"] -> do
          let (c, rest, s') = drawCard numDecks curDeck curSeed
              newHand = pH ++ [c]
          putStrLn $ "\nHúzott lapod: " ++ displayCard c
          showTable xH newHand zH dH curBet True
          if isBusted newHand
            then do
              putStrLn $ "\n" ++ red ++ bold ++ "Besokalltál (Bust)! Pontszám: " ++ show (handScore newHand) ++ ". Vesztettél: -$" ++ show curBet ++ reset
              return (rest, s', newHand, curBet, curChips, True, False)
            else if handScore newHand == 21
              then do
                putStrLn $ green ++ "Elérted a 21-et! Automatikus megállás." ++ reset
                return (rest, s', newHand, curBet, curChips, False, False)
              else playerTurn numDecks rest s' xH newHand zH dH curBet curChips False

        a | a `elem` ["s", "stand"] ->
          return (curDeck, curSeed, pH, curBet, curChips, False, False)

        a | a `elem` ["d", "double"] && canDouble -> do
          let (c, rest, s') = drawCard numDecks curDeck curSeed
              newBet = curBet * 2
              newChips = curChips - curBet
              newHand = pH ++ [c]
          putStrLn $ "\n" ++ yellow ++ "Tét megduplázva! Új téted: $" ++ show newBet ++ reset
          putStrLn $ "Húzott lapod: " ++ displayCard c
          showTable xH newHand zH dH newBet True
          if isBusted newHand
            then do
              putStrLn $ "\n" ++ red ++ bold ++ "Besokalltál a duplázás után! Pontszám: " ++ show (handScore newHand) ++ ". Vesztettél: -$" ++ show newBet ++ reset
              return (rest, s', newHand, newBet, newChips, True, False)
            else return (rest, s', newHand, newBet, newChips, False, False)

        a | a `elem` ["d", "double"] -> do
          putStrLn $ red ++ "Nem duplázhatsz!" ++ reset
          playerTurn numDecks curDeck curSeed xH pH zH dH curBet curChips canDouble

        _ -> do
          putStrLn $ red ++ "Érvénytelen választás!" ++ reset
          playerTurn numDecks curDeck curSeed xH pH zH dH curBet curChips canDouble

dealerTurn :: Int -> [Card] -> Seed -> [Card] -> [Card] -> [Card] -> [Card] -> Int
           -> IO ([Card], Seed, [Card])
dealerTurn numDecks curDeck curSeed xH pH zH dH bet
  | handScore dH < 17 = do
      threadDelay 600000
      let (c, rest, s') = drawCard numDecks curDeck curSeed
          newDealer = dH ++ [c]
      putStrLn $ "Az osztó húz egy lapot: " ++ displayCard c
      showTable xH pH zH newDealer bet False
      dealerTurn numDecks rest s' xH pH zH newDealer bet
  | otherwise = return (curDeck, curSeed, dH)

gameLoop :: Int -> [Card] -> Seed -> Int -> IO Int
gameLoop numDecks curDeck curSeed curChips = do
  (nextDeck, nextSeed, result) <- playRound numDecks curDeck curSeed curChips
  case result of
    RoundQuit -> return curChips
    RoundFinished newChips -> do
      putStrLn $ "\n" ++ bold ++ "Jelenlegi egyenleged: " ++ green ++ "$" ++ show newChips ++ reset
      mAns <- readLinePrompt "\nSzeretnél még egy kört játszani? (i/n) [i]: "
      case mAns of
        Nothing -> return newChips
        Just ans ->
          if map toLower ans `elem` ["n", "nem", "no", "q"]
            then return newChips
            else gameLoop numDecks nextDeck nextSeed newChips

main :: IO ()
main = do
  posixTime <- getPOSIXTime
  let initialSeed = round (posixTime * 1000) :: Word64
  printBanner
  numDecks <- selectDecks
  let (shuffled, seed1) = makeShoe numDecks initialSeed
  finalChips <- gameLoop numDecks shuffled seed1 1000
  putStrLn $ "\n" ++ cyan ++ "Köszönjük a játékot! Végső egyenleged: $" ++ show finalChips ++ ". Viszlát!\n" ++ reset
