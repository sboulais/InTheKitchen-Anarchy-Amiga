*----------------------------------------------------------------------------
* Bobby.s - Bobby - balls on a sine scroller
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
Scroll1		equ	$71838		; 320x64, one bitplane
Scroll2		equ	$72260
Screen1		equ	$72cb0		; 320x256, 2 bitplanes, interleaved
Screen2		equ	$77d00
TextBuf		equ	$7cd00		; 336x14, the straight scroller

	org	$70000


*----------------------------------------------------------------------------
* 35 balls bounce on a sine scroller - really: the scroller leaves behind a
* table with the height of the wave for all 320 columns. When a ball falls
* deeper than that it jumps up again, and the slope of the wave kicks it to the
* left or to the right.
*
* The scroller goes up and down in steps of one dot, that means 320 blits of
* one word each per frame. The 16 blits for one word are unrolled, only the
* mask is different.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,VEC_LEVEL3.w
	rts

Init:
	lea	BallTab(pc),a0			; put the balls on a diagonal line
	move.w	#34,d0
	moveq	#0,d1
	moveq	#0,d2
.loop
	move.w	d1,(a0)
	move.w	d2,2(a0)
	add.w	#16,a0
	addi.w	#9,d1
	addi.w	#6,d2
	dbf	d0,.loop
; The sine tables count lines, make bytes out of that (and half the height).
	lea	Wave1(pc),a0
	move.w	#$1ff,d7
.sine1
	move.w	(a0),d0
	lsr.w	#1,d0
	mulu.w	#40,d0
	move.w	d0,(a0)+
	dbf	d7,.sine1
	lea	Wave2(pc),a0
	move.w	#$17f,d7
.sine2
	move.w	(a0),d0
	lsr.w	#1,d0
	mulu.w	#40,d0
	move.w	d0,(a0)+
	dbf	d7,.sine2
	lea	DrawScroll+4(pc),a0		; clear all screens
	move.w	#$2dce,d0
.loop2
	clr.l	(a0)+
	dbf	d0,.loop2
	rts
PartTime:
	dc.w	$0384

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	move.w	#$8400,CUSTOM+DMACON		; blitter nasty! The processor has to wait
	bsr.w	SwapScreens
	bsr.w	SineScroller
	bsr.w	Balls
	bsr.w	FadeInOut
	trap	#1
	subq.w	#1,PartTime
	bne.w	.wait
	move.w	#1,PartDone.w
	move.w	#$400,CUSTOM+DMACON		; be nice again
.wait
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.wait
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

FadeInOut:
	move.w	PartTime(pc),d0
	cmpi.w	#$2f0,d0
	bgt.w	FadeIn
	cmpi.w	#16,d0
	blt.w	FadeOut
	rts

FadeIn:
	lea	PalRegs(pc),a0
	lea	Palette(pc),a1
	moveq	#7,d7
.loop
	move.w	(a0),d0
	move.w	(a1)+,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
	rts

FadeOut:
	lea	PalRegs(pc),a0
	moveq	#7,d7
.loop
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
	rts
Palette:
	dc.w	$0103,$0f6a,$0a35,$0512,$0759,$0759,$0759,$0759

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

SineScroller:
	bsr.w	ScrollText
	bsr.w	ClearScroll
	bsr.w	DoSine
	rts

*============================================================================
* Put the straight scroller on the wave, column by column.
*============================================================================
DoSine:
	btst.b	#14,CUSTOM+DMACONR
	bne.w	DoSine
	lea	CUSTOM,a6
	move.l	#TextBuf,d2			; source
	move.l	DrawScroll(pc),a1		; destination
	move.w	#$26,BLTDMOD(a6)
	move.w	#$26,BLTBMOD(a6)
	move.w	#$28,BLTAMOD(a6)
	move.w	#$dfc,BLTCON0(a6)		; D = A OR B
	move.w	#0,BLTCON1(a6)
	lea	BLTSIZE(a6),a5			; saves 4 cycles per blit
	lea	Wave1(pc),a2
	add.w	Wave1Pos(pc),a2
	lea	Wave2(pc),a4
	add.w	Wave2Pos(pc),a4
	lea	Heights(pc),a0
	moveq	#19,d0
.word
	move.w	(a2)+,d1			; height = sum of two waves
	add.w	(a4)+,d1
	move.w	d1,(a0)+			; remember it for the balls
	lea	0(a1,d1.w),a3
	move.l	#$80008000,BLTAFWM(a6)		; mask for column 0
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)			; 14 lines x 1 word
; ... and so on for the other 15 columns
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$40004000,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$20002000,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$10001000,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$8000800,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$4000400,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$2000200,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$1000100,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$800080,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$400040,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$200020,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$100010,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$80008,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$40004,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$20002,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	move.w	(a2)+,d1
	add.w	(a4)+,d1
	move.w	d1,(a0)+
	lea	0(a1,d1.w),a3
	move.l	#$10001,BLTAFWM(a6)
	move.l	a3,BLTDPT(a6)
	move.l	a3,BLTBPT(a6)
	move.l	d2,BLTAPT(a6)
	move.w	#$381,(a5)
	addq.w	#2,d2				; next word
	addq.w	#2,a1
	dbf	d0,.word
	addi.w	#4,Wave1Pos			; the two waves have different speeds
	andi.w	#$ff,Wave1Pos
	addi.w	#2,Wave2Pos
	andi.w	#$7f,Wave2Pos
	rts
Wave1Pos:
	dc.w	0
Wave2Pos:
	dc.w	0
Wave1:
	dc.w	$0000,$0000,$0000,$0000,$0000,$0001,$0001,$0001
	dc.w	$0002,$0002,$0003,$0004,$0004,$0005,$0006,$0006
	dc.w	$0007,$0008,$0009,$000a,$000b,$000c,$000d,$000e
	dc.w	$000f,$0011,$0012,$0013,$0014,$0015,$0017,$0018
	dc.w	$0019,$001a,$001b,$001d,$001e,$001f,$0020,$0021
	dc.w	$0023,$0024,$0025,$0026,$0027,$0028,$0029,$002a
	dc.w	$002b,$002c,$002c,$002d,$002e,$002e,$002f,$0030
	dc.w	$0030,$0031,$0031,$0031,$0032,$0032,$0032,$0032
	dc.w	$0032,$0032,$0032,$0032,$0032,$0031,$0031,$0031
	dc.w	$0030,$0030,$002f,$002e,$002e,$002d,$002c,$002c
	dc.w	$002b,$002a,$0029,$0028,$0027,$0026,$0025,$0024
	dc.w	$0023,$0021,$0020,$001f,$001e,$001d,$001b,$001a
	dc.w	$0019,$0018,$0017,$0015,$0014,$0013,$0012,$0011
	dc.w	$000f,$000e,$000d,$000c,$000b,$000a,$0009,$0008
	dc.w	$0007,$0006,$0006,$0005,$0004,$0004,$0003,$0002
	dc.w	$0002,$0001,$0001,$0001,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0001,$0001,$0001
	dc.w	$0002,$0002,$0003,$0004,$0004,$0005,$0006,$0006
	dc.w	$0007,$0008,$0009,$000a,$000b,$000c,$000d,$000e
	dc.w	$000f,$0011,$0012,$0013,$0014,$0015,$0017,$0018
	dc.w	$0019,$001a,$001b,$001d,$001e,$001f,$0020,$0021
	dc.w	$0023,$0024,$0025,$0026,$0027,$0028,$0029,$002a
	dc.w	$002b,$002c,$002c,$002d,$002e,$002e,$002f,$0030
	dc.w	$0030,$0031,$0031,$0031,$0032,$0032,$0032,$0032
	dc.w	$0032,$0032,$0032,$0032,$0032,$0031,$0031,$0031
	dc.w	$0030,$0030,$002f,$002e,$002e,$002d,$002c,$002c
	dc.w	$002b,$002a,$0029,$0028,$0027,$0026,$0025,$0024
	dc.w	$0023,$0021,$0020,$001f,$001e,$001d,$001b,$001a
	dc.w	$0019,$0018,$0017,$0015,$0014,$0013,$0012,$0011
	dc.w	$000f,$000e,$000d,$000c,$000b,$000a,$0009,$0008
	dc.w	$0007,$0006,$0006,$0005,$0004,$0004,$0003,$0002
	dc.w	$0002,$0001,$0001,$0001,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0001,$0001,$0001
	dc.w	$0002,$0002,$0003,$0004,$0004,$0005,$0006,$0006
	dc.w	$0007,$0008,$0009,$000a,$000b,$000c,$000d,$000e
	dc.w	$000f,$0011,$0012,$0013,$0014,$0015,$0017,$0018
	dc.w	$0019,$001a,$001b,$001d,$001e,$001f,$0020,$0021
	dc.w	$0023,$0024,$0025,$0026,$0027,$0028,$0029,$002a
	dc.w	$002b,$002c,$002c,$002d,$002e,$002e,$002f,$0030
	dc.w	$0030,$0031,$0031,$0031,$0032,$0032,$0032,$0032
	dc.w	$0032,$0032,$0032,$0032,$0032,$0031,$0031,$0031
	dc.w	$0030,$0030,$002f,$002e,$002e,$002d,$002c,$002c
	dc.w	$002b,$002a,$0029,$0028,$0027,$0026,$0025,$0024
	dc.w	$0023,$0021,$0020,$001f,$001e,$001d,$001b,$001a
	dc.w	$0019,$0018,$0017,$0015,$0014,$0013,$0012,$0011
	dc.w	$000f,$000e,$000d,$000c,$000b,$000a,$0009,$0008
	dc.w	$0007,$0006,$0006,$0005,$0004,$0004,$0003,$0002
	dc.w	$0002,$0001,$0001,$0001,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0001,$0001,$0001
	dc.w	$0002,$0002,$0003,$0004,$0004,$0005,$0006,$0006
	dc.w	$0007,$0008,$0009,$000a,$000b,$000c,$000d,$000e
	dc.w	$000f,$0011,$0012,$0013,$0014,$0015,$0017,$0018
	dc.w	$0019,$001a,$001b,$001d,$001e,$001f,$0020,$0021
	dc.w	$0023,$0024,$0025,$0026,$0027,$0028,$0029,$002a
	dc.w	$002b,$002c,$002c,$002d,$002e,$002e,$002f,$0030
	dc.w	$0030,$0031,$0031,$0031,$0032,$0032,$0032,$0032
	dc.w	$0032,$0032,$0032,$0032,$0032,$0031,$0031,$0031
	dc.w	$0030,$0030,$002f,$002e,$002e,$002d,$002c,$002c
	dc.w	$002b,$002a,$0029,$0028,$0027,$0026,$0025,$0024
	dc.w	$0023,$0021,$0020,$001f,$001e,$001d,$001b,$001a
	dc.w	$0019,$0018,$0017,$0015,$0014,$0013,$0012,$0011
	dc.w	$000f,$000e,$000d,$000c,$000b,$000a,$0009,$0008
	dc.w	$0007,$0006,$0006,$0005,$0004,$0004,$0003,$0002
	dc.w	$0002,$0001,$0001,$0001,$0000,$0000,$0000,$0000
Wave2:
	dc.w	$0000,$0000,$0001,$0001,$0002,$0004,$0005,$0006
	dc.w	$0008,$000a,$000c,$000e,$0011,$0013,$0015,$0018
	dc.w	$001a,$001d,$001f,$0021,$0024,$0026,$0028,$002a
	dc.w	$002c,$002d,$002e,$0030,$0031,$0031,$0032,$0032
	dc.w	$0032,$0032,$0031,$0031,$0030,$002e,$002d,$002c
	dc.w	$002a,$0028,$0026,$0024,$0021,$001f,$001d,$001a
	dc.w	$0018,$0015,$0013,$0011,$000e,$000c,$000a,$0008
	dc.w	$0006,$0005,$0004,$0002,$0001,$0001,$0000,$0000
	dc.w	$0000,$0000,$0001,$0001,$0002,$0004,$0005,$0006
	dc.w	$0008,$000a,$000c,$000e,$0011,$0013,$0015,$0018
	dc.w	$001a,$001d,$001f,$0021,$0024,$0026,$0028,$002a
	dc.w	$002c,$002d,$002e,$0030,$0031,$0031,$0032,$0032
	dc.w	$0032,$0032,$0031,$0031,$0030,$002e,$002d,$002c
	dc.w	$002a,$0028,$0026,$0024,$0021,$001f,$001d,$001a
	dc.w	$0018,$0015,$0013,$0011,$000e,$000c,$000a,$0008
	dc.w	$0006,$0005,$0004,$0002,$0001,$0001,$0000,$0000
	dc.w	$0000,$0000,$0001,$0001,$0002,$0004,$0005,$0006
	dc.w	$0008,$000a,$000c,$000e,$0011,$0013,$0015,$0018
	dc.w	$001a,$001d,$001f,$0021,$0024,$0026,$0028,$002a
	dc.w	$002c,$002d,$002e,$0030,$0031,$0031,$0032,$0032
	dc.w	$0032,$0032,$0031,$0031,$0030,$002e,$002d,$002c
	dc.w	$002a,$0028,$0026,$0024,$0021,$001f,$001d,$001a
	dc.w	$0018,$0015,$0013,$0011,$000e,$000c,$000a,$0008
	dc.w	$0006,$0005,$0004,$0002,$0001,$0001,$0000,$0000
	dc.w	$0000,$0000,$0001,$0001,$0002,$0004,$0005,$0006
	dc.w	$0008,$000a,$000c,$000e,$0011,$0013,$0015,$0018
	dc.w	$001a,$001d,$001f,$0021,$0024,$0026,$0028,$002a
	dc.w	$002c,$002d,$002e,$0030,$0031,$0031,$0032,$0032
	dc.w	$0032,$0032,$0031,$0031,$0030,$002e,$002d,$002c
	dc.w	$002a,$0028,$0026,$0024,$0021,$001f,$001d,$001a
	dc.w	$0018,$0015,$0013,$0011,$000e,$000c,$000a,$0008
	dc.w	$0006,$0005,$0004,$0002,$0001,$0001,$0000,$0000
	dc.w	$0000,$0000,$0001,$0001,$0002,$0004,$0005,$0006
	dc.w	$0008,$000a,$000c,$000e,$0011,$0013,$0015,$0018
	dc.w	$001a,$001d,$001f,$0021,$0024,$0026,$0028,$002a
	dc.w	$002c,$002d,$002e,$0030,$0031,$0031,$0032,$0032
	dc.w	$0032,$0032,$0031,$0031,$0030,$002e,$002d,$002c
	dc.w	$002a,$0028,$0026,$0024,$0021,$001f,$001d,$001a
	dc.w	$0018,$0015,$0013,$0011,$000e,$000c,$000a,$0008
	dc.w	$0006,$0005,$0004,$0002,$0001,$0001,$0000,$0000
	dc.w	$0000,$0000,$0001,$0001,$0002,$0004,$0005,$0006
	dc.w	$0008,$000a,$000c,$000e,$0011,$0013,$0015,$0018
	dc.w	$001a,$001d,$001f,$0021,$0024,$0026,$0028,$002a
	dc.w	$002c,$002d,$002e,$0030,$0031,$0031,$0032,$0032
	dc.w	$0032,$0032,$0031,$0031,$0030,$002e,$002d,$002c
	dc.w	$002a,$0028,$0026,$0024,$0021,$001f,$001d,$001a
	dc.w	$0018,$0015,$0013,$0011,$000e,$000c,$000a,$0008
	dc.w	$0006,$0005,$0004,$0002,$0001,$0001,$0000,$0000
ScrollCnt:
	dc.w	0

*----------------------------------------------------------------------------
* The straight scroller: two dots per frame, a letter every 4 frames.
*----------------------------------------------------------------------------
ScrollText:
	lea	CUSTOM,a6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	#TextBuf+14*42-2,BLTAPT(a6)
	move.l	#TextBuf+14*42-2,BLTDPT(a6)
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#0,BLTAMOD(a6)
	move.l	#$29f00002,BLTCON0(a6)		; shift 2 to the left
	move.w	#$395,BLTSIZE(a6)		; 14 lines x 21 words
	addq.w	#1,ScrollCnt
	cmpi.w	#4,ScrollCnt
	beq.w	.next
	rts
.next
	clr.w	ScrollCnt
	lea	ScrollMsg(pc),a0
	add.w	TextPos(pc),a0
	moveq	#0,d0
	move.b	(a0),d0
	bne.w	.char
	clr.w	TextPos
	bra.w	.next				; end of text, start again
.char
	addq.w	#1,TextPos
	subi.b	#32,d0
	lea	Font(pc),a0			; 8x14 dots per letter, 60 in a row
	add.w	d0,a0
	lea	TextBuf+40,a1
	moveq	#13,d0				; the blitter must be ready
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop2
.loop3
	move.b	(a0),(a1)
	add.w	#60,a0
	add.w	#42,a1
	dbf	d0,.loop3
	rts
TextPos:
	dc.w	0
ScrollMsg:
	dc.b	" GREETINGS COMING UP:     MELON DEZIGN, BRAINSTORM, TSL,"
	dc.b	" SANITY, ANDROMEDA, PHENOMENA, SONIC, COMPLEX, CRYSTAL, "
	dc.b	"ALCATRAZ, SHINING, NEMESIS, PMC, TRSI, STB, DUAL CREW, C"
	dc.b	"RYPTOBURNERS, FLT, FUSION, SPACEBALLS AND DIGITAL!    ",$00
	dc.b	$00

Balls:
	bsr.w	MoveBalls
	bsr.w	ClearBalls
	bsr.w	DrawBalls
	rts
GravityCnt:
	dc.w	0

*============================================================================
* Move the balls.
*============================================================================
MoveBalls:
	addq.w	#1,GravityCnt
	lea	BallTab(pc),a0
	lea	Heights(pc),a1
	move.w	(a1),-2(a1)			; one more column at both ends, for the slope
	move.w	$27e(a1),$280(a1)
	move.w	#34,d7
.ball
	move.w	$e(a0),d0
	add.w	d0,(a0)
	bge.w	.right				; left border
	neg.w	$e(a0)
	clr.w	(a0)
.right
	cmpi.w	#$13a,(a0)
	ble.w	.vertical
	neg.w	$e(a0)
	move.w	#$13a,(a0)
.vertical
	move.w	$c(a0),d0
	add.w	d0,2(a0)			; y = y + speed
	blt.w	.top
	move.w	(a0),d0				; how high is the wave here?
	add.w	d0,d0
	move.w	0(a1,d0.w),d0
	divu.w	#40,d0
	addi.w	#186,d0
	cmp.w	2(a0),d0			; is the ball above it?
	blt.w	.bounce
; Gravity: one line per frame faster - but only every fourth frame.
	cmpi.w	#4,GravityCnt
	bne.w	.next
	addi.w	#1,$c(a0)
.next
	add.w	#16,a0
	dbf	d7,.ball
	cmpi.w	#4,GravityCnt
	bne.w	.end
	clr.w	GravityCnt
.end
	rts
.top
	clr.w	2(a0)				; upper border
	neg.w	$c(a0)
	bra.w	.next
.bounce
	move.w	d0,2(a0)
	move.w	#-9,$c(a0)			; jump!
; new x speed = slope of the wave
	move.w	(a0),d0
	add.w	d0,d0
	move.w	2(a1,d0.w),d1
	sub.w	-2(a1,d0.w),d1
	ext.l	d1
	divs.w	#40,d1
	move.w	d1,$e(a0)
	bra.w	.next
HeightLeft:
	dc.w	0
Heights:
	ds.w	321

*----------------------------------------------------------------------------
* Draw the balls: 5x5 dots, 2 bitplanes.
*----------------------------------------------------------------------------
DrawBalls:
	lea	BallTab(pc),a0
	lea	CUSTOM,a6
	move.w	#34,d7
.ball
	moveq	#0,d0
	move.w	(a0),d0
	move.w	2(a0),d1
	add.w	#16,a0
	move.w	d0,d2
	lsr.w	#4,d0
	add.w	d0,d0
	muls.w	#80,d1
	add.l	d1,d0
	add.l	DrawScreen(pc),d0
	andi.w	#$f,d2
	ror.w	#4,d2
	move.w	d2,d1
	swap	d1
	ori.w	#$fca,d2			; A = mask, B = ball, C = screen
	move.w	d2,d1
	swap	d1
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTCPT(a6)
	move.l	d0,BLTDPT(a6)
	move.l	#BallMask,BLTAPT(a6)
	move.l	#BallGfx,BLTBPT(a6)
	move.l	#$fffe0024,BLTAMOD(a6)
	move.l	#$24fffe,BLTCMOD(a6)
	move.l	#$ffff0000,BLTAFWM(a6)
	move.l	d1,BLTCON0(a6)
	move.w	#$282,BLTSIZE(a6)		; (5 lines x 2 bitplanes) x 2 words
	dbf	d7,.ball
.end
	rts

*----------------------------------------------------------------------------
* x, y, x and y one frame ago, x and y two frames ago, y speed, x speed
*----------------------------------------------------------------------------
BallTab:
	ds.w	280

SwapScreens:
	move.l	DrawScreen(pc),d0
	lea	BplPtrs(pc),a0
	moveq	#1,d1
.loop
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	addi.l	#40,d0
	addq.w	#8,a0
	dbf	d1,.loop
	lea	DrawScreen(pc),a0
	lea	Screen1(pc),a1
	lea	Screen2,a2
	cmp.l	(a0),a1
	beq.w	.skip
	move.l	a1,(a0)
	bra.w	.skip2
.skip
	move.l	a2,(a0)
; one line too early, the scroller begins with an empty line
.skip2
	move.l	DrawScroll(pc),d0
	subi.l	#40,d0
	lea	ScrollPtr(pc),a0
	moveq	#0,d1				; only one bitplane
.loop2
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	addi.l	#40,d0
	addq.w	#8,a0
	dbf	d1,.loop2
	lea	DrawScroll(pc),a0
	lea	Scroll1(pc),a1
	lea	Scroll2(pc),a2
	cmp.l	(a0),a1
	beq.w	.skip3
	move.l	a1,(a0)
	rts
.skip3
	move.l	a2,(a0)
	rts

*----------------------------------------------------------------------------
* Clear the balls of two frames ago.
*----------------------------------------------------------------------------
ClearBalls:
	lea	BallTab(pc),a0
	move.w	#34,d7
	lea	CUSTOM,a6
.ball
	moveq	#0,d0
	move.w	8(a0),d0
	move.w	$a(a0),d1
	move.w	4(a0),8(a0)
	move.w	6(a0),$a(a0)
	move.w	(a0),4(a0)
	move.w	2(a0),6(a0)
	add.w	#16,a0
	lsr.w	#4,d0
	add.w	d0,d0
	subq.w	#1,d1
	muls.w	#80,d1
	add.l	d1,d0
	add.l	DrawScreen(pc),d0
	move.l	d0,BLTDPT(a6)
	move.w	#$24,BLTDMOD(a6)
	move.w	#$100,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#0,BLTCON1(a6)
	move.w	#$302,BLTSIZE(a6)		; 12 lines x 2 words
	dbf	d7,.ball
	rts

ClearScroll:
	lea	CUSTOM,a6
	move.l	DrawScroll(pc),d0
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTDPT(a6)
	move.w	#0,BLTDMOD(a6)
	move.w	#0,BLTCON1(a6)
	move.w	#$100,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$1014,BLTSIZE(a6)		; 64 lines x 20 words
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
	dc.w	COLOR00
PalRegs:
	dc.w	$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR02,$0103
	dc.w	COLOR03,$0103
	dc.w	COLOR06,$0103
	dc.w	COLOR07,$0103
	dc.w	$1001,$fffe			; wait line 16
BplPtrs:
	dc.w	BPL1PTH,$0006
	dc.w	BPL1PTL,$0000
	dc.w	BPL3PTH,$0006
	dc.w	BPL3PTL,$0000
ScrollPtr:
	dc.w	BPL2PTH,$0004
	dc.w	BPL2PTL,$0000
	dc.w	BPL1MOD,$0028
	dc.w	BPL2MOD,$ffd8
	dc.w	BPLCON0,$3200			; 3 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
	dc.w	$ec01,$fffe			; wait line 236
	dc.w	BPL2MOD,$0000
	dc.w	$ffff,$fffe			; end of list
Font:
	incbin	"data/Bobby.font.raw"		; 840 bytes
BallGfx:
	dc.w	$0000,$7000
	dc.w	$6800,$9800
	dc.w	$4800,$b800
	dc.w	$1800,$f800
	dc.w	$7000,$7000
BallMask:
	dc.w	$7000,$7000
	dc.w	$f800,$f800
	dc.w	$f800,$f800
	dc.w	$f800,$f800
	dc.w	$7000,$7000
DrawScreen:
	dc.l	$00072cb0
DrawScroll:
	dc.l	$00071838
