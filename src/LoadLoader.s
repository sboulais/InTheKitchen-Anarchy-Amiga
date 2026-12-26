*----------------------------------------------------------------------------
* LoadLoader.s - Memory test and second stage loader
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

ExtraMem	equ	$00088		; address of 512 KB extra memory, or 0
MainProgram	equ	$00400
MfmBuf		equ	$60902		; raw track, right after the program
TrackBuf	equ	$63fc2		; the same buffers as in Loader.s
Directory	equ	$6445e
Directory24	equ	$64476
HeadBuf		equ	$655c2
TrackList	equ	$655de
DataBuf		equ	$657c2
ChipMem2	equ	$80000		; second 512 KB of chip memory
FastMem		equ	$200000		; autoconfig memory
RangerMem	equ	$c00000		; "slow" memory in the trapdoor of an A500

	org	$60000


*----------------------------------------------------------------------------
* Loaded by the boot block to $60000.  Looks for the second half megabyte of
* memory, tells the user what it found, and loads the main program to $400.
*----------------------------------------------------------------------------
Start:
	lea	CUSTOM,a6
	move.w	#0,INTREQ(a6)			; clear requests 
	move.w	#$7fff,INTENA(a6)		; interrupts all
	move.w	#$7fff,DMACON(a6)		; disable all
	move.w	#$200,BPLCON0(a6)		; 0 bitplanes
	lea	DiskIrq(pc),a0
	move.l	a0,VEC_LEVEL1.w
; Is there fast memory at $200000? Write two different values and read them
; back - with no memory there the data lines float.
	move.w	#0,FastMem
	cmpi.w	#0,FastMem
	bne.s	.noFast
	move.w	#1,FastMem
	cmpi.w	#1,FastMem
	bne.s	.noFast
	move.l	#FastMem,ExtraMem.w		; this is the vector of TRAP #2, but here it's just a safe place
	lea	GfxFast(pc),a0
	bra.w	.show
.noFast
	move.w	#0,RangerMem
	cmpi.w	#0,RangerMem
; ... or "slow" memory at $c00000?
	bne.s	.noSlow
	move.w	#1,RangerMem
	cmpi.w	#1,RangerMem
	bne.s	.noSlow
	move.l	#RangerMem,ExtraMem.w
	lea	GfxSlow(pc),a0
	bra.s	.show
.noSlow
; ... or 1 MB of chip memory? With only 512 KB the second half is a mirror
; of the first, so what we write to $80000 shows up at $0.
	clr.l	$0.w
	move.l	#$534c414d,ChipMem2		; "SLAM" - of course
	cmpi.l	#$534c414d,$0.w
	beq.s	.noMem
	move.w	#0,ChipMem2
	cmpi.w	#0,ChipMem2
	bne.s	.noMem
	move.w	#1,ChipMem2
	cmpi.w	#1,ChipMem2
	bne.s	.noMem
	move.l	#ChipMem2,ExtraMem.w
	lea	GfxChip(pc),a0
	bra.s	.show
.noMem
	clr.l	ExtraMem.w			; 512 KB only. Bad luck!
	lea	GfxNone(pc),a0
.show
	move.l	a0,d0
	lea	MemBplPtr(pc),a0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	lea	CUSTOM,a6
	move.l	#MemCopper,COP1LC(a6)
	move.w	d0,COPJMP1(a6)
	move.w	#$c002,INTENA(a6)		; enable DSKBLK+INTEN
	move.w	#$8390,DMACON(a6)		; now show the message
	tst.l	ExtraMem.w			; any memory?
	bne.s	.skip
.loop
	bra.s	.loop				; no. Buy some and come back
.skip
	lea	LoaderName(pc),a0
	lea	MainProgram.w,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jmp	MainProgram.w
LoaderName:
	dc.b	"LOADER.$400",0
MemCopper:
	dc.w	DIWSTRT,$a981
	dc.w	DIWSTOP,$afc1
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	BPL1MOD,$0000
	dc.w	COLOR00,$0fff
	dc.w	COLOR01,$0f08
MemBplPtr:
	dc.w	BPL1PTH,$0000
	dc.w	BPL1PTL,$0000
	dc.w	BPLCON0,$1200			; 1 bitplanes
	dc.w	$ffff,$fffe			; end of list
GfxFast:
	incbin	"data/MemFast.raw"		; 240 bytes
GfxSlow:
	incbin	"data/MemSlow.raw"		; 240 bytes
GfxChip:
	incbin	"data/MemChip.raw"		; 240 bytes
GfxNone:
	incbin	"data/MemNone.raw"		; 240 bytes

*============================================================================
* TRACKLOADER.  a0 = file name, a1 = destination, d0 = 0: load the whole file,
* otherwise the number of bytes. The disk has its own simple file system:
*   track 0, $49c   directory, 28 bytes per file:
*                   name (24), first track (1), length (3)
*   first track     $200 bytes header: the same name, a zero, length, then the
*                   list of tracks; followed by $1400 bytes of data
*   other tracks    $1600 bytes of data
* "Track" means one side of a cylinder, as in 0-159.
* Returns d0 = 0 if OK, 1 = file not found.
*============================================================================
LoadFile:
	lea	CUSTOM,a6
	lea	CIABPRB,a5			; a5 = CIA-B port B all the way
	lea	ListPos(pc),a2
	move.w	#1,(a2)
	move.w	FirstTime(pc),d7
	bne.w	.find				; been here before?
; first call: read the directory and leave it in memory
	lea	FirstTime(pc),a2
	move.w	#-1,(a2)
	movem.l	d0/a0-a1,-(sp)
	bsr.w	MotorOn
	bsr.w	SeekTrack0
	lea	BufferPtr(pc),a2
	lea	TrackBuf(pc),a4
	move.l	a4,(a2)
	bsr.w	ReadTrack
	bsr.w	MotorOff
	movem.l	(sp)+,d0/a0-a1
.find
	moveq	#0,d6
.loop
	move.l	a0,a4
	lea	Directory(pc),a2
	move.w	d6,d5
	mulu.w	#28,d5
	lea	0(a2,d5.w),a2
	moveq	#23,d7				; 24 characters
	moveq	#-1,d4
.loop2
	tst.b	d4
	bne.w	.skip				; end of both names -> found
	tst.b	-1(a2)
	beq.w	.found
.skip
	move.b	(a4)+,d4
	cmp.b	(a2)+,d4
	dbne	d7,.loop2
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
	lea	Directory24(pc),a2
	mulu.w	#28,d6
	lea	0(a2,d6.w),a2
	move.b	(a2),d7
	tst.l	d0				; length given by the caller?
	bne.w	.skip2
	move.l	(a2),d0				; no, take it from the directory
	move.l	d0,d7
	andi.l	#$ffffff,d0
	rol.l	#8,d7
	andi.l	#$ff,d7
.skip2
	lea	WantTrack(pc),a2
	move.w	d7,(a2)
	movem.l	d0/a0-a1,-(sp)
	bsr.w	SeekTrack
	movem.l	(sp)+,d0/a0-a1
	movem.l	d0/a0-a1,-(sp)
	lea	BufferPtr(pc),a2
	lea	HeadBuf(pc),a4
	move.l	a4,(a2)
	bsr.w	ReadTrack
	movem.l	(sp)+,d0/a0-a1
	lea	DataBuf(pc),a2
	move.w	#$1400,d7			; $1400 bytes in the first track
.loop3
	move.b	(a2)+,(a1)+
	subq.l	#1,d0
	beq.w	.done
	subq.w	#1,d7
	bne.w	.loop3
.nextTrack
	lea	TrackList(pc),a2
	add.w	ListPos(pc),a2
	moveq	#0,d7
	move.b	(a2),d7
	lea	ListPos(pc),a2
	addq.w	#1,(a2)
	lea	WantTrack(pc),a2
	move.w	d7,(a2)
	movem.l	d0/a0-a1,-(sp)
	bsr.w	SeekTrack
	movem.l	(sp)+,d0/a0-a1
	movem.l	d0/a0-a1,-(sp)
	lea	BufferPtr(pc),a2
	lea	DataBuf(pc),a4
	move.l	a4,(a2)
	bsr.w	ReadTrack
	movem.l	(sp)+,d0/a0-a1
	lea	DataBuf(pc),a2
	move.w	#$1600,d7			; $1600 in all others
.loop4
	move.b	(a2)+,(a1)+
	subq.l	#1,d0
	beq.w	.done
	subq.w	#1,d7
	bne.w	.loop4
	bra.w	.nextTrack
.done
	bsr.w	MotorOff
	moveq	#0,d0
	rts
ListPos:					; position in the list of tracks
	dc.w	0
FirstTime:					; -1 when the directory has been read
	dc.w	0

*----------------------------------------------------------------------------
* Four little pictures, 80x24 dots, one bitplane:
*   "Extra fast-mem found", "Extra slow-mem found", "Extra chip-mem found" and
*   what you get to see with 512 KB.
*----------------------------------------------------------------------------
DiskIrq:
	move.l	d0,-(sp)
	move.w	CUSTOM+INTREQR,d0
	btst.l	#1,d0
	bne.s	.skip
	move.w	d0,CUSTOM+INTREQ
	bra.s	.skip2
.skip
	move.w	d0,CUSTOM+INTREQ
	move.w	#1,DiskDone
.skip2
	move.l	(sp)+,d0
	rte
DiskDone:
	dc.w	0

*----------------------------------------------------------------------------
* Motor on, on the right side of the disk. The drive looks at the motor bit
* at the moment it is selected.
*----------------------------------------------------------------------------
MotorOn:
	movem.l	d0-d2,-(sp)
	move.w	#121,d0
	move.w	Side,d1
	eori.b	#1,d1
	asl.w	#2,d1
	or.w	d1,d0
	move.w	d0,d1
	move.w	Drive,d2
	addi.w	#3,d2
	bclr.l	d2,d1
	move.b	d0,(a5)
	nop
	nop
	move.b	d1,(a5)
	bsr.w	WaitReady
	movem.l	(sp)+,d0-d2
	rts

MotorOff:
	movem.l	d0-d2,-(sp)
	move.w	#253,d0
	move.w	d0,d1
	move.w	Drive,d2
	addq.w	#3,d2
	bclr.l	d2,d1
	move.b	d0,CIABPRB
	nop
	nop
	move.b	d1,CIABPRB
	nop
	nop
	move.b	d0,CIABPRB
	bsr.w	StepDelay
	movem.l	(sp)+,d0-d2
	rts

SeekTrack0:
	btst.b	#4,$f01(a5)
	beq.s	.skip
	bsr.s	StepOut
	bra.s	SeekTrack0
.skip
	move.w	#0,CurTrack
	bra.s	WaitReady

StepOut:
	bset.b	#1,(a5)
	bra.s	DoStep

StepIn:
	bclr.b	#1,(a5)

DoStep:
	bclr.b	#0,(a5)
	bset.b	#0,(a5)
	bsr.w	StepDelay
	bra.s	WaitReady

StepDelay:
	move.l	d7,-(sp)
	moveq	#46,d7				; 47 raster lines = 3 ms
	bsr.w	WaitLines
	move.l	(sp)+,d7
	rts

*----------------------------------------------------------------------------
* Busy wait for d7 raster lines. Works the same on every processor.
*----------------------------------------------------------------------------
WaitLines:
	movem.l	d0-d1,-(sp)
.loop
	move.w	VHPOSR(a6),d1
	lsr.w	#8,d1
.loop2
	move.w	VHPOSR(a6),d2
	lsr.w	#8,d2
	cmp.w	d1,d2
	beq.s	.loop2
	subq.w	#1,d7
	bge.s	.loop
	movem.l	(sp)+,d0-d1
	rts

*----------------------------------------------------------------------------
* Wait until the drive is ready.
*----------------------------------------------------------------------------
WaitReady:
	btst.b	#5,$f01(a5)
	bne.s	WaitReady
	rts

*----------------------------------------------------------------------------
* Move the head to WantTrack.
*----------------------------------------------------------------------------
SeekTrack:
	movem.l	d0-d1,-(sp)
	move.w	CurTrack,d0
	move.w	WantTrack,d1
.loop
	move.w	d0,CurTrack
	cmp.w	d0,d1
	beq.s	.skip2
	bcc.s	.skip				; still the same cylinder? then only the side changes
	subq.w	#1,d0
	btst.l	#0,d0
	beq.s	.loop
	bsr.s	StepOut
	bra.s	.loop
.skip
	addq.w	#1,d0
	btst.l	#0,d0
	bne.s	.loop
	bsr.s	StepIn
	bra.s	.loop
.skip2
	move.w	d1,d0
	move.w	d0,CurTrack
	andi.w	#1,d0
	move.w	d0,Side
	bsr.w	MotorOn
	movem.l	(sp)+,d0-d1
	rts

*----------------------------------------------------------------------------
* Read a track to (BufferPtr) and decode it. All 11 sectors are written where
* they belong, so it doesn't matter which one comes first - no index sync, no
* waiting. Header and data are checksummed; ten tries, then a white screen.
*----------------------------------------------------------------------------
ReadTrack:
	movem.l	d0-d7/a0-a4,-(sp)
	clr.w	ReadError
	move.w	CurTrack,d1
	move.w	#10,Retries
.loop
	move.w	#2,INTREQ(a6)			; clear requests DSKBLK
	lea	MfmBuf,a1
	clr.l	2(a1)
	move.l	a1,DSKPT(a6)
	move.w	#$4489,DSKSYNC(a6)
	move.w	#$7fff,ADKCON(a6)		; AmigaDOS sync word
	move.w	#$9500,ADKCON(a6)
	move.w	#$4000,DSKLEN(a6)		; MFM, precompensation off, word sync
	move.w	#$8010,DMACON(a6)		; enable DISK
	move.w	#$9b60,DSKLEN(a6)
	move.w	#$9b60,DSKLEN(a6)		; write it twice to start the DMA
.wait
	tst.w	DiskDone
	beq.s	.wait
	clr.w	DiskDone
	move.w	#$4000,DSKLEN(a6)
	move.l	BufferPtr,a0
	move.l	#$55555555,d0
	moveq	#10,d7
.loop2
	move.w	#$4489,d1			; 11 sectors
.loop3
	cmp.w	(a1)+,d1
	bne.s	.loop3
.loop4
	cmp.w	(a1)+,d1
	beq.s	.loop4
	lea	-2(a1),a1
	move.l	(a1)+,d1
	move.l	(a1)+,d2
	and.l	d0,d1
	and.l	d0,d2				; odd bits, even bits -> data
	move.l	d1,d3
	eor.l	d2,d3
	lsl.l	#1,d1
	or.l	d2,d1
	move.l	d1,d2
	swap	d2
	andi.w	#$ff,d2
	cmp.w	CurTrack,d2			; is this really the track we want?
	bne.s	.error
	lsr.l	#8,d1
	andi.l	#$ff,d1
	moveq	#9,d2				; sector number * 512
	lsl.l	d2,d1
	moveq	#7,d2
.loop5
	move.l	(a1)+,d4
	eor.l	d4,d3
	dbf	d2,.loop5
	move.l	(a1)+,d2			; header checksum
	move.l	(a1)+,d4
	and.l	d0,d2
	and.l	d0,d4
	lsl.l	#1,d2
	or.l	d4,d2
	eor.l	d2,d3
	and.l	d0,d3
	bne.s	.error
	move.l	(a1)+,d3
	move.l	(a1)+,d2
	and.l	d0,d3
	and.l	d0,d2
	lsl.l	#1,d3
	or.l	d2,d3
	lea	0(a0,d1.w),a3
	moveq	#127,d4
.data
	move.l	$200(a1),d1
	move.l	(a1)+,d2
; data checksum and decoding in one go
	eor.l	d1,d3
	eor.l	d2,d3
	and.l	d0,d1
	and.l	d0,d2
	lsl.l	#1,d2
	or.l	d1,d2
	move.l	d2,(a3)+
	dbf	d4,.data
	and.l	d0,d3
	bne.s	.error
	lea	$1fe(a1),a1
	dbf	d7,.loop2
.loop6
	movem.l	(sp)+,d0-d7/a0-a4
	rts
.error
	subq.w	#1,Retries
	beq.s	.giveUp
	bsr.w	SeekTrack0			; back to track 0 and try again
	bsr.w	SeekTrack
	bra.w	.loop
.giveUp
	move.w	#$fff,CUSTOM+COLOR00
	move.w	#1,ReadError
	bra.w	.loop6
ReadError:					; 1 = gave up
	dc.w	0
Retries:
	dc.w	0
CurTrack:					; the head is here. 1 is a lie to force a seek
	dc.w	$0001
WantTrack:
	dc.w	0
Drive:						; always 0: df0
	dc.w	0
Side:
	dc.w	0
BufferPtr:
	dc.l	0
LoadEnd:					; not used
	dc.w	$0000,$0000,$ffff
