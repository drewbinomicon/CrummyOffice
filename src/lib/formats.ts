import JSZip from 'jszip';
import type {
  CalcSheet,
  DeckDocument,
  DrawDocument,
  LedgerDatabase,
  LedgerTable,
  LoomSiteDocument,
  SigmaDocument,
  WriteBlock,
  WriteDocument,
} from '../types/office';
import { cellKey, colIndexToLetter, evaluateCell } from './formulaEngine';
import {
  extractLegacyDoc,
  extractLegacyPpt,
  extractLegacyXls,
  isOle2Buffer,
} from './ole2Reader';
import { buildMathMlDocument } from './mathParser';
import { buildLoomCss, buildLoomHtmlString } from './loomBuilder';

interface ImagePayload {
  bytes: Uint8Array;
  ext: 'jpg' | 'png' | 'gif' | 'webp';
  mime: string;
  dataUrl: string;
}

function bytesToBase64(bytes: Uint8Array): string {
  const chunkSize = 0x8000;
  let binary = '';
  for (let i = 0; i < bytes.length; i += chunkSize) {
    const slice = bytes.subarray(i, Math.min(i + chunkSize, bytes.length));
    let part = '';
    for (let j = 0; j < slice.length; j++) part += String.fromCharCode(slice[j]);
    binary += part;
  }
  return btoa(binary);
}

function base64ToBytes(b64: string): Uint8Array {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function detectImageFormat(bytes: Uint8Array, mimeHint?: string): { ext: ImagePayload['ext']; mime: string } {
  if (bytes.length >= 8 && bytes[0] === 0x89 && bytes[1] === 0x50 && bytes[2] === 0x4e && bytes[3] === 0x47) {
    return { ext: 'png', mime: 'image/png' };
  }
  if (bytes.length >= 3 && bytes[0] === 0xff && bytes[1] === 0xd8 && bytes[2] === 0xff) {
    return { ext: 'jpg', mime: 'image/jpeg' };
  }
  if (bytes.length >= 4 && bytes[0] === 0x47 && bytes[1] === 0x49 && bytes[2] === 0x46) {
    return { ext: 'gif', mime: 'image/gif' };
  }
  if (bytes.length >= 12 && bytes[0] === 0x52 && bytes[1] === 0x49 && bytes[8] === 0x57 && bytes[9] === 0x45) {
    return { ext: 'webp', mime: 'image/webp' };
  }
  const lower = (mimeHint || '').toLowerCase();
  if (lower.includes('png')) return { ext: 'png', mime: 'image/png' };
  if (lower.includes('gif')) return { ext: 'gif', mime: 'image/gif' };
  if (lower.includes('webp')) return { ext: 'webp', mime: 'image/webp' };
  return { ext: 'jpg', mime: 'image/jpeg' };
}

async function fetchImagePayload(src?: string): Promise<ImagePayload | null> {
  if (!src) return null;
  try {
    const dataMatch = /^data:(image\/[a-z0-9.+-]+);base64,(.+)$/i.exec(src);
    if (dataMatch) {
      const bytes = base64ToBytes(dataMatch[2]);
      const fmt = detectImageFormat(bytes, dataMatch[1]);
      return {
        bytes,
        ext: fmt.ext,
        mime: fmt.mime,
        dataUrl: src,
      };
    }
    const resp = await fetch(src);
    if (!resp.ok) return null;
    const buf = await resp.arrayBuffer();
    const bytes = new Uint8Array(buf);
    if (bytes.length === 0) return null;
    const fmt = detectImageFormat(bytes, resp.headers.get('content-type') || src);
    return {
      bytes,
      ext: fmt.ext,
      mime: fmt.mime,
      dataUrl: `data:${fmt.mime};base64,${bytesToBase64(bytes)}`,
    };
  } catch {
    return null;
  }
}

function escXml(str: string): string {
  return str
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;');
}

function triggerDownload(blob: Blob, filename: string) {
  const url = URL.createObjectURL(blob);
  const a = document.createElement('a');
  a.href = url;
  a.download = filename;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
  setTimeout(() => URL.revokeObjectURL(url), 1000);
}

function stripExt(name: string): string {
  return name.replace(/\.[^.]+$/, '') || 'Untitled';
}

/* ============================================================================
 * 1. FEATHERWRITE EXPORTERS (.odt, .docx, .rtf, .html, .md, .txt)
 * ============================================================================ */

export async function exportWriteOdt(doc: WriteDocument) {
  const zip = new JSZip();
  zip.file('mimetype', 'application/vnd.oasis.opendocument.text', { compression: 'STORE' });

  const mediaManifestEntries: string[] = [];

  const metaXml = `<?xml version="1.0" encoding="UTF-8"?>
<office:document-meta xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:dc="http://purl.org/dc/elements/1.1/" office:version="1.3">
  <office:meta>
    <dc:title>${escXml(doc.title)}</dc:title>
    <dc:creator>CrummyOffice</dc:creator>
  </office:meta>
</office:document-meta>`;
  zip.file('meta.xml', metaXml);

  const stylesXml = `<?xml version="1.0" encoding="UTF-8"?>
<office:document-styles xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0" xmlns:style="urn:oasis:names:tc:opendocument:xmlns:style:1.0" xmlns:fo="urn:oasis:names:tc:opendocument:xmlns:xsl-fo-compatible:1.0" office:version="1.3">
  <office:styles>
    <style:style style:name="Standard" style:family="paragraph">
      <style:text-properties fo:font-size="11pt"/>
    </style:style>
    <style:style style:name="Heading_20_1" style:family="paragraph">
      <style:text-properties fo:font-size="20pt" fo:font-weight="bold"/>
    </style:style>
    <style:style style:name="Heading_20_2" style:family="paragraph">
      <style:text-properties fo:font-size="15pt" fo:font-weight="bold"/>
    </style:style>
    <style:style style:name="Heading_20_3" style:family="paragraph">
      <style:text-properties fo:font-size="12pt" fo:font-weight="bold"/>
    </style:style>
    <style:style style:name="Caption" style:family="paragraph">
      <style:text-properties fo:font-size="9.5pt" fo:font-style="italic"/>
    </style:style>
  </office:styles>
</office:document-styles>`;
  zip.file('styles.xml', stylesXml);

  const bodyParts: string[] = [];
  let tableIdx = 1;
  let imgIdx = 1;
  for (const b of doc.blocks) {
    if (b.type === 'heading1') {
      bodyParts.push(`<text:h text:style-name="Heading_20_1" text:outline-level="1">${escXml(b.text || '')}</text:h>`);
    } else if (b.type === 'heading2') {
      bodyParts.push(`<text:h text:style-name="Heading_20_2" text:outline-level="2">${escXml(b.text || '')}</text:h>`);
    } else if (b.type === 'heading3') {
      bodyParts.push(`<text:h text:style-name="Heading_20_3" text:outline-level="3">${escXml(b.text || '')}</text:h>`);
    } else if (b.type === 'bullet') {
      bodyParts.push(`<text:list><text:list-item><text:p text:style-name="Standard">${escXml(b.text || '')}</text:p></text:list-item></text:list>`);
    } else if (b.type === 'table' && b.rows && b.rows.length > 0) {
      const cols = b.rows[0].length;
      const rowsXml = b.rows
        .map(
          (r) =>
            `<table:table-row>${r
              .map(
                (cell) =>
                  `<table:table-cell office:value-type="string"><text:p text:style-name="Standard">${escXml(cell)}</text:p></table:table-cell>`
              )
              .join('')}</table:table-row>`
        )
        .join('');
      bodyParts.push(
        `<table:table table:name="Table${tableIdx++}"><table:table-column table:number-columns-repeated="${cols}"/>${rowsXml}</table:table>`
      );
    } else if (b.type === 'image') {
      const payload = await fetchImagePayload(b.src);
      if (payload) {
        const picPath = `Pictures/img${imgIdx}.${payload.ext}`;
        zip.file(picPath, payload.bytes, { compression: 'STORE' });
        mediaManifestEntries.push(
          `  <manifest:file-entry manifest:full-path="${picPath}" manifest:media-type="${payload.mime}"/>`
        );
        const aspect = b.naturalWidth && b.naturalHeight ? b.naturalHeight / b.naturalWidth : 0.625;
        const widthCm = 15;
        const heightCm = Math.max(3, Math.min(18, widthCm * aspect)).toFixed(2);
        bodyParts.push(
          `<text:p text:style-name="Standard"><draw:frame draw:name="Figure${imgIdx}" text:anchor-type="as-char" svg:width="${widthCm}cm" svg:height="${heightCm}cm"><draw:image xlink:href="${picPath}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad"/></draw:frame></text:p>`
        );
        if (b.caption || b.alt) {
          bodyParts.push(
            `<text:p text:style-name="Caption">${escXml(b.caption || b.alt || '')}</text:p>`
          );
        }
        imgIdx++;
      } else {
        bodyParts.push(
          `<text:p text:style-name="Standard">[Image: ${escXml(b.caption || b.alt || 'Embedded Figure')}]</text:p>`
        );
      }
    } else {
      bodyParts.push(`<text:p text:style-name="Standard">${escXml(b.text || '')}</text:p>`);
    }
  }

  const manifestXml = `<?xml version="1.0" encoding="UTF-8"?>
<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">
  <manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.text"/>
  <manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>
  <manifest:file-entry manifest:full-path="styles.xml" manifest:media-type="text/xml"/>
  <manifest:file-entry manifest:full-path="meta.xml" manifest:media-type="text/xml"/>
${mediaManifestEntries.join('\n')}
</manifest:manifest>`;
  zip.file('META-INF/manifest.xml', manifestXml);

  const contentXml = `<?xml version="1.0" encoding="UTF-8"?>
<office:document-content
  xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
  xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"
  xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0"
  xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0"
  xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"
  xmlns:xlink="http://www.w3.org/1999/xlink"
  office:version="1.3">
  <office:body>
    <office:text>
      ${bodyParts.join('\n      ')}
    </office:text>
  </office:body>
</office:document-content>`;
  zip.file('content.xml', contentXml);

  const blob = await zip.generateAsync({ type: 'blob', mimeType: 'application/vnd.oasis.opendocument.text' });
  triggerDownload(blob, `${stripExt(doc.title)}.odt`);
}

export async function exportWriteDocx(doc: WriteDocument) {
  const zip = new JSZip();
  const relEntries: string[] = [];
  const usedExts = new Map<string, string>();
  const bodyParts: string[] = [];
  let imgIdx = 1;

  for (const b of doc.blocks) {
    if (b.type === 'table' && b.rows) {
      const rows = b.rows
        .map(
          (r) =>
            `<w:tr>${r
              .map(
                (c) =>
                  `<w:tc><w:p><w:r><w:t xml:space="preserve">${escXml(c)}</w:t></w:r></w:p></w:tc>`
              )
              .join('')}</w:tr>`
        )
        .join('');
      bodyParts.push(`<w:tbl>${rows}</w:tbl>`);
    } else if (b.type === 'image') {
      const payload = await fetchImagePayload(b.src);
      if (payload) {
        const rId = `rIdImg${imgIdx}`;
        const fileName = `image${imgIdx}.${payload.ext}`;
        zip.file(`word/media/${fileName}`, payload.bytes, { compression: 'STORE' });
        usedExts.set(payload.ext, payload.mime);
        relEntries.push(
          `  <Relationship Id="${rId}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="media/${fileName}"/>`
        );
        const aspect = b.naturalWidth && b.naturalHeight ? b.naturalHeight / b.naturalWidth : 0.625;
        const cx = 5486400; // 6 inches in EMUs
        const cy = Math.round(Math.max(1200000, Math.min(6800000, cx * aspect)));
        bodyParts.push(
          `<w:p><w:r><w:drawing><wp:inline distT="0" distB="0" distL="0" distR="0"><wp:extent cx="${cx}" cy="${cy}"/><wp:docPr id="${imgIdx}" name="${escXml(b.alt || fileName)}"/><wp:cNvGraphicFramePr><a:graphicFrameLocks noChangeAspect="1"/></wp:cNvGraphicFramePr><a:graphic><a:graphicData uri="http://schemas.openxmlformats.org/drawingml/2006/picture"><pic:pic><pic:nvPicPr><pic:cNvPr id="${imgIdx}" name="${fileName}"/><pic:cNvPicPr/></pic:nvPicPr><pic:blipFill><a:blip r:embed="${rId}"/><a:stretch><a:fillRect/></a:stretch></pic:blipFill><pic:spPr><a:xfrm><a:off x="0" y="0"/><a:ext cx="${cx}" cy="${cy}"/></a:xfrm><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></pic:spPr></pic:pic></a:graphicData></a:graphic></wp:inline></w:drawing></w:r></w:p>`
        );
        if (b.caption || b.alt) {
          bodyParts.push(
            `<w:p><w:r><w:rPr><w:i/><w:sz w:val="19"/></w:rPr><w:t xml:space="preserve">${escXml(b.caption || b.alt || '')}</w:t></w:r></w:p>`
          );
        }
        imgIdx++;
      } else {
        bodyParts.push(
          `<w:p><w:r><w:rPr><w:i/></w:rPr><w:t xml:space="preserve">[Image: ${escXml(b.caption || b.alt || 'Figure')}]</w:t></w:r></w:p>`
        );
      }
    } else {
      const isHeading = b.type === 'heading1' || b.type === 'heading2' || b.type === 'heading3';
      const sz = b.type === 'heading1' ? 36 : b.type === 'heading2' ? 28 : b.type === 'heading3' ? 24 : 22;
      const rPr = `<w:rPr>${isHeading || b.bold ? '<w:b/>' : ''}${b.italic ? '<w:i/>' : ''}<w:sz w:val="${sz}"/></w:rPr>`;
      const prefix = b.type === 'bullet' ? '• ' : '';
      bodyParts.push(
        `<w:p><w:r>${rPr}<w:t xml:space="preserve">${escXml(prefix + (b.text || ''))}</w:t></w:r></w:p>`
      );
    }
  }

  const extDefaults = Array.from(usedExts.entries())
    .map(([ext, mime]) => `  <Default Extension="${ext}" ContentType="${mime}"/>`)
    .join('\n');

  zip.file(
    '[Content_Types].xml',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
${extDefaults}
  <Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>
</Types>`
  );

  zip.file(
    '_rels/.rels',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>
</Relationships>`
  );

  if (relEntries.length > 0) {
    zip.file(
      'word/_rels/document.xml.rels',
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
${relEntries.join('\n')}
</Relationships>`
    );
  }

  zip.file(
    'word/document.xml',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document
  xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main"
  xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"
  xmlns:wp="http://schemas.openxmlformats.org/drawingml/2006/wordprocessingDrawing"
  xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main"
  xmlns:pic="http://schemas.openxmlformats.org/drawingml/2006/picture">
  <w:body>
    ${bodyParts.join('\n    ')}
  </w:body>
</w:document>`
  );

  const blob = await zip.generateAsync({
    type: 'blob',
    mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
  });
  triggerDownload(blob, `${stripExt(doc.title)}.docx`);
}

export function exportWriteRtf(doc: WriteDocument) {
  const escRtf = (s: string) =>
    s
      .replace(/\\/g, '\\\\')
      .replace(/\{/g, '\\{')
      .replace(/\}/g, '\\}')
      .replace(/[^\x20-\x7E]/g, (ch) => `\\u${ch.charCodeAt(0)}?`);

  const parts: string[] = [
    '{\\rtf1\\ansi\\ansicpg1252\\deff0{\\fonttbl{\\f0 Georgia;}{\\f1 Arial;}}',
    '\\viewkind4\\uc1\\pard\\f0\\fs22 ',
  ];

  for (const b of doc.blocks) {
    if (b.type === 'heading1') {
      parts.push(`\\pard\\sa200\\b\\fs36 ${escRtf(b.text || '')}\\b0\\fs22\\par`);
    } else if (b.type === 'heading2') {
      parts.push(`\\pard\\sa160\\b\\fs28 ${escRtf(b.text || '')}\\b0\\fs22\\par`);
    } else if (b.type === 'heading3') {
      parts.push(`\\pard\\sa120\\b\\fs24 ${escRtf(b.text || '')}\\b0\\fs22\\par`);
    } else if (b.type === 'bullet') {
      parts.push(`\\pard\\li360\\sa80 \\bullet  ${escRtf(b.text || '')}\\par`);
    } else if (b.type === 'table' && b.rows) {
      for (const row of b.rows) {
        parts.push(`\\trowd ${row.map((_, i) => `\\cellx${(i + 1) * 2400}`).join('')}`);
        parts.push(`${row.map((c) => `\\intbl ${escRtf(c)}\\cell`).join('')}\\row`);
      }
      parts.push('\\pard\\sa120\\par');
    } else if (b.type === 'image') {
      parts.push(`\\pard\\sa120\\i [Image: ${escRtf(b.caption || b.alt || 'Figure')}]\\i0\\par`);
    } else {
      parts.push(`\\pard\\sa140 ${escRtf(b.text || '')}\\par`);
    }
  }
  parts.push('}');
  const blob = new Blob([parts.join('\n')], { type: 'application/rtf' });
  triggerDownload(blob, `${stripExt(doc.title)}.rtf`);
}

export async function exportWriteHtml(doc: WriteDocument) {
  const htmlBlocks: string[] = [];
  for (const b of doc.blocks) {
    if (b.type === 'heading1') htmlBlocks.push(`<h1>${escXml(b.text || '')}</h1>`);
    else if (b.type === 'heading2') htmlBlocks.push(`<h2>${escXml(b.text || '')}</h2>`);
    else if (b.type === 'heading3') htmlBlocks.push(`<h3>${escXml(b.text || '')}</h3>`);
    else if (b.type === 'bullet') htmlBlocks.push(`<ul><li>${escXml(b.text || '')}</li></ul>`);
    else if (b.type === 'quote') htmlBlocks.push(`<blockquote>${escXml(b.text || '')}</blockquote>`);
    else if (b.type === 'code') htmlBlocks.push(`<pre><code>${escXml(b.text || '')}</code></pre>`);
    else if (b.type === 'table' && b.rows) {
      const rows = b.rows
        .map(
          (r, ri) =>
            `<tr>${r
              .map((c) => (ri === 0 && b.hasHeader ? `<th>${escXml(c)}</th>` : `<td>${escXml(c)}</td>`))
              .join('')}</tr>`
        )
        .join('');
      htmlBlocks.push(`<table>${rows}</table>`);
    } else if (b.type === 'image') {
      const payload = await fetchImagePayload(b.src);
      const imgTag = payload
        ? `<img src="${payload.dataUrl}" alt="${escXml(b.alt || 'Embedded Figure')}" style="max-width:100%;height:auto;border-radius:4px;" />`
        : '';
      htmlBlocks.push(
        `<figure>${imgTag}<figcaption>${escXml(b.caption || b.alt || 'Embedded Figure')}</figcaption></figure>`
      );
    } else {
      htmlBlocks.push(`<p>${escXml(b.text || '')}</p>`);
    }
  }

  const html = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>${escXml(doc.title)}</title>
<style>
  body { font-family: Georgia, serif; max-width: 780px; margin: 40px auto; line-height: 1.6; color: #111827; padding: 0 24px; }
  table { border-collapse: collapse; width: 100%; margin: 20px 0; }
  th, td { border: 1px solid #cbd5e1; padding: 8px 12px; text-align: left; }
  th { background: #f1f5f9; }
  blockquote { margin: 16px 0; padding: 12px 18px; background: #f8fafc; border: 1px solid #e2e8f0; font-style: italic; }
  figure { margin: 20px 0; text-align: center; }
  figcaption { font-size: 0.9rem; color: #475569; margin-top: 6px; font-style: italic; }
</style>
</head>
<body>
${htmlBlocks.join('\n')}
</body>
</html>`;
  triggerDownload(new Blob([html], { type: 'text/html' }), `${stripExt(doc.title)}.html`);
}

export function exportWriteMarkdown(doc: WriteDocument) {
  const lines: string[] = [];
  for (const b of doc.blocks) {
    if (b.type === 'heading1') lines.push(`# ${b.text || ''}\n`);
    else if (b.type === 'heading2') lines.push(`## ${b.text || ''}\n`);
    else if (b.type === 'heading3') lines.push(`### ${b.text || ''}\n`);
    else if (b.type === 'bullet') lines.push(`- ${b.text || ''}`);
    else if (b.type === 'quote') lines.push(`> ${b.text || ''}\n`);
    else if (b.type === 'code') lines.push(`\`\`\`\n${b.text || ''}\n\`\`\`\n`);
    else if (b.type === 'table' && b.rows && b.rows.length > 0) {
      lines.push(`| ${b.rows[0].join(' | ')} |`);
      lines.push(`| ${b.rows[0].map(() => '---').join(' | ')} |`);
      for (let i = 1; i < b.rows.length; i++) {
        lines.push(`| ${b.rows[i].join(' | ')} |`);
      }
      lines.push('');
    } else if (b.type === 'image') {
      lines.push(`![${b.alt || 'Figure'}](${b.src || ''})\n*${b.caption || ''}*\n`);
    } else {
      lines.push(`${b.text || ''}\n`);
    }
  }
  triggerDownload(new Blob([lines.join('\n')], { type: 'text/markdown' }), `${stripExt(doc.title)}.md`);
}

export function exportWriteTxt(doc: WriteDocument) {
  const lines = doc.blocks.map((b) => {
    if (b.type === 'table' && b.rows) {
      return b.rows.map((r) => r.join('\t')).join('\n');
    }
    if (b.type === 'image') return `[Image: ${b.caption || b.alt || 'Figure'}]`;
    if (b.type === 'bullet') return `• ${b.text || ''}`;
    return b.text || '';
  });
  triggerDownload(new Blob([lines.join('\n\n')], { type: 'text/plain' }), `${stripExt(doc.title)}.txt`);
}

/* ============================================================================
 * 2. FEATHERCALC EXPORTERS (.ods, .xlsx, .csv, .tsv)
 * ============================================================================ */

function getUsedBounds(sheet: CalcSheet): { maxRow: number; maxCol: number } {
  let maxRow = 0;
  let maxCol = 0;
  for (const key of Object.keys(sheet.cells)) {
    const cell = sheet.cells[key];
    if (!cell || (!cell.raw.trim() && !cell.image)) continue;
    const [r, c] = key.split(',').map(Number);
    if (r > maxRow) maxRow = r;
    if (c > maxCol) maxCol = c;
  }
  return { maxRow: Math.max(maxRow, 1), maxCol: Math.max(maxCol, 1) };
}

export async function exportCalcOds(sheet: CalcSheet) {
  const zip = new JSZip();
  zip.file('mimetype', 'application/vnd.oasis.opendocument.spreadsheet', { compression: 'STORE' });

  const mediaManifestEntries: string[] = [];
  let imgIdx = 1;

  const { maxRow, maxCol } = getUsedBounds(sheet);
  const rowsXml: string[] = [];
  for (let r = 0; r <= maxRow; r++) {
    const cellsXml: string[] = [];
    for (let c = 0; c <= maxCol; c++) {
      const cell = sheet.cells[cellKey(r, c)];
      const val = cell?.raw ? evaluateCell(sheet, r, c) : '';
      let drawXml = '';
      if (cell?.image?.src) {
        const payload = await fetchImagePayload(cell.image.src);
        if (payload) {
          const picPath = `Pictures/cell_img_${imgIdx}.${payload.ext}`;
          zip.file(picPath, payload.bytes, { compression: 'STORE' });
          mediaManifestEntries.push(
            `  <manifest:file-entry manifest:full-path="${picPath}" manifest:media-type="${payload.mime}"/>`
          );
          drawXml = `<draw:frame draw:name="CellImg${imgIdx}" svg:width="3.2cm" svg:height="2.2cm" svg:x="0.1cm" svg:y="0.1cm"><draw:image xlink:href="${picPath}" xlink:type="simple" xlink:show="embed" xlink:actuate="onLoad"/></draw:frame>`;
          imgIdx++;
        }
      }
      if (!cell || (!cell.raw.trim() && !drawXml)) {
        cellsXml.push('<table:table-cell/>');
      } else if (typeof val === 'number' && cell.raw.trim() !== '') {
        const formulaAttr = cell.raw.startsWith('=') ? ` table:formula="of:${escXml(cell.raw)}"` : '';
        cellsXml.push(
          `<table:table-cell office:value-type="float" office:value="${val}"${formulaAttr}><text:p>${val}</text:p>${drawXml}</table:table-cell>`
        );
      } else {
        const textXml = cell.raw.trim() ? `<text:p>${escXml(String(val))}</text:p>` : '';
        cellsXml.push(
          `<table:table-cell office:value-type="string">${textXml}${drawXml}</table:table-cell>`
        );
      }
    }
    rowsXml.push(`<table:table-row>${cellsXml.join('')}</table:table-row>`);
  }

  zip.file(
    'META-INF/manifest.xml',
    `<?xml version="1.0" encoding="UTF-8"?>
<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">
  <manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.spreadsheet"/>
  <manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>
${mediaManifestEntries.join('\n')}
</manifest:manifest>`
  );

  zip.file(
    'content.xml',
    `<?xml version="1.0" encoding="UTF-8"?>
<office:document-content
  xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
  xmlns:table="urn:oasis:names:tc:opendocument:xmlns:table:1.0"
  xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"
  xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0"
  xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"
  xmlns:xlink="http://www.w3.org/1999/xlink"
  office:version="1.3">
  <office:body>
    <office:spreadsheet>
      <table:table table:name="${escXml(stripExt(sheet.name))}">
        ${rowsXml.join('\n        ')}
      </table:table>
    </office:spreadsheet>
  </office:body>
</office:document-content>`
  );

  const blob = await zip.generateAsync({
    type: 'blob',
    mimeType: 'application/vnd.oasis.opendocument.spreadsheet',
  });
  triggerDownload(blob, `${stripExt(sheet.name)}.ods`);
}

export async function exportCalcXlsx(sheet: CalcSheet) {
  const zip = new JSZip();
  const { maxRow, maxCol } = getUsedBounds(sheet);
  const rowsXml: string[] = [];
  const drawingAnchors: string[] = [];
  const drawingRels: string[] = [];
  const usedExts = new Map<string, string>();
  let imgIdx = 1;

  for (let r = 0; r <= maxRow; r++) {
    const cXml: string[] = [];
    for (let c = 0; c <= maxCol; c++) {
      const cell = sheet.cells[cellKey(r, c)];
      if (!cell) continue;
      if (cell.image?.src) {
        const payload = await fetchImagePayload(cell.image.src);
        if (payload) {
          const rId = `rIdImg${imgIdx}`;
          const fname = `image${imgIdx}.${payload.ext}`;
          zip.file(`xl/media/${fname}`, payload.bytes, { compression: 'STORE' });
          usedExts.set(payload.ext, payload.mime);
          drawingRels.push(
            `  <Relationship Id="${rId}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/image" Target="../media/${fname}"/>`
          );
          drawingAnchors.push(
            `<xdr:twoCellAnchor>
      <xdr:from><xdr:col>${c}</xdr:col><xdr:colOff>19050</xdr:colOff><xdr:row>${r}</xdr:row><xdr:rowOff>19050</xdr:rowOff></xdr:from>
      <xdr:to><xdr:col>${c + 1}</xdr:col><xdr:colOff>-19050</xdr:colOff><xdr:row>${r + 1}</xdr:row><xdr:rowOff>-19050</xdr:rowOff></xdr:to>
      <xdr:pic>
        <xdr:nvPicPr><xdr:cNvPr id="${imgIdx}" name="${escXml(cell.image.name || fname)}"/><xdr:cNvPicPr><a:picLocks noChangeAspect="1"/></xdr:cNvPicPr></xdr:nvPicPr>
        <xdr:blipFill><a:blip r:embed="${rId}"/><a:stretch><a:fillRect/></a:stretch></xdr:blipFill>
        <xdr:spPr><a:prstGeom prst="rect"><a:avLst/></a:prstGeom></xdr:spPr>
      </xdr:pic>
      <xdr:clientData/>
    </xdr:twoCellAnchor>`
          );
          imgIdx++;
        }
      }
      if (!cell.raw.trim()) continue;
      const addr = `${colIndexToLetter(c)}${r + 1}`;
      const val = evaluateCell(sheet, r, c);
      if (cell.raw.startsWith('=')) {
        const vTag = typeof val === 'number' ? `<v>${val}</v>` : '';
        cXml.push(`<c r="${addr}"><f>${escXml(cell.raw.slice(1))}</f>${vTag}</c>`);
      } else if (typeof val === 'number') {
        cXml.push(`<c r="${addr}"><v>${val}</v></c>`);
      } else {
        cXml.push(`<c r="${addr}" t="inlineStr"><is><t>${escXml(String(val))}</t></is></c>`);
      }
    }
    if (cXml.length > 0) {
      const ht = sheet.rowHeights?.[r];
      const htAttr = ht ? ` ht="${Math.round(ht * 0.75)}" customHeight="1"` : '';
      rowsXml.push(`<row r="${r + 1}"${htAttr}>${cXml.join('')}</row>`);
    }
  }

  const hasDrawings = drawingAnchors.length > 0;
  const extDefaults = Array.from(usedExts.entries())
    .map(([ext, mime]) => `  <Default Extension="${ext}" ContentType="${mime}"/>`)
    .join('\n');

  zip.file(
    '[Content_Types].xml',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
${extDefaults}
  <Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>
  <Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>
${hasDrawings ? '  <Override PartName="/xl/drawings/drawing1.xml" ContentType="application/vnd.openxmlformats-officedocument.drawing+xml"/>' : ''}
</Types>`
  );
  zip.file(
    '_rels/.rels',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>
</Relationships>`
  );
  zip.file(
    'xl/_rels/workbook.xml.rels',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/>
</Relationships>`
  );
  zip.file(
    'xl/workbook.xml',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheets><sheet name="Sheet1" sheetId="1" r:id="rId1"/></sheets>
</workbook>`
  );

  if (hasDrawings) {
    zip.file(
      'xl/worksheets/_rels/sheet1.xml.rels',
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rIdDraw1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/drawing" Target="../drawings/drawing1.xml"/>
</Relationships>`
    );
    zip.file(
      'xl/drawings/_rels/drawing1.xml.rels',
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
${drawingRels.join('\n')}
</Relationships>`
    );
    zip.file(
      'xl/drawings/drawing1.xml',
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<xdr:wsDr xmlns:xdr="http://schemas.openxmlformats.org/drawingml/2006/spreadsheetDrawing" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  ${drawingAnchors.join('\n  ')}
</xdr:wsDr>`
    );
  }

  zip.file(
    'xl/worksheets/sheet1.xml',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <sheetData>
    ${rowsXml.join('\n    ')}
  </sheetData>
  ${hasDrawings ? '<drawing r:id="rIdDraw1"/>' : ''}
</worksheet>`
  );

  const blob = await zip.generateAsync({
    type: 'blob',
    mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  });
  triggerDownload(blob, `${stripExt(sheet.name)}.xlsx`);
}

export function exportCalcGnumeric(sheet: CalcSheet) {
  const { maxRow, maxCol } = getUsedBounds(sheet);
  const cellsXml: string[] = [];
  for (let r = 0; r <= maxRow; r++) {
    for (let c = 0; c <= maxCol; c++) {
      const cell = sheet.cells[cellKey(r, c)];
      if (!cell || !cell.raw.trim()) continue;
      const val = evaluateCell(sheet, r, c);
      if (cell.raw.startsWith('=')) {
        cellsXml.push(`        <gnm:Cell Row="${r}" Col="${c}">${escXml(cell.raw)}</gnm:Cell>`);
      } else if (typeof val === 'number') {
        cellsXml.push(`        <gnm:Cell Row="${r}" Col="${c}" ValueType="40">${val}</gnm:Cell>`);
      } else {
        cellsXml.push(`        <gnm:Cell Row="${r}" Col="${c}" ValueType="60">${escXml(String(val))}</gnm:Cell>`);
      }
    }
  }
  const xml = `<?xml version="1.0" encoding="UTF-8"?>
<gnm:Workbook xmlns:gnm="http://www.gnumeric.org/v10.dtd">
  <gnm:Sheets>
    <gnm:Sheet>
      <gnm:Name>${escXml(stripExt(sheet.name))}</gnm:Name>
      <gnm:MaxCol>${maxCol}</gnm:MaxCol>
      <gnm:MaxRow>${maxRow}</gnm:MaxRow>
      <gnm:Cells>
${cellsXml.join('\n')}
      </gnm:Cells>
    </gnm:Sheet>
  </gnm:Sheets>
</gnm:Workbook>`;
  triggerDownload(new Blob([xml], { type: 'application/xml' }), `${stripExt(sheet.name)}.gnumeric`);
}

export async function exportCalcHtml(sheet: CalcSheet) {
  const { maxRow, maxCol } = getUsedBounds(sheet);
  const rowsHtml: string[] = [];
  for (let r = 0; r <= maxRow; r++) {
    const tds: string[] = [];
    for (let c = 0; c <= maxCol; c++) {
      const cell = sheet.cells[cellKey(r, c)];
      const val = cell?.raw ? evaluateCell(sheet, r, c) : '';
      const isNum = typeof val === 'number';
      const align = cell?.align || (isNum ? 'right' : 'left');
      const style = `text-align:${align};${cell?.bold ? 'font-weight:700;' : ''}${cell?.italic ? 'font-style:italic;' : ''}`;
      let imgTag = '';
      if (cell?.image?.src) {
        const payload = await fetchImagePayload(cell.image.src);
        if (payload) {
          imgTag = `<div><img src="${payload.dataUrl}" alt="${escXml(cell.image.name)}" style="max-width:120px;max-height:80px;display:block;margin:2px auto;border-radius:3px;" /></div>`;
        }
      }
      const tag = r === 0 ? 'th' : 'td';
      tds.push(`<${tag} style="${style}">${imgTag}${escXml(String(val))}</${tag}>`);
    }
    rowsHtml.push(`<tr>${tds.join('')}</tr>`);
  }
  const html = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>${escXml(sheet.name)}</title>
<style>
  body { font-family: system-ui, -apple-system, sans-serif; max-width: 960px; margin: 36px auto; padding: 0 24px; color: #0f172a; }
  h1 { font-size: 1.25rem; margin-bottom: 16px; }
  table { width: 100%; border-collapse: collapse; font-size: 0.9rem; }
  th, td { border: 1px solid #cbd5e1; padding: 8px 10px; vertical-align: middle; }
  th { background: #f1f5f9; font-weight: 700; }
</style>
</head>
<body>
<h1>${escXml(sheet.name)}</h1>
<table>${rowsHtml.join('\n')}</table>
</body>
</html>`;
  triggerDownload(new Blob([html], { type: 'text/html' }), `${stripExt(sheet.name)}.html`);
}

export function exportCalcDelimited(sheet: CalcSheet, delimiter: ',' | '\t') {
  const { maxRow, maxCol } = getUsedBounds(sheet);
  const lines: string[] = [];
  for (let r = 0; r <= maxRow; r++) {
    const rowVals: string[] = [];
    for (let c = 0; c <= maxCol; c++) {
      const val = evaluateCell(sheet, r, c);
      const str = String(val);
      if (delimiter === ',' && (str.includes(',') || str.includes('"') || str.includes('\n'))) {
        rowVals.push(`"${str.replace(/"/g, '""')}"`);
      } else {
        rowVals.push(str);
      }
    }
    lines.push(rowVals.join(delimiter));
  }
  const ext = delimiter === ',' ? 'csv' : 'tsv';
  const mime = delimiter === ',' ? 'text/csv' : 'text/tab-separated-values';
  triggerDownload(new Blob([lines.join('\n')], { type: mime }), `${stripExt(sheet.name)}.${ext}`);
}

/* ============================================================================
 * 3. FEATHERDECK EXPORTERS (.odp, .pptx, .html)
 * ============================================================================ */

export async function exportDeckOdp(doc: DeckDocument) {
  const zip = new JSZip();
  zip.file('mimetype', 'application/vnd.oasis.opendocument.presentation', { compression: 'STORE' });
  zip.file(
    'META-INF/manifest.xml',
    `<?xml version="1.0" encoding="UTF-8"?>
<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">
  <manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.presentation"/>
  <manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>
</manifest:manifest>`
  );

  const pagesXml = doc.slides
    .map(
      (s, idx) => `<draw:page draw:name="Slide${idx + 1}">
      <draw:frame svg:width="24cm" svg:height="3cm" svg:x="2cm" svg:y="1.5cm">
        <draw:text-box><text:p>${escXml(s.title)}</text:p></draw:text-box>
      </draw:frame>
      <draw:frame svg:width="24cm" svg:height="12cm" svg:x="2cm" svg:y="5cm">
        <draw:text-box>
          ${s.subtitle ? `<text:p>${escXml(s.subtitle)}</text:p>` : ''}
          ${s.bullets.map((b) => `<text:p>• ${escXml(b)}</text:p>`).join('\n          ')}
        </draw:text-box>
      </draw:frame>
    </draw:page>`
    )
    .join('\n    ');

  zip.file(
    'content.xml',
    `<?xml version="1.0" encoding="UTF-8"?>
<office:document-content
  xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
  xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0"
  xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"
  xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"
  office:version="1.3">
  <office:body>
    <office:presentation>
      ${pagesXml}
    </office:presentation>
  </office:body>
</office:document-content>`
  );

  const blob = await zip.generateAsync({
    type: 'blob',
    mimeType: 'application/vnd.oasis.opendocument.presentation',
  });
  triggerDownload(blob, `${stripExt(doc.title)}.odp`);
}

export async function exportDeckPptx(doc: DeckDocument) {
  const zip = new JSZip();
  const slideOverrides = doc.slides
    .map(
      (_, i) =>
        `<Override PartName="/ppt/slides/slide${i + 1}.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.slide+xml"/>`
    )
    .join('\n  ');

  zip.file(
    '[Content_Types].xml',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>
  <Default Extension="xml" ContentType="application/xml"/>
  <Override PartName="/ppt/presentation.xml" ContentType="application/vnd.openxmlformats-officedocument.presentationml.presentation.main+xml"/>
  ${slideOverrides}
</Types>`
  );

  zip.file(
    '_rels/.rels',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  <Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="ppt/presentation.xml"/>
</Relationships>`
  );

  zip.file(
    'ppt/_rels/presentation.xml.rels',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">
  ${doc.slides
    .map(
      (_, i) =>
        `<Relationship Id="rId${i + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/slide" Target="slides/slide${i + 1}.xml"/>`
    )
    .join('\n  ')}
</Relationships>`
  );

  zip.file(
    'ppt/presentation.xml',
    `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:presentation xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">
  <p:sldIdLst>
    ${doc.slides.map((_, i) => `<p:sldId id="${256 + i}" r:id="rId${i + 1}"/>`).join('\n    ')}
  </p:sldIdLst>
</p:presentation>`
  );

  doc.slides.forEach((s, i) => {
    const lines = [s.title, s.subtitle || '', ...s.bullets].filter(Boolean);
    zip.file(
      `ppt/slides/slide${i + 1}.xml`,
      `<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<p:sld xmlns:p="http://schemas.openxmlformats.org/presentationml/2006/main" xmlns:a="http://schemas.openxmlformats.org/drawingml/2006/main">
  <p:cSld>
    <p:spTree>
      <p:sp>
        <p:txBody>
          <a:bodyPr/>
          ${lines.map((l) => `<a:p><a:r><a:t>${escXml(l)}</a:t></a:r></a:p>`).join('\n          ')}
        </p:txBody>
      </p:sp>
    </p:spTree>
  </p:cSld>
</p:sld>`
    );
  });

  const blob = await zip.generateAsync({
    type: 'blob',
    mimeType: 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
  });
  triggerDownload(blob, `${stripExt(doc.title)}.pptx`);
}

export async function exportDeckHtml(doc: DeckDocument) {
  const slidesHtml: string[] = [];
  for (let i = 0; i < doc.slides.length; i++) {
    const s = doc.slides[i];
    let imgHtml = '';
    if (s.imageSrc) {
      const payload = await fetchImagePayload(s.imageSrc);
      if (payload) {
        imgHtml = `<img src="${payload.dataUrl}" alt="${escXml(s.imageCaption || s.title)}" style="max-width:100%;max-height:240px;object-fit:cover;border:1px solid #cbd5e1;" />`;
      }
    }
    const bulletsHtml = s.bullets.length
      ? `<ul>${s.bullets.map((b) => `<li>${escXml(b)}</li>`).join('')}</ul>`
      : '';
    slidesHtml.push(
      `<section class="slide">
        <div class="meta">Slide ${i + 1} of ${doc.slides.length}</div>
        <h2>${escXml(s.title)}</h2>
        ${s.subtitle ? `<p class="sub">${escXml(s.subtitle)}</p>` : ''}
        <div class="body">${bulletsHtml}${imgHtml}</div>
      </section>`
    );
  }
  const html = `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8" />
<title>${escXml(doc.title)}</title>
<style>
  body { font-family: system-ui, -apple-system, sans-serif; background: #f1f5f9; padding: 32px; color: #0f172a; }
  .slide { background: #fff; max-width: 820px; margin: 0 auto 28px; padding: 36px 44px; border: 1px solid #cbd5e1; page-break-after: always; }
  .meta { font-size: 0.75rem; color: #64748b; margin-bottom: 10px; }
  h2 { margin: 0 0 8px; font-size: 1.75rem; }
  .sub { margin: 0 0 18px; color: #475569; }
  ul { line-height: 1.7; padding-left: 20px; }
</style>
</head>
<body>${slidesHtml.join('\n')}</body>
</html>`;
  triggerDownload(new Blob([html], { type: 'text/html' }), `${stripExt(doc.title)}.html`);
}

/* ============================================================================
 * 4. FEATHERDRAW EXPORTERS (.svg, .odg)
 * ============================================================================ */

export function buildDrawSvgString(doc: DrawDocument): string {
  const elements = doc.shapes
    .map((s) => {
      if (s.kind === 'image' && s.imageSrc) {
        return `<g><rect x="${s.x}" y="${s.y}" width="${s.width}" height="${s.height}" fill="#f8fafc" stroke="${s.stroke}" stroke-width="1" /><image href="${escXml(s.imageSrc)}" x="${s.x}" y="${s.y}" width="${s.width}" height="${s.height}" preserveAspectRatio="xMidYMid meet" /></g>`;
      }
      if (s.kind === 'arrow') {
        return `<g><line x1="${s.x}" y1="${s.y}" x2="${s.x + s.width}" y2="${s.y}" stroke="${s.stroke}" stroke-width="2" marker-end="url(#arrow)" /></g>`;
      }
      if (s.kind === 'ellipse') {
        const cx = s.x + s.width / 2;
        const cy = s.y + s.height / 2;
        return `<g><ellipse cx="${cx}" cy="${cy}" rx="${s.width / 2}" ry="${s.height / 2}" fill="${s.fill}" stroke="${s.stroke}" stroke-width="1.5" /><text x="${cx}" y="${cy}" text-anchor="middle" dominant-baseline="central" fill="${s.textColor}" font-family="sans-serif" font-size="13">${escXml(s.label)}</text></g>`;
      }
      if (s.kind === 'diamond') {
        const cx = s.x + s.width / 2;
        const cy = s.y + s.height / 2;
        const pts = `${cx},${s.y} ${s.x + s.width},${cy} ${cx},${s.y + s.height} ${s.x},${cy}`;
        return `<g><polygon points="${pts}" fill="${s.fill}" stroke="${s.stroke}" stroke-width="1.5" /><text x="${cx}" y="${cy}" text-anchor="middle" dominant-baseline="central" fill="${s.textColor}" font-family="sans-serif" font-size="12">${escXml(s.label.replace(/\n/g, ' '))}</text></g>`;
      }
      if (s.kind === 'text') {
        return `<text x="${s.x}" y="${s.y + 18}" fill="${s.textColor}" font-family="sans-serif" font-size="14" font-weight="600">${escXml(s.label)}</text>`;
      }
      const rx = s.kind === 'rounded' ? 8 : 0;
      return `<g><rect x="${s.x}" y="${s.y}" width="${s.width}" height="${s.height}" rx="${rx}" fill="${s.fill}" stroke="${s.stroke}" stroke-width="1.5" /><text x="${s.x + s.width / 2}" y="${s.y + s.height / 2}" text-anchor="middle" dominant-baseline="central" fill="${s.textColor}" font-family="sans-serif" font-size="13">${escXml(s.label.replace(/\n/g, ' '))}</text></g>`;
    })
    .join('\n  ');

  return `<?xml version="1.0" encoding="UTF-8"?>
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${doc.width} ${doc.height}" width="${doc.width}" height="${doc.height}">
  <defs>
    <marker id="arrow" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="6" markerHeight="6" orient="auto-start-reverse">
      <path d="M 0 0 L 10 5 L 0 10 z" fill="#475569" />
    </marker>
  </defs>
  <rect width="100%" height="100%" fill="#ffffff" />
  ${elements}
</svg>`;
}

export function exportDrawSvg(doc: DrawDocument) {
  const svg = buildDrawSvgString(doc);
  triggerDownload(new Blob([svg], { type: 'image/svg+xml' }), `${stripExt(doc.title)}.svg`);
}

export async function exportDrawOdg(doc: DrawDocument) {
  const zip = new JSZip();
  zip.file('mimetype', 'application/vnd.oasis.opendocument.graphics', { compression: 'STORE' });
  zip.file(
    'META-INF/manifest.xml',
    `<?xml version="1.0" encoding="UTF-8"?>
<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">
  <manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.graphics"/>
  <manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>
</manifest:manifest>`
  );
  const shapesXml = doc.shapes
    .map(
      (s) =>
        `<draw:rect svg:x="${(s.x / 35).toFixed(2)}cm" svg:y="${(s.y / 35).toFixed(2)}cm" svg:width="${(s.width / 35).toFixed(2)}cm" svg:height="${(Math.max(s.height, 20) / 35).toFixed(2)}cm"><text:p>${escXml(s.label)}</text:p></draw:rect>`
    )
    .join('\n      ');
  zip.file(
    'content.xml',
    `<?xml version="1.0" encoding="UTF-8"?>
<office:document-content
  xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
  xmlns:draw="urn:oasis:names:tc:opendocument:xmlns:drawing:1.0"
  xmlns:text="urn:oasis:names:tc:opendocument:xmlns:text:1.0"
  xmlns:svg="urn:oasis:names:tc:opendocument:xmlns:svg-compatible:1.0"
  office:version="1.3">
  <office:body>
    <office:drawing>
      <draw:page draw:name="Page1">
      ${shapesXml}
      </draw:page>
    </office:drawing>
  </office:body>
</office:document-content>`
  );
  const blob = await zip.generateAsync({
    type: 'blob',
    mimeType: 'application/vnd.oasis.opendocument.graphics',
  });
  triggerDownload(blob, `${stripExt(doc.title)}.odg`);
}

/* ============================================================================
 * 5. LEDGER DATABASE EXPORTERS (.odb, .sql, .json, table .csv)
 * ============================================================================ */

function sqlIdent(name: string): string {
  return `"${name.replace(/"/g, '""')}"`;
}

function sqlLiteral(val: string, colType: string): string {
  const trimmed = val.trim();
  if (trimmed === '') return 'NULL';
  if (colType === 'INTEGER' || colType === 'REAL') {
    const n = Number(trimmed);
    if (Number.isFinite(n)) return String(n);
  }
  if (colType === 'BOOLEAN') {
    if (/^(true|1|yes)$/i.test(trimmed)) return 'TRUE';
    if (/^(false|0|no)$/i.test(trimmed)) return 'FALSE';
  }
  return `'${val.replace(/'/g, "''")}'`;
}

export function buildLedgerSqlScript(db: LedgerDatabase): string {
  const lines: string[] = [
    `-- CrummyOffice Ledger SQL Export (${db.title})`,
    `-- Compatible with SQLite 3 & LibreOffice Base (HSQLDB / Firebird)`,
    '',
  ];
  for (const tbl of db.tables) {
    const colDefs = tbl.columns
      .map((c) => {
        const pk = c.primaryKey ? ' PRIMARY KEY' : '';
        const nn = c.required && !c.primaryKey ? ' NOT NULL' : '';
        return `  ${sqlIdent(c.name)} ${c.type}${pk}${nn}`;
      })
      .join(',\n');
    lines.push(`CREATE TABLE ${sqlIdent(tbl.name)} (\n${colDefs}\n);`);
    for (const row of tbl.rows) {
      const colNames = tbl.columns.map((c) => sqlIdent(c.name)).join(', ');
      const vals = tbl.columns.map((c) => sqlLiteral(row[c.name] ?? '', c.type)).join(', ');
      lines.push(`INSERT INTO ${sqlIdent(tbl.name)} (${colNames}) VALUES (${vals});`);
    }
    lines.push('');
  }
  return lines.join('\n');
}

export function exportLedgerSql(db: LedgerDatabase) {
  const sql = buildLedgerSqlScript(db);
  triggerDownload(new Blob([sql], { type: 'application/sql' }), `${stripExt(db.title)}.sql`);
}

export function exportLedgerJson(db: LedgerDatabase) {
  const payload = JSON.stringify({ crummyFormat: 'ledger-db', ...db }, null, 2);
  triggerDownload(new Blob([payload], { type: 'application/json' }), `${stripExt(db.title)}.json`);
}

export function exportLedgerTableCsv(table: LedgerTable) {
  const header = table.columns.map((c) => c.name).join(',');
  const body = table.rows.map((r) =>
    table.columns
      .map((c) => {
        const s = String(r[c.name] ?? '');
        return s.includes(',') || s.includes('"') || s.includes('\n')
          ? `"${s.replace(/"/g, '""')}"`
          : s;
      })
      .join(',')
  );
  triggerDownload(
    new Blob([[header, ...body].join('\n')], { type: 'text/csv' }),
    `${stripExt(table.name)}.csv`
  );
}

export async function exportLedgerOdb(db: LedgerDatabase) {
  const zip = new JSZip();
  zip.file('mimetype', 'application/vnd.oasis.opendocument.database', { compression: 'STORE' });
  zip.file(
    'META-INF/manifest.xml',
    `<?xml version="1.0" encoding="UTF-8"?>
<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">
  <manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.database"/>
  <manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>
  <manifest:file-entry manifest:full-path="database/script" manifest:media-type="text/plain"/>
  <manifest:file-entry manifest:full-path="database/data.json" manifest:media-type="application/json"/>
</manifest:manifest>`
  );

  const tablesXml = db.tables
    .map(
      (t) => `<db:table-representation db:name="${escXml(t.name)}" db:title="${escXml(t.name)}"/>`
    )
    .join('\n        ');

  zip.file(
    'content.xml',
    `<?xml version="1.0" encoding="UTF-8"?>
<office:document-content
  xmlns:office="urn:oasis:names:tc:opendocument:xmlns:office:1.0"
  xmlns:db="urn:oasis:names:tc:opendocument:xmlns:database:1.0"
  xmlns:xlink="http://www.w3.org/1999/xlink"
  office:version="1.3">
  <office:body>
    <office:database>
      <db:data-source>
        <db:connection-data>
          <db:connection-resource xlink:href="sdbc:embedded:hsqldb"/>
        </db:connection-data>
      </db:data-source>
      <db:table-representations>
        ${tablesXml}
      </db:table-representations>
    </office:database>
  </office:body>
</office:document-content>`
  );
  zip.file('database/script', buildLedgerSqlScript(db));
  zip.file('database/data.json', JSON.stringify(db, null, 2));

  const blob = await zip.generateAsync({
    type: 'blob',
    mimeType: 'application/vnd.oasis.opendocument.database',
  });
  triggerDownload(blob, `${stripExt(db.title)}.odb`);
}

/* ============================================================================
 * 6. SIGMA FORMULA EXPORTERS (.odf, .mml, .tex)
 * ============================================================================ */

export async function exportSigmaOdf(doc: SigmaDocument) {
  const active = doc.items.find((i) => i.id === doc.activeId) || doc.items[0];
  const expr = active?.expression || 'a^{2} + b^{2} = c^{2}';
  const zip = new JSZip();
  zip.file('mimetype', 'application/vnd.oasis.opendocument.formula', { compression: 'STORE' });
  zip.file(
    'META-INF/manifest.xml',
    `<?xml version="1.0" encoding="UTF-8"?>
<manifest:manifest xmlns:manifest="urn:oasis:names:tc:opendocument:xmlns:manifest:1.0" manifest:version="1.3">
  <manifest:file-entry manifest:full-path="/" manifest:media-type="application/vnd.oasis.opendocument.formula"/>
  <manifest:file-entry manifest:full-path="content.xml" manifest:media-type="text/xml"/>
</manifest:manifest>`
  );
  zip.file('content.xml', buildMathMlDocument(expr));
  const blob = await zip.generateAsync({
    type: 'blob',
    mimeType: 'application/vnd.oasis.opendocument.formula',
  });
  triggerDownload(blob, `${stripExt(active?.name || doc.title)}.odf`);
}

export function exportSigmaMathMl(doc: SigmaDocument) {
  const active = doc.items.find((i) => i.id === doc.activeId) || doc.items[0];
  const mml = buildMathMlDocument(active?.expression || '');
  triggerDownload(
    new Blob([mml], { type: 'application/mathml+xml' }),
    `${stripExt(active?.name || doc.title)}.mml`
  );
}

export function exportSigmaLatex(doc: SigmaDocument) {
  const active = doc.items.find((i) => i.id === doc.activeId) || doc.items[0];
  const tex = (active?.expression || '')
    .replace(/\b(frac|sqrt|sum|int|prod|pm|mp|times|cdot|neq|leq|geq|approx|equiv|infty|alpha|beta|gamma|delta|Delta|epsilon|theta|lambda|mu|pi|sigma|Sigma|phi|omega|Omega|partial|nabla|sin|cos|tan|ln|log)\b/g, '\\$1');
  const content = `% Exported from CrummyOffice Sigma\n% ${active?.name || doc.title}\n\\[\n  ${tex}\n\\]\n`;
  triggerDownload(new Blob([content], { type: 'application/x-tex' }), `${stripExt(active?.name || doc.title)}.tex`);
}

/* ============================================================================
 * 7. LOOM STATIC WEBSITE EXPORTERS (.html single-file, .zip static bundle)
 * ============================================================================ */

export async function exportLoomSingleHtml(site: LoomSiteDocument) {
  const imageSrcMap: Record<string, string> = {};
  for (const sec of site.sections) {
    if (sec.imageSrc) {
      const payload = await fetchImagePayload(sec.imageSrc);
      if (payload) imageSrcMap[sec.id] = payload.dataUrl;
    }
  }
  const html = buildLoomHtmlString(site, { imageSrcMap });
  triggerDownload(new Blob([html], { type: 'text/html' }), `${stripExt(site.title)}.html`);
}

export async function exportLoomSiteZip(site: LoomSiteDocument) {
  const zip = new JSZip();
  const imageSrcMap: Record<string, string> = {};
  let imgIdx = 1;

  for (const sec of site.sections) {
    if (sec.imageSrc) {
      const payload = await fetchImagePayload(sec.imageSrc);
      if (payload) {
        const relPath = `assets/img-${imgIdx++}.${payload.ext}`;
        zip.file(relPath, payload.bytes, { compression: 'STORE' });
        imageSrcMap[sec.id] = relPath;
      }
    }
  }

  zip.file('styles.css', buildLoomCss(site));
  zip.file('index.html', buildLoomHtmlString(site, { externalCssHref: 'styles.css', imageSrcMap }));
  zip.file('loom-project.json', JSON.stringify({ crummyFormat: 'loom-site', ...site }, null, 2));

  const blob = await zip.generateAsync({ type: 'blob', mimeType: 'application/zip' });
  triggerDownload(blob, `${stripExt(site.siteName || site.title)}-site.zip`);
}

/* ============================================================================
 * 8. REAL UNIVERSAL FILE IMPORTER
 * ============================================================================ */

export type ImportedResult =
  | { kind: 'write'; doc: WriteDocument }
  | { kind: 'calc'; sheet: CalcSheet }
  | { kind: 'deck'; doc: DeckDocument }
  | { kind: 'ledger'; db: LedgerDatabase }
  | { kind: 'sigma'; doc: SigmaDocument }
  | { kind: 'loom'; site: LoomSiteDocument };

async function extractZipImageDataUrl(
  zip: JSZip,
  rawPath: string
): Promise<{ dataUrl: string; byteLength: number } | null> {
  const cleanPath = rawPath.replace(/^\.?\//, '');
  const entry = zip.file(cleanPath) || zip.file(decodeURIComponent(cleanPath));
  if (!entry) return null;
  const bytes = await entry.async('uint8array');
  if (bytes.length === 0) return null;
  const fmt = detectImageFormat(bytes, cleanPath);
  return {
    dataUrl: `data:${fmt.mime};base64,${bytesToBase64(bytes)}`,
    byteLength: bytes.byteLength,
  };
}

function parseSqlIntoLedger(sqlText: string, filename: string): LedgerDatabase {
  const tables: LedgerTable[] = [];
  const createRe = /CREATE\s+TABLE\s+["`\[]?([A-Za-z0-9_]+)["`\]]?\s*\(([\s\S]*?)\)\s*;/gi;
  let m: RegExpExecArray | null;
  let tIdx = 0;

  while ((m = createRe.exec(sqlText)) !== null) {
    const name = m[1];
    const colsRaw = m[2].split(',').map((s) => s.trim()).filter(Boolean);
    const columns = colsRaw.map((def, ci) => {
      const parts = def.replace(/["`\[]/g, '').replace(/["`\]]/g, '').split(/\s+/);
      const colName = parts[0] || `col_${ci + 1}`;
      const rawType = (parts[1] || 'TEXT').toUpperCase();
      const type = rawType.includes('INT')
        ? 'INTEGER'
        : rawType.includes('REAL') || rawType.includes('FLOAT') || rawType.includes('DOUBLE') || rawType.includes('NUM')
          ? 'REAL'
          : rawType.includes('BOOL')
            ? 'BOOLEAN'
            : rawType.includes('DATE')
              ? 'DATE'
              : 'TEXT';
      return {
        id: `col-${tIdx}-${ci}`,
        name: colName,
        type: type as LedgerTable['columns'][number]['type'],
        primaryKey: /PRIMARY\s+KEY/i.test(def),
        required: /NOT\s+NULL/i.test(def) || /PRIMARY\s+KEY/i.test(def),
      };
    });
    tables.push({ id: `sql-tbl-${tIdx++}`, name, columns, rows: [] });
  }

  const insertRe = /INSERT\s+INTO\s+["`\[]?([A-Za-z0-9_]+)["`\]]?\s*(?:\(([^)]*)\))?\s*VALUES\s*\(([^;]+)\)\s*;/gi;
  while ((m = insertRe.exec(sqlText)) !== null) {
    const tblName = m[1];
    const tbl = tables.find((t) => t.name.toLowerCase() === tblName.toLowerCase());
    if (!tbl) continue;
    const colList = m[2]
      ? m[2].split(',').map((c) => c.replace(/["`\[\]]/g, '').trim())
      : tbl.columns.map((c) => c.name);
    const valList: string[] = [];
    let cur = '';
    let inStr = false;
    const rawVals = m[3];
    for (let i = 0; i < rawVals.length; i++) {
      const ch = rawVals[i];
      if (ch === "'" && rawVals[i + 1] === "'" && inStr) {
        cur += "'";
        i++;
      } else if (ch === "'") {
        inStr = !inStr;
      } else if (ch === ',' && !inStr) {
        valList.push(cur.trim());
        cur = '';
      } else {
        cur += ch;
      }
    }
    valList.push(cur.trim());
    const row: Record<string, string> = {};
    colList.forEach((col, ci) => {
      const v = valList[ci] ?? '';
      row[col] = /^NULL$/i.test(v) ? '' : v;
    });
    tbl.rows.push(row);
  }

  if (tables.length === 0) {
    throw new Error('No CREATE TABLE statements found in this SQL file.');
  }
  return { title: filename, tables };
}

export async function importUniversalFile(file: File): Promise<ImportedResult> {
  const ext = (file.name.split('.').pop() || '').toLowerCase();

  // Ledger Database files (.odb, .sql, .json)
  if (ext === 'odb') {
    const zip = await JSZip.loadAsync(file);
    const jsonEntry = zip.file('database/data.json');
    if (jsonEntry) {
      const parsed = JSON.parse(await jsonEntry.async('string')) as LedgerDatabase;
      if (Array.isArray(parsed.tables)) {
        return { kind: 'ledger', db: { ...parsed, title: file.name } };
      }
    }
    const scriptEntry = zip.file('database/script');
    if (scriptEntry) {
      return { kind: 'ledger', db: parseSqlIntoLedger(await scriptEntry.async('string'), file.name) };
    }
    throw new Error('Invalid ODB archive: missing database/script or database/data.json.');
  }

  if (ext === 'sql') {
    return { kind: 'ledger', db: parseSqlIntoLedger(await file.text(), file.name) };
  }

  if (ext === 'json') {
    const parsed = JSON.parse(await file.text());
    if (parsed && parsed.crummyFormat === 'loom-site' && Array.isArray(parsed.sections)) {
      return { kind: 'loom', site: { ...(parsed as LoomSiteDocument), title: file.name } };
    }
    if (parsed && Array.isArray(parsed.tables)) {
      return { kind: 'ledger', db: { title: file.name, tables: parsed.tables } };
    }
    throw new Error('JSON file is not a Ledger database or Loom site project.');
  }

  // Sigma Formula files (.odf, .mml)
  if (ext === 'odf' || ext === 'mml') {
    let xmlStr = '';
    if (ext === 'odf') {
      const zip = await JSZip.loadAsync(file);
      const cf = zip.file('content.xml');
      if (!cf) throw new Error('Invalid ODF formula archive: missing content.xml');
      xmlStr = await cf.async('string');
    } else {
      xmlStr = await file.text();
    }
    const xmlDoc = new DOMParser().parseFromString(xmlStr, 'application/xml');
    const ann = xmlDoc.getElementsByTagName('annotation')[0]?.textContent?.trim();
    const expr = ann || xmlDoc.documentElement.textContent?.trim() || 'x = y';
    return {
      kind: 'sigma',
      doc: {
        title: file.name,
        activeId: 'imp-eq-0',
        fontSizePx: 28,
        fontStyle: 'serif',
        items: [
          {
            id: 'imp-eq-0',
            name: stripExt(file.name),
            category: 'Imported',
            expression: expr,
            notes: `Imported from ${file.name}`,
          },
        ],
      },
    };
  }

  // Legacy binary Microsoft Office formats (.doc, .xls, .ppt) via client-side OLE2 reader
  if (ext === 'doc' || ext === 'xls' || ext === 'ppt') {
    const buf = await file.arrayBuffer();
    if (isOle2Buffer(buf)) {
      if (ext === 'doc') return { kind: 'write', doc: extractLegacyDoc(buf, file.name) };
      if (ext === 'xls') return { kind: 'calc', sheet: extractLegacyXls(buf, file.name) };
      return { kind: 'deck', doc: extractLegacyPpt(buf, file.name) };
    }
    // Many real-world .doc/.xls files are actually RTF, HTML, or TSV saved with a legacy extension
    const head = new TextDecoder('utf-8', { fatal: false }).decode(new Uint8Array(buf, 0, Math.min(256, buf.byteLength))).trimStart();
    if (ext === 'xls' && (head.includes('\t') || head.includes(',')) && !head.startsWith('<')) {
      const fakeTsv = new File([buf], file.name.replace(/\.xls$/i, '.tsv'));
      return importUniversalFile(fakeTsv);
    }
    if (head.startsWith('{\\rtf')) {
      const fakeRtf = new File([buf], file.name.replace(/\.[^.]+$/, '.rtf'));
      return importUniversalFile(fakeRtf);
    }
    if (/^<(?:!doctype|html|table)/i.test(head)) {
      const fakeHtml = new File([buf], file.name.replace(/\.[^.]+$/, '.html'));
      return importUniversalFile(fakeHtml);
    }
    throw new Error(`Unsupported or unrecognized legacy .${ext} binary format.`);
  }

  if (ext === 'csv' || ext === 'tsv') {
    const text = await file.text();
    const delim = ext === 'tsv' ? '\t' : ',';
    const lines = text.split(/\r?\n/).filter((l) => l.length > 0);
    const cells: CalcSheet['cells'] = {};
    let maxCols = 8;
    lines.forEach((line, r) => {
      const cols = line.split(delim);
      if (cols.length > maxCols) maxCols = cols.length;
      cols.forEach((rawVal, c) => {
        const cleaned = rawVal.replace(/^"|"$/g, '').replace(/""/g, '"').trim();
        if (cleaned !== '') {
          cells[cellKey(r, c)] = { raw: cleaned, bold: r === 0 };
        }
      });
    });
    return {
      kind: 'calc',
      sheet: {
        name: file.name,
        rows: Math.max(36, lines.length + 10),
        cols: Math.max(10, maxCols),
        cells,
      },
    };
  }

  if (ext === 'ods') {
    const zip = await JSZip.loadAsync(file);
    const contentFile = zip.file('content.xml');
    if (!contentFile) throw new Error('Invalid ODS archive: missing content.xml');
    const xmlStr = await contentFile.async('string');
    const xmlDoc = new DOMParser().parseFromString(xmlStr, 'application/xml');
    const rows = Array.from(xmlDoc.getElementsByTagName('table:table-row'));
    const cells: CalcSheet['cells'] = {};
    rows.slice(0, 100).forEach((rowEl, r) => {
      const cellEls = Array.from(rowEl.getElementsByTagName('table:table-cell'));
      let cIdx = 0;
      cellEls.forEach((cellEl) => {
        const rep = parseInt(cellEl.getAttribute('table:number-columns-repeated') || '1', 10);
        const formula = cellEl.getAttribute('table:formula');
        const txt = cellEl.textContent?.trim() || '';
        const raw = formula ? formula.replace(/^of:/, '') : txt;
        if (raw) {
          for (let k = 0; k < Math.min(rep, 20); k++) {
            cells[cellKey(r, cIdx + k)] = { raw, bold: r === 0 };
          }
        }
        cIdx += Math.min(rep, 50);
      });
    });
    return {
      kind: 'calc',
      sheet: { name: file.name, rows: Math.max(36, rows.length + 8), cols: 12, cells },
    };
  }

  if (ext === 'xlsx') {
    const zip = await JSZip.loadAsync(file);
    const sharedFile = zip.file('xl/sharedStrings.xml');
    const sharedStrings: string[] = [];
    if (sharedFile) {
      const sDoc = new DOMParser().parseFromString(await sharedFile.async('string'), 'application/xml');
      Array.from(sDoc.getElementsByTagName('si')).forEach((si) => {
        sharedStrings.push(si.textContent || '');
      });
    }
    const sheetFile = zip.file('xl/worksheets/sheet1.xml');
    if (!sheetFile) throw new Error('Invalid XLSX archive: missing sheet1.xml');
    const xDoc = new DOMParser().parseFromString(await sheetFile.async('string'), 'application/xml');
    const cells: CalcSheet['cells'] = {};
    Array.from(xDoc.getElementsByTagName('c')).forEach((cEl) => {
      const ref = cEl.getAttribute('r') || '';
      const m = /^([A-Z]+)(\d+)$/.exec(ref);
      if (!m) return;
      let col = 0;
      for (let i = 0; i < m[1].length; i++) col = col * 26 + (m[1].charCodeAt(i) - 64);
      col -= 1;
      const row = parseInt(m[2], 10) - 1;
      const t = cEl.getAttribute('t');
      const fNode = cEl.getElementsByTagName('f')[0];
      const vNode = cEl.getElementsByTagName('v')[0];
      const isNode = cEl.getElementsByTagName('is')[0];
      let raw = '';
      if (fNode?.textContent) raw = `=${fNode.textContent}`;
      else if (t === 's' && vNode?.textContent) raw = sharedStrings[parseInt(vNode.textContent, 10)] || '';
      else if (t === 'inlineStr' && isNode?.textContent) raw = isNode.textContent;
      else if (vNode?.textContent) raw = vNode.textContent;
      if (raw) cells[cellKey(row, col)] = { raw, bold: row === 0 };
    });
    return {
      kind: 'calc',
      sheet: { name: file.name, rows: 40, cols: 12, cells },
    };
  }

  if (ext === 'odt' || ext === 'ott') {
    const zip = await JSZip.loadAsync(file);
    const contentFile = zip.file('content.xml');
    if (!contentFile) throw new Error('Invalid ODT file: missing content.xml');
    const xmlDoc = new DOMParser().parseFromString(await contentFile.async('string'), 'application/xml');
    const body = xmlDoc.getElementsByTagName('office:text')[0];
    const blocks: WriteBlock[] = [];
    let idx = 0;
    if (body) {
      for (const el of Array.from(body.children)) {
        const tag = el.tagName;
        if (tag === 'text:h') {
          const level = el.getAttribute('text:outline-level') || '1';
          blocks.push({
            id: `imp-${idx++}`,
            type: level === '1' ? 'heading1' : level === '2' ? 'heading2' : 'heading3',
            text: el.textContent?.trim() || '',
          });
        } else if (tag === 'table:table') {
          const rows = Array.from(el.getElementsByTagName('table:table-row')).map((tr) =>
            Array.from(tr.getElementsByTagName('table:table-cell')).map((tc) => tc.textContent?.trim() || '')
          );
          if (rows.length > 0) {
            blocks.push({ id: `imp-${idx++}`, type: 'table', hasHeader: true, rows });
          }
        } else if (tag === 'text:list') {
          Array.from(el.getElementsByTagName('text:list-item')).forEach((li) => {
            blocks.push({ id: `imp-${idx++}`, type: 'bullet', text: li.textContent?.trim() || '' });
          });
        } else {
          const drawImgs = Array.from(el.getElementsByTagName('draw:image'));
          for (const imgEl of drawImgs) {
            const href = imgEl.getAttribute('xlink:href') || imgEl.getAttribute('href') || '';
            if (!href) continue;
            const extracted = await extractZipImageDataUrl(zip, href);
            if (extracted) {
              const frameName = imgEl.parentElement?.getAttribute('draw:name') || href.split('/').pop() || 'Embedded Image';
              blocks.push({
                id: `imp-${idx++}`,
                type: 'image',
                src: extracted.dataUrl,
                alt: frameName,
                caption: frameName,
                naturalWidth: 1200,
                naturalHeight: 750,
                compressedBytes: extracted.byteLength,
              });
            }
          }
          const txt = el.textContent?.trim() || '';
          if (txt) blocks.push({ id: `imp-${idx++}`, type: 'paragraph', text: txt });
        }
      }
    }
    return {
      kind: 'write',
      doc: {
        title: file.name,
        fontFamily: 'serif',
        fontSizePx: 16,
        blocks: blocks.length > 0 ? blocks : [{ id: 'imp-0', type: 'paragraph', text: '' }],
      },
    };
  }

  if (ext === 'docx') {
    const zip = await JSZip.loadAsync(file);
    const docXmlFile = zip.file('word/document.xml');
    if (!docXmlFile) throw new Error('Invalid DOCX archive: missing word/document.xml');

    // Parse relationships so <a:blip r:embed="rId..."/> resolves to word/media/...
    const relMap = new Map<string, string>();
    const relsFile = zip.file('word/_rels/document.xml.rels');
    if (relsFile) {
      const rDoc = new DOMParser().parseFromString(await relsFile.async('string'), 'application/xml');
      Array.from(rDoc.getElementsByTagName('Relationship')).forEach((rel) => {
        const id = rel.getAttribute('Id');
        const target = rel.getAttribute('Target');
        if (id && target) relMap.set(id, target);
      });
    }

    const xmlDoc = new DOMParser().parseFromString(await docXmlFile.async('string'), 'application/xml');
    const body = xmlDoc.getElementsByTagName('w:body')[0];
    const blocks: WriteBlock[] = [];
    let idx = 0;
    if (body) {
      for (const el of Array.from(body.children)) {
        if (el.tagName === 'w:tbl') {
          const rows = Array.from(el.getElementsByTagName('w:tr')).map((tr) =>
            Array.from(tr.getElementsByTagName('w:tc')).map((tc) => tc.textContent?.trim() || '')
          );
          if (rows.length > 0) {
            blocks.push({ id: `imp-${idx++}`, type: 'table', hasHeader: true, rows });
          }
        } else if (el.tagName === 'w:p') {
          // Extract any embedded DrawingML images inside this paragraph
          const blips = Array.from(el.getElementsByTagName('a:blip'));
          for (const blip of blips) {
            const rId = blip.getAttribute('r:embed') || blip.getAttribute('embed') || '';
            const target = relMap.get(rId);
            if (!target) continue;
            const fullPath = target.startsWith('/') ? target.slice(1) : `word/${target.replace(/^\.?\//, '')}`;
            const extracted = await extractZipImageDataUrl(zip, fullPath);
            if (extracted) {
              const name = target.split('/').pop() || 'Embedded Image';
              blocks.push({
                id: `imp-${idx++}`,
                type: 'image',
                src: extracted.dataUrl,
                alt: name,
                caption: name,
                naturalWidth: 1200,
                naturalHeight: 750,
                compressedBytes: extracted.byteLength,
              });
            }
          }

          const txt = el.textContent?.trim() || '';
          if (!txt) continue;
          const pStyle = el.getElementsByTagName('w:pStyle')[0]?.getAttribute('w:val') || '';
          const type = /Heading1/i.test(pStyle)
            ? 'heading1'
            : /Heading2/i.test(pStyle)
              ? 'heading2'
              : /Heading3/i.test(pStyle)
                ? 'heading3'
                : 'paragraph';
          blocks.push({ id: `imp-${idx++}`, type, text: txt });
        }
      }
    }
    return {
      kind: 'write',
      doc: {
        title: file.name,
        fontFamily: 'serif',
        fontSizePx: 16,
        blocks: blocks.length > 0 ? blocks : [{ id: 'imp-0', type: 'paragraph', text: '' }],
      },
    };
  }

  if (ext === 'odp' || ext === 'pptx') {
    const zip = await JSZip.loadAsync(file);
    const slides: DeckDocument['slides'] = [];
    if (ext === 'odp') {
      const contentFile = zip.file('content.xml');
      if (contentFile) {
        const xmlDoc = new DOMParser().parseFromString(await contentFile.async('string'), 'application/xml');
        Array.from(xmlDoc.getElementsByTagName('draw:page')).forEach((page, i) => {
          const ps = Array.from(page.getElementsByTagName('text:p'))
            .map((p) => p.textContent?.trim() || '')
            .filter(Boolean);
          slides.push({
            id: `imp-s-${i}`,
            layout: i === 0 ? 'title' : 'content',
            title: ps[0] || `Slide ${i + 1}`,
            subtitle: '',
            bullets: ps.slice(1),
            notes: '',
          });
        });
      }
    } else {
      const slideKeys = Object.keys(zip.files)
        .filter((k) => /^ppt\/slides\/slide\d+\.xml$/.test(k))
        .sort();
      for (let i = 0; i < slideKeys.length; i++) {
        const xmlStr = await zip.files[slideKeys[i]].async('string');
        const xmlDoc = new DOMParser().parseFromString(xmlStr, 'application/xml');
        const ps = Array.from(xmlDoc.getElementsByTagName('a:p'))
          .map((p) => p.textContent?.trim() || '')
          .filter(Boolean);
        slides.push({
          id: `imp-s-${i}`,
          layout: i === 0 ? 'title' : 'content',
          title: ps[0] || `Slide ${i + 1}`,
          subtitle: '',
          bullets: ps.slice(1),
          notes: '',
        });
      }
    }
    return {
      kind: 'deck',
      doc: {
        title: file.name,
        slides:
          slides.length > 0
            ? slides
            : [{ id: 'imp-s-0', layout: 'title', title: file.name, bullets: [], notes: '' }],
      },
    };
  }

  // Fallback text-based documents (.rtf, .html, .md, .txt)
  const rawText = await file.text();
  let blocks: WriteBlock[] = [];
  if (ext === 'rtf') {
    const plain = rawText
      .replace(/\\par[d]?/g, '\n')
      .replace(/\{\\[^{}]+\}/g, '')
      .replace(/\\[a-z]+\d* ?/gi, '')
      .replace(/[{}]/g, '')
      .trim();
    blocks = plain
      .split(/\n+/)
      .filter(Boolean)
      .map((line, i) => ({ id: `imp-${i}`, type: i === 0 ? 'heading1' : 'paragraph', text: line.trim() }));
  } else if (ext === 'html' || ext === 'htm') {
    const htmlDoc = new DOMParser().parseFromString(rawText, 'text/html');
    let idx = 0;
    Array.from(htmlDoc.body.children).forEach((el) => {
      const t = el.tagName.toLowerCase();
      if (t === 'table') {
        const rows = Array.from(el.querySelectorAll('tr')).map((tr) =>
          Array.from(tr.querySelectorAll('th,td')).map((cell) => cell.textContent?.trim() || '')
        );
        if (rows.length > 0) {
          blocks.push({ id: `imp-${idx++}`, type: 'table', hasHeader: true, rows });
        }
        return;
      }
      if (t === 'figure' || t === 'img') {
        const imgEl = t === 'img' ? (el as HTMLImageElement) : el.querySelector('img');
        const cap = el.querySelector('figcaption')?.textContent?.trim() || imgEl?.getAttribute('alt') || 'Imported Image';
        const src = imgEl?.getAttribute('src') || '';
        if (src.startsWith('data:image/') || src.startsWith('/')) {
          blocks.push({
            id: `imp-${idx++}`,
            type: 'image',
            src,
            alt: cap,
            caption: cap,
            naturalWidth: 1200,
            naturalHeight: 750,
            compressedBytes: src.startsWith('data:') ? Math.round((src.length * 3) / 4) : 120_000,
          });
          return;
        }
      }
      const txt = el.textContent?.trim() || '';
      if (!txt) return;
      if (t === 'h1') blocks.push({ id: `imp-${idx++}`, type: 'heading1', text: txt });
      else if (t === 'h2') blocks.push({ id: `imp-${idx++}`, type: 'heading2', text: txt });
      else if (t === 'h3') blocks.push({ id: `imp-${idx++}`, type: 'heading3', text: txt });
      else if (t === 'blockquote') blocks.push({ id: `imp-${idx++}`, type: 'quote', text: txt });
      else blocks.push({ id: `imp-${idx++}`, type: 'paragraph', text: txt });
    });
  } else if (ext === 'md') {
    let idx = 0;
    for (const line of rawText.split(/\r?\n/)) {
      const trimmed = line.trim();
      if (!trimmed) continue;
      if (trimmed.startsWith('### ')) blocks.push({ id: `imp-${idx++}`, type: 'heading3', text: trimmed.slice(4) });
      else if (trimmed.startsWith('## ')) blocks.push({ id: `imp-${idx++}`, type: 'heading2', text: trimmed.slice(3) });
      else if (trimmed.startsWith('# ')) blocks.push({ id: `imp-${idx++}`, type: 'heading1', text: trimmed.slice(2) });
      else if (trimmed.startsWith('- ') || trimmed.startsWith('* ')) blocks.push({ id: `imp-${idx++}`, type: 'bullet', text: trimmed.slice(2) });
      else if (trimmed.startsWith('> ')) blocks.push({ id: `imp-${idx++}`, type: 'quote', text: trimmed.slice(2) });
      else blocks.push({ id: `imp-${idx++}`, type: 'paragraph', text: trimmed });
    }
  } else {
    blocks = rawText
      .split(/\r?\n\r?\n/)
      .filter((s) => s.trim().length > 0)
      .map((p, i) => ({ id: `imp-${i}`, type: 'paragraph', text: p.trim() }));
  }

  return {
    kind: 'write',
    doc: {
      title: file.name,
      fontFamily: 'serif',
      fontSizePx: 16,
      blocks: blocks.length > 0 ? blocks : [{ id: 'imp-0', type: 'paragraph', text: '' }],
    },
  };
}
