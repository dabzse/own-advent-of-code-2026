(ns blackjack.core
  (:require [clojure.string :as str])
  (:gen-class))

;;; ANSI Color Codes
(def ^:const reset  "\u001b[0m")
(def ^:const bold   "\u001b[1m")
(def ^:const red    "\u001b[31m")
(def ^:const green  "\u001b[32m")
(def ^:const yellow "\u001b[33m")
(def ^:const cyan   "\u001b[36m")
(def ^:const white  "\u001b[37m")
(def ^:const gray   "\u001b[90m")

(def suits ["Spades" "Hearts" "Diamonds" "Clubs"])
(def ranks ["2" "3" "4" "5" "6" "7" "8" "9" "10" "J" "Q" "K" "A"])

(defn card-value [card]
  (let [r (:rank card)]
    (cond
      (= r "A") 11
      (contains? #{"J" "Q" "K"} r) 10
      :else (Integer/parseInt r))))

(defn suit-symbol [card]
  (case (:suit card)
    "Spades"   "♠"
    "Hearts"   "♥"
    "Diamonds" "♦"
    "Clubs"    "♣"
    "?"))

(defn card-color [card]
  (if (contains? #{"Hearts" "Diamonds"} (:suit card))
    red
    white))

(defn format-card [card]
  (str (:rank card) (suit-symbol card)))

(defn create-shoe [num-decks]
  (shuffle
    (for [_ (range num-decks)
          s suits
          r ranks]
      {:rank r :suit s})))

(def deck-count (atom 1))
(def shoe (atom (create-shoe 1)))

(defn reset-shoe! [n]
  (reset! deck-count n)
  (reset! shoe (create-shoe n)))

(defn draw-card! []
  (when (< (count @shoe) 15)
    (reset! shoe (create-shoe @deck-count)))
  (let [card (first @shoe)]
    (swap! shoe rest)
    card))

(defn calc-score [cards]
  (let [total (reduce + (map card-value cards))
        aces  (count (filter #(= (:rank %) "A") cards))]
    (loop [t total
           a aces]
      (if (and (> t 21) (pos? a))
        (recur (- t 10) (dec a))
        t))))

(defn blackjack? [cards]
  (and (= (count cards) 2) (= (calc-score cards) 21)))

(defn bust? [cards]
  (> (calc-score cards) 21))

(defn print-cards [cards hide-dealer?]
  (when (seq cards)
    (println (str/join " " (repeat (count cards) "┌─────┐")))
    (println
      (str/join " "
        (map-indexed
          (fn [idx c]
            (if (and (= idx 1) hide-dealer?)
              (str gray "│░░░░░│" reset)
              (let [r (:rank c)
                    col (card-color c)
                    pad (if (= (count r) 2) "   " "    ")]
                (str white "│" col r pad white "│" reset))))
          cards)))
    (println
      (str/join " "
        (map-indexed
          (fn [idx c]
            (if (and (= idx 1) hide-dealer?)
              (str gray "│░ ? ░│" reset)
              (let [sym (suit-symbol c)
                    col (card-color c)]
                (str white "│  " col sym white "  │" reset))))
          cards)))
    (println
      (str/join " "
        (map-indexed
          (fn [idx c]
            (if (and (= idx 1) hide-dealer?)
              (str gray "│░░░░░│" reset)
              (let [r (:rank c)
                    col (card-color c)
                    pad (if (= (count r) 2) "" " ")]
                (str white "│   " pad col r white "│" reset))))
          cards)))
    (println (str/join " " (repeat (count cards) "└─────┘")))))

(defn render-table [x-cards p-cards z-cards d-cards hide-dealer? bankroll current-bet]
  (println (str "\n" bold cyan "═════════════════════════════════════════════════════════════════" reset))
  (println (str " Egyenleg: " green "$" bankroll reset "  |  Tét: " yellow "$" current-bet reset "  |  Pakli: " @deck-count " (" (* @deck-count 52) " lap)"))
  (println "-----------------------------------------------------------------")

  (if hide-dealer?
    (let [up (first d-cards)
          up-val (card-value up)]
      (println (str bold "Osztó (Dealer) keze: " reset "[1 rejtett lap] (Látható: " (format-card up) " = " up-val " pont)"))
      (print-cards d-cards true))
    (do
      (println (str bold "Osztó (Dealer) keze: " reset yellow (calc-score d-cards) " pont" reset))
      (print-cards d-cards false)))

  (println "-----------------------------------------------------------------")
  (println (str cyan "X (Gép): " (calc-score x-cards) " pont" reset))
  (print-cards x-cards false)

  (println "-----------------------------------------------------------------")
  (println (str bold yellow "Játékos (Te) keze: " (calc-score p-cards) " pont  |  Tét: $" current-bet reset))
  (print-cards p-cards false)

  (println "-----------------------------------------------------------------")
  (println (str cyan "Z (Gép): " (calc-score z-cards) " pont" reset))
  (print-cards z-cards false)
  (println (str bold cyan "═════════════════════════════════════════════════════════════════" reset "\n")))

(defn read-line-trimmed []
  (try
    (some-> (read-line) str/trim)
    (catch Exception _ nil)))

(defn select-deck-count []
  (print "Válassz pakliméretet [1 = 1 pakli (52 lap), 4 = 4 pakli (208 lap)] [alapértelmezett: 1]: ")
  (flush)
  (let [ans (read-line-trimmed)
        n (if (= ans "4") 4 1)]
    (reset-shoe! n)
    (println (str green "Kiválasztva: " n " pakli (" (* n 52) " lap)." reset "\n"))))

(defn get-bet [bankroll]
  (loop []
    (print (str "Egyenleg: " green "$" bankroll reset ". Add meg a tétet (10 - " bankroll ", vagy 'q' kilépéshez) [50]: "))
    (flush)
    (let [input (read-line-trimmed)]
      (cond
        (nil? input) nil
        (contains? #{"q" "quit" "exit"} (str/lower-case input)) nil
        (str/blank? input) (min 50 bankroll)
        :else
        (let [val (try (Long/parseLong input) (catch Exception _ nil))]
          (cond
            (nil? val)
            (do (println (str red "Kérlek érvényes számot adj meg!" reset))
                (recur))
            (< val 10)
            (do (println (str red "A minimális tét $10!" reset))
                (recur))
            (> val bankroll)
            (do (println (str red "Nincs elég zsetonod! Maximális tét: $" bankroll reset))
                (recur))
            :else val))))))

(defn bot-should-hit? [score dealer-up-val]
  (or (< score 12)
      (and (<= 12 score 16) (>= dealer-up-val 7))))

(defn play-bot-turn [bot-name hand dealer-up-val]
  (println (str bold "\n--- " bot-name " (Gép) köre ---" reset))
  (if (blackjack? hand)
    (do
      (println (str yellow bot-name " Blackjackkel kezd! (21 pont)" reset))
      hand)
    (loop [h hand]
      (let [sc (calc-score h)]
        (cond
          (> sc 21)
          (do
            (println (str red bot-name " besokallt (" sc " pont)!" reset))
            h)
          (bot-should-hit? sc dealer-up-val)
          (let [c (draw-card!)
                nh (conj h c)
                nsc (calc-score nh)]
            (println (str cyan bot-name " lapot húz: " (format-card c) " (Összesen: " nsc " pont)" reset))
            (recur nh))
          :else
          (do
            (println (str green bot-name " megáll (" sc " pontnál)." reset))
            h))))))

(defn player-turn [x-cards p-cards z-cards d-cards bankroll bet]
  (if (blackjack? p-cards)
    (do
      (println (str bold green "\n★ Játékos (Te) Blackjack (21)! ★" reset))
      {:status :done :cards p-cards :bankroll bankroll :bet bet})
    (loop [cards p-cards
           b-roll bankroll
           c-bet bet]
      (render-table x-cards cards z-cards d-cards true b-roll c-bet)
      (let [can-double (and (= (count cards) 2) (>= b-roll c-bet))
            prompt (if can-double
                     "Mit lépsz? [(H) Lapkérés / (S) Megállás / (D) Duplázás / (Q) Kilépés]: "
                     "Mit lépsz? [(H) Lapkérés / (S) Megállás / (Q) Kilépés]: ")]
        (print prompt)
        (flush)
        (let [raw (read-line-trimmed)]
          (if (nil? raw)
            {:status :quit :cards cards :bankroll b-roll :bet c-bet}
            (let [choice (str/lower-case raw)]
              (cond
                (contains? #{"q" "quit"} choice)
                {:status :quit :cards cards :bankroll b-roll :bet c-bet}

                (contains? #{"h" "hit" "l"} choice)
                (let [c (draw-card!)
                      nc (conj cards c)
                      sc (calc-score nc)]
                  (println (str green "Húztál: " (format-card c) " (" sc " pont)" reset))
                  (if (>= sc 21)
                    {:status :done :cards nc :bankroll b-roll :bet c-bet}
                    (recur nc b-roll c-bet)))

                (contains? #{"s" "stand" "m"} choice)
                (do
                  (println (str cyan "Megálltál (" (calc-score cards) " pont)." reset))
                  {:status :done :cards cards :bankroll b-roll :bet c-bet})

                (and can-double (contains? #{"d" "double"} choice))
                (let [c (draw-card!)
                      nc (conj cards c)
                      nb (- b-roll c-bet)
                      nbet (* c-bet 2)]
                  (println (str yellow "Duplázás! Húzott lap: " (format-card c) " (" (calc-score nc) " pont)" reset))
                  {:status :done :cards nc :bankroll nb :bet nbet})

                :else
                (do
                  (println (str red "Érvénytelen választás! Használd a H, S" (when can-double ", D") " vagy Q billentyűt." reset))
                  (recur cards b-roll c-bet))))))))))

(defn settle-bot [bot-name hand d-score d-bj]
  (let [sc (calc-score hand)
        bj (blackjack? hand)]
    (cond
      (> sc 21)      (println (str red bot-name " (Gép): Besokallt (" sc " pont) - Vesztett" reset))
      (and bj d-bj)  (println (str yellow bot-name " (Gép): Döntetlen (Push - mindkettő Blackjack)" reset))
      bj             (println (str green bot-name " (Gép): ★ BLACKJACK! ★ Nyert (3:2)" reset))
      d-bj           (println (str red bot-name " (Gép): Vesztett az osztó Blackjackje ellen" reset))
      (> d-score 21) (println (str green bot-name " (Gép): Nyert! Az osztó besokallt (" sc " vs " d-score ")" reset))
      (> sc d-score) (println (str green bot-name " (Gép): Nyert (" sc " vs " d-score ")" reset))
      (> d-score sc) (println (str red bot-name " (Gép): Vesztett (" sc " vs " d-score ")" reset))
      :else          (println (str yellow bot-name " (Gép): Döntetlen (" sc " pont)" reset)))))

(defn settle-player [p-cards d-score d-bj bankroll bet]
  (let [p-score (calc-score p-cards)
        p-bj (blackjack? p-cards)]
    (cond
      (> p-score 21)
      (do (println (str bold red "Játékos (Te): Besokalltál (" p-score " pont)! Elvesztetted a tétet (-$" bet ")." reset))
          bankroll)

      (and p-bj d-bj)
      (do (println (str bold yellow "Játékos (Te): Döntetlen (Push)! Mindkét félnek Blackjackje van." reset))
          (+ bankroll bet))

      p-bj
      (let [win-amt (long (Math/floor (* bet 1.5)))]
        (println (str bold green "Játékos (Te): ★ BLACKJACK! Nyertél 3:2 arányban! (+$" win-amt ")" reset))
        (+ bankroll bet win-amt))

      d-bj
      (do (println (str bold red "Játékos (Te): Az osztónak Blackjackje van! Vesztettél (-$" bet ")." reset))
          bankroll)

      (> d-score 21)
      (do (println (str bold green "Játékos (Te): Az osztó besokallt (" d-score " pont)! Nyertél! (+$" bet ")" reset))
          (+ bankroll (* bet 2)))

      (> p-score d-score)
      (do (println (str bold green "Játékos (Te): Nyertél! (" p-score " vs " d-score ") (+$" bet ")" reset))
          (+ bankroll (* bet 2)))

      (> d-score p-score)
      (do (println (str bold red "Játékos (Te): Az osztó nyert (" d-score " vs " p-score "). (-$" bet ")" reset))
          bankroll)

      :else
      (do (println (str bold yellow "Játékos (Te): Döntetlen (Push, " p-score " pont)! A tét visszajár." reset))
          (+ bankroll bet)))))

(defn play-round [bankroll]
  (let [bet (get-bet bankroll)]
    (if (nil? bet)
      {:continue? false :bankroll bankroll}
      (let [b-roll (- bankroll bet)
            x-cards [(draw-card!) (draw-card!)]
            p-cards [(draw-card!) (draw-card!)]
            z-cards [(draw-card!) (draw-card!)]
            d-cards [(draw-card!) (draw-card!)]
            d-up    (card-value (first d-cards))
            x-final (play-bot-turn "X" x-cards d-up)
            p-res   (player-turn x-final p-cards z-cards d-cards b-roll bet)]
        (if (= (:status p-res) :quit)
          {:continue? false :bankroll (:bankroll p-res)}
          (let [p-final (:cards p-res)
                b-after (:bankroll p-res)
                bet-final (:bet p-res)
                z-final (play-bot-turn "Z" z-cards d-up)
                any-alive (or (<= (calc-score x-final) 21)
                              (<= (calc-score p-final) 21)
                              (<= (calc-score z-final) 21))
                d-final (if any-alive
                          (do
                            (println "\nAz osztó következik...")
                            (loop [dh d-cards]
                              (if (< (calc-score dh) 17)
                                (recur (conj dh (draw-card!)))
                                dh)))
                          d-cards)
                d-score (calc-score d-final)
                d-bj    (blackjack? d-final)]
            (render-table x-final p-final z-final d-final false b-after bet-final)
            (println (str bold cyan "═════════════════════════ ASZTAL EREDMÉNYEK ═════════════════════════" reset))
            (settle-bot "X" x-final d-score d-bj)
            (let [new-bank (settle-player p-final d-score d-bj b-after bet-final)]
              (settle-bot "Z" z-final d-score d-bj)
              (println (str "\nJelenlegi egyenleged: " green "$" new-bank reset))
              {:continue? true :bankroll new-bank})))))))

(defn -main [& _args]
  (print "\u001b[2J\u001b[H")
  (flush)
  (println (str bold cyan "╔═════════════════════════════════════════════════════════════╗" reset))
  (println (str bold cyan "║                     ♠ ♥ BLACKJACK ♦ ♣                       ║" reset))
  (println (str bold cyan "║          Osztó 17-nél áll • Asztal: [X] - [Te] - [Z]        ║" reset))
  (println (str bold cyan "║               Blackjack kifizetés aránya: 3:2               ║" reset))
  (println (str bold cyan "╚═════════════════════════════════════════════════════════════╝" reset "\n"))
  (select-deck-count)

  (loop [bankroll 1000]
    (if (< bankroll 10)
      (do
        (println (str bold red "Elfogytak a zsetonjaid!" reset))
        (print "Szeretnél újratölteni $1,000 zsetont? (i/n): ")
        (flush)
        (let [ans (read-line-trimmed)]
          (if (and ans (contains? #{"i" "y" "igen" "yes"} (str/lower-case ans)))
            (do
              (println (str green "Sikeresen újratöltöttél $1,000-t!" reset "\n"))
              (recur 1000))
            (println (str "\n" green "Köszönjük a játékot! Végső egyenleged: $" bankroll reset)))))
      (let [result (play-round bankroll)]
        (if-not (:continue? result)
          (println (str "\n" green "Köszönjük a játékot! Végső egyenleged: $" (:bankroll result) reset))
          (do
            (print "\nSzeretnél még egy kört játszani? (i/n) [i]: ")
            (flush)
            (let [next-r (read-line-trimmed)]
              (if (and next-r (contains? #{"n" "no" "nem" "q" "quit" "exit"} (str/lower-case next-r)))
                (println (str "\n" green "Köszönjük a játékot! Végső egyenleged: $" (:bankroll result) reset))
                (recur (:bankroll result))))))))))

(when (not= *file* "NO_SOURCE_PATH")
  (-main))
