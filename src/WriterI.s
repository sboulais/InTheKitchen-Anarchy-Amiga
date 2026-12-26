*----------------------------------------------------------------------------
* WriterI.s - Text on a spiral, part one
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
PageMem		equ	$60b64		; 80 bytes x 512 lines

	org	$60000


*----------------------------------------------------------------------------
* "Anarchy ... present another new demo! Which we'd like to call ..."
* A page of text is written into an invisible screen, then the whole screen
* comes flying in on a spiral, waits, and flies out again.
* No blits, no redraw: only the bitplane pointer, BPLCON1 and the wait lines in
* the copper list are changed. The screen is twice as wide as the display (80
* bytes per line), so there is something empty to show left and right of it.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	VEC_LEVEL3.w,OldIrq
	move.l	#PartIrq,VEC_LEVEL3.w
	bra.s	Return
OldIrq:						; the last handler, but nobody puts it back
	dc.l	0

Return:
	rts

Init:
	lea	PageMem(pc),a0
	move.l	#$1400,d0			; 5120 longs: clear 20 KB behind the program
.loop
	clr.l	(a0)+
	subq.l	#1,d0
	bne.s	.loop
	rts
PartTime:					; frames left before the next part takes over
	dc.w	$0279

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	PageTable(pc),a0
	move.w	PageNo(pc),d0
	add.w	d0,d0
	add.w	d0,d0
	move.l	0(a0,d0.w),a0
	jsr	(a0)
	trap	#1
	subq.w	#1,PartTime
	bne.s	.skip
	move.w	#-1,PartDone
.skip
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte
PageNo:
	dc.w	0
PageTable:					; one routine for every page
	dc.l	DoPage
	dc.l	DoPage
	dc.l	ThatsIt
State:
	dc.w	0
WaitCount:
	dc.w	0

DoPage:
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	move.w	State(pc),d0
	beq.w	ClearPage			; 0: clear the screen
	subq.w	#1,d0
	beq.w	WritePage			; 1: write the text
	subq.w	#1,d0
	beq.w	FlyIn				; 2: fly in
	subq.w	#1,d0
	beq.w	Wait				; 3: wait
	subq.w	#1,d0
	beq.w	FlyOut				; 4: fly out
	subq.w	#1,d0
	beq.w	NextPage			; 5: clean up, next page
	rts
Angle:						; offset in Circle, 0-62
	dc.w	0
Radius:
	dc.w	$0140

FlyOut:
	lea	Circle(pc),a0
	add.w	Angle(pc),a0
	move.w	(a0),d0
	muls.w	Radius(pc),d0			; x = sin(angle) * radius / 320
	divs.w	#320,d0
	move.w	d0,XPos
	move.w	$10(a0),d0			; y = cos(angle) ... 8 words further is 90 degrees
	muls.w	Radius(pc),d0
	divs.w	#320,d0
	move.w	d0,YPos
	addq.w	#2,Angle
	andi.w	#$3f,Angle
	lea	PageMem+78,a0			; second line of the screen, minus one word
	move.w	XPos(pc),d0
	move.w	d0,d1
	asr.w	#3,d1
	andi.w	#$fffe,d1
	sub.w	d1,a0
	move.w	YPos(pc),d1
	muls.w	#80,d1				; 80 bytes per line
	sub.w	d1,a0
	andi.w	#$f,d0				; the last 0-15 dots with BPLCON1
	move.w	d0,Scroll
	move.l	a0,d0
	lea	BplPtr(pc),a0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
; Where does the screen begin? Colour and bitplanes are switched on and
; off by copper waits, and below line 255 an extra wait is necessary. When
; it is not needed, it's turned into a write to $1fe - which does nothing.
	move.b	#44,TopLine
	move.w	YPos(pc),d1
	blt.s	.skip
	addi.w	#44,d1
	move.b	d1,TopLine
.skip
	move.w	#510,TopWait
	move.w	YPos(pc),d1
	addi.w	#44,d1
	cmpi.w	#$100,d1
	blt.s	.skip2
	move.w	#-31,TopWait
.skip2
	move.b	#45,EndLine
	move.w	YPos(pc),d1
	bgt.s	.skip3
	addi.w	#45,d1
	move.b	d1,EndLine
.skip3
	move.w	#510,EndWait
	move.w	YPos(pc),d1
	addi.w	#$12d,d1
	cmpi.w	#$100,d1
	blt.s	.skip4
	move.w	#-31,EndWait
.skip4
	addq.w	#3,Radius			; faster and faster? no, 3 dots per frame
	cmpi.w	#320,Radius
	ble.s	.skip5
	addq.w	#1,State
	move.w	#320,Radius
.skip5
	rts
XPos:
	dc.w	0
YPos:
	dc.w	0

FlyIn:
	lea	Circle(pc),a0
	add.w	Angle(pc),a0
	move.w	(a0),d0
	muls.w	Radius(pc),d0
	divs.w	#320,d0
	move.w	d0,XPos
	move.w	$10(a0),d0
	muls.w	Radius(pc),d0
	divs.w	#320,d0
	move.w	d0,YPos
	addq.w	#2,Angle
	andi.w	#$3f,Angle
	lea	PageMem+78,a0
	move.w	XPos(pc),d0
	move.w	d0,d1
	asr.w	#3,d1
	andi.w	#$fffe,d1
	sub.w	d1,a0
	move.w	YPos(pc),d1
	muls.w	#80,d1
	sub.w	d1,a0
	andi.w	#$f,d0
	move.w	d0,Scroll
	move.l	a0,d0
	lea	BplPtr(pc),a0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	move.b	#44,TopLine
	move.w	YPos(pc),d1
	blt.s	.skip
	addi.w	#44,d1
	move.b	d1,TopLine
.skip
	move.w	#510,TopWait
	move.w	YPos(pc),d1
	addi.w	#44,d1
	cmpi.w	#$100,d1
	blt.s	.skip2
	move.w	#-31,TopWait
.skip2
	move.b	#45,EndLine
	move.w	YPos(pc),d1
	bgt.s	.skip3
	addi.w	#45,d1
	move.b	d1,EndLine
.skip3
	move.w	#510,EndWait
	move.w	YPos(pc),d1
	addi.w	#$12d,d1
	cmpi.w	#$100,d1
	blt.s	.skip4
	move.w	#-31,EndWait
.skip4
	move.w	#$fdb,TextColour		; now it may be seen
	move.w	#$1200,PlaneOn
	subq.w	#3,Radius			; the spiral gets smaller
	bge.s	.skip5
	addq.w	#1,State
	clr.w	Radius
.skip5
	rts

Wait:
	subq.w	#1,WaitCount
	bne.s	.skip
	addq.w	#1,State
.skip
	rts

ClearPage:
	lea	PageMem+40,a0
	clr.w	Scroll
	move.l	a0,d0
	lea	BplPtr(pc),a0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	move.b	#44,TopLine
	move.w	#510,TopWait
	move.b	#45,EndLine
	move.w	#-31,EndWait
	lea	CUSTOM,a6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop
	move.l	#PageMem,BLTDPT(a6)
	move.w	#0,BLTDMOD(a6)
	move.l	#$1000000,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$8028,BLTSIZE(a6)		; 512 lines x 40 words
	addq.w	#1,State
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop2
	rts

NextPage:
	lea	CUSTOM,a6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop
	move.l	#PageMem,BLTDPT(a6)
	move.w	#0,BLTDMOD(a6)
	move.l	#$1000000,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$8028,BLTSIZE(a6)		; 512 lines x 40 words
	addq.w	#1,PageNo
	clr.w	State
	move.w	#$103,TextColour
	move.w	#$200,PlaneOn
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop2
	rts

WritePage:
	move.l	TextPtr(pc),a0
	lea	Font,a1
	lea	PageMem+80,a2
	moveq	#0,d1
.loop
	moveq	#0,d0
	move.b	(a0)+,d0
	beq.s	.skip3
	cmpi.b	#1,d0				; code 1: x position follows
	bne.s	.skip
	move.b	(a0)+,d1
	bra.s	.loop
.skip
	cmpi.b	#10,d0				; code 10: next line
	bne.s	.skip2
	add.w	#$500,a2			; 16 lines down
	moveq	#0,d1
	bra.s	.loop
.skip2
	subi.b	#32,d0
	lsl.w	#4,d0				; 16 bytes per letter
	moveq	#15,d2
.loop2
	move.b	0(a1,d0.w),0(a2,d1.w)
	addq.w	#1,d0
	addi.w	#80,d1
	dbf	d2,.loop2
	subi.w	#$4ff,d1
	bra.s	.loop
.skip3
	move.w	#100,WaitCount			; 2 seconds to read it
	move.l	a0,TextPtr
	addq.w	#1,State
	rts
TextPtr:
	dc.l	PageText
PageText:
	dc.b	$0a
	dc.b	$0a
	dc.b	$0a
	dc.b	$0a
	dc.b	$0a
	dc.b	$0a
	dc.b	$01,$0a
	dc.b	"... present another"
	dc.b	$0a
	dc.b	$0a
	dc.b	$01,$0f
	dc.b	"new demo!"
	dc.b	$00
	dc.b	$0a
	dc.b	$0a
	dc.b	$0a
	dc.b	$0a
	dc.b	$0a
	dc.b	$0a
	dc.b	$01,$10
	dc.b	"Called"
	dc.b	$0a
	dc.b	$0a
	dc.b	$01,$0b
	dc.b	"In the kitchen ..."
	dc.b	$00
Circle:						; 32 steps, amplitude 320, + 90 degrees
	dc.w	0,62,122,178,226,266,296,314
	dc.w	320,314,296,266,226,178,122,62
	dc.w	0,-62,-122,-178,-226,-266,-296,-314
	dc.w	-320,-314,-296,-266,-226,-178,-122,-62
	dc.w	0,62,122,178,226,266,296,314
	dc.w	320,314,296,266,226,178,122,62
	dc.w	0,-62,-122,-178,-226,-266,-296,-314
	dc.w	-320,-314,-296,-266,-226,-178,-122,-62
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
	dc.w	DDFSTRT,$0030
	dc.w	DDFSTOP,$00d0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	$2011,$fffe			; wait line 32
BplPtr:
	dc.w	BPL1PTH,PageMem>>16,BPL1PTL,PageMem&$ffff
	dc.w	BPL1MOD,$0026
	dc.w	BPLCON1
Scroll:
	dc.w	$0000
	dc.w	BPLCON2,$0024
	dc.w	BPLCON0
PlaneOn:
	dc.w	$1200
TopWait:					; $ffe1 = "beyond line 255", or $1fe
	dc.w	$ffe1,$fffe			; wait line 255
TopLine:
	dc.w	$2c11,$fffe			; wait line 44
	dc.w	COLOR01
TextColour:
	dc.w	$0000
EndWait:
	dc.w	$ffe1,$fffe			; wait line 255
EndLine:
	dc.w	$2c11,$fffe			; wait line 44
	dc.w	COLOR01,$0103
	dc.w	$ffff,$fffe			; end of list

ThatsIt:
	move.w	#-1,PartDone
	rts
Font:						; 8x16, 1 bitplane, 96 characters
	incbin	"data/WriterFont.raw"		; 1536 bytes
