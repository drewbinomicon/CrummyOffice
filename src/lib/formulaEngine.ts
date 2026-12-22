import type { CalcSheet } from '../types/office';

export function colIndexToLetter(col: number): string {
  let result = '';
  let n = col + 1;
  while (n > 0) {
    const rem = (n - 1) % 26;
    result = String.fromCharCode(65 + rem) + result;
    n = Math.floor((n - 1) / 26);
  }
  return result;
}

export function letterToColIndex(letters: string): number {
  let result = 0;
  const upper = letters.toUpperCase();
  for (let i = 0; i < upper.length; i++) {
    result = result * 26 + (upper.charCodeAt(i) - 64);
  }
  return result - 1;
}

export function parseCellRef(ref: string): { row: number; col: number } | null {
  const m = /^([A-Za-z]+)(\d+)$/.exec(ref.trim());
  if (!m) return null;
  const col = letterToColIndex(m[1]);
  const row = parseInt(m[2], 10) - 1;
  if (row < 0 || col < 0) return null;
  return { row, col };
}

export function cellKey(row: number, col: number): string {
  return `${row},${col}`;
}

function splitTopLevelArgs(argStr: string): string[] {
  const args: string[] = [];
  let depth = 0;
  let inQuotes = false;
  let current = '';
  for (let i = 0; i < argStr.length; i++) {
    const ch = argStr[i];
    if (ch === '"') {
      inQuotes = !inQuotes;
      current += ch;
    } else if (!inQuotes && ch === '(') {
      depth++;
      current += ch;
    } else if (!inQuotes && ch === ')') {
      depth--;
      current += ch;
    } else if (!inQuotes && depth === 0 && ch === ',') {
      args.push(current.trim());
      current = '';
    } else {
      current += ch;
    }
  }
  if (current.trim() !== '') args.push(current.trim());
  return args;
}

function expandRangeValues(
  sheet: CalcSheet,
  rangeExpr: string,
  visited: Set<string>
): (number | string)[] {
  const parts = rangeExpr.split(':');
  if (parts.length !== 2) {
    return [evalFormulaExpr(sheet, rangeExpr, visited)];
  }
  const start = parseCellRef(parts[0]);
  const end = parseCellRef(parts[1]);
  if (!start || !end) return [];
  const r1 = Math.min(start.row, end.row);
  const r2 = Math.max(start.row, end.row);
  const c1 = Math.min(start.col, end.col);
  const c2 = Math.max(start.col, end.col);
  const values: (number | string)[] = [];
  for (let r = r1; r <= r2; r++) {
    for (let c = c1; c <= c2; c++) {
      const k = cellKey(r, c);
      if (sheet.cells[k] && sheet.cells[k].raw.trim() !== '') {
        values.push(evaluateCell(sheet, r, c, new Set(visited)));
      }
    }
  }
  return values;
}

// Safe arithmetic expression parser (recursive descent — no eval / Function)
function parseArithmetic(expr: string): number {
  let pos = 0;
  const s = expr.replace(/\s+/g, '');

  function parseAddSub(): number {
    let left = parseMulDiv();
    while (pos < s.length && (s[pos] === '+' || s[pos] === '-')) {
      const op = s[pos++];
      const right = parseMulDiv();
      left = op === '+' ? left + right : left - right;
    }
    return left;
  }

  function parseMulDiv(): number {
    let left = parseUnary();
    while (pos < s.length && (s[pos] === '*' || s[pos] === '/')) {
      const op = s[pos++];
      const right = parseUnary();
      if (op === '*') left *= right;
      else left = right === 0 ? NaN : left / right;
    }
    return left;
  }

  function parseUnary(): number {
    if (s[pos] === '-') {
      pos++;
      return -parseUnary();
    }
    if (s[pos] === '+') {
      pos++;
      return parseUnary();
    }
    return parsePrimary();
  }

  function parsePrimary(): number {
    if (s[pos] === '(') {
      pos++;
      const val = parseAddSub();
      if (s[pos] === ')') pos++;
      return val;
    }
    const start = pos;
    while (pos < s.length && /[\d.]/.test(s[pos])) {
      pos++;
    }
    if (pos === start) return NaN;
    return parseFloat(s.slice(start, pos));
  }

  const val = parseAddSub();
  return pos === s.length ? val : NaN;
}

function evalCondition(
  sheet: CalcSheet,
  condExpr: string,
  visited: Set<string>
): boolean {
  const ops = ['>=', '<=', '<>', '!=', '=', '>', '<'];
  for (const op of ops) {
    const idx = condExpr.indexOf(op);
    if (idx !== -1) {
      const lhs = evalFormulaExpr(sheet, condExpr.slice(0, idx).trim(), visited);
      const rhs = evalFormulaExpr(sheet, condExpr.slice(idx + op.length).trim(), visited);
      const lNum = typeof lhs === 'number' ? lhs : parseFloat(String(lhs));
      const rNum = typeof rhs === 'number' ? rhs : parseFloat(String(rhs));
      const bothNum = !Number.isNaN(lNum) && !Number.isNaN(rNum);
      switch (op) {
        case '>=':
          return bothNum ? lNum >= rNum : String(lhs) >= String(rhs);
        case '<=':
          return bothNum ? lNum <= rNum : String(lhs) <= String(rhs);
        case '<>':
        case '!=':
          return bothNum ? lNum !== rNum : String(lhs) !== String(rhs);
        case '=':
          return bothNum ? lNum === rNum : String(lhs) === String(rhs);
        case '>':
          return bothNum ? lNum > rNum : String(lhs) > String(rhs);
        case '<':
          return bothNum ? lNum < rNum : String(lhs) < String(rhs);
      }
    }
  }
  const val = evalFormulaExpr(sheet, condExpr, visited);
  return Boolean(val) && val !== 0 && val !== 'FALSE';
}

function evalFormulaExpr(
  sheet: CalcSheet,
  rawExpr: string,
  visited: Set<string>
): number | string {
  const expr = rawExpr.trim();
  if (!expr) return '';

  // Quoted string literal
  if (expr.startsWith('"') && expr.endsWith('"') && expr.length >= 2) {
    return expr.slice(1, -1);
  }

  // Function calls: NAME(...)
  const fnMatch = /^([A-Za-z_][A-Za-z0-9_]*)\(([\s\S]*)\)$/.exec(expr);
  if (fnMatch) {
    const fnName = fnMatch[1].toUpperCase();
    const args = splitTopLevelArgs(fnMatch[2]);

    if (fnName === 'IF' && args.length >= 2) {
      const cond = evalCondition(sheet, args[0], visited);
      return cond
        ? evalFormulaExpr(sheet, args[1], visited)
        : args[2] !== undefined
          ? evalFormulaExpr(sheet, args[2], visited)
          : '';
    }

    if (fnName === 'ROUND' && args.length >= 1) {
      const n = Number(evalFormulaExpr(sheet, args[0], visited));
      const digits = args[1] ? Number(evalFormulaExpr(sheet, args[1], visited)) : 0;
      const factor = Math.pow(10, digits);
      return Number.isNaN(n) ? '#VALUE!' : Math.round(n * factor) / factor;
    }

    if (fnName === 'ABS' && args.length === 1) {
      const n = Number(evalFormulaExpr(sheet, args[0], visited));
      return Number.isNaN(n) ? '#VALUE!' : Math.abs(n);
    }

    const nums: number[] = [];
    for (const arg of args) {
      const vals = expandRangeValues(sheet, arg, visited);
      for (const v of vals) {
        const n = typeof v === 'number' ? v : parseFloat(String(v));
        if (!Number.isNaN(n)) nums.push(n);
      }
    }

    if (fnName === 'SUM') return nums.reduce((a, b) => a + b, 0);
    if (fnName === 'AVERAGE' || fnName === 'AVG') {
      return nums.length === 0 ? 0 : nums.reduce((a, b) => a + b, 0) / nums.length;
    }
    if (fnName === 'MIN') return nums.length === 0 ? 0 : Math.min(...nums);
    if (fnName === 'MAX') return nums.length === 0 ? 0 : Math.max(...nums);
    if (fnName === 'COUNT') return nums.length;
    return '#NAME?';
  }

  // Direct cell reference
  const singleRef = parseCellRef(expr);
  if (singleRef) {
    return evaluateCell(sheet, singleRef.row, singleRef.col, visited);
  }

  // Replace cell references inside arithmetic expressions
  const substituted = expr.replace(/\b([A-Za-z]+\d+)\b/g, (token) => {
    const ref = parseCellRef(token);
    if (!ref) return token;
    const val = evaluateCell(sheet, ref.row, ref.col, new Set(visited));
    const n = typeof val === 'number' ? val : parseFloat(String(val));
    return Number.isNaN(n) ? '0' : String(n);
  });

  const arith = parseArithmetic(substituted);
  if (!Number.isNaN(arith)) return arith;

  return '#ERR';
}

export function evaluateCell(
  sheet: CalcSheet,
  row: number,
  col: number,
  visited = new Set<string>()
): number | string {
  const key = cellKey(row, col);
  const cell = sheet.cells[key];
  if (!cell || cell.raw === '') return '';

  const raw = cell.raw.trim();
  if (!raw.startsWith('=')) {
    const num = Number(raw);
    if (raw !== '' && !Number.isNaN(num)) return num;
    return cell.raw;
  }

  if (visited.has(key)) return '#CYCLE!';
  visited.add(key);

  const result = evalFormulaExpr(sheet, raw.slice(1), visited);
  if (typeof result === 'number' && !Number.isFinite(result)) return '#DIV/0!';
  return result;
}

export function formatCellValue(
  value: number | string,
  format?: 'general' | 'number' | 'currency' | 'percent'
): string {
  if (value === '') return '';
  if (typeof value === 'string') return value;
  switch (format) {
    case 'currency':
      return new Intl.NumberFormat('en-US', {
        style: 'currency',
        currency: 'USD',
        maximumFractionDigits: 2,
      }).format(value);
    case 'percent':
      return `${(value * 100).toFixed(1)}%`;
    case 'number':
      return Number.isInteger(value) ? value.toLocaleString('en-US') : value.toFixed(2);
    default:
      return Number.isInteger(value) ? String(value) : Number(value.toFixed(4)).toString();
  }
}
