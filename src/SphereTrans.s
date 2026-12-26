*----------------------------------------------------------------------------
* SphereTrans.s - Sphere transformation
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
ExtraMem	equ	$00088
Screen1		equ	$62c5a		; 320x256, one bitplane
Screen2		equ	$6545a
Sprites		equ	$67c5a		; 8 sprites, 16x96 dots each
; 1296 dots in one frame! Here is why it works:

; A sphere is 36 rings of 36 dots each. All the rings are the same circle, only
; the size and the position are different. So rotate ONE circle (18 points, the
; other 18 are the same with the signs changed) and the CENTRES of the rings.
; Then every dot is
;      circle[i] * radius of the ring + centre of the ring
; and the multiplication is a table. No perspective, but who can tell with a
; sphere?

; Even better: a sphere looks the same upside down. Every dot at x,y has a
; brother at -x,-y - that is the byte at 10239-offset, with the bit number
; inverted. So half of the rings are free.

; After half the time the rings move somewhere else and get other sizes: the
; sphere becomes a little man. There the brothers can't be used, so his rings
; have only 18 dots.

; The tables are built in the extra memory.
LineTab		equ	$0		; 256 words: y * 40
ByteTab		equ	$200		; 320 bytes: (319-x) / 8
RowTab		equ	$340		; 65 words: radius * 402, the rows of MulTab
Circle		equ	$3c2		; the rotated circle, 36 x (x,y)
Centres		equ	$552		; the rotated centres, 36 x (x,y)
MulTab		equ	$6e2		; 65 x 201 words: radius * n / 64, n = -100 to 100

	org	$60000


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
	lea	Screen1(pc),a0
	move.w	#$1710,d0
.loop
	clr.l	(a0)+
	dbf	d0,.loop
	move.w	TextPos(pc),d0
	move.w	TextPosY(pc),d1
	bsr.w	SetTextPos
; half the amplitude, see RotateAll
	lea	Sine(pc),a0
	move.w	#$4ff,d0
.loop2
	asr.w	(a0)+
	dbf	d0,.loop2
; line number -> offset
	move.l	ExtraMem,a0
	lea	LineTab(a0),a0
	moveq	#0,d0
	move.w	#255,d1
.loop3
	move.w	d0,(a0)+
	addi.w	#40,d0
	dbf	d1,.loop3
; radius -> row of MulTab
	move.l	ExtraMem,a0
	lea	RowTab(a0),a0
	moveq	#0,d0
	moveq	#64,d1
.loop4
	move.w	d0,(a0)+
	addi.w	#$192,d0
	dbf	d1,.loop4
; x -> byte. It counts backwards, so the bit number is just x and not ~x:
; the whole picture is a mirror image.
	move.l	ExtraMem,a0
	lea	ByteTab(a0),a0
	move.w	#$13f,d0
.loop5
	move.w	d0,d1
	lsr.w	#3,d1
	move.b	d1,(a0)+
	dbf	d0,.loop5
; radius * n / 64
	move.l	ExtraMem,a0
	lea	MulTab(a0),a0
	moveq	#0,d0
.row
	moveq	#-100,d1
.column
	move.w	d1,d3
	move.w	d0,d2
	muls.w	d0,d3
	asr.w	#6,d3
	move.w	d3,(a0)+
	addq.w	#1,d1
	cmpi.w	#101,d1
	bne.s	.column
	addq.w	#1,d0
	cmpi.w	#65,d0
	bne.s	.row
	rts
PartTime:
	dc.w	$0384

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	move.w	#2,CUSTOM+COPCON		; let the copper write to the blitter
	bsr.w	SwapScreens
	bsr.w	AddAngles
; The first half: the sphere
	cmpi.w	#450,PartTime
	blt.s	.skip
	move.l	#Circle36,CircPtr
	move.l	#HalfCentres,CentrePtr
	move.l	#HalfRadii,RadiusPtr
	bsr.w	RotateAll
	bsr.w	PlotSphere
	bra.s	.skip2
; The second half: from the sphere to the man
.skip
	move.l	#Circle18,CircPtr
	move.l	#ShapeCentres,CentrePtr
	move.l	#ShapeRadii,RadiusPtr
	bsr.w	RotateAll
	bsr.w	PlotMan
	bsr.w	Transform
.skip2
	trap	#1				; music
	bsr.w	TextWriter
	subq.w	#1,PartTime
	cmpi.w	#16,PartTime
	bgt.s	.noFade
	move.w	DotCol(pc),d0			; the last 16 frames: fade out
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,DotCol
.noFade
	tst.w	PartTime
	bne.s	.skip3
	move.w	#-1,PartDone
.skip3
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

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
WrState:
	dc.w	0
WrDelay1:
	dc.w	0
WrDelay2:
	dc.w	0
WrX:
	dc.w	0
WrY:
	dc.w	0
WrSpace:
	dc.w	0
WrPage:
	dc.w	0

*============================================================================
* THE TEXT WRITER, the simple version: every letter once, no flicker.
*============================================================================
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
	beq.w	WrNext
.skip
	rts
WipeLine:
	dc.w	0

WipePage:
	lea	Sprites+4(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+396(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+788(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+1180(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+1572,a0
	bsr.w	WipeSprite
	lea	Sprites+1964,a0
	bsr.w	WipeSprite
	lea	Sprites+2356,a0
	bsr.w	WipeSprite
	lea	Sprites+2748,a0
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
	move.w	#-1,WrPage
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

WrNext:
	bsr.w	PrintChar			; 2: on again, and go on
	addq.w	#1,WrX
	cmpi.w	#21,WrX
	bne.w	.skip
	clr.w	WrX
	addq.w	#1,WrY
.skip
	clr.w	WrState
	rts

WrOff:
	bsr.w	PrintChar			; 1: off again
	move.w	#2,WrState
	rts

WrPrint:
	bsr.w	PrintChar			; 0: print
	move.w	#1,WrState
	rts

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
	beq.s	WrRts
.print
	lea	CharMap(pc),a0			; ASCII -> position in the font
	move.b	0(a0,d3.w),d3
	divu.w	#40,d3				; 40 letters per row
	move.w	d3,d2
	mulu.w	#640,d2
	swap	d3
	add.w	d3,d2
	lea	Font(pc),a0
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

WrRts:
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
	dc.b	"Why precalculate 1296"
	dc.b	"dots when you can do "
	dc.b	"it in realtime?      "
	dc.b	"                     "
	dc.b	"                     "
	dc.b	"                     "
	dc.b	"Did you know that it "
	dc.b	"would take up over 2 "
	dc.b	"megs to do this if it"
	dc.b	"was precalculated?   "
	dc.b	"                     "
	dc.b	"                     "
TextEnd:
	dc.l	$ffffffff
Font:
	incbin	"data/DottyQuack.font.raw"	; 1280 bytes

*============================================================================
* How much of the sphere is left: 64 = sphere, 0 = man. It bounces like a
* rubber ball.
*============================================================================
MorphTab:
	dc.w	$0040,$003e,$003b,$0037,$0031,$002a,$0023,$001b
	dc.w	$0012,$0009,$0000,$0009,$0011,$0018,$001f,$0025
	dc.w	$0029,$002d,$002f,$0030,$0030,$002f,$002c,$0029
	dc.w	$0024,$001f,$0019,$0013,$000d,$0006,$0000,$0006
	dc.w	$000c,$0011,$0016,$0019,$001c,$001f,$0020,$0020
	dc.w	$0020,$001f,$001d,$001a,$0017,$0014,$0010,$000c
	dc.w	$0008,$0004,$0000,$0004,$0007,$000a,$000c,$000e
	dc.w	$0010,$0010,$0011,$0011,$0010,$000f,$000e,$000c
	dc.w	$000a,$0008,$0007,$0005,$0003,$0001,$0000,$0001
	dc.w	$0002,$0003,$0003,$0003,$0003,$0002,$0002,$0001
	dc.w	$0000,$ffff
MorphPos:
	dc.w	0
Morph:						; 0 = sphere, 64 = man
	dc.w	0

*----------------------------------------------------------------------------
* Calculate the shape between sphere and man.
*----------------------------------------------------------------------------
Transform:
	lea	MorphTab(pc),a0
	add.w	MorphPos(pc),a0
	move.w	(a0)+,Morph
	blt.w	.rts				; end of table, he's ready
	addq.w	#2,MorphPos
	neg.w	Morph				; 64 - value
	addi.w	#64,Morph
; The radii can use the multiplication table ...
	move.l	ExtraMem,a5
	move.w	Morph(pc),d5
	add.w	d5,d5
	lea	RowTab(a5),a5
	move.w	0(a5,d5.w),d5
	move.l	ExtraMem,a5
	lea	MulTab+200(a5),a5
	add.w	d5,a5
	lea	SphereRadii(pc),a0
	lea	ManRadii(pc),a1
	lea	ShapeRadii(pc),a2
	moveq	#35,d7
.radius
	move.w	(a0)+,d0
	move.w	(a1)+,d1
	sub.w	d0,d1				; r = r1 + (r2-r1)*morph/64
	add.w	d1,d1
	add.w	0(a5,d1.w),d0
	move.w	d0,(a2)+
	dbf	d7,.radius
; ... the 36 centres can't, the numbers are too big. x, y, z of each:
	lea	SphereCentres(pc),a0
	lea	ManCentres(pc),a1
	lea	ShapeCentres(pc),a2
	REPT	108
	move.w	(a0)+,d0
	move.w	(a1)+,d1
	sub.w	d0,d1
	muls.w	Morph(pc),d1
	asr.l	#6,d1
	add.w	d0,d1
	move.w	d1,(a2)+
	ENDR
.rts
	rts

FadeColour:
	move.w	d0,d2
	move.w	d1,d3
	lsr.w	#8,d2
	lsr.w	#8,d3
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
	cmp.w	d2,d3
	beq.w	.skip4
	blt.w	.skip3
	addq.w	#1,d0
	bra.w	.skip4
.skip3
	subq.w	#1,d0
.skip4
	rts

AddAngles:
	lea	TurnXYZ(pc),a0
	lea	AngleX(pc),a1
	moveq	#2,d1
.loop
	move.w	(a0)+,d0
	add.w	d0,(a1)
	andi.w	#$3ff,(a1)+
	dbf	d1,.loop
	rts
TurnXYZ:
	dc.w	$0003,$0005,$0007
AngleX:
	dc.w	0
AngleY:
	dc.w	$0096
AngleZ:
	dc.w	0
Rings:						; number of rings - 1
	dc.w	0

*============================================================================
* Plot the sphere. It grows: one more ring each frame until there are 18, and
* their 18 brothers.
*============================================================================
PlotSphere:
	move.l	ExtraMem,a0
	lea	LineTab+128*2(a0),a1
	lea	ByteTab+160(a0),a2
	lea	Centres(a0),a3
	move.l	RadiusPtr(pc),a4
	move.l	DrawScreen(pc),a6
	move.w	Rings(pc),d6
.ring
	move.l	ExtraMem,a5
	lea	Circle(a5),a0
	move.w	(a4)+,d5
	lea	RowTab(a5),a5
	add.w	d5,d5
	move.w	0(a5,d5.w),d5			; row of this radius
	move.l	ExtraMem,a5
	lea	MulTab+200(a5),a5
	add.w	d5,a5
	move.w	(a3)+,d3			; centre of the ring
	move.w	(a3)+,d4
	move.w	#$27ff,d5			; 10239 = last byte of the screen

*----------------------------------------------------------------------------
* 36 dots, and 36 on the other side
*----------------------------------------------------------------------------
.dot
	REPT	36
	move.w	(a0)+,d0
	move.w	(a0)+,d1
	move.w	0(a5,d0.w),d0			; x * radius
	move.w	0(a5,d1.w),d1
	add.w	d3,d0				; + centre
	add.w	d4,d1
	add.w	d1,d1
	moveq	#0,d2
	move.b	0(a2,d0.w),d2			; x / 8 ...
	add.w	0(a1,d1.w),d2			; ... + y * 40
	bset.b	d0,0(a6,d2.w)
	neg.w	d2				; now -x,-y
	add.w	d5,d2
	not.b	d0
	bset.b	d0,0(a6,d2.w)
	ENDR
	dbf	d6,.ring
	cmpi.w	#17,Rings			; one ring more
	beq.s	.end
	addq.w	#1,Rings
.end
	rts

*----------------------------------------------------------------------------
* Plot the man: 36 rings with 18 dots.
*----------------------------------------------------------------------------
PlotMan:
	move.l	ExtraMem,a0
	lea	LineTab+128*2(a0),a1
	lea	ByteTab+160(a0),a2
	lea	Centres(a0),a3
	move.l	RadiusPtr(pc),a4
	move.l	DrawScreen(pc),a6
	moveq	#35,d6
.ring
	move.l	ExtraMem,a5
	lea	Circle(a5),a0
	move.w	(a4)+,d5
	lea	RowTab(a5),a5
	add.w	d5,d5
	move.w	0(a5,d5.w),d5
	move.l	ExtraMem,a5
	lea	MulTab+200(a5),a5
	add.w	d5,a5
	move.w	(a3)+,d3
	move.w	(a3)+,d4
.dot
	REPT	18
	move.w	(a0)+,d0
	move.w	(a0)+,d1
	move.w	0(a5,d0.w),d0
	move.w	0(a5,d1.w),d1
	add.w	d3,d0
	add.w	d4,d1
	add.w	d1,d1
	moveq	#0,d2
	move.b	0(a2,d0.w),d2
	add.w	0(a1,d1.w),d2
	bset.b	d0,0(a6,d2.w)
	ENDR
	dbf	d6,.ring
	rts

*============================================================================
* Rotate the circle, then the centres.
*============================================================================
RotateAll:
	move.l	CircPtr(pc),a5
	move.l	ExtraMem,a6
	lea	Circle(a6),a6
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
	cmpi.w	#$8000,d5
	beq.w	RotateCentres
	move.w	(a5)+,d6
	moveq	#0,d7				; the circle is flat: z = 0
; Three multiplications instead of four:
; (x+y)*(sin+cos) - y*sin - x*cos = x*sin + y*cos
	move.l	a2,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	add.w	d1,d2
	muls.w	d6,d0
	muls.w	d5,d1
	add.w	d5,d6
	move.l	d1,d5
	sub.l	d0,d5
	swap	d5
	add.w	d5,d5
	add.w	d5,d5
	muls.w	d2,d6
	sub.l	d0,d6
	sub.l	d1,d6
	swap	d6
	add.w	d6,d6
	add.w	d6,d6
	move.l	a4,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	add.w	d1,d2
	muls.w	d5,d0
	muls.w	d7,d1
	add.w	d7,d5
	move.l	d1,d7
	sub.l	d0,d7
	swap	d7
	add.w	d7,d7
	add.w	d7,d7
	muls.w	d2,d5
	sub.l	d0,d5
	sub.l	d1,d5
	swap	d5
	add.w	d5,d5
	add.w	d5,d5
	move.l	a3,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	add.w	d1,d2
	muls.w	d6,d0
	muls.w	d7,d1
	add.w	d7,d6
	move.l	d1,d7
	sub.l	d0,d7
	swap	d7
	add.w	d7,d7
	add.w	d7,d7
	muls.w	d2,d6
	sub.l	d0,d6
	sub.l	d1,d6
	swap	d6
	add.w	d6,d6
	add.w	d6,d6
	moveq	#-2,d7				; an even number, it's an offset in the table
	asr.w	#3,d5
	asr.w	#3,d6
	and.w	d7,d5
	and.w	d7,d6
	move.w	d5,d3				; the point on the other side
	move.w	d6,d4
	neg.w	d3
	neg.w	d4
	movem.w	d3-d6,(a6)
	add.w	#8,a6
	bra.w	.loop

RotateCentres:
	move.l	CentrePtr(pc),a5
	move.l	ExtraMem,a6
	lea	Centres(a6),a6
.loop
	move.w	(a5)+,d5
	cmpi.w	#$8000,d5
	beq.w	RotateRts
	move.w	(a5)+,d6
	move.w	(a5)+,d7
	move.l	a2,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	add.w	d1,d2
	muls.w	d6,d0
	muls.w	d5,d1
	add.w	d5,d6
	move.l	d1,d5
	sub.l	d0,d5
	swap	d5
	add.w	d5,d5
	add.w	d5,d5
	muls.w	d2,d6
	sub.l	d0,d6
	sub.l	d1,d6
	swap	d6
	add.w	d6,d6
	add.w	d6,d6
	move.l	a4,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	add.w	d1,d2
	muls.w	d5,d0
	muls.w	d7,d1
	add.w	d7,d5
	move.l	d1,d7
	sub.l	d0,d7
	swap	d7
	add.w	d7,d7
	add.w	d7,d7
	muls.w	d2,d5
	sub.l	d0,d5
	sub.l	d1,d5
	swap	d5
	add.w	d5,d5
	add.w	d5,d5
	move.l	a3,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	add.w	d1,d2
	muls.w	d6,d0
	muls.w	d7,d1
	add.w	d7,d6
	move.l	d1,d7
	sub.l	d0,d7
	swap	d7
	add.w	d7,d7
	add.w	d7,d7
	muls.w	d2,d6
	sub.l	d0,d6
	sub.l	d1,d6
	swap	d6
	add.w	d6,d6
	add.w	d6,d6
	asr.w	#4,d5
	asr.w	#4,d6
	movem.w	d5-d6,(a6)
	addq.w	#4,a6
	bra.w	.loop

RotateRts:
	rts

*----------------------------------------------------------------------------
* The circle for the sphere, 18 x (x,y)
*----------------------------------------------------------------------------
Circle36:
	dc.w	-1600,0
	dc.w	-1568,288
	dc.w	-1504,544
	dc.w	-1376,800
	dc.w	-1216,1024
	dc.w	-1024,1216
	dc.w	-800,1376
	dc.w	-544,1504
	dc.w	-288,1568
	dc.w	0,1600
	dc.w	288,1568
	dc.w	544,1504
	dc.w	800,1376
	dc.w	1024,1216
	dc.w	1216,1024
	dc.w	1376,800
	dc.w	1504,544
	dc.w	1568,288
	dc.w	-32768

*----------------------------------------------------------------------------
* The circle for the man, 9 x (x,y)
*----------------------------------------------------------------------------
Circle18:
	dc.w	-1600,0
	dc.w	-1504,544
	dc.w	-1216,1024
	dc.w	-800,1376
	dc.w	-288,1568
	dc.w	288,1568
	dc.w	800,1376
	dc.w	1216,1024
	dc.w	1504,544
	dc.w	-32768
CircPtr:
	dc.l	$00061d2a
CentrePtr:
	dc.l	$00061dee
RadiusPtr:
	dc.l	$00061ec8
HalfCentres:					; half a sphere: x,y,z of 18 rings
	dc.w	0,0,64
	dc.w	0,0,224
	dc.w	0,0,352
	dc.w	0,0,480
	dc.w	0,0,608
	dc.w	0,0,736
	dc.w	0,0,864
	dc.w	0,0,960
	dc.w	0,0,1088
	dc.w	0,0,1184
	dc.w	0,0,1280
	dc.w	0,0,1344
	dc.w	0,0,1408
	dc.w	0,0,1472
	dc.w	0,0,1536
	dc.w	0,0,1568
	dc.w	0,0,1600
	dc.w	0,0,1600
	dc.w	-32768
HalfRadii:
	dc.w	$0040,$003f,$003e,$003d,$003b,$0039,$0036,$0033
	dc.w	$002f,$002b,$0027,$0022,$001e,$0018,$0013,$000e
	dc.w	$0008,$0003
ShapeCentres:					; what we see now
	dc.w	0,0,64
	dc.w	0,0,224
	dc.w	0,0,352
	dc.w	0,0,480
	dc.w	0,0,608
	dc.w	0,0,736
	dc.w	0,0,864
	dc.w	0,0,960
	dc.w	0,0,1088
	dc.w	0,0,1184
	dc.w	0,0,1280
	dc.w	0,0,1344
	dc.w	0,0,1408
	dc.w	0,0,1472
	dc.w	0,0,1536
	dc.w	0,0,1568
	dc.w	0,0,1600
	dc.w	0,0,1600
	dc.w	0,0,-64
	dc.w	0,0,-224
	dc.w	0,0,-352
	dc.w	0,0,-480
	dc.w	0,0,-608
	dc.w	0,0,-736
	dc.w	0,0,-864
	dc.w	0,0,-960
	dc.w	0,0,-1088
	dc.w	0,0,-1184
	dc.w	0,0,-1280
	dc.w	0,0,-1344
	dc.w	0,0,-1408
	dc.w	0,0,-1472
	dc.w	0,0,-1536
	dc.w	0,0,-1568
	dc.w	0,0,-1600
	dc.w	0,0,-1600
	dc.w	-32768
ShapeRadii:
	dc.w	$0040,$003f,$003e,$003d,$003b,$0039,$0036,$0033
	dc.w	$002f,$002b,$0027,$0022,$001e,$0018,$0013,$000e
	dc.w	$0008,$0003,$0040,$003f,$003e,$003d,$003b,$0039
	dc.w	$0036,$0033,$002f,$002b,$0027,$0022,$001e,$0018
	dc.w	$0013,$000e,$0008,$0003
SphereCentres:					; a whole sphere
	dc.w	0,0,64
	dc.w	0,0,224
	dc.w	0,0,352
	dc.w	0,0,480
	dc.w	0,0,608
	dc.w	0,0,736
	dc.w	0,0,864
	dc.w	0,0,960
	dc.w	0,0,1088
	dc.w	0,0,1184
	dc.w	0,0,1280
	dc.w	0,0,1344
	dc.w	0,0,1408
	dc.w	0,0,1472
	dc.w	0,0,1536
	dc.w	0,0,1568
	dc.w	0,0,1600
	dc.w	0,0,1600
	dc.w	0,0,-64
	dc.w	0,0,-224
	dc.w	0,0,-352
	dc.w	0,0,-480
	dc.w	0,0,-608
	dc.w	0,0,-736
	dc.w	0,0,-864
	dc.w	0,0,-960
	dc.w	0,0,-1088
	dc.w	0,0,-1184
	dc.w	0,0,-1280
	dc.w	0,0,-1344
	dc.w	0,0,-1408
	dc.w	0,0,-1472
	dc.w	0,0,-1536
	dc.w	0,0,-1568
	dc.w	0,0,-1600
	dc.w	0,0,-1600
	dc.w	-32768
SphereRadii:
	dc.w	$0040,$003f,$003e,$003d,$003b,$0039,$0036,$0033
	dc.w	$002f,$002b,$0027,$0022,$001e,$0018,$0013,$000e
	dc.w	$0008,$0003,$0040,$003f,$003e,$003d,$003b,$0039
	dc.w	$0036,$0033,$002f,$002b,$0027,$0022,$001e,$0018
	dc.w	$0013,$000e,$0008,$0003
ManCentres:					; head, body, 2 arms, 2 legs
	dc.w	0,0,-1056
	dc.w	0,0,-992
	dc.w	0,0,-928
	dc.w	0,0,-864
	dc.w	0,0,-800
	dc.w	0,0,-736
	dc.w	0,0,-640
	dc.w	0,0,-480
	dc.w	0,0,-320
	dc.w	0,0,-160
	dc.w	0,0,0
	dc.w	0,0,160
	dc.w	0,0,320
	dc.w	0,0,480
	dc.w	-384,0,-480
	dc.w	-384,0,-384
	dc.w	-416,0,-256
	dc.w	-416,0,-96
	dc.w	-416,0,64
	dc.w	384,0,-480
	dc.w	384,0,-384
	dc.w	416,0,-256
	dc.w	416,0,-96
	dc.w	416,0,64
	dc.w	-192,0,640
	dc.w	-192,-32,800
	dc.w	-192,-64,960
	dc.w	-224,-64,1120
	dc.w	-224,-96,1280
	dc.w	-224,-96,1440
	dc.w	192,0,640
	dc.w	192,-32,800
	dc.w	192,-64,960
	dc.w	224,-64,1120
	dc.w	224,-96,1280
	dc.w	224,-96,1440
	dc.w	-32768
ManRadii:
	dc.w	$0005,$0006,$0007,$0007,$0006,$0005,$0007,$000a
	dc.w	$000d,$000f,$000f,$000f,$000d,$000b,$0003,$0005
	dc.w	$0005,$0004,$0004,$0003,$0005,$0005,$0004,$0004
	dc.w	$0006,$0006,$0005,$0005,$0004,$0004,$0006,$0006
	dc.w	$0005,$0005,$0004,$0004
DrawScreen:
	dc.l	$00062c5a

SwapScreens:
	move.l	DrawScreen(pc),d0
	lea	BplPtrs(pc),a0
	lea	ClearPtr(pc),a1
	move.w	d0,6(a0)
	move.w	d0,6(a1)
	swap	d0
	move.w	d0,2(a0)
	move.w	d0,2(a1)
	lea	DrawScreen(pc),a0
	lea	Screen1,a1
	lea	Screen2,a2
	cmp.l	(a0),a1
	beq.s	.skip
	move.l	a1,(a0)
	rts
.skip
	move.l	a2,(a0)
	rts
Copper:
	dc.w	SPR0PTH,Sprites>>16,SPR0PTL,Sprites&$ffff
	dc.w	SPR1PTH,$0006
	dc.w	SPR1PTL,$7de2
	dc.w	SPR2PTH,$0006
	dc.w	SPR2PTL,$7f6a
	dc.w	SPR3PTH,$0006
	dc.w	SPR3PTL,$80f2
	dc.w	SPR4PTH,$0006
	dc.w	SPR4PTL,$827a
	dc.w	SPR5PTH,$0006
	dc.w	SPR5PTL,$8402
	dc.w	SPR6PTH,$0006
	dc.w	SPR6PTL,$858a
	dc.w	SPR7PTH,$0006
	dc.w	SPR7PTL,$8712
	dc.w	DIWSTRT,$2c81
	dc.w	DIWSTOP,$2cc1
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	COLOR00,$0103
	dc.w	COLOR01
DotCol:
	dc.w	$0769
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
	dc.w	$1001,$fffe			; wait line 16
BplPtrs:
	dc.w	BPL1PTH,PartInit>>16,BPL1PTL,PartInit&$ffff
	dc.w	BPL1MOD,$0000
	dc.w	BPL2MOD,$0000
	dc.w	BPLCON0,$1200			; 1 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
ClearBlit:
	dc.w	$f011,$fffe			; wait line 240
ClearPtr:
	dc.w	BLTDPTH,$0000
	dc.w	BLTDPTL,$0000
	dc.w	BLTDMOD,$0000
	dc.w	BLTCON0,$0100			; channels D, D=0 (clear)
	dc.w	BLTCON1,$0000
	dc.w	BLTSIZE,$4014			; 256 lines x 20 words
	dc.w	$ffff,$fffe			; end of list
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
