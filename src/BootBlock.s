*----------------------------------------------------------------------------
* BootBlock.s - Boot block
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

TrackCount	equ	$07400		; tracks to read
BufferPtr	equ	$07404		; where to put them
DiskDone	equ	$07408
MfmBuf		equ	$0741a		; raw track
TrackBuf	equ	$0b4ca		; directory track, decoded
Directory	equ	$0b966		; TrackBuf+$49c
HeadBuf		equ	$0caca		; first sector of a file
TrackList	equ	$0cae6
DataBuf		equ	$0ccca
ProgramMem	equ	$60000		; LOADLOADER goes here

	org	$7000


*----------------------------------------------------------------------------
* 1024 bytes. Kickstart loads them to wherever there is room, so everything
* must be PC-relative; $7000 is only a dummy address for the assembler.
*
* There is a complete trackloader in here. It's an older and shorter version
* of the one in Loader.s: long variables, it can read several tracks in a row
* (TrackCount - always 1 here), and it calculates the checksums of the sectors
* without ever looking at the result. If the disk is bad, bad luck.
*----------------------------------------------------------------------------
BootBlock:
	dc.b	"DOS",$00
Checksum:					; see tools/build.py
	dc.l	$fb620aab
Signature:
	dc.b	"SLAM"

*----------------------------------------------------------------------------
* Take over the machine. No Forbid(), no OwnBlitter(), no mercy.
*----------------------------------------------------------------------------
Start:
	lea	CUSTOM,a6
	move.w	#$7fff,INTENA(a6)		; interrupts all
	move.w	#$7fff,INTREQ(a6)		; clear requests all
	move.w	#$7fff,DMACON(a6)		; disable all
	move.w	#$200,BPLCON0(a6)		; 0 bitplanes
; Kickstart runs the boot block in user mode. A trap puts that right.
	lea	.super(pc),a0
	move.l	a0,VEC_TRAP0.w
	trap	#0
.super
	lea	$80000,sp
	lea	DiskIrq(pc),a0
	move.l	a0,VEC_LEVEL1.w
	move.w	#$c002,INTENA(a6)		; disk interrupt
	move.w	#$8210,DMACON(a6)		; and disk DMA is all we need
	lea	LoaderName(pc),a0
	lea	ProgramMem,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jmp	ProgramMem			; thank you, boot block
LoaderName:
	dc.b	"LOADLOADER.$60000",0
	dc.b	0
	dc.b	0
	dc.b	0
	dc.b	0
	dc.b	0
	dc.b	0

*----------------------------------------------------------------------------
* Load a file. a0 = name, a1 = destination, d0 = length or 0 for all of it.
* See Loader.s for the layout of the disk.
*----------------------------------------------------------------------------
LoadFile:
	lea	ListPos(pc),a5
	move.w	#1,(a5)
	move.w	FirstTime(pc),d7
	bne.w	.find				; directory in memory already?
	lea	FirstTime(pc),a5
	move.w	#-1,(a5)
	movem.l	d0/a0-a1,-(sp)
	bsr.w	InitDisk
	bsr.w	MotorOn
	bsr.w	SeekTrack0
	lea	TrackCount(pc),a5
	moveq	#1,d7
	move.l	d7,(a5)
	lea	BufferPtr(pc),a5
	lea	TrackBuf(pc),a4
	move.l	a4,(a5)
	bsr.w	ReadTracks
	bsr.w	MotorOff
	movem.l	(sp)+,d0/a0-a1
.find
	moveq	#0,d6
.loop
	move.l	a0,a4
	lea	Directory(pc),a5
	move.w	d6,d5
	mulu.w	#28,d5
	lea	0(a5,d5.w),a5
	moveq	#23,d7
.cmp
	move.b	(a4)+,d4
	cmp.b	(a5)+,d4
	dbne	d7,.cmp
	tst.w	d7
	blt.w	.found
	addq.w	#1,d6
	cmpi.w	#159,d6				; 159 files is the limit
	bne.w	.loop
	moveq	#1,d0				; not found
	rts
.found
	bsr.w	MotorOn
	moveq	#0,d7
	move.b	(a5),d7				; first track of the file
	tst.l	d0
	bne.w	.skip
	move.l	(a5),d0				; length from the directory
	move.l	d0,d7
	andi.l	#$ffffff,d0
	rol.l	#8,d7
	andi.l	#$ff,d7
.skip
	lea	WantTrack(pc),a5
	move.l	d7,(a5)
	movem.l	d0/a0-a1,-(sp)
	bsr.w	SeekTrack
	movem.l	(sp)+,d0/a0-a1
	movem.l	d0/a0-a1,-(sp)
	lea	TrackCount(pc),a5
	moveq	#1,d7
	move.l	d7,(a5)
	lea	BufferPtr(pc),a5
	lea	HeadBuf(pc),a4
	move.l	a4,(a5)
	bsr.w	ReadTracks
	movem.l	(sp)+,d0/a0-a1
	lea	DataBuf(pc),a5
	move.w	#$1400,d7			; $1400 bytes in the first track
.loop2
	move.b	(a5)+,(a1)+
	subq.l	#1,d0
	beq.w	.done
	subq.w	#1,d7
	bne.w	.loop2
.nextTrack
	lea	TrackList(pc),a5
	add.w	ListPos(pc),a5
	moveq	#0,d7
	move.b	(a5),d7
	lea	ListPos(pc),a5
	addq.w	#1,(a5)
	lea	WantTrack(pc),a5
	move.l	d7,(a5)
	movem.l	d0/a0-a1,-(sp)
	bsr.w	SeekTrack
	movem.l	(sp)+,d0/a0-a1
	movem.l	d0/a0-a1,-(sp)
	lea	TrackCount(pc),a5
	moveq	#1,d7
	move.l	d7,(a5)
	lea	BufferPtr(pc),a5
	lea	DataBuf(pc),a4
	move.l	a4,(a5)
	bsr.w	ReadTracks
	movem.l	(sp)+,d0/a0-a1
	lea	DataBuf(pc),a5
	move.w	#$1600,d7			; $1600 in all others
.loop3
	move.b	(a5)+,(a1)+
	subq.l	#1,d0
	beq.w	.done
	subq.w	#1,d7
	bne.w	.loop3
	bra.w	.nextTrack
.done
	bsr.w	MotorOff
	moveq	#0,d0
	rts
ListPos:					; position in the list of tracks
	dc.w	0
FirstTime:					; -1 when the directory has been read
	dc.w	0

InitDisk:
	lea	CUSTOM,a6
	move.w	#0,DSKLEN(a6)
	move.w	#$4489,DSKSYNC(a6)		; AmigaDOS sync word
	move.w	#$9500,ADKCON(a6)		; MFM, word sync
	rts

MotorOn:
	movem.l	d0-d2/a0,-(sp)
	move.w	#121,d0
	move.l	Side(pc),d1
	eori.b	#1,d1
	asl.w	#2,d1
	or.w	d1,d0
	move.w	d0,d1
	move.l	Drive(pc),d2
	addi.w	#3,d2
	bclr.l	d2,d1
	lea	CIABPRB,a0
	move.b	d0,(a0)
	nop
	nop
	move.b	d1,(a0)
	bsr.w	WaitReady
	movem.l	(sp)+,d0-d2/a0
	rts

MotorOff:
	movem.l	d0-d2,-(sp)
	move.w	#253,d0
	move.w	d0,d1
	move.l	Drive(pc),d2
	addq.w	#3,d2
	bclr.l	d2,d1
	lea	CIABPRB,a0
	move.b	d0,(a0)
	nop
	nop
	move.b	d1,(a0)
	nop
	nop
	move.b	d0,(a0)
	movem.l	(sp)+,d0-d2
	rts

SeekTrack0:
	btst.b	#4,CIAAPRA
	beq.s	.skip
	bsr.s	StepOut
	bra.s	SeekTrack0
.skip
	lea	CurTrack(pc),a0
	clr.l	(a0)
	bra.s	WaitReady

*----------------------------------------------------------------------------
* Nobody calls this one: a different setting for ADKCON.
*----------------------------------------------------------------------------
OldInitDisk:
	move.w	#$7fff,ADKCON(a6)
	move.w	#$9100,ADKCON(a6)
	rts

StepOut:
	bset.b	#1,CIABPRB
	bra.s	DoStep

StepIn:
	bclr.b	#1,CIABPRB

DoStep:
	bclr.b	#0,CIABPRB
	nop
	nop
	bset.b	#0,CIABPRB
	bsr.s	StepDelay
	bra.s	WaitReady

*----------------------------------------------------------------------------
* Wait 51 raster lines.
*----------------------------------------------------------------------------
StepDelay:
	movem.l	d0-d2/a0,-(sp)
	lea	CUSTOM+VHPOSR,a0
	move.b	(a0),d0
	moveq	#50,d2
.loop
	move.b	(a0),d1
	cmp.b	d1,d0
	beq.w	.loop
	move.b	d1,d0
	dbf	d2,.loop
	movem.l	(sp)+,d0-d2/a0
	rts

WaitReady:
	btst.b	#5,CIAAPRA
	bne.s	WaitReady
	rts

SeekTrack:
	movem.l	d0-d1,-(sp)
	lea	CurTrack(pc),a0
	move.l	(a0),d0
	move.l	WantTrack(pc),d1
.loop
	move.l	d0,(a0)
	cmp.l	d0,d1
	beq.s	.skip2
	bcc.s	.skip
	subq.l	#1,d0
	btst.l	#0,d0
	beq.s	.loop
	bsr.w	StepOut
	bra.s	.loop
.skip
	addq.l	#1,d0
	btst.l	#0,d0
	bne.s	.loop
	bsr.w	StepIn
	bra.s	.loop
.skip2
	move.l	d1,d0
	move.l	d0,(a0)
	moveq	#1,d1				; odd track = other side
	and.l	d1,d0
	lea	Side(pc),a0
	move.l	d0,(a0)
	bsr.w	MotorOn
	movem.l	(sp)+,d0-d1
	rts

*----------------------------------------------------------------------------
* Read TrackCount tracks to BufferPtr.
*----------------------------------------------------------------------------
ReadTracks:
	lea	TrackCount(pc),a0
	tst.l	(a0)
	beq.s	.skip
.loop
	bsr.w	ReadTrack
	lea	TrackCount(pc),a0
	subq.l	#1,(a0)
	beq.s	.skip
	lea	WantTrack(pc),a0
	addq.l	#1,(a0)
	bsr.s	SeekTrack
	lea	BufferPtr(pc),a0
	addi.l	#$1600,(a0)
	bra.s	.loop
.skip
	rts

ReadTrack:
	movem.l	d0-d1/d3-d7/a0-a5,-(sp)
	move.w	#2,INTREQ(a6)			; clear requests DSKBLK
	lea	MfmBuf(pc),a1
	move.w	#0,DSKLEN(a6)
	move.l	a1,DSKPT(a6)
	move.w	#$9a00,DSKLEN(a6)		; $1a00 words; written twice to start the DMA
	move.w	#$9a00,DSKLEN(a6)
	lea	DiskDone(pc),a0
	clr.w	(a0)
.wait
	lea	DiskDone(pc),a0
	tst.w	(a0)
	beq.s	.wait
	move.w	#$4000,DSKLEN(a6)
	clr.w	(a0)
	lea	MfmBuf(pc),a5
	move.l	BufferPtr(pc),a0
	move.l	#$55555555,d7
	moveq	#10,d6				; 11 sectors
.loop
	move.w	#$4489,d5
.sync
	cmp.w	(a5)+,d5
	bne.s	.sync
.sync2
	cmp.w	(a5)+,d5
	beq.s	.sync2
	lea	-2(a5),a1
	move.l	(a1)+,d5
	move.l	(a1)+,d3
	and.l	d7,d5
	and.l	d7,d3
	move.l	d5,d0
	eor.l	d3,d0
	lsl.l	#1,d5
	or.l	d3,d5
	move.l	d5,d1				; sector number * 512
	lsr.l	#8,d1
	andi.l	#$ff,d1
	moveq	#9,d3
	lsl.l	d3,d1
	move.l	a0,a3
	add.l	d1,a3
	lea	$36(a5),a1
	moveq	#127,d4
.data
	move.l	$200(a1),d3
	move.l	(a1)+,d5
	eor.l	d3,d0				; the checksum. Nice, but who reads it?
	eor.l	d5,d0
	and.l	d7,d3
	and.l	d7,d5
	lsl.l	#1,d5
	or.l	d3,d5
	move.l	d5,(a3)+
	dbf	d4,.data
	lea	$3e8(a5),a5			; on to the next sector
	dbf	d6,.loop
	movem.l	(sp)+,d0-d1/d3-d7/a0-a5
	rts

DiskIrq:
	movem.l	d0/a0,-(sp)
	move.w	INTREQR(a6),d0
	lea	DiskDone(pc),a0
	move.w	#1,(a0)
	move.w	d0,INTREQ(a6)
	movem.l	(sp)+,d0/a0
	rte
CurTrack:
	dc.l	0
WantTrack:
	dc.l	0
Drive:
	dc.l	0
Side:
	dc.l	0
