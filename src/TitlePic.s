*----------------------------------------------------------------------------
* TitlePic.s - Title picture
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
WipeScreen	equ	$4f386		; one bitplane right after the picture

	org	$40000


*----------------------------------------------------------------------------
* The title picture by Facet: 320x256 in Extra Half-Brite, that's 64 colours.
* First the screen is closed by grey columns, then the picture fades in from
* white, and in the last 20 frames it fades down to the dark blue.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,VEC_LEVEL3.w

Return:
	rts

Init:
	lea	WipeScreen,a0
	move.w	#$a00,d0
.loop
	clr.l	(a0)+
	dbf	d0,.loop
	rts
PartTime:					; 267 frames
	dc.w	$010b

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	cmpi.w	#225,PartTime
	bgt.w	.skip				; first 41 frames: close the screen, then the picture
	bsr.w	ShowPicture
	bra.s	.skip2
.skip
	bsr.w	ShowWipe
.skip2
	subq.w	#1,PartTime
	bne.s	.skip3
	move.w	#1,PartDone.w
.skip3
	trap	#1
.loop
	btst.b	#14,CUSTOM+DMACONR		; blitter is not even used here - standard interrupt end
	bne.w	.loop
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte
WipePos:
	dc.w	0

ShowWipe:
	move.l	#WipeCopper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	move.w	WipePos(pc),d0
; columns 0-19 from the left, then 39-20 from the right
	cmpi.w	#20,d0				; 20: a short break
	beq.s	.skip3
	cmpi.w	#21,d0
	bge.s	.skip
	lea	WipeScreen,a0
	add.w	d0,a0
	bra.s	.skip2
.skip
	move.w	#60,d1
	sub.w	d0,d1
	lea	WipeScreen,a0
	add.w	d1,a0
.skip2
	move.w	#255,d0				; 256 lines
	moveq	#-1,d1
.loop
	move.b	d1,(a0)				; 8 dots at a time
	add.w	#40,a0
	dbf	d0,.loop
.skip3
	addq.w	#1,WipePos
	rts

ShowPicture:
	move.l	#PicCopper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	cmpi.w	#205,PartTime
	bgt.w	FadeIn
	cmpi.w	#20,PartTime
	blt.w	FadeOut
	rts
FadeDone:					; counted, but never used
	dc.w	0

FadeIn:
	lea	Palette(pc),a0
	lea	PicPalette(pc),a1
	moveq	#31,d7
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
	addq.w	#1,FadeDone
.skip2
	rts

FadeOut:
	lea	Palette(pc),a0
	moveq	#31,d7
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
	addq.w	#1,FadeDone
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
PicCopper:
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
Palette:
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
	dc.w	COLOR16,$0fff
	dc.w	COLOR17,$0fff
	dc.w	COLOR18,$0fff
	dc.w	COLOR19,$0fff
	dc.w	COLOR20,$0fff
	dc.w	COLOR21,$0fff
	dc.w	COLOR22,$0fff
	dc.w	COLOR23,$0fff
	dc.w	COLOR24,$0fff
	dc.w	COLOR25,$0fff
	dc.w	COLOR26,$0fff
	dc.w	COLOR27,$0fff
	dc.w	COLOR28,$0fff
	dc.w	COLOR29,$0fff
	dc.w	COLOR30,$0fff
	dc.w	COLOR31,$0fff
	dc.w	$1001,$fffe			; wait line 16
	dc.w	BPL1PTH,Picture>>16,BPL1PTL,Picture&$ffff
	dc.w	BPL2PTH,(Picture+40)>>16,BPL2PTL,(Picture+40)&$ffff
	dc.w	BPL3PTH,(Picture+80)>>16,BPL3PTL,(Picture+80)&$ffff
	dc.w	BPL4PTH,(Picture+120)>>16,BPL4PTL,(Picture+120)&$ffff
	dc.w	BPL5PTH,(Picture+160)>>16,BPL5PTL,(Picture+160)&$ffff
	dc.w	BPL6PTH,(Picture+200)>>16,BPL6PTL,(Picture+200)&$ffff
	dc.w	BPL1MOD,$00c8
	dc.w	BPL2MOD,$00c8
	dc.w	BPLCON0,$6200			; 6 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
	dc.w	$ffff,$fffe			; end of list
WipeCopper:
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
	dc.w	COLOR01,$0888
	dc.w	$1001,$fffe			; wait line 16
	dc.w	BPL1PTH,WipeScreen>>16,BPL1PTL,WipeScreen&$ffff
	dc.w	BPL1MOD,$0000
	dc.w	BPL2MOD,$0000
	dc.w	BPLCON0,$1200			; 1 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
	dc.w	$ffff,$fffe			; end of list
PicPalette:
	dc.w	$0678,$0eff,$0ddb,$0aa8,$0988,$0966,$0854,$0843
	dc.w	$0732,$098e,$099e,$0aae,$0bcf,$0cdf,$0988,$0999
	dc.w	$0aaa,$0ddd,$0cb9,$09af,$0bdc,$09ba,$08a8,$0898
	dc.w	$0696,$0def,$0977,$0abe,$090f,$090f,$090f,$0000
Picture:					; 320x256, 6 bitplanes (EHB)
	incbin	"data/TitlePic.raw"		; 61440 bytes
