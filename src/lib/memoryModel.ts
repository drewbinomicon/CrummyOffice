import type {
  CalcSheet,
  DeckDocument,
  DrawDocument,
  LedgerDatabase,
  LoomSiteDocument,
  SigmaDocument,
  WriteDocument,
} from '../types/office';

export interface MemoryBreakdown {
  baseRuntimeBytes: number;
  documentDataBytes: number;
  tableOrGridBytes: number;
  imageCompressedBytes: number;
  imageDecodedLazyBytes: number;
  imageDecodedEagerBytes: number;
  totalFeatherBytes: number;
  totalLegacyEstimateBytes: number;
  lazySavingsPercent: number;
}

const BASE_WIN32_RUNTIME_BYTES = Math.round(1.45 * 1024 * 1024); // 1.45 MB executable + Win32 GDI + minimal CRT

export function estimateWriteMemory(
  doc: WriteDocument,
  lazyImageDecoding: boolean,
  zoomPercent: number
): MemoryBreakdown {
  let textBytes = 0;
  let tableBytes = 0;
  let imageCompressedBytes = 0;
  let imageDecodedEagerBytes = 0;
  let imageDecodedLazyBytes = 0;

  const zoomScale = Math.max(0.5, Math.min(2, zoomPercent / 100));
  let visibleImagesCounted = 0;

  for (const block of doc.blocks) {
    textBytes += 64;
    if (block.text) {
      textBytes += new TextEncoder().encode(block.text).length;
    }
    if (block.type === 'table' && block.rows) {
      for (const row of block.rows) {
        tableBytes += 32;
        for (const cell of row) {
          tableBytes += 24 + new TextEncoder().encode(cell).length;
        }
      }
    }
    if (block.type === 'image') {
      const w = block.naturalWidth || 1280;
      const h = block.naturalHeight || 720;
      const compressed = block.compressedBytes || 180_000;
      imageCompressedBytes += compressed;
      const fullRgba = w * h * 4;
      imageDecodedEagerBytes += fullRgba;

      if (lazyImageDecoding) {
        if (visibleImagesCounted < 1) {
          const displayW = Math.min(w, Math.round(680 * ((block.widthPercent || 90) / 100) * zoomScale));
          const displayH = Math.round((displayW / w) * h);
          imageDecodedLazyBytes += displayW * displayH * 3;
          visibleImagesCounted += 1;
        } else {
          imageDecodedLazyBytes += 64;
        }
      } else {
        imageDecodedLazyBytes += fullRgba;
      }
    }
  }

  const activeImageBytes = lazyImageDecoding ? imageDecodedLazyBytes : imageDecodedEagerBytes;
  const totalFeatherBytes = BASE_WIN32_RUNTIME_BYTES + textBytes + tableBytes + activeImageBytes;
  const totalLegacyEstimateBytes =
    142 * 1024 * 1024 + textBytes * 18 + tableBytes * 14 + imageDecodedEagerBytes * 2;

  const lazySavingsPercent =
    imageDecodedEagerBytes > 0
      ? Math.max(0, Math.round(((imageDecodedEagerBytes - imageDecodedLazyBytes) / imageDecodedEagerBytes) * 100))
      : 0;

  return {
    baseRuntimeBytes: BASE_WIN32_RUNTIME_BYTES,
    documentDataBytes: textBytes,
    tableOrGridBytes: tableBytes,
    imageCompressedBytes,
    imageDecodedLazyBytes,
    imageDecodedEagerBytes,
    totalFeatherBytes,
    totalLegacyEstimateBytes,
    lazySavingsPercent,
  };
}

export function estimateCalcMemory(sheet: CalcSheet): MemoryBreakdown {
  const entries = Object.entries(sheet.cells).filter(([, c]) => c.raw.trim() !== '');
  let cellBytes = 0;
  for (const [, cell] of entries) {
    cellBytes += 32 + new TextEncoder().encode(cell.raw).length;
  }
  const chunkOverhead = Math.max(1, Math.ceil(entries.length / 64)) * 512;
  const totalFeatherBytes = BASE_WIN32_RUNTIME_BYTES + cellBytes + chunkOverhead;
  const denseLegacyBytes = 158 * 1024 * 1024 + sheet.rows * sheet.cols * 256;

  return {
    baseRuntimeBytes: BASE_WIN32_RUNTIME_BYTES,
    documentDataBytes: chunkOverhead,
    tableOrGridBytes: cellBytes,
    imageCompressedBytes: 0,
    imageDecodedLazyBytes: 0,
    imageDecodedEagerBytes: 0,
    totalFeatherBytes,
    totalLegacyEstimateBytes: denseLegacyBytes,
    lazySavingsPercent: 0,
  };
}

export function estimateDeckMemory(doc: DeckDocument, activeSlideIndex: number): MemoryBreakdown {
  let textBytes = 0;
  let tableBytes = 0;
  let eagerImages = 0;
  let lazyImages = 0;
  let compressedImages = 0;

  doc.slides.forEach((slide, idx) => {
    textBytes += 96 + new TextEncoder().encode(slide.title + (slide.subtitle || '') + slide.notes).length;
    for (const b of slide.bullets) {
      textBytes += 24 + new TextEncoder().encode(b).length;
    }
    if (slide.tableRows) {
      for (const r of slide.tableRows) {
        for (const c of r) {
          tableBytes += 24 + new TextEncoder().encode(c).length;
        }
      }
    }
    if (slide.imageSrc) {
      compressedImages += 200_000;
      const fullRgba = 1280 * 800 * 4;
      eagerImages += fullRgba;
      if (idx === activeSlideIndex) {
        lazyImages += 640 * 400 * 3;
      } else {
        lazyImages += 64;
      }
    }
  });

  return {
    baseRuntimeBytes: BASE_WIN32_RUNTIME_BYTES,
    documentDataBytes: textBytes,
    tableOrGridBytes: tableBytes,
    imageCompressedBytes: compressedImages,
    imageDecodedLazyBytes: lazyImages,
    imageDecodedEagerBytes: eagerImages,
    totalFeatherBytes: BASE_WIN32_RUNTIME_BYTES + textBytes + tableBytes + lazyImages,
    totalLegacyEstimateBytes: 175 * 1024 * 1024 + eagerImages * 2 + textBytes * 20,
    lazySavingsPercent: eagerImages > 0 ? Math.round(((eagerImages - lazyImages) / eagerImages) * 100) : 0,
  };
}

export function estimateDrawMemory(doc: DrawDocument): MemoryBreakdown {
  const shapeBytes = doc.shapes.reduce(
    (sum, s) => sum + 96 + new TextEncoder().encode(s.label).length,
    0
  );
  return {
    baseRuntimeBytes: BASE_WIN32_RUNTIME_BYTES,
    documentDataBytes: shapeBytes,
    tableOrGridBytes: 0,
    imageCompressedBytes: 0,
    imageDecodedLazyBytes: 0,
    imageDecodedEagerBytes: 0,
    totalFeatherBytes: BASE_WIN32_RUNTIME_BYTES + shapeBytes,
    totalLegacyEstimateBytes: 130 * 1024 * 1024 + shapeBytes * 24,
    lazySavingsPercent: 0,
  };
}

export function estimateLedgerMemory(db: LedgerDatabase): MemoryBreakdown {
  const enc = new TextEncoder();
  let schemaBytes = 0;
  let rowBytes = 0;
  for (const table of db.tables) {
    schemaBytes += 128 + table.columns.length * 48;
    for (const row of table.rows) {
      rowBytes += 24;
      for (const val of Object.values(row)) {
        rowBytes += 8 + enc.encode(val).length;
      }
    }
  }
  // 4 KB B-tree page cache window (no JVM/HSQLDB heap)
  const pageCache = Math.max(4096, Math.ceil((schemaBytes + rowBytes) / 4096) * 4096);
  return {
    baseRuntimeBytes: BASE_WIN32_RUNTIME_BYTES,
    documentDataBytes: schemaBytes + pageCache,
    tableOrGridBytes: rowBytes,
    imageCompressedBytes: 0,
    imageDecodedLazyBytes: 0,
    imageDecodedEagerBytes: 0,
    totalFeatherBytes: BASE_WIN32_RUNTIME_BYTES + schemaBytes + rowBytes + pageCache,
    // LibreOffice Base spawns JVM + HSQLDB / Firebird (~210 MB resident)
    totalLegacyEstimateBytes: 212 * 1024 * 1024 + rowBytes * 22,
    lazySavingsPercent: 0,
  };
}

export function estimateSigmaMemory(doc: SigmaDocument): MemoryBreakdown {
  const enc = new TextEncoder();
  let formulaBytes = 0;
  for (const item of doc.items) {
    formulaBytes += 96 + enc.encode(item.name + item.expression + item.notes).length;
  }
  // Flat recursive glyph-box array (~16 KB active layout arena)
  const layoutArena = 16 * 1024;
  return {
    baseRuntimeBytes: BASE_WIN32_RUNTIME_BYTES,
    documentDataBytes: formulaBytes + layoutArena,
    tableOrGridBytes: 0,
    imageCompressedBytes: 0,
    imageDecodedLazyBytes: 0,
    imageDecodedEagerBytes: 0,
    totalFeatherBytes: BASE_WIN32_RUNTIME_BYTES + formulaBytes + layoutArena,
    totalLegacyEstimateBytes: 148 * 1024 * 1024 + formulaBytes * 30,
    lazySavingsPercent: 0,
  };
}

export function estimateLoomMemory(site: LoomSiteDocument): MemoryBreakdown {
  const enc = new TextEncoder();
  let domBytes = 0;
  let imageCompressed = 0;
  let lazyImg = 0;
  let eagerImg = 0;

  for (const sec of site.sections) {
    domBytes += 120 + enc.encode((sec.heading || '') + (sec.subheading || '') + (sec.body || '')).length;
    if (sec.items) {
      for (const it of sec.items) {
        domBytes += 48 + enc.encode(it.title + it.description).length;
      }
    }
    if (sec.tableRows) {
      for (const r of sec.tableRows) {
        for (const c of r) domBytes += 16 + enc.encode(c).length;
      }
    }
    if (sec.imageSrc) {
      imageCompressed += 190_000;
      eagerImg += 1280 * 800 * 4;
      lazyImg += 480 * 300 * 3;
    }
  }

  return {
    baseRuntimeBytes: BASE_WIN32_RUNTIME_BYTES,
    documentDataBytes: domBytes,
    tableOrGridBytes: 0,
    imageCompressedBytes: imageCompressed,
    imageDecodedLazyBytes: lazyImg,
    imageDecodedEagerBytes: eagerImg,
    totalFeatherBytes: BASE_WIN32_RUNTIME_BYTES + domBytes + lazyImg,
    // Modern Electron-based WYSIWYG site builders easily exceed 340 MB RAM
    totalLegacyEstimateBytes: 345 * 1024 * 1024 + eagerImg * 2 + domBytes * 24,
    lazySavingsPercent: eagerImg > 0 ? Math.round(((eagerImg - lazyImg) / eagerImg) * 100) : 0,
  };
}

export function formatBytes(bytes: number): string {
  if (bytes < 1024) return `${bytes} B`;
  if (bytes < 1024 * 1024) return `${(bytes / 1024).toFixed(1)} KB`;
  return `${(bytes / (1024 * 1024)).toFixed(2)} MB`;
}
