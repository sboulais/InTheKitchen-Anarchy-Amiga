*----------------------------------------------------------------------------
* LoaderPic.s - Loading picture
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080		; <>0 when the part has finished

	org	$60000


*----------------------------------------------------------------------------
* The "Loading" picture (16 colours, 320x62) shown while the module is read.
* Fades in from white, holds, and fades down to $103 - the dark blue that is
* the background of nearly the whole demo.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Return

PartStart:
	move.l	#PartIrq,VEC_LEVEL3.w

Return:
	rts
HoldTime:					; 7 seconds
	dc.w	$015e

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	bsr.w	DoState				; 0 fade in, 1 hold, 2 fade out, 3 finished
	cmpi.w	#3,State
	bne.s	.skip
	move.w	#1,PartDone			; "next part please"
.skip
	btst.b	#14,CUSTOM+DMACONR		; blitter is not even used here - standard interrupt end
	bne.w	.skip
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

DoState:
	move.w	State(pc),d0
	beq.w	FadeIn
	subq.w	#1,d0
	beq.w	Hold
	subq.w	#1,d0
	beq.w	FadeOut
	rts

Hold:
	subq.w	#1,HoldTime
	bne.s	.skip
	addq.w	#1,State
.skip
	rts
State:
	dc.w	0

FadeIn:
	lea	Palette(pc),a0
	lea	PicPalette(pc),a1
	moveq	#15,d7
	moveq	#0,d6
.loop
	move.w	(a0),d0
	move.w	(a1)+,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	cmp.w	d0,d1
	bne.w	.skip
	addq.w	#1,d6				; count the colours that have arrived
.skip
	addq.w	#4,a0
	dbf	d7,.loop
	cmpi.w	#16,d6
	bne.w	.skip2
	addq.w	#1,State
.skip2
	rts

FadeOut:
	lea	Palette(pc),a0
	moveq	#15,d7
	moveq	#0,d6
.loop
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	cmp.w	d0,d1
	bne.w	.skip
	addq.w	#1,d6
.skip
	addq.w	#4,a0
	dbf	d7,.loop
	cmpi.w	#16,d6
	bne.w	.skip2
	addq.w	#1,State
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
	dc.w	DIWSTRT,$8d81
	dc.w	DIWSTOP,$cbc1
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	COLOR00
Palette:					; faded in place, 4 bytes per colour
	dc.w	$0fff
	dc.w	COLOR01,$0fff
	dc.w	COLOR02,$0fff
	dc.w	COLOR03,$0fff
	dc.w	COLOR04,$0fff
	dc.w	COLOR05,$0fff
	dc.w	COLOR06,$0fff
	dc.w	COLOR07,$0fff
	dc.w	COLOR08,$0fff
	dc.w	COLOR09,$0fff
	dc.w	COLOR10,$0fff
	dc.w	COLOR11,$0fff
	dc.w	COLOR12,$0fff
	dc.w	COLOR13,$0fff
	dc.w	COLOR14,$0fff
	dc.w	COLOR15,$0fff
	dc.w	$1001,$fffe			; wait line 16
	dc.w	BPL1PTH,Picture>>16,BPL1PTL,Picture&$ffff
	dc.w	BPL2PTH,(Picture+40)>>16,BPL2PTL,(Picture+40)&$ffff
	dc.w	BPL3PTH,(Picture+80)>>16,BPL3PTL,(Picture+80)&$ffff
	dc.w	BPL4PTH,(Picture+120)>>16,BPL4PTL,(Picture+120)&$ffff
	dc.w	BPL1MOD,$0078
	dc.w	BPL2MOD,$0078
	dc.w	BPLCON0,$4200			; 4 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
	dc.w	$ffff,$fffe			; end of list
PicPalette:
	dc.w	$0000,$0fff,$0eeb,$0ed7,$0dc4,$0ca3,$0b83,$0a62
	dc.w	$0952,$0831,$0140,$0610,$0500,$0400,$0300,$0a73
Picture:					; 320x62, 4 bitplanes
	incbin	"data/LoadingPic.raw"		; 9920 bytes
