*----------------------------------------------------------------------
* ACIDPlayer.s - the music player
*----------------------------------------------------------------------

*============================================================================
* AC1D PLAYER.  Plays modules packed with the AC1D-DC1A packer. Patterns are
* stored per channel with empty rows run-length coded and notes in 3 bytes
* (2 without a parameter), which takes a lot less memory than a normal
* ProTracker module - and it needs no depacking before it can play.
*
* Jump table
*============================================================================
MusicPlayer:
	bra.w	pHook				; init and hook into the vertical blank

MusicUnhook:
	bra.w	pUnhook

MusicInit:
	bra.w	pInit				; a0 = module, d0 = start position

MusicPlay:
	bra.w	pPlay				; call once per frame

MusicStop:
	bra.w	pStop

MusicFade:
	bra.w	pFade				; d0 = speed

MusicGetMask:
	bra.w	pGetMask

MusicSetMask:
	bra.w	pSetMask			; d0 = channels

MusicStatus:
	bra.w	pStatus

MusicInfo:
	bra.w	pInfo				; a0 = buffer for channel info (for equalizers)

*----------------------------------------------------------------------------
* Only used when the player runs alone, without the demo system.
*----------------------------------------------------------------------------
pHook:
	bsr.s	pInit
	lea	OldVector(pc),a0
	move.l	VEC_LEVEL3.w,2(a0)
	lea	OwnIrq(pc),a0
	move.l	a0,VEC_LEVEL3.w
	rts

pUnhook:
	lea	OldVector(pc),a0
	move.l	2(a0),VEC_LEVEL3.w
	bsr.w	pStop
	rts

OwnIrq:
	move.l	d0,-(sp)
	move.w	CUSTOM+INTREQR,d0
	andi.w	#$20,d0
	beq.s	.skip
	bsr.w	pPlay
.skip
	move.l	(sp)+,d0

OldVector:
	jmp	$10000				; the address of the old handler goes here

*----------------------------------------------------------------------------
* Prepare a module.
*----------------------------------------------------------------------------
pInit:
	movem.l	d1-d7/a0-a6,-(sp)
	andi.w	#$ff,d0
	move.w	d0,-(sp)
	lea	MusicVars(pc),a6
	clr.w	Playing(a6)
	move.l	a0,Song(a6)
	move.l	a0,a1
	add.l	4(a0),a1
	lea	8(a0),a2			; 31 samples: length, finetune+volume, loop start, loop length
	lea	SampleTable(pc),a3
	move.w	#31,d7				; 32 rounds - one too many, but who cares
.loop
	movem.l	Zeroes(pc),d0-d6		; 16 free bytes at the end of this routine: d0-d6 = 0
	move.w	(a2)+,d0
	move.w	(a2)+,d1
	move.w	d1,d4
	andi.w	#$7f,d1
	lsr.w	#8,d4
	andi.w	#$f,d4
	move.w	(a2)+,d2
	move.w	(a2)+,d3
	move.l	a1,a4
	add.w	d2,d2
	add.l	d2,a4
	move.l	a1,(a3)+
	move.w	d0,(a3)+
	move.l	a4,(a3)+
	move.w	d3,(a3)+
	move.w	d1,(a3)+
	move.w	d4,(a3)+
	add.w	d0,d0
	add.l	d0,a1
	dbf	d7,.loop
	lea	$300(a0),a1
	move.l	a1,PosTable(a6)
	lea	$380(a0),a1			; pattern data
	move.l	a1,PattData(a6)
	lea	$100(a0),a1
	move.l	a1,PattTable(a6)
	move.w	2(a0),d0
; The offsets in the module must be changed to addresses only once, so the
; AC1D mark is replaced by D1CA when it is done!
	cmp.w	#$ac1d,d0
	bne.s	.skip
	move.w	#$d1ca,2(a0)			; from now on it's "relocated"
	move.w	#127,d7
.loop2
	tst.l	(a1)
	beq.s	.skip
	move.l	(a1),a2
	add.l	a0,a2
	move.l	a2,(a1)+
	move.l	a2,d0
	addi.l	#12,d0
	move.l	(a2),d1
	add.l	d0,d1
	move.l	d1,(a2)
	move.l	4(a2),d1
	add.l	d0,d1
	move.l	d1,4(a2)
	move.l	8(a2),d1
	add.l	d0,d1
	move.l	d1,8(a2)
	dbf	d7,.loop2
.skip
	moveq	#0,d0
	move.w	d0,FadeOn(a6)
	move.w	d0,FadeVol(a6)
	move.w	d0,BreakFlag(a6)
	move.w	d0,TrigFlag(a6)
	move.w	d0,Tick(a6)
	move.w	d0,CurRow(a6)
	move.w	d0,LoopCount(a6)
	move.b	0(a0),d0
	move.w	d0,SongLen(a6)
	move.b	1(a0),d0
	cmp.w	#127,d0
	blt.s	.skip2
	moveq	#0,d0
.skip2
	move.w	d0,SongRestart(a6)
	move.w	#6,Speed(a6)
	move.w	#15,ChanMask(a6)
	move.w	#-1,JumpPos(a6)
	move.w	(sp)+,d7
	move.w	d7,SongPos(a6)
	move.l	PosTable(a6),a1
	moveq	#0,d0
	move.b	0(a1,d7.w),d0
	move.w	d0,CurPatt(a6)
	add.w	d0,d0
	add.w	d0,d0
	move.l	PattTable(a6),a1
	add.w	d0,a1
	move.l	(a1),d0
	move.l	d0,a1
	addi.l	#12,d0
	lea	Periods(pc),a4			; -> period table without finetune
	lea	Channel1(pc),a0
	move.l	d0,ch_Patt(a0)
	clr.w	ch_Packed(a0)
	move.w	#-1,ch_Instr(a0)
	move.l	a4,ch_Periods(a0)
	lea	Channel2(pc),a0
	move.l	(a1)+,ch_Patt(a0)
	clr.w	ch_Packed(a0)
	move.w	#-1,ch_Instr(a0)
	move.l	a4,ch_Periods(a0)
	lea	Channel3(pc),a0
	move.l	(a1)+,ch_Patt(a0)
	clr.w	ch_Packed(a0)
	move.w	#-1,ch_Instr(a0)
	move.l	a4,ch_Periods(a0)
	lea	Channel4(pc),a0
	move.l	(a1)+,ch_Patt(a0)
	clr.w	ch_Packed(a0)
	move.w	#-1,ch_Instr(a0)
	move.l	a4,ch_Periods(a0)
	move.w	#$f,CUSTOM+DMACON		; disable AUD0+AUD1+AUD2+AUD3
	move.w	#$ff,CUSTOM+ADKCON		; no modulation please
	bset.b	#1,CIAAPRA			; filter off
	clr.w	CUSTOM+AUD0VOL
	clr.w	CUSTOM+AUD1VOL
	clr.w	CUSTOM+AUD2VOL
	clr.w	CUSTOM+AUD3VOL
	move.w	#-1,Playing(a6)
	moveq	#0,d0
	move.w	SongLen(a6),d0
	movem.l	(sp)+,d1-d7/a0-a6
	rts
Zeroes:
	ds.w	16

pStop:
	move.l	a6,-(sp)
	lea	MusicVars(pc),a6
	clr.w	Playing(a6)
	move.w	#$f,CUSTOM+DMACON		; disable AUD0+AUD1+AUD2+AUD3
	clr.w	CUSTOM+AUD0VOL
	clr.w	CUSTOM+AUD1VOL
	clr.w	CUSTOM+AUD2VOL
	clr.w	CUSTOM+AUD3VOL
	move.l	(sp)+,a6
	rts

pGetMask:
	move.l	a6,-(sp)
	lea	MusicVars(pc),a6
	move.w	ChanMask(a6),d0
	eori.w	#$f,d0
	move.l	(sp)+,a6
	rts

pSetMask:
	move.l	a6,-(sp)
	lea	MusicVars(pc),a6
	andi.w	#$f,d0
	move.w	d0,CUSTOM+DMACON
	eori.w	#$f,d0
	move.w	d0,ChanMask(a6)
	move.l	(sp)+,a6
	rts

pStatus:
	move.l	a6,-(sp)
	lea	MusicVars(pc),a6
	move.w	Playing(a6),d0
	move.l	(sp)+,a6
	rts

*----------------------------------------------------------------------------
* Copy period, note, command ... of all four channels for the main program.
*----------------------------------------------------------------------------
pInfo:
	movem.l	a0/a4/a6,-(sp)
	move.l	a0,a4
	lea	Channel1(pc),a0
	move.l	ch_Period(a0),(a4)+
	move.l	ch_RowNote(a0),(a4)+
	move.l	ch_Cmd(a0),(a4)+
	clr.l	(a4)+
	lea	Channel2(pc),a0
	move.l	ch_Period(a0),(a4)+
	move.l	ch_RowNote(a0),(a4)+
	move.l	ch_Cmd(a0),(a4)+
	clr.l	(a4)+
	lea	Channel3(pc),a0
	move.l	ch_Period(a0),(a4)+
	move.l	ch_RowNote(a0),(a4)+
	move.l	ch_Cmd(a0),(a4)+
	clr.l	(a4)+
	lea	Channel4(pc),a0
	move.l	ch_Period(a0),(a4)+
	move.l	ch_RowNote(a0),(a4)+
	move.l	ch_Cmd(a0),(a4)+
	clr.l	(a4)+
	lea	MusicVars(pc),a6
	move.w	NewNotes(a6),(a4)+
	move.w	TrigFlag(a6),(a4)+
	move.w	CurRow(a6),(a4)+
	move.w	CurPatt(a6),(a4)+
	move.w	SongPos(a6),(a4)+
	move.w	LoopCount(a6),(a4)
	movem.l	(sp)+,a0/a4/a6
	rts

pFade:
	move.l	a6,-(sp)
	lea	MusicVars(pc),a6
	andi.w	#$3f,d0
	move.w	d0,FadeSpeed(a6)
	move.w	d0,FadeCnt(a6)
	move.w	#-1,FadeOn(a6)
	clr.w	FadeVol(a6)
	move.l	(sp)+,a6
	rts

*----------------------------------------------------------------------------
* One frame of music.
*----------------------------------------------------------------------------
pPlay:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	MusicVars(pc),a6
	tst.w	FadeOn(a6)
	beq.s	.skip
	bsr.w	DoFade
.skip
	tst.w	Playing(a6)
	beq.w	.exit
; effects that run on every frame
	move.w	ChanMask(a6),d7
	btst.l	#0,d7
	beq.s	.skip2
	lea	Channel1(pc),a0
	bsr.w	DoEffects
.skip2
	btst.l	#1,d7
	beq.s	.skip3
	lea	Channel2(pc),a0
	bsr.w	DoEffects
.skip3
	btst.l	#2,d7
	beq.s	.skip4
	lea	Channel3(pc),a0
	bsr.w	DoEffects
.skip4
	btst.l	#3,d7
	beq.s	.skip5
	lea	Channel4(pc),a0
	bsr.w	DoEffects
; Notes are started one frame after they were read. That way the DMA can be
; switched off, and on again, without a busy wait of hundreds of cycles.
.skip5
	tst.w	TrigFlag(a6)
	beq.s	.skip6
	clr.w	TrigFlag(a6)
	bsr.w	Trigger
	bra.w	.tick
.skip6
	tst.w	Tick(a6)
	beq.s	.newRow
	bra.w	.tick
.newRow
	lea	SampleTable(pc),a3
	clr.w	NewNotes(a6)
	lea	Channel1(pc),a0
	bsr.w	ReadRow
	lea	Channel2(pc),a0
	bsr.w	ReadRow
	lea	Channel3(pc),a0
	bsr.w	ReadRow
	lea	Channel4(pc),a0
	bsr.w	ReadRow
	move.w	NewNotes(a6),TrigMask(a6)
	move.w	#-1,TrigFlag(a6)
	move.w	Speed(a6),Tick(a6)
	tst.w	BreakFlag(a6)
	beq.s	.nextRow
	clr.w	BreakFlag(a6)
	tst.w	JumpPos(a6)
	bmi.s	.nextPatt
	move.w	JumpPos(a6),d0
	move.w	#-1,JumpPos(a6)
	bra.s	.setPatt
.nextRow
	addq.w	#1,CurRow(a6)
	cmpi.w	#64,CurRow(a6)			; 64 rows per pattern
	bne.s	.tick
.nextPatt
	moveq	#0,d0
	move.w	SongPos(a6),d0
	addq.w	#1,d0
	cmp.w	SongLen(a6),d0
	bne.s	.setPatt
	addq.w	#1,LoopCount(a6)
	move.w	SongRestart(a6),d0
.setPatt
	move.w	d0,SongPos(a6)
	move.l	PosTable(a6),a1			; position -> pattern -> 4 track pointers
	move.b	0(a1,d0.w),d0
	move.w	d0,CurPatt(a6)
	add.w	d0,d0
	add.w	d0,d0
	move.l	PattTable(a6),a1
	add.w	d0,a1
	move.l	(a1),d0
	move.l	d0,a1
	addi.l	#12,d0
	lea	Channel1(pc),a0
	move.l	d0,ch_Patt(a0)
	clr.w	ch_Packed(a0)
	lea	Channel2(pc),a0
	move.l	(a1)+,ch_Patt(a0)
	clr.w	ch_Packed(a0)
	lea	Channel3(pc),a0
	move.l	(a1)+,ch_Patt(a0)
	clr.w	ch_Packed(a0)
	lea	Channel4(pc),a0
	move.l	(a1)+,ch_Patt(a0)
	clr.w	ch_Packed(a0)
	clr.w	CurRow(a6)
.tick
	subq.w	#1,Tick(a6)
.exit
	movem.l	(sp)+,d0-d7/a0-a6
	rts

*----------------------------------------------------------------------------
* Read one row of a channel.
*----------------------------------------------------------------------------
ReadRow:
	moveq	#0,d0
	move.w	d0,ch_Slide(a0)
	move.w	d0,ch_ArpOn(a0)
	move.w	d0,ch_VibOn(a0)
	move.w	d0,ch_PortaOn(a0)
	move.w	d0,ch_VibDelta(a0)
	move.w	d0,ch_VolSlide(a0)
	move.w	d0,ch_Fine(a0)
	move.w	d0,ch_Retrig(a0)
	move.w	d0,ch_RowInstr(a0)
	move.w	d0,ch_Cmd(a0)
	move.w	d0,ch_Param(a0)
	subq.w	#1,d0
	move.w	d0,ch_FirstTick(a0)
	move.w	#63,ch_RowNote(a0)
	tst.w	ch_Packed(a0)			; in the middle of empty rows?
	bne.w	EmptyRows
	move.l	ch_Patt(a0),a5
	move.b	(a5),d0
	btst.l	#7,d0				; bit 7 = a number of empty rows follows
	bne.w	StartEmpty
	move.l	ch_Periods(a0),a4
	move.w	#3,NoteSize(a6)			; 3 bytes per note ...
	moveq	#0,d0
	move.b	1(a5),d0
	lsr.w	#4,d0
	move.b	(a5),d1
	andi.b	#$40,d1
	lsr.b	#2,d1
	or.b	d1,d0
	tst.w	d0
	beq.s	.effect
	move.w	d0,ch_Instr(a0)
	move.w	d0,ch_RowInstr(a0)
	subq.w	#1,d0
	lsl.w	#4,d0
	move.w	$c(a3,d0.w),ch_Volume(a0)
	moveq	#0,d1
	move.w	$e(a3,d0.w),d1
	lsl.w	#7,d1				; finetune: 128 bytes of periods each
	lea	Periods(pc),a4
	add.l	d1,a4
	move.l	a4,ch_Periods(a0)
	move.b	(a5),d1
	andi.w	#$3f,d1
	cmp.w	#63,d1				; note $3f = none, only a new instrument
	bne.s	.effect
	move.l	ch_Audio(a0),a1
	move.w	$a(a3,d0.w),4(a1)
	move.l	6(a3,d0.w),(a1)
.effect
	move.b	1(a5),d0
	andi.w	#$f,d0
	moveq	#0,d1
	move.b	2(a5),d1
	move.w	d0,ch_Cmd(a0)
	move.w	d1,ch_Param(a0)
	lea	CmdTable(pc),a1
	add.w	d0,d0
	add.w	d0,d0
	jmp	0(a1,d0.w)			; run command 0-F

*----------------------------------------------------------------------------
* Command table. Every entry is a 4 byte bra.w.
*----------------------------------------------------------------------------
CmdTable:
	bra.w	CmdArpeggio
	dc.w	$6000,$005e,$6000,$0064,$6000,$0068,$6000,$00aa
	dc.w	$6000,$00d8,$6000,$00dc,$6000,$00e0,$6000,$00ea
	dc.w	$6000,$020c,$6000,$00ea,$6000,$0108,$6000,$0116
	dc.w	$6000,$0124,$6000,$0142,$6000,$0126

CmdArpeggio:
	tst.w	d1				; 0
	beq.w	CmdDone
	move.w	d1,d2
	andi.w	#$f,d1
	lsr.w	#4,d2
	move.w	d1,ch_ArpHi(a0)
	move.w	d2,ch_ArpLo(a0)
	move.w	#-1,ch_ArpOn(a0)
	clr.w	ch_ArpCnt(a0)
	bra.w	CmdDone

CmdSlideUp:
	neg.w	d1				; 1
	move.w	d1,ch_Slide(a0)
	bra.w	CmdDone

CmdSlideDown:
	move.w	d1,ch_Slide(a0)			; 2
	bra.w	CmdDone

CmdPorta:
	move.b	(a5),d0				; 3
	andi.w	#$3f,d0
	cmp.w	#63,d0
	beq.s	.skip2
	move.w	d0,ch_Note(a0)
	move.w	d0,ch_RowNote(a0)
	add.w	d0,d0
	move.w	0(a4,d0.w),d0
	move.w	d0,ch_PortaTo(a0)
	tst.w	d1
	beq.s	.skip4
	sub.w	ch_Period(a0),d0
	bpl.s	.skip
	neg.w	d1
.skip
	move.w	d1,ch_PortaSpd(a0)
	bra.s	.skip4
.skip2
	tst.w	ch_PortaSpd(a0)
	bpl.s	.skip3
	neg.w	d1
.skip3
	move.w	d1,ch_PortaSpd(a0)
.skip4
	move.w	#-1,ch_PortaOn(a0)
	bra.w	NextNote

CmdVibrato:
	move.w	#-1,ch_VibOn(a0)		; 4
	tst.w	d1
	beq.w	CmdDone
	move.w	d1,d2
	andi.w	#$f0,d2
	lsr.w	#4,d2
	andi.w	#$f,d1
	lea	VibDepth(pc),a1
	add.w	d1,d1
	move.w	0(a1,d1.w),d1
	move.w	d1,ch_VibDepth(a0)
	move.w	d2,ch_VibSpeed(a0)
	clr.w	ch_VibPos(a0)
	bra.w	CmdDone

CmdPortaVol:
	move.w	#-1,ch_PortaOn(a0)		; 5
	bra.s	CmdVolSlide

CmdVibVol:
	move.w	#-1,ch_VibOn(a0)		; 6
	bra.s	CmdVolSlide

CmdNone:
	move.w	#2,NoteSize(a6)			; 7 (tremolo): not supported, means "no parameter byte"
	clr.w	ch_Param(a0)
	bra.w	CmdDone

CmdStop:
	bsr.w	pStop				; 8: stop the music
	bra.w	CmdDone

CmdVolSlide:
	move.w	#-1,d7				; A
	cmp.w	#16,d1
	blt.s	.skip
	move.w	#1,d7
	lsr.w	#4,d1
	bra.s	.skip2
.skip
	andi.w	#$f,d1
.skip2
	move.w	d1,ch_VolSpeed(a0)
	move.w	d7,ch_VolSlide(a0)
	bra.w	CmdDone

CmdJump:
	move.w	#-1,BreakFlag(a6)		; B
	move.w	d1,JumpPos(a6)
	addq.w	#1,LoopCount(a6)
	bra.w	CmdDone

CmdVolume:
	cmp.w	#64,d1				; C
	ble.s	.skip
	move.w	#64,d1
.skip
	move.w	d1,ch_Volume(a0)
	bra.w	CmdDone

CmdBreak:
	move.w	#-1,BreakFlag(a6)		; D
	bra.w	CmdDone

CmdSpeed:
	cmp.w	#1,d1				; F
	bgt.s	.skip
	tst.w	d1
	beq.w	CmdDone
	move.w	#2,d1
.skip
	move.w	d1,Speed(a6)
	bra.w	CmdDone

CmdExtended:
	move.w	d1,d0				; E
	andi.w	#$f,d1
	lsr.w	#4,d0
	lea	ExtTable(pc),a1
	add.w	d0,d0
	add.w	d0,d0
	jmp	0(a1,d0.w)

ExtTable:
	bra.w	ExtFilter
	dc.w	$6000,$0052,$6000,$005c,$6000,$0094,$6000,$0090
	dc.w	$6000,$008c,$6000,$0088,$6000,$0084,$6000,$0080
	dc.w	$6000,$004c,$6000,$0056,$6000,$0064,$6000,$0070
	dc.w	$6000,$006c,$6000,$0068,$6000,$0064

ExtFilter:
	tst.w	d1				; E0: filter on/off
	bne.s	.skip
	bclr.b	#1,CIAAPRA
	bra.s	CmdDone
.skip
	bset.b	#1,CIAAPRA
	bra.s	CmdDone

ExtFineUp:
	neg.w	d1				; E1
	move.w	d1,ch_Slide(a0)
	move.w	#-1,ch_Fine(a0)
	bra.s	CmdDone

ExtFineDown:
	move.w	d1,ch_Slide(a0)			; E2
	move.w	#-1,ch_Fine(a0)
	bra.s	CmdDone

ExtRetrig:
	tst.w	d1				; E9
	beq.s	CmdDone
	move.w	d1,ch_Retrig(a0)
	move.w	d1,ch_RetrCnt(a0)
	bra.s	CmdDone

ExtVolUp:
	move.w	d1,ch_VolSpeed(a0)		; EA
	move.w	#1,ch_VolSlide(a0)
	move.w	#-1,ch_Fine(a0)
	bra.s	CmdDone

ExtVolDown:
	move.w	d1,ch_VolSpeed(a0)		; EB
	move.w	#-1,ch_VolSlide(a0)
	move.w	#-1,ch_Fine(a0)

CmdDone:
	move.b	(a5),d0
	andi.w	#$3f,d0
	move.w	d0,ch_RowNote(a0)		; note $3f = no note
	cmp.w	#63,d0
	beq.s	NextNote
	bsr.s	SetNote

NextNote:
	moveq	#0,d0
	move.w	NoteSize(a6),d0
	add.l	d0,a5
	move.l	a5,ch_Patt(a0)
	rts

EmptyRows:
	move.w	ch_SkipRows(a0),d0
	cmp.w	#1,d0
	bne.s	.skip
	clr.w	ch_SkipRows(a0)
	clr.w	ch_Packed(a0)
	bra.s	.skip2
.skip
	subq.l	#1,d0
	move.w	d0,ch_SkipRows(a0)
.skip2
	rts

StartEmpty:
	andi.w	#$7f,d0
	cmp.w	#1,d0
	beq.s	.skip
	subq.l	#1,d0
	move.w	d0,ch_SkipRows(a0)
	move.w	#-1,ch_Packed(a0)
.skip
	addq.l	#1,a5
	move.l	a5,ch_Patt(a0)
	rts

*----------------------------------------------------------------------------
* Set a new note: period, and an entry in the trigger table.
*----------------------------------------------------------------------------
SetNote:
	move.w	d0,ch_Note(a0)
	add.w	d0,d0
	move.w	0(a4,d0.w),d0
	move.w	d0,ch_Period(a0)
	move.w	ch_DmaBit(a0),d0
	and.w	ChanMask(a6),d0			; channel switched off by the main program?
	beq.s	.skip
	move.w	ch_Instr(a0),d0
	subq.w	#1,d0
	lsl.w	#4,d0
	move.w	ch_DmaBit(a0),d1
	or.w	d1,NewNotes(a6)
	moveq	#0,d1
	move.w	ch_TrigOff(a0),d1
	lea	TrigTable(pc),a1
	add.l	d1,a1
	move.l	0(a3,d0.w),(a1)+
	move.w	4(a3,d0.w),(a1)+
	move.l	6(a3,d0.w),(a1)+
	move.w	$a(a3,d0.w),(a1)+
.skip
	rts

*----------------------------------------------------------------------------
* Start the notes that were read in the last frame: DMA off, wait a bit, new
* pointers, DMA on, wait, then the loop pointers for the second round.
*----------------------------------------------------------------------------
Trigger:
	move.w	TrigMask(a6),d6
	clr.w	TrigMask(a6)
	move.w	d6,d7
	ori.w	#$8000,d7
	move.w	d6,CUSTOM+DMACON
	move.w	#6,d1				; 7 raster lines
.loop
	bsr.w	WaitLine
	dbf	d1,.loop
	lea	TrigTable(pc),a1
	btst.l	#0,d6
	beq.s	.skip
	move.w	4(a1),CUSTOM+AUD0LEN
	move.l	(a1),CUSTOM+AUD0LC
.skip
	lea	$c(a1),a1
	btst.l	#1,d6
	beq.s	.skip2
	move.w	4(a1),CUSTOM+AUD1LEN
	move.l	(a1),CUSTOM+AUD1LC
.skip2
	lea	$c(a1),a1
	btst.l	#2,d6
	beq.s	.skip3
	move.w	4(a1),CUSTOM+AUD2LEN
	move.l	(a1),CUSTOM+AUD2LC
.skip3
	lea	$c(a1),a1
	btst.l	#3,d6
	beq.s	.skip4
	move.w	4(a1),CUSTOM+AUD3LEN
	move.l	(a1),CUSTOM+AUD3LC
.skip4
	nop
	bsr.s	WaitLine
	move.w	d7,CUSTOM+DMACON
	bsr.s	WaitLine
	lea	TrigTable(pc),a1
	lea	6(a1),a1
	btst.l	#0,d6
	beq.s	.skip5
	move.w	4(a1),CUSTOM+AUD0LEN
	move.l	(a1),CUSTOM+AUD0LC
.skip5
	lea	$c(a1),a1
	btst.l	#1,d6
	beq.s	.skip6
	move.w	4(a1),CUSTOM+AUD1LEN
	move.l	(a1),CUSTOM+AUD1LC
.skip6
	lea	$c(a1),a1
	btst.l	#2,d6
	beq.s	.skip7
	move.w	4(a1),CUSTOM+AUD2LEN
	move.l	(a1),CUSTOM+AUD2LC
.skip7
	lea	$c(a1),a1
	btst.l	#3,d6
	beq.s	.skip8
	move.w	4(a1),CUSTOM+AUD3LEN
	move.l	(a1),CUSTOM+AUD3LC
.skip8
	rts

WaitLine:
	move.b	CUSTOM+VHPOSR,d0
.loop
	cmp.b	CUSTOM+VHPOSR,d0
	beq.s	.loop
	rts

*----------------------------------------------------------------------------
* Effects of one channel for this frame, then period and volume to Paula.
*----------------------------------------------------------------------------
DoEffects:
	move.l	ch_Periods(a0),a4
	tst.w	ch_FirstTick(a0)
	beq.s	.skip
	clr.w	ch_FirstTick(a0)
	bra.w	.arpeggio
.skip
	tst.w	ch_Slide(a0)
	beq.s	.skip2
	move.w	ch_Period(a0),d0
	add.w	ch_Slide(a0),d0
	move.w	d0,ch_Period(a0)
	tst.w	ch_Fine(a0)
	beq.s	.skip2
	clr.w	ch_Slide(a0)
.skip2
	tst.w	ch_PortaOn(a0)
	beq.s	.skip4
	move.w	ch_Period(a0),d0
	add.w	ch_PortaSpd(a0),d0
	move.w	d0,ch_Period(a0)
	move.w	ch_PortaTo(a0),d0
	tst.w	ch_PortaSpd(a0)
	bmi.s	.skip3
	cmp.w	ch_Period(a0),d0
	bge.s	.skip4
	move.w	d0,ch_Period(a0)
	clr.w	ch_PortaOn(a0)
	bra.s	.skip4
.skip3
	cmp.w	ch_Period(a0),d0
	ble.s	.skip4
	move.w	d0,ch_Period(a0)
	clr.w	ch_PortaOn(a0)
.skip4
	tst.w	ch_VolSlide(a0)
	beq.s	.arpeggio
	tst.w	ch_VolSlide(a0)
	bmi.s	.skip6
	move.w	ch_Volume(a0),d0
	move.w	ch_VolSpeed(a0),d1
	add.w	d1,d0
	cmp.w	#64,d0
	ble.s	.skip5
	move.w	#64,d0
.skip5
	move.w	d0,ch_Volume(a0)
	bra.s	.skip8
.skip6
	move.w	ch_Volume(a0),d0
	move.w	ch_VolSpeed(a0),d1
	sub.w	d1,d0
	bpl.s	.skip7
	clr.w	d0
	move.w	#0,d0
.skip7
	move.w	d0,ch_Volume(a0)
.skip8
	tst.w	ch_Fine(a0)
	beq.s	.arpeggio
	clr.w	ch_VolSlide(a0)
.arpeggio
	tst.w	ch_ArpOn(a0)
	beq.s	.vibrato
	move.w	ch_ArpCnt(a0),d0
	addq.w	#1,d0
	move.w	d0,ch_ArpCnt(a0)
	cmp.w	#3,d0				; three steps: note, note+x, note+y
	bne.s	.skip9
	moveq	#0,d0
	move.w	d0,ch_ArpCnt(a0)
	bra.s	.vibrato
.skip9
	move.l	ch_ArpHi(a0),d1
	move.w	d1,d0
	swap	d1
	move.l	d1,ch_ArpHi(a0)
	add.w	ch_Note(a0),d0
	add.w	d0,d0
	move.w	0(a4,d0.w),d0
	move.w	d0,ch_Period(a0)
.vibrato
	tst.w	ch_VibOn(a0)
	beq.s	.retrig
	move.w	ch_VibDepth(a0),d2
	beq.s	.retrig
	move.w	ch_VibPos(a0),d0
	lea	VibSine(pc),a1
	move.b	0(a1,d0.w),d1
	ext.w	d1
	ext.l	d1
	divs.w	d2,d1
	neg.w	d1
	move.w	d1,ch_VibDelta(a0)
	add.w	ch_VibSpeed(a0),d0
	cmp.w	#63,d0
	ble.s	.skip10
	moveq	#0,d0
.skip10
	move.w	d0,ch_VibPos(a0)
.retrig
	tst.w	ch_Retrig(a0)
	beq.s	.toPaula
	subq.w	#1,ch_RetrCnt(a0)
	tst.w	ch_RetrCnt(a0)
	bne.s	.toPaula
	move.w	ch_Retrig(a0),ch_RetrCnt(a0)
	tst.w	Tick(a6)
	beq.s	.toPaula
	move.w	ch_DmaBit(a0),d0
	or.w	d0,TrigMask(a6)
	move.w	#-1,TrigFlag(a6)
.toPaula
	move.l	ch_Audio(a0),a1
	move.w	ch_Volume(a0),d0
	move.w	FadeVol(a6),d1
	sub.w	d1,d0				; volume minus fade
	bpl.s	.skip11
	clr.w	d0
.skip11
	move.w	d0,8(a1)
	move.w	ch_Period(a0),d0
	add.w	ch_VibDelta(a0),d0
	move.w	d0,6(a1)
	rts

*----------------------------------------------------------------------------
* Fade out: one volume step every FadeSpeed frames.
*----------------------------------------------------------------------------
DoFade:
	tst.w	FadeCnt(a6)
	bne.s	.skip
	move.w	FadeSpeed(a6),FadeCnt(a6)
	addq.w	#1,FadeVol(a6)
	cmpi.w	#65,FadeVol(a6)
	bne.s	.skip2
	move.w	#$f,CUSTOM+DMACON		; disable AUD0+AUD1+AUD2+AUD3
	moveq	#0,d0
	move.w	d0,CUSTOM+AUD0VOL
	move.w	d0,CUSTOM+AUD1VOL
	move.w	d0,CUSTOM+AUD2VOL
	move.w	d0,CUSTOM+AUD3VOL
	move.w	d0,FadeOn(a6)
	move.w	d0,Playing(a6)
.skip
	subq.w	#1,FadeCnt(a6)
.skip2
	rts
MusicVars:
	ds.w	28
Channel1:
	dc.w	$0000,$0000,$00df,$f0a0,$0000,$0000,$0001,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000
Channel2:
	dc.w	$0000,$0000,$00df,$f0b0,$0000,$0000,$0002,$000c
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000
Channel3:
	dc.w	$0000,$0000,$00df,$f0c0,$0000,$0000,$0004,$0018
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000
Channel4:
	dc.w	$0000,$0000,$00df,$f0d0,$0000,$0000,$0008,$0024
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000

*----------------------------------------------------------------------------
* Periods for 16 finetunes, 63 notes each.
*----------------------------------------------------------------------------
Periods:
	dc.w	$06b0,$0650,$05f4,$05a0,$054c,$0500,$04b8,$0474,$0434
	dc.w	$03f8,$03c0,$038a,$0358,$0328,$02fa,$02d0,$02a6,$0280
	dc.w	$025c,$023a,$021a,$01fc,$01e0,$01c5,$01ac,$0194,$017d
	dc.w	$0168,$0153,$0140,$012e,$011d,$010d,$00fe,$00f0,$00e2
	dc.w	$00d6,$00ca,$00be,$00b4,$00aa,$00a0,$0097,$008f,$0087
	dc.w	$007f,$0078,$0071,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$06a4,$0644,$05ea,$0596,$0544,$04fa,$04b2,$046e
	dc.w	$042e,$03f2,$03ba,$0384,$0352,$0322,$02f5,$02cb,$02a2
	dc.w	$027d,$0259,$0237,$0217,$01f9,$01dd,$01c2,$01a9,$0191
	dc.w	$017b,$0165,$0151,$013e,$012c,$011c,$010c,$00fd,$00ef
	dc.w	$00e1,$00d5,$00c9,$00bd,$00b3,$00a9,$009f,$0096,$008e
	dc.w	$0086,$007e,$0077,$0071,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0698,$0638,$05e0,$058a,$053c,$04f0,$04aa
	dc.w	$0466,$0428,$03ec,$03b4,$037e,$034c,$031c,$02f0,$02c5
	dc.w	$029e,$0278,$0255,$0233,$0214,$01f6,$01da,$01bf,$01a6
	dc.w	$018e,$0178,$0163,$014f,$013c,$012a,$011a,$010a,$00fb
	dc.w	$00ed,$00e0,$00d3,$00c7,$00bc,$00b1,$00a7,$009e,$0095
	dc.w	$008d,$0085,$007d,$0076,$0070,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$068c,$062e,$05d4,$0580,$0532,$04e8
	dc.w	$04a0,$045e,$0420,$03e4,$03ac,$0378,$0346,$0317,$02ea
	dc.w	$02c0,$0299,$0274,$0250,$022f,$0210,$01f2,$01d6,$01bc
	dc.w	$01a3,$018b,$0175,$0160,$014c,$013a,$0128,$0118,$0108
	dc.w	$00f9,$00eb,$00de,$00d1,$00c6,$00bb,$00b0,$00a6,$009d
	dc.w	$0094,$008c,$0084,$007d,$0076,$006f,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0680,$0622,$05ca,$0576,$0528
	dc.w	$04de,$0498,$0456,$0418,$03de,$03a6,$0372,$0340,$0311
	dc.w	$02e5,$02bb,$0294,$026f,$024c,$022b,$020c,$01ef,$01d3
	dc.w	$01b9,$01a0,$0188,$0172,$015e,$014a,$0138,$0126,$0116
	dc.w	$0106,$00f7,$00e9,$00dc,$00d0,$00c4,$00b9,$00af,$00a5
	dc.w	$009c,$0093,$008b,$0083,$007c,$0075,$006e,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0674,$0616,$05c0,$056c
	dc.w	$051e,$04d6,$0490,$044e,$0410,$03d6,$039e,$036a,$033a
	dc.w	$030b,$02e0,$02b6,$028f,$026b,$0248,$0227,$0208,$01eb
	dc.w	$01cf,$01b5,$019d,$0186,$0170,$015b,$0148,$0135,$0124
	dc.w	$0114,$0104,$00f5,$00e8,$00db,$00ce,$00c3,$00b8,$00ae
	dc.w	$00a4,$009b,$0092,$008a,$0082,$007b,$0074,$006d,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0668,$060c,$05b4
	dc.w	$0562,$0516,$04cc,$0488,$0446,$0408,$03ce,$0398,$0364
	dc.w	$0334,$0306,$02da,$02b1,$028b,$0266,$0244,$0223,$0204
	dc.w	$01e7,$01cc,$01b2,$019a,$0183,$016d,$0159,$0145,$0133
	dc.w	$0122,$0112,$0102,$00f4,$00e6,$00d9,$00cd,$00c1,$00b7
	dc.w	$00ac,$00a3,$009a,$0091,$0089,$0081,$007a,$0073,$006d
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$065c,$0600
	dc.w	$05aa,$0558,$050c,$04c4,$047e,$043e,$0402,$03c8,$0392
	dc.w	$035e,$032e,$0300,$02d5,$02ac,$0286,$0262,$023f,$021f
	dc.w	$0201,$01e4,$01c9,$01af,$0197,$0180,$016b,$0156,$0143
	dc.w	$0131,$0120,$0110,$0100,$00f2,$00e4,$00d8,$00cc,$00c0
	dc.w	$00b5,$00ab,$00a1,$0098,$0090,$0088,$0080,$0079,$0072
	dc.w	$006c,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0716
	dc.w	$06b0,$0650,$05f4,$05a0,$054c,$0500,$04b8,$0474,$0434
	dc.w	$03f8,$03c0,$038b,$0358,$0328,$02fa,$02d0,$02a6,$0280
	dc.w	$025c,$023a,$021a,$01fc,$01e0,$01c5,$01ac,$0194,$017d
	dc.w	$0168,$0153,$0140,$012e,$011d,$010d,$00fe,$00f0,$00e2
	dc.w	$00d6,$00ca,$00be,$00b4,$00aa,$00a0,$0097,$008f,$0087
	dc.w	$007f,$0078,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0708,$06a4,$0644,$05ea,$0596,$0546,$04f8,$04b2,$046e
	dc.w	$042e,$03f2,$03ba,$0384,$0352,$0322,$02f5,$02cb,$02a3
	dc.w	$027c,$0259,$0237,$0217,$01f9,$01dd,$01c2,$01a9,$0191
	dc.w	$017b,$0165,$0151,$013e,$012c,$011c,$010c,$00fd,$00ee
	dc.w	$00e1,$00d4,$00c8,$00bd,$00b3,$00a9,$009f,$0096,$008e
	dc.w	$0086,$007e,$0077,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$06fc,$0698,$0638,$05e0,$058a,$053c,$04f0,$04aa
	dc.w	$0466,$0428,$03ec,$03b4,$037e,$034c,$031c,$02f0,$02c5
	dc.w	$029e,$0278,$0255,$0233,$0214,$01f6,$01da,$01bf,$01a6
	dc.w	$018e,$0178,$0163,$014f,$013c,$012a,$011a,$010a,$00fb
	dc.w	$00ed,$00df,$00d3,$00c7,$00bc,$00b1,$00a7,$009e,$0095
	dc.w	$008d,$0085,$007d,$0076,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$06ee,$068c,$062e,$05d4,$0580,$0532,$04e8
	dc.w	$04a0,$045e,$0420,$03e4,$03ac,$0377,$0346,$0317,$02ea
	dc.w	$02c0,$0299,$0274,$0250,$022f,$0210,$01f2,$01d6,$01bc
	dc.w	$01a3,$018b,$0175,$0160,$014c,$013a,$0128,$0118,$0108
	dc.w	$00f9,$00eb,$00de,$00d1,$00c6,$00bb,$00b0,$00a6,$009d
	dc.w	$0094,$008c,$0084,$007d,$0076,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$06e2,$0680,$0622,$05ca,$0576,$0528
	dc.w	$04de,$0498,$0456,$0418,$03dc,$03a6,$0371,$0340,$0311
	dc.w	$02e5,$02bb,$0294,$026f,$024c,$022b,$020c,$01ee,$01d3
	dc.w	$01b9,$01a0,$0188,$0172,$015e,$014a,$0138,$0126,$0116
	dc.w	$0106,$00f7,$00e9,$00dc,$00d0,$00c4,$00b9,$00af,$00a5
	dc.w	$009c,$0093,$008b,$0083,$007b,$0075,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$06d6,$0674,$0616,$05c0,$056c
	dc.w	$051e,$04d6,$0490,$044e,$0410,$03d6,$039e,$036b,$033a
	dc.w	$030b,$02e0,$02b6,$028f,$026b,$0248,$0227,$0208,$01eb
	dc.w	$01cf,$01b5,$019d,$0186,$0170,$015b,$0148,$0135,$0124
	dc.w	$0114,$0104,$00f5,$00e8,$00db,$00ce,$00c3,$00b8,$00ae
	dc.w	$00a4,$009b,$0092,$008a,$0082,$007b,$0074,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$06c8,$0668,$060c,$05b4
	dc.w	$0562,$0516,$04cc,$0488,$0446,$0408,$03ce,$0398,$0364
	dc.w	$0334,$0306,$02da,$02b1,$028b,$0266,$0244,$0223,$0204
	dc.w	$01e7,$01cc,$01b2,$019a,$0183,$016d,$0159,$0145,$0133
	dc.w	$0122,$0112,$0102,$00f4,$00e6,$00d9,$00cd,$00c1,$00b7
	dc.w	$00ac,$00a3,$009a,$0091,$0089,$0081,$007a,$0073,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000,$0000
	dc.w	$0000,$0000,$0000,$0000,$0000,$0000,$06bc,$065c,$0600
	dc.w	$05aa,$0558,$050c,$04c4,$047e,$043e,$0402,$03c8,$0392
	dc.w	$035e,$032e,$0300,$02d5,$02ac,$0286,$0262,$023f,$021f
	dc.w	$0201,$01e4,$01c9,$01af,$0197,$0180,$016b,$0156,$0143
	dc.w	$0131,$0120,$0110,$0100,$00f2,$00e4,$00d8,$00cb,$00c0
	dc.w	$00b5,$00ab,$00a1,$0098,$0090,$0088,$0080,$0079,$0072
VibSine:
	dc.b	$01,$07,$0e,$1c,$2a,$38,$46,$54,$59,$5e,$63,$68,$6d,$72,$78,$7c
	dc.b	$7f,$7c,$78,$72,$6d,$68,$63,$5e,$59,$54,$46,$38,$2a,$1c,$0e,$07
	dc.b	$ff,$f9,$f2,$e4,$d6,$c8,$ba,$ac,$a7,$a2,$9d,$98,$93,$8e,$88,$84
	dc.b	$81,$84,$88,$8e,$93,$98,$9d,$a2,$a7,$ac,$ba,$c8,$d6,$e4,$f2,$f9
VibDepth:
	dc.w	$0000,$0032,$0023,$001c,$0018,$0016,$0014,$0012
	dc.w	$0010,$000e,$000c,$000a,$0008,$0006,$0004,$0002
TrigTable:					; 4 x start.l, length.w, loop.l, loop length.w
	ds.w	64
SampleTable:					; 32 x start.l, len.w, loop.l, looplen.w, volume.w, finetune.w
	ds.w	256

*----------------------------------------------------------------------------
* The player was included as a ready made program file: the first bytes of its
* file (hunk header) were skipped, but not the last ones.
*----------------------------------------------------------------------------
HunkTail:					; HUNK_SYMBOL, no symbols, HUNK_END
	dc.l	$000003f0
	dc.l	$00000000
	dc.l	$000003f2
