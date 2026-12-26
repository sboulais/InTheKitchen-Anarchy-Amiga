*----------------------------------------------------------------------
* LoaderVars.s - variables of the trackloader
*----------------------------------------------------------------------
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
LoaderEnd:					; not used
	dc.w	$0000,$0000,$ffff
