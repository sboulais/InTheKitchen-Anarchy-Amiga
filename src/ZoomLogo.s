*----------------------------------------------------------------------------
* ZoomLogo.s - Zooming logo
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
Screen1		equ	$421fa		; right after the program ...
Screen2		equ	$42722		; ... 44x30 bytes each

	org	$40000


*----------------------------------------------------------------------------
* The Anarchy logo zooms in as a filled vector outline. When it has reached
* full size it is swapped with the real, 32 colour picture of the same logo in
* one single colour, which then fades to its true colours - you don't see
* where the vectors stop and the pixels begin. At the end the picture is
* pushed off to the left with the blitter.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,VEC_LEVEL3.w
	rts

Init:
	lea	Screen1(pc),a0
	move.w	#660,d0
.loop
	clr.l	(a0)+
	dbf	d0,.loop
	rts
PartTime:					; 5 seconds
	dc.w	$00f9

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	trap	#1
	bsr.w	ZoomLogo
	bsr.w	FadeLogo
	bsr.w	PushOut
	subq.w	#1,PartTime
	bne.s	.skip
	move.w	#1,PartDone.w
.skip
	btst.b	#14,CUSTOM+DMACONR		; blitter is not even used here - standard interrupt end
	bne.w	.skip
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

*----------------------------------------------------------------------------
* The last 25 frames: push the picture out, 16 dots per frame.
*----------------------------------------------------------------------------
PushOut:
	cmpi.w	#25,PartTime
	bgt.s	.skip
	lea	CUSTOM,a6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	#LogoPic+2,BLTAPT(a6)		; from one word further to the right ...
	move.l	#LogoPic,BLTDPT(a6)
	move.l	#$20002,BLTAMOD(a6)
	move.l	#$9f00000,BLTCON0(a6)		; channels AD, D=A
	move.l	#$ffffffff,BLTAFWM(a6)
	move.w	#$2595,BLTSIZE(a6)		; 5 bitplanes x 30 lines
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop2
	move.l	#LogoPic+42,BLTDPT(a6)		; ... and clear the last column
	move.w	#$2a,BLTDMOD(a6)
	move.l	#$9000000,BLTCON0(a6)		; channels AD, D=0 (clear)
	move.w	#$2581,BLTSIZE(a6)		; 150 lines x 1 word
.loop3
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop3
.skip
	rts
HoldTime:
	dc.w	$0015

FadeLogo:
	move.w	ZoomDone(pc),d0
	beq.s	.skip2				; still zooming?
	move.l	#LogoCopper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	move.w	HoldTime(pc),d0
	beq.s	.skip
	subq.w	#1,HoldTime
	rts
.skip
	lea	RealPalette(pc),a1
	lea	LogoPalette(pc),a0
	moveq	#30,d7				; 31 colours
.loop
	move.w	(a0),d0
	move.w	(a1)+,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
.skip2
	rts

*----------------------------------------------------------------------------
* Move one colour (d0) one step towards another (d1). Red, green and blue
* are handled one by one, so call it at most 15 times and the colours match.
* Used in nearly every part of the demo.
*----------------------------------------------------------------------------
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
ZoomDone:
	dc.w	0
Scale:						; 8-33, 32 = the real size
	dc.w	$0008

ZoomLogo:
	move.w	ZoomDone(pc),d0
	bne.w	.skip2
	move.l	#ZoomCopper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	bsr.w	SwapScreens
	bsr.w	ClearScreen
	bsr.w	InitLine
; The outline is a list of lines that go on from the last point; $8000 says
; "start a new shape here".
	lea	Outline(pc),a0
	move.w	Scale(pc),d6
	move.w	(a0)+,d0
	move.w	(a0)+,d1
	muls.w	d6,d0				; point * scale / 32
	muls.w	d6,d1
	asr.w	#5,d0
	asr.w	#5,d1
	addi.w	#176,d0
	addi.w	#15,d1
	movem.w	d0-d1,-(sp)
	swap	d6
	move.w	#142,d6				; 143 lines
.loop
	swap	d6
	movem.w	(sp)+,d0-d1
	move.w	(a0)+,d2
	cmpi.w	#$8000,d2
	bne.w	.skip
	move.w	(a0)+,d0
	move.w	(a0)+,d1
	muls.w	d6,d0
	muls.w	d6,d1
	asr.w	#5,d0
	asr.w	#5,d1
	addi.w	#176,d0
	addi.w	#15,d1
	move.w	(a0)+,d2
.skip
	move.w	(a0)+,d3
	muls.w	d6,d2
	muls.w	d6,d3
	asr.w	#5,d2
	asr.w	#5,d3
	addi.w	#176,d2
	addi.w	#15,d3
	movem.w	d2-d3,-(sp)
	bsr.w	DrawLine			; draw it in one single bitplane
	swap	d6
	dbf	d6,.loop
	movem.w	(sp)+,d0-d1
; fill it: blitter backwards from the last word
	lea	CUSTOM,a6
	move.l	DrawScreen(pc),d0
	addi.l	#$526,d0
	moveq	#0,d1
	move.l	#$9f00012,d2
	moveq	#-1,d3
	move.w	#$796,d4
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop2
	move.l	d0,BLTAPT(a6)
	move.l	d0,BLTDPT(a6)
	move.l	d1,BLTAMOD(a6)
	move.l	d2,BLTCON0(a6)
	move.l	d3,BLTAFWM(a6)
	move.w	d4,BLTSIZE(a6)
	addq.w	#1,Scale
	cmpi.w	#33,Scale
	bne.s	.skip2
	addq.w	#1,ZoomDone
.skip2
	rts
Outline:					; x,y - made by hand in DPaint?
	dc.w	-140,4
	dc.w	-140,-3
	dc.w	-135,-8
	dc.w	-125,-11
	dc.w	-101,-11
	dc.w	-101,8
	dc.w	-135,8
	dc.w	-140,4
	dc.w	-32768,-129
	dc.w	5,-122
	dc.w	5,-108
	dc.w	0,-108
	dc.w	-7,-119
	dc.w	-8,-130
	dc.w	-4,-133
	dc.w	0,-133
	dc.w	3,-129
	dc.w	5,-32768
	dc.w	-95,-11
	dc.w	-74,-11
	dc.w	-69,-9
	dc.w	-61,-1
	dc.w	-59,3
	dc.w	-59,8
	dc.w	-68,8
	dc.w	-70,-1
	dc.w	-83,-8
	dc.w	-89,-8
	dc.w	-92,-3
	dc.w	-92,8
	dc.w	-99,8
	dc.w	-99,-8
	dc.w	-95,-11
	dc.w	-32768,-58
	dc.w	4,-58
	dc.w	-3,-53
	dc.w	-8,-43
	dc.w	-11,-19
	dc.w	-11,-19
	dc.w	8,-53
	dc.w	8,-58
	dc.w	4,-32768
	dc.w	-47,5
	dc.w	-40,5
	dc.w	-26,0
	dc.w	-26,-7
	dc.w	-37,-8
	dc.w	-48,-4
	dc.w	-51,0
	dc.w	-51,3
	dc.w	-47,5
	dc.w	-32768,-17
	dc.w	8,-17
	dc.w	-3,-12
	dc.w	-8,0
	dc.w	-11,23
	dc.w	-11,22
	dc.w	-8,5
	dc.w	-8,-7
	dc.w	-4,-10
	dc.w	0,-10
	dc.w	8,-17
	dc.w	8,-32768
	dc.w	19,4
	dc.w	19,-3
	dc.w	25,-9
	dc.w	35,-11
	dc.w	56,-11
	dc.w	58,-9
	dc.w	58,-7
	dc.w	53,-6
	dc.w	44,-8
	dc.w	28,-3
	dc.w	26,3
	dc.w	34,5
	dc.w	52,1
	dc.w	58,2
	dc.w	58,6
	dc.w	45,8
	dc.w	23,8
	dc.w	19,4
	dc.w	-32768,60
	dc.w	8,60
	dc.w	-13,68
	dc.w	-13,68
	dc.w	-9,85
	dc.w	-9,89
	dc.w	-7,99
	dc.w	3,99
	dc.w	8,90
	dc.w	8,90
	dc.w	3,85
	dc.w	-2,74
	dc.w	-6,67
	dc.w	-2,67
	dc.w	8,60
	dc.w	8,-32768
	dc.w	100,5
	dc.w	100,-3
	dc.w	106,-9
	dc.w	119,-11
	dc.w	120,-7
	dc.w	110,-4
	dc.w	107,2
	dc.w	113,4
	dc.w	131,2
	dc.w	131,-7
	dc.w	139,-7
	dc.w	139,11
	dc.w	133,15
	dc.w	123,15
	dc.w	119,11
	dc.w	129,11
	dc.w	132,8
	dc.w	104,8
	dc.w	100,5
	dc.w	-32768,144
	dc.w	7,144
	dc.w	-1,147
	dc.w	-4,152
	dc.w	-4,156
	dc.w	-1,156
	dc.w	5,153
	dc.w	8,147
	dc.w	8,144
	dc.w	7,-32768
	dc.w	-145,7
	dc.w	-145,-1
	dc.w	-148,-4
	dc.w	-153,-4
	dc.w	-157,-1
	dc.w	-157,5
	dc.w	-154,8
	dc.w	-148,8
	dc.w	-145,7
	dc.w	-32768,158
	dc.w	6,158
	dc.w	2,160
	dc.w	0,165
	dc.w	0,166
	dc.w	2,166
	dc.w	6,164
	dc.w	8,160
	dc.w	8,158
	dc.w	6,-32768
	dc.w	-159,6
	dc.w	-159,2
	dc.w	-161,0
	dc.w	-166,0
	dc.w	-167,2
	dc.w	-167,6
	dc.w	-165,8
	dc.w	-161,8
	dc.w	-159,6
	dc.w	-32768,168
	dc.w	9,168
	dc.w	4,173
	dc.w	4,173
	dc.w	9,168
	dc.w	9,-32768
	dc.w	-169,9
	dc.w	-169,4
	dc.w	-174,4
	dc.w	-174,9
	dc.w	-169,9
	dc.w	-32768

*----------------------------------------------------------------------------
* Prepare the blitter for lines.
*----------------------------------------------------------------------------
InitLine:
	lea	CUSTOM,a6
	moveq	#-1,d1
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d1,BLTAFWM(a6)
	move.w	#$8000,BLTADAT(a6)
	move.w	#$2c,BLTCMOD(a6)
	move.w	d1,BLTBDAT(a6)
	move.l	DrawScreen(pc),a5
	rts

*----------------------------------------------------------------------------
* Draw a line (d0,d1)-(d2,d3) for filling: one dot per line, XOR, and the first
* dot is inverted so that corners don't leak.
*----------------------------------------------------------------------------
DrawLine:
	cmp.w	d0,d2
	bne.s	.skip
	cmp.w	d1,d3
	beq.w	.end
.skip
	cmp.w	d1,d3
	bge.s	.skip2
	exg	d0,d2
	exg	d1,d3
.skip2
	move.w	d2,d5
	sub.w	d3,d1
	mulu.w	#44,d3				; 44 bytes per line
	moveq	#15,d4
	and.w	d2,d4
	sub.w	d2,d0
	blt.s	.skip6
	tst.w	d1
	blt.s	.skip4
; find the octant
	cmp.w	d0,d1
	bge.s	.skip3
	moveq	#19,d7
	bra.s	.octant
.skip3
	moveq	#3,d7
	exg	d0,d1
	bra.s	.octant
.skip4
	neg.w	d1
	cmp.w	d0,d1
	bge.s	.skip5
	moveq	#27,d7
	bra.s	.octant
.skip5
	moveq	#7,d7
	exg	d0,d1
	bra.s	.octant
.skip6
	neg.w	d0
	tst.w	d1
	blt.s	.skip8
	cmp.w	d0,d1
	bge.s	.skip7
	moveq	#23,d7
	bra.s	.octant
.skip7
	moveq	#11,d7
	exg	d0,d1
	bra.s	.octant
.skip8
	neg.w	d1
	cmp.w	d0,d1
	bge.s	.skip9
	moveq	#31,d7
	bra.s	.octant
.skip9
	moveq	#15,d7
	exg	d0,d1
.octant
	add.w	d1,d1
	lsr.w	#3,d2
	ext.l	d2
	add.l	d2,d3
	move.w	d1,d2
	sub.w	d0,d2
	bge.s	.skip10
	ori.w	#$40,d7				; SIGN bit
.skip10
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.skip10
	move.w	d2,BLTAPTL(a6)
	move.w	d1,BLTBMOD(a6)
	sub.w	d0,d2
	move.w	d2,BLTAMOD(a6)
	asl.w	#6,d0
	addi.w	#66,d0
	ror.w	#4,d4
	ori.w	#$b4a,d4			; $b4a: A, C, D and "XOR"
	swap	d7
	move.w	d4,d7
	swap	d7
	add.l	a5,d3
	move.l	d7,BLTCON0(a6)
	move.l	d3,a4
	not.w	d5
	bchg.b	d5,(a4)				; the trick with the corner
	move.l	a4,BLTCPT(a6)
	move.l	a4,BLTDPT(a6)
	move.w	d0,BLTSIZE(a6)			; go
.end
	rts

*----------------------------------------------------------------------------
* Double buffering.
*----------------------------------------------------------------------------
SwapScreens:
	move.l	DrawScreen(pc),d0
	lea	ZoomBplPtr(pc),a0
	moveq	#0,d1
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
	lea	Screen2(pc),a2
	cmp.l	(a0),a1
	beq.s	.skip
	move.l	a1,(a0)
	rts
.skip
	move.l	a2,(a0)
	rts

ClearScreen:
	lea	CUSTOM,a6
	move.l	DrawScreen(pc),d0
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTDPT(a6)
	move.w	#0,BLTDMOD(a6)
	move.w	#0,BLTCON1(a6)
	move.w	#$100,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$796,BLTSIZE(a6)		; 30 lines x 22 words
	rts
ZoomCopper:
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
	dc.w	DIWSTRT,$9d71
	dc.w	DIWSTOP,$bad1
	dc.w	DDFSTRT,$0030
	dc.w	DDFSTOP,$00d8
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0456
	dc.w	$1001,$fffe			; wait line 16
ZoomBplPtr:
	dc.w	BPL1PTH,$0006
	dc.w	BPL1PTL,$0000
	dc.w	BPL1MOD,$0000
	dc.w	BPLCON0,$1200			; 1 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0064
	dc.w	$ffff,$fffe			; end of list
LogoCopper:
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
	dc.w	DIWSTRT,$9d71
	dc.w	DIWSTOP,$bad1
	dc.w	DDFSTRT,$0030
	dc.w	DDFSTOP,$00d8
	dc.w	COLOR00,$0103
	dc.w	COLOR01
LogoPalette:
	dc.w	$0456
	dc.w	COLOR02,$0456
	dc.w	COLOR03,$0456
	dc.w	COLOR04,$0456
	dc.w	COLOR05,$0456
	dc.w	COLOR06,$0456
	dc.w	COLOR07,$0456
	dc.w	COLOR08,$0456
	dc.w	COLOR09,$0456
	dc.w	COLOR10,$0456
	dc.w	COLOR11,$0456
	dc.w	COLOR12,$0456
	dc.w	COLOR13,$0456
	dc.w	COLOR14,$0456
	dc.w	COLOR15,$0456
	dc.w	COLOR16,$0456
	dc.w	COLOR17,$0456
	dc.w	COLOR18,$0456
	dc.w	COLOR19,$0456
	dc.w	COLOR20,$0456
	dc.w	COLOR21,$0456
	dc.w	COLOR22,$0456
	dc.w	COLOR23,$0456
	dc.w	COLOR24,$0456
	dc.w	COLOR25,$0456
	dc.w	COLOR26,$0456
	dc.w	COLOR27,$0456
	dc.w	COLOR28,$0456
	dc.w	COLOR29,$0456
	dc.w	COLOR30,$0456
	dc.w	COLOR31,$0456
	dc.w	$1001,$fffe			; wait line 16
	dc.w	BPL1PTH,LogoPic>>16,BPL1PTL,LogoPic&$ffff
	dc.w	BPL2PTH,(LogoPic+44)>>16,BPL2PTL,(LogoPic+44)&$ffff
	dc.w	BPL3PTH,(LogoPic+88)>>16,BPL3PTL,(LogoPic+88)&$ffff
	dc.w	BPL4PTH,(LogoPic+132)>>16,BPL4PTL,(LogoPic+132)&$ffff
	dc.w	BPL5PTH,(LogoPic+176)>>16,BPL5PTL,(LogoPic+176)&$ffff
	dc.w	BPL1MOD,$00b0
	dc.w	BPL2MOD,$00b0
	dc.w	BPLCON0,$5200			; 5 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0064
	dc.w	$ffff,$fffe			; end of list
DrawScreen:
	dc.l	$000421fa
LogoPad:
	dc.w	0
RealPalette:
	dc.w	$0fff,$0bae,$098c,$076a,$0548,$0326,$0104,$0afa
	dc.w	$06e6,$0160,$0080,$0050,$0030,$0faa,$0e77,$0b44
	dc.w	$0900,$0600,$0400,$0faf,$0e6e,$0b3b,$0808,$0505
	dc.w	$0303,$0aff,$06ef,$03bb,$0088,$0055,$0033
LogoPic:					; 352x30, 5 bitplanes, interleaved
	incbin	"data/AnarchyLogo.raw"		; 6600 bytes
