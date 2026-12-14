# Afterglow

**[Play Afterglow in your browser](https://htmlpreview.github.io/?https://github.com/dennisonbertram/afterglow-apple-ii/blob/main/docs/index.html)** via HTMLPreview

A 64-second graphics and music demo for a 48 KiB NTSC Apple II. The program
fits in 19,968 bytes, including the artwork, lookup tables and score.

**Double-click [Afterglow.html](dist/Afterglow.html)** to run it offline.
Press **M** to hear the speaker and **F** for full screen. Try **4** for
the solid 3D crystal or **6** for the greeting. The six bars below the picture
also select scenes.

[Watch one loop with sound](dist/Afterglow.mp4) ·
[Boot the floppy](dist/Afterglow.dsk) ·
[Load the machine code](dist/Afterglow.bin)

![Six frames from the Apple II, in playback order](dist/Afterglow.png)

## What the 6502 does

| Key | Start | Scene | Technique |
| --- | ---: | --- | --- |
| 1 | 0:00 | The tide | Unpack the sunset, refract the reflected landscape one scanline at a time and sweep a highlight across the letters. |
| 2 | 0:08 | Orbit | Plot 256 points per frame and use a ring of old screen addresses to erase the trails. |
| 3 | 0:15 | Vortex | Mirror a quadrant of angle and depth data, then travel through a rotating low-resolution tunnel. |
| 4 | 0:23 | Crystal | Rotate six vertices, reject hidden faces and fill the triangles with pairs of color patterns above a moving grid. |
| 5 | 0:36 | Mirage | Rotate and zoom a repeating tile using fixed-point arithmetic and both halves of each low-resolution byte. |
| 6 | 0:44 | Echo | Twist a foil ribbon and generate 32 machine-code routines in the second graphics page to draw the waving text. |

The two musical voices share one speaker. Inside the graphics loops,
[music.s](src/music.s) advances two 16-bit phase counters and combines
their top bits. It reads `$C030` only when the speaker needs to change
state. The graphics workload affects the timing, particularly during Crystal.

Python prepares the original still artwork, the ribbon cross-sections, the
lettering, numerical tables and note sequences at build time. The 6502
computes the animation and sound during playback. There are no video frames
or audio samples in the program.

## Running the disk

Use a 48 KiB Apple II with a standard NMOS 6502 at about 1.023 MHz, a color
display and a 16-sector Disk II controller in slot 6. Mount the 140 KiB
DOS-order disk image in drive 1 and boot. It has its own loader and no
filesystem. An older machine that starts in the monitor needs this command.

```text
C600G
```

The loader reads tracks 1 through 6, turns off the disk motor and jumps to
`$6000`. If your emulator accepts a headerless binary, load
[Afterglow.bin](dist/Afterglow.bin) at `$6000` and start there instead.
No auxiliary RAM, enhanced CPU instructions or sound card are required.
Colors vary with the video hardware and display.

| Key | Player | Disk |
| --- | --- | --- |
| 1–6 | Jump to a scene | Same |
| Space | Advance to the next scene | Same |
| R | Return to the title | Same |
| P | Pause or resume | Pause, then press any key to resume |
| M | Toggle audio, initially off | Toggle speaker, initially on |
| F | Toggle full screen | No effect |

## Reading the code

Start with [main.s](src/main.s) for the scene dispatcher, keyboard and
quarter-square multiplication. [crystal.s](src/crystal.s) uses that multiply
to rotate the three axes of an octahedron and reflects the results to get the
opposite vertices. Each pair of scanlines shares edge calculations but has
its own fill pattern. [echo.s](src/echo.s) shows the 6502 writing opcodes
and screen addresses into RAM, then calling the new code.

| RAM | Use |
| --- | --- |
| `$0000–$01FF` | Zero-page variables and processor stack |
| `$0400–$0BFF` | Two low-resolution pages. The boot sector starts at `$0800` and is disposable after loading. |
| `$0C00–$1FFF` | State and working tables for the active scene |
| `$2000–$5FFF` | Two high-resolution pages, reused for textures, trails and generated code |
| `$6000–$ADFF` | Program, data and music. The loader pads through `$BFFF` with zeroes. |

## Building and recording

For the floppy and raw binary, install Make, Python 3.9 or newer and the
[cc65 toolchain](https://cc65.github.io/) with ca65 and ld65. From the
project root, run the following.

```sh
make disk
```

The offline player also needs Git, Node.js and npm. The first build fetches
the pinned Apple2js and cpu6502 revisions and esbuild. The finished HTML
contains everything it needs to run.

```sh
make
```

The same build refreshes `docs/index.html` so the player published on GitHub
Pages stays in sync with the offline file.

Build the disk and the Node.js capture tool together with this command.

```sh
make capture
```

To verify the disk, run the check on the test machine from the project root.

```sh
node build/capture.cjs --check
```

Omit the flag to record a complete run in addition to checking it.

```sh
node build/capture.cjs
```

The final step uses FFmpeg with libx264 and AAC. It writes a movie and a
six-frame preview under `build/replay/` and refuses to replace existing files.

```sh
sh tools/movie.sh
```

## What was verified

The [Apple2js](https://github.com/whscullin/apple2js) check started at the
slot 6 ROM entry with the original Apple II monitor installed. All 96 loaded
sectors matched the padded assembly binary and the drive switched off. One
63.69-second loop produced 896 animation frames across six scenes. Crystal
averaged 9.84 frames per second over its 128 frames. The check also exercised
pause, resume, mute, sound recovery, scene selection, advance and restart.
Testing was in emulation. A physical Apple II and Disk II remain untested.

The HTML player uses the same emulator CPU, memory, video and I/O components
and starts the program directly at `$6000`. The recording starts after disk
loading and samples the emulated picture at 30 fps. Its mono track comes
from the timing of the Apple II speaker accesses. Neither the player nor
the disk image includes Apple firmware.

[Apple2js](https://github.com/whscullin/apple2js/tree/ee0aed25f73c69d0245e86a2a5fccb3324c3056c)
and [cpu6502](https://github.com/whscullin/cpu6502/tree/dca469ab95e38a3fa1a63e95be2f65aa155dc86d)
are by Will Scullin and contributors. Their MIT license is included in the
standalone player.
