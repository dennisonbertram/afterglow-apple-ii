/**
 * Run the genuine Disk II ROM, compare the resulting 24K with the assembled
 * payload, then capture a whole loop. Only a pixel sink is stubbed. Apple2js
 * runs the CPU, the disk sequencer, soft switches and both video decoders.
 * Build with make capture, then run node build/capture.cjs from the root.
 */
import assert from 'node:assert/strict';
import { readFileSync, writeFileSync, createWriteStream, existsSync } from 'node:fs';
import { createGzip } from 'node:zlib';
import { once } from 'node:events';
import { createHash } from 'node:crypto';
import { CLOCK, machine, speaker } from '../player/machine';
import DiskII from 'apple2js/js/cards/disk2';
import Monitor from 'apple2js/js/roms/system/original';
import characters from 'apple2js/js/roms/character/apple2_char';

const flags = new Set(process.argv.slice(2));
const recording = !flags.has('--check');
const base = existsSync('afterglow.bin') ? '' : 'build/';
const symbols: Record<string,number> = {};
for (const [, address, name] of readFileSync(base+'labels','utf8').matchAll(/^al (\w+) \.(\w+)$/gm))
    symbols[name] = parseInt(address,16);
const binary = readFileSync(base+'afterglow.bin');
const disk = readFileSync('dist/Afterglow.dsk');
assert.equal(disk.length, 143360);
assert.equal(symbols.start, 0x6000);
assert.equal(disk[0], 1);
const hex = (i: number) => '$'+i.toString(16).padStart(4,'0');
const sha = (bytes: Uint8Array) => createHash('sha256').update(bytes).digest('hex');
const surface = {
    width: 560, height: 384,
    getContext: () => ({
        createImageData: (w: number,h: number) => ({ data: new Uint8ClampedArray(w*h*4) }),
        putImageData() {}, drawImage() {},
    }),
};
// No real browser is necessary to consume the emulator's own ImageData.
Object.assign(globalThis, { document: {createElement: () => surface}, window: {setTimeout, clearTimeout} });
const emu = machine(surface as unknown as HTMLCanvasElement, characters);
const {cpu,io,video,mem} = emu;
const card = new DiskII(io, { driveLight() {}, label() {}, dirty(_, changed) {
    assert.equal(changed, false, 'Unexpected disk write');
}});
cpu.addPageHandler(new Monitor());
io.setSlot(6, card);

const ioRead = io.ioSwitch.bind(io);
const ports = new Set<number>();
let started = false, stopped = false;
io.ioSwitch = (p,v) => {
    if (started) ports.add(p);
    else if (p === 0xe8) stopped = true;
    return ioRead(p,v);
};
function toPC(address: number, budget: number) {
    cpu.stepCyclesDebug(budget, () => cpu.getPC() === address);
    assert(cpu.getPC() === address,
        `Waiting for ${hex(address)}, stopped at ${hex(cpu.getPC())}, track ${mem[0x41]}, sector ${mem[0x3d]}, destination ${hex(mem[0x27]*256)}`);
}

async function main() {
    await card.setBinary(1, 'Afterglow', 'dsk', Uint8Array.from(disk).buffer);
    cpu.reset();
    // On the pre-Autostart Apple II the operator enters C600G at the monitor.
    cpu.setPC(0xc600);
    toPC(0x6000, CLOCK*35);
    const expected = Buffer.alloc(0x6000);
    binary.copy(expected);
    const loaded = mem.subarray(0x6000,0xc000);
    assert.equal(sha(loaded),sha(expected), 'Disk payload and assembled code differ');
    assert(stopped, 'Loader never switched off the motor');
    console.log('Booted via slot 6. All 96 sectors matched. Motor off.', cpu.getCycles(), 'cycles.');
    if (flags.has('--boot')) return;
    started = true;
    toPC(symbols.run_frame, CLOCK*2);
    if (flags.has('--profile')) {
        // Use the actual keyboard so that transitions still run. Attribute
        // time between markers to the routine just entered.
        emu.key(52);
        toPC(symbols.run_frame,2*CLOCK);
        const stages = ['clear_shape','project','triangle','grid_motion','show'];
        const boundaries = new Map(stages.map(name => [symbols[name],name]));
        const costs = new Map<string,number>();
        let section = 'start', last = cpu.getCycles(), tick = 0, worst = 0;
        const begin = last;
        cpu.stepCyclesDebug(CLOCK*35, () => {
            const pc = cpu.getPC();
            const name = boundaries.get(pc);
            if (name) {
                costs.set(section,(costs.get(section) || 0)+cpu.getCycles()-last);
                last = cpu.getCycles();
                section = name;
            }
            if (pc === symbols.sample) {
                if (tick) worst = Math.max(worst, cpu.getCycles()-tick);
                tick = cpu.getCycles();
            }
            return pc === symbols.enter;
        });
        assert.equal(cpu.getPC(),symbols.enter);
        const fps = CLOCK * 128/(cpu.getCycles()-begin);
        for (const [key,val] of costs) console.log(key, Math.round(val/128), 'cycles/frame');
        console.log('Crystal',fps.toFixed(2),'fps, longest audio interval',worst,'cycles');
        assert(fps >= 9 && worst < 2046, 'Slow crystal or audible drawing stalls');
        return;
    }
    const start = cpu.getCycles();
    const pcm = new Int16Array(48000*120);
    let samples = 0;
    const sound = speaker(48000, start, v => { pcm[samples++] = Math.round(v * 32767); });
    const stats = Array.from({length: 6}, () => ({
        frames: 0, cycles: 0, ticks: 0, gaps: [] as number[], edges: 0,
        states: new Set<string>(), start: -1,
    }));
    let scene = 0, done = false, lastFrame = 0, lastTick = 0;
    emu.listen(cycle => {
        stats[scene].edges++;
        sound.toggle(cycle);
    });
    const track = () => {
        const pc = cpu.getPC();
        const columnRoutine = scene === 5 && pc >= 0x4000 && pc < 0x6000 && (pc & 255) < 131;
        if (!columnRoutine && (pc < 0x6000 || pc >= 0x6000+binary.length))
            throw Error('Execution left the demo at '+hex(pc));
        if (pc === symbols.enter && scene === 5) {
            done = true;
            return true;
        }
        if (pc === symbols.run_frame) frameStart();
        else if (pc === symbols.sample) {
            const current = cpu.getCycles();
            if (lastTick) stats[scene].gaps.push(current-lastTick);
            lastTick = current;
            stats[scene].ticks++;
        }
        return false;
    };
    function frameStart() {
        const next = mem[0x10];
        if (next !== scene) {
            assert.equal(next, scene+1);
            scene = next;
            lastTick = lastFrame = 0;
        }
        const st = stats[scene];
        if (st.start < 0) st.start = (cpu.getCycles()-start)/CLOCK;
        if (lastFrame) st.cycles += cpu.getCycles()-lastFrame;
        lastFrame = cpu.getCycles();
        assert.equal(mem[0x11],st.frames++);
    }
    frameStart();
    const gz = recording ? createGzip({level: 3}) : undefined;
    const file = gz?.pipe(createWriteStream(base+'movie.rgb.gz'));
    let frames = 0;
    while (!done && frames < 30*115) {
        const deadline = start + ++frames*CLOCK/30;
        cpu.stepCyclesDebug(deadline-cpu.getCycles(),track);
        io.tick();
        video.blit();
        assert(!video.isText() && !video.isMixed());
        const page = video.pageMode;
        const data = video.isHires() ? video.getHiresPage(page) : video.getLoresPage(page);
        const pixels = data.imageData.data;
        const rgb = Buffer.allocUnsafe(280*192*3);
        for (let i=0, j=0; i<pixels.length; i+=8) {
            rgb[j++] = pixels[i]; rgb[j++] = pixels[i+1]; rgb[j++] = pixels[i+2];
        }
        if (rgb.some(v => v > 0)) stats[scene].states.add(sha(rgb));
        if (gz && !gz.write(rgb)) await once(gz,'drain');
        sound.run(cpu.getCycles());
    }
    assert(done, 'The demo never wrapped around');
    if (gz && file) {
        gz.end();
        await once(file,'finish');
        writeFileSync(base+'speaker.pcm', new Uint8Array(pcm.buffer,0,samples*2));
    }
    assert(samples < pcm.length);
    for (const [i, s] of stats.entries()) {
        s.gaps.sort((a,b) => a-b);
        const pct = (p:number) => s.gaps[Math.floor(p*(s.gaps.length-1))];
        const fps = (s.frames-1)*CLOCK/s.cycles;
        console.log(`Scene ${i+1} at ${s.start.toFixed(2)}s: ${s.frames} frames, ${fps.toFixed(2)} fps, ${s.states.size} distinct nonblack captures, ${s.edges} speaker edges, sample gaps p10/50/90/max ${[.1,.5,.9,1].map(pct).join('/')}`);
        assert.equal(s.frames, mem[symbols.lengths+i] || 256);
        assert(s.states.size > 40 && s.edges > 100);
        if (i === 3) assert(fps >= 9, 'Slow crystal');
        assert(pct(1) < 2046, 'A drawing operation blocked audio for more than two milliseconds');
    }
    console.log('Capture:', frames,'video frames,',samples,'PCM samples,', (samples/48000).toFixed(2),'s');
    // Before any browser controls are involved, check the assembly keyboard path.
    toPC(symbols.run_frame, 2*CLOCK);
    emu.key(77);
    toPC(symbols.run_frame,CLOCK);
    const silent = stats[scene].edges;
    cpu.stepCycles(300000);
    assert.equal(stats[scene].edges,silent,'M did not silence the speaker');
    emu.key(77);
    cpu.stepCycles(400000);
    assert(stats[scene].edges > silent,'M did not restore sound');
    emu.key(80);
    toPC(symbols.pause,CLOCK);
    const held = mem[0x11];
    cpu.stepCycles(100000);
    assert.equal(mem[0x11],held);
    emu.key(80);
    toPC(symbols.run_frame,CLOCK);
    assert.notEqual(mem[0x11],held);
    for (const [key,index] of [[52,3],[32,4],[82,0]]) {
        emu.key(key);
        toPC(symbols.run_frame,2*CLOCK);
        assert.equal(mem[0x10],index);
    }
    assert.deepEqual([...ports].sort((a,b)=>a-b), [0,16,48,80,82,84,85,86,87]);
    console.log('Loop, mute/recovery, pause/resume, select/next/restart and I/O whitelist passed.');
}
main().then(() => process.exit(0)).catch(err => { console.error(err); process.exit(1); });
