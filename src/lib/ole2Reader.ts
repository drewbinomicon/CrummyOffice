import type { CalcSheet, DeckDocument, WriteBlock, WriteDocument } from '../types/office';
import { cellKey } from './formulaEngine';

const OLE2_MAGIC = [0xd0, 0xcf, 0x11, 0xe0, 0xa1, 0xb1, 0x1a, 0xe1];
const ENDOFCHAIN = 0xfffffffe;
const FREESECT = 0xffffffff;
const MAXREGSECT = 0xfffffffa;

interface DirEntry {
  name: string;
  objectType: number;
  startSector: number;
  streamSize: number;
}

class Ole2Container {
  private bytes: Uint8Array;
  private view: DataView;
  private sectorSize: number;
  private miniSectorSize: number;
  private miniCutoff: number;
  private fat: Uint32Array;
  private miniFat: Uint32Array;
  private entries: DirEntry[];
  private rootMiniStream: Uint8Array;

  constructor(buffer: ArrayBuffer) {
    this.bytes = new Uint8Array(buffer);
    this.view = new DataView(buffer);

    if (this.bytes.length < 512) {
      throw new Error('File is too small to be a valid OLE2 compound document.');
    }
    for (let i = 0; i < 8; i++) {
      if (this.bytes[i] !== OLE2_MAGIC[i]) {
        throw new Error('Invalid OLE2 signature (not a legacy binary Office file).');
      }
    }

    const sectorShift = this.view.getUint16(30, true);
    const miniSectorShift = this.view.getUint16(32, true);
    this.sectorSize = 1 << Math.min(Math.max(sectorShift, 9), 12);
    this.miniSectorSize = 1 << Math.min(Math.max(miniSectorShift, 6), 9);

    const numFatSectors = this.view.getUint32(44, true);
    const firstDirSector = this.view.getUint32(48, true);
    this.miniCutoff = this.view.getUint32(56, true) || 4096;
    const firstMiniFatSector = this.view.getUint32(60, true);
    const numMiniFatSectors = this.view.getUint32(64, true);
    const firstDifatSector = this.view.getUint32(68, true);
    const numDifatSectors = this.view.getUint32(72, true);

    // 1. Collect FAT sector indices from header DIFAT (109 entries) + DIFAT chain
    const fatSectorIds: number[] = [];
    for (let i = 0; i < 109; i++) {
      const sid = this.view.getUint32(76 + i * 4, true);
      if (sid <= MAXREGSECT) fatSectorIds.push(sid);
    }

    let difatSec = firstDifatSector;
    let difatGuard = 0;
    const entriesPerDifat = this.sectorSize / 4 - 1;
    while (difatSec <= MAXREGSECT && difatGuard < Math.min(numDifatSectors + 2, 1024)) {
      const off = this.sectorOffset(difatSec);
      if (off + this.sectorSize > this.bytes.length) break;
      for (let i = 0; i < entriesPerDifat; i++) {
        const sid = this.view.getUint32(off + i * 4, true);
        if (sid <= MAXREGSECT) fatSectorIds.push(sid);
      }
      difatSec = this.view.getUint32(off + entriesPerDifat * 4, true);
      difatGuard++;
    }

    // 2. Build FAT table
    const fatEntriesPerSector = this.sectorSize / 4;
    const fatCount = Math.min(fatSectorIds.length, Math.max(numFatSectors, fatSectorIds.length), 8192);
    const fatTable = new Uint32Array(fatCount * fatEntriesPerSector);
    for (let i = 0; i < fatCount; i++) {
      const off = this.sectorOffset(fatSectorIds[i]);
      if (off + this.sectorSize > this.bytes.length) continue;
      for (let j = 0; j < fatEntriesPerSector; j++) {
        fatTable[i * fatEntriesPerSector + j] = this.view.getUint32(off + j * 4, true);
      }
    }
    this.fat = fatTable;

    // 3. Build MiniFAT table
    if (firstMiniFatSector <= MAXREGSECT && numMiniFatSectors > 0) {
      const miniFatRaw = this.readChain(firstMiniFatSector, numMiniFatSectors * this.sectorSize);
      const mfView = new DataView(miniFatRaw.buffer, miniFatRaw.byteOffset, miniFatRaw.byteLength);
      const count = Math.floor(miniFatRaw.byteLength / 4);
      this.miniFat = new Uint32Array(count);
      for (let i = 0; i < count; i++) {
        this.miniFat[i] = mfView.getUint32(i * 4, true);
      }
    } else {
      this.miniFat = new Uint32Array(0);
    }

    // 4. Parse Directory Entries
    const dirBytes = this.readChain(firstDirSector, 4 * 1024 * 1024);
    const dirView = new DataView(dirBytes.buffer, dirBytes.byteOffset, dirBytes.byteLength);
    this.entries = [];
    for (let off = 0; off + 128 <= dirBytes.byteLength; off += 128) {
      const nameLen = dirView.getUint16(off + 64, true);
      const objectType = dirBytes[off + 66];
      if (objectType === 0 || nameLen < 2 || nameLen > 64) continue;
      let name = '';
      for (let i = 0; i < nameLen - 2; i += 2) {
        const ch = dirView.getUint16(off + i, true);
        if (ch === 0) break;
        name += String.fromCharCode(ch);
      }
      const startSector = dirView.getUint32(off + 116, true);
      const streamSize = dirView.getUint32(off + 120, true);
      this.entries.push({ name, objectType, startSector, streamSize });
    }

    // 5. Load Root Entry Mini-Stream container
    const root = this.entries.find((e) => e.objectType === 5);
    if (root && root.startSector <= MAXREGSECT && root.streamSize > 0) {
      this.rootMiniStream = this.readChain(root.startSector, root.streamSize);
    } else {
      this.rootMiniStream = new Uint8Array(0);
    }
  }

  private sectorOffset(secId: number): number {
    return (secId + 1) * this.sectorSize;
  }

  private readChain(startSector: number, maxBytes: number): Uint8Array {
    const chunks: Uint8Array[] = [];
    const visited = new Set<number>();
    let sec = startSector;
    let total = 0;
    const cap = Math.min(maxBytes, 32 * 1024 * 1024);

    while (sec <= MAXREGSECT && sec !== ENDOFCHAIN && sec !== FREESECT && !visited.has(sec) && total < cap) {
      visited.add(sec);
      const off = this.sectorOffset(sec);
      if (off < 0 || off >= this.bytes.length) break;
      const take = Math.min(this.sectorSize, this.bytes.length - off, cap - total);
      chunks.push(this.bytes.subarray(off, off + take));
      total += take;
      sec = sec < this.fat.length ? this.fat[sec] : ENDOFCHAIN;
    }

    const out = new Uint8Array(total);
    let pos = 0;
    for (const c of chunks) {
      out.set(c, pos);
      pos += c.length;
    }
    return out;
  }

  private readMiniChain(startSector: number, size: number): Uint8Array {
    const out = new Uint8Array(Math.min(size, this.rootMiniStream.length));
    const visited = new Set<number>();
    let sec = startSector;
    let pos = 0;
    while (sec <= MAXREGSECT && sec !== ENDOFCHAIN && sec !== FREESECT && !visited.has(sec) && pos < out.length) {
      visited.add(sec);
      const off = sec * this.miniSectorSize;
      if (off >= this.rootMiniStream.length) break;
      const take = Math.min(this.miniSectorSize, this.rootMiniStream.length - off, out.length - pos);
      out.set(this.rootMiniStream.subarray(off, off + take), pos);
      pos += take;
      sec = sec < this.miniFat.length ? this.miniFat[sec] : ENDOFCHAIN;
    }
    return out.subarray(0, pos);
  }

  public getStream(name: string): Uint8Array | null {
    const lower = name.toLowerCase();
    const entry = this.entries.find((e) => e.objectType === 2 && e.name.toLowerCase() === lower);
    if (!entry || entry.streamSize === 0) return null;
    if (entry.streamSize < this.miniCutoff && this.rootMiniStream.length > 0) {
      return this.readMiniChain(entry.startSector, entry.streamSize);
    }
    return this.readChain(entry.startSector, entry.streamSize);
  }
}

export function isOle2Buffer(buf: ArrayBuffer): boolean {
  if (buf.byteLength < 8) return false;
  const u8 = new Uint8Array(buf, 0, 8);
  for (let i = 0; i < 8; i++) {
    if (u8[i] !== OLE2_MAGIC[i]) return false;
  }
  return true;
}

function decodeCp1252(bytes: Uint8Array): string {
  try {
    return new TextDecoder('windows-1252').decode(bytes);
  } catch {
    let s = '';
    for (let i = 0; i < bytes.length; i++) s += String.fromCharCode(bytes[i]);
    return s;
  }
}

function decodeUtf16Le(bytes: Uint8Array): string {
  try {
    return new TextDecoder('utf-16le').decode(bytes);
  } catch {
    let s = '';
    for (let i = 0; i + 1 < bytes.length; i += 2) {
      s += String.fromCharCode(bytes[i] | (bytes[i + 1] << 8));
    }
    return s;
  }
}

/* ============================================================================
 * 1. LEGACY WORD 97–2003 (.doc) PARSER
 * ============================================================================ */

function extractWordPieceTableText(wordDoc: Uint8Array, tableStream: Uint8Array): string {
  if (wordDoc.length < 0x1aa) return '';
  const wv = new DataView(wordDoc.buffer, wordDoc.byteOffset, wordDoc.byteLength);
  // FIB Word 97+ offsets: fcClx at 0x01A2, lcbClx at 0x01A6
  const fcClx = wv.getUint32(0x01a2, true);
  const lcbClx = wv.getUint32(0x01a6, true);
  if (lcbClx === 0 || fcClx + lcbClx > tableStream.length) return '';

  let pos = fcClx;
  const end = fcClx + lcbClx;
  const tv = new DataView(tableStream.buffer, tableStream.byteOffset, tableStream.byteLength);

  // Skip optional Grpprl (clxt == 1) records until PlcPcd (clxt == 2)
  while (pos < end && tableStream[pos] === 1) {
    if (pos + 3 > end) return '';
    const cbGrpprl = tv.getUint16(pos + 1, true);
    pos += 3 + cbGrpprl;
  }
  if (pos + 5 > end || tableStream[pos] !== 2) return '';

  const lcbPcd = tv.getUint32(pos + 1, true);
  pos += 5;
  if (pos + lcbPcd > end || lcbPcd < 12) return '';

  // PlcPcd has (n + 1) 4-byte CPs followed by n 8-byte PCD structures
  const n = Math.floor((lcbPcd - 4) / 12);
  if (n <= 0 || n > 100000) return '';

  const cpBase = pos;
  const pcdBase = pos + (n + 1) * 4;
  const chunks: string[] = [];

  for (let i = 0; i < n; i++) {
    const cpStart = tv.getUint32(cpBase + i * 4, true);
    const cpEnd = tv.getUint32(cpBase + (i + 1) * 4, true);
    if (cpEnd <= cpStart) continue;
    const charCount = Math.min(cpEnd - cpStart, 500000);

    const fcRaw = tv.getUint32(pcdBase + i * 8 + 2, true);
    const isCompressedAnsi = (fcRaw & 0x40000000) !== 0;
    const byteOffset = isCompressedAnsi ? (fcRaw & 0x3fffffff) >> 1 : fcRaw & 0x3fffffff;

    if (byteOffset >= wordDoc.length) continue;
    if (isCompressedAnsi) {
      const sliceEnd = Math.min(byteOffset + charCount, wordDoc.length);
      chunks.push(decodeCp1252(wordDoc.subarray(byteOffset, sliceEnd)));
    } else {
      const sliceEnd = Math.min(byteOffset + charCount * 2, wordDoc.length);
      chunks.push(decodeUtf16Le(wordDoc.subarray(byteOffset, sliceEnd)));
    }
  }
  return chunks.join('');
}

function cleanWordControlChars(raw: string): WriteBlock[] {
  // Word uses \r (0x0D) for paragraphs, \x07 for table cells, \x0B for soft breaks, \x13..\x15 for fields
  const stripped = raw
    .replace(/\x13[^\x14\x15]*\x14([^\x15]*)\x15/g, '$1')
    .replace(/\x13[^\x15]*\x15/g, '')
    .replace(/[\x01\x02\x05\x08\x0c\x13\x14\x15]/g, '')
    .replace(/\x0b/g, '\n');

  const blocks: WriteBlock[] = [];
  const rawLines = stripped.split(/\r\n|\r|\n/);
  let idx = 0;

  let pendingTableRows: string[][] = [];
  const flushTable = () => {
    if (pendingTableRows.length > 0) {
      const maxCols = Math.max(...pendingTableRows.map((r) => r.length), 1);
      const normalized = pendingTableRows.map((r) => {
        const copy = [...r];
        while (copy.length < maxCols) copy.push('');
        return copy;
      });
      blocks.push({ id: `doc-${idx++}`, type: 'table', hasHeader: true, rows: normalized });
      pendingTableRows = [];
    }
  };

  for (const line of rawLines) {
    if (line.includes('\x07')) {
      const cells = line
        .split('\x07')
        .map((c) => c.replace(/[\x00-\x1f]/g, '').trim())
        .filter((_, ci, arr) => ci < arr.length - 1 || arr[ci] !== '');
      if (cells.length > 0 && cells.some((c) => c.length > 0)) {
        pendingTableRows.push(cells);
      }
      continue;
    }
    flushTable();
    const cleaned = line.replace(/[\x00-\x08\x0e-\x1f]/g, '').trim();
    if (!cleaned) continue;
    blocks.push({
      id: `doc-${idx++}`,
      type: idx === 1 && cleaned.length < 110 ? 'heading1' : 'paragraph',
      text: cleaned,
    });
  }
  flushTable();

  return blocks;
}

function fallbackPrintableRuns(bytes: Uint8Array): WriteBlock[] {
  const text = decodeCp1252(bytes);
  const matches = text.match(/[A-Za-z0-9 ,.;:'"()\-–—!?/%$@#&+=]{18,}/g) || [];
  const seen = new Set<string>();
  const blocks: WriteBlock[] = [];
  let idx = 0;
  for (const m of matches) {
    const trimmed = m.trim();
    if (trimmed.length < 18 || seen.has(trimmed)) continue;
    if (/^(Root Entry|WordDocument|1Table|0Table|SummaryInformation|Microsoft Word)/i.test(trimmed)) continue;
    seen.add(trimmed);
    blocks.push({
      id: `doc-fb-${idx++}`,
      type: idx === 1 && trimmed.length < 90 ? 'heading1' : 'paragraph',
      text: trimmed,
    });
    if (blocks.length >= 200) break;
  }
  return blocks;
}

export function extractLegacyDoc(buffer: ArrayBuffer, filename: string): WriteDocument {
  const ole = new Ole2Container(buffer);
  const wordDoc = ole.getStream('WordDocument');
  if (!wordDoc || wordDoc.length < 32) {
    throw new Error('Could not find a WordDocument stream inside this .doc file.');
  }

  const wv = new DataView(wordDoc.buffer, wordDoc.byteOffset, wordDoc.byteLength);
  const flags = wv.getUint16(10, true);
  const isEncrypted = (flags & 0x0100) !== 0;
  if (isEncrypted) {
    throw new Error('This legacy .doc file is password-encrypted and cannot be decrypted locally.');
  }

  const useTable1 = (flags & 0x0200) !== 0;
  const tableStream = ole.getStream(useTable1 ? '1Table' : '0Table') || ole.getStream(useTable1 ? '0Table' : '1Table');

  let blocks: WriteBlock[] = [];
  if (tableStream) {
    const extracted = extractWordPieceTableText(wordDoc, tableStream);
    if (extracted.trim().length > 0) {
      blocks = cleanWordControlChars(extracted);
    }
  }

  if (blocks.length === 0) {
    // Fallback for Word 6.0 / 95 files (fcMin at 0x18, fcMac at 0x1C)
    const fcMin = wv.getUint32(0x18, true);
    const fcMac = wv.getUint32(0x1c, true);
    if (fcMin >= 0x20 && fcMac > fcMin && fcMac <= wordDoc.length) {
      blocks = cleanWordControlChars(decodeCp1252(wordDoc.subarray(fcMin, fcMac)));
    }
  }

  if (blocks.length === 0) {
    blocks = fallbackPrintableRuns(wordDoc);
  }

  return {
    title: filename,
    fontFamily: 'serif',
    fontSizePx: 16,
    blocks:
      blocks.length > 0
        ? blocks
        : [
            {
              id: 'doc-empty',
              type: 'paragraph',
              text: 'Opened legacy .doc binary container (no extractable text runs found).',
            },
          ],
  };
}

/* ============================================================================
 * 2. LEGACY EXCEL 97–2003 BIFF8 (.xls) PARSER
 * ============================================================================ */

function decodeRkValue(rk: number): number {
  const isDiv100 = (rk & 0x01) !== 0;
  const isInt = (rk & 0x02) !== 0;
  let val: number;
  if (isInt) {
    val = rk >> 2;
  } else {
    const buf = new ArrayBuffer(8);
    const dv = new DataView(buf);
    dv.setUint32(0, 0, true);
    dv.setUint32(4, rk & 0xfffffffc, true);
    val = dv.getFloat64(0, true);
  }
  return isDiv100 ? val / 100 : val;
}

function parseSstRecords(stream: Uint8Array, startOffset: number): { strings: string[]; nextOffset: number } {
  const sv = new DataView(stream.buffer, stream.byteOffset, stream.byteLength);
  const firstLen = sv.getUint16(startOffset + 2, true);
  const payloads: Uint8Array[] = [stream.subarray(startOffset + 4, startOffset + 4 + firstLen)];
  let pos = startOffset + 4 + firstLen;

  // Gather immediate CONTINUE (0x003C) records
  while (pos + 4 <= stream.length) {
    const op = sv.getUint16(pos, true);
    const len = sv.getUint16(pos + 2, true);
    if (op !== 0x003c) break;
    payloads.push(stream.subarray(pos + 4, Math.min(pos + 4 + len, stream.length)));
    pos += 4 + len;
  }

  // Stream reader across SST + CONTINUE boundaries
  let pIdx = 0;
  let pOff = 8; // skip cstTotal (4) + cstUnique (4)
  if (payloads[0].length < 8) return { strings: [], nextOffset: pos };
  const p0View = new DataView(payloads[0].buffer, payloads[0].byteOffset, payloads[0].byteLength);
  const uniqueCount = Math.min(p0View.getUint32(4, true), 50000);

  const readByte = (): number => {
    while (pIdx < payloads.length && pOff >= payloads[pIdx].length) {
      pIdx++;
      pOff = 0;
    }
    if (pIdx >= payloads.length) return -1;
    return payloads[pIdx][pOff++];
  };

  const readU16 = (): number => {
    const lo = readByte();
    const hi = readByte();
    if (lo < 0 || hi < 0) return -1;
    return lo | (hi << 8);
  };

  const readU32 = (): number => {
    const lo = readU16();
    const hi = readU16();
    if (lo < 0 || hi < 0) return -1;
    return (lo | (hi << 16)) >>> 0;
  };

  const strings: string[] = [];
  for (let i = 0; i < uniqueCount; i++) {
    const charCount = readU16();
    const flags = readByte();
    if (charCount < 0 || flags < 0) break;

    let isUtf16 = (flags & 0x01) !== 0;
    const hasExt = (flags & 0x04) !== 0;
    const hasRich = (flags & 0x08) !== 0;

    const richRuns = hasRich ? Math.max(0, readU16()) : 0;
    const extBytes = hasExt ? Math.max(0, readU32()) : 0;

    let str = '';
    for (let c = 0; c < charCount; c++) {
      // If we hit a CONTINUE boundary mid-string, first byte of CONTINUE is new encoding flag
      if (pIdx < payloads.length && pOff >= payloads[pIdx].length) {
        pIdx++;
        pOff = 0;
        if (pIdx >= payloads.length) break;
        const contFlag = payloads[pIdx][pOff++];
        isUtf16 = (contFlag & 0x01) !== 0;
      }
      if (isUtf16) {
        const ch = readU16();
        if (ch < 0) break;
        str += String.fromCharCode(ch);
      } else {
        const b = readByte();
        if (b < 0) break;
        str += String.fromCharCode(b);
      }
    }
    strings.push(str);

    // Skip rich text formatting runs (4 bytes each) + phonetic ext bytes
    const skip = richRuns * 4 + extBytes;
    for (let s = 0; s < skip; s++) {
      if (readByte() < 0) break;
    }
  }

  return { strings, nextOffset: pos };
}

export function extractLegacyXls(buffer: ArrayBuffer, filename: string): CalcSheet {
  const ole = new Ole2Container(buffer);
  const stream = ole.getStream('Workbook') || ole.getStream('Book');
  if (!stream || stream.length < 8) {
    throw new Error('Could not find a Workbook/Book stream inside this .xls file.');
  }

  const sv = new DataView(stream.buffer, stream.byteOffset, stream.byteLength);
  let sst: string[] = [];
  const cells: CalcSheet['cells'] = {};
  let maxRow = 0;
  let maxCol = 0;
  let bofCount = 0;

  let pos = 0;
  while (pos + 4 <= stream.length) {
    const op = sv.getUint16(pos, true);
    const len = sv.getUint16(pos + 2, true);
    const dataOff = pos + 4;
    if (dataOff + len > stream.length) break;

    if (op === 0x0809) {
      // BOF
      bofCount++;
      // Stop after first worksheet if we already parsed globals (1) + sheet 1 (2)
      if (bofCount > 2 && Object.keys(cells).length > 0) break;
    } else if (op === 0x002f) {
      throw new Error('This legacy .xls workbook is password-encrypted and cannot be opened locally.');
    } else if (op === 0x00fc) {
      // SST
      const res = parseSstRecords(stream, pos);
      sst = res.strings;
      pos = res.nextOffset;
      continue;
    } else if (bofCount >= 2) {
      if (op === 0x00fd && len >= 10) {
        // LABELSST
        const r = sv.getUint16(dataOff, true);
        const c = sv.getUint16(dataOff + 2, true);
        const idx = sv.getUint32(dataOff + 6, true);
        if (r < 200 && c < 40) {
          const val = sst[idx] ?? '';
          if (val !== '') {
            cells[cellKey(r, c)] = { raw: val, bold: r === 0 };
            if (r > maxRow) maxRow = r;
            if (c > maxCol) maxCol = c;
          }
        }
      } else if (op === 0x0204 && len >= 8) {
        // LABEL
        const r = sv.getUint16(dataOff, true);
        const c = sv.getUint16(dataOff + 2, true);
        const cch = sv.getUint16(dataOff + 6, true);
        if (r < 200 && c < 40 && dataOff + 8 + cch <= stream.length) {
          const hasFlag = len >= 9 + cch;
          const val = hasFlag
            ? (stream[dataOff + 8] & 1) !== 0
              ? decodeUtf16Le(stream.subarray(dataOff + 9, Math.min(dataOff + 9 + cch * 2, dataOff + len)))
              : decodeCp1252(stream.subarray(dataOff + 9, Math.min(dataOff + 9 + cch, dataOff + len)))
            : decodeCp1252(stream.subarray(dataOff + 8, dataOff + 8 + cch));
          if (val.trim()) {
            cells[cellKey(r, c)] = { raw: val.trim(), bold: r === 0 };
            if (r > maxRow) maxRow = r;
            if (c > maxCol) maxCol = c;
          }
        }
      } else if (op === 0x0203 && len >= 14) {
        // NUMBER
        const r = sv.getUint16(dataOff, true);
        const c = sv.getUint16(dataOff + 2, true);
        const num = sv.getFloat64(dataOff + 6, true);
        if (r < 200 && c < 40 && Number.isFinite(num)) {
          cells[cellKey(r, c)] = { raw: String(Number(num.toFixed(6))) };
          if (r > maxRow) maxRow = r;
          if (c > maxCol) maxCol = c;
        }
      } else if (op === 0x027e && len >= 10) {
        // RK
        const r = sv.getUint16(dataOff, true);
        const c = sv.getUint16(dataOff + 2, true);
        const num = decodeRkValue(sv.getUint32(dataOff + 6, true));
        if (r < 200 && c < 40 && Number.isFinite(num)) {
          cells[cellKey(r, c)] = { raw: String(Number(num.toFixed(6))) };
          if (r > maxRow) maxRow = r;
          if (c > maxCol) maxCol = c;
        }
      } else if (op === 0x00bd && len >= 12) {
        // MULRK
        const r = sv.getUint16(dataOff, true);
        const colFirst = sv.getUint16(dataOff + 2, true);
        const colLast = sv.getUint16(dataOff + len - 2, true);
        const count = colLast - colFirst + 1;
        if (r < 200 && count > 0) {
          for (let i = 0; i < count; i++) {
            const c = colFirst + i;
            const rkOff = dataOff + 4 + i * 6 + 2;
            if (c >= 40 || rkOff + 4 > dataOff + len - 2) break;
            const num = decodeRkValue(sv.getUint32(rkOff, true));
            if (Number.isFinite(num)) {
              cells[cellKey(r, c)] = { raw: String(Number(num.toFixed(6))) };
              if (r > maxRow) maxRow = r;
              if (c > maxCol) maxCol = c;
            }
          }
        }
      } else if (op === 0x0006 && len >= 20) {
        // FORMULA (read cached numeric result when not a special string/bool marker)
        const r = sv.getUint16(dataOff, true);
        const c = sv.getUint16(dataOff + 2, true);
        const marker = sv.getUint16(dataOff + 12, true);
        if (r < 200 && c < 40 && marker !== 0xffff) {
          const num = sv.getFloat64(dataOff + 6, true);
          if (Number.isFinite(num)) {
            cells[cellKey(r, c)] = { raw: String(Number(num.toFixed(6))) };
            if (r > maxRow) maxRow = r;
            if (c > maxCol) maxCol = c;
          }
        }
      } else if (op === 0x0205 && len >= 8) {
        // BOOLERR
        const r = sv.getUint16(dataOff, true);
        const c = sv.getUint16(dataOff + 2, true);
        const bVal = stream[dataOff + 6];
        const isErr = stream[dataOff + 7];
        if (r < 200 && c < 40) {
          cells[cellKey(r, c)] = { raw: isErr ? '#ERR' : bVal ? 'TRUE' : 'FALSE' };
          if (r > maxRow) maxRow = r;
          if (c > maxCol) maxCol = c;
        }
      }
    }

    pos = dataOff + len;
  }

  return {
    name: filename,
    rows: Math.max(36, maxRow + 10),
    cols: Math.max(10, maxCol + 4),
    cells,
  };
}

/* ============================================================================
 * 3. LEGACY POWERPOINT 97–2003 (.ppt) PARSER
 * ============================================================================ */

export function extractLegacyPpt(buffer: ArrayBuffer, filename: string): DeckDocument {
  const ole = new Ole2Container(buffer);
  const rawStream = ole.getStream('PowerPoint Document');
  if (!rawStream || rawStream.length < 16) {
    throw new Error('Could not find a PowerPoint Document stream inside this .ppt file.');
  }
  const pptStream: Uint8Array = rawStream;

  const sv = new DataView(pptStream.buffer, pptStream.byteOffset, pptStream.byteLength);
  const slideGroups: string[][] = [];
  let currentGroup: string[] = [];

  const flushGroup = () => {
    const cleaned = currentGroup.map((s) => s.trim()).filter(Boolean);
    if (cleaned.length > 0) slideGroups.push(cleaned);
    currentGroup = [];
  };

  function walkRecords(start: number, end: number, depth: number) {
    if (depth > 16) return;
    let pos = start;
    while (pos + 8 <= end) {
      const verInst = sv.getUint16(pos, true);
      const recType = sv.getUint16(pos + 2, true);
      const recLen = sv.getUint32(pos + 4, true);
      const payloadStart = pos + 8;
      const payloadEnd = Math.min(payloadStart + recLen, end);
      const isContainer = (verInst & 0x000f) === 0x000f;

      if (recType === 0x03ee || recType === 0x03f3) {
        // Slide container or SlidePersistAtom -> starts a new slide boundary
        flushGroup();
      }

      if (recType === 0x0fa0) {
        // TextCharsAtom (UTF-16LE)
        const txt = decodeUtf16Le(pptStream.subarray(payloadStart, payloadEnd))
          .replace(/\r/g, '\n')
          .replace(/[\x00-\x08\x0b-\x1f]/g, '');
        txt.split('\n').forEach((line) => {
          if (line.trim()) currentGroup.push(line.trim());
        });
      } else if (recType === 0x0fa8) {
        // TextBytesAtom (Latin-1 / CP1252)
        const txt = decodeCp1252(pptStream.subarray(payloadStart, payloadEnd))
          .replace(/\r/g, '\n')
          .replace(/[\x00-\x08\x0b-\x1f]/g, '');
        txt.split('\n').forEach((line) => {
          if (line.trim()) currentGroup.push(line.trim());
        });
      } else if (isContainer && recLen > 0) {
        walkRecords(payloadStart, payloadEnd, depth + 1);
      }

      if (recLen === 0 && !isContainer) {
        pos = payloadStart;
      } else {
        pos = payloadEnd;
      }
    }
  }

  walkRecords(0, pptStream.length, 0);
  flushGroup();

  const slides: DeckDocument['slides'] = slideGroups.slice(0, 60).map((lines, idx) => ({
    id: `ppt-s-${idx}`,
    layout: idx === 0 ? 'title' : 'content',
    title: lines[0] || `Slide ${idx + 1}`,
    subtitle: idx === 0 && lines.length > 1 ? lines[1] : '',
    bullets: idx === 0 ? lines.slice(2) : lines.slice(1),
    notes: '',
  }));

  return {
    title: filename,
    slides:
      slides.length > 0
        ? slides
        : [
            {
              id: 'ppt-s-0',
              layout: 'title',
              title: filename,
              subtitle: 'Legacy PowerPoint 97–2003 binary presentation',
              bullets: [],
              notes: '',
            },
          ],
  };
}
