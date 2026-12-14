AS = ca65
LD = ld65
PY = python3
.PHONY: all disk player capture
all: disk player
disk: dist/Afterglow.dsk dist/Afterglow.bin
player: dist/Afterglow.html docs/index.html
capture: disk build/capture.cjs

build dist:
	mkdir -p $@
build/boot.bin: src/boot.s src/boot.cfg | build
	$(AS) --cpu 6502 src/boot.s -o build/boot.o
	$(LD) -C src/boot.cfg build/boot.o -o $@
build/tables.inc: tools/tables.py | build
	$(PY) $< > $@
build/art.inc: tools/art.py | build
	$(PY) $< > $@
build/score.inc: tools/score.py | build
	$(PY) $< > $@
build/echo.inc: tools/echo.py tools/art.py | build
	$(PY) -B $< > $@
build/afterglow.bin: $(filter-out src/boot.s,$(wildcard src/*.s)) src/demo.cfg build/tables.inc build/art.inc build/score.inc build/echo.inc | build
	$(AS) --cpu 6502 -I build -g -l build/afterglow.lst src/main.s -o build/afterglow.o
	$(LD) -C src/demo.cfg build/afterglow.o -o $@ -Ln build/labels -m build/afterglow.map
	wc -c $@
dist/Afterglow.dsk: build/boot.bin build/afterglow.bin tools/disk.py | dist
	$(PY) tools/disk.py build/boot.bin build/afterglow.bin $@
dist/Afterglow.bin: build/afterglow.bin | dist
	cp $< $@
build/player.js: player/machine.ts player/player.ts tools/emulator.sh | build
	sh tools/emulator.sh player/player.ts --minify --platform=browser --outfile=$@
dist/Afterglow.html: build/player.js build/afterglow.bin player/index.html tools/wrap.py | dist
	$(PY) tools/wrap.py
docs/index.html: dist/Afterglow.html
	mkdir -p docs
	cp $< $@
build/capture.cjs: player/machine.ts tools/capture.ts tools/emulator.sh | build
	sh tools/emulator.sh tools/capture.ts --platform=node --outfile=$@
