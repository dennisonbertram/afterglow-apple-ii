import { CLOCK, machine, speaker } from './machine';

const $ = (selector: string) => document.querySelector(selector)!;
const canvas = $('canvas') as HTMLCanvasElement;
const names = ['The tide', 'Orbit', 'Vortex', 'Crystal', 'Mirage', 'Echo'];
const buttons = names.map((name, i) => {
    const button = document.createElement('button');
    button.title = `${i + 1} · ${name}`;
    button.setAttribute('aria-label', button.title);
    button.onclick = () => select(49 + i);
    $('nav').append(button);
    return button;
});
const emu = machine(canvas);
const program = Uint8Array.from(atob($('#program').textContent!), c => c.charCodeAt(0));
emu.load(program);
let paused = false, audible = false, lastScene = -1, last = performance.now();
let target = emu.cpu.getCycles();
let audio: AudioContext | undefined;
let out: GainNode | undefined;
let schedule = 0, sink: ReturnType<typeof speaker> | undefined;
let samples: number[] = [];

function error(message: string) {
    $('#error').textContent = message;
    $('#error').removeAttribute('hidden');
}
function resetAudio() {
    out?.disconnect();
    out = undefined;
    sink = undefined;
    samples = [];
    if (audio && audible && !paused && !document.hidden) {
        out = audio.createGain();
        out.connect(audio.destination);
        schedule = audio.currentTime + .075;
        sink = speaker(audio.sampleRate, emu.cpu.getCycles(), value => samples.push(value));
    }
}
emu.listen(at => sink?.toggle(at));
function flushAudio() {
    if (!audio || !out || !sink) return;
    sink.run(emu.cpu.getCycles());
    if (!samples.length) return;
    const buf = audio.createBuffer(1, samples.length, audio.sampleRate);
    buf.getChannelData(0).set(samples);
    samples = [];
    const source = audio.createBufferSource();
    source.buffer = buf;
    source.connect(out);
    if (schedule < audio.currentTime || schedule > audio.currentTime + .24)
        schedule = audio.currentTime + .055;
    source.start(schedule);
    schedule += buf.duration;
}
async function sound() {
    try {
        if (!audio) audio = new AudioContext();
        await audio.resume();
        audible = !audible;
        resetAudio();
        $('#sound').setAttribute('aria-pressed', String(audible));
        $('#sound span').textContent = audible ? 'Sound on' : 'Sound off';
        $('#cross').toggleAttribute('hidden', audible);
        $('#waves').toggleAttribute('hidden', !audible);
    } catch {
        error('This browser could not enable audio. The demo will keep running silently.');
    }
}
function pause() {
    paused = !paused;
    $('#pause').setAttribute('aria-label', paused ? 'Resume' : 'Pause');
    $('#bars').toggleAttribute('hidden', paused);
    $('#play').toggleAttribute('hidden', !paused);
    last = performance.now();
    resetAudio();
}
function select(code: number) {
    if (paused) pause();
    emu.key(code);
}
async function full() {
    try {
        if (document.fullscreenElement) await document.exitFullscreen();
        else await canvas.requestFullscreen();
    } catch { error('Full screen is unavailable in this browser.'); }
}
$('#sound').addEventListener('click', sound);
$('#pause').addEventListener('click', pause);
$('#next').addEventListener('click', () => select(32));
$('#full').addEventListener('click', full);
canvas.addEventListener('dblclick', full);
if (!canvas.requestFullscreen) $('#full').setAttribute('hidden', '');
document.addEventListener('visibilitychange', () => {
    last = performance.now();
    resetAudio();
});
document.addEventListener('keydown', e => {
    if (e.altKey || e.metaKey || e.ctrlKey || e.repeat) return;
    const key = e.key.toUpperCase();
    if (key === 'M') void sound();
    else if (key === 'P') pause();
    else if (key === 'F') void full();
    else if (key === ' ' && e.target instanceof HTMLButtonElement &&
             e.target.matches(':focus-visible')) return;
    else if (/^[1-6 R]$/.test(key)) select(key.charCodeAt(0));
    else return;
    e.preventDefault();
});
function update(time: number) {
    if (!paused && !document.hidden) {
        target += Math.max(0, Math.min(100, time-last)) * CLOCK/1000;
        emu.cpu.stepCycles(Math.floor(target) - emu.cpu.getCycles());
        emu.io.tick();
        emu.video.blit();
        flushAudio();
        const scene = emu.mem[0x10];
        if (scene < names.length && scene !== lastScene) {
            $('#position').textContent = String(scene+1).padStart(2,'0');
            $('#name').textContent = names[scene];
            buttons.forEach((button, i) => {
                if (i === scene) button.setAttribute('aria-current', 'true');
                else button.removeAttribute('aria-current');
            });
            lastScene = scene;
        }
    }
    last = time;
    requestAnimationFrame(update);
}
requestAnimationFrame(update);
