*----------------------------------------------------------------------------
* BlendVectorI.s - Blend vectors, part one
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
Sprites		equ	$61d2e		; 8 sprites, 16x96 dots each
ShapeBuf	equ	$6296e		; 320x100, one bitplane: the polygon of this frame
Screen		equ	$6390e		; 320x256, 4 bitplanes, interleaved
Carry1		equ	$6d90e		; carry of the addition ...
Carry2		equ	$6e8ae		; ... the two buffers take turns

	org	$60000


*----------------------------------------------------------------------------
* A single flat polygon rotates in a tiny 160x100 buffer. Every frame it is
* not DRAWN on the screen, it is ADDED to it: the four bitplanes of the screen
* are a 4 bit counter for every dot, and the blitter does the addition. The
* longer the polygon stays over a dot, the brighter the dot gets. The screen
* is never cleared, and when a counter runs over from 15 to 0 nobody notices
* because the colours are cycling.
*
* The text is written with eight sprites, so it does not disturb the counters.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,$6c
	rts

Init:
	move.w	TextPos(pc),d0
	move.w	TextPos+2(pc),d1
	bsr.w	SetTextPos
	rts

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	bsr.w	Director
	move.w	NewScene(pc),d0			; new scene? then the time was used for clearing
	bne.w	.skip
	bsr.w	ClearShape			; ShapeBuf
	trap	#1				; music
	bsr.w	RotateDraw			; rotate and draw
	bsr.w	FillShape			; fill
	bsr.w	AddAngles
	bsr.w	MoveShape			; add it to the screen
	bsr.w	CycleColours
.skip
	clr.w	NewScene
	bsr.w	TextWriter
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

*----------------------------------------------------------------------------
* Make the two control words of a sprite. d0 = x, d1 = y, a0 = sprite.
*----------------------------------------------------------------------------
SetSprite:
	addi.w	#129,d0
	addi.w	#44,d1
	moveq	#0,d3				; d4 collects the bits that don't fit
	moveq	#0,d4
	move.w	d0,d2
	roxr.w	#1,d4
	roxr.w	#1,d2
	bcc.w	.skip
	roxr.w	#1,d4
	bset.l	#0,d3
.skip
	move.w	d1,-(sp)
	ror.w	#8,d1
	roxr.b	#1,d1
	bcc.w	.skip2
	bset.l	#2,d3
	roxr.w	#1,d4
.skip2
	or.w	d1,d2
	move.w	(sp)+,d1
	addi.w	#98,d1				; 96 lines high (and 2 too many)
	subq.w	#2,d1
	ror.w	#8,d1
	roxr.b	#1,d1
	bcc.w	.skip3
	roxr.w	#1,d4
	bset.l	#1,d3
.skip3
	or.w	d1,d3
	move.w	d2,(a0)+
	move.w	d3,(a0)+
	rts

*----------------------------------------------------------------------------
* Place all eight sprites side by side: a text window of 128x96 dots.
*----------------------------------------------------------------------------
SetTextPos:
	lea	Sprites(pc),a0
	moveq	#7,d2
.loop
	movem.l	d0-d2/a0,-(sp)
	bsr.w	SetSprite
	movem.l	(sp)+,d0-d2/a0
	lea	$188(a0),a0			; 392 bytes per sprite
	addi.w	#16,d0
	dbf	d2,.loop
	rts

*============================================================================
* THE TEXT WRITER. 21 x 12 letters of 6x8 dots on 8 sprites. Every letter is
* EORed into the sprites three times - on, off, on - and that's the flicker you
* see when a letter arrives.
*============================================================================
WrState:					; 0 print, 1 off again, 2 on again
	dc.w	0
WrDelay1:
	dc.w	0
WrDelay2:
	dc.w	0
WrX:						; 0-20
	dc.w	0
WrY:						; 0-11
	dc.w	0
WrSpace:					; <>0: the last letter was a space
	dc.w	0
WrPage:
	dc.w	0

TextWriter:
	cmpi.w	#12,WrY				; page full?
	beq.w	WipePage
	move.w	WrState(pc),d0
	beq.w	WrPrint
	cmpi.w	#1,d0
	beq.w	WrOff
	cmpi.w	#2,d0
	beq.w	WrOnAgain
	rts
WipeLine:
	dc.w	0

*----------------------------------------------------------------------------
* Wipe the page: clear two lines of all sprites per frame, from the top.
*----------------------------------------------------------------------------
WipePage:
	lea	Sprites+4(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+396(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+788(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+1180(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+1572(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+1964(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+2356(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+2748(pc),a0
	bsr.w	WipeSprite
	addi.w	#8,WipeLine
	cmpi.w	#$180,WipeLine
	bne.w	.skip
	clr.w	WrX
	clr.w	WrDelay1
	clr.w	WrDelay2
	clr.w	WrSpace
	clr.w	WipeLine
	addq.w	#1,WrPage
	lea	TextPages(pc),a0
	move.w	WrPage(pc),d0
	mulu.w	#252,d0				; 252 letters per page
	tst.w	0(a0,d0.w)			; $ffff after the last page ...
	bgt.w	.skip
	clr.w	WrPage				; ... start with the first one
.skip
	lea	TextPos(pc),a0			; new position
	move.w	WrPage(pc),d0
	add.w	d0,d0
	add.w	d0,d0
	add.w	d0,a0
	move.w	(a0)+,d0
	move.w	(a0)+,d1
	bsr.w	SetTextPos
	rts

WipeSprite:
	add.w	WipeLine(pc),a0
	clr.l	(a0)+
	clr.l	(a0)+
	rts

WrOnAgain:
	move.w	WrDelay2(pc),d0
	beq.w	.skip
	subq.w	#1,WrDelay2
	rts
.skip
	bsr.w	PrintChar
	addq.w	#1,WrX
	cmpi.w	#21,WrX
	bne.w	.skip2
	clr.w	WrX
	addq.w	#1,WrY
.skip2
	clr.w	WrState
	move.w	#0,WrDelay1
	rts

WrOff:
	bsr.w	PrintChar
	move.w	#2,WrState
	move.w	#1,WrDelay2
	rts

WrPrint:
	move.w	WrDelay1(pc),d0
	beq.w	.skip
	subq.w	#1,WrDelay1
	rts
.skip
	bsr.w	PrintChar
	move.w	WrSpace(pc),d0
	beq.w	.skip2
	clr.w	WrSpace				; spaces don't take any time
	addq.w	#1,WrX
	cmpi.w	#21,WrX
	bne.w	.skip
	clr.w	WrX
	addq.w	#1,WrY
	cmpi.w	#12,WrY
	bne.w	.skip
	rts
.skip2
	move.w	#1,WrState
	rts

*----------------------------------------------------------------------------
* EOR a letter into the sprites. It can touch two of them.
*----------------------------------------------------------------------------
PrintChar:
	move.w	WrX(pc),d0
	move.w	WrY(pc),d1
	move.w	d1,d2
	mulu.w	#21,d2				; page*252 + y*21 + x
	add.w	d0,d2
	lea	TextPages(pc),a0
	move.w	WrPage(pc),d7
	mulu.w	#252,d7
	add.w	d7,a0
	moveq	#0,d3
	move.b	0(a0,d2.w),d3
	subi.w	#32,d3
	bne.w	.print
	move.w	#1,WrSpace
	rts
.print
	lea	CharMap(pc),a0			; ASCII -> position in the font
	move.b	0(a0,d3.w),d3
	divu.w	#40,d3				; 40 letters per row
	move.w	d3,d2
	mulu.w	#640,d2
	swap	d3
	add.w	d3,d2
	lea	SpriteFont(pc),a0
	add.w	d2,a0
	mulu.w	#6,d0				; 6 dots per letter
	mulu.w	#8,d1
	move.w	d0,d2
	lsr.w	#4,d2
	mulu.w	#$188,d2			; which sprite?
	add.w	d1,d1
	add.w	d1,d1
	addq.w	#4,d1
	lea	Sprites(pc),a1
	add.w	d1,a1
	add.w	d2,a1
	andi.w	#$f,d0				; ... and which dot
	moveq	#15,d7				; 8 lines x 2 bitplanes
.loop
	moveq	#0,d1
	move.b	(a0),d1
	lsl.w	#8,d1
	ror.l	d0,d1
	eor.w	d1,(a1)
	swap	d1
	eor.w	d1,$188(a1)			; the rest goes to the next sprite
	lea	2(a1),a1
	lea	$28(a0),a0
	dbf	d7,.loop
	rts
CharMap:
	dc.b	$4f,$24,$25,$4f,$4f,$4f,$4f,$49
	dc.b	$28,$29,$4f,$46,$27,$45,$26,$48
	dc.b	$23,$1a,$1b,$1c,$1d,$1e,$1f,$20
	dc.b	$21,$22,$4f,$4f,$4f,$47,$4f,$2a
	dc.b	$4f,$00,$01,$02,$03,$04,$05,$06
	dc.b	$07,$08,$09,$0a,$0b,$0c,$0d,$0e
	dc.b	$0f,$10,$11,$12,$13,$14,$15,$16
	dc.b	$17,$18,$19,$4f,$4f,$4f,$4f,$4f
	dc.b	$4f,$2b,$2c,$2d,$2e,$2f,$30,$31
	dc.b	$32,$33,$34,$35,$36,$37,$38,$39
	dc.b	$3a,$3b,$3c,$3d,$3e,$3f,$40,$41
	dc.b	$42,$43,$44,$4f,$4f,$4f,$4f,$4f
TextPos:					; x,y of every page
	dc.w	$0014,$0014
	dc.w	$00c8,$0050
	dc.w	$0032,$0096
	dc.w	$0064,$0064
	dc.w	$0046,$003c
TextPages:
	dc.b	"                     "
	dc.b	"I bet you have seen  "
	dc.b	"this before!         "
	dc.b	"                     "
	dc.b	"Actually I like it   "
	dc.b	"because its one of   "
	dc.b	"the more innovative  "
	dc.b	"ones.                "
	dc.b	"                     "
	dc.b	"Anyway! It was in    "
	dc.b	"XMAS 91..            "
	dc.b	"                     "
	dc.b	"ÿÿÿÿ"

*============================================================================
* Move the polygon on a sine path and add it to the screen.
*============================================================================
MoveShape:
	lea	Sine(pc),a0
	lea	Cosine(pc),a1
	add.w	PathX(pc),a0
	add.w	PathY(pc),a1
	move.w	(a0),d0
	move.w	(a1),d1
	ext.l	d0
	ext.l	d1
	divs.w	#$1a9,d0			; amplitude 32767/425 = 77 dots
	divs.w	#$1a9,d1
	addi.l	#110,d0
	addi.l	#78,d1
	bsr.w	AddShape
	move.w	PathXAdd(pc),d0
	add.w	d0,PathX
	move.w	PathYAdd(pc),d0
	add.w	d0,PathY
	andi.w	#$7ff,PathX
	andi.w	#$7ff,PathY
	rts
PathX:
	dc.w	0
PathY:
	dc.w	0
PathXAdd:
	dc.w	0
PathYAdd:
	dc.w	0
NewScene:
	dc.w	0
SceneTime:
	dc.w	$0001

*----------------------------------------------------------------------------
* Every 224 frames: new path and new rotation from the table, clean screen.
*----------------------------------------------------------------------------
Director:
	move.w	NewScene(pc),d0
	bne.w	.skip
	subq.w	#1,SceneTime
	beq.w	.skip2
.skip
	rts
.skip2
	lea	Scenes(pc),a0
	add.w	ScenePos(pc),a0
	move.w	(a0)+,PathXAdd
	bge.w	.newScene
	move.w	#1,PartDone.w			; end of table - next part, please
	rts
.newScene
	move.w	(a0)+,PathYAdd
	move.w	(a0)+,TurnX
	move.w	(a0)+,TurnY
	move.w	(a0)+,TurnZ
	move.w	(a0)+,AngleX
	move.w	(a0)+,AngleY
	move.w	(a0)+,AngleZ
	clr.w	PathX
	clr.w	PathY
	move.w	#224,SceneTime
	addi.w	#16,ScenePos
	move.w	#1,NewScene
	lea	CUSTOM,a6
	move.l	#Screen,d0
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTDPT(a6)
	move.w	#0,BLTDMOD(a6)
	move.w	#0,BLTCON1(a6)
	move.w	#$100,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$8028,BLTSIZE(a6)		; 512 lines x 40 words: all four bitplanes (and more)
	rts
StrayRts:					; an extra RTS
	dc.w	$4e75
ScenePos:
	dc.w	0

*----------------------------------------------------------------------------
* path speed x,y, rotation speed x 3, start angles x 3
*----------------------------------------------------------------------------
Scenes:
	dc.w	$040a,$020a,$0000,$0000,$000a,$0000,$0000,$0000
	dc.w	$0014,$0014,$0000,$0000,$03d8,$0000,$0000,$0000
	dc.w	$ffff

*============================================================================
* THE BLEND.  Add the polygon to the counters.
*   d0,d1 = position      A = the bit to add, B = bitplane of the screen
*   carry    = A AND B    (minterm $c0)
*   bitplane = A XOR B    (minterm $3c)
* The carry is then added to the next bitplane, and so on. 7 blits of 100x128
* dots altogether. The first carry must be shifted into place, afterwards it is
* already where it should be: that's why the shift is masked out of d2 and d4.
*============================================================================
AddShape:
	move.w	d0,d2
	lsr.w	#4,d0
	add.w	d0,d0
	andi.w	#$f,d2
	mulu.w	#160,d1				; 4 bitplanes x 40 bytes
	ext.l	d0
	add.l	d0,d1
	lea	Screen(pc),a0
	lea	0(a0,d1.l),a0
	ror.w	#4,d2				; shift A by x AND 15
	addi.w	#$d00,d2			; channels A, B and D
	move.w	d2,d4
	addi.w	#60,d2				; $3c: XOR
	addi.w	#192,d4				; $c0: AND
	swap	d2
	clr.w	d2
	swap	d4
	clr.w	d4
	lea	CUSTOM,a6
	moveq	#-1,d3				; last word mask 0: A is shifted into it
	clr.w	d3
; bitplane 1: carry = shape AND plane
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	#ShapeBuf,BLTAPT(a6)
	move.l	a0,BLTBPT(a6)
	move.l	#Carry1,BLTDPT(a6)
	move.l	#$180018,BLTAMOD(a6)
	move.w	#$90,BLTBMOD(a6)
	move.l	d4,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	#$1908,BLTSIZE(a6)		; 100 lines x 8 words
; plane = shape XOR plane
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop2
	move.l	#ShapeBuf,BLTAPT(a6)
	move.l	a0,BLTBPT(a6)
	move.l	a0,BLTDPT(a6)
	move.l	#$180090,BLTAMOD(a6)
	move.w	#$90,BLTBMOD(a6)
	move.l	d2,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	#$1908,BLTSIZE(a6)		; 100 lines x 8 words
	lea	$28(a0),a0			; next bitplane
	andi.l	#$fff0000,d2			; no more shifting
	andi.l	#$fff0000,d4
.loop3
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop3
	move.l	#Carry1,BLTAPT(a6)
	move.l	a0,BLTBPT(a6)
	move.l	#Carry2,BLTDPT(a6)
	move.l	#$180018,BLTAMOD(a6)
	move.w	#$90,BLTBMOD(a6)
	move.l	d4,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	#$1908,BLTSIZE(a6)		; 100 lines x 8 words
.loop4
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop4
	move.l	#Carry1,BLTAPT(a6)
	move.l	a0,BLTBPT(a6)
	move.l	a0,BLTDPT(a6)
	move.l	#$180090,BLTAMOD(a6)
	move.w	#$90,BLTBMOD(a6)
	move.l	d2,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	#$1908,BLTSIZE(a6)		; 100 lines x 8 words
	lea	$28(a0),a0
.loop5
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop5
	move.l	#Carry2,BLTAPT(a6)
	move.l	a0,BLTBPT(a6)
	move.l	#Carry1,BLTDPT(a6)
	move.l	#$180018,BLTAMOD(a6)
	move.w	#$90,BLTBMOD(a6)
	move.l	d4,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	#$1908,BLTSIZE(a6)		; 100 lines x 8 words
.loop6
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop6
	move.l	#Carry2,BLTAPT(a6)
	move.l	a0,BLTBPT(a6)
	move.l	a0,BLTDPT(a6)
	move.l	#$180090,BLTAMOD(a6)
	move.w	#$90,BLTBMOD(a6)
	move.l	d2,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	#$1908,BLTSIZE(a6)		; 100 lines x 8 words
	lea	$28(a0),a0
.loop7
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop7
	move.l	#Carry1,BLTAPT(a6)
	move.l	a0,BLTBPT(a6)
	move.l	#Carry2,BLTDPT(a6)
	move.l	#$180018,BLTAMOD(a6)
	move.w	#$90,BLTBMOD(a6)
	move.l	d4,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	#$1908,BLTSIZE(a6)		; 100 lines x 8 words
.loop8
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop8
	move.l	#Carry1,BLTAPT(a6)
	move.l	a0,BLTBPT(a6)
	move.l	a0,BLTDPT(a6)
	move.l	#$180090,BLTAMOD(a6)
	move.w	#$90,BLTBMOD(a6)
	move.l	d2,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	#$1908,BLTSIZE(a6)		; 100 lines x 8 words
	lea	-$78(a0),a0			; bitplane 4: only XOR. 15+1 = 0!
.loop9
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop9
	move.l	#Carry2,BLTAPT(a6)
	move.l	a0,BLTBPT(a6)
	move.l	a0,BLTDPT(a6)
	move.l	#$180090,BLTAMOD(a6)
	move.w	#$90,BLTBMOD(a6)
	move.l	d2,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	#$1908,BLTSIZE(a6)		; 100 lines x 8 words
	rts

*============================================================================
* Rotate the points around three axes, project them, draw the outline.
*============================================================================
RotateDraw:
	lea	Points(pc),a5
	lea	Projected(pc),a6		; projected points
	lea	Sine(pc),a0
	lea	Cosine(pc),a1
	move.w	AngleZ(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a2				; a2 = sin and cos of the first angle ...
	move.w	AngleX(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a3				; ... a3 the second ...
	move.w	AngleY(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a4				; ... a4 the third
.loop
	move.w	(a5)+,d5
	cmpi.w	#$d8f0,d5			; -10000 = end of points
	beq.w	DrawOutline
	move.w	(a5)+,d6
	move.w	(a5)+,d7
; x' = x*cos - y*sin,  y' = x*sin + y*cos
	move.l	a2,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	move.w	d1,d3
	muls.w	d6,d0
	muls.w	d5,d1
	swap	d0
	swap	d1
	sub.w	d0,d1
	add.w	d1,d1
	muls.w	d5,d2
	muls.w	d3,d6
	swap	d2
	swap	d6
	add.w	d2,d6
	add.w	d6,d6
	move.w	d1,d5
; the same with y and z
	move.l	a3,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	move.w	d1,d3
	muls.w	d6,d0
	muls.w	d7,d1
	swap	d0
	swap	d1
	sub.w	d0,d1
	add.w	d1,d1
	muls.w	d7,d2
	muls.w	d3,d6
	swap	d2
	swap	d6
	add.w	d2,d6
	add.w	d6,d6
	move.w	d1,d7
; ... and with x and z
	move.l	a4,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	move.w	d1,d3
	muls.w	d7,d0
	muls.w	d5,d1
	swap	d0
	swap	d1
	sub.w	d0,d1
	add.w	d1,d1
	muls.w	d5,d2
	muls.w	d3,d7
	swap	d2
	swap	d7
	add.w	d2,d7
	add.w	d7,d7
	move.w	d1,d5
; perspective: 256 * x / (z + 1150)
	moveq	#8,d4
	ext.l	d5
	ext.l	d6
	asl.l	d4,d5
	asl.l	d4,d6
	addi.w	#$47e,d7
	divs.w	d7,d5
	divs.w	d7,d6
	addi.w	#50,d5				; centre of the buffer
	addi.w	#50,d6
	movem.w	d5-d6,(a6)
	lea	4(a6),a6
	bra.w	.loop
PtPad:
	ds.w	20

DrawOutline:
	lea	Projected(pc),a1
	lea	CUSTOM,a6
; four corners - four lines
	movem.w	(a1),d0-d3
	bsr.w	DrawLine
	lea	4(a1),a1
	movem.w	(a1),d0-d3
	bsr.w	DrawLine
	lea	4(a1),a1
	movem.w	(a1),d0-d3
	bsr.w	DrawLine
	lea	4(a1),a1
	movem.w	(a1),d0-d1
	lea	Projected(pc),a1
	movem.w	(a1),d2-d3
	bsr.w	DrawLine
	rts

*----------------------------------------------------------------------------
* These two are never called. They patch the table of octants and the minterm
* in DrawLine: +2 sets the ONEDOT bit and $4a is XOR, for filling. The other
* way round the lines are ordinary lines, for a wireframe version.
*----------------------------------------------------------------------------
LinesNormal:
	lea	Octants(pc),a0
	moveq	#7,d0
.loop
	subq.b	#2,(a0)+
	dbf	d0,.loop
	move.w	#$fa,LineMinterm
	rts

LinesForFill:
	lea	Octants(pc),a0
	moveq	#7,d0
.loop
	addq.b	#2,(a0)+
	dbf	d0,.loop
	move.w	#$4a,LineMinterm
	rts

FillShape:
	move.l	#ShapeBuf,d0
	addi.l	#$f84,d0			; last word of the buffer, it fills backwards
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTAPT(a6)
	move.l	d0,BLTDPT(a6)
	move.l	#$9f00012,BLTCON0(a6)		; channels AD, D=A
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#$1a001a,BLTAMOD(a6)
	move.w	#$1907,BLTSIZE(a6)		; 100 lines x 7 words
	rts

AddAngles:
	lea	AngleX(pc),a0
	lea	TurnX(pc),a1
	move.w	(a1)+,d0
	add.w	d0,(a0)
	andi.w	#$3ff,(a0)+
	move.w	(a1)+,d0
	add.w	d0,(a0)
	andi.w	#$3ff,(a0)+
	move.w	(a1),d0
	add.w	d0,(a0)
	andi.w	#$3ff,(a0)+
	rts
AnglePad:
	dc.w	$0000,$0000,$4e75

*----------------------------------------------------------------------------
* 1024 steps per turn. Sine has only the first quarter - it runs on into
* Cosine, which is the same curve a quarter later.
*----------------------------------------------------------------------------
Sine:
	dc.w	-1,201,402,603,804,1005,1206,1406
	dc.w	1607,1808,2009,2209,2410,2610,2811,3011
	dc.w	3211,3411,3611,3811,4011,4210,4409,4609
	dc.w	4807,5006,5205,5403,5601,5799,5997,6195
	dc.w	6392,6589,6786,6983,7179,7375,7571,7766
	dc.w	7961,8156,8351,8545,8739,8933,9126,9319
	dc.w	9511,9704,9895,10087,10278,10469,10659,10849
	dc.w	11039,11228,11416,11605,11792,11980,12167,12353
	dc.w	12539,12725,12910,13094,13278,13462,13645,13827
	dc.w	14009,14191,14372,14552,14732,14911,15090,15268
	dc.w	15446,15623,15799,15975,16151,16325,16499,16673
	dc.w	16845,17017,17189,17360,17530,17700,17868,18037
	dc.w	18204,18371,18537,18703,18867,19031,19195,19357
	dc.w	19519,19680,19841,20000,20159,20317,20475,20631
	dc.w	20787,20942,21096,21250,21402,21554,21705,21855
	dc.w	22005,22153,22301,22448,22594,22739,22884,23027
	dc.w	23170,23311,23452,23592,23731,23869,24007,24143
	dc.w	24279,24413,24547,24680,24811,24942,25072,25201
	dc.w	25329,25456,25582,25707,25832,25955,26077,26198
	dc.w	26319,26438,26556,26673,26790,26905,27019,27132
	dc.w	27245,27356,27466,27575,27683,27790,27896,28001
	dc.w	28105,28208,28310,28410,28510,28609,28706,28803
	dc.w	28898,28992,29085,29177,29268,29358,29447,29534
	dc.w	29621,29706,29791,29874,29956,30037,30117,30195
	dc.w	30273,30349,30424,30498,30571,30643,30714,30783
	dc.w	30852,30919,30985,31050,31113,31176,31237,31297
	dc.w	31356,31414,31470,31526,31580,31633,31685,31736
	dc.w	31785,31833,31880,31926,31971,32014,32057,32098
	dc.w	32137,32176,32213,32250,32285,32318,32351,32382
	dc.w	32412,32441,32469,32495,32521,32545,32567,32589
	dc.w	32609,32628,32646,32663,32678,32692,32705,32717
	dc.w	32728,32737,32745,32752,32757,32761,32765,32766
Cosine:
	dc.w	32767,32766,32765,32761,32757,32752,32745,32737
	dc.w	32728,32717,32705,32692,32678,32663,32646,32628
	dc.w	32609,32589,32567,32545,32521,32495,32469,32441
	dc.w	32412,32382,32351,32318,32285,32250,32213,32176
	dc.w	32137,32098,32057,32014,31971,31926,31880,31833
	dc.w	31785,31736,31685,31633,31580,31526,31470,31414
	dc.w	31356,31297,31237,31176,31113,31050,30985,30919
	dc.w	30852,30783,30714,30643,30571,30498,30424,30349
	dc.w	30273,30195,30117,30037,29956,29874,29791,29706
	dc.w	29621,29534,29447,29358,29268,29177,29085,28992
	dc.w	28898,28803,28706,28609,28510,28410,28310,28208
	dc.w	28105,28001,27896,27790,27683,27575,27466,27356
	dc.w	27245,27132,27019,26905,26790,26673,26556,26438
	dc.w	26319,26198,26077,25955,25832,25707,25582,25456
	dc.w	25329,25201,25072,24942,24811,24680,24547,24413
	dc.w	24279,24143,24007,23869,23731,23592,23452,23311
	dc.w	23170,23027,22884,22739,22594,22448,22301,22153
	dc.w	22005,21855,21705,21554,21402,21250,21096,20942
	dc.w	20787,20631,20475,20317,20159,20000,19841,19680
	dc.w	19519,19357,19195,19031,18867,18703,18537,18371
	dc.w	18204,18037,17868,17700,17530,17360,17189,17017
	dc.w	16845,16673,16499,16325,16151,15975,15799,15623
	dc.w	15446,15268,15090,14911,14732,14552,14372,14191
	dc.w	14009,13827,13645,13462,13278,13094,12910,12725
	dc.w	12539,12353,12167,11980,11792,11605,11416,11228
	dc.w	11039,10849,10659,10469,10278,10087,9895,9704
	dc.w	9511,9319,9126,8933,8739,8545,8351,8156
	dc.w	7961,7766,7571,7375,7179,6983,6786,6589
	dc.w	6392,6195,5997,5799,5601,5403,5205,5006
	dc.w	4807,4609,4409,4210,4011,3811,3611,3411
	dc.w	3211,3011,2811,2610,2410,2209,2009,1808
	dc.w	1607,1406,1206,1005,804,603,402,201
	dc.w	-1,-202,-403,-604,-805,-1006,-1207,-1407
	dc.w	-1608,-1809,-2010,-2210,-2411,-2611,-2812,-3012
	dc.w	-3212,-3412,-3612,-3812,-4012,-4211,-4410,-4610
	dc.w	-4808,-5007,-5206,-5404,-5602,-5800,-5998,-6196
	dc.w	-6393,-6590,-6787,-6984,-7180,-7376,-7572,-7767
	dc.w	-7962,-8157,-8352,-8546,-8740,-8934,-9127,-9320
	dc.w	-9512,-9705,-9896,-10088,-10279,-10470,-10660,-10850
	dc.w	-11040,-11229,-11417,-11606,-11793,-11981,-12168,-12354
	dc.w	-12540,-12726,-12911,-13095,-13279,-13463,-13646,-13828
	dc.w	-14010,-14192,-14373,-14553,-14733,-14912,-15091,-15269
	dc.w	-15447,-15624,-15800,-15976,-16152,-16326,-16500,-16674
	dc.w	-16846,-17018,-17190,-17361,-17531,-17701,-17869,-18038
	dc.w	-18205,-18372,-18538,-18704,-18868,-19032,-19196,-19358
	dc.w	-19520,-19681,-19842,-20001,-20160,-20318,-20476,-20632
	dc.w	-20788,-20943,-21097,-21251,-21403,-21555,-21706,-21856
	dc.w	-22006,-22154,-22302,-22449,-22595,-22740,-22885,-23028
	dc.w	-23171,-23312,-23453,-23593,-23732,-23870,-24008,-24144
	dc.w	-24280,-24414,-24548,-24681,-24812,-24943,-25073,-25202
	dc.w	-25330,-25457,-25583,-25708,-25833,-25956,-26078,-26199
	dc.w	-26320,-26439,-26557,-26674,-26791,-26906,-27020,-27133
	dc.w	-27246,-27357,-27467,-27576,-27684,-27791,-27897,-28002
	dc.w	-28106,-28209,-28311,-28411,-28511,-28610,-28707,-28804
	dc.w	-28899,-28993,-29086,-29178,-29269,-29359,-29448,-29535
	dc.w	-29622,-29707,-29792,-29875,-29957,-30038,-30118,-30196
	dc.w	-30274,-30350,-30425,-30499,-30572,-30644,-30715,-30784
	dc.w	-30853,-30920,-30986,-31051,-31114,-31177,-31238,-31298
	dc.w	-31357,-31415,-31471,-31527,-31581,-31634,-31686,-31737
	dc.w	-31786,-31834,-31881,-31927,-31972,-32015,-32058,-32099
	dc.w	-32138,-32177,-32214,-32251,-32286,-32319,-32352,-32383
	dc.w	-32413,-32442,-32470,-32496,-32522,-32546,-32568,-32590
	dc.w	-32610,-32629,-32647,-32664,-32679,-32693,-32706,-32718
	dc.w	-32729,-32738,-32746,-32753,-32758,-32762,-32766,-32767
	dc.w	-32768,-32767,-32766,-32762,-32758,-32753,-32746,-32738
	dc.w	-32729,-32718,-32706,-32693,-32679,-32664,-32647,-32629
	dc.w	-32610,-32590,-32568,-32546,-32522,-32496,-32470,-32442
	dc.w	-32413,-32383,-32352,-32319,-32286,-32251,-32214,-32177
	dc.w	-32138,-32099,-32058,-32015,-31972,-31927,-31881,-31834
	dc.w	-31786,-31737,-31686,-31634,-31581,-31527,-31471,-31415
	dc.w	-31357,-31298,-31238,-31177,-31114,-31051,-30986,-30920
	dc.w	-30853,-30784,-30715,-30644,-30572,-30499,-30425,-30350
	dc.w	-30274,-30196,-30118,-30038,-29957,-29875,-29792,-29707
	dc.w	-29622,-29535,-29448,-29359,-29269,-29178,-29086,-28993
	dc.w	-28899,-28804,-28707,-28610,-28511,-28411,-28311,-28209
	dc.w	-28106,-28002,-27897,-27791,-27684,-27576,-27467,-27357
	dc.w	-27246,-27133,-27020,-26906,-26791,-26674,-26557,-26439
	dc.w	-26320,-26199,-26078,-25956,-25833,-25708,-25583,-25457
	dc.w	-25330,-25202,-25073,-24943,-24812,-24681,-24548,-24414
	dc.w	-24280,-24144,-24008,-23870,-23732,-23593,-23453,-23312
	dc.w	-23171,-23028,-22885,-22740,-22595,-22449,-22302,-22154
	dc.w	-22006,-21856,-21706,-21555,-21403,-21251,-21097,-20943
	dc.w	-20788,-20632,-20476,-20318,-20160,-20001,-19842,-19681
	dc.w	-19520,-19358,-19196,-19032,-18868,-18704,-18538,-18372
	dc.w	-18205,-18038,-17869,-17701,-17531,-17361,-17190,-17018
	dc.w	-16846,-16674,-16500,-16326,-16152,-15976,-15800,-15624
	dc.w	-15447,-15269,-15091,-14912,-14733,-14553,-14373,-14192
	dc.w	-14010,-13828,-13646,-13463,-13279,-13095,-12911,-12726
	dc.w	-12540,-12354,-12168,-11981,-11793,-11606,-11417,-11229
	dc.w	-11040,-10850,-10660,-10470,-10279,-10088,-9896,-9705
	dc.w	-9512,-9320,-9127,-8934,-8740,-8546,-8352,-8157
	dc.w	-7962,-7767,-7572,-7376,-7180,-6984,-6787,-6590
	dc.w	-6393,-6196,-5998,-5800,-5603,-5404,-5206,-5007
	dc.w	-4809,-4610,-4410,-4211,-4012,-3812,-3612,-3412
	dc.w	-3212,-3012,-2812,-2612,-2411,-2210,-2010,-1809
	dc.w	-1608,-1407,-1207,-1006,-805,-604,-403,-202
	dc.w	-1,201,402,603,804,1005,1206,1406
	dc.w	1607,1808,2009,2209,2410,2610,2811,3011
	dc.w	3211,3411,3611,3811,4011,4210,4409,4609
	dc.w	4807,5006,5205,5403,5601,5799,5997,6195
	dc.w	6392,6589,6786,6983,7179,7375,7571,7766
	dc.w	7961,8156,8351,8545,8739,8933,9126,9319
	dc.w	9511,9704,9895,10087,10278,10469,10659,10849
	dc.w	11039,11228,11416,11605,11792,11980,12167,12353
	dc.w	12539,12725,12910,13094,13278,13462,13645,13827
	dc.w	14009,14191,14372,14552,14732,14911,15090,15268
	dc.w	15446,15623,15799,15975,16151,16325,16499,16673
	dc.w	16845,17017,17189,17360,17530,17700,17868,18037
	dc.w	18204,18371,18537,18703,18867,19031,19195,19357
	dc.w	19519,19680,19841,20000,20159,20317,20475,20631
	dc.w	20787,20942,21096,21250,21402,21554,21705,21855
	dc.w	22005,22153,22301,22448,22594,22739,22884,23027
	dc.w	23170,23311,23452,23592,23731,23869,24007,24143
	dc.w	24279,24413,24547,24680,24811,24942,25072,25201
	dc.w	25329,25456,25582,25707,25832,25955,26077,26198
	dc.w	26319,26438,26556,26673,26790,26905,27019,27132
	dc.w	27245,27356,27466,27575,27683,27790,27896,28001
	dc.w	28105,28208,28310,28410,28510,28609,28706,28803
	dc.w	28898,28992,29085,29177,29268,29358,29447,29534
	dc.w	29621,29706,29791,29874,29956,30037,30117,30195
	dc.w	30273,30349,30424,30498,30571,30643,30714,30783
	dc.w	30852,30919,30985,31050,31113,31176,31237,31297
	dc.w	31356,31414,31470,31526,31580,31633,31685,31736
	dc.w	31785,31833,31880,31926,31971,32014,32057,32098
	dc.w	32137,32176,32213,32250,32285,32318,32351,32382
	dc.w	32412,32441,32469,32495,32521,32545,32567,32589
	dc.w	32609,32628,32646,32663,32678,32692,32705,32717
	dc.w	32728,32737,32745,32752,32757,32761,32765,32766
AngleX:
	dc.w	0
AngleY:
	dc.w	0
AngleZ:
	dc.w	0
TurnX:
	dc.w	0
TurnY:
	dc.w	0
TurnZ:
	dc.w	$000a

*----------------------------------------------------------------------------
* The famous object: x,y,z of four corners.
*----------------------------------------------------------------------------
Points:
	dc.w	-75,-75,0
	dc.w	150,-150,0
	dc.w	75,75,0
	dc.w	-150,150,0
	dc.w	-10000,-10000,-10000
Projected:
	ds.w	8

ClearShape:
	lea	CUSTOM,a6
	move.l	#ShapeBuf,d0
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTDPT(a6)
	move.w	#$1a,BLTDMOD(a6)
	move.w	#0,BLTCON1(a6)
	move.w	#$100,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$1907,BLTSIZE(a6)		; 100 lines x 7 words
	rts

*----------------------------------------------------------------------------
* Draw a line for the area fill: (d0,d1)-(d2,d3). The same routine is used in
* most of the vector parts, and it is a bit complicated: everything is
* calculated into variables first and then copied to the blitter.
*----------------------------------------------------------------------------
DrawLine:
	cmp.w	d0,d2
	bne.s	.skip
	cmp.w	d1,d3
	bne.s	.skip
	bra.w	LineEnd				; no length, no line
.skip
	cmp.w	d0,d2
	bgt.s	.skip2
	exg	d0,d2
	exg	d1,d3
.skip2
	cmp.w	d1,d3
	bgt.s	.skip3
	exg	d0,d2
	exg	d1,d3
.skip3
	move.w	d0,d6				; remember x for the corner
	andi.w	#$f,d6
	moveq	#0,d4
; find the octant: d4 = index into the table
	sub.w	d1,d3
	bge.s	.skip4
	neg.w	d3
	bra.s	.skip5
.skip4
	bset.l	#0,d4
.skip5
	sub.w	d0,d2
	bge.s	.skip6
	neg.w	d2
	bra.s	.skip7
.skip6
	bset.l	#1,d4
.skip7
	move.w	d2,d5
	sub.w	d3,d5
	bge.s	.skip8
	exg	d2,d3
	bra.s	LineSetup
.skip8
	bset.l	#2,d4
	bra.s	LineSetup
Octants:
	dc.b	$0f,$0b,$07,$03,$1f,$17,$1b,$13

LineSetup:
	clr.w	d5
	ror.w	#4,d0
	ori.w	#$b00,d0			; line mode: A, C and D
	move.b	d0,d5
LineMinterm	equ	*+2			; $4a = XOR, see LinesNormal
	move.b	#74,d0
	add.w	d5,d5
	muls.w	#40,d1				; 40 bytes per line
	add.w	d5,d1
	addi.l	#ShapeBuf,d1
	move.b	Octants(pc,d4.w),d4
	add.l	d3,d3
	move.w	d3,LnBMod
	sub.w	d2,d3
	bge.s	.skip
	ori.b	#$40,d4				; SIGN
.skip
	move.l	d3,LnError
	sub.w	d2,d3
	move.w	d3,LnAMod
	move.w	d4,LnCon1
	move.w	d0,LnCon0
	asl.w	#6,d2
	addi.w	#66,d2
	move.w	d2,LnSize
	move.l	d1,LnAddress
	move.l	d1,a5
	cmpi.w	#8,d6
	blt.w	.skip2
	subi.w	#8,d6
	lea	1(a5),a5
.skip2
	not.w	d6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	LnCon0(pc),BLTCON0(a6)
	move.w	#$ffff,BLTBDAT(a6)
	move.l	LnBMod(pc),BLTBMOD(a6)
	move.w	#$28,BLTCMOD(a6)
	move.w	#$28,BLTDMOD(a6)
	move.w	#$ffff,BLTAFWM(a6)
	move.l	LnAddress(pc),d0
	bchg.b	d6,(a5)				; invert the first dot, so the fill does not leak at the corners
	move.l	LnError(pc),BLTAPT(a6)
	move.w	#$8000,BLTADAT(a6)
	move.l	d0,BLTCPT(a6)
	move.l	d0,BLTDPT(a6)
	move.w	LnSize(pc),BLTSIZE(a6)

LineEnd:
	rts
LnError:
	dc.l	0
LnAddress:
	dc.l	0
LnBMod:
	dc.w	0
LnAMod:
	dc.w	0
LnSize:
	dc.w	0
LnCon0:
	dc.w	0
LnCon1:
	dc.w	0
CyclePos:
	dc.w	0
CycleWait:
	dc.w	0

*----------------------------------------------------------------------------
* Colour cycling: every second frame the 15 colours move one step further
* through the big table.
*----------------------------------------------------------------------------
CycleColours:
	not.w	CycleWait
	beq.w	.skip
	rts
.skip
	lea	CycleCols(pc),a0
	moveq	#14,d7
	lea	CycleTable(pc),a1
	add.w	CyclePos(pc),a1
	cmpi.w	#-1,(a1)
	bne.w	.copy
	clr.w	CyclePos			; end of table: from the top
	bra.w	CycleColours
.copy
	move.w	(a1)+,d0
	cmpi.w	#-1,d0
	bne.w	.skip2
	lea	CycleTable(pc),a1
	bra.w	.copy
.skip2
	move.w	d0,(a0)
	lea	4(a0),a0
	dbf	d7,.copy
	addq.w	#2,CyclePos
	rts
CycleTable:
	dc.w	$0000,$0000,$0100,$0211,$0211,$0322,$0422,$0432,$0533,$0643,$0644,$0754,$0854,$0865,$0965
	dc.w	$0a76,$08bc,$07ab,$069a,$0689,$0588,$0578,$0467,$0456,$0355,$0344,$0234,$0223,$0122,$0111
	dc.w	$0000,$0000,$0000,$0000,$0000,$0010,$0011,$0121,$0121,$0131,$0132,$0142,$0242,$0252,$0253
	dc.w	$0263,$0263,$0374,$0ade,$09cd,$08bc,$08ab,$079a,$0689,$0678,$0567,$0466,$0455,$0344,$0233
	dc.w	$0222,$0111,$0000,$0000,$0000,$0100,$0201,$0312,$0412,$0523,$0624,$0734,$0835,$0946,$0a46
	dc.w	$0b57,$0c58,$0d68,$0e69,$0f7a,$06db,$05ca,$05b9,$04a8,$0498,$0487,$0376,$0365,$0265,$0254
	dc.w	$0243,$0132,$0122,$0011,$0000,$0000,$0000,$0000,$0110,$0220,$0320,$0431,$0541,$0651,$0751
	dc.w	$0861,$0972,$0a82,$0b82,$0c92,$0da2,$0eb3,$05ad,$049c,$048b,$048a,$0379,$0368,$0367,$0256
	dc.w	$0246,$0245,$0134,$0123,$0122,$0011,$0000,$0000,$0000,$0100,$0210,$0321,$0421,$0531,$0642
	dc.w	$0742,$0852,$0963,$0a63,$0b73,$0c84,$0d84,$0e94,$0fa5,$0f88,$0e77,$0d66,$0c66,$0b55,$0a55
	dc.w	$0944,$0844,$0733,$0633,$0522,$0422,$0311,$0211,$0100,$0000,$ffff
Copper:
	dc.w	DMACON,$0400			; disable BLITHOG
	dc.w	COLOR17,$0fff
	dc.w	COLOR18,$0abc
	dc.w	COLOR19,$0579
	dc.w	COLOR21,$0fff
	dc.w	COLOR22,$0abc
	dc.w	COLOR23,$0579
	dc.w	COLOR25,$0fff
	dc.w	COLOR26,$0abc
	dc.w	COLOR27,$0579
	dc.w	COLOR29,$0fff
	dc.w	COLOR30,$0abc
	dc.w	COLOR31,$0579
	dc.w	SPR0PTH,Sprites>>16,SPR0PTL,Sprites&$ffff
	dc.w	SPR1PTH,$0006
	dc.w	SPR1PTL,$1eb6
	dc.w	SPR2PTH,$0006
	dc.w	SPR2PTL,$203e
	dc.w	SPR3PTH,$0006
	dc.w	SPR3PTL,$21c6
	dc.w	SPR4PTH,$0006
	dc.w	SPR4PTL,$234e
	dc.w	SPR5PTH,$0006
	dc.w	SPR5PTL,$24d6
	dc.w	SPR6PTH,$0006
	dc.w	SPR6PTL,$265e
	dc.w	SPR7PTH,$0006
	dc.w	SPR7PTL,$27e6
	dc.w	DIWSTRT,$2c81
	dc.w	DIWSTOP,$2cd1
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	BPL1MOD,$0078
	dc.w	BPL2MOD,$0078
	dc.w	COLOR00,$0103
	dc.w	COLOR01
CycleCols:
	dc.w	$0111
	dc.w	COLOR02,$0222
	dc.w	COLOR03,$0333
	dc.w	COLOR04,$0444
	dc.w	COLOR05,$0555
	dc.w	COLOR06,$0666
	dc.w	COLOR07,$0777
	dc.w	COLOR08,$0888
	dc.w	COLOR09,$0999
	dc.w	COLOR10,$0aaa
	dc.w	COLOR11,$0bbb
	dc.w	COLOR12,$0ccc
	dc.w	COLOR13,$0ddd
	dc.w	COLOR14,$0eee
	dc.w	COLOR15,$0fff
	dc.w	BPLCON0,$4200			; 4 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPL1PTH,Screen>>16,BPL1PTL,Screen&$ffff
	dc.w	BPL2PTH,$0006
	dc.w	BPL2PTL,$3936
	dc.w	BPL3PTH,$0006
	dc.w	BPL3PTL,$395e
	dc.w	BPL4PTH,$0006
	dc.w	BPL4PTL,$3986
	dc.w	$ffff,$fffe			; end of list
SpriteFont:					; 6x8, 2 bitplanes, 2 rows of 40
	incbin	"data/SpriteFont.raw"		; 1280 bytes
