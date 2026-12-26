*----------------------------------------------------------------------------
* DottyQuack.s - Dotty Quack - Da Danzing Man
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
Sprites		equ	$6ca48		; 8 sprites, 16x96 dots each
Screen1		equ	$6d688		; 320x256, one bitplane
Screen2		equ	$6fe88
LeftEdge	equ	$72688		; 33 points x,y down the left side of the sheet
RightEdge	equ	$7270c		; 33 points down the right side
MulTab		equ	$72790		; 33 x 640 words: n * (32-row) / 32
LineTab		equ	$7cc90		; n * 40

	org	$6a000


*----------------------------------------------------------------------------
* Da Danzing Man, 32x32 dots and 16 frames of him, on a rotating sheet of
* paper. Every dot is plotted by the processor. There are no multiplications in
* the inner loop and no divisions either: a table has all products of
* -320..319 with 0..32 thirty-seconds, and the way from one side of the sheet
* to the other is just a walk down one column of that table.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,$6c
	rts

Init:
	lea	Sprites(pc),a0
	move.w	#$4112,d0			; 16659 longs: everything behind the code
.loop
	clr.l	(a0)+
	dbf	d0,.loop
	lea	MulTab,a0
; n * d0 / 32, for d0 = 32 down to 0 and n = -320 to 319
	moveq	#32,d0
	move.w	#-320,d1
.mul
	move.w	d1,d2
	muls.w	d0,d2
	divs.w	#32,d2
	move.w	d2,(a0)+
	addq.w	#1,d1
	cmpi.w	#320,d1
	bne.s	.mul
	move.w	#-320,d1
	dbf	d0,.mul
; line number -> offset
	lea	LineTab,a0
	moveq	#0,d0
	move.w	#255,d1
.loop2
	move.w	d0,(a0)+
	addi.w	#40,d0
	dbf	d1,.loop2
	move.w	TextPos(pc),d0			; sprites to the position of the first page
	move.w	TextPosY(pc),d1
	bsr.w	SetTextPos
	rts
PartTime:
	dc.w	$01c2
Distance:
	dc.w	$251c

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	CUSTOM,a6
	move.w	#2,COPCON(a6)			; let the copper write to the blitter (left over from another version?)
	move.l	#Copper,COP2LC(a6)
	move.w	#1,COPJMP2(a6)
	subq.w	#1,PartTime
	bne.w	.skip
	move.w	#1,PartDone.w
.skip
	bsr.w	TextWriter			; the text
	bsr.w	SwapScreens			; new screen
	bsr.w	RotatePlot			; rotate and plot
	bsr.w	NextFrame			; next frame of the dance
	bsr.w	Director			; the script
	bsr.w	AddAngles
	trap	#1				; music
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

*----------------------------------------------------------------------------
* d0 one step closer to colour d1. Components that are 0 stay 0.
*----------------------------------------------------------------------------
FadeColour:
	move.w	d0,d2
	move.w	d1,d3
	lsr.w	#8,d2
	lsr.w	#8,d3
	tst.w	d2
	beq.w	.skip2
	cmp.w	d2,d3
	beq.w	.skip2
	blt.w	.skip
	addi.w	#$100,d0
	bra.w	.skip2
.skip
	subi.w	#$100,d0
.skip2
	move.w	d0,d2
	move.w	d1,d3
	lsr.w	#4,d2
	lsr.w	#4,d3
	andi.w	#$f,d2
	andi.w	#$f,d3
	tst.w	d2
	beq.w	.skip4
	cmp.w	d2,d3
	beq.w	.skip4
	blt.w	.skip3
	addi.w	#16,d0
	bra.w	.skip4
.skip3
	subi.w	#16,d0
.skip4
	move.w	d0,d2
	move.w	d1,d3
	andi.w	#$f,d2
	andi.w	#$f,d3
	tst.w	d2
	beq.w	.skip6
	cmp.w	d2,d3
	beq.w	.skip6
	blt.w	.skip5
	addi.w	#1,d0
	bra.w	.skip6
.skip5
	subi.w	#1,d0
.skip6
	rts
StateWait:
	dc.w	$0019
State:
	dc.w	0
PathPos:
	dc.w	0
JumpPos:
	dc.w	0

*============================================================================
* THE SCRIPT
*============================================================================
Director:
	move.w	StateWait,d0
	beq.w	.skip
	subq.w	#1,StateWait
	rts
.skip
	move.w	State(pc),d0
	beq.w	StArrive
	cmpi.w	#1,d0
	beq.w	StJump
	cmpi.w	#2,d0
	beq.w	StLeave
	cmpi.w	#3,d0
	beq.w	StFade
	rts

StArrive:
	move.w	#32,TurnZ			; 0: come in from far away, slowing down
	lea	ArriveTab(pc),a0
	move.w	PathPos(pc),d0
	add.w	d0,d0
	add.w	d0,a0
	move.w	#7500,d0
	sub.w	(a0),d0				; z = 9500 - sine
	addi.w	#2000,d0
	move.w	d0,Distance
	addi.w	#1,PathPos
	cmpi.w	#64,PathPos
	bne.w	StRts
	clr.w	PathPos				; there! Now rotate for 256 frames
	addq.w	#1,State
	move.w	#8,TurnX
	move.w	#16,TurnY
	move.w	#$100,StateWait

StRts:
	rts

StJump:
	move.w	#0,TurnZ			; 1: go back the same way, and jump
	move.w	#0,TurnY
	move.w	#20,TurnX
	lea	ArriveTab(pc),a0
	move.w	#63,d0
	sub.w	PathPos(pc),d0
	add.w	d0,d0
	add.w	d0,a0
	move.w	#7500,d0
	sub.w	(a0),d0
	addi.w	#2000,d0
	move.w	d0,Distance
	lea	JumpTab(pc),a0
	move.w	JumpPos(pc),d0
	add.w	d0,d0
	add.w	d0,a0
	move.w	(a0),PosY
	addi.w	#2,JumpPos
	addi.w	#1,PathPos
	cmpi.w	#64,PathPos
	bne.w	StRts
	clr.w	PathPos
	addq.w	#1,State
	rts

StLeave:
	lea	JumpTab(pc),a0			; 2: a last jump, off he goes
	move.w	JumpPos(pc),d0
	cmpi.w	#125,d0
	bne.w	.skip
; The first word of page two of the text is $ffff, "no more pages". It is
; overwritten with spaces at the right moment: "Byyyeeee!!!"
	move.l	#$20202020,TextPage2
	move.w	#1,WrPage
.skip
	cmpi.w	#150,d0
	bne.w	.path
	addi.w	#3,PosY
	bra.w	.deeper
.path
	addi.w	#1,JumpPos
	add.w	d0,d0
	add.w	d0,a0
	move.w	(a0),PosY
.deeper
	addi.w	#200,Distance
	cmpi.w	#$6978,Distance
	ble.w	StRts
	addq.w	#1,State
	rts

StFade:
	addi.w	#3,PosY				; 3: sink and fade away
	move.w	DotCol(pc),d0
	cmpi.w	#$103,d0
	bne.w	.skip
	move.w	#1,PartDone.w			; dots are gone, next part please
.skip
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,DotCol
	addi.w	#200,Distance
	lea	TextPal(pc),a0			; 12 sprite colours
	moveq	#11,d7
.loop
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	lea	4(a0),a0
	dbf	d7,.loop
	rts
ArriveTab:
	dc.w	0,184,368,552,735,918,1100,1282
	dc.w	1463,1643,1822,2000,2177,2353,2527,2699
	dc.w	2870,3039,3207,3372,3535,3697,3856,4012
	dc.w	4167,4319,4468,4614,4758,4899,5037,5172
	dc.w	5303,5432,5557,5679,5798,5913,6024,6132
	dc.w	6236,6336,6433,6526,6614,6699,6780,6857
	dc.w	6929,6997,7062,7121,7177,7228,7275,7318
	dc.w	7356,7390,7419,7444,7464,7480,7491,7498
JumpTab:
	dc.w	0,-2,-4,-6,-8,-10,-13,-15
	dc.w	-17,-19,-21,-23,-25,-27,-29,-31
	dc.w	-33,-35,-37,-39,-41,-43,-44,-46
	dc.w	-48,-50,-52,-54,-55,-57,-59,-60
	dc.w	-62,-64,-65,-67,-68,-70,-71,-73
	dc.w	-74,-76,-77,-78,-80,-81,-82,-83
	dc.w	-84,-86,-87,-88,-89,-90,-90,-91
	dc.w	-92,-93,-94,-94,-95,-96,-96,-97
	dc.w	-97,-98,-98,-99,-99,-99,-99,-100
	dc.w	-100,-100,-100,-100,-100,-100,-100,-100
	dc.w	-99,-99,-99,-99,-98,-98,-97,-97
	dc.w	-96,-96,-95,-94,-94,-93,-92,-91
	dc.w	-90,-90,-89,-88,-87,-86,-84,-83
	dc.w	-82,-81,-80,-78,-77,-76,-74,-73
	dc.w	-71,-70,-68,-67,-65,-64,-62,-60
	dc.w	-59,-57,-55,-54,-52,-50,-48,-46
	dc.w	-44,-43,-41,-39,-37,-35,-33,-31
	dc.w	-29,-27,-25,-23,-21,-19,-17,-15
	dc.w	-13,-10,-8,-6,-4,-2
FrameWait:
	dc.w	$0002

NextFrame:
	move.w	FrameWait(pc),d0
	beq.w	.skip
	subq.w	#1,FrameWait
	rts
.skip
	move.w	#2,FrameWait			; 3 TV frames per picture
	addq.w	#1,FrameNo
	cmpi.w	#16,FrameNo
	bne.w	.skip2
	clr.w	FrameNo
.skip2
	rts

*----------------------------------------------------------------------------
* 16 pictures of 32x32 dots, side by side: 64 bytes per line
*----------------------------------------------------------------------------
DancingMan:
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00010000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00910000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000080
	dc.l	$00018400
	dc.l	$005b4000
	dc.l	$00004000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00020080
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000080
	dc.l	$0010dc00
	dc.l	$004f8000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00080000
	dc.l	$00022100
	dc.l	$00000400
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$000206c0
	dc.l	$00103e00
	dc.l	$00c70000
	dc.l	$00060000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000200
	dc.l	$00000000
	dc.l	$000a0800
	dc.l	$0007c180
	dc.l	$00000100
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00000000
	dc.l	$00040340
	dc.l	$00001c00
	dc.l	$01238000
	dc.l	$00080000
	dc.l	$00000800
	dc.l	$00000000
	dc.l	$00004000
	dc.l	$00000400
	dc.l	$00007800
	dc.l	$00140600
	dc.l	$00078080
	dc.l	$00000040
	dc.l	$00006000
	dc.l	$00000800
	dc.l	$00000000
	dc.l	$00003c00
	dc.l	$003801f0
	dc.l	$00603c00
	dc.l	$03e1c000
	dc.l	$001e0000
	dc.l	$0000b000
	dc.l	$00004000
	dc.l	$00044000
	dc.l	$0001f800
	dc.l	$0021f800
	dc.l	$003c0300
	dc.l	$0003c0c0
	dc.l	$00000020
	dc.l	$00001a00
	dc.l	$00000800
	dc.l	$00001800
	dc.l	$00003e00
	dc.l	$00ce01e0
	dc.l	$00807c00
	dc.l	$02e0f000
	dc.l	$00170000
	dc.l	$0001a000
	dc.l	$00000000
	dc.l	$001f8000
	dc.l	$00066000
	dc.l	$0420fe00
	dc.l	$003c0ec0
	dc.l	$0003e0a0
	dc.l	$000001f0
	dc.l	$00000b00
	dc.l	$00000400
	dc.l	$00003800
	dc.l	$0000fe00
	dc.l	$01be07c0
	dc.l	$01787c00
	dc.l	$01f3e000
	dc.l	$000f8000
	dc.l	$0003e000
	dc.l	$00050080
	dc.l	$005e0700
	dc.l	$0c07e000
	dc.l	$03e0fe00
	dc.l	$001e0f60
	dc.l	$0003e3d0
	dc.l	$000007f0
	dc.l	$00000f80
	dc.l	$00020280
	dc.l	$00003f00
	dc.l	$0001fe07
	dc.l	$00fc1fc0
	dc.l	$01f0fc00
	dc.l	$01ff8000
	dc.l	$000f4f00
	dc.l	$0003f0c0
	dc.l	$000d00d0
	dc.l	$007f0f80
	dc.l	$0647d000
	dc.l	$01c0fe00
	dc.l	$001f87c0
	dc.l	$0003e1f0
	dc.l	$0001c5e0
	dc.l	$00070f80
	dc.l	$001202c0
	dc.l	$00061f00
	dc.l	$0000fe07
	dc.l	$007b7fc0
	dc.l	$00fdf800
	dc.l	$003f8000
	dc.l	$0007ff80
	dc.l	$0003d1e0
	dc.l	$001f03f0
	dc.l	$00391fc0
	dc.l	$0383b1f0
	dc.l	$01e0d800
	dc.l	$001ffb80
	dc.l	$0001f6e0
	dc.l	$0003ffc0
	dc.l	$000fd780
	dc.l	$001f03e0
	dc.l	$001f1300
	dc.l	$00002e0f
	dc.l	$007ffcc0
	dc.l	$00fff000
	dc.l	$01ff0000
	dc.l	$0001ff80
	dc.l	$0001bfe0
	dc.l	$001f87c0
	dc.l	$003f7fe0
	dc.l	$0701f7f8
	dc.l	$01f07000
	dc.l	$001bff80
	dc.l	$0000ffe0
	dc.l	$0003ff00
	dc.l	$000ffb00
	dc.l	$000f03e0
	dc.l	$003fdf00
	dc.l	$00001c1f
	dc.l	$007ff000
	dc.l	$00ffc000
	dc.l	$03ff0000
	dc.l	$000fff80
	dc.l	$0001ffc0
	dc.l	$001ebf80
	dc.l	$0007fcf8
	dc.l	$0783fffe
	dc.l	$00fffff0
	dc.l	$0000ff80
	dc.l	$00003fe0
	dc.l	$0001ffe0
	dc.l	$000fff00
	dc.l	$000fe5e0
	dc.l	$007bfc00
	dc.l	$001ffffe
	dc.l	$03fff000
	dc.l	$01ffc000
	dc.l	$07ff8000
	dc.l	$001fef00
	dc.l	$0003ffc0
	dc.l	$000dff00
	dc.l	$401ff870
	dc.l	$07c7ffde
	dc.l	$001ffff8
	dc.l	$0000fff0
	dc.l	$00003ff0
	dc.l	$0001e7f0
	dc.l	$0007ff80
	dc.l	$0007fec0
	dc.l	$0031fe00
	dc.l	$003ffff0
	dc.l	$07fff000
	dc.l	$03ff8000
	dc.l	$0e3f8000
	dc.l	$003ff700
	dc.l	$0007ff80
	dc.l	$0003fe00
	dc.l	$403ff830
	dc.l	$07dfff9f
	dc.l	$000fff7c
	dc.l	$0000fff0
	dc.l	$00003ff8
	dc.l	$00019ff8
	dc.l	$0003ffc0
	dc.l	$0001ff00
	dc.l	$0021ff03
	dc.l	$007dffe0
	dc.l	$0ffff000
	dc.l	$07ffc000
	dc.l	$1c1fc000
	dc.l	$003dff80
	dc.l	$000fff80
	dc.l	$049ffc00
	dc.l	$207ff010
	dc.l	$01ffff0f
	dc.l	$0003ff3e
	dc.l	$0000fff8
	dc.l	$00003ffc
	dc.l	$0003bf78
	dc.l	$0001ffe0
	dc.l	$0000ffc0
	dc.l	$0000ff82
	dc.l	$00f8ff80
	dc.l	$3e0ffc00
	dc.l	$1e1ff800
	dc.l	$1c1fff00
	dc.l	$003fffc0
	dc.l	$000f7f80
	dc.l	$03bff800
	dc.l	$7fffe000
	dc.l	$007c7e0f
	dc.l	$00007e0f
	dc.l	$0003fe1e
	dc.l	$0000ff0e
	dc.l	$001ffff8
	dc.l	$0003fff0
	dc.l	$0000fff7
	dc.l	$00007dff
	dc.l	$01f1fc00
	dc.l	$3e0fff80
	dc.l	$1e1ffc00
	dc.l	$1e7fffc0
	dc.l	$000fffe0
	dc.l	$000fffc0
	dc.l	$03fffc00
	dc.l	$fff7f000
	dc.l	$0000ff03
	dc.l	$0000ff0f
	dc.l	$000ffc1e
	dc.l	$0007ff0f
	dc.l	$0007ffe0
	dc.l	$0007ffe0
	dc.l	$00007ff7
	dc.l	$0000fdff
	dc.l	$01e1fc00
	dc.l	$7c07ffe0
	dc.l	$3e1fff00
	dc.l	$0fffffe0
	dc.l	$0003fff0
	dc.l	$0007ffe0
	dc.l	$0ffbfc00
	dc.l	$7feff000
	dc.l	$0000ff81
	dc.l	$0000ff87
	dc.l	$003ffc0f
	dc.l	$000ffe07
	dc.l	$000fff80
	dc.l	$000fffc0
	dc.l	$0000ff7f
	dc.l	$0000fcf0
	dc.l	$03e3fe00
	dc.l	$fc03fff0
	dc.l	$3c0fffc0
	dc.l	$0fdfc3f8
	dc.l	$0003ffe0
	dc.l	$0001fff0
	dc.l	$01f9fe00
	dc.l	$378ff800
	dc.l	$0001ffc0
	dc.l	$0000ffc6
	dc.l	$003ff80f
	dc.l	$003ffe07
	dc.l	$001fffc0
	dc.l	$001fffc0
	dc.l	$0000fe7c
	dc.l	$0001fe30
	dc.l	$0087fe00
	dc.l	$7e07f8f8
	dc.l	$3e1ff3e0
	dc.l	$033e007e
	dc.l	$0003f0f8
	dc.l	$0000fe7c
	dc.l	$00e3ff80
	dc.l	$001ffe00
	dc.l	$0003fff0
	dc.l	$0003fff0
	dc.l	$007bfc1f
	dc.l	$00787f0f
	dc.l	$007e1fc0
	dc.l	$007eff00
	dc.l	$0001ff1c
	dc.l	$0003fe00
	dc.l	$001fff00
	dc.l	$7807e078
	dc.l	$361f81f0
	dc.l	$003e002f
	dc.l	$0007c07c
	dc.l	$0003f83c
	dc.l	$0007ff80
	dc.l	$003fff00
	dc.l	$0007fef8
	dc.l	$0007fef8
	dc.l	$00707c0f
	dc.l	$00f80f0d
	dc.l	$00f80fe0
	dc.l	$007c7f80
	dc.l	$0003ff00
	dc.l	$0007fe00
	dc.l	$003f7f80
	dc.l	$380fc078
	dc.l	$321f00f8
	dc.l	$003c0007
	dc.l	$000f803e
	dc.l	$0007f03c
	dc.l	$000fffc0
	dc.l	$003fef80
	dc.l	$0003f878
	dc.l	$0003f8f8
	dc.l	$00703e0e
	dc.l	$01f00f89
	dc.l	$01f003e0
	dc.l	$007c1fc0
	dc.l	$0007ff80
	dc.l	$0007ff00
	dc.l	$003e3f80
	dc.l	$080fc078
	dc.l	$181f00fc
	dc.l	$001c0003
	dc.l	$001f001f
	dc.l	$000fc03c
	dc.l	$000ff7e0
	dc.l	$007f8f80
	dc.l	$0007f07c
	dc.l	$0007f0fc
	dc.l	$00703e08
	dc.l	$01f00f83
	dc.l	$01f001f0
	dc.l	$00780fe0
	dc.l	$000fbfc0
	dc.l	$000f1f00
	dc.l	$007c0fc0
	dc.l	$0807803c
	dc.l	$361e000f
	dc.l	$001c0000
	dc.l	$003c003e
	dc.l	$001e0078
	dc.l	$001f80f0
	dc.l	$00fc07c0
	dc.l	$003f807c
	dc.l	$001f807c
	dc.l	$00601c08
	dc.l	$07200785
	dc.l	$00f800f8
	dc.l	$007c01f0
	dc.l	$001e07e0
	dc.l	$000e078c
	dc.l	$007801f0
	dc.l	$0007801e
	dc.l	$221c0007
	dc.l	$001e0000
	dc.l	$003e005c
	dc.l	$001c00f8
	dc.l	$003f00f0
	dc.l	$01f803c0
	dc.l	$007f007c
	dc.l	$001f007c
	dc.l	$01c01c00
	dc.l	$0e000780
	dc.l	$007c00f8
	dc.l	$007e0070
	dc.l	$003c03e0
	dc.l	$001c03ef
	dc.l	$003c01f0
	dc.l	$0003c00f
	dc.l	$001e0003
	dc.l	$001e0000
	dc.l	$001e0038
	dc.l	$001e00f0
	dc.l	$017e00f0
	dc.l	$07f003c0
	dc.l	$00fe00f8
	dc.l	$001f00f8
	dc.l	$03c03800
	dc.l	$0e000f80
	dc.l	$003801f0
	dc.l	$003f00f0
	dc.l	$003e01f0
	dc.l	$001c01ff
	dc.l	$003e00f0
	dc.l	$0003c007
	dc.l	$001f0000
	dc.l	$001f0000
	dc.l	$001f0038
	dc.l	$001f00f0
	dc.l	$00fc01f0
	dc.l	$0fe007c0
	dc.l	$01fc01f8
	dc.l	$000f01f0
	dc.l	$03803800
	dc.l	$00000f00
	dc.l	$003c03e0
	dc.l	$001f00f0
	dc.l	$001e00fc
	dc.l	$001c01f8
	dc.l	$001e01e0
	dc.l	$0007e000
	dc.l	$000fc000
	dc.l	$001f0000
	dc.l	$0007c00f
	dc.l	$001c03e0
	dc.l	$01f003e0
	dc.l	$07000780
	dc.l	$00f003e0
	dc.l	$000e03e0
	dc.l	$00007c00
	dc.l	$00001e00
	dc.l	$00f007e0
	dc.l	$000f80f8
	dc.l	$000f003e
	dc.l	$000c0070
	dc.l	$000f81c0
	dc.l	$000fe000
	dc.l	$001fc000
	dc.l	$001f0000
	dc.l	$0001e002
	dc.l	$003801c0
	dc.l	$03600780
	dc.l	$06000f80
	dc.l	$01e007e0
	dc.l	$001c07c0
	dc.l	$00007a00
	dc.l	$00003e00
	dc.l	$008007c0
	dc.l	$0007803c
	dc.l	$0007001b
	dc.l	$000c0000
	dc.l	$0007c0e0
	dc.l	$000fc000
	dc.l	$001f8000
	dc.l	$001f0000
	dc.l	$000fe000
	dc.l	$007002e0
	dc.l	$020007e0
	dc.l	$0f000fe0
	dc.l	$01e007d0
	dc.l	$001807e0
	dc.l	$00003e00
	dc.l	$00001f00
	dc.l	$000007c0
	dc.l	$000f001c
	dc.l	$000f8003
	dc.l	$003e0000
	dc.l	$000bc040
	dc.l	$001f8000
	dc.l	$001fc000
	dc.l	$003f0000
	dc.l	$001fe000
	dc.l	$00200078
	dc.l	$040003f0
	dc.l	$038003f8
	dc.l	$000003f0
	dc.l	$000003f8
	dc.l	$00003e00
	dc.l	$00001fc0
	dc.l	$000007f0
	dc.l	$001c0008
	dc.l	$003f0001
	dc.l	$007c0000
	dc.l	$001f8000
FrameNo:
	dc.w	$000c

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
	beq.w	WrOnAgain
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
	lea	Sprites+1572(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+1964(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+2356(pc),a0
	bsr.w	WipeSprite
	lea	Sprites+2748(pc),a0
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

WrOnAgain:
	move.w	WrDelay2(pc),d0
	beq.w	.skip
	subq.w	#1,WrDelay2
	rts
.skip
	bsr.w	PrintChar
	addq.w	#1,WrX
	cmpi.w	#21,WrX
	bne.w	.skip2
	clr.w	WrX
	addq.w	#1,WrY
.skip2
	clr.w	WrState
	move.w	#0,WrDelay1
	rts

WrOff:
	bsr.w	PrintChar
	move.w	#2,WrState
	move.w	#1,WrDelay2
	rts

WrPrint:
	move.w	WrDelay1(pc),d0
	beq.w	.skip
	subq.w	#1,WrDelay1
	rts
.skip
	bsr.w	PrintChar
	move.w	WrSpace(pc),d0
	beq.w	.skip2
	clr.w	WrSpace				; spaces don't take any time
	addq.w	#1,WrX
	cmpi.w	#21,WrX
	bne.w	.skip
	clr.w	WrX
	addq.w	#1,WrY
	cmpi.w	#12,WrY
	bne.w	.skip
	rts
.skip2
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
	bne.w	.print
	move.w	#1,WrSpace
	rts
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
TextPos:					; x,y - for page one only
	dc.w	$0096
TextPosY:
	dc.w	$0064
TextPages:
	dc.b	"  Oh no!             "
	dc.b	"                     "
	dc.b	"                     "
	dc.b	" It's Da Danzing Man "
	dc.b	"                     "
	dc.b	"again! (but we prefer"
	dc.b	"                     "
	dc.b	"calling him QCB/STB!)"
	dc.b	"                     "
	dc.b	"                     "
	dc.b	"                     "
	dc.b	"                     "

*----------------------------------------------------------------------------
* Page two. Closed with $ffff until the man jumps away, see StLeave.
*----------------------------------------------------------------------------
TextPage2:
	dc.l	$ffffffff
TextPage2b:
	dc.b	"Byyyeeee!!!      ",$00
Font:
	incbin	"data/DottyQuack.font.raw"	; 1280 bytes
PosY:
	dc.w	0

*============================================================================
* Rotate the four corners of the sheet and plot the dots.
*============================================================================
RotatePlot:
	lea	Corners(pc),a5
	lea	Projected(pc),a6
	lea	Sine(pc),a0
	lea	Cosine(pc),a1
	move.w	AngleZ(pc),d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a2				; a2 = sin and cos of the first angle ...
	move.w	AngleX(pc),d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a3				; ... a3 the second ...
	move.w	AngleY(pc),d4
	move.w	0(a0,d4.w),d0
	swap	d0
	move.w	0(a1,d4.w),d0
	move.l	d0,a4				; ... a4 the third
.loop
	move.w	(a5)+,d5
	cmpi.w	#$d8f0,d5
	beq.w	PlotSheet
	move.w	(a5)+,d6
	move.w	(a5)+,d7
	move.l	a2,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	move.w	d1,d3
	muls.w	d6,d0
	muls.w	d5,d1
	swap	d0
	swap	d1
	sub.w	d0,d1
	add.w	d1,d1
	muls.w	d5,d2
	muls.w	d3,d6
	swap	d2
	swap	d6
	add.w	d2,d6
	add.w	d6,d6
	move.w	d1,d5
	move.l	a3,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	move.w	d1,d3
	muls.w	d6,d0
	muls.w	d7,d1
	swap	d0
	swap	d1
	sub.w	d0,d1
	add.w	d1,d1
	muls.w	d7,d2
	muls.w	d3,d6
	swap	d2
	swap	d6
	add.w	d2,d6
	add.w	d6,d6
	move.w	d1,d7
	move.l	a4,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	move.w	d1,d3
	muls.w	d7,d0
	muls.w	d5,d1
	swap	d0
	swap	d1
	sub.w	d0,d1
	add.w	d1,d1
	muls.w	d5,d2
	muls.w	d3,d7
	swap	d2
	swap	d7
	add.w	d2,d7
	add.w	d7,d7
	move.w	d1,d5
	moveq	#8,d4
	ext.l	d5
	ext.l	d6
	asl.l	d4,d5
	asl.l	d4,d6
	add.w	Distance(pc),d7
	divs.w	d7,d5
	divs.w	d7,d6
	add.w	PosY(pc),d6
	movem.w	d5-d6,(a6)
	lea	4(a6),a6
	bra.w	.loop

PlotSheet:
	lea	Sheet(pc),a0
	lea	Projected(pc),a1
.loop
	move.w	(a0)+,d7			; four corners
	cmpi.w	#$d8f0,d7
	bne.s	.skip
	rts
.skip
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
	move.w	(a0)+,d7
	add.w	d7,d7
	add.w	d7,d7
	move.w	0(a1,d7.w),d6
	move.w	2(a1,d7.w),d7
; left side: 33 points from corner 1 to corner 2
	movem.w	d4-d7,-(sp)
	lea	MulTab(pc),a4			; (has no effect)
	sub.w	d0,d2
	sub.w	d1,d3
	add.w	d2,d2
	add.w	d3,d3
	lea	LeftEdge+32*4,a5
	lea	MulTab+31*1280+640,a4
	moveq	#31,d7
	move.w	#128,d6				; (this neither)
.left
	move.w	0(a4,d2.w),d4
	move.w	0(a4,d3.w),d5
	add.w	d0,d4
	add.w	d1,d5
	movem.w	d4-d5,-(a5)
	lea	-$500(a4),a4
	dbf	d7,.left
; right side: from corner 4 to corner 3
	movem.w	(sp)+,d0-d3
	sub.w	d0,d2
	sub.w	d1,d3
	add.w	d2,d2
	add.w	d3,d3
	lea	RightEdge+32*4,a5
	lea	MulTab+31*1280+640,a4
	moveq	#31,d7
.right
	move.w	0(a4,d2.w),d4
	move.w	0(a4,d3.w),d5
	add.w	d0,d4
	add.w	d1,d5
	movem.w	d4-d5,-(a5)
	lea	-$500(a4),a4
	dbf	d7,.right
	move.l	DrawScreen(pc),a6
	lea	$14(a6),a6			; 160 dots to the right: x = 0 is in the middle
	lea	LineTab+128*2,a3		; and y = 0 too
	lea	LeftEdge,a5
	lea	DancingMan(pc),a1
	move.w	FrameNo(pc),d7
	add.w	d7,d7
	add.w	d7,d7
	add.w	d7,a1
	moveq	#31,d7

*----------------------------------------------------------------------------
* 32 lines, each from a point on the left to a point on the right.
*----------------------------------------------------------------------------
.line
	swap	d7
	movem.w	$84(a5),d2-d3			; right end
	movem.w	(a5)+,d0-d1			; left end
	sub.w	d0,d2
	sub.w	d1,d3
	add.w	d2,d2
	add.w	d3,d3
	move.w	#31,d7
	lea	MulTab+31*1280+640,a4
	lea	0(a4,d2.w),a2
	lea	0(a4,d3.w),a4
	move.l	(a1),d2				; 32 dots of the picture
	lea	$40(a1),a1
.dot
	btst.l	d7,d2
	beq.w	.empty
	move.w	(a2),d4				; x = left + dx * n/32
	move.w	(a4),d5				; y the same way
	add.w	d0,d4
	add.w	d1,d5
	move.w	d4,d6
	not.w	d6
	asr.w	#3,d4
	add.w	d5,d5
	add.w	0(a3,d5.w),d4
	bset.b	d6,0(a6,d4.w)
.empty
	lea	-$500(a4),a4			; next row of the table = n-1
	lea	-$500(a2),a2
	dbf	d7,.dot
	swap	d7
	dbf	d7,.line
	bra.w	.loop

AddAngles:
	lea	AngleX(pc),a0
	lea	TurnX(pc),a1
	move.w	#$7fe,d1
	move.w	(a1)+,d0
	add.w	d0,(a0)
	and.w	d1,(a0)+
	move.w	(a1)+,d0
	add.w	d0,(a0)
	and.w	d1,(a0)+
	move.w	(a1),d0
	add.w	d0,(a0)
	and.w	d1,(a0)
	rts
StrayRts:					; an extra RTS
	dc.w	$0000,$0000,$4e75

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
	dc.w	6392,6195,5997,5799,5602,5403,5205,5006
	dc.w	4807,4609,4409,4210,4011,3811,3611,3411
	dc.w	3211,3011,2811,2611,2410,2209,2009,1808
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
	dc.w	-18205,-18038,-17869,-17701,-17531,-17361,-17190,-17019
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

*----------------------------------------------------------------------------
* A note for whoever looks at this file with a monitor. The demo never shows it.
*----------------------------------------------------------------------------
Contact:
	dc.b	$1b
.text
	dc.b	"cContact SLAMMER of REDNEX on this addy:",$0d
	dc.b	"Carsten S",$f8
	dc.b	"rensen,",$0d
	dc.b	"Charlotteparken 5,",$0d
	dc.b	"DK-8700  Horsens,",$0d
	dc.b	"Denmark",$0d,$0d
	dc.b	"Coders are more than welcome!",$0d,$0d
	dc.b	"C"
AngleX:
	dc.w	0
AngleY:
	dc.w	0
AngleZ:
	dc.w	0
TurnX:
	dc.w	0
TurnY:
	dc.w	0
TurnZ:
	dc.w	0
Corners:
	dc.w	-600,-600,0
	dc.w	-600,600,0
	dc.w	600,600,0
	dc.w	600,-600,0
	dc.w	-10000,-10000,-10000
Sheet:
	dc.w	1,0,2,3
	dc.w	-10000,-10000,-10000
Projected:
	ds.w	16
Copper:
	dc.w	COLOR17
TextPal:
	dc.w	$0fff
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
	dc.w	SPR0PTH,Sprites>>16,SPR0PTL,Sprites&$ffff
	dc.w	SPR1PTH,$0006
	dc.w	SPR1PTL,$cbd0
	dc.w	SPR2PTH
SprPtrs:
	dc.w	$0006
	dc.w	SPR2PTL,$cd58
	dc.w	SPR3PTH,$0006
	dc.w	SPR3PTL,$cee0
	dc.w	SPR4PTH,$0006
	dc.w	SPR4PTL,$d068
	dc.w	SPR5PTH,$0006
	dc.w	SPR5PTL,$d1f0
	dc.w	SPR6PTH,$0006
	dc.w	SPR6PTL,$d378
	dc.w	SPR7PTH,$0006
	dc.w	SPR7PTL,$d500
	dc.w	DIWSTRT,$2c81
	dc.w	DIWSTOP,$2cd1
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	$1011,$fffe			; wait line 16
BplPtrs:
	dc.w	BPL1PTH,$0000
	dc.w	BPL1PTL,$0000
	dc.w	BPL2PTH,$0000
	dc.w	BPL2PTL,$0000
	dc.w	BPL1MOD,$0000
	dc.w	BPL2MOD,$0000
	dc.w	BPLCON0,$1200			; 1 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
	dc.w	COLOR00,$0103
	dc.w	COLOR01
DotCol:
	dc.w	$0da5

*----------------------------------------------------------------------------
* The copper starts a blit in line 240 to clear the screen, just when it is no
* longer shown. That needs the danger bit in COPCON.
*----------------------------------------------------------------------------
ClearBlit:
	dc.w	$f011,$fffe			; wait line 240
ClearPtr:
	dc.w	BLTDPTH,$0000
	dc.w	BLTDPTL,$0000
	dc.w	BLTDMOD,$0000
	dc.w	BLTCON1,$0000
	dc.w	BLTCON0,$0100			; channels D, D=0 (clear)
	dc.w	BLTSIZE,$4014			; 256 lines x 20 words
	dc.w	$ffff,$fffe			; end of list
DrawScreen:
	dc.l	$0006d688
