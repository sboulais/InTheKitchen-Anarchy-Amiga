*----------------------------------------------------------------------------
* ScratchIt.s - Scratch it
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
Disc		equ	$6f1a6		; 112x104, one bitplane: the disc is put together here
Screen1		equ	$6f756		; 320x256, one bitplane
Screen2		equ	$71f56
Scroll		equ	$74756		; 368x31, 2 bitplanes, interleaved

	org	$60000


*----------------------------------------------------------------------------
* Matilde on a turntable. The disc is made of twelve rings, and every ring
* shows the picture of a different moment: the centre is where the disc is
* now, the next ring where it was one frame ago, and the outer one is twelve
* frames late. Scratch it, and she gets twisted.
*
* There are 24 pictures for 180 degrees. For the other half the blitter reads
* them backwards (upside down) with a negative modulo.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	VEC_LEVEL3.w,OldIrq
	move.l	#PartIrq,VEC_LEVEL3.w
	bra.s	Return
OldIrq:
	dc.l	0

Return:
	rts

Init:
	lea	Disc,a0
	moveq	#0,d1
	move.w	#$1835,d0			; everything behind the program
.loop
	move.l	d1,(a0)+
	dbf	d0,.loop
; Two bad spots in the second row of pictures - easier to clear them here
; than to load the paint program again.
	lea	Discs+104*84,a0
	clr.l	6(a0)				; ...
	clr.l	$14(a0)
	rts
PartTime:
	dc.w	$0384

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	#$8400,CUSTOM+DMACON		; blitter nasty
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	bsr.w	SwapScreens
	bsr.w	ClearDisc
	bsr.w	Director
	bsr.w	DrawDisc
	bsr.w	Scroller
	bsr.w	FadeOut
	trap	#1				; music
	subq.w	#1,PartTime
	tst.w	PartTime
	bne.s	.skip
	move.w	#-1,PartDone
	move.w	#$400,CUSTOM+DMACON		; be nice again
.skip
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte
ScrollPos:
	dc.w	0
LetterWidth:
	dc.w	0

*============================================================================
* The scroller at the bottom. 4 dots per frame, the letters are proportional.
*============================================================================
Scroller:
	lea	CUSTOM,a6
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop
	move.l	#Scroll+62*46-2,BLTAPT(a6)
	move.l	#Scroll+62*46-2,BLTDPT(a6)
	move.l	#$49f00002,BLTCON0(a6)		; shift 4 to the left
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#0,BLTAMOD(a6)
	move.w	#$f97,BLTSIZE(a6)		; 62 lines x 23 words
	addi.w	#4,ScrollPos			; has the last letter moved in?
	move.w	ScrollPos(pc),d0
	cmp.w	LetterWidth(pc),d0
	bge.s	.next
	rts
.next
	clr.w	ScrollPos
	lea	ScrollText(pc),a0
	add.w	TextPos(pc),a0
	moveq	#0,d0
	move.w	#12,LetterWidth			; most letters are 12 dots wide
	move.b	(a0),d0
	bne.s	.notEnd
	clr.w	TextPos
	bra.s	.next				; end of text, start again
.notEnd
	cmpi.b	#77,d0				; M and W: 16 dots
	bne.s	.notM
	move.w	#16,LetterWidth
.notM
	cmpi.b	#87,d0
	bne.s	.notW
	move.w	#16,LetterWidth
.notW
	cmpi.b	#73,d0				; I: 8 dots
	bne.s	.print
	move.w	#8,LetterWidth
.print
	subi.b	#32,d0
	lea	CharMap(pc),a0
	move.b	0(a0,d0.w),d0
	divu.w	#20,d0				; 20 letters per row
	move.w	d0,d1
	mulu.w	#$a00,d1			; 32 lines x 2 bitplanes x 40 bytes
	swap	d0
	add.w	d0,d0
	add.w	d0,d1
	lea	Font,a0
	add.w	d1,a0
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop2
	move.l	a0,BLTAPT(a6)
	move.l	#Scroll+44,BLTDPT(a6)
	move.l	#$9f00000,BLTCON0(a6)		; channels AD, D=A
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#$26002c,BLTAMOD(a6)
	move.w	#$f81,BLTSIZE(a6)		; (31 lines x 2 bitplanes) x 1 word
	addq.w	#1,TextPos
	rts
TextPos:
	dc.w	0
ScrollText:
	dc.b	"HMMMM.... WHY DO I DO THIS? TRIX SAYS... QUI, SUM ANARCH"
	dc.b	"Y NEWS.  SUNJOHN ACTUALLY LEFT ANARCHY, BUT AFTER A FEW "
	dc.b	"WEEKS HE REJOINED, AND CHANGED HIS HANDLE FROM SUNJOHN I"
	dc.b	"NTO HANNIBAL! - A LAMER FROM GERMANY CALLED MAEC HAS NEV"
	dc.b	"ER BEEN A MEMBER OF ANARCHY LIKE HE CLAIMED TO BE! TIME "
	dc.b	"TO MOVE ON....            ",$00
CharMap:
	dc.b	$20,$1f,$20,$20,$20,$20,$20,$1d,$20,$20,$20,$20,$1c,$20,$1e,$20
	dc.b	$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$20,$1b
	dc.b	$20,$00,$01,$02,$03,$04,$05,$06,$07,$08,$09,$0a,$0b,$0c,$0e,$0f
	dc.b	$10,$11,$12,$13,$14,$15,$16,$17,$18,$19,$1a,$20,$20,$20,$20,$20
	dc.b	$00
State:
	dc.w	0
StateWait:
	dc.w	0
StateCnt:
	dc.w	0

*============================================================================
* THE SCRIPT
*============================================================================
Director:
	move.w	StateWait(pc),d0
	beq.s	.skip
	subq.w	#1,StateWait
	rts
.skip
	move.w	State(pc),d0
	beq.s	StArrive
	subq.w	#1,d0
	beq.s	StTurn
	subq.w	#1,d0
	beq.s	StForward
	subq.w	#1,d0
	beq.w	StTwist
	subq.w	#1,d0
	beq.w	StForward
	subq.w	#1,d0
	beq.w	StScratch
	subq.w	#1,d0
	beq.w	StFly
	rts

StArrive:
	subq.w	#1,DiscPos			; 0: roll in from the right side
	bge.s	.skip
	addi.w	#48,DiscPos
.skip
	subq.w	#2,PosX
	cmpi.w	#108,PosX
	bne.s	.rts
	addq.w	#1,State
.rts
	rts

StTurn:
	subq.w	#1,DiscPos			; 1: go on until Matilde stands upright
	bge.s	.skip
	addi.w	#48,DiscPos
.skip
	cmpi.w	#36,DiscPos
	bne.s	.rts2
	addq.w	#1,State
	move.w	#50,StateWait			; have a break
	move.w	#50,StateCnt
.rts2
	rts

StForward:
	addq.w	#1,DiscPos			; 2 and 4: play the record for 50 frames
	cmpi.w	#48,DiscPos
	blt.s	.skip
	subi.w	#48,DiscPos
.skip
	subq.w	#1,StateCnt
	bne.s	.rts3
	addq.w	#1,State
.rts3
	rts

StTwist:
	addq.w	#1,DiscPos			; 3: every frame one more ring comes too late
	cmpi.w	#48,DiscPos
	blt.s	.skip
	subi.w	#48,DiscPos
.skip
	addq.w	#1,Delay
	cmpi.w	#12,Delay
	bne.s	.rts4
	addq.w	#1,State
	move.w	#50,StateCnt
.rts4
	rts

StScratch:
	lea	ScratchTab(pc),a0		; 5: the first scratches
	add.w	ScratchPos(pc),a0
	move.w	(a0),DiscPos
.mod48
	cmpi.w	#48,DiscPos
	blt.s	.skip
	subi.w	#48,DiscPos
	bra.s	.mod48
.skip
	addq.w	#2,ScratchPos
	cmpi.w	#400,ScratchPos
	bne.s	.rts5
	addq.w	#1,State
	move.w	#1,Wobble
.rts5
	rts

StFly:
	lea	PathY(pc),a0			; 6: and now with everything on
	add.w	-2(a0),a0
	move.w	(a0),PosY
	lea	PathX(pc),a0
	add.w	-2(a0),a0
	move.w	(a0),PosX
	addi.w	#2,PathXPos
	addi.w	#2,PathYPos
	andi.w	#$ff,PathXPos
	cmpi.w	#200,PathYPos
	bne.s	.skip
	clr.w	PathYPos
.skip
	lea	ScratchTab(pc),a0
	add.w	ScratchPos(pc),a0
	move.w	(a0),DiscPos
.mod48b
	cmpi.w	#48,DiscPos
	blt.s	.skip2
	subi.w	#48,DiscPos
	bra.s	.mod48b
.skip2
	addq.w	#2,ScratchPos
	cmpi.w	#800,ScratchPos
	bne.s	.rts6
	clr.w	ScratchPos
.rts6
	rts
PathYPos:
	dc.w	0
PathY:
	dc.w	50,52,55,57,59,61,64,65,67,69
	dc.w	71,72,74,75,76,77,78,79,79,80
	dc.w	80,80,80,80,79,79,78,77,76,75
	dc.w	74,72,71,69,67,65,64,61,59,57
	dc.w	55,52,50,47,45,43,40,37,35,33
	dc.w	30,28,25,23,21,19,16,15,13,11
	dc.w	9,8,6,5,4,3,2,1,1,0
	dc.w	0,0,0,0,1,1,2,3,4,5
	dc.w	6,8,9,11,13,15,16,19,21,23
	dc.w	25,28,30,33,35,37,40,43,45,47
PathXPos:
	dc.w	0
PathX:
	dc.w	109,114,119,124,129,134,138,143
	dc.w	148,152,157,161,165,169,173,177
	dc.w	180,184,187,190,192,195,197,199
	dc.w	201,203,204,205,206,207,207,207
	dc.w	207,207,206,205,204,203,201,199
	dc.w	197,195,192,190,187,184,180,177
	dc.w	173,169,165,161,157,152,148,143
	dc.w	138,134,129,124,119,114,109,104
	dc.w	98,93,88,83,78,73,69,64
	dc.w	59,55,50,46,42,38,34,30
	dc.w	27,23,20,17,15,12,10,8
	dc.w	6,4,3,2,1,0,0,0
	dc.w	0,0,1,2,3,4,6,8
	dc.w	10,12,15,17,20,23,27,30
	dc.w	34,38,42,46,50,55,59,64
	dc.w	69,73,78,83,88,93,98,104
ScratchPos:
	dc.w	0
ScratchTab:					; 400 positions of the disc
	dc.w	$0003,$0003,$0002,$0002,$0002,$0001,$0001,$0001,$0001,$0001
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0001,$0001,$0001,$0001,$0001,$0002,$0002
	dc.w	$0002,$0003,$0003,$0003,$0004,$0004,$0005,$0005,$0006,$0006
	dc.w	$0007,$0007,$0008,$0008,$0009,$000a,$000a,$000b,$000c,$000d
	dc.w	$000d,$000e,$000f,$0010,$0011,$0011,$0012,$0013,$0014,$0015
	dc.w	$0016,$0017,$0018,$0019,$001a,$001b,$001c,$001d,$001e,$001f
	dc.w	$0020,$0021,$0023,$0024,$0025,$0026,$0027,$0029,$002a,$002b
	dc.w	$002c,$002e,$002f,$0030,$0031,$0033,$0034,$0035,$0037,$0038
	dc.w	$003a,$003b,$003c,$003e,$003f,$0041,$0042,$0043,$0045,$0046
	dc.w	$0048,$0049,$004b,$004c,$004e,$004f,$0051,$0052,$0054,$0055
	dc.w	$0057,$0058,$005a,$005b,$005d,$005e,$0060,$0061,$0062,$0064
	dc.w	$0065,$0067,$0068,$006a,$006b,$006d,$006e,$0070,$0071,$0073
	dc.w	$0074,$0076,$0077,$0079,$007a,$007c,$007d,$007e,$0080,$0081
	dc.w	$0083,$0084,$0085,$0087,$0088,$008a,$008b,$008c,$008e,$008f
	dc.w	$0090,$0091,$0093,$0094,$0095,$0096,$0098,$0099,$009a,$009b
	dc.w	$009c,$009e,$009f,$00a0,$00a1,$00a2,$00a3,$00a4,$00a5,$00a6
	dc.w	$00a7,$00a8,$00a9,$00aa,$00ab,$00ac,$00ad,$00ae,$00ae,$00af
	dc.w	$00b0,$00b1,$00b2,$00b2,$00b3,$00b4,$00b5,$00b5,$00b6,$00b7
	dc.w	$00b7,$00b8,$00b8,$00b9,$00b9,$00ba,$00ba,$00bb,$00bb,$00bc
	dc.w	$00bc,$00bc,$00bd,$00bd,$00bd,$00be,$00be,$00be,$00be,$00be
	dc.w	$00bf,$00bf,$00bf,$00bf,$00bf,$00bf,$00bf,$00bf,$00bf,$00bf
	dc.w	$00bf,$00bf,$00bf,$00be,$00be,$00be,$00be,$00be,$00bd,$00bd
	dc.w	$00bd,$00bc,$00bc,$00bc,$00bb,$00bb,$00ba,$00ba,$00b9,$00b9
	dc.w	$00b8,$00b8,$00b7,$00b7,$00b6,$00b5,$00b5,$00b4,$00b3,$00b2
	dc.w	$00b2,$00b1,$00b0,$00af,$00ae,$00ae,$00ad,$00ac,$00ab,$00aa
	dc.w	$00a9,$00a8,$00a7,$00a6,$00a5,$00a4,$00a3,$00a2,$00a1,$00a0
	dc.w	$009f,$009e,$009c,$009b,$009a,$0099,$0098,$0096,$0095,$0094
	dc.w	$0093,$0091,$0090,$008f,$008e,$008c,$008b,$008a,$0088,$0087
	dc.w	$0085,$0084,$0083,$0081,$0080,$007e,$007d,$007c,$007a,$0079
	dc.w	$0077,$0076,$0074,$0073,$0071,$0070,$006e,$006d,$006b,$006a
	dc.w	$0068,$0067,$0065,$0064,$0062,$0061,$0060,$005e,$005d,$005b
	dc.w	$005a,$0058,$0057,$0055,$0054,$0052,$0051,$004f,$004e,$004c
	dc.w	$004b,$0049,$0048,$0046,$0045,$0043,$0042,$0041,$003f,$003e
	dc.w	$003c,$003b,$003a,$0038,$0037,$0035,$0034,$0033,$0031,$0030
	dc.w	$002f,$002e,$002c,$002b,$002a,$0029,$0027,$0026,$0025,$0024
	dc.w	$0023,$0021,$0020,$001f,$001e,$001d,$001c,$001b,$001a,$0019
	dc.w	$0018,$0017,$0016,$0015,$0014,$0013,$0012,$0011,$0011,$0010
	dc.w	$000f,$000e,$000d,$000d,$000c,$000b,$000a,$000a,$0009,$0008
	dc.w	$0008,$0007,$0007,$0006,$0006,$0005,$0005,$0004,$0004,$0003
PosX:
	dc.w	$00d0
PosY:
	dc.w	$0032
DiscPos:					; 0-47, 7.5 degrees each
	dc.w	0
History:					; the last 12 values of DiscPos
	ds.w	12
Delay:						; number of different rings, 1-12
	dc.w	$0001

*----------------------------------------------------------------------------
* Put the disc together from its 12 rings and copy it to the screen.
*----------------------------------------------------------------------------
DrawDisc:
	lea	History(pc),a2
	lea	$18(a2),a1
	lea	-2(a1),a0
	moveq	#11,d7				; move the history one step
	bra.s	.skip
.loop
	move.w	-(a0),-(a1)
.skip
	dbf	d7,.loop
	move.w	DiscPos(pc),(a0)
	move.l	a0,a5
	moveq	#1,d6
	moveq	#11,d7				; ring 11 is the one in the middle
.ring
	move.w	(a5),d0
	bsr.w	GetPicture			; -> a0, d1 = picture, modulo
	move.w	d7,d0
	bsr.w	GetMask				; -> a2 = mask of the ring
	lea	CUSTOM,a6
.loop2
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop2
	move.l	a0,BLTAPT(a6)
	move.l	a2,BLTBPT(a6)
	move.l	#Disc,BLTCPT(a6)
	move.l	#Disc,BLTDPT(a6)
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#$fea0000,BLTCON0(a6)		; D = (picture AND mask) OR disc
	move.w	d1,BLTAMOD(a6)
	move.w	#$46,BLTBMOD(a6)
	move.w	#0,BLTCMOD(a6)
	move.w	#0,BLTDMOD(a6)
	move.w	#$1a07,BLTSIZE(a6)		; 104 lines x 7 words
	cmp.w	Delay(pc),d6			; one frame older for the next ring?
	beq.s	.same
	addq.w	#1,d6
	addq.w	#2,a5
.same
	dbf	d7,.ring
	move.w	PosX(pc),d0
	move.w	d0,d2
	lsr.w	#4,d0
	add.w	d0,d0
	move.w	PosY(pc),d1
	mulu.w	#40,d1
	add.w	d0,d1
	move.l	DrawScreen(pc),a0
	add.w	d1,a0
	andi.w	#$f,d2				; x AND 15 = shift
	ror.w	#4,d2
	ori.w	#$9f0,d2
	swap	d2
	clr.w	d2
	move.l	#Disc,BLTAPT(a6)
	move.l	a0,BLTDPT(a6)
	move.l	#$ffff0000,BLTAFWM(a6)		; the extra word is only for the shift
	move.l	d2,BLTCON0(a6)
	move.w	#$fffe,BLTAMOD(a6)		; 14 bytes per line, but read 16
	move.w	#$18,BLTDMOD(a6)
	move.w	#$1a08,BLTSIZE(a6)		; 104 lines x 8 words
; the wobble moves on: 11 steps per frame (the 12 rings make 12 steps)
	tst.w	Wobble
	beq.s	.rts
	subi.w	#22,WobblePos
	bge.s	.rts
	addi.w	#126,WobblePos
.rts
	rts

*----------------------------------------------------------------------------
* d0 = position of the disc.  Returns a0 = picture, d1 = modulo.
*----------------------------------------------------------------------------
GetPicture:
	moveq	#70,d1
	cmpi.w	#24,d0				; more than 180 degrees?
	blt.s	.first
	moveq	#-98,d1				; yes: upside down, two lines back after each line
	subi.w	#24,d0
	neg.w	d0
	addi.w	#23,d0
.first
	ext.l	d0
	divu.w	#6,d0				; 6 pictures of 14 bytes per row
	move.w	d0,d2
	swap	d0
	mulu.w	#$2220,d2			; 104 lines x 84 bytes
	mulu.w	#14,d0
	add.l	d2,d0
	tst.w	d1
	bgt.s	.skip
	addi.l	#$21cc,d0			; begin with the last line
.skip
	lea	Discs(pc),a0
	add.l	d0,a0
	tst.w	Wobble				; wobble on?
	beq.w	.end
	lea	WobbleTab(pc),a4
	add.w	WobblePos(pc),a4
	add.w	(a4),a0				; a few lines up or down
	addq.w	#2,WobblePos
	cmpi.w	#126,WobblePos
	bne.s	.end
	clr.w	WobblePos
.end
	rts
Wobble:
	dc.w	0
WobblePos:
	dc.w	0
WobbleTab:					; lines * 84
	dc.w	$01a4,$01f8,$024c,$02a0,$02f4,$0348,$039c
	dc.w	$03f0,$03f0,$0444,$0498,$0498,$0498,$04ec
	dc.w	$04ec,$04ec,$04ec,$04ec,$04ec,$0498,$0498
	dc.w	$0498,$0444,$03f0,$03f0,$039c,$0348,$02f4
	dc.w	$02a0,$024c,$01f8,$01a4,$01a4,$0150,$00fc
	dc.w	$00a8,$0054,$0000,$ffac,$ff58,$ff58,$ff04
	dc.w	$feb0,$feb0,$feb0,$fe5c,$fe5c,$fe5c,$fe5c
	dc.w	$fe5c,$fe5c,$feb0,$feb0,$feb0,$ff04,$ff58
	dc.w	$ff58,$ffac,$0000,$0054,$00a8,$00fc,$0150

*----------------------------------------------------------------------------
* d0 = number of the ring.  Returns a2 = mask.
*----------------------------------------------------------------------------
GetMask:
	ext.l	d0
	divu.w	#6,d0
	move.w	d0,d2
	swap	d0
	mulu.w	#$2220,d2
	mulu.w	#14,d0
	add.l	d2,d0
	lea	Rings,a2
	add.l	d0,a2
	rts
LastX:
	dc.w	0
LastY:
	dc.w	0
OldX:
	dc.w	0
OldY:
	dc.w	0

*----------------------------------------------------------------------------
* Clear the disc on the screen (where it was two frames ago) and the buffer.
*----------------------------------------------------------------------------
ClearDisc:
	move.w	OldX(pc),d0
	lsr.w	#4,d0
	add.w	d0,d0
	move.w	OldY(pc),d1
	mulu.w	#40,d1
	add.w	d0,d1
	move.l	DrawScreen(pc),a0
	add.w	d1,a0
	move.l	LastX(pc),OldX			; this one is for the next frame ...
	move.l	PosX(pc),LastX			; ... and that one for the one after next
	lea	CUSTOM,a6
	move.l	a0,BLTDPT(a6)
	move.w	#$18,BLTDMOD(a6)
	move.l	#$1000000,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$1a08,BLTSIZE(a6)		; 104 lines x 8 words
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.s	.loop
	move.l	#Disc,BLTDPT(a6)
	move.w	#0,BLTDMOD(a6)
	move.l	#$1000000,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$1a07,BLTSIZE(a6)		; 104 lines x 7 words
	rts

FadeOut:
	cmpi.w	#20,PartTime
	bgt.s	FadeRts
	lea	ScrollPal(pc),a0
	moveq	#2,d7
.loop
	move.w	(a0),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
	move.w	DiscCol(pc),d0
	move.w	#$103,d1
	bsr.w	FadeColour
	move.w	d0,DiscCol

FadeRts:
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
DrawScreen:
	dc.l	$0006f756

SwapScreens:
	move.l	DrawScreen(pc),d0
	lea	BplPtrs(pc),a0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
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
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	COLOR00,$0103
	dc.w	COLOR01
DiscCol:
	dc.w	$0681
	dc.w	$1001,$fffe			; wait line 16
BplPtrs:
	dc.w	BPL1PTH,PartInit>>16,BPL1PTL,PartInit&$ffff
	dc.w	BPL1MOD,$0000
	dc.w	BPL2MOD,$0000
	dc.w	BPLCON0,$1200			; 1 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
	dc.w	$fa11,$fffe			; wait line 250
	dc.w	BPLCON0,$0200			; 0 bitplanes
	dc.w	COLOR01
ScrollPal:
	dc.w	$0b9b
	dc.w	COLOR02,$0edf
	dc.w	COLOR03,$0848
	dc.w	BPL1PTH,Scroll>>16,BPL1PTL,Scroll&$ffff
	dc.w	BPL2PTH,$0007
	dc.w	BPL2PTL,$4784
	dc.w	DDFSTRT,$0030
	dc.w	DDFSTOP,$00d8
	dc.w	BPL1MOD,$0030
	dc.w	BPL2MOD,$0030
	dc.w	$fb11,$fffe			; wait line 251
	dc.w	BPLCON0,$2200			; 2 bitplanes
	dc.w	$ffe1,$fffe			; wait line 255
	dc.w	$1a11,$fffe			; wait line 26
	dc.w	BPLCON0,$0200			; 0 bitplanes
	dc.w	$ffff,$fffe			; end of list
CopPad:
	ds.w	420

*----------------------------------------------------------------------------
* 24 pictures of 112x104 dots, 6 in a row, one bitplane
*----------------------------------------------------------------------------
Discs:
	incbin	"data/ScratchDisc.raw"		; 34944 bytes
Rings:						; 12 rings, the same way
	incbin	"data/ScratchRings.raw"		; 17472 bytes

*----------------------------------------------------------------------------
* The palette, right in front of the font. Somebody saved it with the picture.
*----------------------------------------------------------------------------
FontPal:
	dc.w	$0000,$0b9b,$0edf,$0848
Font:						; 16x31 (+1), 2 bitplanes, 20 in a row
	incbin	"data/ScratchIt.font.raw"	; 5040 bytes
