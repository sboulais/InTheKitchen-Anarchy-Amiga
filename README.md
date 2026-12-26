# In The Kitchen - Anarchy, 1992

Reconstructed 68000 source code of the Amiga trackmo **In The Kitchen** by
**Anarchy**. The sources assemble with vasm in Devpac mode, and the result is a
disk image that is **identical to the original, byte for byte** - including the
things that were left on the disk by accident.

| | |
|---|---|
| Code | Slammer |
| Music | 4-Mat |
| Graphics | Facet (title picture, fonts), Xience (Matilde faces, start logo, end picture) |
| Released | "the 29th of June 1992", says the end scroller |
| Machine | Amiga 500, OCS, 512 KB chip memory + 512 KB of any other memory |

More about the people: [In The Kitchen](https://www.exotica.org.uk/wiki/In_The_Kitchen),
[Anarchy](https://www.exotica.org.uk/wiki/Anarchy_(group)) and the
[AC1D-DC1A packer](https://www.exotica.org.uk/wiki/AC1D-DC1A_Packer) on ExoticA.

The labels, the comments and the names of the source files are **not** Slammer's:
none of them survived in the binaries. They were written for this
reconstruction, in the style of the time. Only the names of the files on the
disk are original.

Contents: [Building](#building) - [Files](#files) - [How the demo works](#how-the-demo-works) -
[The parts and their tricks](#the-parts-and-their-tricks) - [Tricks used everywhere](#tricks-used-everywhere) -
[Hidden parts and hidden code](#hidden-parts-and-hidden-code) -
[Forgotten on the disk](#forgotten-on-the-disk) - [The disk format](#the-disk-format) -
[How the source was made](#how-the-source-was-made)

## Building

You need Python 3 and [vasm](http://sun.hasenbraten.de/vasm/) (`vasmm68k_mot`,
tested with 2.0g) in the `PATH`, or in the environment variable `VASM`.

    python3 tools/mkdisk.py

This assembles every program with `vasmm68k_mot -Fbin -devpac`, checks the boot
block checksum, assembles `src/Disk.s` - which puts everything in its place on
the disk - to `build/Anarchy-InTheKitchen.adf`, and compares that with the
original image:

    build/Anarchy-InTheKitchen.adf  901120 bytes  md5 f5cdadff640e722fe23ac7cd22023b50
    IDENTICAL to the original disk

A single part can be assembled by hand, from the main directory:

    vasmm68k_mot -Fbin -devpac -o build/Bobby.bin src/Bobby.s

`-devpac` also switches vasm's optimiser off. That is important: Slammer's
assembler didn't optimise either, and there are many `bra.w`, `bne.w` and
absolute addresses that a modern assembler would like to shorten.

If you change something, the comparison fails, of course, but the disk is still
written. When the boot block changes, `mkdisk.py` tells you the new checksum.
The files must stay inside their tracks (see `src/Disk.s`), and most parts have
fixed addresses for their buffers.

## Files

| Directory | Contents |
|---|---|
| `src/` | the sources; `Hardware.i` has the names of the hardware registers |
| `data/` | pictures, fonts, modules: raw data, included with `incbin` |
| `data/leftovers/` | what was left behind the ends of the files and on unused tracks |
| `tools/` | the tools; `tools/maps/` has the notes the disassembler works with |
| `build/` | everything that is assembled |

The programs, in the order of the demo. The number behind the `$` in the name
is the address where the file is loaded.

| Source | File on the disk | What is it? |
|---|---|---|
| `BootBlock.s` | - | boot block with its own trackloader |
| `LoadLoader.s` | `LOADLOADER.$60000` | looks for extra memory, loads the loader |
| `Loader.s` | `LOADER.$400` | main program: trackloader, music, keyboard, running order |
| `ACIDPlayer.s`, `LoaderVars.s` | | the music player and the variables of `Loader.s` |
| - | `HALTMESSAGES.RAW` | seven small messages, 320x8 dots each |
| `LoaderPic.s` | `LOADERPIC.$60000` | "Loading" |
| - | `INTHEKITCHEN.CMF` | the music, a module packed with AC1D-DC1A |
| `ZoomLogo.s` | `ZOOMLOGO.$40000` | the zooming Anarchy logo |
| `WriterI.s` | `WRITERI.$60000` | "... present another new demo!" |
| `TitlePic.s` | `TITLEPIC.$40000` | title picture |
| `WriterII.s` | `WRITERII.$60000` | "And now let's get this show rolling!" |
| `SyreVektor.s` | `SYREVEKTOR.$40000` | transparent vectors ("syre" is Danish for acid) |
| `BlendVectorI.s` | `BLENDVECTORI.$60000` | the polygon that leaves light behind |
| `PerspScroll.s` | `PERSPSCROLL.$40000` | perspective scroller in front of Matilde |
| `DottyQuack.s` | `DOTTYQUACK.$6A000` | Da Danzing Man, made of dots |
| `OneBplVector.s` | `ONEBPLVECTOR.$30000` | light sourced full screen cube |
| `Bobby.s` | `BOBBY.$70000` | balls on a sine scroller, greetings |
| `TwoBplVector.s` | `TWOBPLVECTOR.$40000` | the full screen cube in colour |
| `OverscanGlenz.s` | `OVERSCANGLENZ.$60000` | transparent overscan cube |
| `FunkyGed.s` | `FUNKYGED.$40000` | the stretched picture ("ged" is Danish for goat) |
| `SphereTrans.s` | `SPHERETRANS.$60000` | sphere of 1296 dots that turns into a little man |
| `BlendVectorII.s` | `BLENDVECTORII.$40000` | the blend effect again |
| `ScratchIt.s` | `SCRATCHIT.$60000` | Matilde on a turntable |
| `EndScroll.s` | `ENDSCROLL.$40000` | credits |
| `EndPic.s` | `ENDPIC.$60000` | the end - and then it starts from the beginning |
| `SecretPart1.s` | `SECRETPART1.$20000` | hidden part |
| `SecretPart2.s` | `SECRETPART2.$20000` | hidden part, crunched |
| `SecretIntro.s` | (inside of `SECRETPART2`) | the same after decrunching, only for reading |
| `OldWriterI.s` | (deleted) | an older `WRITERI`, still on track 42 |
| `Disk.s` | | the disk itself |

## How the demo works

**1. The boot block** is started by Kickstart and never returns. It switches the
system off, and its small trackloader reads `LOADLOADER.$60000`.

**2. LoadLoader** needs 512 KB of extra memory and tries `$200000` (fast),
`$c00000` (slow) and `$80000` (chip). It writes two values and reads them back.
For the chip memory that isn't enough: with only 512 KB, `$80000` is a mirror of
address 0. So it writes `SLAM` there and looks if it turns up at 0. Then it shows
one of four small pictures ("Extra slow-mem found" ...), puts the address in
`$88.w` and loads the main program.

**3. The loader** lives at `$400` during the whole demo. It wipes the pointer to
ExecBase and everything of the operating system, so there is no way back.
Then it plays the parts with a simple agreement:

* A part is loaded and *initialised* while the part before it is still running.
  That's possible because a part does everything in its vertical blank
  interrupt; loading is the "main program" in the processor time that is left.
* `Part+0` is the init routine, `Part+4` the start: it only puts a new
  interrupt handler in `$6c.w`.
* When a part has finished it sets the word at `$80.w`. The loader waits for
  that and starts the next one. So the demo never waits for the disk with an
  empty screen, only the part on the screen may last a little longer.
* `trap #1` plays one frame of the music. No part has to know where the player is.
* Two parts share the memory, therefore they are loaded to different places by
  turns: `$40000`, `$60000`, `$40000` ...

**The trackloader** starts to read anywhere on the track, without waiting for the
index. Sectors are decoded in the order they come and put where they belong. It
decodes header and data with the processor and checks both checksums. After an
error it moves the head to track 0 and tries again, ten times; then the screen
gets white. The directory is read once and stays in memory.

**The music** is a module in Slammer's own AC1D-DC1A format. Each voice has its own
packed patterns, empty rows are only counted, and a note needs 3 bytes (or 2) in
place of 4. The player reads that directly, nothing is depacked.

## The parts and their tricks

**ZoomLogo** - The logo comes as a filled vector object, with all its corners.
At full size it is exchanged for a 32 colour picture of the same logo in one
colour, which then fades to the real colours. You can't see the change.

**WriterI, WriterII** - The text flies in on a spiral, but nothing is copied. The
page is twice as wide as the display, and only the bitplane pointer, the scroll
register and two copper waits change. A copper list needs one more wait to get
below line 255; when it isn't needed it is changed to a write to register
`$1fe`, which does nothing.

**TitlePic** - 64 colours with Extra Half-Brite. For the fade only 32 colours have
to be calculated, the hardware does the others.

**SyreVektor** - Two objects that look transparent, with only two bitplanes: one
is drawn on the even lines, the other one on the odd lines. They can't touch each
other, each has its own three colours, and one fill does both.

**BlendVectorI/II** - The polygon isn't *drawn*, it is *added*. The four bitplanes
are a 4 bit counter for every dot of the screen, and the blitter is the adder:
`carry = A AND B`, `plane = A XOR B`, and so on with the next bitplane. The screen
is never cleared. A dot that has been covered 15 times goes back to 0, but
because the colours are cycling this only makes it more beautiful.

**PerspScroll** - The letters were drawn in perspective in the paint program. Each
of the 65 lines of the scroller moves with its own speed: 3 dots per frame at the
top and nearly 4 at the bottom, counted in 1/260 dot. That is one small blit per
line, and it moves all three bitplanes together, because they are interleaved: the
blitter sees one long line. The shadow is simply a second copy of one
bitplane, shown at another place. Above and below the scroller the modulo is
minus one line, so one empty line is shown again and again and costs no memory.

**DottyQuack** - A figure of 32x32 dots with 16 frames on a turning sheet. The
position of a dot is `n*r/32`, and all these products are in a table: walking
from one side of the sheet to the other is walking down a column. No `muls`,
no `divs` in the loop. The copper starts the blit that clears the screen, so the
processor doesn't have to wait for the right raster line.

**OneBplVector** - The best trick of the demo. The light sourced cube fills an
overscan screen, 352x256 dots, and the faces are shaded with 16 dither patterns -
but *no pattern is ever drawn*. The cube uses two bitplanes, and as you never see
more than three faces of a cube, every visible face has a colour (1, 2 or 3) of
its own. The other three bitplanes show a full screen of a dither pattern, one
for each face. The palette is made so that the cube's colour decides which of the
three patterns you see. A new brightness for a face is a new bitplane pointer in
the copper list. More tricks in the same part:

* The brightness comes from the size of the face on the screen, which is known
  anyway from the hidden face test.
* Each bitplane has a box around what was drawn; only that is filled and cleared.
* When a line leaves the screen on the right, the blitter fill would go wrong. A
  vertical line on the border corrects that. Lines that leave on the left can be
  thrown away.
* A rotation takes three multiplications, not four:
  `(x+y)*(sin+cos) - y*sin - x*cos = x*sin + y*cos`.
* The floor exists only in the copper list, and its bars have the right
  perspective.

**TwoBplVector** - The same cube with six colours. Two bitplanes again, plus a
checkerboard that never changes. So each face is a mix of *two* free colours. They
are written into the copper list when a face comes into view.

**Bobby** - The scroller is on a sine curve in steps of one dot: 320 blits, each
one word high and with another mask. All unrolled, and with "blitter nasty" on, so
nobody has to test if the blitter is ready. While drawing it leaves a table with
the height of each column behind. The 35 balls use this table: they really jump on
the letters' wave, and its slope kicks them to the left or to the right.

**OverscanGlenz** - 352x270 dots in one frame, because there are only 136 lines.
The copper changes the modulos so that each one is shown twice: half the memory,
half the clearing, half the filling. The cube is four points, the other four are
the same with the signs changed. The front faces are in one bitplane, the back
faces in the other - and that's the whole transparency.

**FunkyGed** - Not one dot is drawn. The modulos are new in every line, so the
copper list decides which line of the picture comes next. Two sine waves per
bitplane stretch the picture.

**SphereTrans** - 36 rings with 36 dots each. All rings are the same circle, only
bigger or smaller, so it is enough to rotate *one* circle and the centres of the
rings, and to multiply with a table. A sphere looks the same upside down: each
dot has a brother on the other side of the screen, at byte `10239 - offset` with
the bit number inverted, and half of the dots are free. Later the rings move to
other places and get other sizes, and the sphere is a little man. The scroll text
asks: "Why precalculate 1296 dots when you can do it in realtime?"

**ScratchIt** - The disc is made of twelve rings, cut out with masks. Each ring
shows a picture from another moment: the inner one from now, the outer one twelve
frames old. As long as the speed is constant you see a turning disc, but when it is
scratched it twists. There are 24 pictures for half a turn; for the other half the
blitter reads them backwards.

**EndScroll** - 34 small animations behind the credits, all the same 14 pictures
but each one starts at another point.

**EndPic** - The four parts of the picture pop up with a flash. Only the line where
the copper switches the bitplanes off is moved.

**SecretPart1** - 305 stars without clipping: tables convert x and y to a byte
and a line, and everything outside of the screen gets the line above it or the
column behind it, which nobody can see. The copper starts the blitter in line 160
to clear the part of the screen that has just been displayed.

**SecretPart2** - 3040 "sine dots" along a curve, again with a brother for each dot.
The letters appear dot by dot.

## Tricks used everywhere

* **Two copper lists.** Every part installs its list in `COP2LC` and jumps to it
  with `COPJMP2` in the interrupt. `COP1LC` belongs to the loader.
* **Self modifying code**: speeds, minterms and addresses are written directly
  into instructions. In the source these places are labels like
  `LineMinterm equ *+2`.
* **Text with sprites.** In `SyreVektor`, `BlendVectorI/II`, `DottyQuack` and
  `SphereTrans` all eight sprites side by side are a window for text. It lies over the effect and doesn't cost a bitplane. New
  letters flicker because they are written with EOR three times.
* **Lines for the blitter fill** are drawn with one dot per row, and the first dot is
  inverted, so the corners don't leak.
* **The dark blue `$103`** is the background between all parts. Nearly each part
  fades to it and from it, so the change is invisible.
* **`FadeColour`** moves a colour one step closer to another one. Call it 15 times
  and every colour has arrived - no tables.
* **Unrolled loops** for all blits and dots that count. In the source they are
  `REPT` ... `ENDR`.
* **Hands off:** the level 7 interrupt is the button of a freezer cartridge.
  Press it and you get a flickering screen without bitplanes.

## Hidden parts and hidden code

### Code words

Type them on the keyboard while the demo is running:

| Code word | What happens |
|---|---|
| `i wanna see it now` | first secret part: stars and texts, with other music |
| `give it to me pleeez` | second secret part: sine dots and personal greetings |
| `you make me feel so good` | raster bars. For ever |

After that you need a reset. The keys are translated with the US keyboard layout.

The demo gives the code words away itself. `HALTMESSAGES.RAW` contains seven lines:
"There are 3 secret parts in this demo!", "Use the keyboard!", "We brake for
nobody ...", the three code words, and "Anarchy - a world of violence!". After each
part the loader puts the next one in the *first* copper list. Normally you
don't see it, because every part switches to the second list at the start of each
frame. It comes through for one frame when a part is too slow, and it stays on
the screen when the interrupts are stopped - which is probably the reason for the
name.

### A third secret part that doesn't exist

`Loader.s` has the code to load `SECRETPART3.$20000`, but there is no such file on
the disk and no code word that leads there. The third code word shows the
raster bars. The text of the first secret part says "there exist two secret parts more".

### Messages nobody was supposed to see

* **Contact note in `DOTTYQUACK`.** Between the tables there is a text that the demo
  never shows: contact Slammer "of Rednex" - his group before Anarchy - with
  a postal address, and "Coders are more than welcome!". The address is still
  in the source, but it was a private one from 1992, so please don't use it.
* **"xxxx dots"** in the second secret part: "there are xxxx dots in all. (hehe)".
  He never filled in the number. It is 3040.
* **The song.** The end scroller finishes with a rude Danish song about Quackbuster:
  "There's a few bytes left here so let's sing a song ...".

### Routines that are never called

| Where | What |
|---|---|
| `Loader.s`: `Reboot`, `Reboot2` | a correct reset, two times. In the second one the assembler left the letters `IN` as padding |
| `Loader.s`: `TrySecret3` | see above |
| `BootBlock.s`: `OldInitDisk` | another disk setup, from an older version |
| `BootBlock.s` | calculates the checksums of the sectors, and ignores them |
| `BlendVectorI.s`, `BlendVectorII.s`: `LinesNormal`, `LinesForFill` | change the line routine between normal lines and lines for filling. Was there a wireframe version? |
| `SecretPart1.s`: `ZoomOn` | a complete effect with bars, but nothing ever switches it on |
| `SecretPart1.s`: `MaxTime` | measures how much raster time the part needs. Never displayed |
| `SecretPart1.s`, `SecretIntro.s`: `mt_end` | stops the music |
| `BlendVectorI.s`, `BlendVectorII.s`, `DottyQuack.s` | a lonely `rts` here and there |

Other small remains: `SecretPart1` has positions for 500 stars but shows only 305
("I am to lazy to optimize it"), two damaged words in the graphics of `ScratchIt`
are repaired by its init routine, and the palette of a paint program is still in
front of its font. The end of `Loader.s` contains a piece of an executable file
(`$3f0`, `$3f2`: hunk types), because the player was included with its hunks.

## Forgotten on the disk

The disk was not clean, and Slammer's copy program always wrote complete tracks
from a buffer that it didn't clear. Everything here is rebuilt, too.

### The first version of WriterI (track 42)

`WRITERI.$60000` exists twice. The older one was deleted from the directory, but
the file is complete, with header: 2884 bytes. The demo had no name yet:

| Old version | Final version |
|---|---|
| "... present another new demo!" | "... present another new demo!" |
| "Which we'd like to call ..." | "Called In the kitchen ..." |

The code was corrected as well: the old one doesn't save the interrupt vector and
never switches the bitplane off. See `src/OldWriterI.s`.

### One bit

Tracks 126 to 159 are empty, except for one byte: a `$02` on track 154.

## The disk format

This is not an AmigaDOS disk, but the sectors are normal ones, that's why an ADF is
enough. A track has 5632 bytes (11 sectors), and "track" means one side: 0-159.

| Track 0 | |
|---|---|
| `$000` | boot block, `SLAM` at `$008` |
| `$400` | 20 bytes, one bit for each track: 1 = in use |
| `$414` | name of the disk, `IN THE KITCHEN` |
| `$440` | `SLAM` |
| `$49c` | directory, 28 bytes for each file: name (24), first track (1), length (3) |

A file starts with one sector: the name again, the length, and the list of its tracks,
ended by 0. 5120 bytes of data follow on the first track and 5632 on
each other one. Free space can be anywhere, but in fact all files are in
one piece. The bitmap still marks tracks 7-18 and 42 as free: the proof that these
files were really deleted.

## How the source was made

* `tools/disasm.py` (with `m68k.py` and `amiga.py`) writes the sources from the
  binaries and from the annotations in `tools/maps/`: names, types, comments.
* `tools/rept.py` is new: it folds unrolled code into `REPT` ... `ENDR`.
* `tools/mkdisk.py` is new: it builds and compares. With `--regenerate`
  it first makes `src/` and `data/` again from the original disk and the maps
  (this overwrites your changes). `src/Disk.s` and `src/Hardware.i` are always kept.
* `tools/planar2png.py` converts raw bitplanes to PNG.
* `tools/leftovers2png.py` is new: it makes the PNGs in `docs/leftovers/`.
* `tools/build.py` belongs to another project. It isn't used and wasn't changed.

What was checked: every program and the complete disk are identical to the original.
`src/SecretIntro.s` is not on the disk in this form; it is compared with the
decrunched data of `data/SecretIntro.crm`, and the crunched file is what goes on the
disk. The demo and the three code words were also tried in a simple emulator
written for this work, but not on a real Amiga.
