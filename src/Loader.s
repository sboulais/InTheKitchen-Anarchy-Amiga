*----------------------------------------------------------------------------
* Loader.s - The Demo System
*----------------------------------------------------------------------------

	include	"src/Hardware.i"

PartDone	equ	$00080		; <>0 when the running part has finished
TrapMusicVec	equ	$00084		; vector of trap #1
TrackBuf	equ	$0286a		; directory track, decoded
Directory	equ	$02d06		; TrackBuf+$49c: 28 bytes per file
HeadBuf		equ	$03e6a		; first sector of a file: name, length, track list
TrackList	equ	$03e86		; HeadBuf+28
DataBuf		equ	$0406a		; the rest of the track
MfmBuf		equ	$0566a		; raw track
HaltText	equ	$08d2a		; HALTMESSAGES.RAW: 7 pictures of 320x8
Module		equ	$095ea		; INTHEKITCHEN.CMF, a packed (AC1D) module
SecretMem	equ	$20000
PartOneBpl	equ	$30000
PartLow		equ	$40000
PartHigh	equ	$60000
PartPic		equ	$60000
PartDotty	equ	$6a000
PartBobby	equ	$70000
StackTop	equ	$80000
; The main program.  It lives at $400 for the whole demo and does everything
; that is not an effect: hardware setup, trackloader, music, keyboard, and the
; running order of the parts.

; How a part is run:
;   1. LoadFile reads it from disk while the PREVIOUS part is still on screen
;      (that one runs completely inside its vertical blank interrupt).
;   2. jsr Part+0   init: precalculation, also behind the previous part's back.
;   3. WaitPart     until the previous part sets PartDone ($80.w).
;   4. jsr Part+4   start: the part puts its own handler in $6c.w, and off we go.

; What a part may use:   trap #1    plays one frame of music
;                        $80.w      set it <>0 to say "I'm finished"
;                        $88.w      address of 512 KB extra memory (LoadLoader)
;                        COP2LC     its copper list, started with COPJMP2
; Song variables (offsets from MusicVars, in a6)
Song		equ	0
PosTable	equ	4
PattData	equ	8
PattTable	equ	12
SongPos		equ	16
SongLen		equ	18
SongRestart	equ	20
CurPatt		equ	22
CurRow		equ	24
Speed		equ	26
Tick		equ	28
FadeOn		equ	30
FadeVol		equ	32
FadeSpeed	equ	34
FadeCnt		equ	36
NewNotes	equ	38
BreakFlag	equ	40
JumpPos		equ	42
ChanMask	equ	44
TrigMask	equ	46
TrigFlag	equ	48
NoteSize	equ	50
Playing		equ	52
LoopCount	equ	54
; Channel variables (offsets from Channel1-4, in a0)
ch_Patt		equ	0
ch_Audio	equ	4
ch_Periods	equ	8
ch_DmaBit	equ	12
ch_TrigOff	equ	14
ch_Note		equ	16
ch_Instr	equ	18
ch_RowNote	equ	20
ch_RowInstr	equ	22
ch_Cmd		equ	24
ch_Param	equ	26
ch_Period	equ	28
ch_Volume	equ	30
ch_VolSlide	equ	32
ch_VolSpeed	equ	34
ch_Slide	equ	36
ch_ArpOn	equ	38
ch_ArpHi	equ	40
ch_ArpLo	equ	42
ch_ArpCnt	equ	44
ch_VibOn	equ	46
ch_VibPos	equ	48
ch_VibSpeed	equ	50
ch_VibDepth	equ	52
ch_VibDelta	equ	54
ch_PortaOn	equ	56
ch_PortaSpd	equ	58
ch_PortaTo	equ	60
ch_Retrig	equ	62
ch_RetrCnt	equ	64
ch_FirstTick	equ	66
ch_Fine		equ	68
ch_Packed	equ	70
ch_SkipRows	equ	72

	org	$400


*----------------------------------------------------------------------------
* Kill everything, silence Paula, set up our own vectors.
*----------------------------------------------------------------------------
Start:
	lea	CUSTOM,a6
	move.w	#$7fff,INTENA(a6)		; interrupts all
	move.w	#$7fff,INTREQ(a6)		; clear requests all
	move.w	#$7fff,DMACON(a6)		; disable all
	move.w	#$200,BPLCON0(a6)		; 0 bitplanes
	move.w	#$fff,COLOR00(a6)
	moveq	#0,d0				; all audio off, and a harmless period so no channel can hang
	move.l	d0,AUD0LC(a6)
	move.l	d0,AUD1LC(a6)
	move.l	d0,AUD2LC(a6)
	move.l	d0,AUD3LC(a6)
	move.w	d0,AUD0VOL(a6)
	move.w	d0,AUD1VOL(a6)
	move.w	d0,AUD2VOL(a6)
	move.w	d0,AUD3VOL(a6)
	move.w	d0,AUD0DAT(a6)
	move.w	d0,AUD1DAT(a6)
	move.w	d0,AUD2DAT(a6)
	move.w	d0,AUD3DAT(a6)
	move.w	#200,d0
	move.w	d0,AUD0PER(a6)
	move.w	d0,AUD1PER(a6)
	move.w	d0,AUD2PER(a6)
	move.w	d0,AUD3PER(a6)
	moveq	#1,d0
	move.w	d0,AUD0LEN(a6)
	move.w	d0,AUD1LEN(a6)
	move.w	d0,AUD2LEN(a6)
	move.w	d0,AUD3LEN(a6)
	move.l	#AntiFreeze,VEC_LEVEL7.w	; NMI: see AntiFreeze
; $80.w would be the vector of TRAP #0. We only need it once more (secret
; parts), so until then it is the "part done" flag.
	clr.l	PartDone.w
	move.w	#-1,PartDone.w
; Wipe the reset stack pointer and ExecBase. Now nobody can find a system
; to return to - after a reset the Amiga starts from scratch.
	clr.l	$0.w				; reset SSP
	clr.l	$4.w				; ExecBase
	lea	DiskIrq(pc),a0
	move.l	a0,VEC_LEVEL1.w
	lea	KeyIrq(pc),a0
	move.l	a0,VEC_LEVEL2.w
	lea	IdleIrq(pc),a0
	move.l	a0,VEC_LEVEL3.w
	move.l	#TrapMusic,TrapMusicVec.w	; trap #1 = play music
	move.l	#IdleCopper,COP1LC(a6)
	move.l	#IdleCopper,COP2LC(a6)
	move.w	d0,COPJMP2(a6)
; clear the track buffers and everything up to the halt messages ...
	lea	TrackBuf(pc),a0
	move.w	#$1b5f,d0			; ... 7008 longs
.loop
	clr.l	(a0)+
	dbf	d0,.loop
	lea	CUSTOM,a6
	move.w	#$83d0,DMACON(a6)		; master, copper, blitter, bitplanes, disk
	move.w	#$c02a,INTENA(a6)		; vertical blank, disk block, keyboard
; First the texts that are shown while the demo has to wait for the disk.
	lea	HaltName(pc),a0
	lea	HaltText,a1
	moveq	#0,d0
	bsr.w	LoadFile
	bra.w	LoadPicPart
HaltName:
	dc.b	"HALTMESSAGES.RAW",0
	dc.b	0

*----------------------------------------------------------------------------
* The "Loading" picture, shown while the module comes in.
*----------------------------------------------------------------------------
LoadPicPart:
	lea	LoadPicName(pc),a0
	lea	PartPic,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartPic
	bsr.w	WaitPart
	jsr	PartPic+4
	bra.w	LoadMusic
LoadPicName:
	dc.b	"LOADERPIC.$60000",0
	dc.b	0

LoadMusic:
	lea	MusicName(pc),a0
	lea	Module,a1
	moveq	#0,d0
	bsr.w	LoadFile
	bra.w	DemoLoop
MusicName:
	dc.b	"INTHEKITCHEN.CMF",0
	dc.b	0

*============================================================================
* The demo. When the last part is done it all starts again from here.
*============================================================================
DemoLoop:
; a0 = module, d0 = start position (still 0 after LoadFile)
	lea	Module,a0
	bsr.w	MusicInit
	lea	NameZoomLogo(pc),a0		; "Zoom Logo"
	lea	PartLow,a1
	moveq	#0,d0
	bsr.w	LoadFile			; load ...
	jsr	PartLow				; ... precalculate ...
	bsr.w	WaitPart			; ... wait for the part on screen ...
	jsr	PartLow+4			; ... and start
	bra.w	DoWriterI
NameZoomLogo:
	dc.b	"ZOOMLOGO.$40000",0

DoWriterI:
	lea	NameWriterI(pc),a0
	lea	PartHigh,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartHigh
	bsr.w	WaitPart
	jsr	PartHigh+4
	bra.w	DoTitlePic
NameWriterI:
	dc.b	"WRITERI.$60000",0
	dc.b	0

DoTitlePic:
	lea	NameTitlePic(pc),a0
	lea	PartLow,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartLow
	bsr.w	WaitPart
	jsr	PartLow+4
	bra.w	DoWriterII
NameTitlePic:
	dc.b	"TITLEPIC.$40000",0

DoWriterII:
	lea	NameWriterII(pc),a0
	lea	PartHigh,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartHigh
	bsr.w	WaitPart
	jsr	PartHigh+4
	bra.w	DoSyreVektor
NameWriterII:
	dc.b	"WRITERII.$60000",0

DoSyreVektor:
	lea	NameSyreVektor(pc),a0
	lea	PartLow,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartLow
	bsr.w	WaitPart
	jsr	PartLow+4
	bra.w	DoBlendVectorI
NameSyreVektor:
	dc.b	"SYREVEKTOR.$40000",0

DoBlendVectorI:
	lea	NameBlendI(pc),a0
	lea	PartHigh,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartHigh
	bsr.w	WaitPart
	jsr	PartHigh+4
	bra.w	DoPerspScroll
NameBlendI:
	dc.b	"BLENDVECTORI.$60000",0

DoPerspScroll:
	lea	NamePersp(pc),a0
	lea	PartLow,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartLow
	bsr.w	WaitPart
	jsr	PartLow+4
	bra.w	DoDottyQuack
NamePersp:
	dc.b	"PERSPSCROLL.$40000",0
	dc.b	0

DoDottyQuack:
	lea	NameDotty(pc),a0
	lea	PartDotty,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartDotty
	bsr.w	WaitPart
	jsr	PartDotty+4
	bra.w	DoOneBplVector
NameDotty:
	dc.b	"DOTTYQUACK.$6A000",0

DoOneBplVector:
	lea	NameOneBpl(pc),a0
	lea	PartOneBpl,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartOneBpl
	bsr.w	WaitPart
	jsr	PartOneBpl+4
	bra.w	DoBobby
NameOneBpl:
	dc.b	"ONEBPLVECTOR.$30000",0

DoBobby:
	lea	NameBobby(pc),a0
	lea	PartBobby,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartBobby
	bsr.w	WaitPart
	jsr	PartBobby+4
	bra.w	DoTwoBplVector
NameBobby:
	dc.b	"BOBBY.$70000",0
	dc.b	0

DoTwoBplVector:
	lea	NameTwoBpl(pc),a0
	lea	PartLow,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartLow
	bsr.w	WaitPart
	jsr	PartLow+4
	bra.w	DoOverscanGlenz
NameTwoBpl:
	dc.b	"TWOBPLVECTOR.$40000",0

DoOverscanGlenz:
	lea	NameOverscan(pc),a0
	lea	PartHigh,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartHigh
	bsr.w	WaitPart
	jsr	PartHigh+4
	bra.w	DoFunkyGed
NameOverscan:
	dc.b	"OVERSCANGLENZ.$60000",0
	dc.b	0

DoFunkyGed:
	lea	NameFunkyGed(pc),a0
	lea	PartLow,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartLow
	bsr.w	WaitPart
	jsr	PartLow+4
	bra.w	DoSphereTrans
NameFunkyGed:
	dc.b	"FUNKYGED.$40000",0

DoSphereTrans:
	lea	NameSphere(pc),a0
	lea	PartHigh,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartHigh
	bsr.w	WaitPart
	jsr	PartHigh+4
	bra.w	DoBlendVectorII
NameSphere:
	dc.b	"SPHERETRANS.$60000",0
	dc.b	0

DoBlendVectorII:
	lea	NameBlendII(pc),a0
	lea	PartLow,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartLow
	bsr.w	WaitPart
	jsr	PartLow+4
	bra.w	DoScratchIt
NameBlendII:
	dc.b	"BLENDVECTORII.$40000",0
	dc.b	0

DoScratchIt:
	lea	NameScratchIt(pc),a0
	lea	PartHigh,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartHigh
	bsr.w	WaitPart
	jsr	PartHigh+4
	bra.w	DoEndScroll
NameScratchIt:
	dc.b	"SCRATCHIT.$60000",0
	dc.b	0

DoEndScroll:
	lea	NameEndScroll(pc),a0
	lea	PartLow,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartLow
	bsr.w	WaitPart
	jsr	PartLow+4
	bra.w	DoEndPic
NameEndScroll:
	dc.b	"ENDSCROLL.$40000",0
	dc.b	0

DoEndPic:
	lea	NameEndPic(pc),a0
	lea	PartHigh,a1
	moveq	#0,d0
	bsr.w	LoadFile
	jsr	PartHigh
	bsr.w	WaitPart
	jsr	PartHigh+4
	bra.w	DoAgain
NameEndPic:
	dc.b	"ENDPIC.$60000",0

DoAgain:
; wait for the end picture, park on the idle interrupt and start again
	bsr.w	WaitPart
	move.w	#-1,PartDone.w
	lea	IdleIrq(pc),a0
	move.l	a0,VEC_LEVEL3.w
	bra.w	DemoLoop			; forever!

*----------------------------------------------------------------------------
* Never called: a proper reboot. RESET maps the ROM over chip memory at $0, so
* address $2 is the start of Kickstart. The jmp has to be prefetched together
* with the reset, therefore the code must be longword aligned.
*----------------------------------------------------------------------------
Reboot:
	bra.w	.aligned
.aligned
	lea	$2,a0
	reset
	jmp	(a0)

*----------------------------------------------------------------------------
* The copper list for "nothing on screen".
*----------------------------------------------------------------------------
IdleCopper:
	dc.w	$0100,$0200,$ffff,$fffe,$0000

*----------------------------------------------------------------------------
* Interrupt for "nothing on screen": just restart the second copper list.
*----------------------------------------------------------------------------
IdleIrq:
	move.w	d0,CUSTOM+COPJMP2
	move.w	#$20,CUSTOM+INTREQ		; clear requests VERTB
	rte

*----------------------------------------------------------------------------
* Wait until the running part has finished, then put up the next halt message.
* It hides in the FIRST copper list. Every part jumps to the second one at the
* start of each frame, so you only see the message when a frame was missed or
* when somebody has stopped the interrupts.
*----------------------------------------------------------------------------
WaitPart:
	tst.w	PartDone.w
	beq.s	WaitPart
	move.l	#HaltCopper,CUSTOM+COP1LC
	clr.w	PartDone.w
	lea	HaltBplPtr(pc),a0
	move.w	HaltMsgNo(pc),d0
	mulu.w	#320,d0				; 40 bytes x 8 lines
	addi.l	#HaltText,d0
	move.w	d0,6(a0)
	swap	d0
	move.w	d0,2(a0)
	addq.w	#1,HaltMsgNo
	cmpi.w	#7,HaltMsgNo			; 7 different messages
	bne.s	.skip
	clr.w	HaltMsgNo
.skip
	move.w	#$8020,CUSTOM+DMACON		; sprites on - the next part might want them
	rts
HaltMsgNo:
	dc.w	0

*----------------------------------------------------------------------------
* trap #1: one frame of music.
*----------------------------------------------------------------------------
TrapMusic:
	bsr.w	MusicPlay
	rte

*----------------------------------------------------------------------------
* Level 7 interrupt - that is the button on a freezer cartridge! Flicker the
* background and switch the bitplanes off. Have fun ripping.
*----------------------------------------------------------------------------
AntiFreeze:
	move.b	CUSTOM+VHPOSR,CUSTOM+COLOR00+1
	move.w	#$200,CUSTOM+BPLCON0		; 0 bitplanes
	rte

*----------------------------------------------------------------------------
* Copper list for the halt messages: one bitplane, eight lines.
*----------------------------------------------------------------------------
HaltCopper:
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
	dc.w	DIWSTRT,$a881
	dc.w	DIWSTOP,$b0c1
	dc.w	DDFSTRT,$0038
	dc.w	DDFSTOP,$00d0
	dc.w	BPL1MOD,$0000
	dc.w	BPLCON0,$1200			; 1 bitplanes
	dc.w	BPLCON1,$0000
	dc.w	BPLCON2,$0024
	dc.w	COLOR00,$0103
	dc.w	COLOR01,$09ce
HaltBplPtr:
	dc.w	BPL1PTH,HaltText>>16,BPL1PTL,HaltText&$ffff
	dc.w	$ffff,$fffe			; end of list

*----------------------------------------------------------------------------
* Keyboard interrupt.
*----------------------------------------------------------------------------
KeyIrq:
	btst.b	#3,CIAAICR			; CIA-A: did the serial port do it?
	beq.w	.skip
	movem.l	d0-d7/a0-a6,-(sp)
	bsr.w	ReadKey
	move.w	SecretNo(pc),d0			; has a secret code been completed?
	bge.s	GoSecret
	movem.l	(sp)+,d0-d7/a0-a6
.skip
	move.w	#8,CUSTOM+INTREQ		; clear requests PORTS
	rte

*============================================================================
* A secret code was typed in! Stop the machine completely and load the
* hidden part. This is still inside the keyboard interrupt, so go down to
* user mode and come back up through a trap, on a brand new stack.
*============================================================================
GoSecret:
	lea	CUSTOM,a6
	move.w	#$7fff,INTENA(a6)		; interrupts all
	move.w	#$7fff,INTREQ(a6)		; clear requests all
	move.w	#$7fff,DMACON(a6)		; disable all
	move.w	#$200,BPLCON0(a6)		; 0 bitplanes
	moveq	#0,d0
	move.l	d0,AUD0LC(a6)
	move.l	d0,AUD1LC(a6)
	move.l	d0,AUD2LC(a6)
	move.l	d0,AUD3LC(a6)
	move.w	d0,AUD0VOL(a6)
	move.w	d0,AUD1VOL(a6)
	move.w	d0,AUD2VOL(a6)
	move.w	d0,AUD3VOL(a6)
	move.w	d0,AUD0DAT(a6)
	move.w	d0,AUD1DAT(a6)
	move.w	d0,AUD2DAT(a6)
	move.w	d0,AUD3DAT(a6)
	move.w	#200,d0
	move.w	d0,AUD0PER(a6)
	move.w	d0,AUD1PER(a6)
	move.w	d0,AUD2PER(a6)
	move.w	d0,AUD3PER(a6)
	moveq	#1,d0
	move.w	d0,AUD0LEN(a6)
	move.w	d0,AUD1LEN(a6)
	move.w	d0,AUD2LEN(a6)
	move.w	d0,AUD3LEN(a6)
	lea	IdleIrq(pc),a0
	move.l	a0,VEC_LEVEL3.w
	move.w	#0,sr				; user mode ...
	move.l	#.super,VEC_TRAP0.w		; (this kills the PartDone flag, but there are no more parts now)
	trap	#0				; ... and supervisor again
.super
	lea	StackTop,sp
	clr.l	$0.w
	clr.l	$4.w
	move.l	#HaltCopper,COP1LC(a6)
	move.l	#IdleCopper,COP2LC(a6)
	move.w	d0,COPJMP2(a6)
	move.w	#$103,COLOR00(a6)		; the well known dark blue
	move.w	#$83d0,DMACON(a6)		; enable DISK+BLITTER+COPPER+BITPLANE+MASTER
	move.w	#$c022,INTENA(a6)		; enable DSKBLK+VERTB+INTEN
	move.w	SecretNo(pc),d0			; 1-3
	subq.w	#1,d0
	bne.s	TrySecret2
	lea	NameSecret1(pc),a0
	lea	SecretMem,a1
	moveq	#0,d0
	bsr.w	LoadFile
	bra.w	Secret1OK
NameSecret1:
	dc.b	"SECRETPART1.$20000",0
	dc.b	0

Secret1OK:
	bra.s	RunSecret

TrySecret2:
	subq.w	#1,d0
	bne.s	TrySecret3
	lea	NameSecret2(pc),a0
	lea	SecretMem,a1
	moveq	#0,d0
	bsr.w	LoadFile
	bra.w	Secret2OK
NameSecret2:
	dc.b	"SECRETPART2.$20000",0
	dc.b	0

Secret2OK:
	bra.s	RunSecret

*----------------------------------------------------------------------------
* There is no file with this name on the disk, and no code word that ends up
* here. A third hidden part was planned, but never made it.
*----------------------------------------------------------------------------
TrySecret3:
	lea	NameSecret3(pc),a0
	lea	SecretMem,a1
	moveq	#0,d0
	bsr.w	LoadFile
	bra.w	RunSecret
NameSecret3:
	dc.b	"SECRETPART3.$20000",0
	dc.b	0

RunSecret:
	jmp	SecretMem

*----------------------------------------------------------------------------
* The same reboot routine once more, not used either. Two bytes of padding
* keep the reset on a longword boundary. The assembler left the letters "IN"
* there.
*----------------------------------------------------------------------------
Reboot2:
	bra.w	.aligned
.pad
	dc.b	"IN"
.aligned
	lea	$2,a0
	reset
	jmp	(a0)

*----------------------------------------------------------------------------
* Read a key and compare it with the code words. Every word remembers how far
* it has been matched; CodeNo is the word we are in the middle of.
*----------------------------------------------------------------------------
ReadKey:
; Keyboard handshake: toggle the serial port of CIA-A between out and in.
	move.b	#$50,CIAACRA
	move.b	#$10,CIAACRA			; (no delay - it works on most keyboards)
	moveq	#0,d0
	move.b	CIAASDR,d0			; raw key code, inverted and rotated
	ror.b	#1,d0
	not.b	d0
	btst.l	#7,d0				; released?
	bne.s	.skip3
	cmpi.b	#95,d0
	bhi.s	.skip3
	lea	KeyMap(pc),a0			; raw code -> ASCII (US keymap)
	move.b	0(a0,d0.w),d0
.loop
	lea	CodeWords(pc),a0
	move.w	CodeNo(pc),d1
	bge.s	.skip2
.search
	moveq	#0,d1
	sub.l	a1,a1				; end of the list = 0
.loop2
	cmp.b	$a(a0),d0			; does the word start with this letter?
	beq.s	.skip
	move.l	(a0),a0
	cmp.l	a1,a0
	beq.s	.skip3
	addq.w	#1,d1				; no, next word
	bra.s	.loop2
.skip
	move.w	d1,CodeNo
	bra.s	.loop
.next
	move.l	(a0),a0
.skip2
	dbf	d1,.next
	lea	$a(a0),a1
	add.w	8(a0),a1
	cmp.b	(a1),d0				; right letter?
	bne.s	.wrong
	addq.w	#1,8(a0)
	tst.b	1(a1)				; was it the last one?
	bne.s	.skip3
	clr.w	8(a0)				; yes!! execute it
	move.w	#-1,CodeNo
	move.l	4(a0),a0
	jmp	(a0)
.skip3
	rts
.wrong
	clr.w	8(a0)
	move.w	#-1,CodeNo
	bra.s	.search
CodeNo:						; the word being typed, -1 = none
	dc.w	$ffff

*============================================================================
* The three secret code words. Type them while the demo is running.
*   dc.l next, routine   dc.w letters matched so far   dc.b text,0
*============================================================================
CodeWords:
	dc.l	CodeWord2
	dc.l	Code1
.count1
	dc.w	$0000
.text1
	dc.b	"i wanna see it now",0
	dc.b	0
CodeWord2:
	dc.l	CodeWord3
	dc.l	Code2
.count2
	dc.w	$0000
.text2
	dc.b	"give it to me pleeez",0
	dc.b	0
CodeWord3:
	dc.l	$00000000
	dc.l	Code3
.count3
	dc.w	$0000
.text3
	dc.b	"you make me feel so good",0
	dc.b	0

Code1:
	move.w	#1,SecretNo			; SECRETPART1
	rts

Code2:
	move.w	#2,SecretNo			; SECRETPART2
	rts

*----------------------------------------------------------------------------
* "you make me feel so good": nothing to see here but colour bars, forever.
*----------------------------------------------------------------------------
Code3:
	move.b	CUSTOM+VHPOSR,CUSTOM+COLOR00+1
	move.w	#$200,CUSTOM+BPLCON0		; 0 bitplanes
	bra.s	Code3
SecretNo:					; hidden part to start, -1 = none
	dc.w	$ffff

*----------------------------------------------------------------------------
* Raw key codes $00-$5f to ASCII (US keymap).
*----------------------------------------------------------------------------
KeyMap:
	dc.b	"`1234567890-=\",$00
	dc.b	"0qwertyuiop[]",$00
	dc.b	"123asdfghjkl;''",$00
	dc.b	"456<zxcvbnm,./",$00
	dc.b	".789 ",$05,$00
	dc.b	$0d,$0d,$07,$06,$00,$00,$00,"-",$00
	dc.b	$01,$02,$04,$03,$14,$15,$16,$17,$18,$19,$1a,$1b,$1c,$1d,"()/*+",$1e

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
	lea	TrackBuf,a4
	move.l	a4,(a2)
	bsr.w	ReadTrack
	bsr.w	MotorOff
	movem.l	(sp)+,d0/a0-a1
.find
	moveq	#0,d6
.loop
	move.l	a0,a4
	lea	Directory,a2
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
	lea	Directory+24,a2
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
	lea	HeadBuf,a4
	move.l	a4,(a2)
	bsr.w	ReadTrack
	movem.l	(sp)+,d0/a0-a1
	lea	DataBuf,a2
	move.w	#$1400,d7			; $1400 bytes in the first track
.loop3
	move.b	(a2)+,(a1)+
	subq.l	#1,d0
	beq.w	.done
	subq.w	#1,d7
	bne.w	.loop3
.nextTrack
	lea	TrackList,a2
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
	lea	DataBuf,a4
	move.l	a4,(a2)
	bsr.w	ReadTrack
	movem.l	(sp)+,d0/a0-a1
	lea	DataBuf,a2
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
* Disk interrupt: track read, tell ReadTrack about it.
*----------------------------------------------------------------------------
DiskIrq:
	move.l	d0,-(sp)
	move.w	CUSTOM+INTREQR,d0
	btst.l	#1,d0
	beq.s	.skip
	move.w	#1,DiskDone
.skip
	move.l	(sp)+,d0
	move.w	#2,CUSTOM+INTREQ		; clear requests DSKBLK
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
	include	"src/ACIDPlayer.s"	; the music player
	include	"src/LoaderVars.s"	; variables of the trackloader
