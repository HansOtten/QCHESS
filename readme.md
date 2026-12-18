# Q-Chess VT100: how to play

## Setup

- KIM-1 with RAM at `$0000–$03FF` and `$2000–$4FFF`, and a VT100 terminal (80×24) on the TTY port.
- Load `QCHESSVT.BIN` at `$2000` and start at **`$2380`**, with the KIM-1 in TTY mode.

## Playing

- You start as White. The board shows your side at the bottom. White pieces are shown reversed and dark squares are checkered.
- Type your move as from-square and to-square, then Return: `e2e4` ↵. Upper or lower case both work.
- Backspace removes the last key.
- An illegal move gives a beep and "Move not possible". Just type the move again.
- After your move Q-Chess thinks, and a spinner turns at `Key >`. Its move then appears on the board and in the panel.

## Special moves

- **Castling:** type only the king's move, e.g. `e1g1` or `e1c1`. The rook moves by itself.
- **En passant:** type the pawn's diagonal move, e.g. `e5d6`. The captured pawn is removed.
- **Promotion:** type the move to the last rank, then **Q**, **R**, **B** or **N** when asked. As in the original, you can only promote to a piece you have lost. If you have lost none, you get "No piece to promote to".

## Keys

| Key | Action |
|-----|--------|
| `N` | New game, you play White |
| `S` | Swap sides: Q-Chess takes your side and moves (before your first move this makes Q-Chess White, playing from its opening book) |
| `L` | Level 1–4: 1 is fast, 2 is normal, 3 searches deeper (minutes per move), 4 finds mate in two |
| `R` | Redraw the screen |
| `Q` | Quit to the KIM-1 monitor |

## Panel

- Your colour and the level.
- Your last move and Q-Chess's move, plus Q-Chess's own remark.
- The move number, the time for the last move and the total time.
- Status lines: Check, Checkmate, Stalemate, "I resign, you win", and "Q-Chess cannot promote" (the computer had no lost piece to promote its pawn to).
