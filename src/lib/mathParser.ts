/* Lightweight, zero-dependency StarMath / TeX-style parser -> MathML AST & XML */

export type MathNode =
  | { kind: 'row'; items: MathNode[] }
  | { kind: 'ident'; value: string }
  | { kind: 'num'; value: string }
  | { kind: 'op'; value: string }
  | { kind: 'text'; value: string }
  | { kind: 'frac'; num: MathNode; den: MathNode }
  | { kind: 'sqrt'; body: MathNode }
  | { kind: 'sup'; base: MathNode; exp: MathNode }
  | { kind: 'sub'; base: MathNode; sub: MathNode }
  | { kind: 'subsup'; base: MathNode; sub: MathNode; sup: MathNode }
  | { kind: 'matrix'; rows: MathNode[][] }
  | { kind: 'paren'; open: string; close: string; body: MathNode };

const SYMBOL_MAP: Record<string, { kind: 'ident' | 'op'; value: string }> = {
  alpha: { kind: 'ident', value: 'α' },
  beta: { kind: 'ident', value: 'β' },
  gamma: { kind: 'ident', value: 'γ' },
  delta: { kind: 'ident', value: 'δ' },
  Delta: { kind: 'ident', value: 'Δ' },
  epsilon: { kind: 'ident', value: 'ε' },
  theta: { kind: 'ident', value: 'θ' },
  lambda: { kind: 'ident', value: 'λ' },
  mu: { kind: 'ident', value: 'μ' },
  pi: { kind: 'ident', value: 'π' },
  sigma: { kind: 'ident', value: 'σ' },
  Sigma: { kind: 'ident', value: 'Σ' },
  phi: { kind: 'ident', value: 'φ' },
  omega: { kind: 'ident', value: 'ω' },
  Omega: { kind: 'ident', value: 'Ω' },
  infty: { kind: 'ident', value: '∞' },
  pm: { kind: 'op', value: '±' },
  mp: { kind: 'op', value: '∓' },
  times: { kind: 'op', value: '×' },
  cdot: { kind: 'op', value: '·' },
  div: { kind: 'op', value: '÷' },
  neq: { kind: 'op', value: '≠' },
  leq: { kind: 'op', value: '≤' },
  geq: { kind: 'op', value: '≥' },
  approx: { kind: 'op', value: '≈' },
  equiv: { kind: 'op', value: '≡' },
  to: { kind: 'op', value: '→' },
  implies: { kind: 'op', value: '⇒' },
  partial: { kind: 'op', value: '∂' },
  nabla: { kind: 'op', value: '∇' },
  sum: { kind: 'op', value: '∑' },
  prod: { kind: 'op', value: '∏' },
  int: { kind: 'op', value: '∫' },
  lim: { kind: 'op', value: 'lim' },
  sin: { kind: 'op', value: 'sin' },
  cos: { kind: 'op', value: 'cos' },
  tan: { kind: 'op', value: 'tan' },
  ln: { kind: 'op', value: 'ln' },
  log: { kind: 'op', value: 'log' },
};

interface Token {
  type: 'word' | 'num' | 'sym' | 'lbrace' | 'rbrace' | 'lparen' | 'rparen' | 'caret' | 'under' | 'hash' | 'dhash' | 'eof';
  value: string;
}

function tokenize(src: string): Token[] {
  const tokens: Token[] = [];
  let i = 0;
  while (i < src.length) {
    const ch = src[i];
    if (/\s/.test(ch)) {
      i++;
      continue;
    }
    if (ch === '\\') {
      // Allow optional LaTeX leading backslash like \frac, \sqrt, \alpha
      i++;
      continue;
    }
    if (ch === '#' && src[i + 1] === '#') {
      tokens.push({ type: 'dhash', value: '##' });
      i += 2;
      continue;
    }
    if (ch === '#') {
      tokens.push({ type: 'hash', value: '#' });
      i++;
      continue;
    }
    if (ch === '{') {
      tokens.push({ type: 'lbrace', value: '{' });
      i++;
      continue;
    }
    if (ch === '}') {
      tokens.push({ type: 'rbrace', value: '}' });
      i++;
      continue;
    }
    if (ch === '(' || ch === '[') {
      tokens.push({ type: 'lparen', value: ch });
      i++;
      continue;
    }
    if (ch === ')' || ch === ']') {
      tokens.push({ type: 'rparen', value: ch });
      i++;
      continue;
    }
    if (ch === '^') {
      tokens.push({ type: 'caret', value: '^' });
      i++;
      continue;
    }
    if (ch === '_') {
      tokens.push({ type: 'under', value: '_' });
      i++;
      continue;
    }
    if (/[0-9]/.test(ch)) {
      let j = i;
      while (j < src.length && /[0-9.]/.test(src[j])) j++;
      tokens.push({ type: 'num', value: src.slice(i, j) });
      i = j;
      continue;
    }
    if (/[A-Za-z]/.test(ch)) {
      let j = i;
      while (j < src.length && /[A-Za-z]/.test(src[j])) j++;
      tokens.push({ type: 'word', value: src.slice(i, j) });
      i = j;
      continue;
    }
    tokens.push({ type: 'sym', value: ch });
    i++;
  }
  tokens.push({ type: 'eof', value: '' });
  return tokens;
}

export function parseMathExpression(input: string): MathNode {
  const tokens = tokenize(input);
  let pos = 0;

  const peek = () => tokens[pos] || { type: 'eof', value: '' };
  const consume = () => tokens[pos++] || { type: 'eof', value: '' };

  function parseRow(stopTypes: Token['type'][]): MathNode {
    const items: MathNode[] = [];
    while (peek().type !== 'eof' && !stopTypes.includes(peek().type)) {
      const atom = parseScripted();
      if (atom) items.push(atom);
      else break;
    }
    if (items.length === 1) return items[0];
    return { kind: 'row', items };
  }

  function parseGroupOrAtom(): MathNode {
    if (peek().type === 'lbrace') {
      consume();
      const inner = parseRow(['rbrace']);
      if (peek().type === 'rbrace') consume();
      return inner;
    }
    return parseAtom() || { kind: 'text', value: '' };
  }

  function parseScripted(): MathNode | null {
    const base = parseAtom();
    if (!base) return null;

    let sub: MathNode | null = null;
    let sup: MathNode | null = null;
    while (peek().type === 'under' || peek().type === 'caret') {
      const t = consume();
      if (t.type === 'under') {
        sub = parseGroupOrAtom();
      } else {
        sup = parseGroupOrAtom();
      }
    }

    if (sub && sup) return { kind: 'subsup', base, sub, sup };
    if (sub) return { kind: 'sub', base, sub };
    if (sup) return { kind: 'sup', base, exp: sup };
    return base;
  }

  function parseAtom(): MathNode | null {
    const t = peek();
    if (t.type === 'eof' || t.type === 'rbrace' || t.type === 'rparen' || t.type === 'hash' || t.type === 'dhash') {
      return null;
    }
    if (t.type === 'lbrace') {
      consume();
      const inner = parseRow(['rbrace']);
      if (peek().type === 'rbrace') consume();
      return inner;
    }
    if (t.type === 'lparen') {
      const open = consume().value;
      const body = parseRow(['rparen']);
      const close = peek().type === 'rparen' ? consume().value : open === '[' ? ']' : ')';
      return { kind: 'paren', open, close, body };
    }
    if (t.type === 'num') {
      consume();
      return { kind: 'num', value: t.value };
    }
    if (t.type === 'sym') {
      consume();
      const opVal = t.value === '-' ? '−' : t.value;
      return { kind: 'op', value: opVal };
    }
    if (t.type === 'word') {
      consume();
      const w = t.value;
      if (w === 'frac' || w === 'over') {
        const num = parseGroupOrAtom();
        const den = parseGroupOrAtom();
        return { kind: 'frac', num, den };
      }
      if (w === 'sqrt') {
        const body = parseGroupOrAtom();
        return { kind: 'sqrt', body };
      }
      if (w === 'matrix') {
        if (peek().type === 'lbrace') consume();
        const rows: MathNode[][] = [];
        let currentRow: MathNode[] = [];
        while (peek().type !== 'eof' && peek().type !== 'rbrace') {
          currentRow.push(parseRow(['hash', 'dhash', 'rbrace']));
          if (peek().type === 'hash') {
            consume();
          } else if (peek().type === 'dhash') {
            consume();
            rows.push(currentRow);
            currentRow = [];
          } else {
            break;
          }
        }
        if (currentRow.length > 0) rows.push(currentRow);
        if (peek().type === 'rbrace') consume();
        return { kind: 'matrix', rows };
      }
      if (SYMBOL_MAP[w]) {
        const sym = SYMBOL_MAP[w];
        return { kind: sym.kind, value: sym.value };
      }
      // Single-letter or multi-letter variable tokens
      if (w.length > 1 && /^[a-z]+$/i.test(w)) {
        const parts: MathNode[] = w.split('').map((ch) => ({ kind: 'ident', value: ch }));
        return { kind: 'row', items: parts };
      }
      return { kind: 'ident', value: w };
    }
    consume();
    return null;
  }

  return parseRow([]);
}

function escXml(s: string): string {
  return s
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;');
}

export function mathNodeToXml(node: MathNode): string {
  switch (node.kind) {
    case 'row':
      return `<mrow>${node.items.map(mathNodeToXml).join('')}</mrow>`;
    case 'ident':
      return `<mi>${escXml(node.value)}</mi>`;
    case 'num':
      return `<mn>${escXml(node.value)}</mn>`;
    case 'op':
      return `<mo>${escXml(node.value)}</mo>`;
    case 'text':
      return `<mtext>${escXml(node.value)}</mtext>`;
    case 'frac':
      return `<mfrac>${mathNodeToXml(node.num)}${mathNodeToXml(node.den)}</mfrac>`;
    case 'sqrt':
      return `<msqrt>${mathNodeToXml(node.body)}</msqrt>`;
    case 'sup':
      return `<msup>${mathNodeToXml(node.base)}${mathNodeToXml(node.exp)}</msup>`;
    case 'sub':
      return `<msub>${mathNodeToXml(node.base)}${mathNodeToXml(node.sub)}</msub>`;
    case 'subsup':
      return `<msubsup>${mathNodeToXml(node.base)}${mathNodeToXml(node.sub)}${mathNodeToXml(node.sup)}</msubsup>`;
    case 'paren':
      return `<mrow><mo>${escXml(node.open)}</mo>${mathNodeToXml(node.body)}<mo>${escXml(node.close)}</mo></mrow>`;
    case 'matrix': {
      const mtr = node.rows
        .map((r) => `<mtr>${r.map((c) => `<mtd>${mathNodeToXml(c)}</mtd>`).join('')}</mtr>`)
        .join('');
      return `<mrow><mo>[</mo><mtable>${mtr}</mtable><mo>]</mo></mrow>`;
    }
  }
}

export function buildMathMlDocument(expression: string): string {
  const ast = parseMathExpression(expression);
  return `<?xml version="1.0" encoding="UTF-8"?>
<math xmlns="http://www.w3.org/1998/Math/MathML" display="block">
  <semantics>
    ${mathNodeToXml(ast)}
    <annotation encoding="StarMath 5.0">${escXml(expression)}</annotation>
  </semantics>
</math>`;
}
