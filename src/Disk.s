******************************************************************************
* Disk.s - the disk.  All programs and data in the right place: assemble this
* file last and the result is the ADF.
*
* This is not an AmigaDOS disk, only the boot block is the same. 160 tracks of
* 11 sectors (5632 bytes), and SLAMMER's own filing system:
*
*   track 0	$000	boot block with the loader for LOADLOADER.$60000
*		$400	one bit per track, 1 = in use
*		$414	name of the disk
*		$440	SLAM, the same mark as in the boot block
*		$49c	directory, 28 bytes per file:
*				24 bytes  name, filled up with zeros
*				1 byte	  first track
*				3 bytes	  length
*   first track of a file
*		$000	24 bytes  name again
*			4 bytes	  length
*			n bytes	  all the tracks of this file, 0 = end
*		$200	the first 5120 bytes of the file
*   other tracks	5632 bytes of the file
*
* The number behind the $ in a name is only for humans (and for Slammer's
* monitor): the address where the file must be loaded.
*
* A file always fills complete tracks. The copy program didn't clear its
* buffer, so behind the end of each file there is something that was in the
* memory of Slammer's Amiga in June 1992. These bytes are in data/leftovers.
******************************************************************************

TRACK		equ	11*512

* directory entry: label, name, first track
ENTRY		macro
\@Entry:
	dc.b	"\2"
	dcb.b	\@Entry+24-*,0
	dc.l	(\3<<24)+\1End-\1Data
		endm

* file: label, name, first track, last track, file name, leftover
FILE		macro
	dcb.b	\3*TRACK-*,0
\1Head:
	dc.b	"\2"
	dcb.b	\1Head+24-*,0
	dc.l	\1End-\1Data
TrackNo		set	\3
	rept	\4-\3+1
	dc.b	TrackNo
TrackNo		set	TrackNo+1
	endr
	dcb.b	\1Head+512-*,0
\1Data:
	incbin	"\5"
\1End:
	incbin	"data/leftovers/\6.raw"
		endm

	org	0

*----------------------------------------------------------------------------
* Track 0
*----------------------------------------------------------------------------
	incbin	"build/BootBlock.bin"

Bitmap:
	dc.b	%11111110,%00000000,%00011111,%11111111	; 0-6, 19-31
	dc.b	%11111111,%11011111,%11111111,%11111111	; 32-41, 43-63
	dc.b	%11111111,%11111111,%11111111,%11111111	; 64-95
	dc.b	%11111111,%11111111,%11111111,%11111100	; 96-125
	dc.b	0,0,0,0				; 126-159 are free
DiskName:
	dc.b	"IN THE KITCHEN"
	dcb.b	$440-*,0
	dc.b	"SLAM"
	dcb.b	$49c-*,0

Directory:
	ENTRY	LoadLoader,LOADLOADER.$60000,1
	ENTRY	Loader,LOADER.$400,2
	ENTRY	LoaderPic,LOADERPIC.$60000,4
	ENTRY	Music,INTHEKITCHEN.CMF,19
	ENTRY	ZoomLogo,ZOOMLOGO.$40000,40
	ENTRY	WriterI,WRITERI.$60000,6
	ENTRY	TitlePic,TITLEPIC.$40000,43
	ENTRY	WriterII,WRITERII.$60000,55
	ENTRY	SyreVektor,SYREVEKTOR.$40000,56
	ENTRY	BlendVectorI,BLENDVECTORI.$60000,58
	ENTRY	PerspScroll,PERSPSCROLL.$40000,60
	ENTRY	DottyQuack,DOTTYQUACK.$6A000,73
	ENTRY	OneBplVector,ONEBPLVECTOR.$30000,76
	ENTRY	Bobby,BOBBY.$70000,78
	ENTRY	TwoBplVector,TWOBPLVECTOR.$40000,80
	ENTRY	OverscanGlenz,OVERSCANGLENZ.$60000,82
	ENTRY	FunkyGed,FUNKYGED.$40000,83
	ENTRY	SphereTrans,SPHERETRANS.$60000,92
	ENTRY	BlendVectorII,BLENDVECTORII.$40000,95
	ENTRY	ScratchIt,SCRATCHIT.$60000,97
	ENTRY	EndScroll,ENDSCROLL.$40000,109
	ENTRY	SecretPart2,SECRETPART2.$20000,111
	ENTRY	SecretPart1,SECRETPART1.$20000,115
	ENTRY	EndPic,ENDPIC.$60000,121
	ENTRY	HaltMessages,HALTMESSAGES.RAW,125

*----------------------------------------------------------------------------
* The files
*----------------------------------------------------------------------------
	FILE	LoadLoader,LOADLOADER.$60000,1,1,build/LoadLoader.bin,LoadLoader
	FILE	Loader,LOADER.$400,2,3,build/Loader.bin,Loader
	FILE	LoaderPic,LOADERPIC.$60000,4,5,build/LoaderPic.bin,LoaderPic
	FILE	WriterI,WRITERI.$60000,6,6,build/WriterI.bin,WriterI

* FORGOTTEN: tracks 7-18 belong to nobody. Once there was a file on tracks 4-18,
* a picture of 640x512 dots (interlaced, 2 bitplanes): a logo for Anarchy, and
* the text "A totally great logo by Iridon of SHINING". LOADERPIC and WRITERI
* were written over the first 102 lines, the rest is still here.
	dcb.b	7*TRACK-*,0
	incbin	"data/leftovers/IridonLogo.raw"
	incbin	"data/leftovers/IridonLogoEnd.raw"

	FILE	Music,INTHEKITCHEN.CMF,19,39,data/InTheKitchen.cmf,Music
	FILE	ZoomLogo,ZOOMLOGO.$40000,40,41,build/ZoomLogo.bin,ZoomLogo

* FORGOTTEN: an older WRITERI that was deleted. It is not in the directory, but
* everything of it is still here, see OldWriterI.s
	FILE	OldWriterI,WRITERI.$60000,42,42,build/OldWriterI.bin,OldWriterI
	FILE	TitlePic,TITLEPIC.$40000,43,54,build/TitlePic.bin,TitlePic
	FILE	WriterII,WRITERII.$60000,55,55,build/WriterII.bin,WriterII
	FILE	SyreVektor,SYREVEKTOR.$40000,56,57,build/SyreVektor.bin,SyreVektor
	FILE	BlendVectorI,BLENDVECTORI.$60000,58,59,build/BlendVectorI.bin,BlendVectorI
	FILE	PerspScroll,PERSPSCROLL.$40000,60,72,build/PerspScroll.bin,PerspScroll
	FILE	DottyQuack,DOTTYQUACK.$6A000,73,75,build/DottyQuack.bin,DottyQuack
	FILE	OneBplVector,ONEBPLVECTOR.$30000,76,77,build/OneBplVector.bin,OneBplVector
	FILE	Bobby,BOBBY.$70000,78,79,build/Bobby.bin,Bobby
	FILE	TwoBplVector,TWOBPLVECTOR.$40000,80,81,build/TwoBplVector.bin,TwoBplVector
	FILE	OverscanGlenz,OVERSCANGLENZ.$60000,82,82,build/OverscanGlenz.bin,OverscanGlenz
	FILE	FunkyGed,FUNKYGED.$40000,83,91,build/FunkyGed.bin,FunkyGed
	FILE	SphereTrans,SPHERETRANS.$60000,92,94,build/SphereTrans.bin,SphereTrans
	FILE	BlendVectorII,BLENDVECTORII.$40000,95,96,build/BlendVectorII.bin,BlendVectorII
	FILE	ScratchIt,SCRATCHIT.$60000,97,108,build/ScratchIt.bin,ScratchIt
	FILE	EndScroll,ENDSCROLL.$40000,109,110,build/EndScroll.bin,EndScroll
	FILE	SecretPart2,SECRETPART2.$20000,111,114,build/SecretPart2.bin,SecretPart2
	FILE	SecretPart1,SECRETPART1.$20000,115,120,build/SecretPart1.bin,SecretPart1
	FILE	EndPic,ENDPIC.$60000,121,124,build/EndPic.bin,EndPic
	FILE	HaltMessages,HALTMESSAGES.RAW,125,125,data/HaltMessages.raw,HaltMessages

* Tracks 126 to 159 are empty - except for one lonely bit.
	dcb.b	154*TRACK+$b90-*,0
	dc.b	$02
	dcb.b	160*TRACK-*,0
	end
