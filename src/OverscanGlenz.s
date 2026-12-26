*----------------------------------------------------------------------------
* OverscanGlenz.s - Overscan glenz
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080
CopLines	equ	$6131e		; the copper list for the lines is built here
CopEnd		equ	$62c72
Projected	equ	$62c82
Screen1		equ	$62ca2		; 352x136, 2 bitplanes, interleaved
Screen2		equ	$65b62

	org	$60000


*----------------------------------------------------------------------------
* A transparent ("glenz") cube, 352x270 dots and one frame. That is possible
* because there are only 136 lines: the copper list changes the modulos in each
* line and displays every one twice. Half the memory, half the clearing, half
* the filling.
*
* The cube has only four points. The other four are the same ones with the
* signs changed.
*----------------------------------------------------------------------------
PartInit:
	bra.w	Init

PartStart:
	move.l	#PartIrq,$6c
	rts

Init:
	lea	CopLines(pc),a0
	move.w	#$1dc1,d0
	moveq	#0,d1
.loop
	move.l	d1,(a0)+
	dbf	d0,.loop
	bsr.w	RotatePoints			; one rotation, so the first frame has points
	lea	CopEnd(pc),a0			; the end of the copper list
	move.l	#$2f11fffe,(a0)+
	move.l	#$1000200,(a0)+
	move.l	#$1800103,(a0)+
	move.l	#-2,(a0)+
; half the amplitude for the sine table, see below
	lea	Sine(pc),a0
	move.w	#$4ff,d0
.loop2
	asr.w	(a0)+
	dbf	d0,.loop2
; Build the copper list, two lines at a time:
; line 1: modulo -44, back to the start of the same line
; line 2: modulo +44, over the other bitplane to the next line
; Colour 0 is black in the border and red on the screen.
	lea	CopLines(pc),a0
	move.w	#134,d0
	move.w	#$2105,d1
	move.w	#$2137,d2
.lines
	move.w	d1,(a0)+
	move.w	#-2,(a0)+
	move.w	#$180,(a0)+
	move.w	#0,(a0)+
	move.w	#$108,(a0)+
	move.w	#-44,(a0)+
	move.w	#$10a,(a0)+
	move.w	#-44,(a0)+
	move.w	d2,(a0)+
	move.w	#-2,(a0)+
	move.w	#$180,(a0)+
	move.w	#$f11,(a0)+
	addi.w	#$100,d2
	addi.w	#$100,d1
	cmpi.w	#5,d1
	bne.w	.second
	move.l	#$ffe1fffe,(a0)+
.second
	move.w	d1,(a0)+
	move.w	#-2,(a0)+
	move.w	#$180,(a0)+
	move.w	#0,(a0)+
	move.w	#$108,(a0)+
	move.w	#44,(a0)+
	move.w	#$10a,(a0)+
	move.w	#44,(a0)+
	move.w	d2,(a0)+
	move.w	#-2,(a0)+
	move.w	#$180,(a0)+
	move.w	#$f11,(a0)+
	addi.w	#$100,d2
	addi.w	#$100,d1
	cmpi.w	#5,d1
	bne.w	.next
	move.l	#$ffe1fffe,(a0)+
.next
	dbf	d0,.lines
; (wrong modulo between the bitplanes, but it's only for the first frame)
	lea	BplPtrs,a0
	move.l	DrawScreen,d0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	addi.l	#40,d0
	move.w	d0,$e(a0)
	swap	d0
	move.w	d0,$a(a0)
	rts
PartTime:
	dc.w	$01c2
PosZ:
	dc.w	$0bb8

PartIrq:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#Copper,CUSTOM+COP2LC
	move.w	d0,CUSTOM+COPJMP2
	bsr.w	SwapScreens
	bsr.w	ClearScreen
	trap	#1				; music
	bsr.w	DrawCube			; draw
	bsr.w	FillScreen			; fill
	bsr.w	AddAngles
	bsr.w	FadeInOut
	bsr.w	RotatePoints
	subq.w	#1,PartTime
	bne.w	.skip
	move.w	#1,PartDone.w
.skip
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

FadeInOut:
	move.w	PartTime(pc),d0
	cmpi.w	#430,d0
	bgt.s	FadeIn
	cmpi.w	#20,d0
	blt.s	FadeOut
	rts

FadeIn:
	lea	PalRegs(pc),a0
	lea	Palette(pc),a1
	moveq	#3,d7
.loop
	move.w	(a0),d0
	move.w	(a1)+,d1
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
	rts
Palette:
	dc.w	$0000,$0f66,$0faa,$0fff

FadeOut:
	lea	PalReg1(pc),a0
	moveq	#2,d7
.loop
	move.w	(a0),d0
	move.w	#$f11,d1			; everything red
	bsr.w	FadeColour
	move.w	d0,(a0)
	addq.w	#4,a0
	dbf	d7,.loop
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

*============================================================================
* Rotate four points. A muls takes 70 cycles, so three muls and some adds are
* better than four muls:
*   (x+y)*(sin+cos) - y*sin - x*cos = x*sin + y*cos
*============================================================================
RotatePoints:
	lea	Points(pc),a5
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
	beq.w	.skip
	move.w	(a5)+,d6
; x' = x*cos - y*sin,  y' = x*sin + y*cos
	move.w	(a5)+,d7
	move.l	a2,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	add.w	d1,d2
	move.w	d5,d3
	add.w	d6,d3
	muls.w	d6,d0
	muls.w	d5,d1
	move.l	d1,d5
	sub.l	d0,d5
	swap	d5
	add.w	d5,d5
	add.w	d5,d5
	muls.w	d3,d2
	sub.l	d0,d2
	sub.l	d1,d2
	swap	d2
	add.w	d2,d2
	add.w	d2,d2
	move.w	d2,d6
; the same with y and z
	move.l	a3,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	add.w	d1,d2
	move.w	d7,d3
	add.w	d6,d3
	muls.w	d6,d0
	muls.w	d7,d1
	move.l	d1,d7
	sub.l	d0,d7
	swap	d7
	add.w	d7,d7
	add.w	d7,d7
	muls.w	d3,d2
	sub.l	d0,d2
	sub.l	d1,d2
	swap	d2
	add.w	d2,d2
	add.w	d2,d2
	move.w	d2,d6
; ... and with x and z
	move.l	a4,d0
	move.w	d0,d1
	swap	d0
	move.w	d0,d2
	add.w	d1,d2
	move.w	d7,d3
	add.w	d5,d3
	muls.w	d5,d0
	muls.w	d7,d1
	move.l	d1,d7
	sub.l	d0,d7
	swap	d7
	add.w	d7,d7
	add.w	d7,d7
	muls.w	d3,d2
	sub.l	d0,d2
	sub.l	d1,d2
	swap	d2
	add.w	d2,d2
	add.w	d2,d2
	move.w	d2,d5
	moveq	#9,d4
	ext.l	d5
	ext.l	d6
	asl.l	d4,d5
	asl.l	d4,d6
	movem.l	d5-d7,-(sp)
	add.w	PosZ(pc),d7
	divs.w	d7,d5				; perspective
	divs.w	d7,d6
	addi.w	#176,d5
	addi.w	#136,d6
	asr.w	#1,d6				; half the height
	move.w	d5,(a6)+
	move.w	d6,(a6)+
; and now the point on the opposite side
	movem.l	(sp)+,d5-d7
	neg.l	d5
	neg.l	d6
	neg.w	d7
	add.w	PosZ(pc),d7
	divs.w	d7,d5
	divs.w	d7,d6
	addi.w	#176,d5
	addi.w	#136,d6
	asr.w	#1,d6
	move.w	d5,(a6)+
	move.w	d6,(a6)+
	bra.w	.loop
.skip
	rts
PointPad:
	dc.w	0

*----------------------------------------------------------------------------
* Faces that look at us go to bitplane 1, the others to bitplane 2.
*----------------------------------------------------------------------------
DrawCube:
	lea	Faces(pc),a0
	lea	Projected(pc),a1
.face
	move.w	(a0)+,d3
	cmpi.w	#$d8f0,d3
	beq.w	.end
	move.b	#1,Plane
	move.w	d3,d7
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
	movem.w	d0-d5,-(sp)
	sub.w	d0,d2
	sub.w	d1,d3
	sub.w	d0,d4
	sub.w	d1,d5
	muls.w	d2,d5
	muls.w	d3,d4
	sub.l	d4,d5
	bge.w	.draw
	move.b	#2,Plane			; back side
.draw
	movem.w	(sp)+,d2-d7
	lea	CUSTOM,a6
	movem.w	d2-d3,-(sp)
	move.w	d2,d0
	move.w	d3,d1
	move.w	d4,d2
	move.w	d5,d3
	movem.w	d2-d3/d6-d7,-(sp)
	bsr.w	DrawLine
	movem.w	(sp)+,d2-d3/d6-d7
	move.w	d2,d0
	move.w	d3,d1
	move.w	d6,d2
	move.w	d7,d3
	movem.w	d2-d3,-(sp)
	bsr.w	DrawLine
	movem.w	(sp)+,d2-d3
	move.w	d2,d0
	move.w	d3,d1
	move.w	(a0)+,d3
	add.w	d3,d3
	add.w	d3,d3
	move.w	0(a1,d3.w),d2
	move.w	2(a1,d3.w),d3
	movem.w	d2-d3,-(sp)
	bsr.w	DrawLine
	movem.w	(sp)+,d0-d3
	bsr.w	DrawLine
.next
	bra.w	.face
.end
	rts

FillScreen:
	move.l	DrawScreen(pc),d0
	addi.l	#$2ebe,d0
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTAPT(a6)
	move.l	d0,BLTDPT(a6)
	move.l	#$9f00012,BLTCON0(a6)		; channels AD, D=A
	move.l	#$ffffffff,BLTAFWM(a6)
	move.l	#0,BLTAMOD(a6)
	move.w	#$4416,BLTSIZE(a6)		; 272 x 22 words, backwards
	rts

AddAngles:
	lea	AngleX(pc),a0
	lea	TurnXYZ(pc),a1
	move.w	#$7ff,d1
	move.w	(a1)+,d0
	add.w	d0,(a0)
	and.w	d1,(a0)+
	move.w	(a1)+,d0
	add.w	d0,(a0)
	and.w	d1,(a0)+
	move.w	(a1)+,d0
	add.w	d0,(a0)
	and.w	d1,(a0)+
	rts

SwapScreens:
	move.l	DrawScreen(pc),d0
	lea	BplPtrs(pc),a0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	swap	d0
	addi.l	#44,d0
	move.w	d0,$e(a0)
	swap	d0
	move.w	d0,$a(a0)
	move.l	#Screen1,d0
	lea	DrawScreen(pc),a0
	cmp.l	(a0),d0
	beq.s	.skip
	move.l	d0,(a0)
	rts
.skip
	move.l	#Screen2,(a0)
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
Plane:
	dc.b	$07,$00
AngleX:
	dc.w	0
AngleY:
	dc.w	0
AngleZ:
	dc.w	0
TurnXYZ:
	dc.w	$000a,$0008,$0006
Points:
	dc.w	-1250,-1250,-1250
	dc.w	-1250,1250,-1250
	dc.w	1250,1250,-1250
	dc.w	1250,-1250,-1250
	dc.w	-10000,-10000,-10000
Faces:
	dc.w	6,0,4,2
	dc.w	1,7,3,5
	dc.w	2,0,7,5
	dc.w	6,4,3,1
	dc.w	2,1,4,7
	dc.w	6,5,0,3
	dc.w	-10000,-10000,-10000

ClearScreen:
	lea	CUSTOM,a6
	move.l	DrawScreen(pc),d0
.loop
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.loop
	move.l	d0,BLTDPT(a6)
	move.w	#0,BLTDMOD(a6)
	move.w	#0,BLTCON1(a6)
	move.w	#$100,BLTCON0(a6)		; channels D, D=0 (clear)
	move.w	#$4416,BLTSIZE(a6)		; 272 lines x 22 words
	rts

*----------------------------------------------------------------------------
* Draw a line for the blitter fill, with clipping.  d0,d1 - d2,d3
*----------------------------------------------------------------------------
DrawLine:
	cmp.w	d0,d2
	bne.w	.skip
	cmp.w	d1,d3
	beq.w	LineEnd
.skip
	bsr.w	ClipLine			; -1 = nothing left to draw
	cmpi.w	#-1,d4
	beq.w	LineEnd
	cmp.w	d1,d3
	bgt.s	.skip2
	exg	d0,d2
	exg	d1,d3
.skip2
	move.w	d0,d6
	andi.w	#$f,d6
	moveq	#0,d4
	sub.w	d1,d3
	bge.s	.skip3
	neg.w	d3
	bra.s	.skip4
.skip3
	bset.l	#0,d4
.skip4
	sub.w	d0,d2
	bge.s	.skip5
	neg.w	d2
	bra.s	.skip6
.skip5
	bset.l	#1,d4
.skip6
	move.w	d2,d5
	sub.w	d3,d5
	bge.s	.skip7
	exg	d2,d3
	bra.s	LineSetup
.skip7
	bset.l	#2,d4
	bra.s	LineSetup
Octants:
	dc.b	$0f,$0b,$07,$03,$1f,$17,$1b,$13

LineSetup:
	clr.w	d5
	ror.w	#4,d0
	ori.w	#$b00,d0
	move.b	d0,d5
	move.b	#74,d0
	add.w	d5,d5
	muls.w	#88,d1
	add.w	d5,d1
	add.l	DrawScreen(pc),d1
	btst.b	#1,Plane
	beq.w	.skip
	addi.l	#44,d1
.skip
	btst.b	#14,CUSTOM+DMACONR
	bne.w	.skip
	move.w	#$ffff,BLTBDAT(a6)
	move.w	#$58,BLTCMOD(a6)
	move.w	#$58,BLTDMOD(a6)
	move.w	#$ffff,BLTAFWM(a6)
	move.w	#$8000,BLTADAT(a6)
	move.b	Octants(pc,d4.w),d4
	add.l	d3,d3
	move.w	d3,BLTBMOD(a6)
	sub.w	d2,d3
	bge.s	.skip2
	ori.b	#$40,d4
.skip2
	move.l	d3,BLTAPT(a6)
	sub.w	d2,d3
	move.w	d3,BLTAMOD(a6)
	move.w	d4,BLTCON1(a6)
	move.w	d0,BLTCON0(a6)
	asl.w	#6,d2
	addi.w	#66,d2
	move.l	d1,BLTCPT(a6)
	move.l	d1,BLTDPT(a6)
	move.l	d1,a5
	cmpi.w	#8,d6
	blt.w	.skip3
	addq.w	#1,a5
.skip3
	not.w	d6
	bchg.b	d6,(a5)				; the first dot: exclusive or, so the fill stays correct
	move.w	d2,BLTSIZE(a6)

LineEnd:
; A line that left the screen on the right: a second line on the border
; makes sure that the fill stops there.
	tst.w	EdgeLine
	beq.w	.skip
	move.w	#$15f,d0
	move.w	EdgeY1(pc),d1
	move.w	#$15f,d2
	move.w	EdgeY2(pc),d3
	clr.w	EdgeLine
	bra.w	DrawLine
.skip
	rts
EdgeY1:
	dc.w	0
EdgeY2:
	dc.w	0
EdgeLine:
	dc.w	0

*----------------------------------------------------------------------------
* Clip a line to 0-351 / 0-135.  Returns d4 = -1 if it is not visible.
*----------------------------------------------------------------------------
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
	cmpi.w	#135,d1
	ble.s	.skip5
	cmpi.w	#135,d3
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
	bra.w	.skip7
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
	bra.w	.skip9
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
	bsr.w	ClipLeft0
	bra.w	.skip11
.skip10
	tst.w	d2
	bge.s	.skip11
	bsr.w	ClipLeft2
.skip11
	cmp.w	d0,d2
	beq.w	Vertical
	cmp.w	d1,d3
	beq.w	Horizontal
.bottom
	moveq	#0,d4
	moveq	#0,d5
	cmpi.w	#135,d1
	ble.s	.skip12
	bsr.w	ClipBottom0
	bra.w	.check
.skip12
	cmpi.w	#135,d3
	ble.s	.check
	bsr.w	ClipBottom2
.check
	cmpi.w	#$15f,d0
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
	bge.w	.skip15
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
	cmpi.w	#135,d1
	ble.s	.skip19
	moveq	#-1,d4
	rts
.skip19
	cmpi.w	#135,d3
	ble.s	.skip20
	moveq	#-1,d4
	rts
.skip20
	moveq	#0,d4
	rts

ClipLeft0:
	bsr.w	CutLeft
	move.w	d5,d1
	moveq	#0,d0
	rts

ClipLeft2:
	bsr.w	CutLeft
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
	bsr.w	CutTop
	move.w	d5,d0
	moveq	#0,d1
	rts

ClipTop2:
	bsr.w	CutTop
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
	bsr.w	CutRight
	move.w	d4,d1
	move.w	#$15f,d0
	rts

ClipRight2:
	bsr.w	CutRight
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
	bsr.w	CutBottom
	move.w	d4,d0
	move.w	#135,d1
	rts

ClipBottom2:
	bsr.w	CutBottom
	move.w	d4,d2
	move.w	#135,d3
	rts

CutBottom:
	move.w	d2,d4
	sub.w	d0,d4
	move.w	#135,d5
	sub.w	d1,d5
	muls.w	d5,d4
	move.w	d3,d5
	sub.w	d1,d5
	divs.w	d5,d4
	add.w	d0,d4
	rts

Vertical:
	tst.w	d1
	bge.w	.skip
	moveq	#0,d1
.skip
	tst.w	d3
	bge.w	.skip2
	moveq	#0,d3
.skip2
	cmpi.w	#135,d1
	ble.w	.skip3
	move.w	#135,d1
.skip3
	cmpi.w	#135,d3
	ble.w	.skip4
	move.w	#135,d3
	moveq	#0,d4
.skip4
	rts

Horizontal:
	tst.w	d0
	bge.w	.skip
	moveq	#0,d0
.skip
	tst.w	d2
	bge.w	.skip2
	moveq	#0,d2
.skip2
	cmpi.w	#$15f,d0
	ble.w	.skip3
	move.w	#$15f,d0
.skip3
	cmpi.w	#$15f,d2
	ble.w	.skip4
	move.w	#$15f,d2
	moveq	#0,d4
.skip4
	rts
DrawScreen:
	dc.l	$00062ca2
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
	dc.w	DIWSTRT,$2071
	dc.w	DIWSTOP,$30d1
	dc.w	DDFSTRT,$0030
	dc.w	DDFSTOP,$00d8
	dc.w	BPL1MOD,$002c
	dc.w	BPL2MOD,$002c
	dc.w	$1001,$fffe			; wait line 16
	dc.w	COLOR00
PalRegs:
	dc.w	$0000
	dc.w	COLOR01
PalReg1:
	dc.w	$0f11
	dc.w	COLOR02,$0f11
	dc.w	COLOR03,$0f11
BplPtrs:
	dc.w	BPL1PTH,PartInit>>16,BPL1PTL,PartInit&$ffff
	dc.w	BPL2PTH,PartInit>>16,BPL2PTL,PartInit&$ffff
	dc.w	BPLCON0,$2200			; 2 bitplanes
	dc.w	BPLCON1,$0000
