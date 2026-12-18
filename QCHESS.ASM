;***********************************************************************
;
;  Q-CHESS 1.0 for the KIM-1
;
;  by S. Henning, sold by The 6502 Program Exchange, Reno, Nevada
;
;  Source recreated from the binary QCHESS_ORIGINAL_for_LED_display.BIN
;  for Hans Otten, 2026. Labels and comments are new, the original
;  listing was never published. Q-Chess is based on MicroChess by
;  Peter Jennings: many routines and names come from there.
;
;  Memory: $2000-$3FFF program, $0000-$03FF (page zero, stack, screen
;  buffer $0180-$03FF), $1780-$17E3 (TVT-6 scan routine)
;  Start: cold start $2380, warm start $2500 (also the ST key)
;
;  VERSIONS: define one of these (none: KIM-1 LED display, this is the
;  binary QCHESS_ORIGINAL_for_LED_display.BIN)
;
;    TVT6   TV picture with the TVT-6 of Don Lancaster, as delivered
;    TTY    the TTY version of Fer Weber (De 6502 Kenner 17), with code
;           at $4000-$427F, move list in $4320-$44FF
;    VT100  VT100 terminal 80x24 (on the KIM-1 TTY port), code at
;           $4000-$4FFF, includes FIX. Moves typed as e2e4 and checked
;           for legality, castling, en passant and promotion handled,
;           check, mate and stalemate shown, levels 1-4
;
;  FIX: define it for the bug fixes (LED, TVT6 and TTY):
;   - the cold start overwrites the castling squares ($70-$73) with the
;     copy of page zero: a queenside castling of the computer put its
;     king on the rook's square
;   - the square table SQTAB is only made when the computer starts to
;     think: a move entered before that could capture a piece that was
;     not there (a random table from the tape)
;   - an en passant capture by the computer left the opponent's pawn on
;     the board (the square table did not know the pawn's new square)
;   - a move with value 0 ran into 7 data bytes in BEST
;   - opening book, 1.e4 e5 2.Nf3 Nc6 3.d4 exd4 4.Nxd4 Bc5 5.Be3: the
;     pointer pointed in the middle of an entry
;
;  NOT FIXED: the computer can only promote a pawn to a piece it has
;  lost (as the manual says). With no lost piece, PROMO jumps to WARM
;  and the computer does not move.
;
;  Notes:
;   - the manual (9.1) says "2609 from 06 to 00": the right address is
;     $26F9, the operand of the BEQ in PINS
;   - three instructions use absolute addressing for a page zero address
;     (STA $0070,X at $2AF6, $3355 and $336A); TASM would make them page
;     zero, so they are written as .BYTE
;   - areas marked "not used" are never executed: left-overs of earlier
;     versions, kept for a byte-exact binary
;
;  Build: ptasm -65 -b QCHESS.ASM QCHESS.BIN
;
;***********************************************************************
;
;#DEFINE TVT6
;#DEFINE TTY
;#DEFINE VT100
;#DEFINE FIX
#IFDEF VT100
#DEFINE FIX
#ENDIF
;
FROM    .EQU    $03          ;from square of the move entered
CASTL   .EQU    $04          ;castling: bit 0/1 done, 6/7 rook moved, C0 no more
ABORT   .EQU    $06          ;<> 0: stop generating moves
LEVTAB  .EQU    $08          ;values per search level, $08-$10
VLEV0   .EQU    $0E
VLEV    .EQU    $0F          ;best value per level (indexed by STATE)
VLEV1   .EQU    $10
CLEV    .EQU    $17          ;capture value per level
CLEV1   .EQU    $18
PLEV    .EQU    $1F          ;captured piece per level
KEEPV   .EQU    $22          ;best line: value
KEEPP   .EQU    $24          ;best line: piece
KEEPS   .EQU    $25          ;best line: square
PTR     .EQU    $28          ;pointer / move counter (3 bytes)
TMP2B   .EQU    $2B          ;captured piece / square colour
STEP    .EQU    $2C          ;step for ADDPTR
SIDE    .EQU    $2D          ;side to move: 00 computer, FF opponent
NCHK    .EQU    $2E          ;checks counted (STATE F8)
FLAG2F  .EQU    $2F
TIMLO   .EQU    $30          ;time: timer read
TIME    .EQU    $31          ;thinking time, 3 bytes
BCDLO   .EQU    $34          ;BCD result low
BCDHI   .EQU    $35          ;BCD result high
BIN     .EQU    $36          ;binary in
ESAVE   .EQU    $37          ;evaluation details, $37-$3F
GAMEZ   .EQU    $47          ;cleared at a new game, $47-$4E
BOOKP   .EQU    $4B          ;opening book pointer, FF: out of the book
EPSQ    .EQU    $4D          ;en passant square
BOARD   .EQU    $50          ;computer pieces: K Q R R B B N N P*8
BK      .EQU    $60          ;opponent pieces
CASSQ   .EQU    $70          ;castling: KR to, QR to, K to (O-O), K to (O-O-O)
ATPTR   .EQU    $74          ;pointer in the attack table
ATTMP   .EQU    $76
ATDIR   .EQU    $77
ATSQ    .EQU    $78
FLAG7A  .EQU    $7A
MOVEX   .EQU    $8F          ;move table, 16 directions ($90-$9F)
POINTS  .EQU    $A0          ;piece values
PIECE   .EQU    $B0
SQUARE  .EQU    $B1
SP2     .EQU    $B2          ;move stack pointer
SP1     .EQU    $B3          ;stack pointer
STATE   .EQU    $B5
MOVEN   .EQU    $B6
MOVNO   .EQU    $B7          ;move number, negative: opening
VALUE   .EQU    $B8          ;value of the move
RECPTR  .EQU    $BA          ;move record ($6000), not used
CHKV    .EQU    $BD
CHKMAX  .EQU    $BE
VALOLD  .EQU    $BF
DEPTHS  .EQU    $C0          ;search limits ($C0-$C7)
CFLAG   .EQU    $CE          ;flags per level
TABPTR  .EQU    $D0          ;pointer to SQTAB
SCRPTR  .EQU    $D2          ;pointer to the screen buffer
PINPC   .EQU    $D7
MATER   .EQU    $DA          ;material captured
ENDGM   .EQU    $DB          ;FF: endgame
OMOVE   .EQU    $DC
COUNT   .EQU    $DE          ;counters of MicroChess, $DE-$EE
OLDKY   .EQU    $F3          ;last key
DIS3    .EQU    $F9          ;display: to square
DIS2    .EQU    $FA          ;display: from square
DIS1    .EQU    $FB          ;display: piece
TEMP    .EQU    $FC          ;KIM monitor TEMP
;
TIMRD   .EQU    $1706        ;RIOT timer, read
T1024   .EQU    $1707        ;RIOT timer, write: count /1024
PADD    .EQU    $1741        ;6530-002 port A direction
SBD     .EQU    $1742        ;6530-002 port B data
TVTRAM  .EQU    $1780        ;TVT-6 scan routine runs here
NMIV    .EQU    $17FA        ;NMI vector (ST key)
IRQV    .EQU    $17FE        ;IRQ/BRK vector
AK      .EQU    $1EFE        ;KIM-1: key pressed?
KSCAND  .EQU    $1F1F        ;KIM-1 SCANDS
SEGOUT  .EQU    $1F4E        ;KIM-1 CONVD: output segments in A
KGETKY  .EQU    $1F6A        ;KIM-1 GETKEY
SEGTAB  .EQU    $1FE7        ;KIM-1 segment table
SCREEN  .EQU    $0180        ;screen buffer, 20 lines of 32 characters
RECORD  .EQU    $6000
;
        .ORG    $2000
;
FILTAB  .BYTE   $00,$90,$F0,$E0,$D0,$C0,$B0,$A0 ;file letter for each file, computer white
        .BYTE   $C0,$01,$07,$06,$05,$04,$03,$02
        .BYTE   $07,$A0,$B0,$C0,$D0,$E0,$F0,$90 ;computer black
        .BYTE   $00,$06,$00,$01,$02,$03,$04,$05
MSG1    .TEXT   "  YOUR LAST MOVE WAS:       -   " ;message line 1
MSG2    .TEXT   "  GOOD PLAY.  I MOVE:       -   " ;message line 2
HITXT   .TEXT   "HI- I AM Q-CHESS"
;
; page zero image, copied to $0070-$00EF at the cold start
;
ZPIMG   .BYTE   $03,$04,$00,$07,$02,$05,$01,$06 ;SETW: start position, also to BOARD
        .BYTE   $10,$17,$11,$16,$12,$15,$14,$13
        .BYTE   $73,$74,$70,$77,$72,$75,$71,$76
        .BYTE   $60,$67,$61,$66,$62,$65,$64,$63
MOVTAB  .BYTE   $F0,$FF,$01,$10,$11,$0F,$EF,$F1,$DF,$E1,$EE,$F2,$12,$0E,$1F,$21 ;MOVEX: the 16 directions
PNTTAB  .BYTE   $40,$22,$12,$12,$0D,$0D,$0C,$0C,$04,$04,$04,$04,$04,$04,$04,$04 ;POINTS: values of the pieces
TIMTXT  .TEXT   "TOTALTIME:MOVE: "
DEPTAB  .BYTE   $08,$08,$08,$08,$08,$10,$10,$10 ;search limits
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00
        .BYTE   $05,$42,$00,$04,$37,$41,$22,$13,$10,$17,$11,$16,$12,$15,$24,$CC ;page zero $D0-$EF
        .BYTE   $71,$65,$72,$75,$63,$66,$52,$64,$60,$67,$61,$36,$62,$CC,$44,$43
PCHAR   .TEXT   "KQRRBBNNPPPPPPPP" ;piece letters
VARS    .BYTE   $00,$FF,$03,$00,$30,$03,$00 ;variables, $2101: FF computer white
RESIGN  .TEXT   " I RESIGN"
COLTAB  .BYTE   $00,$00,$08,$08,$0C,$04,$04,$00 ;castling bits per square of the first rank
COLWH   .BYTE   $00,$00,$08,$08,$0C,$04,$04,$00 ;COLTAB when the computer has white
COLBL   .BYTE   $00,$04,$04,$0C,$08,$08,$00,$00 ;COLTAB when the computer has black
CASWH   .BYTE   $02,$04,$01,$05 ;castling squares, computer white
CASBL   .BYTE   $05,$03,$06,$02 ;castling squares, computer black
TAB2130 .BYTE   $00,$06,$04,$04,$02,$02,$01,$01 ;not used
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00
PBITS   .BYTE   $01,$02,$04,$04,$08,$08,$10,$10 ;piece types
REMTXT  .BYTE   $20,$20,$20,$20,$20,$20,$20,$20
        .TEXT   "BOOK OPENING," ;remark
        .TEXT   " TOUGH GAME -" ;remark
        .TEXT   "  DIFFICULT -" ;remark
        .TEXT   "YOU'RE AHEAD-" ;remark
        .TEXT   "  EXCELLENT !" ;remark
        .TEXT   "INTERESTING -" ;remark
        .TEXT   "   IDIOT  !!!" ;remark
        .TEXT   " LET ME SEE -" ;remark
        .TEXT   "THANK YOU FOR THE GAME  " ;end of the game
ATBITS  .BYTE   $60,$10,$30,$30,$50,$50,$80,$80,$40,$40,$40,$40,$40,$40,$40,$40 ;attack bits per piece
TAB21E0 .BYTE   $02,$CC,$CC,$33,$CC,$CC,$CC,$03,$20,$CC,$31,$CC,$22,$CC,$CC,$CC ;not used
        .BYTE   $45,$CC,$CC,$06,$CC,$CC,$CC,$44,$50,$CC,$41,$CC,$32,$25,$CC,$CC
ATTAB   .BYTE   $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ;attack table, indexed by square difference
        .BYTE   $00,$56,$00,$00,$00,$00,$00,$00,$30,$00,$00,$00,$00,$00,$00,$57
        .BYTE   $00,$00,$56,$00,$00,$00,$00,$00,$30,$00,$00,$00,$00,$00,$57,$00
        .BYTE   $00,$00,$00,$56,$00,$00,$00,$00,$30,$00,$00,$00,$00,$57,$00,$00
        .BYTE   $00,$00,$00,$00,$56,$00,$00,$00,$30,$00,$00,$00,$57,$00,$00,$00
        .BYTE   $00,$00,$00,$00,$00,$56,$00,$00,$30,$00,$00,$57,$00,$00,$00,$00
        .BYTE   $00,$00,$00,$00,$00,$00,$56,$60,$30,$60,$57,$00,$00,$00,$00,$00
        .BYTE   $00,$00,$00,$00,$00,$00,$60,$DE,$B0,$DF,$60,$00,$00,$00,$00,$00
        .BYTE   $00,$31,$31,$31,$31,$31,$31,$B1,$00,$B2,$32,$32,$32,$32,$32,$32
        .BYTE   $00,$00,$00,$00,$00,$00,$60,$D5,$B3,$D4,$60,$00,$00,$00,$00,$00
        .BYTE   $00,$00,$00,$00,$00,$00,$55,$60,$33,$60,$54,$00,$00,$00,$00,$00
        .BYTE   $00,$00,$00,$00,$00,$55,$00,$00,$33,$00,$00,$54,$00,$00,$00,$00
        .BYTE   $00,$00,$00,$00,$55,$00,$00,$00,$33,$00,$00,$00,$54,$00,$00,$00
        .BYTE   $00,$00,$00,$55,$00,$00,$00,$00,$33,$00,$00,$00,$00,$54,$00,$00
        .BYTE   $00,$00,$55,$00,$00,$00,$00,$00,$33,$00,$00,$00,$00,$00,$54,$00
        .BYTE   $00,$55,$00,$00,$00,$00,$00,$00,$33,$00,$00,$00,$00,$00,$00,$54
        .BYTE   $F0          ;not used
;
;----------------------------------------------------------------------
; SNGMV: try the move in direction MOVEN for a King or Knight (one step)
; (MicroChess SNGMV, with the abort flag and the side flag added)
;----------------------------------------------------------------------
;
SNGMV   LDA     ABORT        ;search aborted?
        BMI     SNGMV2
        JSR     CMOVE        ;CMOVE: calculate the to square
        BMI     SNGMV1       ;N: illegal move
        JSR     JANUS        ;JANUS: evaluate it
SNGMV1  LDX     PIECE        ;RESET: piece back on its square
        LDY     SIDE         ;which side?
        BEQ     SNGMV3
        LDA     BK,X         ;opponent's piece list
        STA     SQUARE
SNGMV2  DEC     MOVEN        ;next direction
        RTS
SNGMV3  LDA     BOARD,X      ;computer's piece list
        STA     SQUARE
        DEC     MOVEN
        RTS
;
;----------------------------------------------------------------------
; LINE: try all moves in direction MOVEN for a Queen, Rook or Bishop
;----------------------------------------------------------------------
;
LINE    LDA     ABORT        ;search aborted?
        BMI     LINE2
        JSR     CMOVE        ;CMOVE
        BMI     LINE1        ;N: line ends
        PHP
        JSR     JANUS        ;JANUS
        PLP
        BVC     LINE         ;no capture: continue on the line
LINE1   LDX     PIECE        ;RESET: back to the start square
        LDY     SIDE         ;which side?
        BEQ     LINE3
        LDA     BK,X
        STA     SQUARE
LINE2   DEC     MOVEN        ;next direction
        RTS
LINE3   LDA     BOARD,X
        STA     SQUARE
        DEC     MOVEN
        RTS
        .BYTE   $B5,$00,$A2,$13,$A5,$34,$8D,$0C,$3F,$60,$B2 ;not used
;
;----------------------------------------------------------------------
; RESET: SQUARE = square of PIECE, from the list of the side to move
;----------------------------------------------------------------------
;
RESET   LDX     PIECE
        LDY     SIDE
        BEQ     RESET1       ;0: computer
        LDA     BK,X         ;opponent
        STA     SQUARE
        RTS
RESET1  LDA     BOARD,X      ;computer
        STA     SQUARE
        RTS
        .BYTE   $D8,$A2,$3F,$A9,$00,$9D,$90,$23,$CA,$10,$F8,$00,$48,$A5,$B6,$48 ;not used
;
;----------------------------------------------------------------------
; JUMP TABLE to the I/O routines (see the manual, chapter 10)
;----------------------------------------------------------------------
;
#IFDEF TVT6
OUTPUT  JMP     TVTRAM+$2D   ;show the board with the TVT-6 ($17AD)
#ELSE
#IFDEF TTY
OUTPUT  JMP     CRT          ;TTY version: show the board
#ELSE
#IFDEF VT100
OUTPUT  JMP     VTOUT        ;VT100 version: after the move
#ELSE
OUTPUT  JMP     WARM         ;show the position: TVT-6, KIM LED or TTY
#ENDIF
#ENDIF
#ENDIF
#IFDEF VT100
DISPLY  JMP     VTTICK       ;VT100 version: spinner
#ELSE
DISPLY  JMP     LEDDSP       ;light the KIM display with F9-FB
#ENDIF
#IFDEF TTY
GETKEY  JMP     KEYBOA       ;TTY version: key from the TTY
#ELSE
GETKEY  JMP     KGETKY       ;get a key from the KIM keyboard
#ENDIF
SCANDS  JMP     KSCAND       ;light the KIM display (MANUAL)
        .BYTE   $00,$00,$00,$00 ;not used
;
;----------------------------------------------------------------------
; COLD START: initialise Q-Chess (the manual's address 2380)
;----------------------------------------------------------------------
;
#IFDEF TTY
COLD    JMP     CLEAMM       ;TTY version: clear the move list
#ELSE
#IFDEF VT100
COLD    JMP     VTCOLD       ;VT100 version: cold start
#ELSE
COLD    JMP     COLD1
#ENDIF
#ENDIF
        .BYTE   $A5,$DA,$8D,$02,$3F ;not used
;
;----------------------------------------------------------------------
; EPCAP: evaluate an en passant capture as a capture (V set)
;----------------------------------------------------------------------
;
EPCAP   LDA     #$FF         ;remember: en passant possible
        STA     EPFLAG
        JMP     JANUS        ;JANUS
;
;----------------------------------------------------------------------
; EPGEN: the opponent's last move was a pawn two squares forward.
; Put that pawn back on the square it passed, so the computer's pawns
; next to it ($3F18, $3F19) can capture it, then put it back.
;----------------------------------------------------------------------
;
EPGEN   LDX     EPPC         ;the pawn that moved two squares
        LDA     EPSQ         ;to the en passant square
        STA     BOARD,X
        STA     SQUARE
        JSR     MKTAB        ;square table
        LDX     EPPAWN       ;computer's pawn on one side?
        BEQ     EPGEN1
        LDA     SQTAB,X
        STA     PIECE
        LDA     #$7F         ;set V: a capture
        ADC     #$01
        JSR     EPCAP        ;evaluate it
EPGEN1  LDX     EPPAWN+$01   ;computer's pawn on the other side?
        BEQ     EPGEN2
        LDA     SQTAB,X
        STA     PIECE
        LDA     #$7F
        ADC     #$01
        JSR     EPCAP
EPGEN2  LDX     EPPC         ;the pawn back on its square
        LDA     EPPC+$03
        STA     BOARD,X
        JSR     MKTAB
        RTS
;
;----------------------------------------------------------------------
; CLRCNT: clear the counters COUNT-WMAXP of MicroChess ($DE-$EE)
;----------------------------------------------------------------------
;
CLRCNT  LDX     #$10
        LDA     #$00
CLRCN1  STA     COUNT,X
        DEX
        BPL     CLRCN1
        RTS
;
;----------------------------------------------------------------------
; GNMZ: change sides, clear the counters and generate all moves
;----------------------------------------------------------------------
;
GNMZ    LDA     #$FF
        EOR     SIDE
        STA     SIDE
        LDX     #$10
        LDA     #$00
GNMZ1   STA     COUNT,X
        DEX
        BPL     GNMZ1
;
;----------------------------------------------------------------------
; GNM: generate all moves of the side to move ($2D), call JANUS
; for each one. Also does the en passant bookkeeping for STATE F8
;----------------------------------------------------------------------
;
GNM     LDA     #$10
        STA     PIECE
NEWP    LDA     ABORT        ;search aborted?
        BMI     NEWP1
        DEC     PIECE        ;next piece
        BPL     NEWP2
NEWP1   LDA     #$00         ;stop: clear the abort flag
        STA     ABORT
        RTS
NEWP2   LDA     STATE        ;STATE F8: test for check
        CMP     #$F8
        BNE     NEWP5
        LDA     CHKV
        CMP     #$3F
        BPL     NEWP3
        LDX     NCHK
        CPX     #$02
        BMI     NEWP4
        CMP     CHKMAX
        BMI     NEWP4
NEWP3   STA     CHKMAX
NEWP4   LDA     #$00
        STA     CHKV
        STA     NCHK
NEWP5   JSR     RESET        ;RESET: square of the piece
        LDY     PIECE
        LDX     #$08         ;common start: 8 directions
        STX     MOVEN
        CPY     #$08         ;what piece is it?
        BPL     PAWN         ;pawn
        CPY     #$06
        BPL     KNIGHT       ;knight
        CPY     #$04
        BPL     BISHOP       ;bishop
        CPY     #$01
        BEQ     QUEEN        ;queen
        BPL     ROOK         ;rook
KING    JSR     SNGMV        ;the king: one step in 8 directions
        BNE     KING
        BEQ     NEWP
QUEEN   JSR     LINE         ;8 lines
        BNE     QUEEN
        BEQ     NEWP
ROOK    LDX     #$04         ;4 lines
        STX     MOVEN
ROOK1   JSR     LINE
        BNE     ROOK1
        BEQ     NEWP
BISHOP  JSR     LINE         ;lines 8 to 5
        LDA     MOVEN
        CMP     #$04
        BNE     BISHOP
        BEQ     NEWP
KNIGHT  LDX     #$10         ;moves 16 to 9
        STX     MOVEN
KNIGH1  JSR     SNGMV
        LDA     MOVEN
        CMP     #$08
        BNE     KNIGH1
        BEQ     NEWP
PAWN    LDX     SIDE         ;opponent's pawn?
        BEQ     PAWNC
        JMP     PAWNO
PAWNC   LDX     #$06         ;computer's pawn: moves 6 and 5 capture
        STX     MOVEN
PAWNC1  JSR     CMOVE
        BVC     PAWNC2       ;no capture
        BMI     PAWNC2       ;illegal
        JSR     JANUS
PAWNC2  JSR     RESET
        DEC     MOVEN
        LDA     MOVEN
        CMP     #$05
        BEQ     PAWNC1
PAWNF   JSR     CMOVE        ;computer's pawn: forward
        BVS     PAWNF1
        BMI     PAWNF1
        JSR     JANUS
        LDA     SQUARE       ;on the 3rd rank: two squares
        AND     #$F0
        CMP     #$20
        BEQ     PAWNF
PAWNF1  JMP     NEWP
        .BYTE   $4C,$D1      ;not used
PAWNO   LDX     #$08         ;opponent's pawn: moves 8 and 7 capture
        STX     MOVEN
PAWNO1  JSR     CMOVE
        BVC     PAWNO3
        BMI     PAWNO3
        JSR     JANUS
PAWNO3  JSR     RESET
        DEC     MOVEN
        LDA     MOVEN
        CMP     #$07
        BEQ     PAWNO1
        LDX     #$01
        STX     MOVEN
PAWNO2  JSR     CMOVE        ;opponent's pawn: forward
        BVS     PAWNO4
        BMI     PAWNO4
        JSR     PAWN7        ;JANUS, before the last rank counts as a capture
        LDA     SQUARE       ;on the 6th rank: two squares
        AND     #$F0
        CMP     #$50
        BEQ     PAWNO2
PAWNO4  JMP     NEWP
;
;----------------------------------------------------------------------
; PAWN7: the opponent's pawn moves to rank 1 or 2 (seen from the
; computer): count it as a capture (threat of promotion)
;----------------------------------------------------------------------
;
PAWN7   LDA     SQUARE
        CMP     #$19
        BPL     PAWN71
        LDA     #$7F         ;set V
        ADC     #$01
PAWN71  JMP     JANUS
        .BYTE   $4C,$00,$29,$D8,$00,$85,$21,$85,$22,$85 ;not used
;
;----------------------------------------------------------------------
; BINBCD: convert $36 to BCD in $34 (low) and $35 (high)
;----------------------------------------------------------------------
;
BINBCD  SED
        LDY     #$08
        LDA     #$00
        STA     BCDHI
        STA     BCDLO
BINBC1  ASL     BIN
        LDA     BCDLO
        ADC     BCDLO
        STA     BCDLO
        ROL     BCDHI
        DEY
        BNE     BINBC1
        CLD
        RTS
        .BYTE   $00,$00,$3F,$CA,$D0,$E5,$60,$16 ;not used
;
;----------------------------------------------------------------------
; WARM START, main loop: show the display and wait for a key
; (the manual's address 2500, the ST key also comes here)
;----------------------------------------------------------------------
;
#IFDEF VT100
WARM    JMP     VTWARM       ;VT100 version: main loop
#ELSE
WARM    CLD
        LDX     #$FF
#ENDIF
        TXS
        LDX     #$A8         ;move stack starts at $01A8
        STX     SP2
MAINLP  JSR     DISPLY
        JSR     GETKEY
        CMP     OLDKY        ;the same key as before?
        BEQ     MAINLP
        STA     OLDKY
        CMP     #$10         ;AD: new game
        BNE     MAINL1
        JSR     NEWGAM
        LDA     #$AA         ;display AA AA AA
        BNE     SHOW3
MAINL1  CMP     #$11         ;DA: exchange sides
        BNE     MAINL3
        BEQ     MAINL2
        BRK
        .BYTE   $00          ;not used
MAINL2  LDA     #$FF         ;change the colour flag
        EOR     VARS+$01
        STA     VARS+$01
        JSR     REVERS       ;REVERSE the board
        LDA     #$EE         ;display EE EE EE
        BNE     SHOW3
MAINL3  CMP     #$14         ;PC: play
        BNE     SHOW31
        JMP     PLAY
SHOW3   STA     DIS1         ;show A in the three display pairs
        STA     DIS2
        STA     DIS3
        BNE     WARM
SHOW31  JMP     KEYS
        .BYTE   $00,$00      ;not used
;
;----------------------------------------------------------------------
; NEWGAM: set up the board for a new game, computer plays white
;----------------------------------------------------------------------
;
NEWGAM  LDX     #$07
        LDA     #$00
NEWGA1  STA     TOTBCD,X
        STA     GAMEZ,X
        DEX
        BPL     NEWGA1
        LDX     #$1F         ;the pieces from SETW
NEWGA2  LDA     ZPIMG,X
        STA     BOARD,X
        DEX
        BPL     NEWGA2
        STX     OMOVE
        LDX     #$0F         ;the values of the pieces
NEWGA3  LDA     PNTTAB,X
        STA     CVAL,X
        STA     OVAL,X
        DEX
        BPL     NEWGA3
        LDA     #$80         ;pointer to the square table
        STA     TABPTR
        LDA     #$3F
        STA     TABPTR+$01
        JSR     SETCOL       ;colour dependent squares
        LDA     #$00
        STA     ABORT
        LDA     #$3C         ;opening book for white
        STA     BOOKP+$01
        NOP
        LDA     #$22         ;attack table, high byte
        STA     ATPTR+$01
        LDA     #$80         ;pointer to the screen buffer
        STA     SCRPTR
        LDA     #$03
        STA     SCRPTR+$01
        LDA     #$FF         ;computer plays white
        STA     VARS+$01
        LDY     #$08         ;clear the moves in the message lines
        LDA     #$20
NEWGA4  STA     MSG1+$17,Y
        STA     MSG2+$17,Y
        DEY
        BPL     NEWGA4
        LDA     #$00         ;material and phase
        STA     MATER
        STA     CASTL
        STA     ENDGM
        STA     RECPTR
        LDA     #$38
        STA     RECPTR+$01
        LDA     #$F7         ;move number: opening phase
        STA     MOVNO
        LDA     #$2D         ;the dashes in "E2 - E4"
        STA     MSG1+$1C
        STA     MSG2+$1C
        RTS
        .BYTE   $00,$00,$10,$F7,$18,$AD,$B9,$25,$69,$80,$08,$18,$A5,$28,$69,$01 ;not used
        .BYTE   $85,$28,$A5,$29,$69,$00,$85,$29,$A5,$2A,$69,$00,$85,$2A,$AD,$06
        .BYTE   $17,$85,$30,$A9,$FF,$8D,$07,$17,$38,$E5,$30,$18,$65,$31,$85,$31
        .BYTE   $A5,$32,$69,$00,$85,$32,$A5,$33,$69,$00,$85,$33,$00,$18,$28,$18
        .BYTE   $A9,$00,$60,$00,$B7,$10,$03,$4C,$13,$24,$18,$A9,$80,$65,$EB,$65
        .BYTE   $ED,$38,$E5
;
;----------------------------------------------------------------------
; PINS: look along the line from the king to SQUARE in the attack
; table ($2200) for pins and forks (only when STATE <> FF..)
;----------------------------------------------------------------------
;
PINS    CMP     #$FF
        BPL     PINS2
        LDA     #$00
        RTS
PINS2   LDY     SQUARE
        LDA     (ATPTR),Y
        BNE     PINS3
        RTS
PINS3   STA     ATTMP
        AND     #$70
        LDX     PIECE
        CMP     ATBITS,X
        BEQ     PINS4
        AND     #$10
        CMP     ATBITS,X
        BEQ     PINS5
        LDA     ATTMP
        BMI     PINS9
        RTS
        .BYTE   $EA,$EA,$EA  ;not used
PINS4   CMP     #$60
        BEQ     PINS14
PINS5   LDA     ATTMP
        BMI     PINS14
        AND     #$07
        TAX
        LDA     MOVEX+$01,X
        STA     ATDIR
        LDA     BOARD
        NOP
        LDY     SIDE
        BMI     PINS6
        LDA     BK
PINS6   CLC
        NOP
        NOP
        STA     ATSQ
PINS7   CLC
        LDA     ATSQ
        ADC     ATDIR
        STA     ATSQ
        AND     #$88
        BEQ     PINS8
        JMP     SHOW3
PINS8   LDA     ATSQ
        CMP     SQUARE
        BEQ     PINS13
        TAX
        LDA     SQTAB,X
        BMI     PINS7
        NOP
        RTS
        .BYTE   $EA,$EA,$EA  ;not used
PINS9   AND     #$F0
        CMP     ATBITS,X
        BEQ     PINS11
        CPX     #$00
        BEQ     PINS10
        LDA     #$00
        RTS
PINS10  LDA     #$FF
        CLV
        RTS
PINS11  LDA     ATTMP
        AND     #$08
        BEQ     PINS12
        LDA     SIDE
        BNE     PINS14
        RTS
PINS12  LDA     SIDE
        BEQ     PINS14
        LDA     #$00
        RTS
PINS13  NOP
PINS14  LDX     STATE
        LDA     #$FF
        STA     FLAG2F
        STA     CFLAG,X
        LDA     #$00
        RTS
        .BYTE   $00,$00,$00,$00 ;not used
;
;----------------------------------------------------------------------
; PINS1: call PINS, keep the flags
;----------------------------------------------------------------------
;
PINS1   PHP
        JSR     PINS
        PLP
        LDA     #$00
        RTS
        .BYTE   $0A,$26,$FA,$26,$FB,$CA,$D0,$F8,$F0,$D6,$00,$00,$16,$C5,$BE,$30 ;not used
ILLEGL  LDA     #$FF
        CLV
        RTS
        .BYTE   $00,$50,$CA,$10,$EB,$60 ;not used
;
;----------------------------------------------------------------------
; CMOVE: calculate the to square SQUARE from the move table MOVEX
; (MicroChess CMOVE). Flags: N illegal, V capture, C check.
; STATE 0: test with CHKCHK if the king is left in check
;----------------------------------------------------------------------
;
CMOVE   LDA     SQUARE
        LDX     MOVEN
        CLC
        ADC     MOVEX,X      ;move table at $90
        STA     SQUARE
        AND     #$88         ;off the board?
        BNE     ILLEGL
        LDX     SQUARE       ;what is on the square?
        LDA     SQTAB,X
        BMI     CMOVE3       ;nothing
        TAX
        LDA     SIDE         ;which side moves?
        BEQ     CMOVE1
        CPX     #$10         ;own piece: illegal
        BPL     ILLEGL
        BMI     CMOVE2
CMOVE1  CPX     #$10
        BMI     ILLEGL
CMOVE2  LDA     #$7F         ;a capture: set V
        ADC     #$01
        BVS     CMOVE4
CMOVE3  CLV
CMOVE4  LDA     STATE        ;STATE: test for check?
        BMI     CMOVE5
        BEQ     CHKCHK
CMOVE5  LDA     #$00
        RTS
        JMP     PINS1
CHKCHK  PHA                  ;STATE 0: does the move leave the king in check?
        PHP
        STA     NCHK
        STA     CHKMAX
        STA     CHKV
        LDA     PIECE
        CMP     #$08
        BMI     CHKCH1
        JMP     CHKPAW
CHKCH1  LDA     #$F8         ;STATE F8: generate all replies
        STA     STATE
        JSR     MOVE         ;MOVE
        JSR     GNM          ;GNM
        JSR     UMOVE1       ;UMOVE
        LDA     CHKMAX
        CMP     #$18
        BPL     INCHK
        CMP     #$18
        BMI     INCHK1
        LDA     PIECE
        CMP     #$08
        BMI     INCHK1
INCHK   LDA     PIECE        ;king in check
        STA     PINPC
        LDA     #$FF
        STA     FLAG2F
        STA     CFLAG
INCHK1  PLP
        PLA
        STA     STATE
        LDA     #$00
        RTS
        .BYTE   $00          ;not used
CHKPAW  LDA     MOVEN        ;a pawn move: attacked by two pawns?
        CMP     #$01
        BNE     CHKPA1
        LDA     SQUARE
        SEC
        SBC     #$0F
        TAY
        LDA     SQTAB,Y
        BMI     CHKPA1
        CMP     #$08
        BPL     CHKPA1
        TYA
        SEC
        SBC     #$02
        TAY
        LDA     SQTAB,Y
        BMI     CHKPA1
        CMP     #$08
        BPL     CHKPA1
        JMP     INCHK
CHKPA1  PLP
        PLA
        LDA     #$00
        RTS
        .BYTE   $A9,$00,$60,$00,$C9,$04,$F0,$05,$28,$68,$4C,$7B,$27,$4C,$37,$27 ;not used
        .BYTE   $4C,$C0,$26,$60,$BF
        .BYTE   $D8,$A0,$FF,$38,$A5,$D2,$E5,$D0,$85,$D8,$A5,$D3,$E5,$D1,$85,$D9 ;not used: a memory move and a fast tape dump (Hypertape style)
        .BYTE   $18,$A5,$D8,$65,$D4,$85,$D6,$85,$FA,$A5,$D9,$65,$D5,$85,$FB,$85
        .BYTE   $D7,$E6,$D8,$E6,$D9,$38,$A5,$D4,$E5,$D0,$A5,$D5,$E5,$D1,$A2,$00
        .BYTE   $90,$02,$A2,$02,$A1,$D0,$81,$D4,$90,$14,$C6,$D2,$98,$45,$D2,$D0
        .BYTE   $02,$C6,$D3,$C6,$D6,$98,$45,$D6,$D0,$02,$C6,$D7,$B0,$0C,$E6,$D0
        .BYTE   $D0,$02,$E6,$D1,$E6,$D4,$D0,$02,$E6,$D5,$C6,$D8,$D0,$02,$C6,$D9
        .BYTE   $D0,$CC,$4C,$4F,$1C,$FF,$FF,$D8,$A9,$F9,$00,$28,$D0,$28,$00,$01
        .BYTE   $A2,$05,$BD,$EA,$27,$95,$D0,$CA,$10,$F8,$4C,$80,$27,$00,$00,$00
        .BYTE   $A9,$AD,$8D,$EC,$17,$20,$32,$19,$A9,$27,$85,$E1,$A9,$BF,$8D,$43
        .BYTE   $17,$A2,$64,$A9,$16,$20,$61,$01,$A9,$2A,$20,$88,$01,$AD,$F9,$17
        .BYTE   $20,$70,$01,$AD,$F5,$17,$20,$6D,$01,$AD,$F6,$17,$20,$6D,$01,$20
        .BYTE   $EC,$17,$20,$6D,$01,$20,$EA,$19,$AD,$ED,$17,$CD,$F7,$17,$AD,$EE
        .BYTE   $17,$ED,$F8,$17,$90,$E9,$A9,$2F,$20,$88,$01,$AD,$E7,$17,$20,$70
        .BYTE   $01,$AD,$E8,$17,$20,$70,$01,$A2,$02,$A9,$04,$20,$61,$01,$4C,$5C
        .BYTE   $18,$86,$E0,$48,$20,$88,$01,$68,$C6,$E0,$D0,$F7,$60,$20,$4C,$19
        .BYTE   $48,$4A,$4A,$4A,$4A,$20,$7D,$01,$68,$20,$7D,$01,$60,$29,$0F,$C9
        .BYTE   $0A,$18,$30,$02,$69,$07,$69,$30,$A0,$08,$84,$E2,$A0,$02,$84,$E3
        .BYTE   $BE,$BE,$01,$48,$2C,$47,$17,$10,$FB,$B9,$BF,$01,$8D,$44,$17,$A5
        .BYTE   $E1,$49,$80,$8D,$42,$17,$85,$E1,$CA,$D0,$E9,$68,$C6,$E3,$F0,$05
        .BYTE   $30,$07,$4A,$90,$DB,$A0,$00,$F0,$D7,$C6,$E2,$D0,$CF,$60,$02,$C3
        .BYTE   $03,$7E,$F8,$7E,$02,$04,$A9,$00,$A8,$89,$2F,$91,$75,$E3,$CE,$29
        .BYTE   $D8,$18,$A5,$FA,$E5,$FB,$85,$F9,$C6,$F9,$20,$1F,$1F,$20,$6A,$1F
#IFDEF FIX
;
; FIX: bug fixes, see the header
;
FIXCLD  JSR     SETCOL       ;castling squares, the copy of page zero
        JMP     SHOWBD       ;overwrote them
FIXMOV  JSR     MKTAB        ;square table before the player's move
        JMP     MOVE
FIXEP   JSR     EPMOVE       ;the pawn is on the en passant square,
        JMP     MKTAB        ;the square table must know it
#ELSE
        .BYTE   $C5,$F3,$F0,$EC,$85,$F3,$C9,$10,$B0,$E6,$0A,$0A,$0A,$0A,$A2,$04
        .BYTE   $0A,$26
#ENDIF
        .BYTE   $FA,$26,$FB,$CA,$D0,$F8,$F0,$D6,$EF
        .BYTE   $00,$16,$0B,$DF,$59 ;not used
;
;----------------------------------------------------------------------
; JANUS: decide what happens after each move generated by GNM
; (MicroChess JANUS, with more states)
;----------------------------------------------------------------------
;
JANUS   LDX     STATE
        BPL     COUNTS       ;STATE >= 0: count
        CPX     #$F8         ;STATE F8: check test
        BEQ     JANUS1
        JMP     TREENG
JANUS1  BVC     JANUS3
        LDY     SQUARE
        LDA     SQTAB,Y
        TAY
        LDA     CVAL,Y
        CMP     #$06
        BMI     JANUS2
        CLC
        ADC     CHKV
        STA     CHKV
        INC     NCHK
JANUS2  RTS
        .BYTE   $00,$00,$00,$00,$00 ;not used
JANUS3  RTS
COUNTS  LDA     PIECE        ;count mobility and captures for STATE
        BEQ     COUNT1
        CPX     #$08
        BNE     COUNT1
        CMP     KEEPP
        BEQ     JANUS3
COUNT1  INC     COUNT+$01,X
        LDY     MOVNO
        BPL     COUNT2
        CMP     #$01
        BNE     COUNT2
        DEC     COUNT+$01,X
COUNT2  BVC     COUNT5
        NOP
        NOP
        NOP
        NOP
        LDY     SQUARE
        LDA     SQTAB,Y
        NOP
        NOP
        TAY
        LDA     CVAL,Y
        CMP     COUNT+$02,X
        BCC     COUNT3
        STY     COUNT+$04,X
        STA     COUNT+$02,X
COUNT3  CLC
        PHP
        CMP     #$08
        BMI     COUNT4
        LDA     #$08
COUNT4  ADC     COUNT+$03,X
        STA     COUNT+$03,X
        PLP
COUNT5  CPX     #$04
        BEQ     ON4
        BMI     TREE
        RTS
ON4     LDA     COUNT+$06    ;STATE 4: make the move and generate the replies
        STA     CLEV1
        LDA     #$00
        STA     STATE
        LDA     #$40
        STA     FLAG7A
        JSR     MOVE
        JSR     GNMZ
        JMP     ON4B
        .BYTE   $08,$85,$B5,$20,$E3,$23,$20,$91,$31,$4C,$80,$34 ;not used
TREE    PHP
        LDA     CASTL
        CMP     #$C0
        BEQ     TREE1
        SEC
        LDA     SQUARE
        TAY
        SBC     #$08
        BPL     TREE1
        LDA     COLTAB,Y
        ORA     CASTL
        STA     CASTL
TREE1   PLP
        BVC     TREE2
        LDY     SQUARE
        LDA     SQTAB,Y
        TAY
        LDA     #$00
        STA     FLAG2F
        LDA     CVAL,Y
        JMP     TREEN5
        .BYTE   $00,$00      ;not used
TREE2   LDA     FLAG2F
        BMI     TREE4
        LDA     CFLAG+$01,X
        BMI     TREE4
        LDA     VLEV,X
        BPL     TREE3
        LDA     #$00
        STA     VLEV,X
TREE3   RTS
TREE4   LDA     #$00
        STA     FLAG2F
        LDY     #$AC
        JMP     TREEN6
        .BYTE   $00,$00      ;not used
TREENG  BVC     TREEN2       ;STATE < 0: exchanges
        LDY     SQUARE
        LDA     SQTAB,Y
        TAY
        AND     #$0F
        CMP     DEPTHS+$07,X
        BPL     TREEN1
        LDA     CVAL,Y
        CPX     #$FC
        BNE     TREEN5
        CMP     VLEV,X
        BMI     TREEN1
        BEQ     TREEN1
        STA     VLEV,X
        SEC
        LDA     CLEV1,X
        SBC     VLEV,X
        CMP     VLEV1,X
        BMI     TREEN1
        LDA     #$FF
        STA     ABORT
TREEN1  RTS
TREEN2  LDA     FLAG2F
        BMI     TREEN4
        LDA     CFLAG+$01,X
        BMI     TREEN4
        CPX     #$01
        BPL     TREEN4
        LDA     VLEV,X
        BPL     TREEN3
        LDA     #$00
        STA     VLEV,X
TREEN3  RTS
        .BYTE   $00          ;not used
TREEN4  LDA     #$00
        LDY     #$AC
TREEN5  STY     PLEV,X
        STA     CLEV,X
TREEN6  LDY     #$00
        STY     FLAG2F
        CMP     #$40
        BEQ     TREEN7
        DEC     STATE
        JSR     MOVE
        LDA     #$FF
        EOR     SIDE
        STA     SIDE
        JSR     GNM
        JSR     UMOVE
        INC     STATE
        LDX     STATE
        SEC
        LDA     CLEV,X
        SBC     VLEV0,X
        CMP     VLEV,X
        BMI     TREEN9
        BEQ     TREEN9
TREEN7  STA     VLEV,X
        SEC
        LDA     CLEV1,X
        SBC     VLEV,X
        CMP     VLEV1,X
        BPL     TREEN8
        LDA     #$FF
        STA     ABORT
TREEN8  CPX     #$FF
        BPL     TREEN12
        LDA     STATE
TREEN9  BNE     TREEN11
TREEN10 LDA     VLEV0
        CMP     #$40
        BEQ     TREEN11
        STA     FLAG7A
TREEN11 LDA     #$D8
        STA     VLEV0,X
        LDA     #$00
        STA     CFLAG,X
        STA     CLEV,X
        STA     PLEV,X
        RTS
        .BYTE   $00,$00,$00,$00,$00,$00 ;not used
TREEN12 LDA     CLEV
        STA     KEEPV
        LDA     PLEV
        STA     KEEPP
        LDA     VLEV0
        STA     KEEPS
        CLC
        BCC     TREEN10
        BRK
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00 ;not used
ON4B    LDA     #$0C         ;continuation: STATE C and 8
        STA     STATE
        JSR     GNM
        LDA     #$FF
        EOR     SIDE
        STA     SIDE
        LDA     #$08
        STA     STATE
        JSR     GNM
        JSR     UMOVE1
        JMP     EVAL
        .BYTE   $D0,$03,$4C,$46,$2A,$C6,$B5,$20,$C0,$31,$A9,$FF,$45,$2D,$85,$2D ;not used
        .BYTE   $20,$0E,$38,$A9,$00,$85,$06,$4C,$34,$2A,$00,$00,$00,$00,$00
;
;----------------------------------------------------------------------
; COLD START, continued
;----------------------------------------------------------------------
;
COLD1   LDA     #$FF
        STA     MSGSAV
        LDA     #$25         ;ST key (NMI): WARM
        STA     NMIV+1
        LDA     #$1C         ;BRK: the KIM-1 monitor
        STA     IRQV+1
        LDA     #$00
        STA     NMIV
        STA     IRQV
        CLD
        LDX     #$68         ;TVT-6 scan routine to $1780
COLD11  LDA     TVTSCN,X
        STA     TVTRAM,X
        DEX
        BPL     COLD11
        NOP
        JSR     NEWGAM       ;new game
        CLD
        LDX     #$7F         ;page zero from $2070-$20EF
COLD12  LDA     ZPIMG,X
        .BYTE   $9D,$70,$00  ;STA CASSQ,X (absolute)
        DEX
        BPL     COLD12
#IFDEF FIX
        JMP     FIXCLD       ;FIX: set the castling squares again
#ELSE
        JMP     SHOWBD
#ENDIF
        .BYTE   $00          ;not used
;
; TVTSCN: TVT-6 scan routine, copied to $1780 at the cold start
;
TVTSCN
        .BYTE   $EA          ;1780 NOP
        .BYTE   $8D,$8A,$17  ;1781 STA $178A
        .BYTE   $48          ;1784 PHA
        .BYTE   $68          ;1785 PLA
        .BYTE   $D0,$00      ;1786 BNE $1788
        .BYTE   $20,$C0,$A2  ;1788 JSR $A2C0
        .BYTE   $69,$08      ;178B ADC #$08
        .BYTE   $C9,$C0      ;178D CMP #$C0
        .BYTE   $90,$F0      ;178F BCC $1781
        .BYTE   $20,$E0,$17  ;1791 JSR $17E0
        .BYTE   $20,$00,$80  ;1794 JSR $8000
        .BYTE   $AA          ;1797 TAX
        .BYTE   $AD,$89,$17  ;1798 LDA $1789
        .BYTE   $69,$1F      ;179B ADC #$1F
        .BYTE   $8D,$89,$17  ;179D STA $1789
        .BYTE   $8A          ;17A0 TXA
        .BYTE   $D0,$00      ;17A1 BNE $17A3
        .BYTE   $EA          ;17A3 NOP
        .BYTE   $69,$C0      ;17A4 ADC #$C0
        .BYTE   $20,$00,$80  ;17A6 JSR $8000
        .BYTE   $C9,$84      ;17A9 CMP #$84
        .BYTE   $90,$D3      ;17AB BCC $1780
        .BYTE   $AD,$DF,$17  ;17AD LDA $17DF
        .BYTE   $49,$80      ;17B0 EOR #$80
        .BYTE   $30,$05      ;17B2 BMI $17B9
        .BYTE   $8D,$DF,$57  ;17B4 STA $57DF
        .BYTE   $A2,$46      ;17B7 LDX #$46
        .BYTE   $20,$E0,$17  ;17B9 JSR $17E0
        .BYTE   $20,$E0,$17  ;17BC JSR $17E0
        .BYTE   $10,$05      ;17BF BPL $17C6
        .BYTE   $8D,$DF,$57  ;17C1 STA $57DF
        .BYTE   $A2,$47      ;17C4 LDX #$47
        .BYTE   $20,$1E,$80  ;17C6 JSR $801E
        .BYTE   $D8          ;17C9 CLD
        .BYTE   $48          ;17CA PHA
        .BYTE   $68          ;17CB PLA
        .BYTE   $A9,$80      ;17CC LDA #$80
        .BYTE   $8D,$89,$17  ;17CE STA $1789
        .BYTE   $A9,$81      ;17D1 LDA #$81
        .BYTE   $8D,$8A,$17  ;17D3 STA $178A
        .BYTE   $20,$00,$80  ;17D6 JSR $8000
        .BYTE   $18          ;17D9 CLC
        .BYTE   $CA          ;17DA DEX
        .BYTE   $30,$A4      ;17DB BMI $1781
        .BYTE   $10,$ED      ;17DD BPL $17CC
        .BYTE   $00          ;17DF BRK
        .BYTE   $B0,$00      ;17E0 BCS $17E2
        .BYTE   $60          ;17E2 RTS
        .BYTE   $FF,$FF,$FF,$FF,$80,$01 ;not used
        .BYTE   $E3,$98,$B2  ;not used
;
;----------------------------------------------------------------------
; SHOWBD: build the picture in the screen buffer $0180-$03FF (20
; lines of 32 characters), then jump to OUTPUT. Clear the buffer:
;----------------------------------------------------------------------
;
SHOWBD  LDX     #$7F
        TXS
        CLD
        LDA     #$00
        STA     PTR
        LDA     #$01
        STA     PTR+$01
        LDX     #$03
        LDY     #$00
SHOWB1  LDA     #$20
        STA     (PTR),Y
        DEY
        BNE     SHOWB1
        INC     PTR+$01
        DEX
        BMI     SHOWB2
        BNE     SHOWB1
SHOWB2  JMP     BRDSET
        .BYTE   $20,$70,$2F  ;not used
BRDSET  LDA     #$40         ;the board: frame
        STA     STEP
        LDA     #$81
        STA     PTR
        LDA     #$01
        STA     PTR+$01
        LDX     #$09
BRDSE1  LDY     #$00
        LDA     #$2B
        STA     (PTR),Y
        LDY     #$18
BRDSE2  LDA     #$2B
        STA     (PTR),Y
        DEY
        LDA     #$2D
        STA     (PTR),Y
        DEY
        STA     (PTR),Y
        DEY
        BNE     BRDSE2
        JSR     ADDPTR
        DEX
        BMI     BRDSE3
        BNE     BRDSE1
BRDSE3  LDA     #$A0
        STA     PTR
        LDA     #$01
        STA     PTR+$01
        LDX     #$08
        LDA     #$31
        STA     PTR+$02
        LDA     VARS+$01
        BNE     BRDSE4
        LDA     #$38
        STA     PTR+$02
BRDSE4  LDA     #$FF
        STA     TMP2B
BRDSE5  LDY     #$01
        LDA     #$21
        STA     (PTR),Y
        DEY
        LDA     PTR+$02
        STA     (PTR),Y
        INC     PTR+$02
        LDA     VARS+$01
        BNE     BRDSE6
        DEC     PTR+$02
        DEC     PTR+$02
BRDSE6  LDY     #$19
#IFDEF TTY
BRDSE7  LDA     #$20         ;TTY version: no right border
#ELSE
BRDSE7  LDA     #$21
#ENDIF
        STA     (PTR),Y
        DEY
        LDA     TMP2B
        BEQ     BRDSE8
        LDA     #$2E
        STA     (PTR),Y
        DEY
        STA     (PTR),Y
        BPL     BRDSE9
BRDSE8  DEY
BRDSE9  LDA     #$FF
        EOR     TMP2B
        STA     TMP2B
        DEY
        CPY     #$03
        BPL     BRDSE7
        JSR     ADDPTR
        LDA     #$FF
        EOR     TMP2B
        STA     TMP2B
        NOP
        NOP
        DEX
        BMI     BRDSE10
        BNE     BRDSE5
BRDSE10 JMP     BRDLET
ADDPTR  CLC                  ;$28/$29 = $28/$29 + $2C
        LDA     PTR
        ADC     STEP
        STA     PTR
        LDA     PTR+$01
        ADC     #$00
        STA     PTR+$01
        RTS
BRDLET  LDY     #$48         ;the letters under the board
        LDX     #$15
BRDLE1  TYA
        STA     SCREEN+$223,X
        DEY
        DEX
        DEX
        DEX
        BPL     BRDLE1
        LDA     VARS+$01
        BPL     BRDLE3
        LDX     #$15
BRDLE2  INY
        TYA
        STA     SCREEN+$223,X
        DEX
        DEX
        DEX
        BPL     BRDLE2
BRDLE3  LDX     #$3F
BRDLE4  LDA     MSG1,X
        STA     SCREEN+$240,X
        DEX
        BPL     BRDLE4
        JSR     TIMCNV
        JMP     BRDPCS
        .BYTE   $00          ;not used
BRDPCS  LDX     #$1F         ;the pieces on the board
        LDA     #$2B
        STA     PTR+$02
BRDPC1  LDA     #$60
        STA     PTR
        LDA     #$01
        STA     PTR+$01
        LDA     BOARD,X
        CMP     #$CC
        BNE     BRDPC2
        BEQ     BRDPC8
BRDPC2  JSR     SPLIT
BRDPC3  CLC
        LDA     PTR
        ADC     #$40
        STA     PTR
        LDA     PTR+$01
        ADC     #$00
        STA     PTR+$01
        LDY     VARS+$03
        BEQ     BRDPC4
        DEC     VARS+$03
        BPL     BRDPC3
BRDPC4  LDY     #$03
BRDPC5  LDA     VLEV
        BEQ     BRDPC6
        INY
        INY
        INY
        DEC     VLEV
        BPL     BRDPC5
BRDPC6  LDA     PCHAR,X
        CPX     #$10
        BMI     BRDPC7
        LDA     DEPTAB+$20,X
BRDPC7  STA     (PTR),Y
        NOP
        DEY
        LDA     PTR+$02
        STA     (PTR),Y
        NOP
BRDPC8  CPX     #$10
        BNE     BRDPC9
        LDA     #$2D
        STA     PTR+$02
BRDPC9  DEX
        BPL     BRDPC1
        LDA     MSGSAV
        CMP     #$FF
        BNE     TIMSHW
        JSR     HELLO
        JMP     OUTPUT
        .BYTE   $00,$00,$00  ;not used
TIMSHW  LDA     TTIME+$03    ;thinking time on the screen
        JSR     SPLIT
        LDA     VARS+$02
        JSR     HEXASC
        STA     SCREEN+$03F
        LDA     VARS+$03
        JSR     HEXASC
        STA     SCREEN+$03E
        LDA     TTIME+$04
        JSR     SPLIT
        LDA     VARS+$02
        JSR     HEXASC
        STA     SCREEN+$05F
        LDA     VARS+$03
        JSR     HEXASC
        STA     SCREEN+$05E
        LDA     #$4D
        STA     SCREEN+$03C
        STA     SCREEN+$0DB
        LDA     #$53
        STA     SCREEN+$05C
        STA     SCREEN+$0FB
        NOP
        LDX     #$04
TIMSH1  LDA     TIMTXT+$0A,X
        STA     SCREEN+$19B,X
        LDA     TIMTXT+$05,X
        STA     SCREEN+$01B,X
        STA     SCREEN+$0BB,X
        LDA     TIMTXT,X
        STA     SCREEN+$09B,X
        DEX
        BPL     TIMSH1
        JSR     TOTTIM
        INC     MOVBCD+$02
        LDA     MOVBCD+$02
        CMP     #$0A
        BNE     TIMSH2
        LDA     #$00
        STA     MOVBCD+$02
        INC     MOVBCD+$01
        LDA     MOVBCD+$01
        CMP     #$0A
        BNE     TIMSH2
        LDA     #$00
        STA     MOVBCD+$01
        INC     MOVBCD
TIMSH2  LDA     MOVBCD+$02
        JSR     HEXASC
        STA     SCREEN+$1BE
        LDA     MOVBCD+$01
        JSR     HEXASC
        STA     SCREEN+$1BD
        LDA     MOVBCD
        BEQ     TIMSH3
        JSR     HEXASC
        STA     SCREEN+$1BC
TIMSH3  JSR     REMARK
        JMP     OUTPUT
        .BYTE   $C9,$FF,$D0,$20,$9D,$E8,$03,$CA,$10,$F7,$4C ;not used
;
;----------------------------------------------------------------------
; MKTAB: build the square table SQTAB ($3F80): for each square the
; piece on it ($00-$1F) or $9F empty
;----------------------------------------------------------------------
;
MKTAB   LDX     #$7F
MKTAB1  LDA     #$9F
        STA     SQTAB,X
        DEX
        BPL     MKTAB1
        LDX     #$1F
MKTAB2  LDA     BOARD,X
        CMP     #$CC
        BEQ     MKTAB3
        TAY
        TXA
        STA     SQTAB,Y
MKTAB3  DEX
        BPL     MKTAB2
        LDA     #$03
        STA     SQTAB+$7F
        RTS
        .BYTE   $00,$00,$00,$00,$A2,$1F,$B5,$50,$9D,$D0,$20,$CA,$10,$F8,$00,$A2 ;not used
        .BYTE   $1F,$BD,$D0,$20,$95,$50,$CA,$10,$F8,$A9,$FF,$85,$4B,$A9,$FF,$85
        .BYTE   $4B,$A9,$C0,$85,$04,$00,$00,$00
;
;----------------------------------------------------------------------
; SAVMOV: before the computer's move: save phase data, clear the
; move in the message line
;----------------------------------------------------------------------
;
SAVMOV  LDA     MOVNO
        STA     RAMIMG
        LDA     ENDGM
        STA     RAMIMG+$01
        LDA     MATER
        STA     RAMIMG+$02
        LDX     #$08
        LDA     #$20
SAVMO1  STA     MSG2+$17,X
        DEX
        BPL     SAVMO1
        LDA     #$2D
        STA     MSG2+$1A
        STA     MSG2+$1C
        NOP
        NOP
        LDX     DIS1
        LDA     PCHAR,X
        STA     MSG2+$17
        RTS
        .BYTE   $00,$00,$00,$00,$28,$E1,$E2,$E4,$60,$B1,$02,$E9,$30,$11,$09,$78 ;not used
        .BYTE   $E3,$2B,$20,$69
;
;----------------------------------------------------------------------
; PROMO: the computer's pawn reaches the last rank: it becomes a
; captured officer (Queen first, then Rook ...). No officer captured:
; no promotion possible
;----------------------------------------------------------------------
;
PROMO   LDY     SQUARE
        LDA     SQTAB,Y
        STA     TMP2B
        LDA     DIS3
        AND     #$F0
        CMP     #$70
        BEQ     PROMO1
        RTS
PROMO1  LDA     DIS1
        AND     #$F8
        CMP     #$08
        BEQ     PROMO2
        RTS
PROMO2  LDX     #$01
        LDY     #$06
PROMO3  LDA     BOARD,X
        CMP     #$CC
        BEQ     PROMO4
        INX
        DEY
        BPL     PROMO3
        JMP     WARM
PROMO4  LDY     DIS1
        STX     DIS1
        LDA     #$CC
        STA     BOARD,Y
        LDA     DIS2
        STA     BOARD,X
        STX     PIECE
        RTS
        .BYTE   $A5,$22,$91,$BA,$C8,$A5 ;not used
;
;----------------------------------------------------------------------
; EPSET: after the opponent's move: a pawn two squares forward
; sets the en passant square $4D, and the opponent's pawns get their
; values by rank
;----------------------------------------------------------------------
;
EPSET   LDA     EPPC
        ORA     #$07
        CMP     #$1F
        BEQ     EPSET1
        RTS
EPSET1  LDA     FROM
        CMP     #$38
        BPL     EPSET3
        CMP     #$28
        BPL     EPSET2
        LDX     EPPC
        LDA     #$09
        STA     OVAL,X
        RTS
EPSET2  LDX     EPPC
        LDA     #$06
        STA     OVAL,X
        RTS
EPSET3  CMP     #$58
        BPL     EPSET4
        RTS
        .BYTE   $EA,$EA      ;not used
EPSET4  LDA     SQUARE
        CMP     #$48
        BMI     EPSET5
        RTS
EPSET5  NOP
        NOP
        STA     EPPC+$01
        STA     EPPC+$02
        DEC     EPPC+$01
        INC     EPPC+$02
        LDA     EPPC+$01
        JSR     ISPAWN
        STX     EPPAWN
        LDA     EPPC+$02
        JSR     ISPAWN
        STX     EPPAWN+$01
        RTS
        .BYTE   $00,$00,$00  ;not used
;
;----------------------------------------------------------------------
; ISPAWN: X = square A if a computer's pawn is on it, else 0
;----------------------------------------------------------------------
;
ISPAWN  TAX
        AND     #$88
        BEQ     ISPAW1
        LDX     #$00
        RTS
ISPAW1  LDA     SQTAB,X
        AND     #$F8
        CMP     #$08
        BEQ     ISPAW2
        LDX     #$00
        RTS
ISPAW2  LDA     SQUARE
        STA     EPPC+$03
        CLC
        ADC     #$10
        STA     EPSQ
        RTS
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00,$00 ;not used
;
;----------------------------------------------------------------------
; EPMOVE: the computer captures en passant: put the opponent's pawn
; on the en passant square
;----------------------------------------------------------------------
;
EPMOVE  LDA     EPSQ
        BEQ     EPMOV1
        CMP     SQUARE
        BNE     EPMOV1
        LDA     PIECE
        AND     #$F8
        CMP     #$08
        BNE     EPMOV1
        LDX     EPPC
        LDA     EPSQ
        STA     BOARD,X
EPMOV1  LDA     #$00
        STA     EPSQ
        RTS
        .BYTE   $00,$00      ;not used
;
;----------------------------------------------------------------------
; PAWNV: the computer's pawn advances: its value goes up
;----------------------------------------------------------------------
;
PAWNV   LDA     PIECE
        TAX
        ORA     #$07
        CMP     #$0F
        BEQ     PAWNV1
        RTS
PAWNV1  LDA     SQUARE
        CMP     #$49
        BPL     PAWNV2
        RTS
PAWNV2  CMP     #$59
        BPL     PAWNV3
        LDA     #$06
        STA     CVAL,X
        RTS
PAWNV3  LDA     #$09
        STA     CVAL,X
        RTS
        .BYTE   $00,$D8,$A2,$13,$BD,$00,$3F,$9D,$00,$60,$CA,$10,$F7 ;not used
;
;----------------------------------------------------------------------
; TIMCNV: thinking time in minutes ($3F0C) and seconds ($3F0D)
;----------------------------------------------------------------------
;
TIMCNV  LDA     TTIME
        STA     TTIME+$03
        LDA     TTIME+$01
        LSR     A
        LSR     A
        CMP     #$60
        BMI     TIMCN1
        SEC
        SBC     #$60
        INC     TTIME+$03
TIMCN1  STA     BIN
        JSR     BINBCD
        LDA     BCDLO
        STA     TTIME+$04
        LDA     TTIME+$03
        STA     BIN
        JSR     BINBCD
        LDA     BCDLO
        STA     TTIME+$03
        RTS
        .BYTE   $B2,$C8,$A5,$B1,$91,$BA,$C8 ;not used
;
;----------------------------------------------------------------------
; PFILES: which files have pawns, for both sides ($3F48-$3F5F)
;----------------------------------------------------------------------
;
PFILES  LDA     #$00
        LDX     #$17
PFILE1  STA     PFILE,X
        DEX
        BPL     PFILE1
        LDX     #$07
PFILE2  LDA     BOARD+$08,X
        BMI     PFILE3
        AND     #$0F
        TAY
        LDA     #$01
        STA     PFILE+$08,Y
        STA     PFILE,Y
PFILE3  DEX
        BPL     PFILE2
        LDX     #$07
PFILE4  LDA     BK+$08,X
        BMI     PFILE5
        AND     #$0F
        TAY
        LDA     #$01
        STA     PFILE+$10,Y
        STA     PFILE,Y
PFILE5  DEX
        BPL     PFILE4
        RTS
        .BYTE   $91,$BA,$60,$09,$3C,$49,$B3,$01,$16,$AD ;not used
;
;----------------------------------------------------------------------
; PLAY: the PC key, the computer makes its move
;----------------------------------------------------------------------
;
PLAY    NOP
        NOP
        NOP
        LDA     #$00         ;move record pointer $6000
        STA     RECPTR
        LDA     #$60
        STA     RECPTR+$01
        LDA     #$FF         ;start the timer
        STA     T1024
        LDX     #$2F         ;clear the search data
        LDA     #$00
PLAY1   STA     VLEV1,X
        STA     RAMIMG,X
        DEX
        BPL     PLAY1
        LDX     #$08
        LDA     #$D8
PLAY2   STA     LEVTAB,X
        DEX
        BPL     PLAY2
        JSR     MKTAB        ;square table
        INC     MOVNO        ;next move number
        LDA     BOOKP        ;still in the opening book?
        CMP     #$FF
        BEQ     THINK
        JMP     BOOK
        .BYTE   $00          ;not used
THINK   LDX     #$0C
        STX     DIS2         ;best value so far
        JSR     PFILES       ;pawns on the files
        LDX     #$04
        STX     STATE
        JSR     EPSET        ;en passant square
        NOP
        NOP
        NOP
        JSR     CLRCNT       ;clear the counters
        LDA     EPSQ         ;en passant possible?
        BEQ     THINK1
        JSR     EPGEN
THINK1  JSR     GNM          ;generate and evaluate all moves
        LDX     DIS2         ;a move found?
        CPX     #$0F
        BCS     MAKMOV
        LDX     #$08         ;no: I RESIGN
THINK2  LDA     RESIGN,X
        STA     MSG2+$17,X
        DEX
        BPL     THINK2
        LDA     #$FF
        STA     DIS3
        STA     DIS2
        STA     DIS1
        JMP     SHOWBD
MAKMOV  LDX     DIS1         ;make the best move
        LDA     BOARD,X
        STA     DIS2
        STX     PIECE
        LDA     DIS3
        STA     SQUARE
MAKMV2  JSR     PROMO        ;make move FB (piece) to F9 (square)
#IFDEF FIX
        JSR     FIXEP        ;FIX: square table after en passant
#ELSE
        JSR     EPMOVE
#ENDIF
        JSR     PAWNV
        NOP
        JSR     MOVE         ;MOVE
        LDA     ENDGM        ;count the material
        BMI     MAKMV1
        LDY     TMP2B
        BMI     MAKMV1
        LDA     CVAL,Y
        CLC
        ADC     MATER
        STA     MATER
        CMP     #$45
        BMI     MAKMV1
        LDA     #$FF         ;endgame
        STA     ENDGM
        LDA     #$C0
        STA     CASTL
MAKMV1  JSR     SAVMOV
        JSR     CASTLE
        JMP     SHOWBD
        .BYTE   $00,$00,$00,$2D,$8D,$5A,$20,$8D,$5C,$20,$EA,$EA,$A6,$FB,$BD,$F0 ;not used
        .BYTE   $20,$8D,$57,$20
;
;----------------------------------------------------------------------
; CASTLE: the computer's rook move is castling: move the king too
;----------------------------------------------------------------------
;
CASTLE  LDA     #$FF
        CMP     CASTL
        BPL     CASTL9
        LDX     PIECE
        BNE     CASTL1
        LDA     #$C0
        STA     CASTL
        BMI     CASTL9
CASTL1  LDA     SQUARE
        CPX     #$02
        BNE     CASTL4
        CMP     CASSQ
        BNE     CASTL2
        LDA     CASTL
        AND     #$01
        BNE     CASTL3
CASTL2  LDA     CASTL
        ORA     #$40
        CLC
        BCC     CASTL8
CASTL3  LDA     CASSQ+$02
        STA     BOARD
        LDA     #$30
        STA     MSG2+$1A
        STA     MSG2+$1E
        LDA     #$0F
        STA     DIS3
        BPL     CASTL7
CASTL4  CPX     #$03
        BNE     CASTL8
        CMP     CASSQ+$01
        BNE     CASTL5
        LDA     CASTL
        AND     #$02
        BNE     CASTL6
CASTL5  LDA     CASTL
        ORA     #$80
        CLC
        BCC     CASTL8
CASTL6  LDA     CASSQ+$03
        STA     BOARD
        LDA     #$30
        STA     MSG2+$19
        STA     MSG2+$1B
        STA     MSG2+$1D
        LDA     #$00
        STA     DIS3
CASTL7  LDA     #$F0
        STA     DIS2
        LDA     #$00
        STA     DIS1
        LDA     #$20
        STA     MSG2+$17
        LDA     #$C0
        STA     CASTL
        RTS
        .BYTE   $00,$00      ;not used
CASTL8  LDA     CASTL
        AND     #$C0
        STA     CASTL
CASTL9  NOP
        LDA     DIS3
        JSR     SQDSP
        STA     DIS3
        LDA     MSG2+$19
        STA     MSG2+$1E
        LDA     MSG2+$1A
        STA     MSG2+$1F
        LDA     DIS2
        JSR     SQDSP
        STA     DIS2
        RTS
        .BYTE   $00,$85,$FA,$A9,$25,$85,$FB,$60,$6C,$2B,$00,$00 ;not used
;
;----------------------------------------------------------------------
; SQDSP: convert square A to display code and to text in MSG2
;----------------------------------------------------------------------
;
SQDSP   JSR     SPLIT
        LDA     VARS+$01
        BEQ     SQDSP1
        JMP     SQDSP2
SQDSP1  JMP     SQDSP3
        .BYTE   $00,$00,$00,$00 ;not used
SQDSP2  LDA     VARS+$03
        CLC
        ADC     #$01
        STA     VARS+$03
        ADC     #$30
        STA     MSG2+$1A
        SEC
        LDA     #$48
        SBC     VLEV
        STA     MSG2+$19
        LDX     VLEV
        NOP
        LDA     FILTAB,X
        ORA     VARS+$03
        RTS
SQDSP3  LDA     #$08
        SEC
        SBC     VARS+$03
        STA     VARS+$03
        CLC
        ADC     #$30
        STA     MSG2+$1A
        LDA     VLEV
        TAX
        ADC     #$41
        STA     MSG2+$19
        LDA     FILTAB+$11,X
        ORA     VARS+$03
        RTS
;
;----------------------------------------------------------------------
; SQINP: convert display code A to square, text in MSG1
;----------------------------------------------------------------------
;
SQINP   JSR     SPLIT
        LDA     VARS+$01
        BEQ     SQINP1
        JMP     SQINP2
SQINP1  JMP     SQINP3
        .BYTE   $00,$00      ;not used
SQINP2  LDA     VARS+$04
        SEC
        SBC     #$10
        STA     VARS+$04
        CLC
        LDA     VLEV
        ADC     #$30
        STA     MSG1+$1A
        LDX     VARS+$03
        SEC
        LDA     #$48
        SBC     FILTAB,X
        STA     MSG1+$19
        LDA     FILTAB,X
        ORA     VARS+$04
        RTS
SQINP3  LDA     #$80
        SEC
        SBC     VARS+$04
        STA     VARS+$04
        CLC
        LDA     VLEV
        ADC     #$30
        STA     MSG1+$1A
        LDX     VARS+$03
        CLC
        LDA     FILTAB+$10,X
        ADC     #$41
        STA     MSG1+$19
        LDA     FILTAB+$10,X
        ORA     VARS+$04
        RTS
        .BYTE   $00,$00,$00  ;not used
;
;----------------------------------------------------------------------
; UMOVE: change sides, then unmake the last move (UMOVE1)
;----------------------------------------------------------------------
;
UMOVE   LDA     #$FF
        EOR     SIDE
        STA     SIDE
UMOVE1  TSX
        STX     SP1
        LDX     SP2
        TXS
        PLA
        STA     MOVEN
        PLA
        TAX
        AND     #$0F
        STA     PIECE
        PLA
        STA     BOARD,X
        TAY
        TXA
        STA     SQTAB,Y
        PLA
        TAX
        PLA
        STA     SQUARE
        STA     BOARD,X
        TAY
        TXA
        BPL     UMOVE3
        LDA     #$9F
UMOVE3  STA     SQTAB,Y
        TSX
        STX     SP2
        LDX     SP1
        JMP     UMOVE2
;
;----------------------------------------------------------------------
; MOVE: make the move PIECE to SQUARE, save it on the move stack
; (MicroChess MOVE), count the moves and the time
;----------------------------------------------------------------------
;
MOVE    TSX
        STX     SP1
        LDX     SP2
        TXS
        LDA     SQUARE
        PHA
        TAY
        LDA     SQTAB,Y
        PHA
        TAX
        LDA     #$CC
        STA     BOARD,X
        LDA     PIECE
        LDX     SIDE
        BPL     MOVE1
        ORA     #$10
MOVE1   STA     SQTAB,Y
        TAX
        LDA     BOARD,X
        STY     BOARD,X
        PHA
        TAY
        LDA     #$9F
        STA     SQTAB,Y
        TXA
        PHA
        LDA     MOVEN
        PHA
        TSX
        STX     SP2
        LDX     SP1
        TXS
        INC     PTR
        BNE     MOVE2
        INC     PTR+$01
        BNE     MOVE2
        INC     PTR+$02
MOVE2   LDA     TIMRD
        STA     TIMLO
        LDA     #$FF
        STA     T1024
        SEC
        SBC     TIMLO
        CLC
        ADC     TIME
        STA     TIME
        LDA     TIME+$01
        ADC     #$00
        STA     TIME+$01
        LDA     TIME+$02
        ADC     #$00
        STA     TIME+$02
        SEC
        LDA     #$88
        LDX     SIDE
        BMI     MOVE3
        SBC     BOARD
        STA     ATPTR
        RTS
MOVE3   SBC     BK
        STA     ATPTR
        RTS
        .BYTE   $01,$23,$D0,$FB,$60,$00,$20,$21,$23,$D0,$FB,$60,$00,$A2,$04,$86 ;not used
        .BYTE   $B6,$20,$21,$23,$D0,$FB,$60,$00,$20,$21,$23,$A5,$B6,$C9,$04,$D0
        .BYTE   $F7,$60,$00,$A2,$10,$86,$B6,$20,$01,$23,$A5,$B6,$C9,$08,$D0,$F7
        .BYTE   $60,$00
UMOVE2  TXS
        SEC
        LDA     #$88
        LDX     SIDE
        BMI     UMOVE4
        SBC     BK
        STA     ATPTR
        RTS
UMOVE4  SBC     BOARD
        STA     ATPTR
        RTS
        .BYTE   $B6,$A5,$B6,$C9,$07,$F0,$EB,$A2,$01,$86,$B6,$20,$CA,$26,$70,$0D ;not used
        .BYTE   $30,$0B,$20,$00,$29,$A5,$B1,$29,$F0,$C9,$50,$F0,$EE,$60,$00,$21
        .BYTE   $00,$00,$A9,$FF,$45,$2D,$85,$2D,$A2,$10,$00,$00,$85,$2F,$A9,$AA
        .BYTE   $95,$1F,$A9,$00,$95,$17,$C9,$40,$D0,$03,$4C,$46,$2A,$C6,$B5,$20
        .BYTE   $C0,$31,$A9,$FF,$45,$2D,$85,$2D,$20,$0E,$32,$A9,$00,$85,$AD,$0C
        .BYTE   $3F,$20,$00,$33,$AD,$02,$21,$20,$F5,$32,$8D,$BF,$01,$AD,$03,$21
        .BYTE   $20,$F5,$32,$8D,$BE,$01,$AD,$0D,$3F,$20,$00,$33,$AD,$02,$21,$20
        .BYTE   $F5,$32,$8D,$DF,$01,$AD,$03,$21,$20,$F5,$32,$8D,$DE,$01,$4C,$70
        .BYTE   $23,$00,$00
;
;----------------------------------------------------------------------
; HEXASC: A (0-F) to ASCII
;----------------------------------------------------------------------
;
HEXASC  CLC
        ADC     #$30
        CMP     #$3A
        BMI     HEXAS1
        ADC     #$06
HEXAS1  RTS
        .BYTE   $00          ;not used
;
;----------------------------------------------------------------------
; SPLIT: A to nibbles: $2102 and $0F low, $2103 high, $2104 low*16
;----------------------------------------------------------------------
;
SPLIT   STA     VARS+$02
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        STA     VARS+$03
        LDA     VARS+$02
        ASL     A
        ASL     A
        ASL     A
        ASL     A
        STA     VARS+$04
        LDA     VARS+$02
        AND     #$0F
        STA     VLEV
        STA     VARS+$02
        RTS
        .BYTE   $00          ;not used
;
;----------------------------------------------------------------------
; REVERS: exchange the sides on the board (the DA key)
;----------------------------------------------------------------------
;
REVERS  LDX     #$0F
REVER1  SEC
        LDY     BK,X
        LDA     #$77
        SBC     BOARD,X
        STA     BK,X
        STY     BOARD,X
        SEC
        LDA     #$77
        SBC     BOARD,X
        STA     BOARD,X
        DEX
        BPL     REVER1
        JSR     SETCOL
        LDA     #$3D
        STA     BOOKP+$01
        RTS
        .BYTE   $00          ;not used
;
;----------------------------------------------------------------------
; SETCOL: squares that depend on the colour of the computer
;----------------------------------------------------------------------
;
SETCOL  LDX     #$07
        LDA     VARS+$01
        BEQ     SETCO3
SETCO1  LDA     COLWH,X
        STA     COLTAB,X
        DEX
        BPL     SETCO1
        LDX     #$03
SETCO2  LDA     CASWH,X
        .BYTE   $9D,$70,$00  ;STA CASSQ,X (absolute)
        DEX
        BPL     SETCO2
        RTS
SETCO3  LDA     COLBL,X
        STA     COLTAB,X
        DEX
        BPL     SETCO3
        LDX     #$03
SETCO4  LDA     CASBL,X
        .BYTE   $9D,$70,$00  ;STA CASSQ,X (absolute)
        DEX
        BPL     SETCO4
        RTS
        .BYTE   $00          ;not used
;
;----------------------------------------------------------------------
; KEYS: the other keys: + (move) and 0-F (enter a square)
;----------------------------------------------------------------------
;
KEYS    CMP     #$12
        BNE     KEYS2
#IFDEF FIX
        JSR     FIXMOV       ;FIX: square table before the move
#ELSE
        JSR     MOVE
#ENDIF
        LDA     PIECE
        AND     #$0F
        TAX
        LDA     PCHAR,X
        STA     MSG1+$17
        JMP     KEYS1
        .BYTE   $00          ;not used
KEYS2   CMP     #$10
        BCS     FINDP3
        JSR     KEYIN
FINDPC  LDX     #$1F         ;which piece is on the from square?
FINDP1  LDA     BOARD,X
        CMP     FROM
        BEQ     FINDP2
        DEX
        BPL     FINDP1
FINDP2  STX     DIS1
        STX     PIECE
FINDP3  JMP     WARM
KEYS1   LDA     PIECE
        STA     EPPC
        JMP     FINDPC
        .BYTE   $00,$37,$20,$4C,$8F,$33,$A0,$21 ;not used
;
;----------------------------------------------------------------------
; KEYIN: shift key A into the display F9-FA
;----------------------------------------------------------------------
;
KEYIN   LDX     #$04
KEYIN1  ASL     DIS3
        ROL     DIS2
        DEX
        BNE     KEYIN1
        ORA     DIS3
        STA     DIS3
;
;----------------------------------------------------------------------
; CONVIN: convert F9 (to) and FA (from) into squares $B1 and $03
;----------------------------------------------------------------------
;
CONVIN  JSR     SQINP
        STA     SQUARE
        LDA     MSG1+$19
        STA     MSG1+$1E
        LDA     MSG1+$1A
        STA     MSG1+$1F
        LDA     DIS2
        JSR     SQINP
        STA     FROM
        RTS
        .BYTE   $A7          ;not used
;
;----------------------------------------------------------------------
; KMOVE: the king moves while castling is possible: -2
;----------------------------------------------------------------------
;
KMOVE   LDX     PIECE
        BNE     KMOVE1
        LDA     CASTL
        CMP     #$C0
        BEQ     KMOVE1
        DEC     VALUE
        DEC     VALUE
        LDA     #$FE
        STA     ESAVE
KMOVE1  RTS
        .BYTE   $A7,$86,$37,$68,$94,$03,$D6,$92,$FB,$05,$12,$13,$D3,$82,$93,$20 ;not used
        .BYTE   $84,$03,$BB,$13,$00,$A9,$00,$8D,$10,$34,$A9,$80,$8D,$11,$34,$A2
        .BYTE   $1F,$BD,$00,$A0,$9D,$00,$A0,$CA,$10,$F7,$18,$A9,$20,$6D,$10,$34
        .BYTE   $8D,$10,$34,$A9,$00,$6D,$11,$34,$8D,$11,$34,$C9,$A0,$30,$E0,$4C
        .BYTE   $C9,$2A,$9F,$08,$A5,$04,$C9,$C0,$10,$0F,$38,$A5
;
;----------------------------------------------------------------------
; STRAT: value of the move (MicroChess STRATGY)
;----------------------------------------------------------------------
;
STRAT   CLC
        LDA     #$80
        ADC     COUNT+$09
        ADC     COUNT+$0B
        SEC
        SBC     COUNT+$0D
        SBC     COUNT+$0F
        BCS     STRAT1
        LDA     #$00
STRAT1  LSR     A
        CLC
        ADC     #$40
        NOP
        NOP
        NOP
        NOP
        SEC
        NOP
        NOP
        NOP
        NOP
        BCS     STRAT2
        LDA     #$00
STRAT2  LSR     A
        CLC
        ADC     #$40
        ADC     CLEV1
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP
        SEC
        SBC     VLEV
        NOP
        NOP
        STA     VALUE
        STA     VALOLD
        LDA     EPFLAG
        BEQ     STRAT3
        CLC
        LDA     #$05
        ADC     VALUE
        STA     VALUE
STRAT3  LDA     #$00
        STA     EPFLAG
        RTS
        .BYTE   $21          ;not used
;
;----------------------------------------------------------------------
; EVAL: evaluate by game phase: opening, middle game or endgame
;----------------------------------------------------------------------
;
EVAL    LDA     MOVNO
        BPL     EVAL1
        JMP     EVALOP
EVAL1   LDA     ENDGM
        BPL     EVAL2
        JMP     EVALEN
EVAL2   LDA     ENDGM
        BPL     EVAL3
        JMP     EVALX
EVAL3   JMP     EVALMD
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00 ;not used
EVALOP  JSR     STRAT        ;opening
        JSR     OPEXTR
        JSR     FIANCH
        JSR     KMOVE
        JMP     RIM
        .BYTE   $00          ;not used
EVALEN  JSR     MATEN        ;endgame
        JSR     STRAT
        JSR     PAWNEN
        JMP     CENTRE
        .BYTE   $00,$00,$00,$00 ;not used
EVALX   JMP     EVALMD
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ;not used
EVALMD  JSR     STRAT        ;middle game
        JSR     KMOVE
        JSR     OPENF
        JSR     FIANCH
        JMP     CENTRE
;
;----------------------------------------------------------------------
; PAWNEN: endgame: bonus for an advanced pawn
;----------------------------------------------------------------------
;
PAWNEN  LDA     VALUE
        STA     ESAVE+$08
        LDX     PIECE
        CPX     #$08
        BMI     PAWNE1
        CLC
        ADC     #$02
        LDX     SQUARE
        CPX     #$48
        BMI     PAWNE1
        CLC
        ADC     #$02
        LDX     SQUARE
        CPX     #$68
        BMI     PAWNE1
        CLC
        ADC     #$08
PAWNE1  STA     VALUE
        SEC
        SBC     ESAVE+$08
        STA     ESAVE+$08
        RTS
        .BYTE   $80,$00,$A9,$80,$65,$E7,$65,$E9,$38,$E5 ;not used
;
;----------------------------------------------------------------------
; MATEN: +$28 to VLEV when FLAG7A = $40 (set by ON4)
; and COUNT+$0A is not $40
;----------------------------------------------------------------------
;
MATEN   LDA     FLAG7A
        CMP     #$40
        BEQ     MATEN1
        RTS
MATEN1  LDA     COUNT+$0A
        CMP     #$40
        BNE     MATEN2
        RTS
MATEN2  CLC
        LDA     VLEV
        ADC     #$28
        STA     VLEV
        RTS
        .BYTE   $A9,$00,$4A,$18,$69,$40,$65,$18,$EA,$EA,$EA,$EA,$EA,$EA,$38,$E5 ;not used
        .BYTE   $0F,$EA,$EA,$85,$B8,$85,$BF,$4C,$6D,$34,$38,$00,$80,$00,$00,$00
        .BYTE   $00
;
;----------------------------------------------------------------------
; OPEXTR: pieces $0E/$0F +1 (+1 more to $33/$34); with MOVNO
; negative (the opening): queen beyond rank 1 -4, a knight that
; leaves its first rank +2
;----------------------------------------------------------------------
;
OPEXTR  LDA     VALUE
        LDX     PIECE
        CPX     #$0E
        BMI     OPEXT2
        CLC
        ADC     #$01
        LDX     SQUARE
        CPX     #$33
        BEQ     OPEXT1
        CPX     #$34
        BNE     OPEXT2
OPEXT1  CLC
        ADC     #$01
OPEXT2  NOP
        NOP
        NOP
        NOP
        STA     VALUE
        NOP
        NOP
        LDA     MOVNO
        BPL     OPEXT4
        LDX     PIECE
        CPX     #$01
        BNE     OPEXT3
        LDA     SQUARE
        CMP     #$18
        BMI     OPEXT3
        SEC
        LDA     VALUE
        SBC     #$04
        STA     VALUE
OPEXT3  CPX     #$06
        BMI     OPEXT4
        LDA     BOARD,X
        CMP     #$08
        BPL     OPEXT4
        CLC
        LDA     VALUE
        ADC     #$02
        STA     VALUE
OPEXT4  LDA     VALUE
        SEC
        SBC     VALOLD
        STA     ESAVE+$07
        RTS
;
;----------------------------------------------------------------------
; BEST: is this the best move so far? Save it in FA (value), FB
; (piece) and F9 (square)
;----------------------------------------------------------------------
;
BEST    LDX     COUNT+$0E
        CPX     #$40
        BNE     BEST1
        LDA     #$0C
        STA     VALUE
BEST1   LDX     #$04
        STX     STATE
        SEC
        LDA     CLEV1
        SBC     VLEV
        CMP     VLEV1
        BMI     BEST4
        BEQ     BEST2
        STA     VLEV1
        NOP
        NOP
        NOP
        NOP
        NOP
        LDA     VALUE
        BNE     BEST3
#IFDEF FIX
        RTS                  ;FIX: value 0, not the best move
#ELSE
        .BYTE   $6B          ;BUG: value 0 runs into these bytes
#ENDIF
        .BYTE   $80,$11,$02,$CB,$32,$17
BEST2   LDA     VALUE
        CMP     DIS2
        BCC     BEST4
        BEQ     BEST4
BEST3   STA     DIS2
        LDA     PIECE
        STA     DIS1
        LDA     SQUARE
        STA     DIS3
BEST4   RTS
;
;----------------------------------------------------------------------
; CLRLVL: clear the values of the search
;----------------------------------------------------------------------
;
CLRLVL  LDA     #$D8
        STA     VLEV
        LDA     #$00
        STA     KEEPV
        STA     KEEPP
        STA     KEEPS
        RTS
        .BYTE   $24,$85,$25,$60,$26,$85,$27,$60 ;not used
;
;----------------------------------------------------------------------
; CASTEV: a rook move that is castling: +4
;----------------------------------------------------------------------
;
CASTEV  LDA     CASTL
        STA     ESAVE+$01
        LDA     VALUE
        STA     ESAVE+$03
        LDA     #$FF
        CMP     CASTL
        BPL     CASTE2
        LDA     CASTL
        AND     #$BB
        BNE     CASTE1
        LDA     SQUARE
        CMP     CASSQ+$01
        BNE     CASTE1
        LDA     PIECE
        CMP     #$03
        BNE     CASTE1
        LDA     CASTL
        ORA     #$02
        STA     CASTL
        CLC
        LDA     VALUE
        ADC     #$04
        STA     VALUE
        BCC     CASTE2
CASTE1  LDA     CASTL
        AND     #$77
        BNE     CASTE2
        LDA     SQUARE
        CMP     CASSQ
        BNE     CASTE2
        LDA     PIECE
        CMP     #$02
        BNE     CASTE2
        LDA     CASTL
        ORA     #$01
        STA     CASTL
        CLC
        LDA     VALUE
        ADC     #$04
        STA     VALUE
CASTE2  LDA     CASTL
        STA     ESAVE+$02
        LDA     VALUE
        STA     ESAVE+$04
        RTS
        .BYTE   $E0,$0F,$90,$12,$A6,$FB,$B5,$50 ;not used
;
;----------------------------------------------------------------------
; CENTRE: a move to the centre: +2
;----------------------------------------------------------------------
;
CENTRE  LDA     VALUE
        LDX     SQUARE
        CPX     #$33
        BEQ     CENTR1
        CPX     #$34
        BEQ     CENTR1
        CPX     #$43
        BEQ     CENTR1
        CPX     #$44
        BEQ     CENTR1
        LDX     PIECE
        BEQ     CENTR2
        LDY     BOARD,X
        CPY     #$00
        BPL     CENTR2
CENTR1  CLC
        ADC     #$02
CENTR2  STA     VALUE
RIM     NOP                  ;a knight on the rim: -2
        NOP
        LDA     PIECE
        AND     #$FE
        CMP     #$06
        BNE     RIM2
        LDA     SQUARE
        CMP     #$20
        BEQ     RIM1
        CMP     #$27
        BNE     RIM2
RIM1    DEC     VALUE
        DEC     VALUE
RIM2    NOP
        NOP
        NOP
        JSR     CASTEV
        JSR     BEST
        JSR     ADDTIM
        JSR     CLRLVL
        JMP     DISPLY
        .BYTE   $00,$73,$23,$00,$18,$E6,$B8,$EA,$EA,$BD ;not used
;
;----------------------------------------------------------------------
; OPENF: a rook on an open file
;----------------------------------------------------------------------
;
OPENF   LDA     VALUE
        STA     ESAVE+$06
        LDX     PIECE
        LDA     PBITS,X
        CMP     #$04
        BNE     OPENF2
        LDA     SQUARE
        AND     #$0F
        STA     VARS+$05
        TAX
        LDA     PFILE+$08,X
        BNE     OPENF2
        CLC
        INC     VALUE
        NOP
        NOP
        LDA     PFILE+$10,X
        BNE     OPENF2
        INC     VALUE
        NOP
        NOP
        LDA     BK+$03
        BMI     OPENF2
        AND     #$0F
        CMP     VARS+$05
        BNE     OPENF1
        INC     VALUE
        NOP
        NOP
OPENF1  LDA     BK+$04
        BMI     OPENF2
        AND     #$0F
        CMP     VARS+$05
        BNE     OPENF2
        INC     VALUE
        NOP
        NOP
OPENF2  LDA     VALUE
        SEC
        SBC     ESAVE+$06
        STA     ESAVE+$06
        RTS
        .BYTE   $00,$80,$81,$81,$00,$00,$80,$80,$00,$00,$00,$00,$80,$80,$00,$00 ;not used
        .BYTE   $80,$20,$A9,$0C,$85,$B5,$20,$E3,$23,$A9,$FF,$45,$2D,$85,$2D,$4C
        .BYTE   $81,$29
;
;----------------------------------------------------------------------
; FIANCH: checks for pieces 4-7 and 12-15 moving to $37, $30, $23
; or $24, using the square table: CLEV1 -8 or VALUE -2
;----------------------------------------------------------------------
;
FIANCH  LDA     PIECE
        AND     #$04
        CMP     #$04
        BEQ     FIANC1
        RTS
FIANC1  LDA     SQUARE
        CMP     #$37
        BNE     FIANC6
        LDA     SQTAB+$26
        BPL     FIANC4
        LDA     SQTAB+$45
        AND     #$F8
        CMP     #$18
        BEQ     FIANC2
        RTS
FIANC2  LDA     SQTAB+$17
        BPL     FIANC3
        RTS
FIANC3  LDA     SQTAB+$15
        BPL     FIANC4
        RTS
FIANC4  LDA     SQTAB+$66
        AND     #$F8
        CMP     #$18
        BEQ     FIANC5
        LDA     SQTAB+$56
        AND     #$F8
        CMP     #$18
        BEQ     FIANC5
        RTS
FIANC5  LDA     CLEV1
        SEC
        SBC     #$08
        STA     CLEV1
        RTS
        .BYTE   $C8,$0F,$91,$C9,$04,$F0 ;not used
FIANC6  CMP     #$30
        BNE     FIANC11
        LDA     SQTAB+$21
        BPL     FIANC9
        LDA     SQTAB+$42
        AND     #$F8
        CMP     #$18
        BEQ     FIANC7
        RTS
FIANC7  LDA     SQTAB+$10
        BPL     FIANC8
        RTS
FIANC8  LDA     SQTAB+$12
        BPL     FIANC9
        RTS
FIANC9  LDA     SQTAB+$61
        AND     #$F8
        CMP     #$18
        BEQ     FIANC10
        LDA     SQTAB+$51
        AND     #$F8
        CMP     #$18
        BEQ     FIANC10
        RTS
FIANC10 LDA     CLEV1
        SEC
        SBC     #$08
        STA     CLEV1
        RTS
        .BYTE   $00,$00,$00,$00,$00 ;not used
FIANC11 CMP     #$23
        BNE     FIANC12
        LDA     SQTAB+$13
        AND     #$FE
        CMP     #$0E
        BEQ     FIANC14
        RTS
FIANC12 CMP     #$24
        BEQ     FIANC13
        RTS
FIANC13 LDA     SQTAB+$14
        AND     #$FE
        CMP     #$0E
        BEQ     FIANC14
        RTS
FIANC14 DEC     VALUE
        DEC     VALUE
        DEC     TMP2B
        DEC     TMP2B
        RTS
        .BYTE   $00,$00,$80,$00,$00,$00,$00,$80,$00,$00,$00,$00,$00,$00,$00,$00 ;not used
        .BYTE   $00,$00,$A0,$00,$00,$00,$00,$80,$00
;
;----------------------------------------------------------------------
; ADDTIM: add the time of this move to the total
;----------------------------------------------------------------------
;
ADDTIM  CLC
        LDA     TIME
        ADC     TTIME+$02
        STA     TTIME+$02
        LDA     TIME+$01
        ADC     TTIME+$01
        STA     TTIME+$01
        LDA     TIME+$02
        ADC     TTIME
        STA     TTIME
        LDA     #$00
        LDX     #$03
ADDTI1  STA     PTR,X
        STA     TIMLO,X
        DEX
        BPL     ADDTI1
        RTS
        .BYTE   $80,$08,$00,$CF,$B4,$CF,$30,$03,$4C,$F6,$29 ;not used
;
;----------------------------------------------------------------------
; TOTTIM: total time in BCD to the screen
;----------------------------------------------------------------------
;
TOTTIM  SED
        CLC
        LDA     TOTBCD+$02
        ADC     TTIME+$04
        BCS     TOTTI1
        CMP     #$60
        BMI     TOTTI2
TOTTI1  SBC     #$60
        INC     TOTBCD+$01
        BNE     TOTTI2
        INC     TOTBCD
TOTTI2  STA     TOTBCD+$02
        CLC
        LDA     TOTBCD+$01
        ADC     TTIME+$03
        BCC     TOTTI3
        INC     TOTBCD
TOTTI3  STA     TOTBCD+$01
        CLD
        LDA     TOTBCD+$02
        JSR     SPLIT
        LDA     VARS+$02
        JSR     HEXASC
        STA     SCREEN+$0FF
        LDA     VARS+$03
        JSR     HEXASC
        STA     SCREEN+$0FE
        LDA     TOTBCD+$01
        JSR     SPLIT
        LDA     VARS+$02
        JSR     HEXASC
        STA     SCREEN+$0DF
        LDA     VARS+$03
        JSR     HEXASC
        STA     SCREEN+$0DE
        LDA     TOTBCD
        JSR     SPLIT
        LDA     VARS+$02
        BEQ     TOTTI4
        JSR     HEXASC
        STA     SCREEN+$0DD
TOTTI4  RTS
        .BYTE   $23,$C6,$B6,$A5,$B6,$C9,$07,$F0,$EB,$A2,$01,$86,$B6,$20,$20,$00 ;not used
        .BYTE   $29,$A5,$B1,$29,$F0,$C9,$50,$F0,$EE,$60
;
;----------------------------------------------------------------------
; MANUAL: change the board by hand (manual, chapter 7: promotion)
; square keys: select a square, + place the piece, DA clear the
; board, AD show the board, PC start again
;----------------------------------------------------------------------
;
MANUAL  CLD
        LDX     #$7F
        TXS
        NOP
        NOP
        NOP
MANUA1  JSR     SCANDS
        JSR     GETKEY
#IFDEF TTY
        NOP                  ;TTY version: no key repeat test
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP
        NOP
#ELSE
        CMP     OLDKY
        BEQ     MANUA1
        STA     OLDKY
        CMP     #$15
        BPL     MANUA1
#ENDIF
        CMP     #$10
        BNE     MANUA2
        JMP     SHOWBD
MANUA2  CMP     #$11
        BNE     MANUA3
        JMP     MANUA11
MANUA3  CMP     #$14
        BNE     MANUA4
        JMP     MANUAL
MANUA4  CMP     #$12
        BNE     MANUA5
        JMP     MANUA9
MANUA5  CMP     #$10
        BCS     MANUA8
        JSR     KEYIN
        LDX     #$1F
MANUA6  LDA     BOARD,X
        CMP     FROM
        BEQ     MANUA7
        DEX
        BPL     MANUA6
MANUA7  STX     DIS1
        NOP
        NOP
MANUA8  JMP     MANUAL
        .BYTE   $00,$00,$00,$00 ;not used
MANUA9  LDX     DIS1
        CPX     #$20
        BPL     MANUA10
        LDA     #$CC
        STA     BOARD,X
MANUA10 LDX     DIS3
        LDA     FROM
        STA     BOARD,X
        JMP     MANUAL
MANUA11 LDX     #$1F
        LDA     #$CC
MANUA12 STA     BOARD,X
        DEX
        BPL     MANUA12
        JMP     MANUAL
        .BYTE   $00,$D8,$A9,$13,$85,$FE,$A9,$00,$85,$FD,$85,$FA,$85,$FB,$C6,$F3 ;not used: old keyboard routine
        .BYTE   $D0,$0E,$A5,$FD,$F0,$0A,$10,$69,$A5,$FA,$D0,$02,$C6,$FB,$C6,$FA
        .BYTE   $20,$88,$39,$20,$6A,$1F,$C5,$FE,$F0,$E4,$85,$FE,$C9,$15,$F0,$DE
        .BYTE   $A2,$00,$86,$FD,$C9,$10,$90,$1C,$86,$F4,$C9,$11,$F0,$01,$E8,$86
        .BYTE   $FF,$C9,$12,$D0,$02,$E6,$FD,$C9,$14,$D0,$02,$C6,$FD,$C9,$13,$D0
        .BYTE   $CF,$4C,$8D,$1D,$0A,$0A,$0A,$0A,$85,$FC,$A2,$04,$A4,$FF,$D0,$17
        .BYTE   $C6,$F4,$10,$07,$20,$63,$1F,$E6,$F4,$E6,$F4,$B1,$FA,$06,$FC,$2A
        .BYTE   $91,$FA,$CA,$D0,$F8,$F0,$A9,$0A,$26,$FA,$26,$FB,$CA,$D0,$F8,$F0
        .BYTE   $9F,$20,$63,$1F,$AA,$10,$99,$00,$00,$20,$19,$1F,$20,$19,$1F,$60
;
;----------------------------------------------------------------------
; LEDDSP: light the KIM display with F9-FB. The squares use their
; own segment table: digit 0 shows as H (the H file)
;----------------------------------------------------------------------
;
LEDDSP  LDA     #$7F
        STA     PADD
        LDX     #$09
        LDY     #$03
LEDDS1  LDA     OLDKY+$05,Y
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     LEDDIG
        LDA     OLDKY+$05,Y
        AND     #$0F
        JSR     LEDDIG
        DEY
        BNE     LEDDS1
        STX     SBD
        LDA     #$00
        STA     PADD
        JMP     AK
LEDDIG  STY     TEMP
        CPY     #$03
        BEQ     LEDDI1
        TAY
        LDA     SQSEG,Y
        JMP     SEGOUT
LEDDI1  TAY
        LDA     SEGTAB,Y
        JMP     SEGOUT
        .BYTE   $95,$B5,$B4,$94,$85,$95,$A5,$8F,$95,$85,$97
SQSEG   .BYTE   $F6,$86,$DB,$CF,$E6,$ED,$FD,$87,$FF,$EF,$F7,$FC,$B9,$DE,$F9,$F1 ;segments for the squares: 0 = H
        .BYTE   $F5,$95,$B5,$A5,$97,$D5,$97,$95,$D5,$B5,$B5,$F7,$D5,$95,$D7,$97 ;not used
        .BYTE   $D7,$D6,$D5,$FD,$F5,$A5,$F7,$97,$F7,$AD,$17,$3F,$C9,$FF,$D0,$19
;
;----------------------------------------------------------------------
; HELLO: "HI- I AM Q-CHESS" in the last line of the screen
;----------------------------------------------------------------------
;
HELLO   CLD
        LDX     #$3F
        LDA     #$20
HELLO1  STA     SCREEN+$240,X
        DEX
        BPL     HELLO1
        LDX     #$0F
HELLO2  LDA     HITXT,X
        STA     SCREEN+$266,X
        DEX
        BPL     HELLO2
        RTS
        .BYTE   $00,$00      ;not used
;
;----------------------------------------------------------------------
; REMARK: choose a remark for the last line of the screen
;----------------------------------------------------------------------
;
REMARK  LDA     #$21
        STA     PTR+$01
        LDA     BOOKP
        CMP     #$FF
        BEQ     REMAR1
        LDA     #$50
        STA     PTR
        JMP     REMCPY
REMAR1  LDA     TTIME+$03
        CMP     #$03
        BMI     REMAR2
        LDA     #$5D
        STA     PTR
        JMP     REMCPY
REMAR2  CMP     #$02
        BMI     REMAR3
        LDA     #$6A
        STA     PTR
        JMP     REMCPY
REMAR3  LDA     DIS2
        CMP     #$FF
        BNE     REMAR4
        JMP     REMAR10
REMAR4  LDA     VLEV1
        CMP     #$F9
        BPL     REMAR5
        LDA     #$77
        STA     PTR
        JMP     REMCPY
        .BYTE   $00,$00      ;not used
REMAR5  CMP     #$FD
        BPL     REMAR6
        LDA     #$84
        STA     PTR
        JMP     REMCPY
        .BYTE   $00,$00      ;not used
REMAR6  NOP
        CMP     #$28
        BMI     REMAR7
        LDA     #$9E
        STA     PTR
        JMP     REMCPY
REMAR7  CMP     #$07
        BMI     REMAR8
        LDA     #$91
        STA     PTR
        JMP     REMCPY
        .BYTE   $00,$00,$00  ;not used
REMAR8  CMP     #$02
        BMI     REMAR9
        LDA     #$AB
        STA     PTR
        JMP     REMCPY
REMAR9  RTS
        .BYTE   $00,$00,$00  ;not used
REMAR10 LDA     #$B8
        STA     PTR
        LDY     #$17
        BPL     REMCP1
REMCPY  LDY     #$0C
REMCP1  LDA     (PTR),Y
        STA     SCREEN+$260,Y
        DEY
        BPL     REMCP1
        RTS
        .BYTE   $B5,$18,$91,$BA,$60,$97,$F7,$BF,$D7,$F7,$AF,$AF,$9F,$FF,$F7,$C7 ;not used
        .BYTE   $F7,$F7,$FF,$FF,$BF,$D7,$97,$87,$A7,$E6,$B7,$87,$B6,$97,$D7,$D7
        .BYTE   $87,$97,$B7,$B6,$96,$A7,$B7,$A7,$8F,$B6,$A7,$97,$87,$97,$9D,$A7
        .BYTE   $97,$B7,$B7,$B6,$BF
;
;----------------------------------------------------------------------
; SAVTXT / GETTXT: save and restore the move in message line 1
;----------------------------------------------------------------------
;
SAVTXT  LDX     #$08
SAVTX1  LDA     MSG1+$17,X
        STA     MSGSAV,X
        DEX
        BPL     SAVTX1
        RTS
        .BYTE   $00,$00,$00,$00 ;not used
GETTXT  LDX     #$08
GETTX1  LDA     MSGSAV,X
        STA     MSG1+$17,X
        DEX
        BPL     GETTX1
        RTS
        .BYTE   $00,$00,$00,$00 ;not used
;
;----------------------------------------------------------------------
; BOOK: play from the opening book (pointer $4B/$4C)
;----------------------------------------------------------------------
;
BOOK    LDY     #$00
BOOK1   LDA     (BOOKP),Y
        INC     BOOKP
        CMP     #$1A
        BEQ     BOOK7
        BNE     BOOK2
        BRK
        .BYTE   $00,$00,$00,$00 ;not used
BOOK2   CMP     #$2B
        BNE     BOOK3
        JSR     BKPTR
        LDY     #$00
        BEQ     BOOK1
BOOK3   CMP     #$3C
        BNE     BOOK4
        LDA     #$FF
        STA     BOOKP
        JMP     THINK
        .BYTE   $00,$00      ;not used
BOOK4   CMP     DIS2
        BEQ     BOOK6
BOOK5   JSR     BKSKIP
        LDY     #$00
        BEQ     BOOK1
BOOK6   LDY     #$00
        LDA     (BOOKP),Y
        CMP     DIS3
        BNE     BOOK5
BOOK7   NOP
        JSR     BKPTR
        LDY     #$00
        LDA     (BOOKP),Y
        STA     DIS2
        INC     BOOKP
        LDA     (BOOKP),Y
        STA     DIS3
        INC     BOOKP
        BNE     BOOK8
        INC     BOOKP+$01
BOOK8   LDA     DIS2
        CMP     #$F0
        BEQ     BOOK12
BOOK9   JSR     SAVTXT
        LDA     DIS3
        JSR     CONVIN
        LDA     FROM
        STA     DIS2
        LDA     SQUARE
        STA     DIS3
        LDX     #$1F
BOOK10  LDA     BOARD,X
        CMP     FROM
        BEQ     BOOK11
        DEX
        BPL     BOOK10
BOOK11  STX     DIS1
        STX     PIECE
        LDA     PIECE
        AND     #$0F
        TAX
        LDA     PCHAR,X
        STA     MSG1+$17
        JSR     GETTXT
        JMP     MAKMV2
BOOK12  NOP
        LDA     DIS3
        CMP     #$0F
        BEQ     BOOK14
        LDA     CASSQ+$03
        STA     BOARD
        LDA     VARS+$01
        BPL     BOOK13
        LDA     #$A1
        STA     DIS2
        LDA     #$D1
        STA     DIS3
        LDA     #$00
        BEQ     BOOK9
BOOK13  LDA     #$A8
        STA     DIS2
        LDA     #$D8
        STA     DIS3
        LDA     #$00
        BEQ     BOOK9
BOOK14  LDA     CASSQ+$02
        STA     BOARD
        LDA     VARS+$01
        BPL     BOOK15
        LDA     #$01
        STA     DIS2
        LDA     #$F1
        STA     DIS3
        LDA     #$00
        BEQ     BOOK9
BOOK15  LDA     #$08
        STA     DIS2
        LDA     #$F8
        STA     DIS3
        LDA     #$00
        BEQ     BOOK9
        BRK
        .BYTE   $00          ;not used
;
;----------------------------------------------------------------------
; BKPTR: follow the pointer in the book
;----------------------------------------------------------------------
;
BKPTR   INC     BOOKP
        LDY     #$00
        LDA     (BOOKP),Y
        TAX
        INY
        LDA     (BOOKP),Y
        STA     BOOKP+$01
        STX     BOOKP
        RTS
        .BYTE   $00,$00      ;not used
;
;----------------------------------------------------------------------
; BKSKIP: skip a book entry (move and pointer)
;----------------------------------------------------------------------
;
BKSKIP  INC     BOOKP
        INC     BOOKP
        INC     BOOKP
        BNE     BKSKI1
        INC     BOOKP+$01
BKSKI1  RTS
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ;not used
        .BYTE   $00
BK3C00
        .BYTE   $1A,$00
        .WORD   BK3C06       ;any move : E2-E4
        .BYTE   $00,$00      ;not used
BK3C06
        .BYTE   $E2,$E4      ;I play E2-E4
BK3C08
        .BYTE   $E7,$E5
        .WORD   BK3C1E       ;E7-E5 : G1-F3
        .BYTE   $E7,$E6
        .WORD   BK3C5A       ;E7-E6 : D2-D4
        .BYTE   $C7,$C6
        .WORD   BK3C5A       ;C7-C6 : D2-D4
        .BYTE   $C7,$C5
        .WORD   BK3C66       ;C7-C5 : G1-F3
        .BYTE   $98,$F6
        .WORD   BK3C6A       ;G8-F6 : B1-C3
        .BYTE   $3C,$00      ;end of the list
BK3C1E
        .BYTE   $91,$F3      ;I play G1-F3
BK3C20
        .BYTE   $B8,$C6
        .WORD   BK3C6E       ;B8-C6 : F1-B5
        .BYTE   $D7,$D6
        .WORD   BK3C3A       ;D7-D6 : D2-D4
        .BYTE   $98,$F6
        .WORD   BK3C7A       ;G8-F6 : B1-C3
        .BYTE   $3C,$00      ;end of the list
        .BYTE   $00,$00,$00,$00,$70,$3C,$3C,$00 ;not used
BK3C36
        .BYTE   $B5,$A4      ;I play B5-A4
BK3C38
        .BYTE   $3C,$00      ;end of the list
BK3C3A
        .BYTE   $D2,$D4      ;I play D2-D4
BK3C3C
        .BYTE   $3C,$00      ;end of the list
BK3C3E
        .BYTE   $F0,$0F      ;I play O-O
BK3C40
        .BYTE   $F6,$E4
        .WORD   BK3C4A       ;F6-E4 : F1-E1
        .BYTE   $A7,$A6
        .WORD   BK3C4E       ;A7-A6 : B5-A4
        .BYTE   $3C,$00      ;end of the list
BK3C4A
        .BYTE   $F1,$E1      ;I play F1-E1
BK3C4C
        .BYTE   $3C,$00      ;end of the list
BK3C4E
        .BYTE   $B5,$A4      ;I play B5-A4
BK3C50
        .BYTE   $F6,$E4
        .WORD   BK3C56       ;F6-E4 : F1-E1
        .BYTE   $3C,$00      ;end of the list
BK3C56
        .BYTE   $F1,$E1      ;I play F1-E1
BK3C58
        .BYTE   $3C,$00      ;end of the list
BK3C5A
        .BYTE   $D2,$D4      ;I play D2-D4
BK3C5C
        .BYTE   $D7,$D5
        .WORD   BK3C62       ;D7-D5 : E4-D5
        .BYTE   $3C,$00      ;end of the list
BK3C62
        .BYTE   $E4,$D5      ;I play E4-D5
BK3C64
        .BYTE   $3C,$00      ;end of the list
BK3C66
        .BYTE   $91,$F3      ;I play G1-F3
BK3C68
        .BYTE   $3C,$00      ;end of the list
BK3C6A
        .BYTE   $B1,$C3      ;I play B1-C3
BK3C6C
        .BYTE   $3C,$00      ;end of the list
BK3C6E
        .BYTE   $F1,$B5      ;I play F1-B5
BK3C70
        .BYTE   $A7,$A6
        .WORD   BK3C36       ;A7-A6 : B5-A4
        .BYTE   $98,$F6
        .WORD   BK3C3E       ;G8-F6 : O-O
        .BYTE   $3C,$00      ;end of the list
BK3C7A
        .BYTE   $B1,$C3      ;I play B1-C3
BK3C7C
        .BYTE   $3C,$00      ;end of the list
        .BYTE   $A9,$5D,$8D,$04,$17,$90,$03,$CE,$02,$17,$98,$F0,$14,$C8,$F0,$06 ;not used
        .BYTE   $E6,$FA,$D0,$02,$E6,$FB,$A5,$FC,$18,$65,$F7,$85,$F7,$90,$02,$E6 ;not used
        .BYTE   $F8,$2C,$07,$17,$10,$FB,$A9,$5B,$8D,$04,$17,$CE,$02,$17,$68,$A0 ;not used
        .BYTE   $00,$CA,$10,$C5,$60,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ;not used
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ;not used
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ;not used
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ;not used
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$00 ;not used
        .BYTE   $00,$AA      ;not used
BK3D00
        .BYTE   $E2,$E4
        .WORD   BK3D16       ;E2-E4 : E7-E5
        .BYTE   $D2,$D4
        .WORD   BK3E02       ;D2-D4 : D7-D5
        .BYTE   $3C,$00      ;end of the list
        .BYTE   $00,$00,$00,$00,$00,$00,$00,$00,$00,$00,$3C,$00 ;not used
BK3D16
        .BYTE   $E7,$E5      ;I play E7-E5
BK3D18
        .BYTE   $91,$F3
        .WORD   BK3D2A       ;G1-F3 : B8-C6
        .BYTE   $D2,$D4
        .WORD   BK3DAE       ;D2-D4 : E5-D4
        .BYTE   $F2,$F4
        .WORD   BK3DB2       ;F2-F4 : E5-F4
        .BYTE   $B1,$C3
        .WORD   BK3DAA       ;B1-C3 : G8-F6
        .BYTE   $3C,$00      ;end of the list
BK3D2A
        .BYTE   $B8,$C6      ;I play B8-C6
BK3D2C
        .BYTE   $D2,$D4
        .WORD   BK3D3E       ;D2-D4 : E5-D4
        .BYTE   $F1,$C4
        .WORD   BK3D72       ;F1-C4 : F8-E7
        .BYTE   $F1,$B5
        .WORD   BK3D86       ;F1-B5 : A7-A6
        .BYTE   $B1,$C3
        .WORD   BK3DAA       ;B1-C3 : G8-F6
        .BYTE   $3C,$00      ;end of the list
BK3D3E
        .BYTE   $E5,$D4      ;I play E5-D4
BK3D40
        .BYTE   $F3,$D4
        .WORD   BK3D4A       ;F3-D4 : F8-C5
        .BYTE   $E4,$E5
        .WORD   BK3D66       ;E4-E5 : D8-F6
        .BYTE   $3C,$00      ;end of the list
BK3D4A
        .BYTE   $F8,$C5      ;I play F8-C5
BK3D4C
        .BYTE   $D4,$C6
        .WORD   BK3D5A       ;D4-C6 : D8-F6
        .BYTE   $C1,$E3
#IFDEF FIX
        .WORD   BK3D5A       ;FIX: C1-E3 : D8-F6
#ELSE
        .WORD   BK3D5E       ;C1-E3 : 62-313
#ENDIF
        .BYTE   $C2,$C3
        .WORD   BK3D66       ;C2-C3 : D8-F6
        .BYTE   $3C,$00      ;end of the list
BK3D5A
        .BYTE   $D8,$F6      ;I play D8-F6
BK3D5C
        .BYTE   $C2,$C3
        .WORD   BK3D62       ;C2-C3 : G8-E7
BK3D5E  .EQU    $3D5E        ;pointed to by mistake
BK3D60
        .BYTE   $3C,$00      ;end of the list
BK3D62
        .BYTE   $98,$E7      ;I play G8-E7
BK3D64
        .BYTE   $3C,$00      ;end of the list
BK3D66
        .BYTE   $D8,$F6      ;I play D8-F6
BK3D68
        .BYTE   $C1,$E3
        .WORD   BK3D62       ;C1-E3 : G8-E7
        .BYTE   $3C,$00      ;end of the list
        .BYTE   $F8,$C5,$3C,$00 ;not used
BK3D72
        .BYTE   $F8,$E7      ;I play F8-E7
BK3D74
        .BYTE   $D2,$D4
        .WORD   BK3D7A       ;D2-D4 : D7-D6
        .BYTE   $3C,$00      ;end of the list
BK3D7A
        .BYTE   $D7,$D6      ;I play D7-D6
BK3D7C
        .BYTE   $D4,$D5
        .WORD   BK3D82       ;D4-D5 : C6-B8
        .BYTE   $3C,$00      ;end of the list
BK3D82
        .BYTE   $C6,$B8      ;I play C6-B8
BK3D84
        .BYTE   $3C,$00      ;end of the list
BK3D86
        .BYTE   $A7,$A6      ;I play A7-A6
BK3D88
        .BYTE   $B5,$C6
        .WORD   BK3D92       ;B5-C6 : D7-C6
        .BYTE   $B5,$A4
        .WORD   BK3DA6       ;B5-A4 : D7-D6
        .BYTE   $3C,$00      ;end of the list
BK3D92
        .BYTE   $D7,$C6      ;I play D7-C6
BK3D94
        .BYTE   $F3,$E5
        .WORD   BK3D9E       ;F3-E5 : D8-D4
        .BYTE   $D2,$D4
        .WORD   BK3DA2       ;D2-D4 : E5-D4
        .BYTE   $3C,$00      ;end of the list
BK3D9E
        .BYTE   $D8,$D4      ;I play D8-D4
BK3DA0
        .BYTE   $3C,$00      ;end of the list
BK3DA2
        .BYTE   $E5,$D4      ;I play E5-D4
BK3DA4
        .BYTE   $3C,$00      ;end of the list
BK3DA6
        .BYTE   $D7,$D6      ;I play D7-D6
BK3DA8
        .BYTE   $3C,$00      ;end of the list
BK3DAA
        .BYTE   $98,$F6      ;I play G8-F6
BK3DAC
        .BYTE   $3C,$00      ;end of the list
BK3DAE
        .BYTE   $E5,$D4      ;I play E5-D4
BK3DB0
        .BYTE   $3C,$00      ;end of the list
BK3DB2
        .BYTE   $E5,$F4      ;I play E5-F4
BK3DB4
        .BYTE   $D2,$D4
        .WORD   BK3DC2       ;D2-D4 : D8-H4
        .BYTE   $F1,$C4
        .WORD   BK3DC2       ;F1-C4 : D8-H4
        .BYTE   $91,$F3
        .WORD   BK3DC6       ;G1-F3 : D7-D5
        .BYTE   $3C,$00      ;end of the list
BK3DC2
        .BYTE   $D8,$04      ;I play D8-H4
BK3DC4
        .BYTE   $3C,$00      ;end of the list
BK3DC6
        .BYTE   $D7,$D5      ;I play D7-D5
BK3DC8
        .BYTE   $E4,$D5
        .WORD   BK3DCE       ;E4-D5 : G8-F6
        .BYTE   $3C,$00      ;end of the list
BK3DCE
        .BYTE   $98,$F6      ;I play G8-F6
BK3DD0
        .BYTE   $3C,$00      ;end of the list
        .BYTE   $A0,$89,$88,$B8,$98,$89,$89,$98,$A0,$99,$B1,$90,$88,$D9,$B9,$88 ;not used
        .BYTE   $99,$89,$A9,$E8,$B9,$89,$89,$88,$A8,$89,$F9,$89,$B8,$F9,$A9,$A9 ;not used
        .BYTE   $B9,$D9,$A9,$CB,$A8,$98,$88,$B9,$99,$89,$AC,$8B,$B9,$AA,$3C,$00 ;not used
BK3E02
        .BYTE   $D7,$D5      ;I play D7-D5
BK3E04
        .BYTE   $C2,$C4
        .WORD   BK3E12       ;C2-C4 : D5-C4
        .BYTE   $3C,$00      ;end of the list
        .BYTE   $00,$00,$3C,$00,$00,$00,$3C,$00 ;not used
BK3E12
        .BYTE   $D5,$C4      ;I play D5-C4
BK3E14
        .BYTE   $E2,$E4
        .WORD   BK3E26       ;E2-E4 : G8-F6
        .BYTE   $91,$F3
        .WORD   BK3E3A       ;G1-F3 : G8-F6
        .BYTE   $E2,$E3
        .WORD   BK3E5E       ;E2-E3 : G8-F6
        .BYTE   $B1,$C3
        .WORD   BK3E6A       ;B1-C3 : G8-F6
        .BYTE   $3C,$00      ;end of the list
BK3E26
        .BYTE   $98,$F6      ;I play G8-F6
BK3E28
        .BYTE   $E4,$E5
        .WORD   BK3E32       ;E4-E5 : F6-D5
        .BYTE   $B1,$C3
        .WORD   BK3E36       ;B1-C3 : E7-E6
        .BYTE   $3C,$00      ;end of the list
BK3E32
        .BYTE   $F6,$D5      ;I play F6-D5
BK3E34
        .BYTE   $3C,$00      ;end of the list
BK3E36
        .BYTE   $E7,$E6      ;I play E7-E6
BK3E38
        .BYTE   $3C,$00      ;end of the list
BK3E3A
        .BYTE   $98,$F6      ;I play G8-F6
BK3E3C
        .BYTE   $E2,$E3
        .WORD   BK3E46       ;E2-E3 : E7-E6
        .BYTE   $B1,$C3
        .WORD   BK3E52       ;B1-C3 : E7-E6
        .BYTE   $3C,$00      ;end of the list
BK3E46
        .BYTE   $E7,$E6      ;I play E7-E6
BK3E48
        .BYTE   $F1,$C4
        .WORD   BK3E4E       ;F1-C4 : C7-C5
        .BYTE   $3C,$00      ;end of the list
BK3E4E
        .BYTE   $C7,$C5      ;I play C7-C5
BK3E50
        .BYTE   $3C,$00      ;end of the list
BK3E52
        .BYTE   $E7,$E6      ;I play E7-E6
BK3E54
        .BYTE   $E2,$E3
        .WORD   BK3E5A       ;E2-E3 : C7-C5
        .BYTE   $3C,$00      ;end of the list
BK3E5A
        .BYTE   $C7,$C5      ;I play C7-C5
BK3E5C
        .BYTE   $3C,$00      ;end of the list
BK3E5E
        .BYTE   $98,$F6      ;I play G8-F6
BK3E60
        .BYTE   $B1,$C3
        .WORD   BK3E66       ;B1-C3 : E7-E6
        .BYTE   $3C,$00      ;end of the list
BK3E66
        .BYTE   $E7,$E6      ;I play E7-E6
BK3E68
        .BYTE   $3C,$00      ;end of the list
BK3E6A
        .BYTE   $98,$F6      ;I play G8-F6
BK3E6C
        .BYTE   $E2,$E3
        .WORD   BK3E76       ;E2-E3 : E7-E6
        .BYTE   $E2,$E4
        .WORD   BK3E76       ;E2-E4 : E7-E6
        .BYTE   $3C,$00      ;end of the list
BK3E76
        .BYTE   $E7,$E6      ;I play E7-E6
BK3E78
        .BYTE   $3C,$00      ;end of the list
        .BYTE   $99,$89,$AC,$8B,$B9,$AA,$99,$A8,$A8,$98,$88,$C8,$88,$98,$89,$98 ;not used
        .BYTE   $E8,$C9,$99,$B8,$88,$08,$98,$98,$BB,$E8,$88,$C8,$A9,$98,$B9,$99 ;not used
        .BYTE   $89,$88,$98,$99,$C9,$98,$88,$E9,$BD,$B9,$AD,$C9,$98,$A9,$98,$89 ;not used
        .BYTE   $99,$F9,$F9,$89,$C8,$89,$83,$AB,$B9,$98,$F9,$A8,$A9,$9B,$B9,$D9 ;not used
        .BYTE   $C9,$B9,$C9,$B9,$88,$89,$98,$89,$89,$A8,$C0,$A8,$89,$98,$88,$88 ;not used
        .BYTE   $88,$88,$88,$B9,$B8,$98,$A9,$A9,$A0,$89,$88,$B8,$98,$89,$89,$98 ;not used
        .BYTE   $A8,$99,$B9,$98,$88,$D9,$B9,$88,$99,$89,$A9,$E8,$B9,$89,$89,$88 ;not used
        .BYTE   $A8,$89,$F9,$89,$B8,$F9,$A9,$A9,$B9,$D9,$89,$CB,$A8,$98,$88,$B9 ;not used
        .BYTE   $99,$89,$AC,$8B,$B9,$76 ;not used
;
; RAMIMG: $3F00-$3FFF is work memory. The bytes are what was in
; this memory when the tape was made, they are not used
;
RAMIMG  .BYTE   $7D,$06,$40,$7B,$69,$1D,$99,$23,$6E
TTIME   .BYTE   $12,$0D,$BA,$69,$16,$CD,$5F,$62,$FF,$91,$97,$ED,$EF,$C7
MSGSAV  .BYTE   $3F
EPPAWN  .BYTE   $77,$1F
EPFLAG  .BYTE   $A2,$03,$CD,$1B,$6C,$9A,$94,$37,$76,$77,$A0,$2E,$64,$0E,$5C,$FE
        .BYTE   $3C,$3E,$66,$3A,$4B,$3A,$95,$36,$FA,$36,$F4,$6F,$F4,$1F
TOTBCD  .BYTE   $24,$67,$4A
MOVBCD  .BYTE   $3E,$A4,$B7,$E4,$7E
EPPC    .BYTE   $61,$32,$A4,$3F,$E0,$59,$DC,$9F
PFILE   .BYTE   $19,$13,$CA,$7E,$C7,$AF,$AC,$3F,$D5,$8B,$06,$1F,$BC,$F7,$80,$1F
        .BYTE   $88,$67,$62,$7F,$40,$97,$CC,$B6
CVAL    .BYTE   $14,$DC,$E0,$3F,$64,$3F,$FC,$F6,$E4,$7F,$14,$3A,$76,$57,$E5,$FE
OVAL    .BYTE   $C4,$B3,$EE,$27,$E6,$9E,$F4,$FE,$76,$36,$B7,$A6,$E0,$8A,$75,$2E
SQTAB   .BYTE   $84,$BF,$7C,$52,$C2,$52,$2A,$0B,$10,$96,$D1,$7E,$C1,$5F,$FC,$07
        .BYTE   $C1,$5F,$D8,$35,$13,$17,$8D,$82,$CD,$3B,$7D,$1F,$8F,$17,$49,$57
        .BYTE   $FC,$E6,$60,$76,$AA,$B6,$F5,$36,$EC,$3E,$6C,$3F,$C4,$F6,$C4,$36
        .BYTE   $A4,$BE,$64,$77,$C4,$BE,$C4,$D7,$CC,$67,$51,$6F,$34,$3E,$21,$3E
        .BYTE   $48,$5F,$55,$1F,$54,$33,$2D,$DE,$63,$23,$D1,$7F,$50,$4F,$E1,$5F
        .BYTE   $C4,$13,$F8,$5E,$93,$1A,$B4,$07,$88,$7A,$78,$3F,$C5,$27,$30,$59
        .BYTE   $EC,$37,$E1,$5F,$5E,$6F,$3C,$36,$E4,$76,$EC,$B7,$B4,$2F,$D8,$7F
        .BYTE   $EC,$34,$64,$FE,$F4,$7F,$F6,$B7,$06,$F6,$E2,$BE,$DF,$FE,$ED,$F2
#IFDEF TTY
;
;----------------------------------------------------------------------
; TTY VERSION: Fer Weber, De 6502 Kenner 17 (1980). Board on the
; left of a 64 character line, the last 45 moves on the right (clear
; them with the @ key). Keys: S = AD, R = DA, P = PC, Q = +, G = 9,
; H = 0, 0-8 and A-F as on the KIM-1 keyboard
;----------------------------------------------------------------------
;
FROML   .EQU    $00          ;pointers in page zero, saved by CRT
FROMH   .EQU    $01
TOL     .EQU    $02
TOH     .EQU    $03
OUTCH   .EQU    $1EA0        ;KIM-1: print A on the TTY
GETCH   .EQU    $1E5A        ;KIM-1: get a character from the TTY
CRLF    .EQU    $1E2F        ;KIM-1: print CR and LF
;
;
        .ORG    $4000
;
CRT     LDA     FROML        ;save zeropage
        PHA
        LDA     FROMH
        PHA
        LDA     TOL
        PHA
        LDA     TOH
        PHA
        JSR     MOVEMM       ;roll up old moves, insert 2 new moves
        JSR     CRTDIS       ;send all information to TTY
        PLA                  ;restore zeropage
        STA     TOH
        PLA                  ;restore zeropage
        STA     TOL
        PLA                  ;restore zeropage
        STA     FROMH
        PLA                  ;restore zeropage
        STA     FROML
        JMP     WARM         ;return to Q-CHESS
;
;
KEYBOA  JSR     GETCH        ;this subroutine converts ASCII-code
        SEC                  ;to KIM keyboard values
        SBC     #$30         ;code from keyboard to KIM-keyboard code
        BMI     KEYBOA       ;weed out non used keys
        CMP     #$24
        BPL     KEYBOA
        CMP     #$19
        BEQ     KEYBOA
        CMP     #$10         ;is it key ?
        BNE     KEYBCO
        JSR     FILLSP       ;special key, first clear MM
KEYBCO  TAY
        AND     #$0F         ;still weeding out
        CMP     #$0A
        BPL     KEYBOA
        LDA     KEYTAB,Y     ;usable key: convert
        RTS
;
; keyboard code convert table
KEYTAB  .BYTE   $00,$01,$02,$03,$04,$05,$06,$07,$08,$09
        .BYTE   $2E,$1B,$E2,$4B,$0A,$0B,$0A
        .BYTE   $0A,$0B,$0C,$0D,$0E,$0F,$09,$00
        .BYTE   $2B,$AE,$8B,$02,$14,$12,$11
        .BYTE   $14,$12,$11,$10
        .BYTE   $87,$6B,$97,$6B,$5F,$9B,$57,$9B,$0F
;
; Display on TTY
;
CRTDIS  JSR     CRLF         ;to be sure
        LDX     #$5D         ;set length TABLE, contains list of addresses
CRTCON  JSR     SUBA         ;where videodata is stored
        BMI     OUT1         ;again end of table
        JSR     NEWLIN       ;execute CRLF
        NOP
        NOP
        JMP     CRTCON
OUT1    RTS
;
; Divides each videoline into three parts of different length of which starting
; addresses are to be found in the TABLE, video information is scattered
;
;
SUBA    JSR     SUBB
        LDY     #$00
FIRST   JSR     SUBC
        INY
        CPY     #26          ;27 characters?
        BNE     FIRST
        JSR     SUBB
        LDY     #$00
SECOND  JSR     SUBC
        INY
        CPY     #6           ;5 characters?
        BNE     SECOND
        JSR     SUBB
        BMI     OUT2         ;end of TABLE?
        LDY     #$00
THIRD   JSR     SUBC
        INY
        CPY     #32          ;32 characters?
        BNE     THIRD
OUT2    RTS
;
SUBB    LDA     TABLE,X
        STA     FROML
        DEX
        LDA     TABLE,X
        STA     FROMH
        DEX
        RTS
;
SUBC    TYA                  ;output to TTY
        PHA
        LDA     (FROML),Y    ;Get character
        JSR     OUTCH        ;out to TTY
        PLA
        TAY
        RTS
;
; Output CRLF
;
NEWLIN  TXA
        PHA
        JSR     CRLF
        PLA
        TAX
        RTS
;
;	filler
;
        .BYTE   $DB,$AE,$AB,$02
;
; Clears right half of screen
;
CLEAMM  JSR     FILLSP
        JMP     $2AC9        ;return to Q-chess
;
FILLSP  LDA     FROML        ;save zeropage
        PHA
        LDA     FROMH
        PHA
        LDA     #$00         ;set up pointer
        STA     FROML
        LDA     #$43
        STA     FROMH
        JSR     FILL         ;go and fill MM with spaces
        PLA                  ;restore zeropage
        STA     FROMH
        PLA
        STA     FROML
        LDA     #$0A         ;setup nousable key for Q-Chess
        RTS
;
;	Load spaces in MM
;
FILL    LDA     #' '         ;space
        TAY
SPACES  STA     (FROML),Y
        INY
        BNE     SPACES
        INC     $01
AGAIN   STA     (FROML),Y
        INY
        BNE     AGAIN
        RTS
;
; TABLE
;
TABLE
        .BYTE   $03,$FA,$03,$E0,$44,$E0,$41,$7A,$41,$60,$44,$C0,$41,$7A,$41,$60
        .BYTE   $44,$A0,$41,$FA,$41,$E0,$44,$80,$41,$9A,$41,$80,$44,$60,$41,$7A
        .BYTE   $41,$C0,$44,$40,$41,$7A,$03,$A0,$44,$20,$03,$3A,$03,$60,$44,$00
        .BYTE   $03,$1A,$03,$20,$43,$E0,$02,$7A,$02,$E0,$43,$C0,$02,$5A,$02,$A0
        .BYTE   $43,$A0,$02,$3A,$02,$60,$43,$80,$02,$1A,$02,$20,$43,$60,$01,$DA
        .BYTE   $01,$E0,$43,$40,$01,$BA,$01,$A0,$43,$20,$01,$9A,$41,$A0,$88,$D0
;
; 4160: 20 20 20 20 20 20 20 20 20 20 20 20 20 20 20 20
; 4170: 20 20 20 20 20 20 20 20 20 20 20 20 20 20 20 20
; 4180: 2E 2E 20 3D 20 42 4C 41 43 4B 20 53 51 55 41 52  .. = BLACK SQUAR
; 4190: 45 3B 20 2B 20 3D 20 59 4F 55 52 53 20 20 20 20  E; + = YOURS
; 41A0: 20 20 20 20 20 20 20 20 20 20 4D 59 20 53 49 44            MY SID
; 41B0: 45 20 20 20 20 20 20 20 20 20 20 20 20 20 20 20  E
; 41C0: 20 20 20 20 20 20 20 20 59 4F 55 52 20 53 49 44          YOUR SID
; 41D0: 45 20 20 20 20 20 20 20 20 20 20 20 20 20 20 20  E
; 41E0: 53 3D 53 45 54 3B 20 52 3D 52 45 56 2E 3B 20 50  S=SET; R=REV.; P
; 41F0: 3D 50 4C 41 59 3B 20 51 3D 56 41 4C 49 44 2E 20
DATA
        .BYTE   $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
        .BYTE   $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
        .BYTE   $2E,$2E,$20,$3D,$20,$42,$4C,$41,$43,$4B,$20,$53,$51,$55,$41,$52
        .BYTE   $45,$3B,$20,$2B,$20,$3D,$20,$59,$4F,$55,$52,$53,$20,$20,$20,$20
        .BYTE   $20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$4D,$59,$20,$53,$49,$44
        .BYTE   $45,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
        .BYTE   $20,$20,$20,$20,$20,$20,$20,$20,$59,$4F,$55,$52,$20,$53,$49,$44
        .BYTE   $45,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20
        .BYTE   $53,$3D,$53,$45,$54,$3B,$20,$52,$3D,$52,$45,$56,$2E,$3B,$20,$50
        .BYTE   $3D,$50,$4C,$41,$59,$3B,$20,$51,$3D,$56,$41,$4C,$49,$44,$2E,$20
;
;	add new new moves to vertical list of previous moves MM
;
MOVEMM  LDA     #$61         ;setup pointers for first column in MM
        STA     FROML
        LDA     #$21
        STA     TOL
        LDA     #$43         ;MM buffer is at $4300
        STA     FROMH
        STA     TOH
MM      JSR     MOVLIN
        CLC
        LDA     FROML
        ADC     #$20         ;point to next line
        STA     FROML
        BCC     TOL1         ;pointer high to be incremented?
        INC     FROMH
        LDA     #$45         ;end of column?
        CMP     FROMH
        BEQ     FROMH1
TOL1    CLC
        LDA     TOL
        ADC     #$20         ;point to next line
        STA     TOL
        BCC     MM           ;pointer high to be incremented?
        INC     TOH
        LDA     #$45         ;end of column?
        CMP     TOH
        BNE     MM
        DEC     TOH          ;point to next column
        DEC     TOH
        CLC
        LDA     TOL          ;point to next column too
        ADC     #$2B
        STA     TOL
        BNE     MM           ;branch always
FROMH1  LDA     #$17
        CMP     FROML        ;last column?
        BEQ     DONE
        DEC     FROMH        ;point to next column
        DEC     FROMH
        CLC
        LDA     FROML
        ADC     #$2B         ;point to next column too
        STA     FROML
        BNE     TOL1         ;branch always
DONE    CLC
        LDA     TOL          ;point to next column too
        ADC     #$20
        STA     TOL
        LDY     #$08         ;get first current move
NEWM01  LDA     $03D7,Y
        STA     (TOL),Y      ;store in MM buffer
        DEY
        BPL     NEWM01
        CLC                  ;point to next line
        LDA     TOL
        ADC     #$20
        STA     TOL
        LDY     #$08         ;get second move
NEWM02  LDA     $03F7,y
        STA     (TOL),Y
        DEY
        BPL     NEWM02
        RTS
;
MOVLIN  LDY     #$08
LOOP    LDA     (FROML),Y
        STA     (TOL),Y
        DEY
        BPL     LOOP
        RTS
;
#ENDIF
#IFDEF VT100
;
;***********************************************************************
;
;  VT100 VERSION
;
;  Q-Chess on a VT100 terminal (80x24, DEC graphics for the dark
;  squares) on the KIM-1 TTY port. The chess engine is unchanged, this
;  code replaces the KIM-1 keyboard and display:
;   - moves are typed as e2e4 and checked: only legal moves are played
;   - castling (e1g1), en passant and promotion are done for you, in
;     the way the manual describes (two moves, MANUAL)
;   - check, checkmate and stalemate are shown for both sides
;   - the board is drawn once, then only changed squares
;
;  Start at $2380 (cold start) with the KIM-1 in TTY mode.
;  Memory: $0000-$03FF, $2000-$3FFF and $4000-$4FFF.
;
;  Keys (upper or lower case):
;    e2e4 RET  your move           BS   back one key
;    N  new game, you play white   S    swap sides, Q-Chess moves
;    L  level 1-4                  R    redraw the screen
;    Q  quit to the KIM-1 monitor
;  A pawn on the last rank asks for the new piece: Q, R, B or N.
;  Like in Q-Chess itself, only a captured piece can come back.
;
;***********************************************************************
;
OUTCH   .EQU    $1EA0        ;KIM-1: print A on the TTY, changes A X Y
GETCH   .EQU    $1E5A        ;KIM-1: get a character, changes X Y
KIMMON  .EQU    $1C4F        ;KIM-1 monitor
VPTR    .EQU    $D4          ;text pointer, 2 bytes (not used by Q-Chess)
COLOUR  .EQU    VARS+1       ;$FF: Q-Chess plays white
;
;  screen layout
;
BCOL    .EQU    5            ;board: first column
BROW    .EQU    3            ;board: first row
PCOL    .EQU    52           ;panel: first column
VALX    .EQU    60           ;column of the values in the panel
ROWYOU  .EQU    6
ROWLAS  .EQU    9            ;row of "You"
ROWREM  .EQU    11           ;row of the remark of Q-Chess
ROWKEY  .EQU    15           ;row of "Key"
ROWST   .EQU    16           ;row of the status text
;
        .ORG    $4000
;
;----------------------------------------------------------------------
; VTCOLD: cold start (patched into $2380)
;----------------------------------------------------------------------
;
VTCOLD  LDA     #$00
        STA     VMODE        ;mode 0: a new game
        LDA     #$02
        STA     LEVEL
        JSR     SETLEV
        JMP     COLD1        ;Q-Chess cold start, ends in VTOUT
;
;----------------------------------------------------------------------
; VTOUT: Q-Chess has drawn its picture (OUTPUT, $2370)
;----------------------------------------------------------------------
;
VTOUT   LDX     #$FF
        TXS
        CLD
        LDA     VMODE
        BNE     VO1
        JSR     NEWVT        ;after the cold start: a new game
        JMP     VTMAIN
VO1     CMP     #$01         ;Q-Chess was thinking?
        BEQ     VO2
        JMP     VTMAIN
VO2     JSR     MKTAB
        LDA     DIS1         ;FF FF FF: Q-Chess resigns
        AND     DIS2
        AND     DIS3
        CMP     #$FF
        BNE     VO3
        LDA     #STRES-STTAB
        JMP     OVER
VO3     JSR     WHATMV       ;which move did Q-Chess make?
        LDA     #$00
        STA     VMODE        ;now the player
        STA     STATUS
        LDA     #$10         ;can the player move?
        JMP     ENDCHK
;
;----------------------------------------------------------------------
; VTWARM: warm start ($2500, the ST key). While Q-Chess was thinking it
; comes here when it could not make its move (promotion without a
; captured piece)
;----------------------------------------------------------------------
;
VTWARM  LDX     #$FF
        TXS
        CLD
        LDA     VMODE
        CMP     #$01
        BNE     VTMAIN
        LDA     #STSTK-STTAB
        JMP     OVER
;
;----------------------------------------------------------------------
; VTMAIN: the player's turn
;----------------------------------------------------------------------
;
VTMAIN  LDX     #$FF
        TXS
        CLD
        LDA     #$A8         ;move stack, as WARM
        STA     SP2
        LDA     #$00
        STA     ENTN
        JSR     MKTAB
VM1     JSR     SHOWB        ;update the board
        JSR     SHOWP        ;and the panel
VMKEY   JSR     UPMOVE       ;the move being typed
        JSR     VKEY
        CMP     #'N'
        BNE     VM2
        JSR     NEWVT
        JMP     VTMAIN
VM2     CMP     #'R'
        BNE     VM3
        JSR     SCRINI
        JMP     VM1
VM3     CMP     #'Q'
        BNE     VM4
        LDX     #SCLS-STRS
        JSR     PUTS
        JMP     KIMMON
VM4     CMP     #'L'
        BNE     VM5
        INC     LEVEL        ;next level, 1-4
        LDA     LEVEL
        CMP     #$05
        BCC     VM4A
        LDA     #$01
        STA     LEVEL
VM4A    JSR     SETLEV
        JSR     SHOWP
        JMP     VMKEY
VM5     LDX     VMODE        ;game over: no more moves
        BEQ     VM6
        JMP     BADKEY
VM6     CMP     #'S'
        BNE     VM7
        JMP     SWAP
VM7     CMP     #$0D
        BNE     VM8
        JMP     ENTER
VM8     JMP     INPUT
;
BADKEY  LDA     #$07         ;BEL
        JSR     COUT
        JMP     VMKEY
;
;----------------------------------------------------------------------
; OVER: the game is over, A = status text
;----------------------------------------------------------------------
;
OVER    STA     STATUS
        LDA     #$02
        STA     VMODE
        JMP     VTMAIN
;
;----------------------------------------------------------------------
; NEWVT: a new game, the player has white
;----------------------------------------------------------------------
;
NEWVT   JSR     NEWGAM       ;the AD key: Q-Chess plays white
        LDA     #$FF         ;the DA key: exchange the sides
        EOR     COLOUR
        STA     COLOUR
        JSR     REVERS
        JSR     MKTAB
        LDA     #$00
        STA     VMODE
        STA     STATUS
        LDX     #31
NV1     STA     MOVED,X      ;nothing moved yet
        DEX
        BPL     NV1
        LDA     #$FF
        STA     EPT          ;no en passant
        STA     LPF          ;no moves yet
        STA     LCF
        STA     FRESH        ;a new game
        LDA     #$00         ;no time yet
        STA     TTIME+3
        STA     TTIME+4
        JMP     SCRINI
;
;----------------------------------------------------------------------
; SWAP: the S key. Q-Chess takes the player's pieces and moves
;----------------------------------------------------------------------
;
SWAP    LDA     FRESH        ;no move made yet?
        BEQ     SW1
        JSR     NEWGAM       ;Q-Chess plays white, with its book
        JSR     MKTAB
        JMP     SW3
SW1     LDA     #$FF         ;exchange the sides
        EOR     COLOUR
        STA     COLOUR
        JSR     REVERS
        LDA     #$FF
        STA     BOOKP        ;not in the book any more
        JSR     MKTAB
        LDX     #$0F         ;the moved flags change sides too
SW2     LDA     MOVED,X
        LDY     MOVED+$10,X
        STA     MOVED+$10,X
        TYA
        STA     MOVED,X
        DEX
        BPL     SW2
SW3     LDA     #$FF
        STA     EPT
        STA     LPF
        STA     LCF
        JSR     LABELS       ;the board turns
        JMP     THINKQ
;
;----------------------------------------------------------------------
; INPUT: the move is typed as e2e4 in ENTBUF, ENTN counts the keys
;----------------------------------------------------------------------
;
INPUT   CMP     #$08         ;BS
        BEQ     IN0
        CMP     #$5F         ;DEL (changed by VKEY)
        BEQ     IN0
        CMP     #$1B         ;ESC
        BNE     IN1
IN0     LDX     ENTN
        BEQ     IN9
        DEC     ENTN
        JMP     INOK
IN1     LDX     ENTN
        CPX     #$04         ;a whole move typed: start again
        BNE     IN2
        LDX     #$00
IN2     STA     TMP
        TXA
        AND     #$01
        BNE     IN3
        LDA     TMP          ;a letter A-H
        CMP     #'A'
        BCC     IN9
        CMP     #'I'
        BCS     IN9
        BCC     IN4
IN3     LDA     TMP          ;a digit 1-8
        CMP     #'1'
        BCC     IN9
        CMP     #'9'
        BCS     IN9
IN4     STA     ENTBUF,X
        INX
        STX     ENTN
INOK    LDA     STATUS       ;"not possible" goes away
        CMP     #STILL-STTAB
        BNE     INOK1
        LDA     #$00
        STA     STATUS
        JSR     SHOWST
INOK1   JMP     VMKEY
IN9     JMP     BADKEY
;
;----------------------------------------------------------------------
; ENTER: RETURN, check and make the player's move
;----------------------------------------------------------------------
;
ENTER   LDA     ENTN
        CMP     #$04
        BNE     IN9
        LDX     #$00         ;from square
        JSR     TYPSQ
        STA     LF
        LDX     #$02         ;to square
        JSR     TYPSQ
        STA     LT
        LDA     #$10         ;the player's side
        STA     LSIDE
        JSR     MKTAB
        JSR     LEGAL
        BCS     EN1
        LDA     #STILL-STTAB ;not possible
        STA     STATUS
        LDA     #$07
        JSR     COUT
        JMP     VTMAIN
EN1     LDA     #$00
        STA     PROIDX
        LDA     LTYPE        ;a pawn to the last rank?
        CMP     #$08
        BCC     EN5
        LDA     LT
        AND     #$70
        BNE     EN5
        LDX     #$17         ;any captured piece?
EN2     LDA     BOARD,X
        CMP     #$CC
        BEQ     EN3
        DEX
        CPX     #$11
        BCS     EN2
        LDA     #STNOP-STTAB ;no: not possible
        STA     STATUS
        JMP     VTMAIN
EN3     LDA     #STPRO-STTAB ;ask for the piece
        STA     STATUS
        JSR     SHOWST
EN3A    JSR     VKEY
        LDX     #$03
EN3B    CMP     PROKEY,X
        BEQ     EN3C
        DEX
        BPL     EN3B
        BMI     EN3E
EN3C    LDA     PROFST,X     ;first index of this piece
        TAX
EN3D    LDA     BOARD,X      ;captured?
        CMP     #$CC
        BEQ     EN4
        INX
        TXA
        AND     #$01         ;Q: one, R B N: two
        BEQ     EN3E
        CPX     #$18
        BCC     EN3D
EN3E    LDA     #$07         ;not possible: BEL
        JSR     COUT
        JMP     EN3A
EN4     STX     PROIDX
EN5     LDA     #$00
        STA     STATUS
        STA     ENTN
        JSR     DOMOVE       ;make the move
        LDA     #$00         ;can Q-Chess move?
        JMP     ENDCHK
;
;----------------------------------------------------------------------
; ENDCHK: can side A ($00 Q-Chess, $10 player) move? If not: mate or
; stalemate. Then Q-Chess thinks, or the player
;----------------------------------------------------------------------
;
ENDCHK  STA     LSIDE
        JSR     MKTAB
        JSR     ANYMOV
        BCS     EC3
        JSR     KINCHK        ;no moves: in check?
        BCC     EC1
        LDA     #STLOS-STTAB ;the player is mated
        LDX     LSIDE
        BNE     EC2
        LDA     #STWIN-STTAB ;Q-Chess is mated
        BNE     EC2
EC1     LDA     #STPAT-STTAB ;stalemate
EC2     JMP     OVER
EC3     LDA     LSIDE
        BEQ     THINKQ
        JSR     KINCHK        ;the player is in check?
        BCC     EC4
        LDA     #STCHK-STTAB
        STA     STATUS
EC4     JMP     VTMAIN
;
;----------------------------------------------------------------------
; THINKQ: Q-Chess makes its move. It ends in VTOUT
;----------------------------------------------------------------------
;
THINKQ  LDA     #$00
        STA     FRESH
        LDX     #$1F         ;save the squares of the pieces
TQ1     LDA     BOARD,X
        STA     SNAP,X
        DEX
        BPL     TQ1
        JSR     SHOWB
        LDA     #$00
        STA     STATUS
        JSR     SHOWST
        JSR     BUSY
        LDA     #$01
        STA     VMODE
        JMP     PLAY
;
;----------------------------------------------------------------------
; DOMOVE: make the player's move LF - LT with Q-Chess MOVE, castling
; and en passant as two moves, promotion as the manual's MANUAL
;----------------------------------------------------------------------
;
DOMOVE  LDA     #$00
        STA     SIDE
        LDA     LIDX
        AND     #$0F
        BNE     DM1
        LDA     LT           ;the king two squares: castling
        SEC
        SBC     LF
        CMP     #$02
        BEQ     DMKS
        CMP     #$FE
        BNE     DM3
        LDA     LF           ;the rook from the corner to the square
        AND     #$70         ;the king passed
        STA     MVF
        LDA     LF
        SEC
        SBC     #$01
        BNE     DMCA         ;(JMP)
DMKS    LDA     LF
        ORA     #$07
        STA     MVF
        LDA     LF
        CLC
        ADC     #$01
DMCA    STA     MVT
        JSR     MOVPC        ;the king
        LDA     MVF
        STA     LF
        LDA     MVT
        STA     LT
        JMP     DM3          ;then the rook
DM1     LDA     EPV          ;en passant: first take the pawn
        BMI     DM3
        LDA     LT
        PHA
        LDA     EPV
        STA     LT
        JSR     MOVPC
        LDA     EPV
        STA     LF
        PLA
        STA     LT
DM3     JSR     MOVPC        ;the move
        LDX     PROIDX       ;promotion?
        BEQ     DM4
        LDA     LT           ;the piece to the square
        STA     BOARD,X
        LDA     #$01         ;a new piece: no castling with it
        STA     MOVED,X
        LDX     LIDX         ;the pawn off the board
        LDA     #$CC
        STA     BOARD,X
        JSR     MKTAB
DM4     LDA     #$FF
        STA     EPT
        LDA     LF           ;Q-Chess needs the move as it was
        JSR     ITOD         ;typed: in DIS2, DIS3 and MSG1
        STA     DIS2
        LDA     LT
        JSR     ITOD
        STA     DIS3
        JSR     CONVIN       ;FROM, SQUARE and the text
        LDX     LIDX
        STX     EPPC         ;for en passant (EPSET)
        TXA
        AND     #$0F
        TAX
        LDA     PCHAR,X
        STA     MSG1+$17
        LDX     LTYPE        ;remember the move for the panel
        LDA     PTYPE,X
        STA     LPP
        LDA     LTYPE+1
        STA     LPF
        LDA     LTYPE+2
        STA     LPT
        RTS
;
;  MOVPC: move the piece on LF to LT (capture what is there)
;
MOVPC   JSR     MKTAB
        LDX     LF
        LDA     SQTAB,X
        STA     PIECE
        TAX
        LDA     #$01         ;it has moved
        STA     MOVED,X
        LDA     LT
        STA     SQUARE
        LDA     #$A8
        STA     SP2
        JSR     MOVE
        JMP     MKTAB
;
;----------------------------------------------------------------------
; WHATMV: find the move Q-Chess made, compare with SNAP
;----------------------------------------------------------------------
;
WHATMV  LDA     #$FF
        STA     EPT
        STA     LCF
        LDX     #$0F
WM1     LDA     BOARD,X      ;a piece of Q-Chess that moved
        CMP     SNAP,X
        BEQ     WM3
        CMP     #$CC         ;a pawn that became an officer
        BEQ     WM3
        LDA     #$01
        STA     MOVED,X
        LDA     SNAP,X
        CMP     #$CC         ;an officer back: promotion
        BEQ     WM3
        LDY     LCF          ;the first one, or the king
        BMI     WM2
        TXA
        BNE     WM3
        LDA     SNAP,X
WM2     STX     LCP
        STA     LCF
        LDA     BOARD,X
        STA     LCT
WM3     DEX
        BPL     WM1
        LDX     #$0F         ;a promotion: from the pawn's square
WM4     LDA     SNAP,X
        CMP     #$CC
        BNE     WM5
        LDA     BOARD,X
        CMP     #$CC
        BEQ     WM5
        STA     LCT          ;the new piece
WM5     DEX
        BPL     WM4
        LDX     #$0F
WM6     LDA     BOARD,X      ;the pawn went off the board
        CMP     #$CC
        BNE     WM7
        LDA     SNAP,X
        CMP     #$CC
        BEQ     WM7
        CPX     #$08
        BCC     WM7
        STA     LCF
        STX     LCP
WM7     DEX
        BPL     WM6
        LDA     LCP          ;a pawn two squares forward?
        CMP     #$08
        BCC     WM8
        LDA     LCT
        SEC
        SBC     LCF
        CMP     #$20
        BNE     WM8
        LDA     LCF          ;en passant square for the player
        CLC
        ADC     #$10
        STA     EPT
WM8     LDA     LCP
        AND     #$0F
        TAX
        LDA     PTYPE,X
        STA     LCP
        RTS
;
;----------------------------------------------------------------------
; LEGAL: is the move LF - LT legal for side LSIDE ($00 Q-Chess, $10
; player)? Carry set if it is. SQTAB must be up to date.
; Gives LIDX (piece), LTYPE (piece number 0-15, then LF, LT), EPV
; (square of a pawn taken en passant, else FF)
;----------------------------------------------------------------------
;
LEGAL   LDA     #$FF
        STA     EPV
        LDA     LF
        ORA     LT
        AND     #$88
        BNE     LGNO
        LDX     LF
        LDA     SQTAB,X      ;the piece
        BMI     LGNO
        STA     LIDX
        AND     #$10
        CMP     LSIDE        ;of this side?
        BNE     LGNO
        LDA     LIDX
        AND     #$0F
        STA     LTYPE
        LDA     LF
        STA     LTYPE+1
        LDA     LT
        STA     LTYPE+2
        LDX     LT
        LDA     SQTAB,X      ;own piece on the to square?
        BMI     LG1
        AND     #$10
        CMP     LSIDE
        BEQ     LGNO
LG1     LDA     LT
        SEC
        SBC     LF
        STA     LDIF
        LDX     LTYPE
        BEQ     LGK
        CPX     #$01
        BEQ     LGQ
        CPX     #$04
        BCC     LGR
        CPX     #$06
        BCC     LGB
        CPX     #$08
        BCC     LGN
        JMP     LGP
LGNO    CLC
        RTS
;
LGQ     LDY     #$07         ;queen: 8 directions
        BNE     LGL
LGR     LDY     #$03         ;rook: 4 directions
        BNE     LGL
LGB     LDY     #$07         ;bishop: the diagonal ones
LGB1    JSR     LINEOK
        BCS     LGSAFE
        DEY
        CPY     #$03
        BNE     LGB1
        BEQ     LGNO
LGL     JSR     LINEOK
        BCS     LGSAFE
        DEY
        BPL     LGL
        BMI     LGNO
;
LGN     LDY     #$07         ;knight
LGN1    LDA     KNDIR,Y
        CMP     LDIF
        BEQ     LGSAFE
        DEY
        BPL     LGN1
        BMI     LGNO
;
LGK     LDY     #$07         ;king
LGK1    LDA     DIRS,Y
        CMP     LDIF
        BEQ     LGSAFE
        DEY
        BPL     LGK1
        LDA     LDIF         ;castling?
        CMP     #$02
        BEQ     LGK2
        CMP     #$FE
        BNE     LGNO
LGK2    JMP     CASTCK
;
LGSAFE  JMP     SAFE
LGNOP   CLC                  ;not legal
        RTS
;
LGP     LDA     #$10         ;pawn: forward is +$10 for Q-Chess,
        LDX     LSIDE        ;-$10 for the player
        BEQ     LGP1
        LDA     #$F0
LGP1    STA     FWD
        LDX     LT
        CMP     LDIF         ;one square forward
        BNE     LGP2
        LDA     SQTAB,X
        BPL     LGNOP
        BMI     LGSAFE
LGP2    ASL     A            ;two squares forward
        CMP     LDIF
        BNE     LGP3
        LDA     SQTAB,X
        BPL     LGNOP
        LDA     LF           ;from the second rank
        CLC
        ADC     FWD
        TAX
        LDA     SQTAB,X
        BPL     LGNOP
        LDA     LF
        AND     #$70
        LDX     LSIDE
        BEQ     LGP2A
        CMP     #$60
        BEQ     LGSAFE
        BNE     LGNOP
LGP2A   CMP     #$10
        BEQ     LGSAFE
        BNE     LGNOP
LGP3    LDA     FWD          ;capture: forward and one to the side
        SEC
        SBC     #$01
        CMP     LDIF
        BEQ     LGP4
        CLC
        ADC     #$02
        CMP     LDIF
        BNE     LGNOP
LGP4    LDX     LT
        LDA     SQTAB,X
        BPL     LGSAFE       ;a piece of the other side
        LDA     LSIDE        ;en passant: only the player
        BEQ     LGNOP
        CPX     EPT
        BNE     LGNOP
        TXA                  ;the pawn is behind the to square
        SEC
        SBC     FWD
        STA     EPV
        JMP     SAFE
;
;  LINEOK: can the piece go from LF to LT in direction Y? Carry set if
;  it can (free way)
;
LINEOK   LDA     LF
LN1     CLC
        ADC     DIRS,Y
        TAX
        AND     #$88
        BNE     LN3
        CPX     LT
        BEQ     LN2
        LDA     SQTAB,X
        BPL     LN3          ;something in the way
        TXA
        JMP     LN1
LN2     SEC
        RTS
LN3     CLC
        RTS
;
;  CASTCK: castling, the king two squares on its first rank
;
CASTCK  LDA     LSIDE        ;the player only
        BEQ     CC9
        LDX     LIDX         ;the king did not move
        LDA     MOVED,X
        BNE     CC9
        LDA     LF           ;on its own first rank
        AND     #$70
        CMP     #$70
        BNE     CC9
        LDA     LF
        STA     CCSQ
        LDA     LDIF
        BMI     CC1
        LDA     LF           ;to the right: corner $x7
        ORA     #$07
        LDY     #$01
        BNE     CC2
CC1     LDA     LF           ;to the left: corner $x0
        AND     #$70
        LDY     #$FF
CC2     STA     CCRK
        STY     CCDIR
        TAX
        LDA     SQTAB,X      ;a rook of the player that did not move
        BMI     CC9
        TAX
        AND     #$0E
        CMP     #$02
        BNE     CC9
        TXA
        AND     #$10
        BEQ     CC9
        LDA     MOVED,X
        BNE     CC9
        LDA     LF           ;the squares between are empty
CC3     CLC
        ADC     CCDIR
        CMP     CCRK
        BEQ     CC4
        TAX
        LDA     SQTAB,X
        BPL     CC9
        TXA
        JMP     CC3
CC4     LDA     LF           ;the king is not in check and does not
        JSR     ATTACK       ;pass a square that is attacked
        BCS     CC9
        LDA     LF
        CLC
        ADC     CCDIR
        JSR     ATTACK
        BCS     CC9
        JMP     SAFE
CC9     CLC
        RTS
;
;  SAFE: make the move in SQTAB and look if the own king is attacked.
;  SQTAB is restored. Carry set: legal
;
SAFE    LDX     LF
        LDA     SQTAB,X
        STA     SV1
        LDX     LT
        LDA     SQTAB,X
        STA     SV2
        LDA     #$9F
        LDX     EPV
        BMI     SF1
        LDA     SQTAB,X
        STA     SV3
        LDA     #$9F
        STA     SQTAB,X
SF1     LDX     LF
        STA     SQTAB,X
        LDX     LT
        LDA     LIDX
        STA     SQTAB,X
        LDA     LTYPE        ;where is the king?
        BNE     SF2
        LDA     LT
        BPL     SF3
SF2     LDX     LSIDE        ;$00: BOARD, $10: BK
        LDA     BOARD,X
SF3     JSR     ATTACK
        PHP
        LDX     LF           ;restore SQTAB
        LDA     SV1
        STA     SQTAB,X
        LDX     LT
        LDA     SV2
        STA     SQTAB,X
        LDX     EPV
        BMI     SF4
        LDA     SV3
        STA     SQTAB,X
SF4     PLP                  ;attacked: carry set, not legal
        BCS     SF5
        SEC
        RTS
SF5     CLC
        RTS
;
;  KINCHK: carry set if the king of LSIDE is in check
;
KINCHK   LDX     LSIDE
        LDA     BOARD,X
;
;  ATTACK: carry set if square A is attacked by the other side of LSIDE
;
ATTACK  STA     ATQ
        LDY     #$07         ;knights
AT1     LDA     ATQ
        CLC
        ADC     KNDIR,Y
        JSR     OPPAT        ;type of the opponent's piece there
        CMP     #$06
        BEQ     ATYES
        CMP     #$07
        BEQ     ATYES
        DEY
        BPL     AT1
        LDY     #$07         ;king, and the first piece on the lines
AT2     LDA     ATQ
        CLC
        ADC     DIRS,Y
        JSR     OPPAT
        BEQ     ATYES        ;king
        LDA     ATQ
        STA     ATS
AT3     LDA     ATS          ;along the line
        CLC
        ADC     DIRS,Y
        STA     ATS
        TAX
        AND     #$88
        BNE     AT5
        LDA     SQTAB,X
        BMI     AT3          ;empty: go on
        TXA
        JSR     OPPAT
        BMI     AT5          ;own piece
        CMP     #$01         ;queen
        BEQ     ATYES
        CPY     #$04
        BCS     AT4
        CMP     #$02         ;rook on a straight line
        BEQ     ATYES
        CMP     #$03
        BEQ     ATYES
        BNE     AT5
AT4     CMP     #$04         ;bishop on a diagonal
        BEQ     ATYES
        CMP     #$05
        BEQ     ATYES
AT5     DEY
        BPL     AT2
        LDY     #$01         ;pawns: Q-Chess's pawns attack from
        LDX     LSIDE        ;below, the player's from above
        BEQ     AT6
        LDY     #$03
AT6     LDA     ATQ
        SEC
        SBC     PWAT,Y
        JSR     OPPAT
        BMI     AT7
        CMP     #$08
        BCS     ATYES
AT7     DEY
        TYA
        AND     #$01
        BEQ     AT6
        CLC
        RTS
ATYES   SEC
        RTS
;
;  OPPAT: A = number (0-15) of the opponent's piece on square A, Z set
;  for the king. $FF (N set) for nothing, own piece or off the board.
;  Keeps Y
;
OPPAT   TAX
        AND     #$88
        BNE     OP1
        LDA     SQTAB,X
        BMI     OP1
        TAX
        AND     #$10
        CMP     LSIDE
        BEQ     OP1
        TXA
        AND     #$0F
        RTS
OP1     LDA     #$FF
        RTS
;
;  ANYMOV: carry set if side LSIDE has a legal move
;
ANYMOV  LDA     #$0F
        STA     AMI
AM1     LDA     AMI          ;each piece
        ORA     LSIDE
        TAX
        LDA     BOARD,X
        CMP     #$CC
        BEQ     AM4
        STA     LF
        LDA     #$77         ;each square
        STA     LT
AM2     LDA     LT
        AND     #$88
        BNE     AM3
        JSR     LEGAL
        BCS     AM5
AM3     DEC     LT
        BPL     AM2
AM4     DEC     AMI
        BPL     AM1
        CLC
AM5     RTS
;
;----------------------------------------------------------------------
; SETLEV: level 1-4 (manual chapter 9)
;----------------------------------------------------------------------
;
SETLEV  LDX     #$00         ;first everything normal
SL1     LDA     LEVTB,X
        BMI     SL3
        STA     VPTR+1
        LDA     LEVTB+1,X
        STA     VPTR
        LDA     LEVTB+2,X
        LDY     #$00
        STA     (VPTR),Y
        INX
        INX
        INX
        BNE     SL1
SL3     LDX     LEVEL        ;then the changes for the level
        LDA     LEVIX-1,X
        TAX
SL4     LDA     LEVCH,X
        BMI     SL5
        STA     VPTR+1
        LDA     LEVCH+1,X
        STA     VPTR
        LDA     LEVCH+2,X
        LDY     #$00
        STA     (VPTR),Y
        INX
        INX
        INX
        BNE     SL4
SL5     RTS
;
;----------------------------------------------------------------------
; Squares: real square = rank*8+file (a1 = 0), internal square = $RF
; with Q-Chess's own pieces on rank 0
;----------------------------------------------------------------------
;
;  TYPSQ: the square typed at ENTBUF+X, internal
;
TYPSQ   LDA     ENTBUF+1,X   ;rank
        SEC
        SBC     #'1'
        ASL     A
        ASL     A
        ASL     A
        STA     TMP
        LDA     ENTBUF,X     ;file
        SEC
        SBC     #'A'
        ORA     TMP
;
;  RTOI: real square A to internal
;
RTOI    STA     TMP
        AND     #$07
        LDX     COLOUR
        BEQ     RI1
        EOR     #$07         ;Q-Chess white: files reversed
        STA     TMP2
        LDA     TMP
        AND     #$38
        ASL     A
        ORA     TMP2
        RTS
RI1     STA     TMP2         ;Q-Chess black: ranks reversed
        LDA     TMP
        AND     #$38
        EOR     #$38
        ASL     A
        ORA     TMP2
        RTS
;
;  ITOR: internal square A to real
;
ITOR    STA     TMP
        AND     #$07
        LDX     COLOUR
        BEQ     IR1
        EOR     #$07
        STA     TMP2
        LDA     TMP
        LSR     A
        AND     #$38
        ORA     TMP2
        RTS
IR1     STA     TMP2
        LDA     TMP
        LSR     A
        AND     #$38
        EOR     #$38
        ORA     TMP2
        RTS
;
;  ITOD: internal square A to the display code of Q-Chess: file in the
;  high nibble (A-F, 9 for G, 0 for H), rank 1-8 in the low nibble
;
ITOD    JSR     ITOR
        PHA
        AND     #$07
        TAX
        LDA     FILCOD,X
        STA     TMP
        PLA
        LSR     A
        LSR     A
        LSR     A
        CLC
        ADC     #$01
        ORA     TMP
        RTS
;
;----------------------------------------------------------------------
; THE SCREEN
;
;      a    b    c    d    e    f    g    h       Q-CHESS 1.0
;   8  R    N    B    Q    K    B    N    R   8   S. Henning
;   ..                                            KIM-1 VT100 version
;   1  R    N    B    Q    K    B    N    R   1   You   : White
;      a    b    c    d    e    f    g    h       Level : 2
;                                                 You   : Pawn  e2-e4
; Dark squares with the checkerboard of the DEC  I move: Pawn  e7-e5
; graphics, white pieces reversed, the player's  remark of Q-Chess
; side at the bottom                             Move 12   time, total
;                                                 Key   > _
;                                                 status, help lines
;----------------------------------------------------------------------
;
;  SCRINI: clear the screen and draw everything that does not change
;
SCRINI  LDX     #SCLS-STRS
        JSR     PUTS
        JSR     PRTXT
        LDY     #$00         ;the second line of the squares
SI1     TYA
        ASL     A
        ADC     #BROW+1
        STA     CURY
        LDA     #BCOL
        STA     CURX
        JSR     GOTO
        LDA     #$00
        STA     IDX
SI2     TYA                  ;dark: row + column odd
        EOR     IDX
        AND     #$01
        STA     SQ
        LDA     #' '
        LDX     SQ
        BEQ     SI3
        LDX     #SGRAPH-STRS
        JSR     PUTS
        LDA     #'a'         ;checkerboard in DEC graphics
SI3     LDX     #$05
SI4     JSR     COUT
        DEX
        BNE     SI4
        LDA     SQ
        BEQ     SI5
        LDX     #SASCII-STRS
        JSR     PUTS
SI5     INC     IDX
        LDA     IDX
        CMP     #$08
        BNE     SI2
        INY
        CPY     #$08
        BNE     SI1
        LDA     #$FF         ;all squares must be drawn
        LDX     #$3F
SI6     STA     SHADOW,X
        DEX
        BPL     SI6
        JMP     LABELS
;
;  SHOWB: draw the squares that changed
;
SHOWB   JSR     MKTAB
        LDY     #$3F
SB1     STY     IDX          ;screen square to real square
        TYA
        LDX     COLOUR
        BEQ     SB2
        EOR     #$07         ;player black: h1 top left
        JMP     SB3
SB2     EOR     #$38         ;player white: a8 top left
SB3     JSR     RTOI
        TAX
        LDA     SQTAB,X
        BMI     SB4
        TAX                  ;piece letter and colour
        AND     #$0F
        TAY
        TXA                  ;white: a piece of Q-Chess when it plays
        AND     #$10         ;white, of the player when it plays black
        EOR     COLOUR
        AND     #$10         ;bit 4: white
        ASL     A
        ASL     A
        ASL     A            ;bit 7: white
        ORA     PTYPE,Y
        BNE     SB5
SB4     LDA     #$00
SB5     LDY     IDX
        CMP     SHADOW,Y
        BEQ     SB6
        STA     SHADOW,Y
        STA     PIECE2
        JSR     DRAWSQ
        LDY     IDX
SB6     DEY
        BPL     SB1
        RTS
;
;  DRAWSQ: draw the first line of screen square IDX with PIECE2
;
DRAWSQ  LDA     IDX          ;row = BROW + 2 * row of squares
        LSR     A
        LSR     A
        LSR     A
        STA     SQ
        ASL     A
        ADC     #BROW
        STA     CURY
        LDA     IDX          ;column = BCOL + 5 * column
        AND     #$07
        STA     CURX
        ASL     A
        ASL     A
        ADC     CURX
        ADC     #BCOL
        STA     CURX
        JSR     GOTO
        LDA     IDX
        EOR     SQ
        AND     #$01
        BEQ     DS0
        LDX     #SGRAPH-STRS
        JSR     PUTS
        LDA     #'a'
        BNE     DS1
DS0     LDA     #' '
DS1     STA     TMP
        JSR     COUT
        LDA     PIECE2
        BEQ     DS4
        BPL     DS2
        LDX     #SREV-STRS   ;white: reversed
        JSR     PUTS
DS2     JSR     SPACE
        LDA     PIECE2
        AND     #$7F
        JSR     COUT
        JSR     SPACE
        LDA     PIECE2
        BPL     DS5
        LDX     #SNORM-STRS
        JSR     PUTS
        JMP     DS5
DS4     LDA     TMP
        JSR     COUT
        JSR     COUT
        JSR     COUT
DS5     LDA     TMP
        JSR     COUT
        CMP     #'a'
        BNE     DS6
        LDX     #SASCII-STRS
        JMP     PUTS
DS6     RTS
;
;  LABELS: file letters and rank digits, the colour of the player
;
LABELS  LDA     #BROW-1
        JSR     LB1
        LDA     #BROW+16
        JSR     LB1
        LDA     #BCOL-2
        JSR     LB4
        LDA     #BCOL+41
        JSR     LB4
        LDA     #ROWYOU
        JSR     VALPOS
        LDX     #$00
        LDA     COLOUR
        BEQ     LB0
        LDX     #$05
LB0     LDY     #$05
LB01    LDA     COLTXT,X
        JSR     COUT
        INX
        DEY
        BNE     LB01
        RTS
LB1     STA     CURY
        LDA     #BCOL+2
        STA     CURX
        LDY     #$00
LB2     JSR     GOTO
        TYA
        LDX     COLOUR
        BEQ     LB3
        EOR     #$07
LB3     CLC
        ADC     #'a'
        JSR     COUT
        LDA     CURX
        CLC
        ADC     #$05
        STA     CURX
        INY
        CPY     #$08
        BNE     LB2
        RTS
LB4     STA     CURX
        LDA     #BROW
        STA     CURY
        LDY     #$00
LB5     JSR     GOTO
        TYA
        LDX     COLOUR
        BNE     LB6
        EOR     #$07
LB6     CLC
        ADC     #'1'
        JSR     COUT
        INC     CURY
        INC     CURY
        INY
        CPY     #$08
        BNE     LB5
        RTS
;
;  SHOWP: the panel
;
SHOWP   LDA     #ROWYOU+1    ;level
        JSR     VALPOS
        LDA     LEVEL
        ORA     #'0'
        JSR     COUT
        LDA     #ROWLAS      ;the player's last move
        JSR     VALPOS
        LDY     LPP
        LDA     LPF
        LDX     LPT
        JSR     SHOWMV
        LDA     #ROWLAS+1    ;the move of Q-Chess
        JSR     VALPOS
        LDY     LCP
        LDA     LCF
        LDX     LCT
        JSR     SHOWMV
        LDA     #PCOL        ;remark of Q-Chess
        STA     CURX
        LDA     #ROWREM
        STA     CURY
        JSR     GOTO
        LDX     #$00
SPR1     LDA     SCREEN+$260,X
        LDY     LCF          ;only after a move of Q-Chess
        BPL     SPR2
        LDA     #' '
SPR2     CMP     #' '
        BCC     SP3
        CMP     #$7F
        BCC     SP4
SP3     LDA     #' '
SP4     JSR     COUT
        INX
        CPX     #27
        BNE     SPR1
        LDA     #ROWREM+1    ;move number and time
        JSR     VALPOS
        LDX     #$00
SP5     LDA     MOVBCD,X
        ORA     #'0'
        JSR     COUT
        INX
        CPX     #$03
        BNE     SP5
        LDA     #ROWREM+2
        JSR     VALPOS
        LDA     TTIME+3      ;this move: minutes
        JSR     HEX2
        LDA     #':'
        JSR     COUT
        LDA     TTIME+4      ;seconds
        JSR     HEX2
        LDX     #TXTOT-STRS  ;and the total
        JSR     PUTS
        LDA     TOTBCD
        JSR     HEX2
        LDA     TOTBCD+1
        JSR     HEX2
        LDA     #':'
        JSR     COUT
        LDA     TOTBCD+2
        JSR     HEX2
;
;  SHOWST: the status text
;
SHOWST  LDA     #PCOL
        STA     CURX
        LDA     #ROWST
        STA     CURY
        JSR     GOTO
        LDX     STATUS
        LDY     #26          ;26 long
ST1     LDA     STTAB,X
        BEQ     ST2
        INX
        BNE     ST3
ST2     LDA     #' '
ST3     JSR     COUT
        DEY
        BNE     ST1
        RTS
;
;  SHOWMV: show move A - X (internal squares) of piece Y, e.g.
;  "Knight g1-f3". A = FF: no move
;
SHOWMV  STA     MVF
        STX     MVT
        TAX
        BMI     SM3
        TYA                  ;piece name, 6 long
        AND     #$7F
        LDX     #$06
SM1     CMP     PNAMES,X
        BEQ     SM2
        DEX
        BNE     SM1
SM2     TXA
        ASL     A
        STA     TMP
        ASL     A
        ADC     TMP
        TAX
        LDY     #$06
SM2A    LDA     PNAME,X
        JSR     COUT
        INX
        DEY
        BNE     SM2A
        JSR     SPACE
        LDA     MVF
        JSR     SQOUT
        LDA     #'-'
        JSR     COUT
        LDA     MVT
        JSR     SQOUT
        JMP     SPACE
SM3     LDY     #13          ;no move: spaces
SM4     JSR     SPACE
        DEY
        BNE     SM4
        RTS
;
;  SQOUT: print internal square A, e.g. "e4"
;
SQOUT   JSR     ITOR
        PHA
        AND     #$07
        CLC
        ADC     #'a'
        JSR     COUT
        PLA
        LSR     A
        LSR     A
        LSR     A
        CLC
        ADC     #'1'
        JMP     COUT
;
;  UPMOVE: show the move being typed at "You"
;
UPMOVE  LDA     ENTN
        BNE     UM0
        LDA     TYPED        ;all keys gone: the last move again
        BEQ     UM4
        LDA     #$00
        STA     TYPED
        LDA     #ROWLAS
        JSR     VALPOS
        LDY     LPP
        LDA     LPF
        LDX     LPT
        JMP     SHOWMV
UM0     STA     TYPED
        LDA     #ROWLAS
        JSR     VALPOS
        LDX     #13
UM1     JSR     SPACE
        DEX
        BNE     UM1
        LDA     #ROWLAS
        JSR     VALPOS
        LDY     #$00
UM2     CPY     ENTN
        BEQ     UM4
        LDA     ENTBUF,Y
        ORA     #$20         ;lower case
        JSR     COUT
        CPY     #$01
        BNE     UM3
        LDA     #'-'
        JSR     COUT
UM3     INY
        BNE     UM2
UM4     RTS
;
;  HEX2: print A as two hex digits (BCD)
;
HEX2    PHA
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        JSR     HEX1
        PLA
        AND     #$0F
HEX1    ORA     #'0'
        CMP     #'9'+1
        BCC     HX1
        ADC     #$06
HX1     JMP     COUT
;
;  VALPOS: cursor to the value in row A of the panel, keeps X and Y
;
VALPOS   STA     CURY
        LDA     #VALX
        STA     CURX
        JMP     GOTO
;
;  BUSY: Q-Chess thinks: no cursor, a dash at the key prompt
;
BUSY    LDX     #SCUROF-STRS
        JSR     PUTS
        LDA     #ROWKEY
        JSR     VALPOS
        LDA     #'-'
        JMP     COUT
;
;  VTTICK: the spinner, Q-Chess calls it (DISPLY) after each move it
;  has evaluated. Returns A = 0 (no key), as the KIM-1 routine AK
;
VTTICK  TXA
        PHA
        TYA
        PHA
        INC     SPIN         ;only every 16th time, the TTY is slow
        LDA     SPIN
        AND     #$0F
        BNE     VT1
        LDA     #ROWKEY
        JSR     VALPOS
        LDA     SPIN
        LSR     A
        LSR     A
        LSR     A
        LSR     A
        AND     #$03
        TAX
        LDA     SPINCH,X
        JSR     COUT
VT1     PLA
        TAY
        PLA
        TAX
        LDA     #$00
        RTS
;
;  VKEY: wait for a key at the key prompt (the KIM-1 echoes it),
;  lower case to upper case
;
VKEY   LDA     #ROWKEY
        JSR     VALPOS
        JSR     SPACE
        JSR     GOTO
        LDX     #SCURON-STRS
        JSR     PUTS
        JSR     GETCH
        AND     #$7F
        CMP     #'a'
        BCC     KI1
        AND     #$DF
KI1     RTS
;
;  GOTO: cursor to CURX, CURY: ESC [ row ; col H. Keeps X and Y
;
GOTO    STX     SAVX
        LDA     #$1B
        JSR     COUT
        LDA     #'['
        JSR     COUT
        LDA     CURY
        JSR     DECOUT
        LDA     #$3B         ;";"
        JSR     COUT
        LDA     CURX
        JSR     DECOUT
        LDA     #'H'
        JSR     COUT
        LDX     SAVX
        RTS
;
;  DECOUT: print A (0-99) in decimal, changes X
;
DECOUT  LDX     #$2F
        SEC
DEC1    INX
        SBC     #10
        BCS     DEC1
        ADC     #$3A
        PHA
        TXA
        CMP     #'0'
        BEQ     DEC2
        JSR     COUT
DEC2    PLA
;
;  COUT: print A with OUTCH, keeps A, X and Y
;
COUT    PHA
        STX     IOX
        STY     IOY
        JSR     OUTCH
        LDX     IOX
        LDY     IOY
        PLA
        RTS
;
SPACE   LDA     #' '
        JMP     COUT
;
;  PUTS: print the string at STRS+X up to $00, changes X
;
PUTS    LDA     STRS,X
        BEQ     PUTS1
        JSR     COUT
        INX
        BNE     PUTS
PUTS1   RTS
;
;  PRTXT: print the texts: column, row, text, $00 ... $FF
;
PRTXT   LDA     #TEXTS&$FF
        STA     VPTR
        LDA     #TEXTS/256
        STA     VPTR+1
        LDY     #$00
PT1     LDA     (VPTR),Y
        BMI     PT4
        STA     CURX
        JSR     INCPTR
        LDA     (VPTR),Y
        STA     CURY
        JSR     INCPTR
        JSR     GOTO
PT2     LDA     (VPTR),Y
        BEQ     PT3
        JSR     COUT
        JSR     INCPTR
        JMP     PT2
PT3     JSR     INCPTR
        JMP     PT1
PT4     RTS
INCPTR  INC     VPTR
        BNE     INCP1
        INC     VPTR+1
INCP1   RTS
;
;----------------------------------------------------------------------
; TABLES
;----------------------------------------------------------------------
;
DIRS    .BYTE   $01,$FF,$10,$F0,$11,$EF,$0F,$F1 ;straight, diagonal
KNDIR   .BYTE   $21,$1F,$12,$0E,$DF,$E1,$EE,$F2 ;knight
PWAT    .BYTE   $F1,$EF,$0F,$11 ;where an attacking pawn stands
FILCOD  .BYTE   $A0,$B0,$C0,$D0,$E0,$F0,$90,$00 ;display code a-h
PROKEY  .TEXT   "QRBN"
PROFST  .BYTE   $11,$12,$14,$16 ;first index of Q R B N
;
;  piece number 0-15 to letter: K Q R R B B N N P*8
;
PTYPE   .TEXT   "KQRRBBNNPPPPPPPP"
PNAMES  .TEXT   " KQRBNP"
PNAME   .TEXT   "      "
        .TEXT   "King  "
        .TEXT   "Queen "
        .TEXT   "Rook  "
        .TEXT   "Bishop"
        .TEXT   "Knight"
        .TEXT   "Pawn  "
COLTXT  .TEXT   "WhiteBlack"
SPINCH  .BYTE   $7C,$2F,$2D,$5C
;
;  levels: the bytes of the manual, chapter 9
;
LEVTB   .BYTE   $26,$F9,$06,$29,$E7,$FC,$00,$C1,$08,$00,$C2,$08
        .BYTE   $00,$C3,$08,$00,$C4,$08,$29,$A6,$12,$26,$F7,$02
        .BYTE   $FF          ;normal: high byte, low byte, data
LEVIX   .BYTE   LEV1-LEVCH,LEV2-LEVCH,LEV3-LEVCH,LEV4-LEVCH
LEVCH
LEV1    .BYTE   $26,$F9,$00,$FF ;1: no forks and pins, fast
LEV2    .BYTE   $FF          ;2: normal
LEV3    .BYTE   $29,$E7,$FA,$00,$C1,$10,$00,$C2,$10,$00,$C3,$10
        .BYTE   $00,$C4,$10,$FF ;3: alternatives 1, 2 and 3
LEV4    .BYTE   $29,$A6,$23,$26,$F7,$05,$FF ;4: mate in two
;
;  status texts
;
STTAB   .BYTE   0
STCHK   .TEXT   "Check"
        .BYTE   0
STLOS   .TEXT   "Checkmate, Q-Chess wins"
        .BYTE   0
STWIN   .TEXT   "Checkmate, you win"
        .BYTE   0
STPAT   .TEXT   "Stalemate, a draw"
        .BYTE   0
STRES   .TEXT   "I resign, you win"
        .BYTE   0
STILL   .TEXT   "Move not possible"
        .BYTE   0
STPRO   .TEXT   "Promote to Q, R, B or N"
        .BYTE   0
STNOP   .TEXT   "No piece to promote to"
        .BYTE   0
STSTK   .TEXT   "Q-Chess cannot promote"
        .BYTE   0
;
;  VT100 sequences
;
STRS
SCLS    .BYTE   $1B
        .TEXT   "[0m"
        .BYTE   $1B
        .TEXT   "[2J"
        .BYTE   0
SREV    .BYTE   $1B
        .TEXT   "[7m"
        .BYTE   0
SNORM   .BYTE   $1B
        .TEXT   "[0m"
        .BYTE   0
SGRAPH  .BYTE   $1B
        .TEXT   "(0"
        .BYTE   0
SASCII  .BYTE   $1B
        .TEXT   "(B"
        .BYTE   0
SCUROF  .BYTE   $1B
        .TEXT   "[?25l"
        .BYTE   0
SCURON  .BYTE   $1B
        .TEXT   "[?25h"
        .BYTE   0
TXTOT   .TEXT   "  total "
        .BYTE   0
;
;  screen texts: column, row, text, $00 ... $FF
;
TEXTS   .BYTE   PCOL,2
        .TEXT   "Q-CHESS 1.0, S. Henning"
        .BYTE   0
        .BYTE   PCOL,3
        .TEXT   "KIM-1 VT100 version"
        .BYTE   0
        .BYTE   PCOL,ROWYOU
        .TEXT   "You   :"
        .BYTE   0
        .BYTE   PCOL,ROWYOU+1
        .TEXT   "Level :"
        .BYTE   0
        .BYTE   PCOL,ROWLAS
        .TEXT   "You   :"
        .BYTE   0
        .BYTE   PCOL,ROWLAS+1
        .TEXT   "I move:"
        .BYTE   0
        .BYTE   PCOL,ROWREM+1
        .TEXT   "Move  :"
        .BYTE   0
        .BYTE   PCOL,ROWREM+2
        .TEXT   "Time  :"
        .BYTE   0
        .BYTE   PCOL,ROWKEY
        .TEXT   "Key   >"
        .BYTE   0
        .BYTE   PCOL,18
        .TEXT   "e2e4 RET  your move"
        .BYTE   0
        .BYTE   PCOL,19
        .TEXT   "BS        back one key"
        .BYTE   0
        .BYTE   PCOL,20
        .TEXT   "N         new game"
        .BYTE   0
        .BYTE   PCOL,21
        .TEXT   "S         swap sides"
        .BYTE   0
        .BYTE   PCOL,22
        .TEXT   "L         level 1-4"
        .BYTE   0
        .BYTE   PCOL,23
        .TEXT   "R redraw  Q quit"
        .BYTE   0
        .BYTE   $FF
;
;----------------------------------------------------------------------
; VARIABLES
;----------------------------------------------------------------------
;
VMODE   .BLOCK  1            ;0 player, 1 Q-Chess thinks, 2 game over
FRESH   .BLOCK  1            ;<> 0: no move made yet
LEVEL   .BLOCK  1
STATUS  .BLOCK  1            ;status text, see STTAB
ENTN    .BLOCK  1            ;keys typed
ENTBUF  .BLOCK  4            ;the move typed
EPT     .BLOCK  1            ;en passant square for the player
LPP     .BLOCK  1            ;the player's last move: piece letter,
LPF     .BLOCK  1            ;from, to (FF: none)
LPT     .BLOCK  1
LCP     .BLOCK  1            ;the last move of Q-Chess
LCF     .BLOCK  1
LCT     .BLOCK  1
LSIDE   .BLOCK  1            ;LEGAL: $00 Q-Chess, $10 player
LF      .BLOCK  1            ;from square
LT      .BLOCK  1            ;to square
LIDX    .BLOCK  1            ;the piece
LTYPE   .BLOCK  3            ;piece number, from, to
LDIF    .BLOCK  1            ;to - from
EPV     .BLOCK  1            ;square of the pawn taken en passant
FWD     .BLOCK  1            ;pawn direction
SV1     .BLOCK  1            ;SAFE: saved SQTAB bytes
SV2     .BLOCK  1
SV3     .BLOCK  1
ATQ     .BLOCK  1            ;ATTACK: the square
ATS     .BLOCK  1
AMI     .BLOCK  1            ;ANYMOV: piece
CCSQ    .BLOCK  1            ;CASTCK
CCRK    .BLOCK  1
CCDIR   .BLOCK  1
PROIDX  .BLOCK  1            ;promotion: the new piece
MVF     .BLOCK  1
MVT     .BLOCK  1
TMP     .BLOCK  1
TMP2    .BLOCK  1
IDX     .BLOCK  1
SQ      .BLOCK  1
PIECE2  .BLOCK  1
CURX    .BLOCK  1
CURY    .BLOCK  1
SAVX    .BLOCK  1
IOX     .BLOCK  1
IOY     .BLOCK  1
SPIN    .BLOCK  1
TYPED   .BLOCK  1            ;<> 0: a move is being typed
MOVED   .BLOCK  32           ;<> 0: the piece has moved
SNAP    .BLOCK  32           ;squares before Q-Chess moves
SHADOW  .BLOCK  64           ;what is on each screen square
#ENDIF
;
        .END
