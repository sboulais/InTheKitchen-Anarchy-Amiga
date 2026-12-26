*----------------------------------------------------------------------------
* SecretPart2.s - Secret part two, crunched
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

Intro		equ	$30000		; where the intro runs

	org	$20000


*----------------------------------------------------------------------------
* Crunch-Mania decruncher and the crunched intro. The original program is in
* SecretIntro.s - make it, crunch it and you have this file again.
*----------------------------------------------------------------------------
Start:
	lea	Crunched(pc),a0
	lea	Intro,a1
	bsr.w	Decrunch
	jmp	Intro

*============================================================================
* Crunch-Mania 1.x decruncher by Thomas Schwarz.  a0 = crunched, a1 = where to.
* The data is read backwards, from the end to the beginning.
*   header: "CrM!", (word) safety, (long) length, (long) crunched length
*============================================================================
Decrunch:
	movem.l	d0-d7/a0-a6,-(sp)
	cmpi.l	#$43724d21,(a0)+		; is it "CrM!"?
	bne.s	.notCrunched
	tst.w	(a0)+				; that much space is needed in front, not used here
	move.l	(a0)+,d1			; length
	move.l	(a0)+,d2			; crunched length
	move.l	a0,a2
	bsr.s	FastDecruncher
.notCrunched
	movem.l	(sp)+,d0-d7/a0-a6
	rts

FastDecruncher:
	move.l	a1,a5
	add.l	d1,a1
	add.l	d2,a2
	move.w	-(a2),d0			; number of bits in the last word
	move.l	-(a2),d6
; d7 = bits left, d6 = the bits
	moveq	#16,d7
	sub.w	d0,d7
	lsr.l	d7,d6
	move.w	d0,d7
	moveq	#16,d3
	moveq	#0,d4
.mainLoop
	cmp.l	a5,a1
	ble.w	DecrunchEnd
	bsr.s	GetBit				; 1: bytes that have not been crunched
	bcc.s	.copy
.insertSeq
	moveq	#0,d4
.insertByte
	moveq	#8,d1
	bsr.w	GetBits
	move.b	d0,-(a1)
	dbf	d4,.insertByte
	bra.s	.mainLoop
.special
	moveq	#14,d4
	moveq	#5,d1
	bsr.s	GetBit
	bcs.s	.getLength
	moveq	#14,d1
.getLength
	bsr.s	GetBits
	add.w	d0,d4
	bra.s	.insertByte
.copy
; the length of the string to copy: 2-3, 4-7 ...
	bsr.s	GetBit
	bcs.s	.notShort
	moveq	#1,d1
	moveq	#1,d4
	bra.s	.getLen2
.notShort
	bsr.s	GetBit
	bcs.s	.notMedium
	moveq	#2,d1
	moveq	#3,d4
	bra.s	.getLen2
.notMedium
	bsr.s	GetBit
	bcs.s	.long
	moveq	#4,d1
	moveq	#7,d4
	bra.s	.getLen2
.long
	moveq	#8,d1
	moveq	#23,d4
.getLen2
	bsr.s	GetBits
	add.w	d0,d4
	cmpi.w	#22,d4				; 22: that was no string but many bytes
	beq.s	.special
	blt.s	.getOffset
	subq.w	#1,d4
.getOffset
; how far away is it?
	bsr.s	GetBit
	bcs.s	.notNear
	moveq	#9,d1
	moveq	#32,d2
	bra.s	.getOffs2
.notNear
	bsr.s	GetBit
	bcs.s	.far
	moveq	#5,d1
	moveq	#0,d2
	bra.s	.getOffs2
.far
	moveq	#14,d1
	move.w	#$220,d2
.getOffs2
	bsr.s	GetBits
	add.w	d2,d0
	lea	0(a1,d0.w),a3
.copyLoop
	move.b	-(a3),-(a1)
	dbf	d4,.copyLoop
	bra.w	.mainLoop

GetBit:
	subq.w	#1,d7
	bne.s	.shift
	moveq	#16,d7
	move.w	d6,d0
	lsr.l	#1,d6
	swap	d6
	move.w	-(a2),d6
	swap	d6
	lsr.w	#1,d0
	rts
.shift
	lsr.l	#1,d6
	rts

GetBits:
	move.w	d6,d0				; d1 = how many
	lsr.l	d1,d6
	sub.w	d1,d7
	bgt.s	.mask
	add.w	d3,d7
	ror.l	d7,d6
	move.w	-(a2),d6
	rol.l	d7,d6
.mask
	add.w	d1,d1
	and.w	.skip(pc,d1.w),d0
.skip
	rts
AndTab:
	dc.w	$0001,$0003,$0007,$000f,$001f,$003f,$007f,$00ff
	dc.w	$01ff,$03ff,$07ff,$0fff,$1fff,$3fff

DecrunchEnd:
	rts
Crunched:
	incbin	"data/SecretIntro.crm"		; 19838 bytes
