/**
 * Generates a real, Windows 95–11 compatible multi-resolution .ico binary
 * (32x32 and 16x16 uncompressed 32-bit BGRA DIB frames + 1-bit AND masks)
 * depicting the CrummyOffice chocolate-chip cookie crumb and marching ants icon.
 */

const CRUMMY_SVG_SOURCE = `<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32">
  <rect x="1" y="1" width="30" height="30" rx="5" fill="#FFFBEB" stroke="#784212" stroke-width="1.5"/>
  <path d="M11 8.5L15.5 6.5L21 8L24.5 11.5L23.5 16.5L25 20L20.5 23.5L15 24L10 21.5L8.5 16.5L10.5 12.5Z" fill="#D99B52" stroke="#784212" stroke-width="1.3" stroke-linejoin="round"/>
  <path d="M12 10L15.5 8.3L20 9.5L17.5 12L12.5 12.5Z" fill="#ECC07F"/>
  <circle cx="15" cy="13" r="1.6" fill="#4A2511"/>
  <circle cx="20.2" cy="14.2" r="1.4" fill="#4A2511"/>
  <circle cx="16.5" cy="18.8" r="1.5" fill="#4A2511"/>
  <circle cx="12.6" cy="17.8" r="1.1" fill="#4A2511"/>
  <circle cx="26.8" cy="24.2" r="1.1" fill="#C4833B"/>
  <ellipse cx="6.8" cy="19.6" rx="1.6" ry="1.9" fill="#1E1B18"/>
  <circle cx="7.4" cy="16.7" r="1.1" fill="#1E1B18"/>
  <circle cx="8.0" cy="14.3" r="1.2" fill="#1E1B18"/>
  <ellipse cx="15.5" cy="25.8" rx="1.9" ry="1.35" fill="#1E1B18"/>
  <circle cx="18.5" cy="25.7" r="1.05" fill="#1E1B18"/>
  <circle cx="20.8" cy="25.5" r="1.15" fill="#1E1B18"/>
</svg>`;

function renderFallbackPixels(size: number): Uint8ClampedArray {
  // Deterministic procedural raster fallback (cookie crumb + chocolate chips + marching ants)
  const rgba = new Uint8ClampedArray(size * size * 4);
  const scale = size / 32;
  const setPx = (x: number, y: number, r: number, g: number, b: number, a = 255) => {
    const idx = (y * size + x) * 4;
    rgba[idx] = r;
    rgba[idx + 1] = g;
    rgba[idx + 2] = b;
    rgba[idx + 3] = a;
  };
  const chips = [
    [15, 13, 1.8],
    [20.2, 14.2, 1.5],
    [16.5, 18.8, 1.6],
    [12.6, 17.8, 1.2],
  ];
  const ants = [
    [6.8, 19.6, 1.7],
    [7.4, 16.7, 1.2],
    [8.0, 14.3, 1.3],
    [15.5, 25.8, 1.7],
    [18.5, 25.7, 1.2],
    [20.8, 25.5, 1.3],
  ];
  for (let y = 0; y < size; y++) {
    for (let x = 0; x < size; x++) {
      const ux = x / scale;
      const uy = y / scale;
      if (ux < 1 || uy < 1 || ux >= 31 || uy >= 31) {
        setPx(x, y, 120, 66, 18);
      } else {
        setPx(x, y, 255, 251, 235);
      }
      if (Math.hypot(ux - 16.5, uy - 15.2) <= 7.8) {
        setPx(x, y, 217, 155, 82);
      }
      for (const [cx, cy, cr] of chips) {
        if (Math.hypot(ux - cx, uy - cy) <= cr) setPx(x, y, 74, 37, 17);
      }
      for (const [ax, ay, ar] of ants) {
        if (Math.hypot(ux - ax, uy - ay) <= ar) setPx(x, y, 30, 27, 24);
      }
    }
  }
  return rgba;
}

async function rasterizeSvgToRgba(size: number): Promise<Uint8ClampedArray> {
  if (typeof Image === 'undefined' || typeof document === 'undefined') {
    return renderFallbackPixels(size);
  }
  return new Promise((resolve) => {
    const img = new Image();
    const svgBlob = new Blob([CRUMMY_SVG_SOURCE], { type: 'image/svg+xml;charset=utf-8' });
    const url = URL.createObjectURL(svgBlob);
    img.onload = () => {
      try {
        const canvas = document.createElement('canvas');
        canvas.width = size;
        canvas.height = size;
        const ctx = canvas.getContext('2d');
        if (!ctx) {
          URL.revokeObjectURL(url);
          resolve(renderFallbackPixels(size));
          return;
        }
        ctx.clearRect(0, 0, size, size);
        ctx.drawImage(img, 0, 0, size, size);
        const data = ctx.getImageData(0, 0, size, size).data;
        URL.revokeObjectURL(url);
        resolve(data);
      } catch {
        URL.revokeObjectURL(url);
        resolve(renderFallbackPixels(size));
      }
    };
    img.onerror = () => {
      URL.revokeObjectURL(url);
      resolve(renderFallbackPixels(size));
    };
    img.src = url;
  });
}

function buildDibFrame(size: number, rgba: Uint8ClampedArray): Uint8Array {
  const headerSize = 40;
  const xorSize = size * size * 4;
  // 1-bpp AND mask rows padded to 32-bit boundary
  const andStride = Math.ceil(size / 32) * 4;
  const andSize = andStride * size;
  const buf = new ArrayBuffer(headerSize + xorSize + andSize);
  const view = new DataView(buf);
  const bytes = new Uint8Array(buf);

  // BITMAPINFOHEADER (Win95–11 compatible uncompressed DIB)
  view.setUint32(0, headerSize, true); // biSize
  view.setInt32(4, size, true); // biWidth
  view.setInt32(8, size * 2, true); // biHeight (doubled for XOR + AND masks)
  view.setUint16(12, 1, true); // biPlanes
  view.setUint16(14, 32, true); // biBitCount (32-bit BGRA)
  view.setUint32(16, 0, true); // biCompression (BI_RGB)
  view.setUint32(20, xorSize + andSize, true); // biSizeImage

  // Bottom-up BGRA pixel data
  let offset = headerSize;
  for (let y = size - 1; y >= 0; y--) {
    for (let x = 0; x < size; x++) {
      const src = (y * size + x) * 4;
      bytes[offset++] = rgba[src + 2]; // B
      bytes[offset++] = rgba[src + 1]; // G
      bytes[offset++] = rgba[src]; // R
      bytes[offset++] = rgba[src + 3]; // A
    }
  }

  // Bottom-up 1-bit AND mask (bit=1 means transparent)
  const andBase = headerSize + xorSize;
  for (let y = size - 1; y >= 0; y--) {
    const rowOut = andBase + (size - 1 - y) * andStride;
    for (let x = 0; x < size; x++) {
      const alpha = rgba[(y * size + x) * 4 + 3];
      if (alpha < 128) {
        bytes[rowOut + (x >> 3)] |= 0x80 >> (x & 7);
      }
    }
  }

  return bytes;
}

export async function generateCrummyIcoBytes(): Promise<Uint8Array> {
  const sizes = [32, 16];
  const frames: { size: number; data: Uint8Array }[] = [];
  for (const s of sizes) {
    const rgba = await rasterizeSvgToRgba(s);
    frames.push({ size: s, data: buildDibFrame(s, rgba) });
  }

  const dirSize = 6 + frames.length * 16;
  const totalSize = dirSize + frames.reduce((sum, f) => sum + f.data.length, 0);
  const out = new Uint8Array(totalSize);
  const view = new DataView(out.buffer);

  // ICONDIR header
  view.setUint16(0, 0, true); // idReserved
  view.setUint16(2, 1, true); // idType (1 = ICO)
  view.setUint16(4, frames.length, true); // idCount

  let dataOffset = dirSize;
  frames.forEach((f, idx) => {
    const entryOffset = 6 + idx * 16;
    out[entryOffset] = f.size === 256 ? 0 : f.size;
    out[entryOffset + 1] = f.size === 256 ? 0 : f.size;
    out[entryOffset + 2] = 0; // bColorCount
    out[entryOffset + 3] = 0; // bReserved
    view.setUint16(entryOffset + 4, 1, true); // wPlanes
    view.setUint16(entryOffset + 6, 32, true); // wBitCount
    view.setUint32(entryOffset + 8, f.data.length, true); // dwBytesInRes
    view.setUint32(entryOffset + 12, dataOffset, true); // dwImageOffset
    out.set(f.data, dataOffset);
    dataOffset += f.data.length;
  });

  return out;
}

export async function downloadCrummyIco() {
  const bytes = await generateCrummyIcoBytes();
  const blob = new Blob([bytes.buffer as ArrayBuffer], { type: 'image/x-icon' });
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = 'crummyoffice.ico';
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}
