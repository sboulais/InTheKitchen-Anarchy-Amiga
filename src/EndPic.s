*----------------------------------------------------------------------------
* EndPic.s - End picture
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080

	org	$60000


*----------------------------------------------------------------------------
* The end: "Why the ... don't you flip the ... disk right ... now?"
* The four parts of the picture pop up one after the other with a white flash:
* only the line where the copper switches the bitplanes off is moved.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Return

PartStart:
	move.l	VEC_LEVEL3.w,OldIrq
	move.l	#PartIrq,VEC_LEVEL3.w
	bra.s	Return
OldIrq:
	dc.l	0

Return:
	rts
PartTime:					; 6 seconds
	dc.w	$012c

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	bsr.w	ShowLines
	bsr.w	FadeOut
	trap	#1
	subq.w	#1,PartTime
	tst.w	PartTime
	bne.s	.skip
	move.w	#-1,PartDone
.skip
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte
FrameNo:
	dc.w	0

ShowLines:
	cmpi.w	#150,FrameNo
	bgt.w	.skip3
	move.w	#$103,PicPalette
; fade from the flash back to the real colours
	lea	Palette(pc),a0
	lea	PicPalette(pc),a1
	moveq	#3,d7
.loop
	move.w	(a0),d0
	move.w	(a1)+,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
	cmpi.w	#113,FrameNo
	bne.s	.skip
; last line: everything in white
	move.w	#$fff,Palette
	move.w	#$fff,PalCol1
	move.w	#$fff,PalCol2
	move.w	#$fff,PalCol3
; is it time for the next line of text?
.skip
	lea	RevealTable(pc),a0
	add.w	RevealPos(pc),a0
	move.w	(a0)+,d0
	cmp.w	FrameNo(pc),d0
	bne.s	.skip3
	move.w	(a0),d0
	addi.w	#45,d0				; the picture starts at line 45
	cmpi.w	#$100,d0
	blt.s	.skip2
	move.l	#$ffe1fffe,EndWait		; below line 255
.skip2
	lsl.w	#8,d0
	ori.w	#$11,d0
	move.w	d0,EndLine
	addq.w	#4,RevealPos
.skip3
	addq.w	#1,FrameNo
	rts
RevealPos:
	dc.w	0
RevealTable:					; frame, picture line
	dc.w	$0000,$003a
	dc.w	$001c,$005b
	dc.w	$0039,$0076
	dc.w	$0047,$009d
	dc.w	$005c,$00ee
	dc.w	$03e8,$0000

FadeOut:
	cmpi.w	#20,PartTime
	bgt.s	.skip
	lea	Palette(pc),a0
	moveq	#3,d7
.loop
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
.skip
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
	dc.w	DIWSTRT,$2c81
	dc.w	DIWSTOP,$2cc1
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	COLOR00
Palette:
	dc.w	$0103
	dc.w	COLOR01
PalCol1:
	dc.w	$0fff
	dc.w	COLOR02
PalCol2:
	dc.w	$087a
	dc.w	COLOR03
PalCol3:
	dc.w	$0436
	dc.w	$1001,$fffe			; wait line 16
	dc.w	BPL1PTH,Picture>>16,BPL1PTL,Picture&$ffff
	dc.w	BPL2PTH,(Picture+40)>>16,BPL2PTL,(Picture+40)&$ffff
	dc.w	BPL1MOD,$0028
	dc.w	BPL2MOD,$0028
	dc.w	BPLCON0,$2200			; 2 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0064
EndWait:
	dc.w	$2011,$fffe			; wait line 32
EndLine:
	dc.w	$6611,$fffe			; wait line 102
	dc.w	BPLCON0,$0200			; 0 bitplanes
	dc.w	$ffff,$fffe			; end of list
PicPalette:
	dc.w	$0000,$0fff,$087a,$0436
Picture:					; 320x256, 2 bitplanes
	incbin	"data/EndPic.raw"		; 20480 bytes
