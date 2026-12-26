*----------------------------------------------------------------------------
* SyreVektor.s - Acid vectors
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
Sprites		equ	$41cb6		; 8 sprites, 16x96 dots each
Projected	equ	$428f6		; x,y of the points on the screen
Screen1		equ	$430c6		; 320x95x4: per line object 1 plane 1+2, object 2 plane 1+2
Screen2		equ	$46c26

	org	$40000


*----------------------------------------------------------------------------
* "Acid vector" - syre is Danish for acid. Two filled objects turn inside each
* other and seem to be transparent, with only two bitplanes: the first object
* is drawn on the even lines of the screen and the second one on the odd
* lines. So every object has half the vertical resolution, its own three
* colours, and never touches the other one. All lines, fills and clears are
* done for both at once.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,$6c
	rts

Init:
	lea	Sprites(pc),a0			; clear sprites and both screens
	move.w	#$22b4,d0
.loop
	clr.l	(a0)+
	dbf	d0,.loop
	move.w	TextPos(pc),d0
	move.w	TextPosY(pc),d1
	bsr.w	SetTextPos
	lea	BplPtrs,a0
; bitplane pointers for the first frame
	move.l	DrawScreen,d0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	addi.l	#40,d0
	move.w	d0,$e(a0)
	swap	d0
	move.w	d0,$a(a0)
	swap	d0
	addi.l	#40,d0
	move.w	d0,$16(a0)
	swap	d0
	move.w	d0,$12(a0)
	rts
PartTime:					; 9 seconds
	dc.w	$01c2

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	#1,CUSTOM+COPJMP2
	bsr.w	SwapScreens
	bsr.w	TextWriter
	bsr.w	ClearScreen
	trap	#1				; music
	bsr.w	DoFades				; colours
	bsr.w	DoObject1			; object 1
	bsr.w	DoObject2			; object 2
	bsr.w	FillScreen			; one big fill
	bsr.w	AddAngles
	subq.w	#1,PartTime
	bne.w	.skip
	move.w	#1,PartDone.w
.skip
	btst.b	#14,CUSTOM+DMACONR		; blitter is not even used here - standard interrupt end
	bne.w	.skip
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

DoFades:
	cmpi.w	#430,PartTime
	bgt.w	FadeIn				; the first 20 frames: fade in
	cmpi.w	#16,PartTime
	bgt.w	.skip				; the last 16: fade out
	lea	PlaneCol1(pc),a0		; bitplane colours
	moveq	#2,d7
.loop
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	lea	4(a0),a0
	dbf	d7,.loop
	lea	SpriteCols(pc),a0		; sprite colours
	moveq	#11,d7
.loop2
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	lea	4(a0),a0
	dbf	d7,.loop2
.skip
	rts
RealColours:
	dc.w	$0103,$0db3,$0b92,$0971,$0fff,$0abc,$0579,$0fff
	dc.w	$0abc,$0579,$0fff,$0abc,$0579,$0fff,$0abc,$0579

FadeIn:
	lea	PlaneCols(pc),a0
	lea	RealColours(pc),a1
	moveq	#15,d7
.loop
	move.w	(a0),d0
	move.w	(a1)+,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
	rts

*----------------------------------------------------------------------------
* Like the other parts' FadeColour, but with a bug fix or a bug: if red is 0
* it stays 0.
*----------------------------------------------------------------------------
FadeColour:
	move.w	d0,d2
	move.w	d1,d3
	lsr.w	#8,d2
	lsr.w	#8,d3
	tst.w	d2
	beq.w	.green
	cmp.w	d2,d3
	beq.w	.green
	blt.w	.skip
	addi.w	#$100,d0
	bra.w	.green
.skip
	subi.w	#$100,d0
.green
	move.w	d0,d2
	move.w	d1,d3
	lsr.w	#4,d2
	lsr.w	#4,d3
	andi.w	#$f,d2
	andi.w	#$f,d3
	tst.w	d2
	beq.w	.blue
	cmp.w	d2,d3
	beq.w	.blue
	blt.w	.skip2
	addi.w	#16,d0
	bra.w	.blue
.skip2
	subi.w	#16,d0
.blue
	move.w	d0,d2
	move.w	d1,d3
	andi.w	#$f,d2
	andi.w	#$f,d3
	tst.w	d2
	beq.w	.skip4
	cmp.w	d2,d3
	beq.w	.skip4
	blt.w	.skip3
	addi.w	#1,d0
	bra.w	.skip4
.skip3
	subi.w	#1,d0
.skip4
	rts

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
WrPage:						; -1: all pages have been shown
	dc.w	0

TextWriter:
	tst.w	WrPage
	blt.w	.skip
	cmpi.w	#12,WrY
	beq.w	WipePage
	move.w	WrState(pc),d0
	beq.w	WrPrint
	cmpi.w	#1,d0
	beq.w	WrOff
	cmpi.w	#2,d0
	beq.w	WrOnAgain
.skip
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
	clr.w	WrY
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
	move.w	#-1,WrPage			; that was all, no repeat here
	rts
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
TextPos:
	dc.w	$0000
TextPosY:
	dc.w	$0050
TextPages:
	dc.b	"                     "
	dc.b	"Please don't ask me  "
	dc.b	"why! I'm just the    "
	dc.b	"coder!               "
	dc.b	"                     "
	dc.b	"But I do remember    "
	dc.b	"who gave me this     "
	dc.b	"crazy idea.          "
	dc.b	"                     "
	dc.b	"AirWalk/Kefrens!     "
	dc.b	"                     "
	dc.b	"                     "
PageEnd:					; end of text
	dc.l	$ffffffff
SpriteFont:
	incbin	"data/SpriteFont.raw"		; 1280 bytes
ObjOffset:					; 0 = object 1, 80 = object 2 (the odd lines)
	dc.l	0

*----------------------------------------------------------------------------
* Rotate and draw object 2 (a cube).
*----------------------------------------------------------------------------
DoObject2:
	move.l	#80,ObjOffset
	lea	Points2(pc),a5
	lea	Projected(pc),a6
	lea	Sine(pc),a0
	lea	Cosine(pc),a1
	move.w	Angle2Z(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a2
	move.w	Angle2(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a3
	move.w	Angle2Y(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a4
.loop
	move.w	(a5)+,d5
	cmpi.w	#$d8f0,d5
	beq.w	DrawOutline
	move.w	(a5)+,d6
	move.w	(a5)+,d7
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
	addi.w	#159,d5
	addi.w	#95,d6
	lsr.w	#1,d6				; half the lines
	movem.w	d5-d6,(a6)
	lea	4(a6),a6
	bra.w	.loop

DrawOutline:
	lea	Faces2(pc),a0
	lea	Projected(pc),a1
	bra.w	DrawFaces

*----------------------------------------------------------------------------
* Rotate and draw object 1 (two pyramids with eight sides).
*----------------------------------------------------------------------------
DoObject1:
	clr.l	ObjOffset
	lea	Points1(pc),a5
	lea	Projected(pc),a6
	lea	Sine(pc),a0
	lea	Cosine(pc),a1
	move.w	Angle1Z(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a2
	move.w	Angle1(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a3
	move.w	Angle1Y(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a4
.loop
	move.w	(a5)+,d5
	cmpi.w	#$d8f0,d5
	beq.w	Object1Faces
	move.w	(a5)+,d6
	move.w	(a5)+,d7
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
	moveq	#8,d4
	ext.l	d5
; perspective
	ext.l	d6
	asl.l	d4,d5
	asl.l	d4,d6
	addi.w	#$47e,d7
	divs.w	d7,d5
	divs.w	d7,d6
	addi.w	#159,d5
	addi.w	#95,d6
	lsr.w	#1,d6
	movem.w	d5-d6,(a6)
	lea	4(a6),a6
	bra.w	.loop
FacePoints:
	dc.w	0

Object1Faces:
	lea	Faces1(pc),a0
	lea	Projected(pc),a1

*----------------------------------------------------------------------------
* Draw the visible faces.  A face is
*   colour, number of extra points, point 1, 2, 3 ... (all words)
* The cross product of the first two edges tells if we see its front.
*----------------------------------------------------------------------------
DrawFaces:
	move.w	(a0)+,d3
	cmpi.w	#$d8f0,d3
	bne.s	.skip
	rts
.skip
	move.b	d3,FaceColour			; colour 1-3 = which bitplanes
	move.w	(a0)+,FacePoints
	move.w	(a0)+,d7
	add.w	d7,d7
	add.w	d7,d7
	move.w	0(a1,d7.w),d0
	move.w	2(a1,d7.w),d1
	move.w	(a0)+,d7
	add.w	d7,d7
	add.w	d7,d7
	move.w	0(a1,d7.w),d2
	move.w	2(a1,d7.w),d3
	move.w	(a0)+,d7
	add.w	d7,d7
	add.w	d7,d7
	move.w	0(a1,d7.w),d4
	move.w	2(a1,d7.w),d5
; (x2-x1)*(y3-y1) - (y2-y1)*(x3-x1)
	movem.w	d0-d5,-(sp)
	sub.w	d0,d2
	sub.w	d1,d3
	sub.w	d0,d4
	sub.w	d1,d5
	muls.w	d2,d5
	muls.w	d3,d4
	sub.l	d4,d5
	blt.w	.hidden				; back side
	movem.w	(sp)+,d2-d7
	lea	CUSTOM,a6
	movem.w	d2-d3,-(sp)
	move.w	d2,d0
	move.w	d3,d1
	move.w	d4,d2
	move.w	d5,d3
	movem.w	d2-d3/d6-d7,-(sp)
	bsr.w	DrawLine
	movem.w	(sp)+,d2-d3/d6-d7
	move.w	d2,d0
	move.w	d3,d1
	move.w	d6,d2
	move.w	d7,d3
	movem.w	d2-d3,-(sp)
	bsr.w	DrawLine
	movem.w	(sp)+,d2-d3
	move.w	FacePoints(pc),d7
	bra.s	.skip2
.loop
	move.w	(a0)+,d3
	add.w	d3,d3
	add.w	d3,d3
	move.w	0(a1,d3.w),d2
	move.w	2(a1,d3.w),d3
	movem.w	d2-d3,-(sp)
	bsr.w	DrawLine
	movem.w	(sp)+,d2-d3
.skip2
	move.w	d2,d0
	move.w	d3,d1
	dbf	d7,.loop
	movem.w	(sp)+,d2-d3
	bsr.w	DrawLine
	bra.w	DrawFaces
.hidden
	movem.w	(sp)+,d2-d7
	move.w	FacePoints(pc),d0		; skip the extra points
	add.w	d0,d0
	lea	0(a0,d0.w),a0
	bra.w	DrawFaces

FillScreen:
	move.l	DrawScreen(pc),d0
	addi.l	#$3b56,d0			; last word
	lea	CUSTOM,a6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTAPT(a6)
	move.l	d0,BLTDPT(a6)
	move.l	#$9f00012,BLTCON0(a6)		; channels AD, D=A
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#$100010,BLTAMOD(a6)
	move.w	#$5f0c,BLTSIZE(a6)		; 380 lines x 12 words: both objects
	rts

AddAngles:
	lea	Angle1(pc),a0
	lea	Turn1(pc),a1
	move.w	(a1)+,d0
	add.w	d0,(a0)
	andi.w	#$3ff,(a0)+
	move.w	(a1)+,d0
	add.w	d0,(a0)
	andi.w	#$3ff,(a0)+
	move.w	(a1)+,d0
	add.w	d0,(a0)
	andi.w	#$3ff,(a0)+
	lea	Angle2(pc),a0
	lea	Turn2(pc),a1
	move.w	(a1)+,d0
	add.w	d0,(a0)
	andi.w	#$3ff,(a0)+
	move.w	(a1)+,d0
	add.w	d0,(a0)
	andi.w	#$3ff,(a0)+
	move.w	(a1)+,d0
	add.w	d0,(a0)
	andi.w	#$3ff,(a0)+
	rts
AnglePad:
	dc.w	$0000,$0000,$4e75

SwapScreens:
	move.l	#Screen1,d0
	lea	DrawScreen(pc),a0
	cmp.l	(a0),d0
	beq.s	.skip
	move.l	#Screen1,(a0)
	move.l	#Screen2,d0
	bra.s	.skip2
.skip
	move.l	#Screen2,(a0)
	move.l	#Screen1,d0
.skip2
	lea	BplPtrs(pc),a0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	addi.l	#40,d0
	move.w	d0,$e(a0)
	swap	d0
	move.w	d0,$a(a0)
	swap	d0
	addi.l	#40,d0
	move.w	d0,$16(a0)
	swap	d0
	move.w	d0,$12(a0)
	rts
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
FaceColour:
	dc.b	$07
FacePad:
	dc.b	$00
Angle1:
	dc.w	0
Angle1Y:
	dc.w	0
Angle1Z:
	dc.w	0
Turn1:
	dc.w	$0003,$0002,$0005
Angle2:
	dc.w	0
Angle2Y:
	dc.w	0
Angle2Z:
	dc.w	0
Turn2:
	dc.w	$0004,$0006,$0005
Points1:
	dc.w	-400,0,0
	dc.w	-280,-280,0
	dc.w	0,-400,0
	dc.w	280,-280,0
	dc.w	400,0,0
	dc.w	280,280,0
	dc.w	0,400,0
	dc.w	-280,280,0
	dc.w	0,0,-400
	dc.w	0,0,400
	dc.w	-10000,-10000,-10000
Faces1:
	dc.w	1,0,0,1,8
	dc.w	2,0,1,2,8
	dc.w	3,0,2,3,8
	dc.w	2,0,3,4,8
	dc.w	1,0,4,5,8
	dc.w	2,0,5,6,8
	dc.w	3,0,6,7,8
	dc.w	2,0,7,0,8
	dc.w	2,0,1,0,9
	dc.w	1,0,2,1,9
	dc.w	2,0,3,2,9
	dc.w	3,0,4,3,9
	dc.w	2,0,5,4,9
	dc.w	1,0,6,5,9
	dc.w	2,0,7,6,9
	dc.w	3,0,0,7,9
	dc.w	-10000,-10000,-10000
Points2:
	dc.w	-224,224,-224
	dc.w	224,224,-224
	dc.w	-224,-224,-224
	dc.w	224,-224,-224
	dc.w	-224,224,224
	dc.w	224,224,224
	dc.w	-224,-224,224
	dc.w	224,-224,224
	dc.w	-10000,-10000,-10000
Faces2:
	dc.w	1,1,0,2,3,1
	dc.w	1,1,5,7,6,4
	dc.w	2,1,0,1,5,4
	dc.w	2,1,6,7,3,2
	dc.w	3,1,2,0,4,6
	dc.w	3,1,7,5,1,3
	dc.w	-10000,-10000,-10000

ClearScreen:
	lea	CUSTOM,a6
	move.l	DrawScreen(pc),d0
	addi.l	#8,d0				; the window starts 64 dots from the left
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTDPT(a6)
	move.w	#$10,BLTDMOD(a6)
	move.w	#0,BLTCON1(a6)
	move.w	#$100,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$5f0c,BLTSIZE(a6)		; 380 lines x 12 words
	rts
ClearPad:
	ds.w	3

*----------------------------------------------------------------------------
* The DrawLine from BlendVectorI.s, but it draws the same line in bitplane 1
* and/or 2, depending on FaceColour. Two planes for one calculation.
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
	move.b	#74,d0
	add.w	d5,d5
	muls.w	#160,d1				; 160 bytes per line: 2 objects x 2 planes
	add.w	d5,d1
	add.l	DrawScreen(pc),d1
	add.l	ObjOffset(pc),d1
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
	move.w	#$a0,BLTCMOD(a6)
	move.w	#$a0,BLTDMOD(a6)
	move.w	#$ffff,BLTAFWM(a6)
	move.l	LnAddress(pc),d0
	btst.b	#0,FaceColour			; bitplane 1?
	beq.s	.skip3
	bchg.b	d6,(a5)				; invert the first dot, so the fill does not leak at the corners
	move.l	LnError(pc),BLTAPT(a6)
	move.w	#$8000,BLTADAT(a6)
	move.l	d0,BLTCPT(a6)
	move.l	d0,BLTDPT(a6)
	move.w	LnSize(pc),BLTSIZE(a6)
.skip3
	lea	$28(a5),a5
	addi.l	#40,d0
	btst.b	#1,FaceColour			; bitplane 2?
	beq.s	LineEnd
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop2
	bchg.b	d6,(a5)
	move.l	LnCon0(pc),BLTCON0(a6)
	move.w	#$ffff,BLTBDAT(a6)
	move.l	LnBMod(pc),BLTBMOD(a6)
	move.w	#$a0,BLTCMOD(a6)
	move.w	#$a0,BLTDMOD(a6)
	move.w	#$ffff,BLTAFWM(a6)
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
Copper:
	dc.w	DMACON,$0400			; disable BLITHOG
	dc.w	SPR0PTH,Sprites>>16,SPR0PTL,Sprites&$ffff
	dc.w	SPR1PTH,$0004
	dc.w	SPR1PTL,$1e3e
	dc.w	SPR2PTH,$0004
	dc.w	SPR2PTL,$1fc6
	dc.w	SPR3PTH,$0004
	dc.w	SPR3PTL,$214e
	dc.w	SPR4PTH,$0004
	dc.w	SPR4PTL,$22d6
	dc.w	SPR5PTH,$0004
	dc.w	SPR5PTL,$245e
	dc.w	SPR6PTH,$0004
	dc.w	SPR6PTL,$25e6
	dc.w	SPR7PTH,$0004
	dc.w	SPR7PTL,$276e
	dc.w	DIWSTRT,$4d81
	dc.w	DIWSTOP,$0bd1
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	BPL1MOD,$0028
	dc.w	BPL2MOD,$0028
	dc.w	COLOR00
PlaneCols:					; background first
	dc.w	$0fff
	dc.w	COLOR01
PlaneCol1:
	dc.w	$0fff
	dc.w	COLOR02,$0fff
	dc.w	COLOR03,$0fff
	dc.w	COLOR17
SpriteCols:
	dc.w	$0fff
	dc.w	COLOR18,$0fff
	dc.w	COLOR19,$0fff
	dc.w	COLOR21,$0fff
	dc.w	COLOR22,$0fff
	dc.w	COLOR23,$0fff
	dc.w	COLOR25,$0fff
	dc.w	COLOR26,$0fff
	dc.w	COLOR27,$0fff
	dc.w	COLOR29,$0fff
	dc.w	COLOR30,$0fff
	dc.w	COLOR31,$0fff
	dc.w	$1001,$fffe			; wait line 16
BplPtrs:
	dc.w	BPL1PTH,$0006
	dc.w	BPL1PTL,$0000
	dc.w	BPL2PTH,$0006
	dc.w	BPL2PTL,$0000
	dc.w	BPL3PTH,$0006
	dc.w	BPL3PTL,$0000
	dc.w	BPLCON0,$2200			; 2 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	$ffff,$fffe			; end of list
DrawScreen:
	dc.l	$000430c6
