export type SuiteModule =
  | 'folio'
  | 'tally'
  | 'lantern'
  | 'sketch'
  | 'ledger'
  | 'sigma'
  | 'loom'
  | 'setup';

export type ChromeMode = 'modern' | 'win95';

export type TextAlign = 'left' | 'center' | 'right' | 'justify';

/* ---------------- 1. FOLIO (Word Processor) ---------------- */
export type WriteBlockType =
  | 'heading1'
  | 'heading2'
  | 'heading3'
  | 'paragraph'
  | 'bullet'
  | 'quote'
  | 'code'
  | 'table'
  | 'image';

export interface WriteBlock {
  id: string;
  type: WriteBlockType;
  text?: string;
  bold?: boolean;
  italic?: boolean;
  underline?: boolean;
  align?: TextAlign;
  // For table blocks
  rows?: string[][];
  hasHeader?: boolean;
  // For image blocks
  src?: string;
  alt?: string;
  caption?: string;
  widthPercent?: number;
  naturalWidth?: number;
  naturalHeight?: number;
  compressedBytes?: number;
}

export interface WriteDocument {
  title: string;
  fontFamily: 'serif' | 'sans' | 'mono';
  fontSizePx: number;
  blocks: WriteBlock[];
}

/* ---------------- 2. TALLY (Spreadsheet) ---------------- */
export type CellFormat = 'general' | 'number' | 'currency' | 'percent';

export interface CalcCellImage {
  src: string;
  name: string;
  widthPx?: number;
  heightPx?: number;
}

export interface CalcCell {
  raw: string;
  bold?: boolean;
  italic?: boolean;
  align?: 'left' | 'center' | 'right';
  format?: CellFormat;
  comment?: string;
  image?: CalcCellImage;
}

export interface CalcSheet {
  name: string;
  rows: number;
  cols: number;
  // Sparse map: key is "R,C" (0-indexed). Empty cells allocate 0 bytes.
  cells: Record<string, CalcCell>;
  // Optional custom row heights (e.g. expanded rows holding embedded images)
  rowHeights?: Record<number, number>;
}

/* ---------------- 3. LANTERN (Presentations) ---------------- */
export type SlideLayout = 'title' | 'content' | 'media' | 'table';

export interface DeckSlide {
  id: string;
  layout: SlideLayout;
  title: string;
  subtitle?: string;
  bullets: string[];
  imageSrc?: string;
  imageCaption?: string;
  tableRows?: string[][];
  notes: string;
}

export interface DeckDocument {
  title: string;
  slides: DeckSlide[];
}

/* ---------------- 4. SKETCH (Vector Graphics) ---------------- */
export type DrawShapeKind = 'rect' | 'rounded' | 'ellipse' | 'diamond' | 'text' | 'arrow' | 'image';

export interface DrawShape {
  id: string;
  kind: DrawShapeKind;
  x: number;
  y: number;
  width: number;
  height: number;
  label: string;
  fill: string;
  stroke: string;
  textColor: string;
  imageSrc?: string;
}

export interface DrawDocument {
  title: string;
  width: number;
  height: number;
  shapes: DrawShape[];
}

/* ---------------- 5. LEDGER (Relational Database) ---------------- */
export type LedgerFieldType = 'INTEGER' | 'TEXT' | 'REAL' | 'BOOLEAN' | 'DATE';

export interface LedgerColumn {
  id: string;
  name: string;
  type: LedgerFieldType;
  primaryKey?: boolean;
  required?: boolean;
}

export interface LedgerTable {
  id: string;
  name: string;
  description?: string;
  columns: LedgerColumn[];
  rows: Record<string, string>[];
}

export interface LedgerDatabase {
  title: string;
  tables: LedgerTable[];
}

/* ---------------- 6. SIGMA (Formula & MathML Editor) ---------------- */
export interface SigmaFormulaItem {
  id: string;
  name: string;
  category: string;
  expression: string;
  notes: string;
}

export interface SigmaDocument {
  title: string;
  activeId: string;
  fontSizePx: number;
  fontStyle: 'serif' | 'sans';
  items: SigmaFormulaItem[];
}

/* ---------------- 7. LOOM (Static Website Builder) ---------------- */
export type LoomSectionKind =
  | 'navbar'
  | 'hero'
  | 'features'
  | 'media'
  | 'table'
  | 'quote'
  | 'footer';

export interface LoomFeatureItem {
  title: string;
  description: string;
}

export interface LoomSection {
  id: string;
  kind: LoomSectionKind;
  heading?: string;
  subheading?: string;
  body?: string;
  ctaLabel?: string;
  ctaHref?: string;
  links?: string[];
  items?: LoomFeatureItem[];
  imageSrc?: string;
  imageAlt?: string;
  imagePosition?: 'left' | 'right';
  tableRows?: string[][];
}

export interface LoomSiteDocument {
  title: string;
  siteName: string;
  description: string;
  accentColor: string;
  surfaceMode: 'light' | 'paper' | 'slate';
  fontPairing: 'editorial' | 'clean' | 'classic';
  sections: LoomSection[];
}

export interface SampleAsset {
  id: string;
  title: string;
  src: string;
  naturalWidth: number;
  naturalHeight: number;
  compressedBytes: number;
}
