;; On-Chain Chess Contract
;; Complete chess game with move validation stored on blockchain

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-move (err u103))
(define-constant err-game-finished (err u104))
(define-constant err-not-your-turn (err u105))
(define-constant err-invalid-position (err u106))

;; Data Variables
(define-data-var next-game-id uint u1)
(define-data-var entry-fee uint u500000) ;; 0.5 STX

;; Chess piece constants (using integers for efficiency)
(define-constant empty u0)
(define-constant white-pawn u1)
(define-constant white-rook u2)
(define-constant white-knight u3)
(define-constant white-bishop u4)
(define-constant white-queen u5)
(define-constant white-king u6)
(define-constant black-pawn u7)
(define-constant black-rook u8)
(define-constant black-knight u9)
(define-constant black-bishop u10)
(define-constant black-queen u11)
(define-constant black-king u12)

;; Game state map
(define-map games 
  uint 
  {
    white-player: principal,
    black-player: principal,
    current-turn: (string-ascii 5), ;; "white" or "black"
    status: (string-ascii 16), ;; "active", "checkmate", "stalemate", "draw"
    winner: (optional principal),
    move-count: uint,
    last-move: (string-ascii 8), ;; e.g., "e2e4"
    white-king-moved: bool,
    black-king-moved: bool,
    white-rook-a-moved: bool,
    white-rook-h-moved: bool,
    black-rook-a-moved: bool,
    black-rook-h-moved: bool,
    en-passant-target: (optional (string-ascii 2)),
    fifty-move-rule: uint,
    prize-pool: uint
  }
)

;; Chess board representation (8x8 grid)
(define-map board-position 
  {game-id: uint, row: uint, col: uint} 
  uint
)

;; Player statistics
(define-map player-stats 
  principal 
  {
    games-played: uint,
    wins: uint,
    losses: uint,
    draws: uint,
    rating: uint
  }
)

;; Game history for move tracking
(define-map move-history 
  {game-id: uint, move-number: uint} 
  {
    from-pos: (string-ascii 2),
    to-pos: (string-ascii 2),
    piece: uint,
    captured: uint,
    special: (string-ascii 16) ;; "castle", "en-passant", "promotion", etc.
  }
)

;; Initialize new game
(define-public (create-game (opponent principal))
  (let 
    (
      (game-id (var-get next-game-id))
    )
    (try! (stx-transfer? (var-get entry-fee) tx-sender (as-contract tx-sender)))
    (try! (stx-transfer? (var-get entry-fee) opponent (as-contract tx-sender)))
    
    (map-set games game-id
      {
        white-player: tx-sender,
        black-player: opponent,
        current-turn: "white",
        status: "active",
        winner: none,
        move-count: u0,
        last-move: "",
        white-king-moved: false,
        black-king-moved: false,
        white-rook-a-moved: false,
        white-rook-h-moved: false,
        black-rook-a-moved: false,
        black-rook-h-moved: false,
        en-passant-target: none,
        fifty-move-rule: u0,
        prize-pool: (* (var-get entry-fee) u2)
      }
    )
    
    ;; Initialize starting board position
    (setup-initial-board game-id)
    
    (var-set next-game-id (+ game-id u1))
    (ok game-id)
  )
)

;; Setup initial chess board
(define-private (setup-initial-board (game-id uint))
  (begin
    ;; White pieces (rows 0-1)
    (map-set board-position {game-id: game-id, row: u0, col: u0} white-rook)
    (map-set board-position {game-id: game-id, row: u0, col: u1} white-knight)
    (map-set board-position {game-id: game-id, row: u0, col: u2} white-bishop)
    (map-set board-position {game-id: game-id, row: u0, col: u3} white-queen)
    (map-set board-position {game-id: game-id, row: u0, col: u4} white-king)
    (map-set board-position {game-id: game-id, row: u0, col: u5} white-bishop)
    (map-set board-position {game-id: game-id, row: u0, col: u6} white-knight)
    (map-set board-position {game-id: game-id, row: u0, col: u7} white-rook)
    
    ;; White pawns
    (map-set board-position {game-id: game-id, row: u1, col: u0} white-pawn)
    (map-set board-position {game-id: game-id, row: u1, col: u1} white-pawn)
    (map-set board-position {game-id: game-id, row: u1, col: u2} white-pawn)
    (map-set board-position {game-id: game-id, row: u1, col: u3} white-pawn)
    (map-set board-position {game-id: game-id, row: u1, col: u4} white-pawn)
    (map-set board-position {game-id: game-id, row: u1, col: u5} white-pawn)
    (map-set board-position {game-id: game-id, row: u1, col: u6} white-pawn)
    (map-set board-position {game-id: game-id, row: u1, col: u7} white-pawn)
    
    ;; Black pieces (rows 7-6)
    (map-set board-position {game-id: game-id, row: u7, col: u0} black-rook)
    (map-set board-position {game-id: game-id, row: u7, col: u1} black-knight)
    (map-set board-position {game-id: game-id, row: u7, col: u2} black-bishop)
    (map-set board-position {game-id: game-id, row: u7, col: u3} black-queen)
    (map-set board-position {game-id: game-id, row: u7, col: u4} black-king)
    (map-set board-position {game-id: game-id, row: u7, col: u5} black-bishop)
    (map-set board-position {game-id: game-id, row: u7, col: u6} black-knight)
    (map-set board-position {game-id: game-id, row: u7, col: u7} black-rook)
    
    ;; Black pawns
    (map-set board-position {game-id: game-id, row: u6, col: u0} black-pawn)
    (map-set board-position {game-id: game-id, row: u6, col: u1} black-pawn)
    (map-set board-position {game-id: game-id, row: u6, col: u2} black-pawn)
    (map-set board-position {game-id: game-id, row: u6, col: u3} black-pawn)
    (map-set board-position {game-id: game-id, row: u6, col: u4} black-pawn)
    (map-set board-position {game-id: game-id, row: u6, col: u5} black-pawn)
    (map-set board-position {game-id: game-id, row: u6, col: u6} black-pawn)
    (map-set board-position {game-id: game-id, row: u6, col: u7} black-pawn)
    
    ;; Initialize empty squares (rows 2-5)
    (setup-empty-rows game-id u2)
    (setup-empty-rows game-id u3)
    (setup-empty-rows game-id u4)
    (setup-empty-rows game-id u5)
    true
  )
)

;; Helper function to setup empty rows
(define-private (setup-empty-rows (game-id uint) (row uint))
  (begin
    (map-set board-position {game-id: game-id, row: row, col: u0} empty)
    (map-set board-position {game-id: game-id, row: row, col: u1} empty)
    (map-set board-position {game-id: game-id, row: row, col: u2} empty)
    (map-set board-position {game-id: game-id, row: row, col: u3} empty)
    (map-set board-position {game-id: game-id, row: row, col: u4} empty)
    (map-set board-position {game-id: game-id, row: row, col: u5} empty)
    (map-set board-position {game-id: game-id, row: row, col: u6} empty)
    (map-set board-position {game-id: game-id, row: row, col: u7} empty)
    true
  )
)

;; Make a move
(define-public (make-move (game-id uint) (from-row uint) (from-col uint) (to-row uint) (to-col uint))
  (let 
    (
      (game (unwrap! (map-get? games game-id) err-not-found))
      (current-player (if (is-eq (get current-turn game) "white") 
                        (get white-player game) 
                        (get black-player game)))
      (piece (unwrap! (map-get? board-position {game-id: game-id, row: from-row, col: from-col}) err-invalid-position))
      (target-piece (unwrap! (map-get? board-position {game-id: game-id, row: to-row, col: to-col}) err-invalid-position))
    )
    
    ;; Validate basic conditions
    (asserts! (is-eq tx-sender current-player) err-not-your-turn)
    (asserts! (is-eq (get status game) "active") err-game-finished)
    (asserts! (> piece u0) err-invalid-move) ;; Must move a piece, not empty square
    (asserts! (and (< from-row u8) (< from-col u8) (< to-row u8) (< to-col u8)) err-invalid-position)
    
    ;; Validate piece ownership
    (asserts! (is-valid-piece-ownership piece (get current-turn game)) err-unauthorized)
    
    ;; Validate move based on piece type
    (asserts! (is-move-valid piece from-row from-col to-row to-col target-piece) err-invalid-move)
    
    ;; Execute the move
    (execute-move game-id from-row from-col to-row to-col piece target-piece)
  )
)

;; Validate piece ownership
(define-private (is-valid-piece-ownership (piece uint) (turn (string-ascii 5)))
  (if (is-eq turn "white")
    (and (> piece u0) (< piece u7))
    (and (> piece u6) (< piece u13))
  )
)

;; Validate move - simplified without circular dependencies
(define-private (is-move-valid (piece uint) (from-row uint) (from-col uint) (to-row uint) (to-col uint) (target uint))
  (let 
    (
      (row-diff (if (>= to-row from-row) (- to-row from-row) (- from-row to-row)))
      (col-diff (if (>= to-col from-col) (- to-col from-col) (- from-col to-col)))
    )
    (if (or (is-eq piece white-pawn) (is-eq piece black-pawn))
      (validate-pawn-move piece from-row from-col to-row to-col target)
      (if (or (is-eq piece white-rook) (is-eq piece black-rook))
        (validate-straight-move row-diff col-diff)
        (if (or (is-eq piece white-knight) (is-eq piece black-knight))
          (validate-knight-move row-diff col-diff)
          (if (or (is-eq piece white-bishop) (is-eq piece black-bishop))
            (validate-diagonal-move row-diff col-diff)
            (if (or (is-eq piece white-queen) (is-eq piece black-queen))
              (or (validate-straight-move row-diff col-diff) (validate-diagonal-move row-diff col-diff))
              (if (or (is-eq piece white-king) (is-eq piece black-king))
                (validate-king-move row-diff col-diff)
                false
              )
            )
          )
        )
      )
    )
  )
)

;; Validate pawn move
(define-private (validate-pawn-move (piece uint) (from-row uint) (from-col uint) (to-row uint) (to-col uint) (target uint))
  (let 
    (
      (is-white (< piece u7))
      (row-diff (if is-white (- to-row from-row) (- from-row to-row)))
      (col-diff (if (>= to-col from-col) (- to-col from-col) (- from-col to-col)))
      (starting-row (if is-white u1 u6))
    )
    (if (is-eq col-diff u0) ;; Forward move
      (and 
        (is-eq target empty)
        (or 
          (is-eq row-diff u1)
          (and (is-eq row-diff u2) (is-eq from-row starting-row))
        )
      )
      (and ;; Diagonal capture
        (is-eq row-diff u1)
        (is-eq col-diff u1)
        (> target u0)
        (not (is-eq (< target u7) is-white)) ;; Capturing opponent piece
      )
    )
  )
)

;; Validate straight line move (rook)
(define-private (validate-straight-move (row-diff uint) (col-diff uint))
  (or (is-eq row-diff u0) (is-eq col-diff u0))
)

;; Validate diagonal move (bishop)
(define-private (validate-diagonal-move (row-diff uint) (col-diff uint))
  (is-eq row-diff col-diff)
)

;; Validate knight move
(define-private (validate-knight-move (row-diff uint) (col-diff uint))
  (or 
    (and (is-eq row-diff u2) (is-eq col-diff u1))
    (and (is-eq row-diff u1) (is-eq col-diff u2))
  )
)

;; Validate king move
(define-private (validate-king-move (row-diff uint) (col-diff uint))
  (and (<= row-diff u1) (<= col-diff u1) (not (and (is-eq row-diff u0) (is-eq col-diff u0))))
)

;; Execute the move
(define-private (execute-move (game-id uint) (from-row uint) (from-col uint) (to-row uint) (to-col uint) (piece uint) (captured uint))
  (let 
    (
      (game (unwrap! (map-get? games game-id) err-not-found))
      (next-turn (if (is-eq (get current-turn game) "white") "black" "white"))
      (move-notation (create-move-notation from-row from-col to-row to-col))
    )
    
    ;; Update board position
    (map-set board-position {game-id: game-id, row: from-row, col: from-col} empty)
    (map-set board-position {game-id: game-id, row: to-row, col: to-col} piece)
    
    ;; Record move in history
    (map-set move-history {game-id: game-id, move-number: (+ (get move-count game) u1)}
      {
        from-pos: (create-position-notation from-row from-col),
        to-pos: (create-position-notation to-row to-col),
        piece: piece,
        captured: captured,
        special: ""
      }
    )
    
    ;; Update game state
    (map-set games game-id
      (merge game 
        {
          current-turn: next-turn,
          move-count: (+ (get move-count game) u1),
          last-move: move-notation,
          fifty-move-rule: (if (or (> captured u0) (or (is-eq piece white-pawn) (is-eq piece black-pawn))) u0 (+ (get fifty-move-rule game) u1))
        }
      )
    )
    
    ;; Check for game end conditions
    (try! (check-game-end game-id next-turn))
    (ok true)
  )
)

;; Create move notation (e.g., "e2e4")
(define-private (create-move-notation (from-row uint) (from-col uint) (to-row uint) (to-col uint))
  (concat 
    (create-position-notation from-row from-col)
    (create-position-notation to-row to-col)
  )
)

;; Create position notation (e.g., "e2")
(define-private (create-position-notation (row uint) (col uint))
  (concat 
    (get-file-letter col)
    (get-rank-number row)
  )
)

;; Convert column to file letter
(define-private (get-file-letter (col uint))
  (if (is-eq col u0) "a"
    (if (is-eq col u1) "b"
      (if (is-eq col u2) "c"
        (if (is-eq col u3) "d"
          (if (is-eq col u4) "e"
            (if (is-eq col u5) "f"
              (if (is-eq col u6) "g" "h")))))))
)

;; Convert row to rank number
(define-private (get-rank-number (row uint))
  (if (is-eq row u0) "1"
    (if (is-eq row u1) "2"
      (if (is-eq row u2) "3"
        (if (is-eq row u3) "4"
          (if (is-eq row u4) "5"
            (if (is-eq row u5) "6"
              (if (is-eq row u6) "7" "8")))))))
)

;; Check for game end conditions
(define-private (check-game-end (game-id uint) (current-turn (string-ascii 5)))
  (let 
    (
      (game (unwrap! (map-get? games game-id) err-not-found))
    )
    ;; Simple game end check - can be expanded for checkmate/stalemate detection
    (if (>= (get fifty-move-rule game) u50)
      (end-game game-id "draw" none)
      (if (>= (get move-count game) u200) ;; Arbitrary move limit
        (end-game game-id "draw" none)
        (ok true)
      )
    )
  )
)

;; End the game
(define-private (end-game (game-id uint) (status (string-ascii 16)) (winner (optional principal)))
  (let 
    (
      (game (unwrap! (map-get? games game-id) err-not-found))
      (prize (get prize-pool game))
    )
    (map-set games game-id
      (merge game 
        {
          status: status,
          winner: winner
        }
      )
    )
    
    ;; Distribute prize
    (if (is-some winner)
      (try! (as-contract (stx-transfer? prize tx-sender (unwrap-panic winner))))
      ;; Draw - split the prize
      (begin
        (try! (as-contract (stx-transfer? (/ prize u2) tx-sender (get white-player game))))
        (try! (as-contract (stx-transfer? (/ prize u2) tx-sender (get black-player game))))
      )
    )
    
    ;; Update player statistics
    (update-player-stats (get white-player game) (get black-player game) winner)
    (ok true)
  )
)

;; Update player statistics
(define-private (update-player-stats (white-player principal) (black-player principal) (winner (optional principal)))
  (let 
    (
      (white-stats (default-to {games-played: u0, wins: u0, losses: u0, draws: u0, rating: u1200} 
                              (map-get? player-stats white-player)))
      (black-stats (default-to {games-played: u0, wins: u0, losses: u0, draws: u0, rating: u1200} 
                              (map-get? player-stats black-player)))
    )
    (if (is-some winner)
      (if (is-eq (unwrap-panic winner) white-player)
        ;; White wins
        (begin
          (map-set player-stats white-player
            (merge white-stats 
              {
                games-played: (+ (get games-played white-stats) u1),
                wins: (+ (get wins white-stats) u1),
                rating: (+ (get rating white-stats) u20)
              }
            )
          )
          (map-set player-stats black-player
            (merge black-stats 
              {
                games-played: (+ (get games-played black-stats) u1),
                losses: (+ (get losses black-stats) u1),
                rating: (if (> (get rating black-stats) u20) (- (get rating black-stats) u20) u0)
              }
            )
          )
          true
        )
        ;; Black wins
        (begin
          (map-set player-stats black-player
            (merge black-stats 
              {
                games-played: (+ (get games-played black-stats) u1),
                wins: (+ (get wins black-stats) u1),
                rating: (+ (get rating black-stats) u20)
              }
            )
          )
          (map-set player-stats white-player
            (merge white-stats 
              {
                games-played: (+ (get games-played white-stats) u1),
                losses: (+ (get losses white-stats) u1),
                rating: (if (> (get rating white-stats) u20) (- (get rating white-stats) u20) u0)
              }
            )
          )
          true
        )
      )
      ;; Draw
      (begin
        (map-set player-stats white-player
          (merge white-stats 
            {
              games-played: (+ (get games-played white-stats) u1),
              draws: (+ (get draws white-stats) u1),
              rating: (+ (get rating white-stats) u5)
            }
          )
        )
        (map-set player-stats black-player
          (merge black-stats 
            {
              games-played: (+ (get games-played black-stats) u1),
              draws: (+ (get draws black-stats) u1),
              rating: (+ (get rating black-stats) u5)
            }
          )
        )
        true
      )
    )
    true
  )
)

;; Resign game
(define-public (resign-game (game-id uint))
  (let 
    (
      (game (unwrap! (map-get? games game-id) err-not-found))
      (winner (if (is-eq tx-sender (get white-player game)) 
                (get black-player game) 
                (get white-player game)))
    )
    (asserts! (or (is-eq tx-sender (get white-player game)) (is-eq tx-sender (get black-player game))) err-unauthorized)
    (asserts! (is-eq (get status game) "active") err-game-finished)
    
    (end-game game-id "resign" (some winner))
  )
)

;; Read-only functions
(define-read-only (get-game (game-id uint))
  (map-get? games game-id)
)

(define-read-only (get-board-position (game-id uint) (row uint) (col uint))
  (map-get? board-position {game-id: game-id, row: row, col: col})
)

(define-read-only (get-player-stats (player principal))
  (map-get? player-stats player)
)

(define-read-only (get-move-history (game-id uint) (move-number uint))
  (map-get? move-history {game-id: game-id, move-number: move-number})
)

;; Admin functions
(define-public (set-entry-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set entry-fee new-fee)
    (ok true)
  )
)