// The same unmodified Apple2js hardware components drive the offline viewer
// and the disk capture. No frame data, effects or musical notes live here.
import { CPU6502, FLAVOR_6502 } from '@whscullin/cpu6502';
import RAM from 'apple2js/js/ram';
import Apple2IO from 'apple2js/js/apple2io';
import { VideoModes2D, LoresPage2D, HiresPage2D } from 'apple2js/js/canvas';

export const CLOCK = 1023000;
export function machine(canvas: HTMLCanvasElement, charset = new Uint8Array(2048)) {
    const cpu = new CPU6502({ flavor: FLAVOR_6502 });
    const ram = new RAM(0, 0xbf);
    const mem = ram.getBuffer(0, 0xc0);
    const video = new VideoModes2D(canvas, false);
    const io = new Apple2IO(cpu, video);
    cpu.addPageHandler(ram);
    for (const p of [1, 2] as const) {
        cpu.addPageHandler(new LoresPage2D(video, p, [ram], charset, false));
        cpu.addPageHandler(new HiresPage2D(video, p, [ram]));
    }
    cpu.addPageHandler(io);
    io.reset();

    // Bus-level speaker taps for playback and recording. Each real $C030
    // access reverses the diaphragm, including accesses between video frames.
    const access = io.ioSwitch.bind(io);
    let edge: ((cycle: number) => void) | undefined;
    io.ioSwitch = (port, value) => {
        if ((port & 0xf0) === 0x30) edge?.(cpu.getCycles());
        return access(port, value);
    };
    return { cpu, mem, video, io,
        listen(fn: (cycle: number) => void) { edge = fn; },
        load(binary: Uint8Array) {
            if (!binary.length || binary.length > 0x6000) throw Error('Invalid payload');
            mem.set(binary, 0x6000);
            cpu.setPC(0x6000);
        },
        key(ascii: number) {
            io.keyDown(ascii);
            io.keyUp();
        },
    };
}

// Integrate the time spent at each speaker level over each PCM sample.
// The high-pass removes the DC component of a stationary speaker.
export function speaker(rate: number, start: number, emit: (value: number) => void) {
    const step = CLOCK / rate;
    let polarity = -1, cursor = start, end = start + step, area = 0, dc = -1;
    const alpha = 1 - Math.exp(-2 * Math.PI * 48 / rate);
    function run(to: number) {
        while (end <= to) {
            area += (end - cursor) * polarity;
            const input = area / step;
            dc += alpha * (input - dc);
            emit(0.22 * (input - dc));
            cursor = end; end += step; area = 0;
        }
        area += (to - cursor) * polarity;
        cursor = to;
    }
    return { run, toggle(at: number) { run(at); polarity *= -1; } };
}
