'use strict';

// Rebuild the bundled Russian font overlay from the stock atlas. Keep font2
// and the existing glyph grid; reconstruct the enlarged font1 between texels
// and tighten the alpha transition at heading edges. The Pricedown lettering's
// original grain and all glyph advance widths are retained.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');

const root = path.join(__dirname, '..', '..');
const source = path.join(root, 'gamefiles', 'models', 'fonts_r.txd');
const output = path.join(root, 'res', 'models', 'fonts_r.txd');
const input = fs.readFileSync(source);
const side = 512;
const scale = 2;
const large = side * scale;
const firstHeadingRow = 9 * 40;
const clamp = (n, low, high) => Math.min(high, Math.max(low, n));

function chunk(at, id) {
    assert(at + 12 <= input.length, 'Truncated TXD chunk');
    assert.equal(input.readUInt32LE(at), id, 'Unexpected TXD chunk');
    const body = at + 12;
    const end = body + input.readUInt32LE(at + 4);
    assert(end <= input.length, 'Truncated TXD data');
    return {at, body, end};
}

function resizeChunk(chunkBytes, size) {
    const header = Buffer.from(chunkBytes.subarray(0, 12));
    header.writeUInt32LE(size, 4);
    return header;
}

function unpackDXT3(blocks) {
    const pixels = Buffer.alloc(side * side * 4);
    const palette = new Uint8Array(12);
    for (let y = 0, at = 0; y < side; y += 4) {
        for (let x = 0; x < side; x += 4, at += 16) {
            for (let i = 0; i < 2; i++) {
                const c = blocks.readUInt16LE(at + 8 + 2 * i);
                palette[i * 3] = Math.round((c & 31) * 255 / 31);
                palette[i * 3 + 1] = Math.round(((c >> 5) & 63) * 255 / 63);
                palette[i * 3 + 2] = Math.round((c >> 11) * 255 / 31);
            }
            for (let i = 0; i < 3; i++) {
                palette[6 + i] = (2 * palette[i] + palette[3 + i]) / 3;
                palette[9 + i] = (palette[i] + 2 * palette[3 + i]) / 3;
            }
            const indices = blocks.readUInt32LE(at + 12);
            for (let i = 0; i < 16; i++) {
                const pixel = ((y + (i >> 2)) * side + x + (i & 3)) * 4;
                const color = ((indices >>> (i * 2)) & 3) * 3;
                pixels[pixel] = palette[color];
                pixels[pixel + 1] = palette[color + 1];
                pixels[pixel + 2] = palette[color + 2];
                pixels[pixel + 3] = ((blocks[at + (i >> 1)] >> ((i & 1) * 4)) & 15) * 17;
            }
        }
    }
    return pixels;
}

function refine(pixels) {
    const result = Buffer.alloc(large * large * 4);
    for (let y = 0; y < large; y++) {
        const sy = (y + 0.5) / scale - 0.5;
        const y0 = Math.floor(sy);
        const fy = sy - y0;
        const row0 = clamp(y0, 0, side - 1) * side;
        const row1 = clamp(y0 + 1, 0, side - 1) * side;
        for (let x = 0; x < large; x++) {
            const sx = (x + 0.5) / scale - 0.5;
            const x0 = Math.floor(sx);
            const fx = sx - x0;
            const left = clamp(x0, 0, side - 1);
            const right = clamp(x0 + 1, 0, side - 1);
            const a = (row0 + left) * 4;
            const b = (row0 + right) * 4;
            const c = (row1 + left) * 4;
            const d = (row1 + right) * 4;
            const dest = (y * large + x) * 4;
            for (let channel = 0; channel < 4; channel++) {
                const upper = pixels[a + channel] * (1 - fx) + pixels[b + channel] * fx;
                const lower = pixels[c + channel] * (1 - fx) + pixels[d + channel] * fx;
                result[dest + channel] = Math.round(upper * (1 - fy) + lower * fy);
            }
            // Tighten outlines only where covered texels meet transparent ones,
            // leaving the grain inside strokes and smaller text unchanged.
            if (sy >= firstHeadingRow &&
                Math.min(pixels[a + 3], pixels[b + 3], pixels[c + 3], pixels[d + 3]) < 17 &&
                Math.max(pixels[a + 3], pixels[b + 3], pixels[c + 3], pixels[d + 3]) > 128) {
                result[dest + 3] = Math.round(clamp(128 + (result[dest + 3] - 128) * 2.2, 0, 255));
            }
        }
    }
    return result;
}

const dictionary = chunk(0, 22);
assert.equal(dictionary.end, input.length);
const info = chunk(dictionary.body, 1);
assert.equal(input.readUInt16LE(info.body), 2, 'Expected exactly two original font textures');
const font2 = chunk(info.end, 21);
const font1 = chunk(font2.end, 21);
const native = chunk(font1.body, 1);
const p = native.body;
assert.equal(input.readUInt32LE(p), 8, 'Expected a D3D8 native texture');
assert.equal(input.toString('ascii', p + 8, p + 14), 'font1\0');
assert.equal(input.readUInt16LE(p + 80), side);
assert.equal(input.readUInt16LE(p + 82), side);
assert.equal(input[p + 85], 1, 'Expected a single mip level');
assert.equal(input[p + 87], 3, 'Expected DXT3');
assert.equal(input.readUInt32LE(p + 88), side * side);
assert.equal(p + 92 + side * side, native.end);

const pixels = refine(unpackDXT3(input.subarray(p + 92, native.end)));
const header = Buffer.from(input.subarray(p, p + 92));
header.writeUInt32LE((header.readUInt32LE(4) & ~0xFF) | 2, 4); // preserve addressing, linear filtering
header.writeUInt32LE(0x0500, 72); // D3D8 C8888, BGRA bytes
header.writeUInt16LE(large, 80);
header.writeUInt16LE(large, 82);
header[84] = 32;
header[87] = 0;
header.writeUInt32LE(pixels.length, 88);

const texturePayload = Buffer.concat([
    resizeChunk(input.subarray(native.at), header.length + pixels.length),
    header, pixels, input.subarray(native.end, font1.end)
]);
const payload = Buffer.concat([
    input.subarray(dictionary.body, font1.at),
    resizeChunk(input.subarray(font1.at), texturePayload.length),
    texturePayload, input.subarray(font1.end)
]);
const result = Buffer.concat([resizeChunk(input, payload.length), payload]);
if (process.argv.includes('--check')) {
    assert(fs.readFileSync(output).equals(result), 'The packaged Russian font needs regeneration');
    console.log('Packaged Russian font: 1024×1024 font1, original font2 and glyph layout.');
} else {
    fs.mkdirSync(path.dirname(output), {recursive: true});
    fs.writeFileSync(output, result);
    console.log('Built ' + path.relative(root, output));
}
