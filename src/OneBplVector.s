*----------------------------------------------------------------------------
* OneBplVector.s - Vectors with dither shading
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
Screen1		equ	$31f76		; 352x256, 2 bitplanes, interleaved
Screen2		equ	$37776
Patterns	equ	$3cf76		; 16 x 352x256 dots of dither

	org	$30000


*----------------------------------------------------------------------------
* A light sourced cube on the whole overscan screen (352x256), one frame, with
* clipping. The faces are filled with dither patterns of 16 brightnesses - but
* no pattern is ever drawn! There are five bitplanes:
*   bitplane 2 and 4     the cube. A face has "colour" 1, 2 or 3, no more: you
*                        never see more than three faces of a cube at a time.
*   bitplane 1, 3 and 5  a full screen of dither pattern for each of the three
*                        colours.
* The palette is made so that where the cube says "1" only the pattern in
* bitplane 1 is visible, "2" shows bitplane 3 and "3" bitplane 5. To change the
* brightness of a face you only have to change the bitplane pointer of its
* pattern in the copper list. Shading for free.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,VEC_LEVEL3.w
	rts

Init:
	lea	Screen1(pc),a0
	move.w	#$dc00,d0			; 56321 longs, everything up to the patterns and more
.loop
	clr.l	(a0)+
	dbf	d0,.loop
; half the amplitude for the sine table: leaves room for the sum of two
; values in the three-multiplication trick below
	lea	Sine(pc),a0
	move.w	#$4ff,d0
.loop2
	asr.w	(a0)+
	dbf	d0,.loop2
	bsr.w	MakePatterns			; draw the patterns
	bsr.w	Director			; first state
	bsr.w	MakeFloor			; perspective for the floor
	rts

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	bsr.w	SwapScreens
	bsr.w	ClearBoxes
	bsr.w	RotatePoints
	bsr.w	AddAngles
	bsr.w	ShadeFaces
	bsr.w	DrawCube
	bsr.w	FillBoxes
	bsr.w	Director
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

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
PathZ:
	dc.w	0
PathX:
	dc.w	0
PathY:
	dc.w	0
State:
	dc.w	0
StateWait:
	dc.w	0

*============================================================================
* The script. State 0-8, one after the other.
*============================================================================
Director:
	move.w	StateWait(pc),d0
	beq.s	.skip
	subq.w	#1,StateWait
	rts
.skip
	move.w	State(pc),d0
	beq.s	StInit
	subq.w	#1,d0
	beq.s	StFadeIn
	subq.w	#1,d0
	beq.w	StTurn
	subq.w	#1,d0
	beq.w	StBack
	subq.w	#1,d0
	beq.w	StSpin
	subq.w	#1,d0
	beq.w	StBounce
	subq.w	#1,d0
	beq.w	StFly
	subq.w	#1,d0
	beq.w	StLeave
	subq.w	#1,d0
	beq.w	StFadeOut
	rts

StInit:
	move.w	#$7530,PosZ			; 0: far, far away
	move.w	#10,TurnY
	addq.w	#1,State
	rts

*----------------------------------------------------------------------------
* 1: fade in and come closer
*----------------------------------------------------------------------------
StFadeIn:
	lea	CubePal(pc),a0
	lea	CubeCols(pc),a1
	moveq	#5,d7				; the 6 colours of the cube
.loop
	move.w	(a0),d0
	move.w	(a1)+,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	move.w	d0,4(a0)			; 4 registers each, see above
	move.w	d0,8(a0)
	move.w	d0,$c(a0)
	add.w	#16,a0
	dbf	d7,.loop
	lea	FloorPal(pc),a0
	lea	FloorCols(pc),a1		; 11 raster lines of floor
	moveq	#8,d7
.loop2
	move.w	(a0),d0
	move.w	(a1)+,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	move.w	d0,4(a0)
	move.w	d0,8(a0)
	move.w	d0,$c(a0)
	move.w	d0,$10(a0)
	move.w	d0,$14(a0)
	move.w	d0,$18(a0)
	move.w	d0,$1c(a0)
	add.w	#36,a0
	dbf	d7,.loop2
	lea	FloorPal2(pc),a0
	moveq	#1,d7
.loop3
	move.w	(a0),d0
	move.w	(a1)+,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	move.w	d0,4(a0)
	move.w	d0,8(a0)
	move.w	d0,$c(a0)
	move.w	d0,$10(a0)
	move.w	d0,$14(a0)
	move.w	d0,$18(a0)
	move.w	d0,$1c(a0)
	add.w	#36,a0
	dbf	d7,.loop3
	cmpi.w	#2800,PosZ			; stop at z = 2700
	blt.s	.skip
	subi.w	#70,PosZ
	rts
.skip
	move.w	#2700,PosZ
	addq.w	#1,State
	move.w	#50,StateWait
	rts
CubeCols:
	dc.w	$0000,$0fe4,$0000,$0fe4,$0000,$0fe4
FloorCols:
	dc.w	$0204,$0305,$0306,$0417,$0418,$0519,$061a,$072b
	dc.w	$082c,$092d,$0a3e

StTurn:
	move.w	TurnY(pc),d0			; 2: turn a bit more
	beq.s	.skip
	subq.w	#1,TurnY
	rts
.skip
	addq.w	#1,State
	move.w	#25,StateWait
	rts

StBack:
	addi.w	#100,PosZ			; 3: move back
	addi.w	#40,PosY
	cmpi.w	#6000,PosZ
	beq.s	.skip
	rts
.skip
	addq.w	#1,State
	rts

StSpin:
	move.w	#3,TurnX			; 4: all three axes
	move.w	#5,TurnY
	move.w	#7,TurnZ
	move.w	#50,StateWait
	addq.w	#1,State
	clr.w	PathZ
	rts

StBounce:
	lea	BounceTab(pc),a0		; 5: jump on the floor
	add.w	PathZ(pc),a0
	move.w	#-680,d0
	sub.w	(a0),d0
	move.w	d0,PosY
	addi.w	#50,PosZ
	addq.w	#2,PathZ
	cmpi.w	#178,PathZ
	bne.s	.skip
	addq.w	#1,State
	clr.w	PathZ
	clr.w	PathX
	move.w	#224,PathY
	move.w	#52,StateWait
	move.w	#149,StateTime			; that long for state 6
.skip
	rts
BounceTab:
	dc.w	-2000,-1992,-1975,-1951,-1920,-1883,-1841,-1795
	dc.w	-1748,-1700,-1653,-1609,-1569,-1536,-1511,-1495
	dc.w	-1489,-1495,-1514,-1545,-1590,-1648,-1719,-1802
	dc.w	-1896,-2000,-1888,-1769,-1646,-1520,-1395,-1273
	dc.w	-1156,-1047,-949,-863,-793,-741,-708,-696
	dc.w	-705,-738,-795,-874,-977,-1102,-1248,-1413
	dc.w	-1595,-1792,-2000,-1784,-1562,-1340,-1120,-907
	dc.w	-705,-516,-346,-198,-74,22,87,121
	dc.w	120,84,13,-94,-235,-409,-614,-848
	dc.w	-1108,-1389,-1688,-2000,-1680,-1356,-1034,-720
	dc.w	-419,-136,123,355,553,715,837,916
	dc.w	949
LastX:
	dc.w	0
LastY:
	dc.w	0
LastZ:
	dc.w	0
SpeedX:
	dc.w	0
SpeedY:
	dc.w	0
SpeedZ:
	dc.w	0
StateTime:
	dc.w	0

*----------------------------------------------------------------------------
* 6: fly around on sine curves. The speed is measured all the time ...
*----------------------------------------------------------------------------
StFly:
	lea	ZTable(pc),a0
	add.w	PathZ(pc),a0
	move.w	(a0),PosZ
	lea	XYTable(pc),a0
	add.w	PathX(pc),a0
	move.w	(a0),PosX
	lea	XYTable(pc),a0
	add.w	PathY(pc),a0
	move.w	(a0),PosY
	addq.w	#2,PathZ
	andi.w	#$ff,PathZ
	addq.w	#2,PathX			; 150 steps per turn
	cmpi.w	#300,PathX
	blt.s	.skip
	subi.w	#300,PathX
.skip
	addq.w	#6,PathY
	cmpi.w	#300,PathY
	blt.s	.skip2
	subi.w	#300,PathY
.skip2
	move.w	LastX(pc),d0
	sub.w	PosX(pc),d0
	move.w	d0,SpeedX
	move.w	LastY(pc),d0
	sub.w	PosY(pc),d0
	move.w	d0,SpeedY
	move.w	LastZ(pc),d0
	sub.w	PosZ(pc),d0
	move.w	d0,SpeedZ
	move.w	PosX(pc),LastX
	move.w	PosY(pc),LastY
	move.w	PosZ(pc),LastZ
	subq.w	#1,StateTime
	bne.s	.skip3
	addq.w	#1,State
	move.w	#30,StateTime
.skip3
	rts
ZTable:
	dc.w	10450,10447,10437,10421,10398,10368,10333,10291
	dc.w	10243,10188,10128,10062,9991,9914,9831,9744
	dc.w	9652,9555,9454,9348,9239,9126,9010,8890
	dc.w	8768,8643,8516,8387,8257,8125,7992,7859
	dc.w	7725,7591,7458,7325,7193,7063,6934,6807
	dc.w	6682,6560,6440,6324,6211,6102,5996,5895
	dc.w	5798,5706,5619,5536,5459,5388,5322,5262
	dc.w	5207,5159,5117,5082,5052,5029,5013,5003
	dc.w	5000,5003,5013,5029,5052,5082,5117,5159
	dc.w	5207,5262,5322,5388,5459,5536,5619,5706
	dc.w	5798,5895,5996,6102,6211,6324,6440,6560
	dc.w	6682,6807,6934,7063,7193,7325,7458,7591
	dc.w	7725,7859,7992,8125,8257,8387,8516,8643
	dc.w	8768,8890,9010,9126,9239,9348,9454,9555
	dc.w	9652,9744,9831,9914,9991,10062,10128,10188
	dc.w	10243,10291,10333,10368,10398,10421,10437,10447
XYTable:
	dc.w	0,68,136,204,272,339,405,471
	dc.w	536,600,663,724,785,844,901,958
	dc.w	1012,1064,1115,1164,1211,1255,1298,1338
	dc.w	1375,1411,1444,1474,1502,1527,1549,1569
	dc.w	1586,1600,1612,1620,1626,1629,1629,1626
	dc.w	1620,1612,1600,1586,1569,1549,1527,1502
	dc.w	1474,1444,1411,1375,1338,1298,1255,1211
	dc.w	1164,1115,1064,1012,958,901,844,785
	dc.w	724,663,600,536,471,405,339,272
	dc.w	204,136,68,0,-68,-136,-204,-272
	dc.w	-339,-405,-471,-536,-600,-663,-724,-785
	dc.w	-844,-901,-958,-1012,-1064,-1115,-1164,-1211
	dc.w	-1255,-1298,-1338,-1375,-1411,-1444,-1474,-1502
	dc.w	-1527,-1549,-1569,-1586,-1600,-1612,-1620,-1626
	dc.w	-1629,-1629,-1626,-1620,-1612,-1600,-1586,-1569
	dc.w	-1549,-1527,-1502,-1474,-1444,-1411,-1375,-1338
	dc.w	-1298,-1255,-1211,-1164,-1115,-1064,-1012,-958
	dc.w	-901,-844,-785,-724,-663,-600,-536,-471
	dc.w	-405,-339,-272,-204,-136,-68

*----------------------------------------------------------------------------
* 7: ... so that the cube can go straight on when the ride is over.
*----------------------------------------------------------------------------
StLeave:
	move.w	SpeedX(pc),d0
	sub.w	d0,PosX
	move.w	SpeedY(pc),d0
	sub.w	d0,PosY
	move.w	SpeedZ(pc),d0
	sub.w	d0,PosZ
	subq.w	#1,StateTime
	bne.s	.skip
	addq.w	#1,State
	move.w	#20,StateTime
.skip
	rts

StFadeOut:
	lea	FloorPal(pc),a0			; 8: only the floor is left
	moveq	#8,d7
.loop
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	move.w	d0,4(a0)
	move.w	d0,8(a0)
	move.w	d0,$c(a0)
	move.w	d0,$10(a0)
	move.w	d0,$14(a0)
	move.w	d0,$18(a0)
	move.w	d0,$1c(a0)
	add.w	#36,a0
	dbf	d7,.loop
	lea	FloorPal2(pc),a0
	moveq	#1,d7
.loop2
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	move.w	d0,4(a0)
	move.w	d0,8(a0)
	move.w	d0,$c(a0)
	move.w	d0,$10(a0)
	move.w	d0,$14(a0)
	move.w	d0,$18(a0)
	move.w	d0,$1c(a0)
	add.w	#36,a0
	dbf	d7,.loop2
	subq.w	#1,StateTime
	bne.s	.skip
	move.w	#-1,PartDone.w
.skip
	rts

*----------------------------------------------------------------------------
* Draw the 16 patterns: 7 with one dot in 8x8, 7x7 ... 2x2, a checkerboard,
* 7 inverted ones and one full screen.
*----------------------------------------------------------------------------
MakePatterns:
	lea	Patterns,a0
	moveq	#8,d7
	moveq	#0,d0
	moveq	#0,d1
.dots
	move.w	d0,d2
	lsr.w	#3,d2
	move.w	d1,d3
	mulu.w	#44,d3
	add.w	d3,d2
	move.w	d0,d3
	not.w	d3
	bset.b	d3,0(a0,d2.w)
	add.w	d7,d0
	cmpi.w	#$160,d0
	blt.s	.dots
	moveq	#0,d0
	add.w	d7,d1
	cmpi.w	#$100,d1
	blt.s	.dots
	add.w	#$2c00,a0
	moveq	#0,d1
	subq.w	#1,d7
	cmpi.w	#1,d7
	bne.s	.dots
	moveq	#127,d6				; checkerboard, 2 x 128 lines
.loop
	moveq	#10,d7
.loop2
	move.l	#$aaaaaaaa,(a0)+
	dbf	d7,.loop2
	moveq	#10,d7
.loop3
	move.l	#$55555555,(a0)+
	dbf	d7,.loop3
	dbf	d6,.loop
; and now the same with holes
	moveq	#2,d7
	moveq	#0,d0
	moveq	#0,d1
.loop4
	move.l	a0,a1
	move.l	#$aff,d2
.loop5
	move.l	#-1,(a1)+
	dbf	d2,.loop5
.holes
	move.w	d0,d2
	lsr.w	#3,d2
	move.w	d1,d3
	mulu.w	#44,d3
	add.w	d3,d2
	move.w	d0,d3
	not.w	d3
	bclr.b	d3,0(a0,d2.w)
	add.w	d7,d0
	cmpi.w	#$160,d0
	blt.s	.holes
	moveq	#0,d0
	add.w	d7,d1
	cmpi.w	#$100,d1
	blt.s	.holes
	add.w	#$2c00,a0
	moveq	#0,d1
	addq.w	#1,d7
	cmpi.w	#9,d7
	bne.s	.loop4
	move.w	#$aff,d0			; the last one is solid
.loop6
	move.l	#-1,(a0)+
	dbf	d0,.loop6
	rts

*----------------------------------------------------------------------------
* Fill the two bitplanes. Each one has its own box (see BoxPlane1), so only
* the part of the screen that has been drawn to is filled.
*----------------------------------------------------------------------------
FillBoxes:
	lea	CUSTOM,a6
	cmpi.l	#$7fff7fff,BoxPlane1		; nothing drawn?
	beq.s	.plane2
	move.w	Box1Bottom(pc),d0
	muls.w	#88,d0				; 2 x 44 bytes per line
	move.l	d0,a0
	move.w	Box1Right(pc),d1
	lsr.w	#3,d1
	andi.w	#$fffe,d1
	add.w	d1,a0
	add.l	DrawScreen(pc),a0
	move.w	BoxPlane1(pc),d0
	lsr.w	#3,d0
	andi.w	#$fffe,d0
	moveq	#86,d2				; modulo = 88 - 2 - width
	sub.w	d1,d2
	add.w	d0,d2
	move.w	d2,d3
	swap	d3
	move.w	d2,d3
	move.w	Box1Bottom(pc),d2
	sub.w	Box1Top(pc),d2
	addq.w	#1,d2
	lsl.w	#6,d2				; size of the box
	sub.w	d0,d1
	lsr.w	#1,d1
	addq.w	#1,d1
	or.w	d1,d2
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop
	move.l	a0,BLTAPT(a6)
	move.l	a0,BLTDPT(a6)
	move.l	#$9f00012,BLTCON0(a6)		; channels AD, D=A
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	d3,BLTAMOD(a6)
	move.w	d2,BLTSIZE(a6)
.plane2
	cmpi.l	#$7fff7fff,BoxPlane2
	beq.w	.skip
	move.w	Box2Bottom(pc),d0
	muls.w	#88,d0
	move.l	d0,a0
	move.w	Box2Right(pc),d1
	lsr.w	#3,d1
	andi.w	#$fffe,d1
	add.w	d1,a0
	add.l	DrawScreen(pc),a0
	add.w	#44,a0
	move.w	BoxPlane2(pc),d0
	lsr.w	#3,d0
	andi.w	#$fffe,d0
	moveq	#86,d2
	sub.w	d1,d2
	add.w	d0,d2
	move.w	d2,d3
	swap	d3
	move.w	d2,d3
	move.w	Box2Bottom(pc),d2
	sub.w	Box2Top(pc),d2
	addq.w	#1,d2
	lsl.w	#6,d2
	sub.w	d0,d1
	lsr.w	#1,d1
	addq.w	#1,d1
	or.w	d1,d2
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop2
	move.l	a0,BLTAPT(a6)
	move.l	a0,BLTDPT(a6)
	move.l	#$9f00012,BLTCON0(a6)		; channels AD, D=A
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	d3,BLTAMOD(a6)
	move.w	d2,BLTSIZE(a6)
.skip
	rts

*----------------------------------------------------------------------------
* Which faces do we see, and how much light do they get?
*----------------------------------------------------------------------------
ShadeFaces:
	lea	Faces(pc),a0
	lea	Projected(pc),a1
	lea	FaceColours(pc),a2
	lea	PatternPtrs(pc),a3
.loop
	clr.w	(a2)+
	move.w	(a0)+,FaceColour
	blt.w	.end
	move.w	(a0)+,d6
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
	sub.w	d0,d2
	sub.w	d1,d3
	sub.w	d0,d4
	sub.w	d1,d5
	muls.w	d2,d5
	muls.w	d3,d4
	sub.l	d4,d5				; cross product = direction, and also the size
	blt.s	.skip4
	move.w	FaceColour(pc),-2(a2)		; this one is visible
; The bigger the face looks, the brighter it is. The size also depends on
; the distance, so it must be divided by "the biggest it can get at this
; z". Three different approximations for near, middle and far.
	move.w	FaceColour(pc),d0
	subq.w	#1,d0
	lsl.w	#3,d0
	cmpi.w	#6000,PosZ
	bgt.s	.skip
	move.l	#$2a9a6d7,d4
	divu.w	PosZ(pc),d4
	subi.w	#6000,d4
	bra.s	.skip3
.skip
	cmpi.w	#$2ee0,PosZ
	bgt.s	.skip2
	move.l	#$cb3f40,d4
	divu.w	PosZ(pc),d4
	subi.w	#820,d4
	bra.s	.skip3
.skip2
	move.w	PosZ(pc),d4
	muls.w	#-245,d4
	divs.w	#$4650,d4
	addi.w	#$1c5,d4
.skip3
	divu.w	d4,d5
	mulu.w	#$2c00,d5			; pattern no * 44*256
	addi.l	#Patterns,d5
	move.w	d5,6(a3,d0.w)			; that's all: a new bitplane pointer
	swap	d5
	move.w	d5,2(a3,d0.w)
.skip4
	subq.w	#3,d6
	add.w	d6,d6
	add.w	d6,a0
	bra.w	.loop
.end
	rts

*----------------------------------------------------------------------------
* Boxes around everything that is drawn, for the fill (this frame) and for
* clearing (one and two frames ago): left, top, right, bottom.
*----------------------------------------------------------------------------
BoxPlane1:
	dc.w	0
Box1Top:
	dc.w	0
Box1Right:
	dc.w	0
Box1Bottom:
	dc.w	0
BoxPlane2:
	dc.w	0
Box2Top:
	dc.w	0
Box2Right:
	dc.w	0
Box2Bottom:
	dc.w	0
BoxesLast:
	ds.w	8
BoxesOld:
	dc.w	0
Old1Top:
	dc.w	0
Old1Right:
	dc.w	0
Old1Bottom:
	dc.w	0
Old2Left:
	dc.w	0
Old2Top:
	dc.w	0
Old2Right:
	dc.w	0
Old2Bottom:
	dc.w	0

*----------------------------------------------------------------------------
* Draw the outlines of all visible faces.
*----------------------------------------------------------------------------
DrawCube:
	lea	BoxPlane1(pc),a0
	move.l	#$7fff7fff,d0
	move.l	#$80008000,d1
	move.l	d0,(a0)+			; empty boxes: left/top = 32767, right/bottom = -32768
	move.l	d1,(a0)+
	move.l	d0,(a0)+
	move.l	d1,(a0)+
	bsr.w	InitLine
	lea	Faces(pc),a0
	lea	Projected(pc),a1
	lea	FaceColours(pc),a3
.loop
	tst.w	(a0)+
	blt.w	CutBoxes
	move.w	(a0)+,d6
	move.w	(a3)+,FaceColour		; colour, or 0 for "hidden"
	bne.s	.skip
	add.w	d6,d6
	add.w	d6,a0
	bra.s	.loop
.skip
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
	movem.w	d0-d1,-(sp)
	movem.w	d0-d5,-(sp)
	movem.w	(sp),d0-d3
	bsr.w	DrawLine
	movem.w	4(sp),d0-d3
	bsr.w	DrawLine
	add.w	#8,sp
	movem.w	(sp)+,d0-d1
	subq.w	#4,d6
.loop2
	move.w	(a0)+,d7
	add.w	d7,d7
	add.w	d7,d7
	move.w	0(a1,d7.w),d2
	move.w	2(a1,d7.w),d3
	movem.w	d2-d3,-(sp)
	bsr.w	DrawLine
	movem.w	(sp)+,d0-d1
	dbf	d6,.loop2
	movem.w	(sp)+,d2-d3
	bsr.w	DrawLine
	bra.w	.loop

CutBoxes:
; cut the boxes at the edges of the screen
	lea	BoxPlane1(pc),a0
	cmpi.w	#$15f,(a0)
	bgt.s	.skip4
	cmpi.w	#255,2(a0)
	bgt.s	.skip4
	tst.w	4(a0)
	blt.s	.skip4
	tst.w	6(a0)
	blt.s	.skip4
	tst.w	(a0)+
	bge.s	.skip
	clr.w	-2(a0)
.skip
	tst.w	(a0)+
	bge.s	.skip2
	clr.w	-2(a0)
.skip2
	cmpi.w	#$15f,(a0)+
	ble.s	.skip3
	move.w	#$15f,-2(a0)
.skip3
	cmpi.w	#255,(a0)+
	ble.s	.box2
	move.w	#255,-2(a0)
	bra.s	.box2
.skip4
	move.l	#$7fff7fff,(a0)+
	move.l	#$80008000,(a0)+
.box2
	cmpi.w	#$15f,(a0)
	bgt.s	.skip8
	cmpi.w	#255,2(a0)
	bgt.s	.skip8
	tst.w	4(a0)
	blt.s	.skip8
	tst.w	6(a0)
	blt.s	.skip8
	tst.w	(a0)+
	bge.s	.skip5
	clr.w	-2(a0)
.skip5
	tst.w	(a0)+
	bge.s	.skip6
	clr.w	-2(a0)
.skip6
	cmpi.w	#$15f,(a0)+
	ble.s	.skip7
	move.w	#$15f,-2(a0)
.skip7
	cmpi.w	#255,(a0)+
	ble.s	.skip9
	move.w	#255,-2(a0)
	rts
.skip8
	move.l	#$7fff7fff,(a0)+
	move.l	#$80008000,(a0)+
.skip9
	rts

InitLine:
	lea	CUSTOM,a6
	moveq	#-1,d1
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop
	move.l	d1,BLTAFWM(a6)
	move.w	#$8000,BLTADAT(a6)
	move.w	#$58,BLTCMOD(a6)		; 2 x 44 bytes per line
	move.w	d1,BLTBDAT(a6)
	move.l	DrawScreen(pc),a5
	rts
FaceColour:
	dc.w	0

*----------------------------------------------------------------------------
* Draw a line in bitplane 1 and/or 2 with clipping, and keep the boxes up to
* date. d0,d1 - d2,d3.
*----------------------------------------------------------------------------
DrawLine:
	cmp.w	d0,d2
	bne.s	.skip
	cmp.w	d1,d3
	beq.w	.end
.skip
	move.w	FaceColour(pc),d7
	btst.l	#0,d7				; bit 0: first bitplane
	beq.s	.skip5
	lea	BoxPlane1(pc),a2
	cmp.w	(a2)+,d0
	bgt.s	.skip2
	move.w	d0,-2(a2)
.skip2
	cmp.w	(a2)+,d1
	bgt.s	.skip3
	move.w	d1,-2(a2)
.skip3
	cmp.w	(a2)+,d0
	blt.s	.skip4
	move.w	d0,-2(a2)
.skip4
	cmp.w	(a2)+,d1
	blt.s	.skip5
	move.w	d1,-2(a2)
.skip5
	btst.l	#1,d7				; bit 1: second bitplane
	beq.s	.skip9
	lea	BoxPlane2(pc),a2
	cmp.w	(a2)+,d0
	bgt.s	.skip6
	move.w	d0,-2(a2)
.skip6
	cmp.w	(a2)+,d1
	bgt.s	.skip7
	move.w	d1,-2(a2)
.skip7
	cmp.w	(a2)+,d0
	blt.s	.skip8
	move.w	d0,-2(a2)
.skip8
	cmp.w	(a2)+,d1
	blt.s	.skip9
	move.w	d1,-2(a2)
.skip9
	bsr.w	ClipLine			; -1 = nothing left to draw
	cmpi.w	#-1,d4
	beq.w	.end
	cmp.w	d1,d3
	bge.s	.skip10
	exg	d0,d2
	exg	d1,d3
.skip10
	move.w	d2,d5
	sub.w	d3,d1
	mulu.w	#88,d3
	moveq	#15,d4
	and.w	d2,d4
	sub.w	d2,d0
	blt.s	.skip14
	tst.w	d1
	blt.s	.skip12
; find the octant
	cmp.w	d0,d1
	bge.s	.skip11
	moveq	#19,d7
	bra.s	.octant
.skip11
	moveq	#3,d7
	exg	d0,d1
	bra.s	.octant
.skip12
	neg.w	d1
	cmp.w	d0,d1
	bge.s	.skip13
	moveq	#27,d7
	bra.s	.octant
.skip13
	moveq	#7,d7
	exg	d0,d1
	bra.s	.octant
.skip14
	neg.w	d0
	tst.w	d1
	blt.s	.skip16
	cmp.w	d0,d1
	bge.s	.skip15
	moveq	#23,d7
	bra.s	.octant
.skip15
	moveq	#11,d7
	exg	d0,d1
	bra.s	.octant
.skip16
	neg.w	d1
	cmp.w	d0,d1
	bge.s	.skip17
	moveq	#31,d7
	bra.s	.octant
.skip17
	moveq	#15,d7
	exg	d0,d1
.octant
	add.w	d1,d1
	lsr.w	#3,d2
	ext.l	d2
	add.l	d2,d3
	move.w	d1,d2
	sub.w	d0,d2
	bge.s	.skip18
	ori.w	#$40,d7				; SIGN bit
.skip18
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.skip18
	move.w	d2,BLTAPTL(a6)
	move.w	d1,BLTBMOD(a6)
	move.w	d2,-(sp)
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
	move.w	FaceColour(pc),d3
	not.w	d5
	btst.l	#0,d3
	beq.s	.skip19
	bchg.b	d5,(a4)				; the trick with the corner
	move.l	a4,BLTCPT(a6)
	move.l	a4,BLTDPT(a6)
	move.w	d0,BLTSIZE(a6)			; go
.skip19
	add.w	#44,a4
	btst.l	#1,d3
	beq.s	.skip20
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop
	bchg.b	d5,(a4)
	move.l	d7,BLTCON0(a6)
	move.w	(sp),BLTAPTL(a6)
	move.w	d1,BLTBMOD(a6)
	move.w	d2,BLTAMOD(a6)
	move.l	a4,BLTCPT(a6)			; the same line again, one bitplane further
	move.l	a4,BLTDPT(a6)
	move.w	d0,BLTSIZE(a6)
.skip20
	addq.w	#2,sp
.end
; When a line leaves the screen on the right side, the fill would run on
; to the edge (or not start at all). A vertical line on the right border
; from where it leaves to where it would have been solves that.
	tst.w	EdgeLine
	beq.s	.skip21
	move.w	#$15f,d0
	move.w	EdgeY1(pc),d1
	move.w	#$15f,d2
	move.w	EdgeY2(pc),d3
	clr.w	EdgeLine
	bra.w	.skip
.skip21
	rts
EdgeY1:
	dc.w	0
EdgeY2:
	dc.w	0
EdgeLine:
	dc.w	0

*============================================================================
* Clip a line to 0-351 / 0-255.  Returns d4 = -1 if it is not visible.
* Lines above, below and left of the screen can just be thrown away. On the
* right they must be drawn, or the fill does not work.
*============================================================================
ClipLine:
	moveq	#0,d4
	cmp.w	d0,d2
	bgt.s	.skip
	exg	d0,d2
	exg	d1,d3
.skip
	cmpi.w	#$15f,d0
	ble.s	.skip2
	cmpi.w	#$15f,d2
	ble.s	.skip2
	move.w	#$15f,d0
	move.w	#$15f,d2
.skip2
	tst.w	d2
	bge.s	.skip3
	tst.w	d0
	bge.s	.skip3
	moveq	#-1,d4
	rts
.skip3
	tst.w	d1
	bge.s	.skip4
	tst.w	d3
	bge.s	.skip4
	moveq	#-1,d4
	rts
.skip4
	cmpi.w	#255,d1
	ble.s	.skip5
	cmpi.w	#255,d3
	ble.s	.skip5
	moveq	#-1,d4
	rts
.skip5
	cmp.w	d0,d2
	beq.w	Vertical
	cmp.w	d1,d3
	beq.w	Horizontal
.right
	moveq	#0,d4
	moveq	#0,d5
	cmpi.w	#$15f,d0
	ble.s	.skip6
	move.w	d1,EdgeY1
	bsr.w	ClipRight0
	move.w	d1,EdgeY1
	move.w	#1,EdgeLine
	bra.s	.skip7
.skip6
	cmpi.w	#$15f,d2
	ble.s	.skip7
	move.w	d3,EdgeY1
	bsr.w	ClipRight2
	move.w	d3,EdgeY2
	move.w	#1,EdgeLine
.skip7
	cmp.w	d0,d2
	beq.w	Vertical
	cmp.w	d1,d3
	beq.w	Horizontal
.top
	moveq	#0,d4
	moveq	#0,d5
	tst.w	d1
	bge.s	.skip8
	bsr.w	ClipTop0
	bra.s	.skip9
.skip8
	tst.w	d3
	bge.s	.skip9
	bsr.w	ClipTop2
.skip9
	cmp.w	d0,d2
	beq.w	Vertical
	cmp.w	d1,d3
	beq.w	Horizontal
.left
	moveq	#0,d4
	moveq	#0,d5
	tst.w	d0
	bge.s	.skip10
	bsr.s	ClipLeft0
	bra.s	.skip11
.skip10
	tst.w	d2
	bge.s	.skip11
	bsr.s	ClipLeft2
.skip11
	cmp.w	d0,d2
	beq.w	Vertical
	cmp.w	d1,d3
	beq.w	Horizontal
.bottom
	moveq	#0,d4
	moveq	#0,d5
	cmpi.w	#255,d1
	ble.s	.skip12
	bsr.w	ClipBottom0
	bra.s	.check
.skip12
	cmpi.w	#255,d3
	ble.s	.check
	bsr.w	ClipBottom2
.check
	cmpi.w	#$15f,d0			; still outside? forget it
	ble.s	.skip13
	moveq	#-1,d4
	rts
.skip13
	cmpi.w	#$15f,d2
	ble.s	.skip14
	moveq	#-1,d4
	rts
.skip14
	tst.w	d2
	bge.s	.skip15
	moveq	#-1,d4
	rts
.skip15
	tst.w	d0
	bge.s	.skip16
	moveq	#-1,d4
	rts
.skip16
	tst.w	d1
	bge.s	.skip17
	moveq	#-1,d4
	rts
.skip17
	tst.w	d3
	bge.s	.skip18
	moveq	#-1,d4
	rts
.skip18
	cmpi.w	#255,d1
	ble.s	.skip19
	moveq	#-1,d4
	rts
.skip19
	cmpi.w	#255,d3
	ble.s	.skip20
	moveq	#-1,d4
	rts
.skip20
	moveq	#0,d4
	rts

ClipLeft0:
	bsr.s	CutLeft
	move.w	d5,d1
	moveq	#0,d0
	rts

ClipLeft2:
	bsr.s	CutLeft
	move.w	d5,d3
	moveq	#0,d2
	rts

CutLeft:
	move.w	d3,d4
	sub.w	d1,d4
	muls.w	d0,d4
	move.w	d2,d5
	sub.w	d0,d5
	divs.w	d5,d4
	move.w	d1,d5
	sub.w	d4,d5
	rts

ClipTop0:
	bsr.s	CutTop
	move.w	d5,d0
	moveq	#0,d1
	rts

ClipTop2:
	bsr.s	CutTop
	move.w	d5,d2
	moveq	#0,d3
	rts

CutTop:
	move.w	d2,d4
	sub.w	d0,d4
	muls.w	d1,d4
	move.w	d3,d5
	sub.w	d1,d5
	divs.w	d5,d4
	move.w	d0,d5
	sub.w	d4,d5
	rts

ClipRight0:
	bsr.s	CutRight
	move.w	d4,d1
	move.w	#$15f,d0
	rts

ClipRight2:
	bsr.s	CutRight
	move.w	d4,d3
	move.w	#$15f,d2
	rts

CutRight:
	move.w	d3,d4
	sub.w	d1,d4
	move.w	#$15f,d5
	sub.w	d0,d5
	muls.w	d5,d4
	move.w	d2,d5
	sub.w	d0,d5
	divs.w	d5,d4
	add.w	d1,d4
	rts

ClipBottom0:
	bsr.s	CutBottom
	move.w	d4,d0
	move.w	#255,d1
	rts

ClipBottom2:
	bsr.s	CutBottom
	move.w	d4,d2
	move.w	#255,d3
	rts

CutBottom:
	move.w	d2,d4
	sub.w	d0,d4
	move.w	#255,d5
	sub.w	d1,d5
	muls.w	d5,d4
	move.w	d3,d5
	sub.w	d1,d5
	divs.w	d5,d4
	add.w	d0,d4
	rts

Vertical:
	tst.w	d1				; easy: only y
	bge.s	.skip
	moveq	#0,d1
.skip
	tst.w	d3
	bge.s	.skip2
	moveq	#0,d3
.skip2
	cmpi.w	#255,d1
	ble.s	.skip3
	move.w	#255,d1
.skip3
	cmpi.w	#255,d3
	ble.s	.skip4
	move.w	#255,d3
	moveq	#0,d4
.skip4
	rts

Horizontal:
	tst.w	d0				; only x
	bge.s	.skip
	moveq	#0,d0
.skip
	tst.w	d2
	bge.s	.skip2
	moveq	#0,d2
.skip2
	cmpi.w	#$15f,d0
	ble.s	.skip3
	move.w	#$15f,d0
.skip3
	cmpi.w	#$15f,d2
	ble.s	.skip4
	move.w	#$15f,d2
	moveq	#0,d4
.skip4
	rts

AddAngles:
	lea	TurnX(pc),a0
	lea	AngleX(pc),a1
	moveq	#2,d1
.loop
	move.w	(a0)+,d0
	add.w	d0,(a1)
	andi.w	#$3ff,(a1)+
	dbf	d1,.loop
	rts
TurnX:
	dc.w	0
TurnY:
	dc.w	0
TurnZ:
	dc.w	0
AngleX:
	dc.w	0
AngleY:
	dc.w	0
AngleZ:
	dc.w	0
PosX:
	dc.w	0
PosY:
	dc.w	0
PosZ:
	dc.w	0

*============================================================================
* Rotation with three multiplications instead of four per axis:
*   (y+x)*(cos+sin) - y*sin - x*cos = x*sin + y*cos
* A muls takes 70 cycles, the extra adds only a few.
*============================================================================
RotatePoints:
	lea	Points(pc),a5
	lea	Projected(pc),a6
	lea	Sine(pc),a0
	lea	Cosine(pc),a1
	move.w	AngleZ(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a2
	move.w	AngleX(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a3
	move.w	AngleY(pc),d4
	add.w	d4,d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a4
.loop
	move.w	(a5)+,d5
	cmpi.w	#$8000,d5
	beq.w	.end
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
	add.w	PosX(pc),d5			; add the position
	add.w	PosY(pc),d6
	add.w	PosZ(pc),d7
	moveq	#9,d4				; 512 * x / z
	ext.l	d5
	ext.l	d6
	asl.l	d4,d5
	asl.l	d4,d6
	divs.w	d7,d5
	divs.w	d7,d6
	addi.w	#176,d5
	addi.w	#128,d6
	movem.w	d5-d6,(a6)
	addq.w	#4,a6
	bra.w	.loop
.end
	rts
Points:
	dc.w	-750,-750,-750
	dc.w	750,-750,-750
	dc.w	-750,750,-750
	dc.w	750,750,-750
	dc.w	-750,-750,750
	dc.w	750,-750,750
	dc.w	-750,750,750
	dc.w	750,750,750
	dc.w	-32768
Projected:
	ds.w	16

*----------------------------------------------------------------------------
* colour, points, point numbers ...
*----------------------------------------------------------------------------
Faces:
	dc.w	1,4,0,1,3,2
	dc.w	1,4,6,7,5,4
	dc.w	2,4,6,4,0,2
	dc.w	2,4,3,1,5,7
	dc.w	3,4,4,5,1,0
	dc.w	3,4,7,6,2,3
FaceEnd:
	dc.w	$8000
FaceColours:
	ds.w	50
DrawScreen:
	dc.l	$00031f76

SwapScreens:
	move.l	DrawScreen(pc),d0
	lea	BplPtrs(pc),a0
	moveq	#1,d1
.loop
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	addi.l	#44,d0
	addq.w	#8,a0
	dbf	d1,.loop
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

*----------------------------------------------------------------------------
* Clear the boxes of two frames ago - double buffering! The music is played in
* between, while the blitter works.
*----------------------------------------------------------------------------
ClearBoxes:
	lea	BoxesOld(pc),a1
	lea	DrawCube(pc),a2			; move the box lists down, 32 bytes
	moveq	#7,d0
.loop
	move.l	-(a1),-(a2)
	dbf	d0,.loop
	lea	CUSTOM,a6
	move.w	Old1Top(pc),d0
	cmpi.w	#$7fff,d0
	beq.s	.skip
	muls.w	#88,d0
	move.l	d0,a0
	move.w	BoxesOld(pc),d1
	lsr.w	#3,d1
	andi.w	#$fffe,d1
	add.w	d1,a0
	add.l	DrawScreen(pc),a0
	move.w	Old1Right(pc),d0
	lsr.w	#3,d0
	andi.w	#$fffe,d0
	moveq	#86,d2
	sub.w	d0,d2
	add.w	d1,d2
	move.w	d2,d3
	swap	d3
	move.w	d2,d3
	move.w	Old1Bottom(pc),d2
	sub.w	Old1Top(pc),d2
	addq.w	#1,d2
	lsl.w	#6,d2
	sub.w	d1,d0
	lsr.w	#1,d0
	addq.w	#1,d0
	or.w	d0,d2
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop2
	move.l	a0,BLTDPT(a6)
	move.w	d3,BLTDMOD(a6)
	move.l	#$1000000,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	d2,BLTSIZE(a6)
.skip
	trap	#1				; music
	move.w	Old2Top(pc),d0
	cmpi.w	#$7fff,d0
	beq.s	.skip2
	muls.w	#88,d0
	move.l	d0,a0
	move.w	Old2Left(pc),d1
	lsr.w	#3,d1
	andi.w	#$fffe,d1
	add.w	d1,a0
	add.l	DrawScreen(pc),a0
	add.w	#44,a0
	move.w	Old2Right(pc),d0
	lsr.w	#3,d0
	andi.w	#$fffe,d0
	moveq	#86,d2
	sub.w	d0,d2
	add.w	d1,d2
	move.w	d2,d3
	swap	d3
	move.w	d2,d3
	move.w	Old2Bottom(pc),d2
	sub.w	Old2Top(pc),d2
	addq.w	#1,d2
	lsl.w	#6,d2
	sub.w	d1,d0
	lsr.w	#1,d0
	addq.w	#1,d0
	or.w	d0,d2
.loop3
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop3
	move.l	a0,BLTDPT(a6)
	move.w	d3,BLTDMOD(a6)
	move.l	#$1000000,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	d2,BLTSIZE(a6)
.skip2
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
	dc.w	DIWSTRT,$2c71
	dc.w	DIWSTOP,$2cd1
	dc.w	DDFSTRT,$0030
	dc.w	DDFSTOP,$00d8
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	COLOR02
CubePal:
	dc.w	$0103
	dc.w	COLOR06,$0103
	dc.w	COLOR18,$0103
	dc.w	COLOR22,$0103
	dc.w	COLOR03,$0103
	dc.w	COLOR07,$0103
	dc.w	COLOR19,$0103
	dc.w	COLOR23,$0103
	dc.w	COLOR08,$0103
	dc.w	COLOR09,$0103
	dc.w	COLOR24,$0103
	dc.w	COLOR25,$0103
	dc.w	COLOR12,$0103
	dc.w	COLOR13,$0103
	dc.w	COLOR28,$0103
	dc.w	COLOR29,$0103
	dc.w	COLOR10,$0103
	dc.w	COLOR11,$0103
	dc.w	COLOR14,$0103
	dc.w	COLOR15,$0103
	dc.w	COLOR26,$0103
	dc.w	COLOR27,$0103
	dc.w	COLOR30,$0103
	dc.w	COLOR31,$0103
	dc.w	$1001,$fffe			; wait line 16
BplPtrs:
	dc.w	BPL2PTH,$0006
	dc.w	BPL2PTL,$0000
	dc.w	BPL4PTH,$0006
	dc.w	BPL4PTL,$0000
PatternPtrs:
	dc.w	BPL1PTH,$0005
	dc.w	BPL1PTL,$0376
	dc.w	BPL3PTH,$0005
	dc.w	BPL3PTL,$0376
	dc.w	BPL5PTH,$0005
	dc.w	BPL5PTL,$0376
	dc.w	BPL1MOD,$0000
	dc.w	BPL2MOD,$002c
	dc.w	BPLCON0,$5200			; 5 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
FloorWaits:
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00
FloorPal:
	dc.w	$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$ffd9,$fffe			; wait line 255
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00
FloorPal2:					; below line 255
	dc.w	$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$0011,$fffe			; wait line 0
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$0103
	dc.w	COLOR04,$0103
	dc.w	COLOR05,$0103
	dc.w	COLOR16,$0103
	dc.w	COLOR17,$0103
	dc.w	COLOR20,$0103
	dc.w	COLOR21,$0103
	dc.w	$2b11,$fffe			; wait line 43
	dc.w	COLOR00,$0103
	dc.w	BPLCON0,$0200			; 0 bitplanes
	dc.w	$ffff,$fffe			; end of list

*----------------------------------------------------------------------------
* The floor: calculate the raster lines where the colours change, in correct
* perspective: 2000 * 512 / z + 172, for z = 30000 down to 10000.
*----------------------------------------------------------------------------
MakeFloor:
	lea	FloorWaits(pc),a0
	move.w	#$7530,d7
	moveq	#9,d4
	moveq	#10,d5
	moveq	#0,d3
.loop
	moveq	#0,d6
	move.w	#2000,d6
	asl.l	d4,d6
	divs.w	d7,d6
	addi.w	#172,d6
	cmpi.w	#$100,d6
	blt.s	.skip
	tst.w	d3
	bne.s	.skip
	addq.w	#4,a0				; jump over the $ffd9 wait in the copper list
	moveq	#-1,d3
.skip
	move.b	d6,(a0)
	add.w	#36,a0
	subi.w	#2000,d7
	dbf	d5,.loop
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
