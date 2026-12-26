*----------------------------------------------------------------------------
* FunkyGed.s - Funky Ged
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
CopLines	equ	$4bbf0		; 255 lines, 28 bytes each
CopEnd		equ	$4d7d8
LineTab		equ	$4d7ec		; n * 44
StripeTab	equ	$4f7ec		; n / 16

	org	$40000


*----------------------------------------------------------------------------
* "Ged" is Danish for goat. One picture on two bitplanes, and a copper list
* with new modulos for every line: with the modulo you can choose freely which
* line of the picture comes next. Two sine waves per bitplane decide, one
* bitplane against the other. The colours are changed all the time too, so
* you see stripes that are stretched like the picture.
*
* Everything is done by the copper list - not a single dot is drawn.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,VEC_LEVEL3.w
	rts

Init:
	lea	LineTab,a0
	moveq	#0,d0
	move.w	#$7ff,d1
.lines
	move.l	d0,(a0)+
	addi.l	#44,d0
	dbf	d1,.lines
; The copper list: wait, 2 modulos, 4 colours. Only the values are missing.
	move.w	#254,d7
	move.w	#$2c01,d6
	lea	CopLines,a6
.copper
	move.w	d6,(a6)+
	move.w	#-2,(a6)+
	move.w	#$108,(a6)+
	addq.w	#2,a6
	move.w	#$10a,(a6)+
	addq.w	#2,a6
	move.w	#$180,(a6)+
	addq.w	#2,a6
	move.w	#$182,(a6)+
	addq.w	#2,a6
	move.w	#$184,(a6)+
	addq.w	#2,a6
	move.w	#390,(a6)+
	addq.w	#2,a6
	addi.w	#$100,d6
	bcc.w	.next
	move.l	#$ffe1fffe,(a6)+		; below line 255
.next
	dbf	d7,.copper
	lea	StripeTab,a0
	move.w	#$3ff,d0
	moveq	#0,d1
.stripes
	move.w	d1,d2
	lsr.w	#4,d2
	move.w	d2,(a0)+
	addq.w	#1,d1
	dbf	d0,.stripes
	lea	CopEnd,a0			; the end of the list: everything dark
	move.l	#$1800103,(a0)+
	move.l	#$1820103,(a0)+
	move.l	#$1840103,(a0)+
	move.l	#$1860103,(a0)+
	move.l	#-2,(a0)+
	rts
PartTime:
	dc.w	$01c2

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	bsr.w	Director
	bsr.w	WavePlane1
	bsr.w	WavePlane2
	trap	#1
	subq.w	#1,PartTime
	bne.w	.skip
	move.w	#1,PartDone.w
.skip
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte
State:
	dc.w	0
StateWait:
	dc.w	$0060

Director:
	move.w	StateWait(pc),d0
	beq.w	.go
	subq.w	#1,StateWait
	rts
.go
	move.w	State(pc),d0
	beq.s	StFlat
	subq.w	#1,d0
	beq.s	StWild
	rts

StFlat:
	lea	Speeds1(pc),a0			; 0: from one line to the full picture
	addi.w	#32,(a0)+
	addi.w	#32,(a0)+
	addi.w	#32,(a0)+
	addi.w	#32,(a0)
	cmpi.w	#$100,(a0)
	bne.w	.rts
	addq.w	#1,State
	move.w	#10,StateWait
.rts
	rts

StWild:
	lea	Speeds1(pc),a0			; 1: back, and then a lot of waves on the screen
	subi.w	#32,(a0)+
	subi.w	#32,(a0)+
	subi.w	#32,(a0)+
	subi.w	#32,(a0)
	bne.w	.rts2
	addq.w	#1,State
	move.w	#48,StateWait
	lea	Speeds1(pc),a0
	move.w	#2,(a0)+
	move.w	#2,(a0)+
	move.w	#2,(a0)+
	move.w	#2,(a0)
.rts2
	rts

*----------------------------------------------------------------------------
* How far to go on in the sine table from one line to the next
*----------------------------------------------------------------------------
Speeds1:
	dc.w	0
Speeds1b:
	dc.w	0
Speeds2:
	dc.w	0
Speeds2b:
	dc.w	0

*----------------------------------------------------------------------------
* Bitplane 1, colours 0 and 1
*----------------------------------------------------------------------------
WavePlane1:
	lea	StripeTab,a2
	lea	Speeds1(pc),a5
	lea	LineTab,a3
	move.w	#74,d5				; first colour
	lea	Waves(pc),a0
	move.w	Wave1a(pc),d0
	move.l	a0,a1
	move.w	Wave1b(pc),d7
; which line of the picture is the first one?
	moveq	#0,d1
	move.w	0(a0,d0.w),d1
	add.w	0(a1,d7.w),d1
	lsr.w	#1,d1
	add.w	(a5),d0
	andi.w	#$7ff,d0
	add.w	2(a5),d7
	andi.w	#$7ff,d7
	add.w	d1,d1
	move.w	0(a2,d1.w),d3
	add.w	d1,d1
	move.l	0(a3,d1.w),d1			; line * 44
	move.l	d1,d2
	addi.l	#Picture,d1			; bitplane pointer
	lea	BplPtr1,a2
	move.w	d1,6(a2)
	swap	d1
	move.w	d1,2(a2)
	moveq	#44,d6
	lea	CopLines+6,a6			; first line, value of BPL1MOD
	moveq	#1,d4
	swap	d7
	move.w	#254,d7
	lea	StripeTab,a2
.line
	swap	d7
	move.w	0(a0,d0.w),d1
	add.w	0(a1,d7.w),d1
	add.w	(a5),d0
	andi.w	#$7ff,d0
	add.w	2(a5),d7
	andi.w	#$7ff,d7
	andi.b	#$fe,d1				; an even number
	move.w	0(a2,d1.w),d3			; length of a stripe
	add.w	d1,d1
	move.l	0(a3,d1.w),d1			; line of the picture ...
	move.l	d1,a4
	sub.l	d2,d1				; ... minus the last one ...
	move.l	a4,d2
	subi.w	#44,d1				; ... minus 44 bytes that have been displayed
	move.w	d1,(a6)
	move.w	d5,14-6(a6)
	not.w	d5
	move.w	d5,18-6(a6)
	not.w	d5
	add.w	#28,a6
	cmp.w	d4,d3				; end of the stripe? Another colour
	bgt.w	.same
	eori.w	#$a03,d5
	moveq	#0,d4
.same
	addq.b	#1,d6
	bcc.s	.next
	addq.w	#4,a6				; line 256: jump over the $ffe1 wait
.next
	addq.w	#1,d4
	swap	d7
	dbf	d7,.line
	addi.w	#10,Wave1a
	andi.w	#$7ff,Wave1a
	subi.w	#16,Wave1b
	andi.w	#$7ff,Wave1b
	rts

*----------------------------------------------------------------------------
* Bitplane 2, colours 2 and 3, the other way round
*----------------------------------------------------------------------------
WavePlane2:
	lea	StripeTab,a2
	lea	Speeds2(pc),a5
	lea	LineTab,a3
	move.w	#$4a0,d5
	lea	Waves(pc),a0
	move.w	Wave2a(pc),d0
	move.l	a0,a1
	move.w	Wave2b(pc),d7
	moveq	#0,d1
	move.w	0(a0,d0.w),d1
	add.w	0(a1,d7.w),d1
	lsr.w	#1,d1
	sub.w	(a5),d0
	andi.w	#$7ff,d0
	sub.w	2(a5),d7
	andi.w	#$7ff,d7
	add.w	d1,d1
	move.w	0(a2,d1.w),d3
	add.w	d1,d1
	move.l	0(a3,d1.w),d1
	move.l	d1,d2
	addi.l	#Picture,d1
	lea	BplPtr2,a2			; bitplane pointer
	move.w	d1,6(a2)
	swap	d1
	move.w	d1,2(a2)
	moveq	#44,d6
	lea	CopLines+10,a6
	moveq	#1,d4
	swap	d7
	move.w	#254,d7
	lea	StripeTab,a2
.line2
	swap	d7
	move.w	0(a0,d0.w),d1
	add.w	0(a1,d7.w),d1
	sub.w	(a5),d0
	andi.w	#$7ff,d0
	sub.w	2(a5),d7
	andi.w	#$7ff,d7
	andi.b	#$fe,d1
	move.w	0(a2,d1.w),d3
	add.w	d1,d1
	move.l	0(a3,d1.w),d1
	move.l	d1,a4
	sub.l	d2,d1
	move.l	a4,d2
	subi.w	#44,d1
	move.w	d1,(a6)
	move.w	d5,22-10(a6)
	not.w	d5
	move.w	d5,26-10(a6)
	not.w	d5
	add.w	#28,a6
	cmp.w	d4,d3
	bgt.w	.same2
	eori.w	#$30a,d5
	moveq	#0,d4
.same2
	addq.b	#1,d6
	bcc.s	.next2
	addq.w	#4,a6
.next2
	addq.w	#1,d4
	swap	d7
	dbf	d7,.line2
	subi.w	#20,Wave2a
	andi.w	#$7ff,Wave2a
	addi.w	#40,Wave2b
	andi.w	#$7ff,Wave2b
	rts
Wave1a:
	dc.w	0
Wave1b:
	dc.w	0
Wave2a:
	dc.w	0
Wave2b:
	dc.w	0
Waves:						; 0-1023
	dc.w	$0200,$0203,$0206,$0209,$020c,$020f,$0212,$0215
	dc.w	$0219,$021c,$021f,$0222,$0225,$0228,$022b,$022f
	dc.w	$0232,$0235,$0238,$023b,$023e,$0241,$0244,$0247
	dc.w	$024b,$024e,$0251,$0254,$0257,$025a,$025d,$0260
	dc.w	$0263,$0266,$0269,$026d,$0270,$0273,$0276,$0279
	dc.w	$027c,$027f,$0282,$0285,$0288,$028b,$028e,$0291
	dc.w	$0294,$0297,$029a,$029d,$02a0,$02a3,$02a6,$02a9
	dc.w	$02ac,$02af,$02b2,$02b5,$02b8,$02bb,$02bd,$02c0
	dc.w	$02c3,$02c6,$02c9,$02cc,$02cf,$02d2,$02d5,$02d7
	dc.w	$02da,$02dd,$02e0,$02e3,$02e5,$02e8,$02eb,$02ee
	dc.w	$02f1,$02f3,$02f6,$02f9,$02fc,$02fe,$0301,$0304
	dc.w	$0306,$0309,$030c,$030e,$0311,$0314,$0316,$0319
	dc.w	$031c,$031e,$0321,$0323,$0326,$0329,$032b,$032e
	dc.w	$0330,$0333,$0335,$0338,$033a,$033d,$033f,$0342
	dc.w	$0344,$0346,$0349,$034b,$034e,$0350,$0352,$0355
	dc.w	$0357,$0359,$035c,$035e,$0360,$0362,$0365,$0367
	dc.w	$0369,$036b,$036e,$0370,$0372,$0374,$0376,$0378
	dc.w	$037a,$037d,$037f,$0381,$0383,$0385,$0387,$0389
	dc.w	$038b,$038d,$038f,$0391,$0393,$0395,$0397,$0398
	dc.w	$039a,$039c,$039e,$03a0,$03a2,$03a3,$03a5,$03a7
	dc.w	$03a9,$03ab,$03ac,$03ae,$03b0,$03b1,$03b3,$03b5
	dc.w	$03b6,$03b8,$03b9,$03bb,$03bd,$03be,$03c0,$03c1
	dc.w	$03c3,$03c4,$03c6,$03c7,$03c8,$03ca,$03cb,$03cd
	dc.w	$03ce,$03cf,$03d1,$03d2,$03d3,$03d4,$03d6,$03d7
	dc.w	$03d8,$03d9,$03da,$03dc,$03dd,$03de,$03df,$03e0
	dc.w	$03e1,$03e2,$03e3,$03e4,$03e5,$03e6,$03e7,$03e8
	dc.w	$03e9,$03ea,$03eb,$03ec,$03ec,$03ed,$03ee,$03ef
	dc.w	$03f0,$03f0,$03f1,$03f2,$03f3,$03f3,$03f4,$03f5
	dc.w	$03f5,$03f6,$03f6,$03f7,$03f7,$03f8,$03f9,$03f9
	dc.w	$03f9,$03fa,$03fa,$03fb,$03fb,$03fc,$03fc,$03fc
	dc.w	$03fd,$03fd,$03fd,$03fd,$03fe,$03fe,$03fe,$03fe
	dc.w	$03fe,$03ff,$03ff,$03ff,$03ff,$03ff,$03ff,$03ff
	dc.w	$03ff,$03ff,$03ff,$03ff,$03ff,$03ff,$03ff,$03ff
	dc.w	$03fe,$03fe,$03fe,$03fe,$03fe,$03fd,$03fd,$03fd
	dc.w	$03fd,$03fc,$03fc,$03fc,$03fb,$03fb,$03fa,$03fa
	dc.w	$03f9,$03f9,$03f9,$03f8,$03f7,$03f7,$03f6,$03f6
	dc.w	$03f5,$03f5,$03f4,$03f3,$03f3,$03f2,$03f1,$03f0
	dc.w	$03f0,$03ef,$03ee,$03ed,$03ec,$03ec,$03eb,$03ea
	dc.w	$03e9,$03e8,$03e7,$03e6,$03e5,$03e4,$03e3,$03e2
	dc.w	$03e1,$03e0,$03df,$03de,$03dd,$03dc,$03da,$03d9
	dc.w	$03d8,$03d7,$03d6,$03d4,$03d3,$03d2,$03d1,$03cf
	dc.w	$03ce,$03cd,$03cb,$03ca,$03c8,$03c7,$03c6,$03c4
	dc.w	$03c3,$03c1,$03c0,$03be,$03bd,$03bb,$03b9,$03b8
	dc.w	$03b6,$03b5,$03b3,$03b1,$03b0,$03ae,$03ac,$03ab
	dc.w	$03a9,$03a7,$03a5,$03a3,$03a2,$03a0,$039e,$039c
	dc.w	$039a,$0398,$0397,$0395,$0393,$0391,$038f,$038d
	dc.w	$038b,$0389,$0387,$0385,$0383,$0381,$037f,$037d
	dc.w	$037a,$0378,$0376,$0374,$0372,$0370,$036e,$036b
	dc.w	$0369,$0367,$0365,$0362,$0360,$035e,$035c,$0359
	dc.w	$0357,$0355,$0352,$0350,$034e,$034b,$0349,$0346
	dc.w	$0344,$0342,$033f,$033d,$033a,$0338,$0335,$0333
	dc.w	$0330,$032e,$032b,$0329,$0326,$0323,$0321,$031e
	dc.w	$031c,$0319,$0316,$0314,$0311,$030e,$030c,$0309
	dc.w	$0306,$0304,$0301,$02fe,$02fc,$02f9,$02f6,$02f3
	dc.w	$02f1,$02ee,$02eb,$02e8,$02e5,$02e3,$02e0,$02dd
	dc.w	$02da,$02d7,$02d5,$02d2,$02cf,$02cc,$02c9,$02c6
	dc.w	$02c3,$02c0,$02bd,$02bb,$02b8,$02b5,$02b2,$02af
	dc.w	$02ac,$02a9,$02a6,$02a3,$02a0,$029d,$029a,$0297
	dc.w	$0294,$0291,$028e,$028b,$0288,$0285,$0282,$027f
	dc.w	$027c,$0279,$0276,$0273,$0270,$026d,$0269,$0266
	dc.w	$0263,$0260,$025d,$025a,$0257,$0254,$0251,$024e
	dc.w	$024b,$0247,$0244,$0241,$023e,$023b,$0238,$0235
	dc.w	$0232,$022f,$022b,$0228,$0225,$0222,$021f,$021c
	dc.w	$0219,$0215,$0212,$020f,$020c,$0209,$0206,$0203
	dc.w	$0200,$01fc,$01f9,$01f6,$01f3,$01f0,$01ed,$01ea
	dc.w	$01e6,$01e3,$01e0,$01dd,$01da,$01d7,$01d4,$01d0
	dc.w	$01cd,$01ca,$01c7,$01c4,$01c1,$01be,$01bb,$01b8
	dc.w	$01b4,$01b1,$01ae,$01ab,$01a8,$01a5,$01a2,$019f
	dc.w	$019c,$0199,$0196,$0192,$018f,$018c,$0189,$0186
	dc.w	$0183,$0180,$017d,$017a,$0177,$0174,$0171,$016e
	dc.w	$016b,$0168,$0165,$0162,$015f,$015c,$0159,$0156
	dc.w	$0153,$0150,$014d,$014a,$0147,$0144,$0142,$013f
	dc.w	$013c,$0139,$0136,$0133,$0130,$012d,$012a,$0128
	dc.w	$0125,$0122,$011f,$011c,$011a,$0117,$0114,$0111
	dc.w	$010e,$010c,$0109,$0106,$0103,$0101,$00fe,$00fb
	dc.w	$00f9,$00f6,$00f3,$00f1,$00ee,$00eb,$00e9,$00e6
	dc.w	$00e3,$00e1,$00de,$00dc,$00d9,$00d6,$00d4,$00d1
	dc.w	$00cf,$00cc,$00ca,$00c7,$00c5,$00c2,$00c0,$00bd
	dc.w	$00bb,$00b9,$00b6,$00b4,$00b1,$00af,$00ad,$00aa
	dc.w	$00a8,$00a6,$00a3,$00a1,$009f,$009d,$009a,$0098
	dc.w	$0096,$0094,$0091,$008f,$008d,$008b,$0089,$0087
	dc.w	$0085,$0082,$0080,$007e,$007c,$007a,$0078,$0076
	dc.w	$0074,$0072,$0070,$006e,$006c,$006a,$0068,$0067
	dc.w	$0065,$0063,$0061,$005f,$005d,$005c,$005a,$0058
	dc.w	$0056,$0054,$0053,$0051,$004f,$004e,$004c,$004a
	dc.w	$0049,$0047,$0046,$0044,$0042,$0041,$003f,$003e
	dc.w	$003c,$003b,$0039,$0038,$0037,$0035,$0034,$0032
	dc.w	$0031,$0030,$002e,$002d,$002c,$002b,$0029,$0028
	dc.w	$0027,$0026,$0025,$0023,$0022,$0021,$0020,$001f
	dc.w	$001e,$001d,$001c,$001b,$001a,$0019,$0018,$0017
	dc.w	$0016,$0015,$0014,$0013,$0013,$0012,$0011,$0010
	dc.w	$000f,$000f,$000e,$000d,$000c,$000c,$000b,$000a
	dc.w	$000a,$0009,$0009,$0008,$0008,$0007,$0006,$0006
	dc.w	$0006,$0005,$0005,$0004,$0004,$0003,$0003,$0003
	dc.w	$0002,$0002,$0002,$0002,$0001,$0001,$0001,$0001
	dc.w	$0001,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0001,$0001,$0001,$0001,$0001,$0002,$0002,$0002
	dc.w	$0002,$0003,$0003,$0003,$0004,$0004,$0005,$0005
	dc.w	$0006,$0006,$0006,$0007,$0008,$0008,$0009,$0009
	dc.w	$000a,$000a,$000b,$000c,$000c,$000d,$000e,$000f
	dc.w	$000f,$0010,$0011,$0012,$0013,$0013,$0014,$0015
	dc.w	$0016,$0017,$0018,$0019,$001a,$001b,$001c,$001d
	dc.w	$001e,$001f,$0020,$0021,$0022,$0023,$0025,$0026
	dc.w	$0027,$0028,$0029,$002b,$002c,$002d,$002e,$0030
	dc.w	$0031,$0032,$0034,$0035,$0037,$0038,$0039,$003b
	dc.w	$003c,$003e,$003f,$0041,$0042,$0044,$0046,$0047
	dc.w	$0049,$004a,$004c,$004e,$004f,$0051,$0053,$0054
	dc.w	$0056,$0058,$005a,$005c,$005d,$005f,$0061,$0063
	dc.w	$0065,$0067,$0068,$006a,$006c,$006e,$0070,$0072
	dc.w	$0074,$0076,$0078,$007a,$007c,$007e,$0080,$0082
	dc.w	$0085,$0087,$0089,$008b,$008d,$008f,$0091,$0094
	dc.w	$0096,$0098,$009a,$009d,$009f,$00a1,$00a3,$00a6
	dc.w	$00a8,$00aa,$00ad,$00af,$00b1,$00b4,$00b6,$00b9
	dc.w	$00bb,$00bd,$00c0,$00c2,$00c5,$00c7,$00ca,$00cc
	dc.w	$00cf,$00d1,$00d4,$00d6,$00d9,$00dc,$00de,$00e1
	dc.w	$00e3,$00e6,$00e9,$00eb,$00ee,$00f1,$00f3,$00f6
	dc.w	$00f9,$00fb,$00fe,$0101,$0103,$0106,$0109,$010c
	dc.w	$010e,$0111,$0114,$0117,$011a,$011c,$011f,$0122
	dc.w	$0125,$0128,$012a,$012d,$0130,$0133,$0136,$0139
	dc.w	$013c,$013f,$0142,$0144,$0147,$014a,$014d,$0150
	dc.w	$0153,$0156,$0159,$015c,$015f,$0162,$0165,$0168
	dc.w	$016b,$016e,$0171,$0174,$0177,$017a,$017d,$0180
	dc.w	$0183,$0186,$0189,$018c,$018f,$0192,$0196,$0199
	dc.w	$019c,$019f,$01a2,$01a5,$01a8,$01ab,$01ae,$01b1
	dc.w	$01b4,$01b8,$01bb,$01be,$01c1,$01c4,$01c7,$01ca
	dc.w	$01cd,$01d0,$01d4,$01d7,$01da,$01dd,$01e0,$01e3
	dc.w	$01e6,$01ea,$01ed,$01f0,$01f3,$01f6,$01f9,$01fc
Picture:					; 352x1024, one bitplane
	incbin	"data/FunkyGed.raw"		; 45056 bytes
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
	dc.w	COLOR01,$0db9
	dc.w	COLOR02,$0800
	dc.w	COLOR03,$0000
	dc.w	$1001,$fffe			; wait line 16
	dc.w	BPLCON0,$2200			; 2 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
BplPtr1:
	dc.w	BPL1PTH,$0006
	dc.w	BPL1PTL,$0000
BplPtr2:
	dc.w	BPL2PTH,$0006
	dc.w	BPL2PTL,$0000
