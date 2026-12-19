(ns blackjack.gui
  (:import [javax.swing JFrame JPanel JButton JLabel JOptionPane BorderFactory Box BoxLayout]
           [java.awt Color Font Dimension Graphics Graphics2D RenderingHints BasicStroke]
           [java.awt.event ActionListener])
  (:gen-class))

;;; ==============================================================================
;;; Blackjack (21) - Clojure Swing GUI Implementation
;;;   - Selectable 1-deck (52, default) or 4-deck (208) shoe
;;;   - Multiplayer table: X (Gép), Játékos (Te), Z (Gép) vs Osztó (Dealer)
;;;   - Blackjack pays 3:2, Dealer stands on 17+
;;;   - Hit, Stand, Double Down
;;;   - Native Java Swing GUI (zero external Clojure libraries)
;;;   - Run: clojure clojure/blackjack_gui.clj
;;; ==============================================================================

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
    "Hearts"   "♥"
    "Diamonds" "♦"
    "Clubs"    "♣"
    "♠"))

(defn card-red? [card]
  (contains? #{"Hearts" "Diamonds"} (:suit card)))

(defn create-shoe [num-decks]
  (shuffle
    (for [_ (range num-decks)
          s suits
          r ranks]
      {:rank r :suit s})))

(defn calc-score [hand]
  (let [total (reduce + (map card-value hand))
        aces  (count (filter #(= (:rank %) "A") hand))]
    (loop [t total a aces]
      (if (and (> t 21) (> a 0))
        (recur (- t 10) (dec a))
        t))))

(defn blackjack? [hand]
  (and (= (count hand) 2) (= (calc-score hand) 21)))

(def game-state
  (atom {:num-decks     1
         :shoe          (create-shoe 1)
         :x-hand        []
         :player-hand   []
         :z-hand        []
         :dealer-hand   []
         :x-status      "Várakozik..."
         :x-status-t    :info
         :p-status      "Várakozik..."
         :p-status-t    :info
         :z-status      "Várakozik..."
         :z-status-t    :info
         :chips         1000
         :current-bet   50
         :in-round      false
         :hide-dealer   true
         :banner        "Tegyél tétet és kattints az Osztás gombra!"
         :banner-type   :info}))

(defn draw-card-state! []
  (let [{:keys [shoe num-decks]} @game-state
        shoe (if (< (count shoe) 15) (create-shoe num-decks) shoe)
        card (first shoe)]
    (swap! game-state assoc :shoe (rest shoe))
    card))

(declare update-ui! end-round!)

(defn set-deck-count! [n]
  (when-not (:in-round @game-state)
    (swap! game-state assoc
           :num-decks n
           :shoe (create-shoe n)
           :banner (str "Pakli beállítva: " n " pakli (" (* n 52) " lap).")
           :banner-type :info)
    (update-ui!)))

(defn bot-should-hit? [score dealer-up-val]
  (or (< score 12)
      (and (<= 12 score 16) (>= dealer-up-val 7))))

(defn play-bot-hand [hand dealer-up-val]
  (if (blackjack? hand)
    [hand "★ Blackjack!"]
    (loop [h hand]
      (let [sc (calc-score h)]
        (cond
          (> sc 21) [h (str "Besokallt (" sc ")")]
          (bot-should-hit? sc dealer-up-val)
          (let [c (draw-card-state!)]
            (recur (conj h c)))
          :else [h (str "Megállt (" sc ")")])))))

(defn settle-bot-text [hand d-score d-bj]
  (let [sc (calc-score hand)
        bj (blackjack? hand)]
    (cond
      (> sc 21)      [(str "Besokallt (" sc ") - Vesztett") :lose]
      (and bj d-bj)  ["Döntetlen (Push)" :push]
      bj             ["★ BLACKJACK! Nyert (3:2)" :win]
      d-bj           ["Vesztett (Osztó BJ)" :lose]
      (> d-score 21) [(str "Nyert (" sc " vs " d-score ")") :win]
      (> sc d-score) [(str "Nyert (" sc " vs " d-score ")") :win]
      (> d-score sc) [(str "Vesztett (" sc " vs " d-score ")") :lose]
      :else          [(str "Döntetlen (" sc ")") :push])))

(defn deal-clicked! [parent-frame]
  (let [{:keys [chips current-bet]} @game-state]
    (if (< chips 10)
      (let [res (JOptionPane/showConfirmDialog
                  parent-frame
                  "A zsetonjaid elfogytak! Újratöltesz $1000-t?"
                  "Zseton elfogyott"
                  JOptionPane/YES_NO_OPTION)]
        (if (= res JOptionPane/YES_OPTION)
          (do
            (swap! game-state assoc :chips 1000 :banner "Újratöltve: $1000! Jó játékot!" :banner-type :info)
            (update-ui!))
          (.dispose parent-frame)))
      (let [bet (min current-bet chips)
            _   (swap! game-state assoc :chips (- chips bet) :current-bet bet :in-round true :hide-dealer true)
            xH  [(draw-card-state!) (draw-card-state!)]
            pH  [(draw-card-state!) (draw-card-state!)]
            zH  [(draw-card-state!) (draw-card-state!)]
            dH  [(draw-card-state!) (draw-card-state!)]
            d-up (card-value (first dH))
            [x-after x-msg] (play-bot-hand xH d-up)]
        (swap! game-state assoc
               :x-hand x-after :x-status x-msg :x-status-t :info
               :player-hand pH :p-status "Te következel!" :p-status-t :info
               :z-hand zH :z-status "Várakozik..." :z-status-t :info
               :dealer-hand dH
               :banner "X (Gép) lépett. Te következel: Hit, Stand vagy Double!"
               :banner-type :info)
        (if (= (calc-score pH) 21)
          (end-round!)
          (update-ui!))))))

(defn hit-clicked! []
  (when (:in-round @game-state)
    (let [c (draw-card-state!)
          _ (swap! game-state update :player-hand conj c)
          score (calc-score (:player-hand @game-state))]
      (if (>= score 21)
        (end-round!)
        (update-ui!)))))

(defn stand-clicked! []
  (when (:in-round @game-state)
    (end-round!)))

(defn double-clicked! []
  (let [{:keys [in-round chips current-bet player-hand]} @game-state]
    (when (and in-round (= (count player-hand) 2) (>= chips current-bet))
      (swap! game-state assoc :chips (- chips current-bet) :current-bet (* current-bet 2))
      (let [c (draw-card-state!)]
        (swap! game-state update :player-hand conj c)
        (end-round!)))))

(defn bet-adjust! [delta]
  (when-not (:in-round @game-state)
    (let [{:keys [current-bet chips]} @game-state
          next-bet (max 10 (+ current-bet delta))
          final-bet (if (> next-bet chips) (max 10 chips) next-bet)]
      (swap! game-state assoc :current-bet final-bet)
      (update-ui!))))

(defn end-round! []
  (swap! game-state assoc :in-round false :hide-dealer false)
  (let [dH0 (:dealer-hand @game-state)
        d-up (card-value (first dH0))
        [z-final _] (play-bot-hand (:z-hand @game-state) d-up)
        _ (swap! game-state assoc :z-hand z-final)
        xH (:x-hand @game-state)
        pH (:player-hand @game-state)
        xScore (calc-score xH)
        pScore (calc-score pH)
        zScore (calc-score z-final)]
    (when (or (<= xScore 21) (<= pScore 21) (<= zScore 21))
      (while (< (calc-score (:dealer-hand @game-state)) 17)
        (let [c (draw-card-state!)]
          (swap! game-state update :dealer-hand conj c))))
    (let [dH     (:dealer-hand @game-state)
          dScore (calc-score dH)
          pBj    (blackjack? pH)
          dBj    (blackjack? dH)
          bet    (:current-bet @game-state)
          [x-msg x-t] (settle-bot-text xH dScore dBj)
          [z-msg z-t] (settle-bot-text z-final dScore dBj)
          [p-msg p-t banner-msg add-chips]
          (cond
            (> pScore 21)
            [(str "Besokalltál (" pScore ")! -$" bet) :lose (str "Besokalltál (" pScore ")! Vesztettél: -$" bet ".") 0]

            (and pBj dBj)
            ["Döntetlen (Push)" :push "Mindkét félnek Blackjackje van! Döntetlen!" bet]

            pBj
            (let [profit (int (* bet 1.5))]
              [(str "★ BLACKJACK! +$" profit) :win (str "★ BLACKJACK! ★ Nyertél: +$" profit "!") (+ bet profit)])

            dBj
            [(str "Vesztettél (Osztó BJ) -$" bet) :lose (str "Az osztónak Blackjackje van! Vesztettél: -$" bet ".") 0]

            (> dScore 21)
            [(str "Nyertél! +$" bet) :win (str "Az osztó besokallt (" dScore ")! Nyertél: +$" bet "!") (* bet 2)]

            (> pScore dScore)
            [(str "Nyertél (" pScore " vs " dScore ") +$" bet) :win (str "Nyertél (" pScore " vs " dScore ")! Nyeremény: +$" bet "!") (* bet 2)]

            (> dScore pScore)
            [(str "Vesztettél (" dScore " vs " pScore ")") :lose (str "Az osztó nyert (" dScore " vs " pScore ")! Vesztettél: -$" bet ".") 0]

            :else
            [(str "Döntetlen (" pScore ")") :push (str "Döntetlen (Push, " pScore " pont)! Tét visszajár.") bet])]
      (swap! game-state (fn [s]
                          (-> s
                              (assoc :x-status x-msg :x-status-t x-t
                                     :p-status p-msg :p-status-t p-t
                                     :z-status z-msg :z-status-t z-t
                                     :banner banner-msg :banner-type p-t)
                              (update :chips + add-chips))))
      (update-ui!))))

;;; Swing UI Component Creation

(def frame (JFrame. "♠ ♥ Blackjack Kaszinó (21) ♦ ♣ - Clojure"))
(def lbl-chips (JLabel. "Zseton: $1000"))
(def lbl-bet (JLabel. "Tét: $50"))
(def lbl-banner (JLabel. "Tegyél tétet és kattints az Osztás gombra!"))

(def bet-box (JPanel.))
(def action-box (JPanel.))
(def btn-deck1 (JButton. "1 pakli (52)"))
(def btn-deck4 (JButton. "4 pakli (208)"))
(def btn-double (JButton. "Duplázás (Double)"))

(defn draw-card-view [^Graphics2D g2 card x y hidden?]
  (let [w 64 h 96 r 8]
    (.setColor g2 (Color. 0 0 0 70))
    (.fillRoundRect g2 (+ x 3) (+ y 3) w h r r)
    (if hidden?
      (do
        (.setColor g2 (Color. 26 37 58))
        (.fillRoundRect g2 x y w h r r)
        (.setColor g2 (Color. 255 255 255))
        (.setStroke g2 (BasicStroke. 2.0))
        (.drawRoundRect g2 x y w h r r)
        (.setColor g2 (Color. 74 96 122))
        (.setFont g2 (Font. "Segoe UI Symbol" Font/BOLD 24))
        (.drawString g2 "♠" (+ x 22) (+ y 56)))
      (let [rank-str (:rank card)
            sym-str  (suit-symbol card)
            red?     (card-red? card)
            fg       (if red? (Color. 211 47 47) (Color. 33 33 33))]
        (.setColor g2 Color/WHITE)
        (.fillRoundRect g2 x y w h r r)
        (.setColor g2 (Color. 176 190 197))
        (.setStroke g2 (BasicStroke. 1.0))
        (.drawRoundRect g2 x y w h r r)
        (.setColor g2 fg)
        (.setFont g2 (Font. "Segoe UI" Font/BOLD 11))
        (.drawString g2 (str rank-str sym-str) (+ x 6) (+ y 15))
        (.setFont g2 (Font. "Segoe UI Symbol" Font/PLAIN 24))
        (.drawString g2 sym-str (+ x 22) (+ y 56))
        (.setFont g2 (Font. "Segoe UI" Font/BOLD 11))
        (.drawString g2 (str rank-str sym-str) (+ x 34) (+ y 88))))))

(defn status-color [t]
  (case t
    :win  (Color. 102 187 106)
    :lose (Color. 239 83 80)
    :push (Color. 255 202 40)
    (Color. 180 220 200)))

(defn draw-seat [^Graphics2D g2 title hand status status-t sx sy sw sh highlight?]
  (.setColor g2 (Color. 10 60 35))
  (.fillRoundRect g2 sx sy sw sh 12 12)
  (.setColor g2 (if highlight? (Color. 212 175 55) (Color. 46 125 50)))
  (.setStroke g2 (BasicStroke. (if highlight? 2.2 1.2)))
  (.drawRoundRect g2 sx sy sw sh 12 12)
  (.setColor g2 (if highlight? (Color. 255 215 100) (Color. 200 230 201)))
  (.setFont g2 (Font. "Segoe UI" Font/BOLD 14))
  (.drawString g2 (str title " (" (calc-score hand) " pont)") (+ sx 14) (+ sy 24))
  (let [step (min 70 (if (> (count hand) 3) (quot (- sw 74) (max 1 (dec (count hand)))) 70))]
    (doseq [[idx card] (map-indexed vector hand)]
      (draw-card-view g2 card (+ sx 14 (* idx step)) (+ sy 40) false)))
  (.setColor g2 (status-color status-t))
  (.setFont g2 (Font. "Segoe UI" Font/BOLD 12))
  (.drawString g2 status (+ sx 14) (+ sy sh -14)))

(def table-panel
  (proxy [JPanel] []
    (paintComponent [^Graphics g]
      (proxy-super paintComponent g)
      (let [^Graphics2D g2 (doto ^Graphics2D (.create g)
                             (.setRenderingHint RenderingHints/KEY_ANTIALIASING RenderingHints/VALUE_ANTIALIAS_ON)
                             (.setRenderingHint RenderingHints/KEY_TEXT_ANTIALIASING RenderingHints/VALUE_TEXT_ANTIALIAS_ON))
            state @game-state
            dH    (:dealer-hand state)
            hide? (:hide-dealer state)
            dScore (if (and hide? (seq dH))
                     (card-value (first dH))
                     (calc-score dH))]
        (.setColor g2 (Color. 7 46 26))
        (.fillRect g2 0 0 (.getWidth this) (.getHeight this))
        (.setColor g2 (Color. 243 229 171))
        (.setFont g2 (Font. "Segoe UI" Font/BOLD 15))
        (.drawString g2 (str "Osztó (Dealer) keze (" (if hide? (str dScore " + ?") dScore) " pont):") 340 28)
        (doseq [[idx card] (map-indexed vector dH)]
          (draw-card-view g2 card (+ 340 (* idx 72)) 40 (and hide? (= idx 1))))
        ;; 3 Seats: X, Player, Z
        (draw-seat g2 "X (Gép)" (:x-hand state) (:x-status state) (:x-status-t state) 20 165 270 185 false)
        (draw-seat g2 "Játékos (Te)" (:player-hand state) (:p-status state) (:p-status-t state) 305 165 290 185 true)
        (draw-seat g2 "Z (Gép)" (:z-hand state) (:z-status state) (:z-status-t state) 610 165 270 185 false)
        (.dispose g2)))))

(defn update-ui! []
  (let [{:keys [chips current-bet banner banner-type in-round player-hand num-decks]} @game-state]
    (.setText lbl-chips (str "Zseton: $" chips))
    (.setText lbl-bet (str "Tét: $" current-bet))
    (.setText lbl-banner banner)
    (.setForeground lbl-banner (case banner-type
                                 :win  (Color. 102 187 106)
                                 :lose (Color. 239 83 80)
                                 :push (Color. 255 202 40)
                                 Color/WHITE))
    (.setBackground btn-deck1 (if (= num-decks 1) (Color. 212 175 55) (Color. 45 75 58)))
    (.setForeground btn-deck1 (if (= num-decks 1) Color/BLACK Color/WHITE))
    (.setBackground btn-deck4 (if (= num-decks 4) (Color. 212 175 55) (Color. 45 75 58)))
    (.setForeground btn-deck4 (if (= num-decks 4) Color/BLACK Color/WHITE))
    (.setEnabled btn-deck1 (not in-round))
    (.setEnabled btn-deck4 (not in-round))
    (.setVisible bet-box (not in-round))
    (.setVisible action-box in-round)
    (.setEnabled btn-double (and in-round (= (count player-hand) 2) (>= chips current-bet)))
    (.repaint table-panel)))

(defn create-button [text action-fn]
  (doto (JButton. text)
    (.setFont (Font. "Segoe UI" Font/BOLD 13))
    (.setFocusPainted false)
    (.addActionListener
      (reify ActionListener
        (actionPerformed [_ _] (action-fn))))))

(defn -main [& _args]
  (.setDefaultCloseOperation frame JFrame/EXIT_ON_CLOSE)
  (.setPreferredSize frame (Dimension. 920 530))
  (.setBackground frame (Color. 7 46 26))

  (let [main-box (doto (Box. BoxLayout/Y_AXIS)
                   (.setBackground (Color. 7 46 26))
                   (.setOpaque true))
        top-panel (JPanel.)
        bot-panel (doto (JPanel.)
                    (.setBackground (Color. 7 46 26))
                    (.setBorder (BorderFactory/createEmptyBorder 5 10 15 10)))]

    (doto top-panel
      (.setBackground (Color. 7 46 26))
      (.setLayout (BoxLayout. top-panel BoxLayout/X_AXIS))
      (.setBorder (BorderFactory/createEmptyBorder 10 20 5 20)))

    (.setFont lbl-chips (Font. "Segoe UI" Font/BOLD 16))
    (.setForeground lbl-chips (Color. 129 199 132))
    (.setFont lbl-bet (Font. "Segoe UI" Font/BOLD 16))
    (.setForeground lbl-bet (Color. 243 229 171))
    (.setFont lbl-banner (Font. "Segoe UI" Font/BOLD 15))
    (.setForeground lbl-banner Color/WHITE)

    (.add top-panel lbl-chips)
    (.add top-panel (Box/createHorizontalGlue))
    (.add top-panel lbl-banner)
    (.add top-panel (Box/createHorizontalGlue))
    (.add top-panel lbl-bet)

    (doto btn-deck1
      (.setFont (Font. "Segoe UI" Font/BOLD 12))
      (.setFocusPainted false)
      (.addActionListener (reify ActionListener (actionPerformed [_ _] (set-deck-count! 1)))))
    (doto btn-deck4
      (.setFont (Font. "Segoe UI" Font/BOLD 12))
      (.setFocusPainted false)
      (.addActionListener (reify ActionListener (actionPerformed [_ _] (set-deck-count! 4)))))

    (doto bet-box
      (.setBackground (Color. 7 46 26))
      (.add btn-deck1)
      (.add btn-deck4)
      (.add (create-button "-25" #(bet-adjust! -25)))
      (.add (create-button "+25" #(bet-adjust! 25)))
      (.add (create-button "+100" #(bet-adjust! 100)))
      (-> (.add (create-button "OSZTÁS" #(deal-clicked! frame)))
          (doto (.setBackground (Color. 212 175 55)) (.setForeground Color/BLACK))))

    (doto action-box
      (.setBackground (Color. 7 46 26))
      (-> (.add (create-button "Lapkérés (Hit)" hit-clicked!))
          (doto (.setBackground (Color. 46 125 50)) (.setForeground Color/WHITE)))
      (-> (.add (create-button "Megállás (Stand)" stand-clicked!))
          (doto (.setBackground (Color. 198 40 40)) (.setForeground Color/WHITE)))
      (-> (.add btn-double)
          (doto (.setBackground (Color. 2 119 189))
                (.setForeground Color/WHITE)
                (.setFont (Font. "Segoe UI" Font/BOLD 13))
                (.addActionListener (reify ActionListener (actionPerformed [_ _] (double-clicked!)))))))

    (.setVisible action-box false)
    (.add bot-panel bet-box)
    (.add bot-panel action-box)

    (.setPreferredSize table-panel (Dimension. 900 370))

    (.add main-box top-panel)
    (.add main-box table-panel)
    (.add main-box bot-panel)

    (.setContentPane frame main-box)
    (.pack frame)
    (.setLocationRelativeTo frame nil)
    (.setVisible frame true)
    (update-ui!)))

(when (not= *file* "NO_SOURCE_PATH")
  (-main))
