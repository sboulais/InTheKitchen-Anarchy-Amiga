*----------------------------------------------------------------------------
* PerspScroll.s - Perspective scroller
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
Shadow		equ	$5174a		; 352x178, one bitplane
ScrollBuf	equ	$535e4		; 512x65, 3 bitplanes, interleaved: 192 bytes per line

	org	$40000


*----------------------------------------------------------------------------
* A scroller with perspective, and Matilde behind it. Dual playfield: the
* scroller has three bitplanes, the face and the SHADOW of the scroller one
* each. Three tricks:
*
* - The letters are drawn in perspective already, 65 lines high. Every line
*   of the scroller moves with its own speed: 65 small shift blits per frame.
*   Interleaved bitplanes: one blit moves the same line of all three.
* - The shadow is bitplane 3 of the scroller, copied to a different place.
* - Above and below the scroller the modulo is -44: the display repeats an
*   empty line, so no memory is wasted on empty lines.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,$6c
	rts

Init:
	lea	Shadow,a0
	move.w	#$1436,d0
.loop
	clr.l	(a0)+
	dbf	d0,.loop
	rts
PartTime:
	dc.w	$0384

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	subq.w	#1,PartTime
	bgt.w	.skip
	move.w	#1,PartDone.w
.skip
	bsr.w	MakeShadow			; first the shadow ...
	trap	#1				; music
; the scroller starts in line 139 - no double buffering needed.
	bsr.w	Scroller			; ... then scroll. The screen shows the old lines at the top, and
	bsr.w	FadeInOut
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

FadeInOut:
	cmpi.w	#$374,PartTime			; the first 16 frames
	bgt.w	FadeIn
	cmpi.w	#16,PartTime			; the last 16 frames
	blt.w	FadeOut
	rts

FadeIn:
	lea	PalRegs(pc),a0
	lea	Palette(pc),a1
	moveq	#11,d7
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
	moveq	#11,d7
.loop
	move.w	(a0),d0
	move.w	#$301,d1			; almost black, the background of the next part
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
	rts
Palette:
	dc.w	$0620,$0fff,$0bde,$08bc,$059b,$0379,$0158,$0036
	dc.w	$0000,$0fff,$0310,$0888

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

*----------------------------------------------------------------------------
* Copy one bitplane of the scroller below the face: 16 dots to the right and
* 14 lines down.
*----------------------------------------------------------------------------
MakeShadow:
	lea	CUSTOM,a6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	#ScrollBuf+192+126,BLTAPT(a6)
	move.l	#Shadow+70*44,BLTDPT(a6)
	move.l	#$940000,BLTAMOD(a6)
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#$9f00000,BLTCON0(a6)		; channels AD, D=A
	move.w	#$1056,BLTSIZE(a6)		; 65 lines x 22 words
	rts
Speed:
	dc.w	$0004
Moved:						; dots, for the next letter
	dc.w	0

*============================================================================
* Move all 65 lines. The table Steps has a position for each line, in 260ths
* of a dot. When it has a whole dot or more, shift the line.
*============================================================================
Scroller:
	lea	CUSTOM,a6
	lea	Steps(pc),a0			; the top line counts dots for the text
	cmpi.w	#260,(a0)
	blt.w	.skip
	moveq	#0,d0
	move.w	(a0),d0
	divu.w	#260,d0
	add.w	d0,Moved
.skip
	lea	ScrollBuf+192+186,a1		; from right to left ...
	moveq	#64,d0
	moveq	#0,d7
	moveq	#-1,d6				; $ffff0000: the shifter empties to nowhere
	clr.w	d6
.line
	moveq	#0,d1
	move.w	(a0),d1
	divu.w	#260,d1
	tst.w	d1
	beq.w	.still
	moveq	#0,d2				; whole dots
	move.w	d1,d2
	swap	d1
	move.w	d1,(a0)				; keep the rest
	ror.l	#4,d2				; dots -> shift value
	addi.l	#$9f00002,d2
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	a1,BLTAPT(a6)
	move.l	a1,BLTDPT(a6)
	move.l	d7,BLTAMOD(a6)
	move.l	d2,BLTCON0(a6)
	move.l	d6,BLTAFWM(a6)
; 3 rows of 32 words = one line of all three bitplanes. For the blitter it
; is one long line of 1536 dots.
	move.w	#$e0,BLTSIZE(a6)		; 3 lines x 32 words
.still
	addq.w	#2,a0
	lea	$c0(a1),a1
	dbf	d0,.line
; speed = (line+195) * 4 / 260: 3 dots at the top and almost 4 at the
; bottom. That's the perspective.
	lea	TextPos(pc),a0
	moveq	#64,d0
.loop2
	move.w	d0,d1
	addi.w	#195,d1
	mulu.w	Speed(pc),d1
	add.w	d1,-(a0)
	dbf	d0,.loop2
	cmpi.w	#45,Moved			; new letter every 45 dots
	blt.w	.end
	subi.w	#45,Moved
.again
	lea	ScrollText(pc),a0
	add.w	TextPos(pc),a0
	addq.w	#1,TextPos
	moveq	#0,d0
	move.b	(a0),d0
	bgt.w	.char
	clr.w	TextPos
	bra.w	.again				; end of text, start again
.char
	subi.w	#32,d0
	add.w	d0,d0
	lea	CharMap(pc),a0
	move.w	0(a0,d0.w),d0
	cmpi.w	#-1,d0
	beq.w	.end
	divu.w	#5,d0				; 5 letters per row in the font
	move.w	d0,d1
	mulu.w	#7800,d1			; 65 lines x 120 bytes
	clr.w	d0
	swap	d0
	lsl.w	#3,d0
	add.l	d1,d0				; address of the letter
	addi.l	#Font,d0
	move.l	#ScrollBuf+192+42,d1
	move.w	#30,d7
	swap	d7
	move.w	#54,d7
	moveq	#-1,d6				; $ffff0000: the last word is only for the shift
	clr.w	d6
	move.l	#$dfc0000,d5			; OR the letter into the scroller
	moveq	#64,d2

*----------------------------------------------------------------------------
* The letter is put down one line at a time, every line one dot further to the
* right: this is the diagonal left border of the perspective.
*----------------------------------------------------------------------------
.drop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.drop
	move.l	d0,BLTAPT(a6)
	move.l	d1,BLTDPT(a6)
	move.l	d1,BLTBPT(a6)
	move.l	d7,BLTAMOD(a6)
	move.w	d7,BLTBMOD(a6)
	move.l	d5,BLTCON0(a6)
	move.l	d6,BLTAFWM(a6)
	move.w	#$c5,BLTSIZE(a6)		; 3 bitplanes x 5 words
	addi.l	#$10000000,d5			; shift one more
	bcc.w	.skip2
	addi.l	#2,d1				; 16? next word
.skip2
	addi.l	#120,d0
	addi.l	#192,d1
	dbf	d2,.drop
.end
	rts
CharMap:					; ASCII-32 -> letter, $ffff = space
	dc.w	$ffff,$0024,$ffff,$ffff,$ffff,$ffff,$ffff,$ffff
	dc.w	$ffff,$ffff,$ffff,$ffff,$ffff,$ffff,$0025,$0027
	dc.w	$001a,$001b,$001c,$001d,$001e,$001f,$0020,$0021
	dc.w	$0022,$0023,$ffff,$ffff,$ffff,$ffff,$ffff,$0026
	dc.w	$ffff,$0000,$0001,$0002,$0003,$0004,$0005,$0006
	dc.w	$0007,$0008,$0009,$000a,$000b,$000c,$000d,$000e
	dc.w	$000f,$0010,$0011,$0012,$0013,$0014,$0015,$0016
	dc.w	$0017,$0018,$0019,$ffff,$ffff,$ffff,$ffff,$ffff
Steps:
	ds.w	65
TextPos:
	dc.w	0
ScrollText:
	dc.b	" ALWAYS DRINK YOUR COCOMILK!  AND MAYBE SOME HALF'N'HALF"
	dc.b	"! ",$00
	dc.b	$00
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
	dc.w	DIWSTRT,$5371
	dc.w	DIWSTOP,$05d1
	dc.w	DDFSTRT,$0030
	dc.w	DDFSTOP,$00d8
	dc.w	BPLCON0,$5600			; 5 bitplanes, dual playfield
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
	dc.w	BPL1MOD,$ffd4
	dc.w	BPL2MOD,$0000
	dc.w	BPL1PTH,ScrollBuf>>16,BPL1PTL,ScrollBuf&$ffff
	dc.w	BPL2PTH,Matilde>>16,BPL2PTL,Matilde&$ffff
	dc.w	BPL3PTH,$0005
	dc.w	BPL3PTL,$3624
	dc.w	BPL4PTH,Shadow>>16,BPL4PTL,Shadow&$ffff
	dc.w	BPL5PTH,$0005
	dc.w	BPL5PTL,$3664
	dc.w	COLOR00
PalRegs:
	dc.w	$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR02,$0103
	dc.w	COLOR03,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR06,$0103
	dc.w	COLOR07,$0103
	dc.w	COLOR08,$0103
	dc.w	COLOR09,$0103
	dc.w	COLOR10,$0103
	dc.w	COLOR11,$0103
	dc.w	$8b01,$fffe			; wait line 139
	dc.w	BPL1MOD,$0094
	dc.w	$cd01,$fffe			; wait line 205
	dc.w	BPL1MOD,$ffd4
	dc.w	$ffff,$fffe			; end of list

*----------------------------------------------------------------------------
* 5 x 8 letters, 64x65 dots, 3 bitplanes interleaved
*----------------------------------------------------------------------------
Font:
	incbin	"data/PerspScroll.font.raw"	; 62400 bytes

*----------------------------------------------------------------------------
* Matilde, by Xience. 352x178, one bitplane.
*----------------------------------------------------------------------------
Matilde:
	incbin	"data/Matilde.raw"		; 7832 bytes
