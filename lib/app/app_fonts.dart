/// Fixed-width fonts to try after `monospace`, which names no real font on
/// Windows (text would come out in the proportional UI font). Cascadia Mono
/// comes with Windows 11 and Windows Terminal; Consolas with every Windows.
/// Neither is on a Mac, so macOS keeps the font it uses now.
const monoFallback = ['Cascadia Mono', 'Consolas'];
