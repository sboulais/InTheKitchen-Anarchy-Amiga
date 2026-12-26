*----------------------------------------------------------------------------
* SecretPart1.s - Secret part one
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

StarTab		equ	$26e6e		; 256 words: outside, 256 x y*42, 256 x outside
StarXTab	equ	$2760e		; the same for x: bytes
DivTab		equ	$27af0		; 2^27 / z
PlaneTab	equ	$2faee		; 1, 2 or 3 = which bitplanes, by z
Screen1		equ	$37b42		; 336x256, 2 bitplanes, interleaved
Screen2		equ	$3cf96
TextPlane	equ	$42396		; 352x256, one bitplane

	org	$20000


*----------------------------------------------------------------------------
* The first secret part. Type "i wanna see it now" while the trackloader part
* is running and the loader brings you here. There is no way back, so it takes
* over the machine completely - with its own music and its own player.
*
* 305 stars with real perspective, plotted by the processor, and a page writer
* with 14x14 letters. The screens are cleared by the COPPER: it starts the
* blitter in line 160, when the picture above is no longer needed.
*----------------------------------------------------------------------------
Start:
	move.w	CUSTOM+INTENAR,OldInt		; remember what was on, but nobody needs it
	move.w	CUSTOM+DMACONR,OldDma
	move.w	#$7fff,CUSTOM+INTENA		; interrupts all
	move.w	#$7fff,CUSTOM+DMACON		; disable all
; clear all memory behind the program
	lea	StarTab(pc),a0
	move.w	#$784a,d0
.loop
	clr.l	(a0)+
	dbf	d0,.loop
	lea	mt_data,a0
	lea	CUSTOM,a6			; start the music
	bsr.w	mt_init
; one third of the stars is far away (only bitplane 1), one third in
; bitplane 2 and the nearest ones have both
	lea	PlaneTab,a0
	moveq	#2,d2
	moveq	#1,d1
.plane
	move.w	#$1554,d0
.planes
	move.w	d1,(a0)+
	dbf	d0,.planes
	addq.w	#1,d1
	dbf	d2,.plane
; 2^27 / z for the perspective
	lea	DivTab,a0
	move.w	#$3ffe,d0
	move.w	#$4001,d1
.div
	moveq	#0,d2
	move.l	#$8000000,d2
	divu.w	d1,d2
	move.w	d2,(a0)+
	addq.w	#1,d1
	dbf	d0,.div
; y -> offset. Everything above and below the screen goes to line -2, and
; that is outside of the memory that is displayed. No clipping!
	lea	StarTab(pc),a0
	move.w	#255,d7
.above
	move.w	#-84,(a0)+
	dbf	d7,.above
	move.w	#255,d7
	moveq	#0,d0
.lines
	move.w	d0,(a0)+
	addi.w	#84,d0
	dbf	d7,.lines
	move.w	#255,d7
.below
	move.w	#-84,(a0)+
	dbf	d7,.below
; x -> byte, the same trick: 40 is the invisible column
	lea	StarXTab,a0
	move.w	#255,d7
.left
	move.b	#40,(a0)+
	dbf	d7,.left
	move.w	#$13f,d7
	moveq	#0,d0
.columns
	move.w	d0,d1
	lsr.w	#3,d1
	move.b	d1,(a0)+
	addq.w	#1,d0
	dbf	d7,.columns
	move.w	#255,d7
.right
	move.b	#40,(a0)+
	dbf	d7,.right
; the random numbers are -1024 to 1023
	lea	StarPos(pc),a0
	move.w	#$1f3,d0
.stars
	addi.w	#$400,(a0)+
	addi.w	#$400,(a0)+
	move.w	(a0),d1
	add.w	d1,(a0)+
	dbf	d0,.stars
	move.l	$6c,OldIrq
	move.l	#VblIrq,$6c
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop2
	move.w	#$83e0,CUSTOM+DMACON		; enable SPRITE+BLITTER+COPPER+BITPLANE+MASTER
	move.w	#$e020,CUSTOM+INTENA		; enable VERTB+EXTER+INTEN
.loop3
	bra.s	.loop3				; everything happens in the interrupt
MaxTime:					; raster line at the end of the interrupt, for testing
	dc.w	0
OldDma:
	dc.w	0
OldInt:
	dc.w	0
OldIrq:
	dc.l	0
ZoomOn:
	dc.w	0
ZoomCnt:
	dc.w	0

VblIrq:
	lea	CUSTOM,a6
	move.w	#2,COPCON(a6)			; let the copper write to the blitter
	move.l	#Copper,COP2LC(a6)
	move.w	d0,COPJMP2(a6)
	bsr.w	SwapScreens
	lea	mt_data,a0			; music
	lea	CUSTOM,a6
	bsr.w	mt_music
	bsr.w	PageWriter
	bsr.w	Stars
	bsr.w	FlyScript
	bsr.w	FadeInOut
	tst.w	ZoomOn
	beq.s	.skip
	addq.w	#1,ZoomCnt
; how much raster time did we use? (never displayed)
.skip
	moveq	#0,d0
	move.b	CUSTOM+VPOSR+1,d0
	lsl.w	#8,d0
	move.b	CUSTOM+VHPOSR,d0
	cmp.w	MaxTime(pc),d0
	ble.w	.skip2
	move.w	d0,MaxTime
.skip2
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte
FadeWait:
	dc.w	$0010

*----------------------------------------------------------------------------
* Fade in. If ZoomOn is set, the two black bars open too - but nothing in
* this program ever sets it.
*----------------------------------------------------------------------------
FadeInOut:
	tst.w	ZoomOn
	beq.w	.fadeOut
	tst.w	FadeWait
	bne.w	FadeIn
	lea	BarLeft(pc),a0
	moveq	#2,d0
.loop
	cmpi.w	#20,(a0)
	ble.w	.skip
	subi.w	#1,(a0)
.skip
	add.w	#16,a0
	dbf	d0,.loop
	lea	BarRight(pc),a0
	moveq	#2,d0
.loop2
	cmpi.w	#240,(a0)
	bge.w	.skip2
	addi.w	#1,(a0)
.skip2
	add.w	#16,a0
	dbf	d0,.loop2
	cmpi.b	#28,TopWait
	blt.w	.fadeOut
	subq.b	#1,TopWait
	subq.b	#1,TopWait2
	cmpi.b	#60,BottomWait
	bgt.w	.fadeOut
	addq.b	#1,BottomWait
	addq.b	#1,BottomWait2
.fadeOut
	cmpi.w	#55,ZoomCnt
	blt.w	.rts
	move.w	BackCol(pc),d0
	moveq	#0,d1
	bsr.w	FadeColour
	move.w	d0,BackCol
	lea	PalRegs(pc),a0
	moveq	#0,d1
	moveq	#3,d7
.loop3
	move.w	(a0),d0
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop3
.rts
	rts

FadeIn:
	lea	PalRegs(pc),a0
	move.w	#$306,d1
	moveq	#3,d7
.loop
	move.w	(a0),d0
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
	subq.w	#1,FadeWait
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
OddFrame:
	dc.w	0
PageWait:
	dc.w	0

*============================================================================
* THE PAGE WRITER. 14 letters per line. Every second frame a complete line of
* letters gets one more raster line, so a page grows from the top of each
* letter. 1,n in the text: wait n frames, then wipe the page.
*============================================================================
PageWriter:
	tst.w	PageWait
	bne.w	WipePage
	lea	PageText(pc),a0
	add.w	TextPos(pc),a0
	tst.b	(a0)				; end of text
	beq.w	.rts
	cmpi.b	#1,(a0)+			; command: wait
	bne.w	.print
	moveq	#0,d0
	move.b	(a0),d0
	move.w	d0,PageWait
	addq.w	#2,TextPos
	bra.w	.rts
.print
	not.w	OddFrame			; only every second frame
	beq.w	.rts
	moveq	#13,d7				; 14 letters
.loop
	bsr.w	PrintSlice
	dbf	d7,.loop
	addi.w	#40,FontLine
	cmpi.w	#240,FontLine
	blt.w	.sameLine
	clr.w	FontLine
	subi.w	#$108,PrintPos
	rts
.sameLine
	subi.w	#$23c,PrintPos
	subi.w	#14,TextPos
.rts
	rts
FontLine:
	dc.w	0

PrintSlice:
	lea	PageText(pc),a0
	add.w	TextPos(pc),a0
	moveq	#0,d0
	move.b	(a0),d0
	beq.w	.rts
	cmpi.b	#32,d0
	beq.w	.space
	cmpi.b	#57,d0				; digits
	bgt.w	.noDigit
	cmpi.b	#48,d0
	blt.w	.noDigit
	subi.b	#$d5,d0
	bra.w	.letter
.noDigit
	cmpi.w	#33,d0
	bne.w	.noMark
	move.b	#36,d0
	bra.w	.print
.noMark
	cmpi.w	#63,d0
	bne.w	.noQuestion
	move.b	#37,d0
	bra.w	.print
.noQuestion
	cmpi.w	#39,d0
	bne.w	.letter
	move.b	#38,d0
	bra.w	.print
.letter
	subi.b	#65,d0
.print
	moveq	#0,d1				; 20 letters per row
	cmpi.w	#20,d0
	blt.w	.skip
	move.w	#240,d1
	subi.w	#20,d0
.skip
	add.w	d0,d1
	add.w	d0,d1
	lea	Font(pc),a0
	add.w	d1,a0
	add.w	FontLine(pc),a0
	lea	TextPlane+8*44+8,a1		; where to
	add.w	PrintPos(pc),a1
	move.w	(a0),(a1)			; one line of the letter: 16 dots
.space
	addq.w	#1,TextPos
	addq.w	#2,PrintPos
	addq.w	#1,Column			; end of the line?
	cmpi.w	#14,Column
	blt.w	.rts
	addi.w	#$24c,PrintPos
	clr.w	Column
.rts
	rts
WipeLine:
	dc.w	0

*----------------------------------------------------------------------------
* Wipe the page like a curtain: the even lines from the top, the odd lines
* from the bottom.
*----------------------------------------------------------------------------
WipePage:
	cmpi.w	#1,PageWait
	beq.w	.wipe
	subq.w	#1,PageWait
	rts
.wipe
	move.w	WipeLine(pc),d0
	mulu.w	#44,d0
	lea	TextPlane,a0
	add.w	d0,a0
	moveq	#9,d0
.loop
	clr.l	(a0)+
	dbf	d0,.loop
	move.w	#255,d0
	sub.w	WipeLine(pc),d0
	mulu.w	#44,d0
	lea	TextPlane,a0
	add.w	d0,a0
	moveq	#9,d0
.loop2
	clr.l	(a0)+
	dbf	d0,.loop2
	addi.w	#2,WipeLine
	cmpi.w	#$100,WipeLine
	bne.w	.rts
	clr.w	WipeLine
	clr.w	PageWait
	clr.w	FontLine
	clr.w	PrintPos
.rts
	rts
Column:
	dc.w	0
PrintPos:
	dc.w	0
TextPos:
	dc.w	0
PageText:
	dc.b	"                                                            "
	dc.b	"                                        WELCOME TO   THIS  S"
	dc.b	"ECRET    PART  OF                 IN THE KITCHEN"
	dc.b	$01,$64
	dc.b	"                                                            "
	dc.b	"                         THERE  EXIST   TWO SECRET    PARTS "
	dc.b	"MORE  SO IF YOU HAVENOT SEEN  THEM YET THEN TRY AND  FIND TH"
	dc.b	"EM"
	dc.b	$01,$96
	dc.b	"                                          CREDITS FOR   THIS"
	dc.b	" SEKRET   PART                        CODE BY              S"
	dc.b	"LAMMERFONT BY              HITHANS    OF CRYSTALMUSIC BY    "
	dc.b	"    DR HEADCRASH      OF PANIC"
	dc.b	$01,$64
	dc.b	"                                                            "
	dc.b	"           SORRY  ABOUT THIS DULL PARTBUT IT IS ONLY A SECRE"
	dc.b	"T ONE SO I DONT WANT   TO  MAKE      ANYTHING      SPECIAL  "
	dc.b	"  "
	dc.b	$01,$96
	dc.b	"                                                            "
	dc.b	"                        YES AND I KNOWTHAT THE STARSARE VERY"
	dc.b	"  LAME BUT I AM TO     LAZY TO     OPTIMIZE IT  "
	dc.b	$01,$64
	dc.b	"BE            SEEING        YOU                             "
	dc.b	"                                                            "
	dc.b	"                                                            "
	dc.b	"                                                   SLAMMER  "
	dc.b	"          OF       ANARCHY"
	dc.b	$01,$64
	dc.b	"ANARCHY       NARCHY        ARCHY         RCHY          CHY "
	dc.b	"          HY            Y                                RES"
	dc.b	"ET         YOUR          AMIGA                              "
	dc.b	" A            AN           ANA          ANAR         ANARC  "
	dc.b	"      ANARCH       ANARCHY"
	dc.b	$00
	dc.b	$00
Font:
	incbin	"data/SecretPart1.font.raw"	; 480 bytes
FlyState:
	dc.w	0
FlyWait:
	dc.w	$0064
FlyTime:
	dc.w	0

*============================================================================
* How the stars move. The speeds are sine curves.
*============================================================================
FlyScript:
	move.w	FlyWait(pc),d0
	beq.w	.skip
	subq.w	#1,FlyWait
	rts
.skip
	move.w	FlyState(pc),d0
	beq.w	FlyUp
	cmpi.w	#1,d0
	beq.w	FlySide
	cmpi.w	#2,d0
	beq.w	FlyCircle
	cmpi.w	#3,d0
	beq.w	FlyFree
	rts

FlyUp:
	lea	SineXY(pc),a0			; 0: start slowly
	add.w	YPos(pc),a0
	lea	SineZ(pc),a1
	add.w	ZPos(pc),a1
	move.w	(a0),SpeedY
	move.w	(a1),SpeedZ
	addq.w	#2,YPos
	addq.w	#2,ZPos
	andi.w	#$3ff,YPos
	andi.w	#$3ff,ZPos
	cmpi.w	#$200,YPos
	bne.w	.rts
	addq.w	#1,FlyState
	move.w	#50,FlyWait
	clr.w	YPos
	clr.w	XPos
.rts
	rts

FlySide:
	lea	SineXY(pc),a0			; 1: and to the side
	add.w	XPos(pc),a0
	move.w	(a0),SpeedX
	addq.w	#2,XPos
	andi.w	#$3ff,XPos
	cmpi.w	#$100,XPos
	bne.w	.rts2
	addq.w	#1,FlyState
	move.w	#200,FlyTime
.rts2
	rts

FlyCircle:
	lea	SineXY(pc),a0			; 2: in circles
	move.w	YPos(pc),d0
	move.w	XPos(pc),d1
	move.w	0(a0,d1.w),SpeedX
	move.w	0(a0,d0.w),SpeedY
	addq.w	#4,YPos
	addq.w	#2,XPos
	andi.w	#$3ff,YPos
	andi.w	#$3ff,XPos
	subq.w	#1,FlyTime
	bne.w	.rts3
	addq.w	#1,FlyState
	move.w	#500,FlyTime
.rts3
	rts

FlyFree:
	lea	SineXY(pc),a0			; 3: everything
	lea	SineZ(pc),a1
	move.w	YPos(pc),d0
	move.w	XPos(pc),d1
	move.w	ZPos(pc),d2
	move.w	0(a0,d1.w),SpeedX
	move.w	0(a0,d0.w),SpeedY
	move.w	0(a1,d2.w),SpeedZ
	addq.w	#4,YPos
	addq.w	#2,XPos
	addq.w	#6,ZPos
	andi.w	#$3ff,YPos
	andi.w	#$3ff,XPos
	andi.w	#$3ff,ZPos
	rts
YPos:
	dc.w	0
XPos:
	dc.w	0
SineXY:
	dc.w	0,1,2,2,3,4,5,5
	dc.w	6,7,8,9,9,10,11,12
	dc.w	12,13,14,15,16,16,17,18
	dc.w	19,19,20,21,22,22,23,24
	dc.w	24,25,26,27,27,28,29,29
	dc.w	30,31,32,32,33,34,34,35
	dc.w	36,36,37,37,38,39,39,40
	dc.w	41,41,42,42,43,44,44,45
	dc.w	45,46,46,47,47,48,48,49
	dc.w	49,50,50,51,51,52,52,53
	dc.w	53,54,54,54,55,55,56,56
	dc.w	56,57,57,58,58,58,59,59
	dc.w	59,59,60,60,60,61,61,61
	dc.w	61,61,62,62,62,62,62,63
	dc.w	63,63,63,63,63,63,64,64
	dc.w	64,64,64,64,64,64,64,64
	dc.w	64,64,64,64,64,64,64,64
	dc.w	64,64,64,63,63,63,63,63
	dc.w	63,63,62,62,62,62,62,61
	dc.w	61,61,61,61,60,60,60,59
	dc.w	59,59,59,58,58,58,57,57
	dc.w	56,56,56,55,55,54,54,54
	dc.w	53,53,52,52,51,51,50,50
	dc.w	49,49,48,48,47,47,46,46
	dc.w	45,45,44,44,43,42,42,41
	dc.w	41,40,39,39,38,37,37,36
	dc.w	36,35,34,34,33,32,32,31
	dc.w	30,29,29,28,27,27,26,25
	dc.w	24,24,23,22,22,21,20,19
	dc.w	19,18,17,16,16,15,14,13
	dc.w	12,12,11,10,9,9,8,7
	dc.w	6,5,5,4,3,2,2,1
	dc.w	0,-1,-2,-2,-3,-4,-5,-5
	dc.w	-6,-7,-8,-9,-9,-10,-11,-12
	dc.w	-12,-13,-14,-15,-16,-16,-17,-18
	dc.w	-19,-19,-20,-21,-22,-22,-23,-24
	dc.w	-24,-25,-26,-27,-27,-28,-29,-29
	dc.w	-30,-31,-32,-32,-33,-34,-34,-35
	dc.w	-36,-36,-37,-37,-38,-39,-39,-40
	dc.w	-41,-41,-42,-42,-43,-44,-44,-45
	dc.w	-45,-46,-46,-47,-47,-48,-48,-49
	dc.w	-49,-50,-50,-51,-51,-52,-52,-53
	dc.w	-53,-54,-54,-54,-55,-55,-56,-56
	dc.w	-56,-57,-57,-58,-58,-58,-59,-59
	dc.w	-59,-59,-60,-60,-60,-61,-61,-61
	dc.w	-61,-61,-62,-62,-62,-62,-62,-63
	dc.w	-63,-63,-63,-63,-63,-63,-64,-64
	dc.w	-64,-64,-64,-64,-64,-64,-64,-64
	dc.w	-64,-64,-64,-64,-64,-64,-64,-64
	dc.w	-64,-64,-64,-63,-63,-63,-63,-63
	dc.w	-63,-63,-62,-62,-62,-62,-62,-61
	dc.w	-61,-61,-61,-61,-60,-60,-60,-59
	dc.w	-59,-59,-59,-58,-58,-58,-57,-57
	dc.w	-56,-56,-56,-55,-55,-54,-54,-54
	dc.w	-53,-53,-52,-52,-51,-51,-50,-50
	dc.w	-49,-49,-48,-48,-47,-47,-46,-46
	dc.w	-45,-45,-44,-44,-43,-42,-42,-41
	dc.w	-41,-40,-39,-39,-38,-37,-37,-36
	dc.w	-36,-35,-34,-34,-33,-32,-32,-31
	dc.w	-30,-29,-29,-28,-27,-27,-26,-25
	dc.w	-24,-24,-23,-22,-22,-21,-20,-19
	dc.w	-19,-18,-17,-16,-16,-15,-14,-13
	dc.w	-12,-12,-11,-10,-9,-9,-8,-7
	dc.w	-6,-5,-5,-4,-3,-2,-2,-1
ZPos:
	dc.w	$0100
SineZ:
	dc.w	0,6,13,19,25,31,38,44
	dc.w	50,56,63,69,75,81,88,94
	dc.w	100,106,112,118,124,130,137,143
	dc.w	149,155,161,167,172,178,184,190
	dc.w	196,202,207,213,219,225,230,236
	dc.w	241,247,252,258,263,269,274,279
	dc.w	284,290,295,300,305,310,315,320
	dc.w	325,330,334,339,344,348,353,358
	dc.w	362,366,371,375,379,384,388,392
	dc.w	396,400,404,407,411,415,419,422
	dc.w	426,429,433,436,439,442,445,449
	dc.w	452,454,457,460,463,465,468,471
	dc.w	473,475,478,480,482,484,486,488
	dc.w	490,492,493,495,497,498,500,501
	dc.w	502,503,504,505,506,507,508,509
	dc.w	510,510,511,511,511,512,512,512
	dc.w	512,512,512,512,511,511,511,510
	dc.w	510,509,508,507,506,505,504,503
	dc.w	502,501,500,498,497,495,493,492
	dc.w	490,488,486,484,482,480,478,475
	dc.w	473,471,468,465,463,460,457,454
	dc.w	452,449,445,442,439,436,433,429
	dc.w	426,422,419,415,411,407,404,400
	dc.w	396,392,388,384,379,375,371,366
	dc.w	362,358,353,348,344,339,334,330
	dc.w	325,320,315,310,305,300,295,290
	dc.w	284,279,274,269,263,258,252,247
	dc.w	241,236,230,225,219,213,207,202
	dc.w	196,190,184,178,172,167,161,155
	dc.w	149,143,137,130,124,118,112,106
	dc.w	100,94,88,81,75,69,63,56
	dc.w	50,44,38,31,25,19,13,6
	dc.w	0,-6,-13,-19,-25,-31,-38,-44
	dc.w	-50,-56,-63,-69,-75,-81,-88,-94
	dc.w	-100,-106,-112,-118,-124,-130,-137,-143
	dc.w	-149,-155,-161,-167,-172,-178,-184,-190
	dc.w	-196,-202,-207,-213,-219,-225,-230,-236
	dc.w	-241,-247,-252,-258,-263,-269,-274,-279
	dc.w	-284,-290,-295,-300,-305,-310,-315,-320
	dc.w	-325,-330,-334,-339,-344,-348,-353,-358
	dc.w	-362,-366,-371,-375,-379,-384,-388,-392
	dc.w	-396,-400,-404,-407,-411,-415,-419,-422
	dc.w	-426,-429,-433,-436,-439,-442,-445,-449
	dc.w	-452,-454,-457,-460,-463,-465,-468,-471
	dc.w	-473,-475,-478,-480,-482,-484,-486,-488
	dc.w	-490,-492,-493,-495,-497,-498,-500,-501
	dc.w	-502,-503,-504,-505,-506,-507,-508,-509
	dc.w	-510,-510,-511,-511,-511,-512,-512,-512
	dc.w	-512,-512,-512,-512,-511,-511,-511,-510
	dc.w	-510,-509,-508,-507,-506,-505,-504,-503
	dc.w	-502,-501,-500,-498,-497,-495,-493,-492
	dc.w	-490,-488,-486,-484,-482,-480,-478,-475
	dc.w	-473,-471,-468,-465,-463,-460,-457,-454
	dc.w	-452,-449,-445,-442,-439,-436,-433,-429
	dc.w	-426,-422,-419,-415,-411,-407,-404,-400
	dc.w	-396,-392,-388,-384,-379,-375,-371,-366
	dc.w	-362,-358,-353,-348,-344,-339,-334,-330
	dc.w	-325,-320,-315,-310,-305,-300,-295,-290
	dc.w	-284,-279,-274,-269,-263,-258,-252,-247
	dc.w	-241,-236,-230,-225,-219,-213,-207,-202
	dc.w	-196,-190,-184,-178,-172,-167,-161,-155
	dc.w	-149,-143,-137,-130,-124,-118,-112,-106
	dc.w	-100,-94,-88,-81,-75,-69,-63,-56
	dc.w	-50,-44,-38,-31,-25,-19,-13,-6
SpeedX:
	dc.w	0
SpeedY:
	dc.w	0
SpeedZ:
	dc.w	$01f4

*============================================================================
* Move and plot the stars.
*============================================================================
Stars:
	lea	StarPos(pc),a0
	lea	StarXTab+256+160(pc),a1
	lea	StarTab+256*3(pc),a2
	move.l	DrawScreen(pc),a6
	move.w	SpeedX(pc),d4
	move.w	SpeedY(pc),d5
	move.w	SpeedZ(pc),d6
	add.w	d6,d6
	lea	DivTab-2(pc),a3
	lea	PlaneTab,a4
	move.w	#$130,d7			; 305 stars
.star
	add.w	d4,(a0)				; the world is a cube of 2048x2048x2048: AND makes them come back
	andi.w	#$7ff,(a0)
	move.w	(a0)+,d0
	add.w	d5,(a0)
	andi.w	#$7ff,(a0)
	move.w	(a0)+,d1
	add.w	d6,(a0)
	andi.w	#$7ffe,(a0)
	move.w	(a0)+,d2
	subi.w	#$400,d0			; the middle
	subi.w	#$400,d1
	move.w	0(a3,d2.w),d3			; 2^27 / z
	muls.w	d3,d0
	muls.w	d3,d1
	swap	d0
	swap	d1
	add.w	d1,d1
	moveq	#0,d3				; x -> byte, y -> offset, everything outside -> invisible
	move.b	0(a1,d0.w),d3
	add.w	0(a2,d1.w),d3
	not.w	d0
	move.w	0(a4,d2.w),d2			; which bitplanes?
	subq.w	#1,d2
	beq.s	.plane1
	subq.w	#1,d2
	beq.s	.plane2
	bset.b	d0,0(a6,d3.w)
	bset.b	d0,$28(a6,d3.w)
	dbf	d7,.star
	rts
.plane1
	bset.b	d0,0(a6,d3.w)
	dbf	d7,.star
	rts
.plane2
	bset.b	d0,$28(a6,d3.w)
	dbf	d7,.star
	rts

*----------------------------------------------------------------------------
* x, y and z*2 of the stars. Only 305 of the 500 are used.
*----------------------------------------------------------------------------
StarPos:
	dc.w	-324,2,5599
	dc.w	520,-869,3199
	dc.w	-561,923,17199
	dc.w	-205,-55,14999
	dc.w	547,-441,8799
	dc.w	44,539,16599
	dc.w	215,-312,16399
	dc.w	863,-275,9199
	dc.w	737,977,1599
	dc.w	-912,235,15799
	dc.w	910,-297,9999
	dc.w	-680,125,16999
	dc.w	719,-289,14199
	dc.w	494,73,13999
	dc.w	964,525,10799
	dc.w	929,-767,2799
	dc.w	18,70,10799
	dc.w	783,863,15599
	dc.w	411,-76,11599
	dc.w	-630,-615,8999
	dc.w	421,-442,199
	dc.w	-747,-913,14799
	dc.w	352,477,16799
	dc.w	-419,-860,17599
	dc.w	-294,-278,9599
	dc.w	-430,123,17199
	dc.w	-81,659,1799
	dc.w	-396,-253,16199
	dc.w	-146,-508,5199
	dc.w	-137,-43,15799
	dc.w	-254,443,5399
	dc.w	930,110,9999
	dc.w	-230,-971,15599
	dc.w	-682,-594,14799
	dc.w	-61,-613,6399
	dc.w	-661,264,16999
	dc.w	502,64,2599
	dc.w	-729,836,8199
	dc.w	543,-769,16399
	dc.w	246,-663,7999
	dc.w	958,745,15599
	dc.w	803,-618,12599
	dc.w	510,993,8599
	dc.w	545,22,14799
	dc.w	129,979,11199
	dc.w	833,663,8199
	dc.w	-829,557,10199
	dc.w	953,-454,1799
	dc.w	-199,278,15799
	dc.w	709,-997,13799
	dc.w	201,770,17799
	dc.w	852,-862,10399
	dc.w	-219,100,5199
	dc.w	-692,153,5999
	dc.w	91,39,8599
	dc.w	-367,-5,3599
	dc.w	-390,694,17999
	dc.w	624,503,1399
	dc.w	-887,-583,8999
	dc.w	542,-243,10999
	dc.w	785,445,7496
	dc.w	-135,807,9893
	dc.w	793,204,8764
	dc.w	-978,-529,3371
	dc.w	-522,-285,3981
	dc.w	44,396,13406
	dc.w	-123,37,16212
	dc.w	-443,-940,14915
	dc.w	-249,-811,5983
	dc.w	-925,-96,5085
	dc.w	801,-516,1234
	dc.w	-986,-706,4697
	dc.w	-722,718,11722
	dc.w	-631,479,19201
	dc.w	657,-859,9756
	dc.w	492,256,8951
	dc.w	-434,663,4128
	dc.w	-80,-493,2935
	dc.w	667,-780,19131
	dc.w	-340,314,15415
	dc.w	667,-262,15524
	dc.w	907,828,9817
	dc.w	147,-354,15325
	dc.w	-398,-414,19270
	dc.w	403,-645,17313
	dc.w	784,-543,18160
	dc.w	978,654,15103
	dc.w	164,-87,4073
	dc.w	81,465,14672
	dc.w	-128,802,14502
	dc.w	573,-124,13221
	dc.w	-205,-677,7699
	dc.w	713,907,6231
	dc.w	459,380,2039
	dc.w	-652,-60,14608
	dc.w	-110,-996,13276
	dc.w	-263,-753,8767
	dc.w	-615,40,14066
	dc.w	691,560,11558
	dc.w	-364,770,5126
	dc.w	230,-879,6888
	dc.w	-856,679,12413
	dc.w	-573,-866,5917
	dc.w	-644,-968,9696
	dc.w	634,85,7721
	dc.w	-528,-537,10883
	dc.w	790,-166,16266
	dc.w	348,-737,1502
	dc.w	969,951,601
	dc.w	-557,-457,3688
	dc.w	-109,-799,10115
	dc.w	-764,972,14063
	dc.w	-447,-362,1757
	dc.w	64,274,18888
	dc.w	-312,240,1084
	dc.w	808,-832,15841
	dc.w	225,-489,4002
	dc.w	-633,-62,16829
	dc.w	-548,-990,11097
	dc.w	-638,331,11174
	dc.w	56,224,11415
	dc.w	2,956,13579
	dc.w	-263,-275,17565
	dc.w	550,881,6219
	dc.w	-425,-932,19034
	dc.w	-667,-387,9366
	dc.w	-150,339,5574
	dc.w	-279,147,19886
	dc.w	-516,812,17542
	dc.w	30,274,2016
	dc.w	-182,645,5074
	dc.w	765,-167,19775
	dc.w	-122,48,2953
	dc.w	-836,100,5391
	dc.w	858,869,13066
	dc.w	-543,-10,3118
	dc.w	-37,32,11302
	dc.w	-201,272,12823
	dc.w	344,760,789
	dc.w	-700,-518,2710
	dc.w	274,31,18328
	dc.w	-910,-292,5558
	dc.w	-721,-811,5907
	dc.w	-131,959,17853
	dc.w	-603,-834,4168
	dc.w	868,-720,6186
	dc.w	260,238,9700
	dc.w	-343,320,10288
	dc.w	-816,755,3039
	dc.w	746,532,17084
	dc.w	-51,-205,19245
	dc.w	-586,687,5136
	dc.w	473,-844,17928
	dc.w	-300,904,3851
	dc.w	42,650,14610
	dc.w	-5,870,16834
	dc.w	-691,-886,280
	dc.w	174,-555,3748
	dc.w	734,88,1037
	dc.w	703,337,74
	dc.w	-342,-401,14682
	dc.w	665,-965,19131
	dc.w	695,-22,6133
	dc.w	131,685,5738
	dc.w	633,156,8556
	dc.w	823,-897,15893
	dc.w	-469,-625,2056
	dc.w	-494,-396,1838
	dc.w	203,-253,6841
	dc.w	-960,844,6897
	dc.w	759,-393,12699
	dc.w	535,-650,19451
	dc.w	-580,90,11685
	dc.w	547,941,421
	dc.w	-731,-129,5885
	dc.w	-253,-288,3659
	dc.w	-864,-491,7130
	dc.w	7,-218,13586
	dc.w	-698,-672,10547
	dc.w	-664,-519,9486
	dc.w	-783,-725,8800
	dc.w	607,178,10801
	dc.w	908,-305,18921
	dc.w	507,419,2833
	dc.w	269,451,18587
	dc.w	-345,583,7196
	dc.w	925,340,13729
	dc.w	-682,-274,6419
	dc.w	-149,-768,4342
	dc.w	670,813,17061
	dc.w	439,-126,372
	dc.w	-976,-987,10717
	dc.w	-804,794,4561
	dc.w	-21,262,7286
	dc.w	760,247,4112
	dc.w	921,-236,9890
	dc.w	430,-365,18069
	dc.w	-191,625,15794
	dc.w	-115,-659,12261
	dc.w	-309,-688,2730
	dc.w	290,417,18713
	dc.w	-119,-885,14980
	dc.w	-530,61,1372
	dc.w	-758,-696,18598
	dc.w	344,-685,15047
	dc.w	-497,178,153
	dc.w	299,-66,9422
	dc.w	-943,669,8357
	dc.w	-293,-146,15019
	dc.w	168,-282,2965
	dc.w	250,-802,13001
	dc.w	-966,-912,309
	dc.w	263,-741,15659
	dc.w	639,-188,9855
	dc.w	766,-602,9500
	dc.w	830,964,1140
	dc.w	383,-705,17766
	dc.w	553,-70,5486
	dc.w	-175,481,4299
	dc.w	-294,-112,1848
	dc.w	-860,-389,5597
	dc.w	508,653,1180
	dc.w	-597,386,2955
	dc.w	870,-390,8688
	dc.w	-965,-414,11554
	dc.w	658,-108,8356
	dc.w	-549,-860,8384
	dc.w	323,-492,19104
	dc.w	-791,671,5868
	dc.w	-191,-394,16969
	dc.w	357,-546,3058
	dc.w	198,553,2671
	dc.w	-837,-769,11293
	dc.w	-991,-977,18947
	dc.w	-83,-189,16183
	dc.w	607,-218,7028
	dc.w	983,-106,2789
	dc.w	-354,356,16627
	dc.w	806,66,15893
	dc.w	-13,-733,8821
	dc.w	48,-611,12210
	dc.w	38,-974,16195
	dc.w	543,-465,6436
	dc.w	-63,-422,9634
	dc.w	259,893,17992
	dc.w	529,373,6121
	dc.w	-39,-408,10357
	dc.w	568,-241,16933
	dc.w	-250,875,19841
	dc.w	-917,884,598
	dc.w	178,761,15695
	dc.w	346,-208,9998
	dc.w	-887,437,18420
	dc.w	-624,-96,7979
	dc.w	62,310,8159
	dc.w	430,-432,10864
	dc.w	113,-839,36
	dc.w	-609,-138,4216
	dc.w	205,344,8326
	dc.w	-476,353,258
	dc.w	906,-549,6329
	dc.w	511,981,11294
	dc.w	-617,401,13820
	dc.w	-785,762,18535
	dc.w	-240,-625,8957
	dc.w	-888,506,673
	dc.w	-464,544,6506
	dc.w	-181,-778,11616
	dc.w	-725,15,9286
	dc.w	661,414,1720
	dc.w	-773,954,4674
	dc.w	723,943,1927
	dc.w	-903,-699,3078
	dc.w	305,-358,15153
	dc.w	-383,27,227
	dc.w	-767,-611,4335
	dc.w	-859,366,10174
	dc.w	-35,797,11474
	dc.w	929,965,868
	dc.w	-89,242,7086
	dc.w	-690,380,9187
	dc.w	-68,-620,14406
	dc.w	-578,868,17290
	dc.w	426,-124,17742
	dc.w	-292,-101,17185
	dc.w	962,-496,9335
	dc.w	855,334,15361
	dc.w	-109,322,14119
	dc.w	-633,708,14383
	dc.w	865,110,16741
	dc.w	459,-454,13311
	dc.w	-288,738,225
	dc.w	-542,163,13825
	dc.w	-398,-311,10644
	dc.w	-597,870,3923
	dc.w	930,-622,7196
	dc.w	-983,38,16078
	dc.w	878,-499,2032
	dc.w	-235,-53,1718
	dc.w	64,60,19235
	dc.w	-843,-136,8913
	dc.w	238,-711,7306
	dc.w	1,-714,15140
	dc.w	-545,-865,4549
	dc.w	-210,779,11997
	dc.w	-344,-494,1714
	dc.w	910,362,3750
	dc.w	110,958,11287
	dc.w	849,-135,6579
	dc.w	633,23,17789
	dc.w	109,203,407
	dc.w	-954,-149,8474
	dc.w	-1,997,10177
	dc.w	-213,-642,8786
	dc.w	995,489,18461
	dc.w	-867,578,11955
	dc.w	862,184,16267
	dc.w	952,389,17120
	dc.w	219,-854,3934
	dc.w	-560,-688,15328
	dc.w	-265,-587,18968
	dc.w	-234,573,7807
	dc.w	-349,435,12715
	dc.w	74,-899,5880
	dc.w	805,995,2733
	dc.w	769,667,6893
	dc.w	852,-451,12742
	dc.w	-469,-161,5530
	dc.w	-128,406,17032
	dc.w	994,-55,4900
	dc.w	41,-292,11191
	dc.w	531,735,16762
	dc.w	567,-370,16045
	dc.w	64,-81,5261
	dc.w	-436,-250,6665
	dc.w	368,-718,13563
	dc.w	-933,-991,3343
	dc.w	780,553,17753
	dc.w	-140,226,6379
	dc.w	-245,722,17364
	dc.w	-681,-423,1583
	dc.w	221,987,16940
	dc.w	-62,-6,8350
	dc.w	159,22,17973
	dc.w	755,-87,7189
	dc.w	-664,754,5611
	dc.w	334,-688,8582
	dc.w	-345,335,19514
	dc.w	513,-522,10042
	dc.w	-966,-503,3212
	dc.w	590,-567,13255
	dc.w	-735,-26,11366
	dc.w	154,464,18168
	dc.w	783,-811,19287
	dc.w	-781,696,15914
	dc.w	-201,-122,4099
	dc.w	882,134,7427
	dc.w	-299,852,11916
	dc.w	169,-876,19652
	dc.w	-796,-419,10412
	dc.w	-737,-333,16194
	dc.w	148,-223,11152
	dc.w	-198,-486,4303
	dc.w	406,-316,11071
	dc.w	-558,-499,5056
	dc.w	-175,-760,7458
	dc.w	354,-968,18625
	dc.w	-348,819,5844
	dc.w	-137,-821,1491
	dc.w	363,722,5143
	dc.w	-95,-693,17490
	dc.w	-645,-879,9443
	dc.w	488,-310,9561
	dc.w	418,628,804
	dc.w	853,-974,4071
	dc.w	-561,194,12457
	dc.w	515,316,4596
	dc.w	-734,-494,6758
	dc.w	877,-976,17028
	dc.w	-820,-415,7292
	dc.w	597,-29,12884
	dc.w	897,-234,19484
	dc.w	408,-117,2698
	dc.w	-447,-254,19108
	dc.w	-438,-950,16358
	dc.w	604,-105,13057
	dc.w	599,19,12281
	dc.w	72,-494,1756
	dc.w	-372,-232,2282
	dc.w	84,-817,17589
	dc.w	-208,285,4028
	dc.w	137,42,18717
	dc.w	127,-992,17940
	dc.w	-973,934,2663
	dc.w	486,-947,10427
	dc.w	877,-656,9037
	dc.w	-280,-338,10322
	dc.w	-790,191,5774
	dc.w	808,-179,10394
	dc.w	-508,-815,18266
	dc.w	-883,476,10816
	dc.w	-907,-50,5762
	dc.w	481,-706,6457
	dc.w	98,590,14398
	dc.w	294,391,4887
	dc.w	910,-117,1255
	dc.w	-708,-14,6945
	dc.w	-927,-195,8801
	dc.w	217,-607,6773
	dc.w	266,-448,14101
	dc.w	60,-687,13174
	dc.w	895,765,2165
	dc.w	-947,-151,19168
	dc.w	226,133,17812
	dc.w	109,-818,11637
	dc.w	492,65,15429
	dc.w	896,356,17911
	dc.w	-85,629,10992
	dc.w	-770,91,11192
	dc.w	82,425,5727
	dc.w	980,84,1673
	dc.w	-393,596,15786
	dc.w	157,-283,5244
	dc.w	518,661,7320
	dc.w	-598,-382,6643
	dc.w	318,-647,1308
	dc.w	-471,13,18939
	dc.w	-868,153,17535
	dc.w	-661,303,6219
	dc.w	-94,-292,12082
	dc.w	-635,803,1348
	dc.w	77,-183,7705
	dc.w	-234,88,15692
	dc.w	-343,175,1483
	dc.w	-973,-128,2656
	dc.w	-828,-433,19103
	dc.w	676,-131,1937
	dc.w	-615,-311,10167
	dc.w	-308,-438,16347
	dc.w	-752,290,3881
	dc.w	799,332,18096
	dc.w	-979,829,9516
	dc.w	-677,-134,6395
	dc.w	-13,313,11007
	dc.w	-182,-701,3270
	dc.w	710,-465,10070
	dc.w	131,19,19449
	dc.w	270,369,17204
	dc.w	-906,-429,7204
	dc.w	-595,-671,14968
	dc.w	549,598,2022
	dc.w	-983,-930,2886
	dc.w	875,-731,19975
	dc.w	-44,29,18383
	dc.w	-298,108,2676
	dc.w	535,873,13095
	dc.w	25,683,6679
	dc.w	710,971,8961
	dc.w	370,81,19214
	dc.w	358,549,3441
	dc.w	235,-390,7120
	dc.w	-400,730,18259
	dc.w	461,667,10862
	dc.w	-406,152,11036
	dc.w	747,-797,495
	dc.w	744,-666,14181
	dc.w	979,730,15461
	dc.w	-236,490,10435
	dc.w	-431,309,15085
	dc.w	-470,983,19417
	dc.w	492,441,11653
	dc.w	152,-911,14571
	dc.w	-803,320,2939
	dc.w	220,-726,14877
	dc.w	101,370,6067
	dc.w	-356,666,695
	dc.w	830,510,19564
	dc.w	37,911,8134
	dc.w	911,-918,5508
	dc.w	-927,96,1309
	dc.w	-907,-118,8611
	dc.w	-240,-69,6858
	dc.w	-6,-771,14146
	dc.w	63,-120,109
	dc.w	-749,-488,11564
	dc.w	819,419,17254
	dc.w	865,147,15699
	dc.w	374,117,12919
	dc.w	933,-609,2423
	dc.w	889,-273,7498
	dc.w	446,944,626
	dc.w	-257,968,13628
	dc.w	346,-229,7401
	dc.w	-19,194,16179
	dc.w	534,100,18310
	dc.w	230,-371,5133
	dc.w	998,-993,9600
	dc.w	-961,-636,5732
	dc.w	-225,-444,14248
	dc.w	-938,-204,15267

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
	lea	ClearPtr(pc),a1
	subq.l	#2,d0
	move.w	d0,6(a0)
	move.w	d0,6(a1)
	swap	d0
	move.w	d0,2(a0)
	move.w	d0,2(a1)
	swap	d0
	addi.l	#40,d0
	move.w	d0,$e(a0)
	swap	d0
	move.w	d0,$a(a0)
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
	dc.w	DIWSTRT,$1971
	dc.w	DIWSTOP,$3cd1
	dc.w	DDFSTRT,$0030
	dc.w	DDFSTOP,$00d8
	dc.w	$1011,$fffe			; wait line 16
	dc.w	BPL1MOD,$0028
	dc.w	BPL2MOD,$0000
	dc.w	BPLCON0,$1200			; 1 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0064
	dc.w	COLOR00,$0faf
	dc.w	COLOR01,$0faf
	dc.w	COLOR30,$0ddf
	dc.w	COLOR18,$0ddf
	dc.w	COLOR17,$0378
	dc.w	BPL2PTH,TextPlane>>16,BPL2PTL,TextPlane&$ffff
	dc.w	$1a11,$fffe			; wait line 26
	dc.w	SPR6CTL,$0000
	dc.w	SPR6POS
BarLeft:
	dc.w	$0039
	dc.w	SPR6DATB,$ffff
	dc.w	SPR6DATA,$0000
	dc.w	SPR0CTL,$0000
	dc.w	SPR0POS,$0049
	dc.w	SPR0DATB,$fffe
	dc.w	SPR0DATA,$0001
	dc.w	SPR1CTL,$0000
	dc.w	SPR1POS,$0041
	dc.w	SPR1DATB,$ffff
	dc.w	SPR1DATA,$0000
	dc.w	SPR4CTL,$0000
	dc.w	SPR4POS
BarRight:
	dc.w	$00d7
	dc.w	SPR4DATB,$ffff
	dc.w	SPR4DATA,$0000
	dc.w	SPR2CTL,$0000
	dc.w	SPR2POS,$00cf
	dc.w	SPR2DATB,$7fff
	dc.w	SPR2DATA,$8000
	dc.w	SPR3CTL,$0000
	dc.w	SPR3POS,$00df
	dc.w	SPR3DATB,$ffff
	dc.w	SPR3DATA,$0000
	dc.w	COLOR21,$0873
	dc.w	COLOR22,$0fdd
	dc.w	COLOR26,$0fdd
TopWait:
	dc.w	$2c01,$fffe			; wait line 44
	dc.w	BPLCON0,$3600			; 3 bitplanes, dual playfield
BplPtrs:
	dc.w	BPL1PTH,$0000
	dc.w	BPL1PTL,$0000
	dc.w	BPL3PTH,$0000
	dc.w	BPL3PTL,$0000
	dc.w	COLOR17,$0378
	dc.w	COLOR30,$0838
	dc.w	COLOR18,$0838
	dc.w	COLOR22,$0838
	dc.w	COLOR26,$0838
	dc.w	COLOR21,$0838
	dc.w	COLOR00,$0838
	dc.w	COLOR03
PalRegs:
	dc.w	$0884
	dc.w	COLOR02,$0aa5
	dc.w	COLOR01,$0ff8
	dc.w	COLOR09,$08ad
TopWait2:
	dc.w	$2d11,$fffe			; wait line 45
	dc.w	COLOR00
BackCol:
	dc.w	$0306
	dc.w	COLOR17,$0378
	dc.w	COLOR18,$0adf
	dc.w	COLOR30,$0adf
	dc.w	COLOR21,$0873
	dc.w	COLOR22,$0fd7
	dc.w	COLOR26,$0fd7

*----------------------------------------------------------------------------
* The copper clears the screen for the next frame.
*----------------------------------------------------------------------------
ClearBlit:
	dc.w	$a011,$fffe			; wait line 160
ClearPtr:
	dc.w	BLTDPTH,$0000
	dc.w	BLTDPTL,$0000
	dc.w	BLTDMOD,$0000
	dc.w	BLTCON1,$0000
	dc.w	BLTCON0,$0100			; channels D, D=0 (clear)
	dc.w	BLTSIZE,$8015			; 512 lines x 21 words
	dc.w	$ffe1,$fffe			; wait line 255
BottomWait:
	dc.w	$2c11,$fffe			; wait line 44
	dc.w	BPLCON0,$1200			; 1 bitplanes
	dc.w	COLOR17,$0378
	dc.w	COLOR30,$0338
	dc.w	COLOR22,$0338
	dc.w	COLOR18,$0338
	dc.w	COLOR00,$0338
	dc.w	COLOR01,$0338
	dc.w	COLOR22,$0338
	dc.w	COLOR26,$0338
	dc.w	COLOR21,$0338
BottomWait2:
	dc.w	$2d11,$fffe			; wait line 45
	dc.w	COLOR00,$077f
	dc.w	COLOR01,$077f
	dc.w	COLOR17,$0378
	dc.w	COLOR30,$08af
	dc.w	COLOR18,$08af
	dc.w	COLOR21,$0873
	dc.w	COLOR22,$0ddb
	dc.w	COLOR26,$0ddb
	dc.w	$ffff,$fffe			; end of list
DrawScreen:
	dc.l	$00037b42

*============================================================================
* THE PLAYER for the packed module. This one is not by Slammer: it uses timer B
* of CIA-B to wait for the DMA, so it doesn't waste time in a loop.
*   mt_init   a0 = module, a6 = $dff000
*   mt_music  the same, once per frame
* Data in front of the patterns: $1b2 position, $1b4 volume/filter bits, $1b6
* rows left, $1b8 speed, $1b9 counter, $1ba address in the pattern.
*============================================================================
mt_init:
	move.w	$1b4(a0),mt_length
	move.w	$1b2(a0),d1
	lea	$1c0(a0),a1
	move.l	0(a1,d1.w),d0
	lea	0(a0,d0.l),a1
	move.l	a1,$1ba(a0)
	clr.w	$1be(a0)
	move.l	VEC_LEVEL6.w,mt_oldirq6
	move.l	#mt_dmaon,VEC_LEVEL6.w		; level 6
	move.w	#$2000,CUSTOM+INTENA		; interrupts EXTER
	move.b	#$7f,CIABICR
	move.b	#8,$bfde00			; timer B: 520 clock pulses
	move.b	#$80,$bfd400
	move.b	#1,$bfd500
.loop
	btst.b	#0,CIABICR
	beq.s	.loop
	move.b	#$81,CIABICR
	move.w	#$a000,CUSTOM+INTENA		; enable EXTER
	bset.b	#1,CIAAPRA			; filter off
	rts

mt_end:
	bclr.b	#1,CIAAPRA
	move.w	#$2000,CUSTOM+INTENA		; interrupts EXTER
mt_oldirq6	equ	*+2			; patched by the program
	move.l	#0,VEC_LEVEL6.w
	move.w	#$f,CUSTOM+DMACON		; disable AUD0+AUD1+AUD2+AUD3
	rts

*----------------------------------------------------------------------------
* (all four channels off. The part never calls it.)
*----------------------------------------------------------------------------
mt_music:
	subq.b	#1,$1b9(a0)
	bhi.w	mt_checkefx			; new row?
	move.l	$1ba(a0),a2
	move.w	#$8000,mt_dmacon		; no DMA yet
	lea	mt_chan1(pc),a1
	lea	AUD0LC(a6),a5
	bsr.w	mt_playvoice
	lea	mt_chan2(pc),a1
	lea	AUD1LC(a6),a5
	bsr.w	mt_playvoice
	lea	mt_chan3(pc),a1
	lea	AUD2LC(a6),a5
	bsr.w	mt_playvoice
	lea	mt_chan4(pc),a1
	lea	AUD3LC(a6),a5
	bsr.w	mt_playvoice
	move.l	a2,$1ba(a0)			; next row
	move.b	#$19,$bfde00			; start the timer
	subq.w	#1,$1b6(a0)
	bgt.s	.skip2
	move.w	#64,$1b6(a0)			; next position
	clr.w	mt_wait1
	clr.w	mt_wait2
	clr.w	mt_wait3
	clr.w	mt_wait4
	addq.w	#4,$1b2(a0)
mt_length	equ	*+2			; patched by the program
	cmpi.w	#0,$1b2(a0)
	bcs.s	.skip
	clr.w	$1b2(a0)
.skip
	lea	$1c0(a0),a1
	add.w	$1b2(a0),a1
	move.l	(a1),d0
	lea	0(a0,d0.l),a1
	move.l	a1,$1ba(a0)
.skip2
	move.b	$1b8(a0),$1b9(a0)
	rts

mt_checkefx:
	lea	mt_chan1(pc),a1
	lea	AUD0LC(a6),a5
	moveq	#3,d7
.loop
	move.b	2(a1),d0
	andi.w	#$f,d0
	add.w	d0,d0
	move.w	mt_efxtab(pc,d0.w),d0
	moveq	#0,d1
	move.b	3(a1),d1
	jsr	mt_efxtab(pc,d0.w)
	add.w	#44,a1
	add.w	#16,a5
	dbf	d7,.loop
	move.b	$1be(a0),$bfde00
	clr.w	$1be(a0)
	rts
mt_efxtab:
	dc.w	mt_arpeggio-mt_efxtab,mt_portaup-mt_efxtab,mt_portadown-mt_efxtab,mt_toneporta-mt_efxtab
	dc.w	mt_vibrato-mt_efxtab,mt_toneplusvol-mt_efxtab,mt_vibplusvol-mt_efxtab,mt_tremolo-mt_efxtab
	dc.w	mt_nothing-mt_efxtab,mt_nothing-mt_efxtab,mt_volslide-mt_efxtab,mt_nothing-mt_efxtab
	dc.w	mt_nothing-mt_efxtab,mt_nothing-mt_efxtab,mt_ecommands-mt_efxtab,mt_nothing-mt_efxtab

*----------------------------------------------------------------------------
* Timer B, first time: the old samples have stopped, start the new ones.
*----------------------------------------------------------------------------
mt_dmaon:
	tst.b	CIABICR
	move.b	#$19,$bfde00
	addi.l	#40,VEC_LEVEL6.w		; the next interrupt goes to mt_repeat
	move.w	mt_dmacon(pc),CUSTOM+DMACON
	move.w	#$2000,CUSTOM+INTREQ		; clear requests EXTER
	rte

*----------------------------------------------------------------------------
* Timer B, second time: set the repeat part of the samples.
*----------------------------------------------------------------------------
mt_repeat:
	tst.b	CIABICR
	subi.l	#40,VEC_LEVEL6.w
	move.l	mt_loop1(pc),CUSTOM+AUD0LC
	move.l	mt_loop2(pc),CUSTOM+AUD1LC
	move.l	mt_loop3(pc),CUSTOM+AUD2LC
	move.l	mt_loop4(pc),CUSTOM+AUD3LC
	move.w	mt_looplen1(pc),CUSTOM+AUD0LEN
	move.w	mt_looplen2(pc),CUSTOM+AUD1LEN
	move.w	mt_looplen3(pc),CUSTOM+AUD2LEN
	move.w	mt_looplen4(pc),CUSTOM+AUD3LEN
	move.w	#$2000,CUSTOM+INTREQ		; clear requests EXTER
	rte
mt_dmacon:
	dc.w	0
mt_chan1:
	dc.w	$0000,$0000,$0000,$0000,$0000
mt_loop1:
	dc.l	$00000000
mt_looplen1:
	dc.w	$0000
mt_rest1:
	dc.w	$0000,$0000,$0001,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000
mt_wait1:
	dc.l	0
mt_chan2:
	dc.w	$0000,$0000,$0000,$0000,$0000
mt_loop2:
	dc.l	$00000000
mt_looplen2:
	dc.w	$0000
mt_rest2:
	dc.w	$0000,$0000,$0002,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000
mt_wait2:
	dc.l	0
mt_chan3:
	dc.w	$0000,$0000,$0000,$0000,$0000
mt_loop3:
	dc.l	$00000000
mt_looplen3:
	dc.w	$0000
mt_rest3:
	dc.w	$0000,$0000,$0004,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000
mt_wait3:
	dc.l	0
mt_chan4:
	dc.w	$0000,$0000,$0000,$0000,$0000
mt_loop4:
	dc.l	$00000000
mt_looplen4:
	dc.w	$0000
mt_rest4:
	dc.w	$0000,$0000,$0008,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000
mt_wait4:
	dc.l	0
mt_mul14:					; n * 14
	dc.w	$0000,$000e,$001c,$002a,$0038,$0046,$0054,$0062
	dc.w	$0070,$007e,$008c,$009a,$00a8,$00b6,$00c4,$00d2
	dc.w	$00e0,$00ee,$00fc,$010a,$0118,$0126,$0134,$0142
	dc.w	$0150,$015e,$016c,$017a,$0188,$0196,$01a4,$01b2

mt_playvoice:
	addq.w	#1,$28(a1)			; this voice has a pause
	blt.s	mt_newnote
	move.l	(a2)+,0(a1)
	tst.w	(a2)				; a negative word = length of the next pause
	bge.s	mt_newnote
	move.w	(a2)+,$28(a1)

mt_newnote:
	move.b	0(a1),d0
	beq.w	mt_setperiod
	ext.w	d0
	add.w	d0,d0
	move.w	mt_mul14(pc,d0.w),d0
	lea	-$e(a0,d0.w),a3
	move.l	8(a3),d1
	lea	0(a0,d1.l),a4
	move.l	a4,4(a1)
	move.w	0(a3),8(a1)
	move.w	$c(a3),$2a(a1)
	move.b	3(a3),$13(a1)
	move.w	4(a3),d0
	beq.s	.skip
	add.w	d0,a4
	add.w	d0,a4
	add.w	6(a3),d0
	move.w	d0,8(a1)
.skip
	move.l	a4,$a(a1)
	move.w	6(a3),$e(a1)
	move.b	$13(a1),9(a5)

mt_setperiod:
	move.b	1(a1),d2
	beq.s	mt_efx2
	ext.w	d2
	add.w	$2a(a1),d2
	move.b	2(a1),d0
	andi.b	#$f,d0
	move.w	mt_rts(pc,d2.w),d2
	subq.b	#3,d0
	beq.w	mt_settoneporta
	subq.b	#2,d0
	beq.w	mt_settoneporta
	move.w	d2,$10(a1)
	subq.b	#4,d0
	bne.s	mt_setdma
	bsr.w	mt_sampleoffs

mt_setdma:
	move.w	2(a1),d0
	andi.w	#$ff0,d0
	cmpi.w	#$ed0,d0
	beq.s	mt_rts
	move.w	$14(a1),d0
	or.w	d0,mt_dmacon
	move.w	d0,DMACON(a6)
	move.l	4(a1),(a5)
	move.w	8(a1),4(a5)

mt_efx2:
	move.w	$10(a1),6(a5)
	move.b	2(a1),d0
	andi.w	#$f,d0
	add.w	d0,d0
	move.w	mt_efxtab2(pc,d0.w),d0
	moveq	#0,d1
	move.b	3(a1),d1
	jmp	mt_efxtab2(pc,d0.w)
mt_efxtab2:
	dc.w	mt_nothing-mt_efxtab2,mt_nothing-mt_efxtab2,mt_nothing-mt_efxtab2,mt_toneporta-mt_efxtab2
	dc.w	mt_nothing-mt_efxtab2,mt_toneporta-mt_efxtab2,mt_vibplusvol-mt_efxtab2,mt_nothing-mt_efxtab2
	dc.w	mt_nothing-mt_efxtab2,mt_nothing-mt_efxtab2,mt_nothing-mt_efxtab2,mt_posjump-mt_efxtab2
	dc.w	mt_setvolume-mt_efxtab2,mt_patbreak-mt_efxtab2,mt_ecommands2-mt_efxtab2,mt_setspeed-mt_efxtab2

mt_rts:
	rts
mt_periods:					; 16 finetunes x 36 notes
	dc.w	$0358,$0328,$02fa,$02d0,$02a6,$0280,$025c,$023a,$021a,$01fc,$01e0,$01c5
	dc.w	$01ac,$0194,$017d,$0168,$0153,$0140,$012e,$011d,$010d,$00fe,$00f0,$00e2
	dc.w	$00d6,$00ca,$00be,$00b4,$00aa,$00a0,$0097,$008f,$0087,$007f,$0078,$0071
	dc.w	$0352,$0322,$02f5,$02cb,$02a2,$027d,$0259,$0237,$0217,$01f9,$01dd,$01c2
	dc.w	$01a9,$0191,$017b,$0165,$0151,$013e,$012c,$011c,$010c,$00fd,$00ef,$00e1
	dc.w	$00d5,$00c9,$00bd,$00b3,$00a9,$009f,$0096,$008e,$0086,$007e,$0077,$0071
	dc.w	$034c,$031c,$02f0,$02c5,$029e,$0278,$0255,$0233,$0214,$01f6,$01da,$01bf
	dc.w	$01a6,$018e,$0178,$0163,$014f,$013c,$012a,$011a,$010a,$00fb,$00ed,$00e0
	dc.w	$00d3,$00c7,$00bc,$00b1,$00a7,$009e,$0095,$008d,$0085,$007d,$0076,$0070
	dc.w	$0346,$0317,$02ea,$02c0,$0299,$0274,$0250,$022f,$0210,$01f2,$01d6,$01bc
	dc.w	$01a3,$018b,$0175,$0160,$014c,$013a,$0128,$0118,$0108,$00f9,$00eb,$00de
	dc.w	$00d1,$00c6,$00bb,$00b0,$00a6,$009d,$0094,$008c,$0084,$007d,$0076,$006f
	dc.w	$0340,$0311,$02e5,$02bb,$0294,$026f,$024c,$022b,$020c,$01ef,$01d3,$01b9
	dc.w	$01a0,$0188,$0172,$015e,$014a,$0138,$0126,$0116,$0106,$00f7,$00e9,$00dc
	dc.w	$00d0,$00c4,$00b9,$00af,$00a5,$009c,$0093,$008b,$0083,$007c,$0075,$006e
	dc.w	$033a,$030b,$02e0,$02b6,$028f,$026b,$0248,$0227,$0208,$01eb,$01cf,$01b5
	dc.w	$019d,$0186,$0170,$015b,$0148,$0135,$0124,$0114,$0104,$00f5,$00e8,$00db
	dc.w	$00ce,$00c3,$00b8,$00ae,$00a4,$009b,$0092,$008a,$0082,$007b,$0074,$006d
	dc.w	$0334,$0306,$02da,$02b1,$028b,$0266,$0244,$0223,$0204,$01e7,$01cc,$01b2
	dc.w	$019a,$0183,$016d,$0159,$0145,$0133,$0122,$0112,$0102,$00f4,$00e6,$00d9
	dc.w	$00cd,$00c1,$00b7,$00ac,$00a3,$009a,$0091,$0089,$0081,$007a,$0073,$006d
	dc.w	$032e,$0300,$02d5,$02ac,$0286,$0262,$023f,$021f,$0201,$01e4,$01c9,$01af
	dc.w	$0197,$0180,$016b,$0156,$0143,$0131,$0120,$0110,$0100,$00f2,$00e4,$00d8
	dc.w	$00cc,$00c0,$00b5,$00ab,$00a1,$0098,$0090,$0088,$0080,$0079,$0072,$006c
	dc.w	$038b,$0358,$0328,$02fa,$02d0,$02a6,$0280,$025c,$023a,$021a,$01fc,$01e0
	dc.w	$01c5,$01ac,$0194,$017d,$0168,$0153,$0140,$012e,$011d,$010d,$00fe,$00f0
	dc.w	$00e2,$00d6,$00ca,$00be,$00b4,$00aa,$00a0,$0097,$008f,$0087,$007f,$0078
	dc.w	$0384,$0352,$0322,$02f5,$02cb,$02a3,$027c,$0259,$0237,$0217,$01f9,$01dd
	dc.w	$01c2,$01a9,$0191,$017b,$0165,$0151,$013e,$012c,$011c,$010c,$00fd,$00ee
	dc.w	$00e1,$00d4,$00c8,$00bd,$00b3,$00a9,$009f,$0096,$008e,$0086,$007e,$0077
	dc.w	$037e,$034c,$031c,$02f0,$02c5,$029e,$0278,$0255,$0233,$0214,$01f6,$01da
	dc.w	$01bf,$01a6,$018e,$0178,$0163,$014f,$013c,$012a,$011a,$010a,$00fb,$00ed
	dc.w	$00df,$00d3,$00c7,$00bc,$00b1,$00a7,$009e,$0095,$008d,$0085,$007d,$0076
	dc.w	$0377,$0346,$0317,$02ea,$02c0,$0299,$0274,$0250,$022f,$0210,$01f2,$01d6
	dc.w	$01bc,$01a3,$018b,$0175,$0160,$014c,$013a,$0128,$0118,$0108,$00f9,$00eb
	dc.w	$00de,$00d1,$00c6,$00bb,$00b0,$00a6,$009d,$0094,$008c,$0084,$007d,$0076
	dc.w	$0371,$0340,$0311,$02e5,$02bb,$0294,$026f,$024c,$022b,$020c,$01ee,$01d3
	dc.w	$01b9,$01a0,$0188,$0172,$015e,$014a,$0138,$0126,$0116,$0106,$00f7,$00e9
	dc.w	$00dc,$00d0,$00c4,$00b9,$00af,$00a5,$009c,$0093,$008b,$0083,$007b,$0075
	dc.w	$036b,$033a,$030b,$02e0,$02b6,$028f,$026b,$0248,$0227,$0208,$01eb,$01cf
	dc.w	$01b5,$019d,$0186,$0170,$015b,$0148,$0135,$0124,$0114,$0104,$00f5,$00e8
	dc.w	$00db,$00ce,$00c3,$00b8,$00ae,$00a4,$009b,$0092,$008a,$0082,$007b,$0074
	dc.w	$0364,$0334,$0306,$02da,$02b1,$028b,$0266,$0244,$0223,$0204,$01e7,$01cc
	dc.w	$01b2,$019a,$0183,$016d,$0159,$0145,$0133,$0122,$0112,$0102,$00f4,$00e6
	dc.w	$00d9,$00cd,$00c1,$00b7,$00ac,$00a3,$009a,$0091,$0089,$0081,$007a,$0073
	dc.w	$035e,$032e,$0300,$02d5,$02ac,$0286,$0262,$023f,$021f,$0201,$01e4,$01c9
	dc.w	$01af,$0197,$0180,$016b,$0156,$0143,$0131,$0120,$0110,$0100,$00f2,$00e4
	dc.w	$00d8,$00cb,$00c0,$00b5,$00ab,$00a1,$0098,$0090,$0088,$0080,$0079,$0072

mt_arpeggio:
	beq.w	.skip2
	moveq	#0,d0
	move.b	$1b8(a0),d0
	subq.b	#1,d0
	sub.b	$1b9(a0),d0
	divs.w	#3,d0
	swap	d0
	tst.w	d0
	beq.s	.note
	cmpi.w	#2,d0
	beq.s	.skip
	moveq	#0,d0
	move.b	d1,d0
	lsr.b	#4,d0
	bra.s	.find
.skip
	moveq	#0,d0
	move.b	d1,d0
	andi.b	#$f,d0
	bra.s	.find
.note
	move.w	$10(a1),d2
	bra.s	.skip3
.find
	add.w	d0,d0
	moveq	#0,d1
	move.b	$12(a1),d1
	mulu.w	#72,d1
	lea	mt_periods(pc),a4
	add.l	d1,a4
	moveq	#0,d1
	move.w	$10(a1),d1
	moveq	#35,d6
.loop
	move.w	0(a4,d0.w),d2
	cmp.w	(a4),d1
	bcc.s	.skip3
	addq.w	#2,a4
	dbf	d6,.loop
.skip2
	rts
.skip3
	move.w	d2,6(a5)
	rts

mt_portaup:
	sub.w	d1,$10(a1)
	cmpi.w	#113,$10(a1)
	bpl.s	.skip
	move.w	#113,$10(a1)
.skip
	move.w	$10(a1),6(a5)
	rts

mt_portadown:
	add.w	d1,$10(a1)
	cmpi.w	#$358,$10(a1)
	bmi.s	.skip
	move.w	#$358,$10(a1)
.skip
	move.w	$10(a1),6(a5)
	rts

mt_settoneporta:
	move.w	d2,$18(a1)
	rts

mt_toneplusvol:
	bsr.w	mt_volslide
	tst.b	d1

mt_toneporta:
	beq.s	mt_toneporta2
	move.w	d1,$16(a1)

mt_toneporta2:
	move.w	$16(a1),d0
	move.w	$18(a1),d2
	sub.w	$10(a1),d2
	beq.s	.skip4
	bgt.s	.skip
	neg.w	d2
	sub.w	d0,$10(a1)
	bra.s	.skip2
.skip
	add.w	d0,$10(a1)
.skip2
	cmp.w	d0,d2
	bge.s	.skip3
	move.w	$18(a1),$10(a1)
.skip3
	move.w	$10(a1),6(a5)
.skip4
	rts

mt_vibrato:
	beq.s	mt_vibrato2
	move.b	d1,$1a(a1)

mt_vibrato2:
	move.b	$1b(a1),d0
	lsr.w	#2,d0
	andi.w	#$1f,d0
	moveq	#0,d2
	move.b	mt_sine(pc,d0.w),d2
	move.b	$1a(a1),d3
	move.w	d3,d4
	andi.w	#$f,d3
	mulu.w	d3,d2
	lsr.w	#7,d2
	tst.b	$1b(a1)
	bpl.s	.skip
	neg.w	d2
.skip
	add.w	$10(a1),d2
	move.w	d2,6(a5)
	lsr.b	#2,d4
	andi.w	#$3c,d4
	add.b	d4,$1b(a1)
	rts

mt_tremolo:
	beq.s	.skip
	move.b	d1,$1c(a1)
.skip
	move.b	$1d(a1),d0
	lsr.w	#2,d0
	andi.w	#$1f,d0
	moveq	#0,d2
	move.b	mt_sine(pc,d0.w),d2
	move.b	$1c(a1),d3
	move.w	d3,d4
	andi.w	#$f,d3
	mulu.w	d3,d2
	lsr.w	#7,d2
	tst.b	$1d(a1)
	bmi.s	.skip2
	neg.w	d2
.skip2
	neg.w	d2
	add.b	$13(a1),d2
	bge.s	.skip3
	clr.w	d2
.skip3
	cmpi.b	#64,d2
	ble.s	.skip4
	moveq	#64,d2
.skip4
	move.w	d2,8(a5)
	lsr.b	#2,d4
	andi.w	#$3c,d4
	add.b	d4,$1d(a1)
	rts
mt_sine:
	dc.b	$00,$18,$31,$4a,$61,$78,$8d,$a1,$b4,$c5,$d4,$e0,$eb,$f4,$fa,$fd
	dc.b	$ff,$fd,$fa,$f4,$eb,$e0,$d4,$c5,$b4,$a1,$8d,$78,$61,$4a,$31,$18

mt_vibplusvol:
	bsr.w	mt_vibrato2

mt_volslide:
	move.b	d1,d0
	lsr.b	#4,d1
	beq.s	mt_volslide2

mt_volfineup:
	add.b	d1,$13(a1)
	cmpi.b	#64,$13(a1)
	bmi.s	mt_setvol2
	move.b	#64,$13(a1)
	bra.s	mt_setvol2

mt_volslide2:
	andi.b	#$f,d0
	sub.b	d0,$13(a1)
	bpl.s	mt_setvol2
	clr.b	$13(a1)

mt_setvol2:
	move.b	$13(a1),8(a5)
	rts

mt_setvolume:
	move.b	d1,$13(a1)
	move.w	d1,8(a5)
	rts

mt_posjump:
	add.w	d1,d1
	add.w	d1,d1
	move.w	d1,$1b2(a0)

mt_patbreak:
	clr.w	$1b6(a0)
	rts

mt_setspeed:
	move.b	d1,$1b8(a0)
	rts

mt_sampleoffs:
	move.b	3(a1),d1
	beq.w	.skip
	move.b	d1,$20(a1)
.skip
	moveq	#0,d1
	move.b	$20(a1),d1
	lsl.w	#7,d1
	sub.w	d1,8(a1)
	add.w	d1,d1
	add.l	d1,4(a1)
	rts

mt_ecommands:
	move.w	d1,d0
	lsr.w	#4,d0
	add.w	d0,d0
	move.w	mt_ecmdtab(pc,d0.w),d0
	andi.w	#$f,d1
	jmp	mt_ecmdtab(pc,d0.w)
mt_ecmdtab:
	dc.w	mt_filter-mt_ecmdtab,mt_nothing-mt_ecmdtab,mt_nothing-mt_ecmdtab,mt_nothing-mt_ecmdtab
	dc.w	mt_nothing-mt_ecmdtab,mt_setfinetune-mt_ecmdtab,mt_nothing-mt_ecmdtab,mt_nothing-mt_ecmdtab
	dc.w	mt_nothing-mt_ecmdtab,mt_retrig-mt_ecmdtab,mt_nothing-mt_ecmdtab,mt_nothing-mt_ecmdtab
	dc.w	mt_notecut-mt_ecmdtab,mt_notedelay-mt_ecmdtab,mt_nothing-mt_ecmdtab,mt_nothing-mt_ecmdtab

mt_ecommands2:
	move.w	d1,d0
	lsr.w	#4,d0
	add.w	d0,d0
	move.w	mt_ecmdtab2(pc,d0.w),d0
	andi.w	#$f,d1
	jmp	mt_ecmdtab2(pc,d0.w)
mt_ecmdtab2:
	dc.w	mt_filter-mt_ecmdtab2,mt_portaup-mt_ecmdtab2,mt_portadown-mt_ecmdtab2,mt_nothing-mt_ecmdtab2
	dc.w	mt_nothing-mt_ecmdtab2,mt_setfinetune-mt_ecmdtab2,mt_nothing-mt_ecmdtab2,mt_nothing-mt_ecmdtab2
	dc.w	mt_nothing-mt_ecmdtab2,mt_retrig-mt_ecmdtab2,mt_volfineup-mt_ecmdtab2,mt_volfinedown-mt_ecmdtab2
	dc.w	mt_notecut-mt_ecmdtab2,mt_notedelay-mt_ecmdtab2,mt_nothing-mt_ecmdtab2,mt_nothing-mt_ecmdtab2

mt_filter:
	add.b	d1,d1
	andi.b	#$fd,CIAAPRA
	or.b	d1,CIAAPRA
	rts

mt_setfinetune:
	move.w	d1,d0
	lsl.w	#6,d0
	lsl.w	#3,d1
	add.w	d0,d1
	move.w	d1,$2a(a1)
	rts

mt_volfinedown:
	move.w	d1,d0
	bra.w	mt_volslide2

mt_notecut:
	move.b	$1b8(a0),d0
	sub.b	$1b9(a0),d0
	cmp.b	d0,d1
	bne.s	.skip
	clr.b	$13(a1)
	move.w	#0,8(a5)
.skip
	rts

mt_retrig:
	beq.s	.skip
	moveq	#0,d0
	move.b	$1b8(a0),d0
	sub.b	$1b9(a0),d0
	divu.w	d1,d0
	swap	d0
	tst.w	d0
	bne.s	.skip
	move.w	$14(a1),d1
	move.w	d1,DMACON(a6)
	or.w	d1,mt_dmacon
	move.l	4(a1),(a5)
	move.w	8(a1),4(a5)
	move.w	$10(a1),6(a5)
	move.b	#25,$1be(a0)
.skip
	rts

mt_notedelay:
	move.b	$1b8(a0),d0
	sub.b	$1b9(a0),d0
	cmp.b	d0,d1
	bne.w	.skip
	move.w	$14(a1),d1
	move.w	d1,DMACON(a6)
	or.w	d1,mt_dmacon
	move.l	4(a1),(a5)
	move.w	8(a1),4(a5)
	move.w	$10(a1),6(a5)
	move.b	#25,$1be(a0)
.skip
	rts

mt_nothing:
	rts
mt_data:
	incbin	"data/SecretPart1.module.raw"	; 16060 bytes
