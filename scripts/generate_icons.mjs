import { deflateSync } from 'node:zlib';
import { mkdirSync, writeFileSync } from 'node:fs';

const crcTable = Array.from({ length: 256 }, (_, value) => {
  let c = value;
  for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1;
  return c >>> 0;
});

function crc32(buffer) {
  let crc = 0xffffffff;
  for (const byte of buffer) crc = crcTable[(crc ^ byte) & 0xff] ^ (crc >>> 8);
  return (crc ^ 0xffffffff) >>> 0;
}

function chunk(type, data) {
  const name = Buffer.from(type);
  const length = Buffer.alloc(4);
  length.writeUInt32BE(data.length);
  const checksum = Buffer.alloc(4);
  checksum.writeUInt32BE(crc32(Buffer.concat([name, data])));
  return Buffer.concat([length, name, data, checksum]);
}

function png(width, height, paint) {
  const raw = Buffer.alloc((width * 4 + 1) * height);
  for (let y = 0; y < height; y++) {
    const row = y * (width * 4 + 1);
    raw[row] = 0;
    for (let x = 0; x < width; x++) {
      const [r, g, b, a] = paint(x / width, y / height, x, y, width, height);
      const offset = row + 1 + x * 4;
      raw[offset] = r;
      raw[offset + 1] = g;
      raw[offset + 2] = b;
      raw[offset + 3] = a;
    }
  }
  const header = Buffer.alloc(13);
  header.writeUInt32BE(width, 0);
  header.writeUInt32BE(height, 4);
  header[8] = 8;
  header[9] = 6;
  return Buffer.concat([
    Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]),
    chunk('IHDR', header),
    chunk('IDAT', deflateSync(raw, { level: 9 })),
    chunk('IEND', Buffer.alloc(0)),
  ]);
}

function iconPaint(x, y, _, __, width, height, foreground = true) {
  const scale = Math.min(width, height);
  const u = x * scale;
  const v = y * scale;
  const stroke = scale * 0.055;
  const box = [scale * 0.15, scale * 0.27, scale * 0.70, scale * 0.52];
  let color = foreground ? [217, 249, 157, 255] : [17, 19, 21, 255];
  if (!foreground) {
    const corner = Math.max(0, Math.min(1, Math.min(u, v, scale - u, scale - v) / scale));
    color = [17 + corner * 10, 19 + corner * 10, 21 + corner * 10, 255];
  }
  const inRect = (px, py, left, top, right, bottom, thickness) =>
    px >= left - thickness && px <= right + thickness && py >= top - thickness && py <= bottom + thickness &&
    (px <= left + thickness || px >= right - thickness || py <= top + thickness || py >= bottom - thickness);
  const circle = Math.abs(Math.hypot(u - scale * 0.5, v - scale * 0.51) - scale * 0.15) < stroke / 2;
  const hood = inRect(u, v, scale * 0.32, scale * 0.17, scale * 0.68, scale * 0.28, stroke) ||
    Math.abs(Math.hypot(u - scale * 0.32, v - scale * 0.27) - scale * 0.055) < stroke / 2 ||
    Math.abs(Math.hypot(u - scale * 0.68, v - scale * 0.27) - scale * 0.055) < stroke / 2;
  const body = inRect(u, v, ...box, stroke);
  if (body || circle || hood) return [217, 249, 157, 255];
  return foreground ? [0, 0, 0, 0] : color;
}

function ico(images) {
  const header = Buffer.alloc(6);
  header.writeUInt16LE(0, 0);
  header.writeUInt16LE(1, 2);
  header.writeUInt16LE(images.length, 4);
  const directory = Buffer.alloc(images.length * 16);
  let offset = header.length + directory.length;
  images.forEach((image, index) => {
    const entry = index * 16;
    directory[entry] = image.size >= 256 ? 0 : image.size;
    directory[entry + 1] = image.size >= 256 ? 0 : image.size;
    directory.writeUInt16LE(image.data.length, entry + 8);
    directory.writeUInt32LE(offset, entry + 12);
    offset += image.data.length;
  });
  return Buffer.concat([header, directory, ...images.map((image) => image.data)]);
}

const sizes = [16, 32, 48, 64, 128, 256];
const windowsImages = sizes.map((size) => ({ size, data: png(size, size, (x, y, px, py, w, h) => iconPaint(x, y, px, py, w, h, false)) }));
mkdirSync('windows/runner/resources', { recursive: true });
writeFileSync('windows/runner/resources/app_icon.ico', ico(windowsImages));
mkdirSync('assets/branding', { recursive: true });
writeFileSync('assets/branding/icon.png', png(512, 512, (x, y, px, py, w, h) => iconPaint(x, y, px, py, w, h, false)));
mkdirSync('web/icons', { recursive: true });
for (const size of [192, 512]) {
  const data = png(size, size, (x, y, px, py, w, h) => iconPaint(x, y, px, py, w, h, false));
  writeFileSync(`web/icons/Icon-${size}.png`, data);
  writeFileSync(`web/icons/Icon-maskable-${size}.png`, data);
}
writeFileSync('web/favicon.png', png(32, 32, (x, y, px, py, w, h) => iconPaint(x, y, px, py, w, h, false)));

const densities = { mdpi: 48, hdpi: 72, xhdpi: 96, xxhdpi: 144, xxxhdpi: 192 };
for (const [density, size] of Object.entries(densities)) {
  const directory = `android/app/src/main/res/mipmap-${density}`;
  mkdirSync(directory, { recursive: true });
  const data = png(size, size, (x, y, px, py, w, h) => iconPaint(x, y, px, py, w, h, false));
  writeFileSync(`${directory}/ic_launcher.png`, data);
  writeFileSync(`${directory}/ic_launcher_round.png`, data);
  const foregroundDirectory = `android/app/src/main/res/drawable-${density}`;
  mkdirSync(foregroundDirectory, { recursive: true });
  writeFileSync(`${foregroundDirectory}/ic_launcher_foreground.png`, png(size, size, (x, y, px, py, w, h) => iconPaint(x, y, px, py, w, h, true)));
}

mkdirSync('.tools', { recursive: true });
writeFileSync('.tools/sample-frameone.png', png(1440, 960, (x, y) => {
  const sky = [35 + x * 18 + y * 8, 53 + x * 16 + y * 14, 67 + x * 22 + y * 18];
  if (Math.hypot(x - 0.73, y - 0.29) < 0.105) return [238, 198, 137, 255];
  const ground = 0.68 + x * 0.035;
  if (y > ground) {
    const road = Math.abs(x - 0.5 - (y - ground) * 0.42) < 0.11;
    return road ? [45, 49, 51, 255] : [31 + y * 15, 39 + y * 13, 37 + y * 12, 255];
  }
  for (let i = 0; i < 9; i++) {
    const left = 0.07 + i * 0.105;
    const top = 0.34 + ((i * 7) % 5) * 0.045;
    if (x > left && x < left + 0.075 && y > top && y < ground) {
      const window = ((x - left) * 140) % 22 > 8 && ((y - top) * 140) % 26 > 9;
      return window ? [197, 177, 132, 255] : [49 + i * 3, 61 + i * 2, 66 + i * 2, 255];
    }
  }
  return [...sky.map(Math.round), 255];
}));

console.log('Generated Android/Windows icons and a local test photograph.');
