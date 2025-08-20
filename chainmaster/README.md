# ♟ On-Chain Chess Contract

A fully on-chain **chess game**  supporting move validation, prize pools, resignations, and player statistics — all managed and stored on the blockchain.

---

## 🚀 Features

- **Game Creation**
  - Start a new game with another principal by locking an **entry fee**.
  - Both players contribute equally to the prize pool.

- **Chess Mechanics**
  - Standard chess rules: pawns, rooks, knights, bishops, queen, and king.
  - Valid move checks for all pieces.
  - Basic draw detection (50-move rule & max moves).
  - En-passant, castling, and promotion placeholders.

- **Game State**
  - Turn-based (`"white"` or `"black"`).
  - Tracks last move, move count, and special states (en-passant, castling rights, etc.).
  - End-game states: `"active"`, `"resign"`, `"draw"`, `"checkmate"` (to be expanded).

- **Prizes**
  - Winner receives the full prize pool.
  - In case of a draw, the prize pool is split.

- **Player Statistics**
  - Tracks games played, wins, losses, draws, and an ELO-style rating.
  - Ratings increase/decrease on wins/losses, small bump on draws.

- **Resignation**
  - Either player can resign, awarding victory to the opponent.

---

## 📖 Contract Structure

### Constants
- `contract-owner` → contract deployer.
- Error codes (`err-owner-only`, `err-invalid-move`, etc.).
- Chess piece integer mappings (e.g., `u1 = white-pawn`, `u12 = black-king`).

### Data Variables
- `next-game-id` → incremental game counter.
- `entry-fee` → STX required to start a game.

### Maps
- **`games`** → game state (players, status, turn, prize pool, etc.).
- **`board-position`** → 8x8 chess board per game.
- **`player-stats`** → player stats and rating.
- **`move-history`** → move-by-move history with metadata.

---

## ⚡ Public Functions

### Game Lifecycle
- `create-game (opponent)` → start a new game.
- `make-move (game-id from-row from-col to-row to-col)` → perform a move.
- `resign-game (game-id)` → resign from an active game.

### Read-Only Helpers
- `get-game (game-id)` → fetch full game state.
- `get-board-position (game-id row col)` → piece at specific square.
- `get-player-stats (player)` → retrieve stats for a player.
- `get-move-history (game-id move-number)` → details of a past move.

### Admin
- `set-entry-fee (new-fee)` → owner can adjust entry fee.

---

## 🛠️ Internal Functions (Highlights)

- `setup-initial-board` → initializes a standard chess board.
- `is-valid-move` → validates move legality per piece type.
- `is-path-clear` → ensures no blocking pieces for sliding moves.
- `execute-move` → updates board state, records history, and switches turns.
- `check-game-end` → detects draws & terminates game if needed.
- `end-game` → distributes prize and updates stats.

---

## 📑 Data Representation

- **Board**:  
  Indexed by `{game-id, row, col}` with values from `u0` (empty) to `u12` (black-king).
  
- **Position Notation**:  
  Internal row/col indices mapped to **algebraic chess notation** (`e2e4`).
  
- **Status**:  
  - `"active"`
  - `"resign"`
  - `"draw"`
  - `"checkmate"` (future expansion)

---

## 💸 Prize Distribution

- **Win**: Entire prize pool goes to the winner.
- **Draw**: Split 50/50.
- **Resignation**: Opponent wins.

---

## 📊 Ratings

- Win: +20 rating
- Loss: −20 rating (minimum rating = 0)
- Draw: +5 rating

---

## 📝 Notes & Limitations

- Checkmate/stalemate detection is simplified — currently only **50-move rule** and **move limit** are enforced.
- En-passant, castling, and pawn promotion **placeholders exist but need full implementation**.
- Contract ensures **basic move legality**, but **advanced chess rules** are still a work in progress.

---

## 🔒 Security

- Only players of a game can make moves or resign.
- Contract-owner only functions: adjusting entry fee.
- All funds held and transferred via the smart contract.

---

## 🧩 Example Usage

```clarity
;; Alice starts a game with Bob
(contract-call? .chess create-game 'ST2J...BQB)

;; Alice moves pawn from e2 to e4
(contract-call? .chess make-move u1 u1 u4) ;; row/col indexing for e2 → e4

;; Bob resigns
(contract-call? .chess resign-game u1)
