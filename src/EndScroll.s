*----------------------------------------------------------------------------
* EndScroll.s - End scroller
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
AnimScr		equ	$41ed2		; 320x272, 3 bitplanes, interleaved
ScrollScr	equ	$49e52		; 320x256 and one line of letters, 2 bitplanes

	org	$40000


*----------------------------------------------------------------------------
* The credits. Dual playfield: a scroller with 20 letters of 16x16 dots per
* line in front, and 34 small animations behind it - 14 pictures each, all
* started at a different point.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	VEC_LEVEL3.w,OldIrq
	move.l	#PartIrq,VEC_LEVEL3.w
	bra.s	Return
OldIrq:
	dc.l	0

Return:
	rts

Init:
	lea	AnimScr,a0
	moveq	#0,d1
	move.w	#$3520,d0
.loop
	move.l	d1,(a0)+
	dbf	d0,.loop
	rts
PartTime:
	dc.w	$0537

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	move.w	#$8400,CUSTOM+DMACON		; blitter nasty
	bsr.w	FadeOut
	bsr.w	Scroller
	bsr.w	Animate
	trap	#1				; music
	subq.w	#1,PartTime
	tst.w	PartTime
	bne.s	.skip
	move.w	#-1,PartDone
	move.w	#$400,CUSTOM+DMACON		; be nice again
.skip
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte
AnimNo:
	dc.w	0

*----------------------------------------------------------------------------
* Draw all the animations. Each one is one picture ahead of the last.
*----------------------------------------------------------------------------
Animate:
	lea	Places(pc),a0
	move.w	AnimNo(pc),d7
.object
	lea	AnimScr(pc),a2
	move.w	(a0)+,d0
	blt.s	.end
	add.w	d0,a2
	lea	Anims(pc),a1			; 16x16 dots, 3 bitplanes
	move.w	d7,d6
	mulu.w	#96,d6
	add.w	d6,a1
	lea	CUSTOM,a6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop
	move.l	a1,BLTAPT(a6)
	move.l	a2,BLTDPT(a6)
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#$9f00000,BLTCON0(a6)		; channels AD, D=A
	move.l	#$26,BLTAMOD(a6)
	move.w	#$c01,BLTSIZE(a6)		; (16 lines x 3 bitplanes) x 1 word
	addq.w	#1,d7
	cmpi.w	#14,d7
	bne.s	.object
	moveq	#0,d7
	bra.s	.object
.end
	addq.w	#1,AnimNo
	cmpi.w	#14,AnimNo
	bne.s	.rts
	clr.w	AnimNo
.rts
	rts
Places:						; offsets on the screen, $ffff = end
	dc.w	$0000,$027e,$04ce,$0722,$0964,$0bc2,$0e24,$106e
	dc.w	$12e4,$1534,$177e,$19ca,$1c30,$1e98,$20f2,$2330
	dc.w	$258c,$27f0,$2a52,$2c92,$2f06,$3154,$3394,$3606
	dc.w	$3850,$3a9a,$3d06,$3f6a,$41aa,$4412,$4656,$48ce
	dc.w	$4b1c,$4d62,$4fc2,$520a,$5484,$56ce,$591a,$5b84
	dc.w	$5dc4,$6024,$6290,$64e0,$6726,$6988,$6bec,$6e4c
	dc.w	$708a,$727e,$ffff
LineCount:
	dc.w	0

*----------------------------------------------------------------------------
* One dot up per frame, a new line of text every 16 frames.
*----------------------------------------------------------------------------
Scroller:
	lea	CUSTOM,a6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop
	move.l	#ScrollScr+80,BLTAPT(a6)
	move.l	#ScrollScr,BLTDPT(a6)
	move.l	#$9f00000,BLTCON0(a6)		; channels AD, D=A
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#0,BLTAMOD(a6)
	move.w	#$43e8,BLTSIZE(a6)		; 271 lines x 40 words = 2 bitplanes at once
	addq.w	#1,LineCount
	cmpi.w	#16,LineCount
	beq.s	.newLine
	rts
.newLine
	clr.w	LineCount
	moveq	#19,d7				; 20 letters
	lea	ScrollScr+256*80,a1
.char
	lea	ScrollText(pc),a0
	add.w	TextPos(pc),a0
	moveq	#0,d0
	move.b	(a0),d0
	subi.b	#32,d0
	lea	CharMap(pc),a0
	move.b	0(a0,d0.w),d0
	divu.w	#20,d0				; 20 letters per row in the font
	move.w	d0,d1
	mulu.w	#$500,d1			; 16 lines x 2 bitplanes x 40 bytes
	swap	d0
	add.w	d0,d0
	add.w	d0,d1
	lea	Font,a0
	add.w	d1,a0
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop2
	move.l	a0,BLTAPT(a6)
	move.l	a1,BLTDPT(a6)
	move.l	#$9f00000,BLTCON0(a6)		; channels AD, D=A
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#$260026,BLTAMOD(a6)
	move.w	#$801,BLTSIZE(a6)		; (16 lines x 2 bitplanes) x 1 word
	addq.w	#2,a1
	addq.w	#1,TextPos
	dbf	d7,.char
	rts
TextPos:
	dc.w	0
ScrollText:
	dc.b	"THE END IS FINALLY  "
	dc.b	"NEAR SO LET'S HAVE  "
	dc.b	"THE CREDITS...      "
	dc.b	"                    "
	dc.b	"ALL CODE BY         "
	dc.b	"             SLAMMER"
	dc.b	"                    "
	dc.b	"MUSIC BY            "
	dc.b	"                4MAT"
	dc.b	"                    "
	dc.b	"TITLEPICTURE AND    "
	dc.b	"VARIOUS FONTS BY    "
	dc.b	"               FACET"
	dc.b	"                    "
	dc.b	"MATILDE-FACES,      "
	dc.b	"STARTLOGO AND       "
	dc.b	"ENDPICTURE BY       "
	dc.b	"              XIENCE"
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"RELEASED THE 29TH OF"
	dc.b	"JUNE 1992           "
	dc.b	"                    "
	dc.b	"NOW SOMETHING VERY  "
	dc.b	"IMPORTANT!          "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"THE FOLLOWING AND NO"
	dc.b	"ONE ELSE ARE KICKASS"
	dc.b	"     MEMBERS  OF    "
	dc.b	"     * ANARCHY *    "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"     * ENGLAND *    "
	dc.b	"JUDGE DROKK * MR.BIG"
	dc.b	"KREATOR * NUKE * DAN"
	dc.b	"CRITICAL MASS * MOLE"
	dc.b	"4MAT * FACET * KREST"
	dc.b	"MYSTIK * RUSH * KRIS"
	dc.b	"       * DEL *      "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"     * DENMARK *    "
	dc.b	"    TRIX * SLASH    "
	dc.b	"  XIENCE * MAESTRO  "
	dc.b	" ICRONITE * SLAMMER "
	dc.b	"MILKSHAKE * HANNIBAL"
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"     * GERMANY *    "
	dc.b	"      * PINNY *     "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"     * FRANCE *     "
	dc.b	"RONAN * TITAN * ZOOM"
	dc.b	"NHP * BKH * CONQUEST"
	dc.b	"  MENTAL * NEPTUNE  "
	dc.b	"     * ROOKIE *     "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"THERE'S A FEW BYTES "
	dc.b	"LEFT HERE SO LET'S  "
	dc.b	"SING A SONG...      "
	dc.b	"                    "
	dc.b	"OG DET VAR SYD FOR  "
	dc.b	"KOEGE, DER MOEDTE   "
	dc.b	"JEG EN NOEGEN MAND. "
	dc.b	"HAN RAABTE PAA EN   "
	dc.b	"SKOEGE, HAN VAR PAA "
	dc.b	"GRAADENS RAND!      "
	dc.b	"HAN VILLE HA' KOERT "
	dc.b	"SVINET A'! JA, DEN  "
	dc.b	"SKU' HA' HVA' DEN   "
	dc.b	"KU' TA'!            "
	dc.b	"MED PORNO OG POTENS!"
	dc.b	"DEN NOEGNE MAND HED "
	dc.b	"QUACKBUSTER         "
	dc.b	"                    "
	dc.b	"SJOV MED DIG!       "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"                    "
	dc.b	"                    "
ScrollEnd:
	dc.b	$00
CharMap:					; ASCII-32 -> letter
	dc.b	$1f,$1d,$1f,$1f,$1f,$1f,$1f,$1c,$1f,$1f,$1e,$1f,$1b,$1f,$1a,$1f
	dc.b	$29,$20,$21,$22,$23,$24,$25,$26,$27,$28,$1f,$1f,$1f,$1f,$1f,$1f
	dc.b	$1f,$00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0a,$0b,$0c,$0d,$0e
	dc.b	$0f,$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1f,$1f,$1f,$1f,$1f
	dc.b	$00

*----------------------------------------------------------------------------
* The last 20 frames: fade out.
*----------------------------------------------------------------------------
FadeOut:
	cmpi.w	#20,PartTime
	bgt.s	FadeRts
	lea	PalRegs(pc),a0
	moveq	#9,d7
.loop
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop

FadeRts:
	rts

FadeColour:
	move.w	d0,d2
	move.w	d1,d3
	lsr.w	#8,d2
	lsr.w	#8,d3
	cmp.w	d2,d3
	beq.w	.skip2
	blt.w	.skip
	addi.w	#$100,d0
	bra.w	.skip2
.skip
	subi.w	#$100,d0
.skip2
	move.w	d0,d2
	move.w	d1,d3
	lsr.w	#4,d2
	lsr.w	#4,d3
	andi.w	#$f,d2
	andi.w	#$f,d3
	cmp.w	d2,d3
	beq.w	.skip4
	blt.w	.skip3
	addi.w	#16,d0
	bra.w	.skip4
.skip3
	subi.w	#16,d0
.skip4
	move.w	d0,d2
	move.w	d1,d3
	andi.w	#$f,d2
	andi.w	#$f,d3
	cmp.w	d2,d3
	beq.w	.skip6
	blt.w	.skip5
	addq.w	#1,d0
	bra.w	.skip6
.skip5
	subq.w	#1,d0
.skip6
	rts
Copper:
	dc.w	SPR0PTH,$0000
	dc.w	SPR0PTL,$0000
	dc.w	SPR1PTH,$0000
	dc.w	SPR1PTL,$0000
	dc.w	SPR2PTH,$0000
	dc.w	SPR2PTL,$0000
	dc.w	SPR3PTH,$0000
	dc.w	SPR3PTL,$0000
	dc.w	SPR4PTH,$0000
	dc.w	SPR4PTL,$0000
	dc.w	SPR5PTH,$0000
	dc.w	SPR5PTL,$0000
	dc.w	SPR6PTH,$0000
	dc.w	SPR6PTL,$0000
	dc.w	SPR7PTH,$0000
	dc.w	SPR7PTL,$0000
	dc.w	DIWSTRT,$2c81
	dc.w	DIWSTOP,$2cc1
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	COLOR00,$0103
	dc.w	COLOR01
PalRegs:
	dc.w	$0fff
	dc.w	COLOR02,$0fbf
	dc.w	COLOR03,$0e9f
	dc.w	COLOR04,$0b3f
	dc.w	COLOR05,$070b
	dc.w	COLOR06,$0307
	dc.w	COLOR07,$0204
	dc.w	COLOR09,$0bac
	dc.w	COLOR10,$0fff
	dc.w	COLOR11,$0739
	dc.w	$1001,$fffe			; wait line 16
	dc.w	BPL1PTH,AnimScr>>16,BPL1PTL,AnimScr&$ffff
	dc.w	BPL3PTH,$0004
	dc.w	BPL3PTL,$1efa
	dc.w	BPL5PTH,$0004
	dc.w	BPL5PTL,$1f22
	dc.w	BPL2PTH,ScrollScr>>16,BPL2PTL,ScrollScr&$ffff
	dc.w	BPL4PTH,$0004
	dc.w	BPL4PTL,$9e7a
	dc.w	BPL1MOD,$0050
	dc.w	BPL2MOD,$0028
	dc.w	BPLCON0,$5600			; 5 bitplanes, dual playfield
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0064
	dc.w	$ffff,$fffe			; end of list
	dc.w	BLTDDAT,$0fff
	dc.w	$0fbf,$0e9f			; skip if beyond line 15
	dc.w	$0b3f,$070b			; skip if beyond line 11
	dc.w	$0307,$0204
Anims:						; 14 x 16x16, 3 bitplanes, interleaved
	incbin	"data/EndAnims.raw"		; 1352 bytes
Font:						; 16x16, 2 bitplanes, 20 in a row
	incbin	"data/EndScroll.font.raw"	; 3840 bytes
