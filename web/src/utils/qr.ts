// 猿视频纯 TypeScript ISO/IEC 18004 二维码 SVG 生成器（零第三方依赖、不请求任何外部接口）
// 支持 UTF-8 字节模式、ECC Level M（15% 容错）、自动选版（Version 1~15）与 8 掩码最优评估。

// GF(256) 指数与对数查表（本原多项式 0x11D）
const GF_EXP = new Uint8Array(512);
const GF_LOG = new Uint8Array(256);

(() => {
  let x = 1;
  for (let i = 0; i < 255; i += 1) {
    GF_EXP[i] = x;
    GF_LOG[x] = i;
    x <<= 1;
    if (x & 0x100) x ^= 0x11d;
  }
  for (let i = 255; i < 512; i += 1) {
    GF_EXP[i] = GF_EXP[i - 255];
  }
})();

function gfMul(a: number, b: number): number {
  if (a === 0 || b === 0) return 0;
  return GF_EXP[GF_LOG[a] + GF_LOG[b]];
}

// Level M（容错率约 15%）Version 1~15 参数表：[每块EC字节, 组1块数, 组1数据字节, 组2块数, 组2数据字节]
const LEVEL_M_TABLE: ReadonlyArray<readonly [number, number, number, number, number]> = [
  [0, 0, 0, 0, 0], // 占位（版本从 1 开始）
  [10, 1, 16, 0, 0],
  [16, 1, 28, 0, 0],
  [26, 1, 44, 0, 0],
  [18, 2, 32, 0, 0],
  [24, 2, 43, 0, 0],
  [16, 4, 27, 0, 0],
  [18, 4, 31, 0, 0],
  [22, 2, 38, 2, 39],
  [22, 3, 36, 2, 37],
  [26, 4, 43, 1, 44],
  [30, 1, 50, 4, 51],
  [22, 6, 36, 2, 37],
  [22, 8, 37, 1, 38],
  [24, 4, 40, 5, 41],
  [24, 5, 41, 5, 42],
];

// 各版本对齐图形中心坐标表
const ALIGNMENT_POSITIONS: ReadonlyArray<readonly number[]> = [
  [],
  [],
  [6, 18],
  [6, 22],
  [6, 26],
  [6, 30],
  [6, 34],
  [6, 22, 38],
  [6, 24, 42],
  [6, 26, 46],
  [6, 28, 50],
  [6, 30, 54],
  [6, 32, 58],
  [6, 34, 62],
  [6, 26, 46, 66],
  [6, 26, 48, 70],
];

/**
 * 构造 Reed-Solomon 生成多项式
 */
function buildRsGenerator(ecCount: number): Uint8Array {
  let poly = new Uint8Array([1]);
  for (let i = 0; i < ecCount; i += 1) {
    const next = new Uint8Array(poly.length + 1);
    const root = GF_EXP[i];
    for (let j = 0; j < poly.length; j += 1) {
      next[j] ^= poly[j];
      next[j + 1] ^= gfMul(poly[j], root);
    }
    poly = next;
  }
  return poly;
}

/**
 * 计算单个数据块的 RS 纠错码字
 */
function computeRsRemainder(data: Uint8Array, ecCount: number): Uint8Array {
  const gen = buildRsGenerator(ecCount);
  const res = new Uint8Array(data.length + ecCount);
  res.set(data, 0);
  for (let i = 0; i < data.length; i += 1) {
    const coef = res[i];
    if (coef !== 0) {
      for (let j = 0; j < gen.length; j += 1) {
        res[i + j] ^= gfMul(gen[j], coef);
      }
    }
  }
  return res.slice(data.length);
}

/**
 * 位流写入辅助器
 */
class BitBuffer {
  private readonly bits: number[] = [];

  push(val: number, len: number): void {
    for (let i = len - 1; i >= 0; i -= 1) {
      this.bits.push((val >>> i) & 1);
    }
  }

  get length(): number {
    return this.bits.length;
  }

  toBytes(): Uint8Array {
    const len = Math.ceil(this.bits.length / 8);
    const out = new Uint8Array(len);
    for (let i = 0; i < this.bits.length; i += 1) {
      if (this.bits[i]) {
        out[i >> 3] |= 0x80 >>> (i & 7);
      }
    }
    return out;
  }
}

/**
 * 计算 BCH(15,5) 格式化信息（含 0x5412 异或掩码）
 */
function computeFormatBits(mask: number): number {
  // Level M 标识位固定为 0b00
  const data = mask & 0x07;
  let rem = data << 10;
  for (let i = 4; i >= 0; i -= 1) {
    if ((rem >>> (i + 10)) & 1) {
      rem ^= 0x537 << i;
    }
  }
  return ((data << 10) | rem) ^ 0x5412;
}

/**
 * 计算 BCH(18,6) 版本信息（Version >= 7 使用）
 */
function computeVersionBits(version: number): number {
  let rem = version << 12;
  for (let i = 5; i >= 0; i -= 1) {
    if ((rem >>> (i + 12)) & 1) {
      rem ^= 0x1f25 << i;
    }
  }
  return (version << 12) | rem;
}

/**
 * 评估掩码后的 4 项惩罚得分（ISO/IEC 18004）
 */
function evaluatePenalty(matrix: Uint8Array[], size: number): number {
  let penalty = 0;

  // N1：同行或同列连续 5 个及以上同色模块
  for (let r = 0; r < size; r += 1) {
    let runColor = matrix[r][0];
    let runLen = 1;
    for (let c = 1; c < size; c += 1) {
      if (matrix[r][c] === runColor) {
        runLen += 1;
      } else {
        if (runLen >= 5) penalty += 3 + (runLen - 5);
        runColor = matrix[r][c];
        runLen = 1;
      }
    }
    if (runLen >= 5) penalty += 3 + (runLen - 5);
  }
  for (let c = 0; c < size; c += 1) {
    let runColor = matrix[0][c];
    let runLen = 1;
    for (let r = 1; r < size; r += 1) {
      if (matrix[r][c] === runColor) {
        runLen += 1;
      } else {
        if (runLen >= 5) penalty += 3 + (runLen - 5);
        runColor = matrix[r][c];
        runLen = 1;
      }
    }
    if (runLen >= 5) penalty += 3 + (runLen - 5);
  }

  // N2：2x2 同色方块
  for (let r = 0; r < size - 1; r += 1) {
    for (let c = 0; c < size - 1; c += 1) {
      const v = matrix[r][c];
      if (v === matrix[r][c + 1] && v === matrix[r + 1][c] && v === matrix[r + 1][c + 1]) {
        penalty += 3;
      }
    }
  }

  // N3：寻找 1:1:3:1:1 探测伪图形特征
  const matchFinderLike = (arr: number[], start: number): boolean => {
    const p1 = [0, 0, 0, 0, 1, 0, 1, 1, 1, 0, 1];
    const p2 = [1, 0, 1, 1, 1, 0, 1, 0, 0, 0, 0];
    let ok1 = true;
    let ok2 = true;
    for (let i = 0; i < 11; i += 1) {
      if (arr[start + i] !== p1[i]) ok1 = false;
      if (arr[start + i] !== p2[i]) ok2 = false;
    }
    return ok1 || ok2;
  };
  const rowBuf = new Array<number>(size);
  const colBuf = new Array<number>(size);
  for (let i = 0; i < size; i += 1) {
    for (let j = 0; j < size; j += 1) {
      rowBuf[j] = matrix[i][j];
      colBuf[j] = matrix[j][i];
    }
    for (let k = 0; k <= size - 11; k += 1) {
      if (matchFinderLike(rowBuf, k)) penalty += 40;
      if (matchFinderLike(colBuf, k)) penalty += 40;
    }
  }

  // N4：深色模块占比偏离 50% 的程度
  let darkCount = 0;
  for (let r = 0; r < size; r += 1) {
    for (let c = 0; c < size; c += 1) {
      if (matrix[r][c] === 1) darkCount += 1;
    }
  }
  const percent = (darkCount * 100) / (size * size);
  const k = Math.floor(Math.abs(percent - 50) / 5);
  penalty += k * 10;

  return penalty;
}

/**
 * 将文本编码为二维码矩阵（0 为浅色，1 为深色）
 */
export function encodeQrMatrix(text: string): Uint8Array[] {
  const utf8 = new TextEncoder().encode(text);

  // 1. 选择能容纳字节流的最小版本（Level M）
  let version = 0;
  for (let v = 1; v < LEVEL_M_TABLE.length; v += 1) {
    const [, g1, d1, g2, d2] = LEVEL_M_TABLE[v];
    const totalDataBytes = g1 * d1 + g2 * d2;
    const headerBits = 4 + (v < 10 ? 8 : 16);
    if (headerBits + utf8.length * 8 <= totalDataBytes * 8) {
      version = v;
      break;
    }
  }
  if (version === 0) {
    throw new Error('二维码内容过长，超出当前版本容量上限（约 412 字节）');
  }

  const [ecPerBlock, g1, d1, g2, d2] = LEVEL_M_TABLE[version];
  const totalDataBytes = g1 * d1 + g2 * d2;

  // 2. 构造字节模式位流并填充终止符与交替填充字节
  const buf = new BitBuffer();
  buf.push(0b0100, 4); // Byte 模式指示
  buf.push(utf8.length, version < 10 ? 8 : 16);
  for (const b of utf8) {
    buf.push(b, 8);
  }
  const maxBits = totalDataBytes * 8;
  const termLen = Math.min(4, maxBits - buf.length);
  if (termLen > 0) buf.push(0, termLen);
  while (buf.length % 8 !== 0) buf.push(0, 1);

  const dataBytes = new Uint8Array(totalDataBytes);
  dataBytes.set(buf.toBytes(), 0);
  let padIdx = Math.ceil(buf.length / 8);
  let padToggle = 0;
  while (padIdx < totalDataBytes) {
    dataBytes[padIdx] = padToggle === 0 ? 0xec : 0x11;
    padIdx += 1;
    padToggle ^= 1;
  }

  // 3. 分块计算 Reed-Solomon 纠错码并按列交织
  const dataBlocks: Uint8Array[] = [];
  const ecBlocks: Uint8Array[] = [];
  let offset = 0;
  for (let i = 0; i < g1; i += 1) {
    const blk = dataBytes.slice(offset, offset + d1);
    dataBlocks.push(blk);
    ecBlocks.push(computeRsRemainder(blk, ecPerBlock));
    offset += d1;
  }
  for (let i = 0; i < g2; i += 1) {
    const blk = dataBytes.slice(offset, offset + d2);
    dataBlocks.push(blk);
    ecBlocks.push(computeRsRemainder(blk, ecPerBlock));
    offset += d2;
  }

  const streamBits: number[] = [];
  const maxDataLen = Math.max(d1, d2);
  for (let col = 0; col < maxDataLen; col += 1) {
    for (const blk of dataBlocks) {
      if (col < blk.length) {
        for (let b = 7; b >= 0; b -= 1) {
          streamBits.push((blk[col] >>> b) & 1);
        }
      }
    }
  }
  for (let col = 0; col < ecPerBlock; col += 1) {
    for (const blk of ecBlocks) {
      for (let b = 7; b >= 0; b -= 1) {
        streamBits.push((blk[col] >>> b) & 1);
      }
    }
  }

  // 4. 绘制功能图形（定位符、分割线、定位时序线、对齐图案、版本区）
  const size = version * 4 + 17;
  const baseMatrix = Array.from({ length: size }, () => new Uint8Array(size));
  const isFunc = Array.from({ length: size }, () => new Uint8Array(size));

  const setFunc = (r: number, c: number, dark: number) => {
    if (r >= 0 && r < size && c >= 0 && c < size) {
      baseMatrix[r][c] = dark;
      isFunc[r][c] = 1;
    }
  };

  const drawFinder = (top: number, left: number) => {
    for (let dr = -1; dr <= 7; dr += 1) {
      for (let dc = -1; dc <= 7; dc += 1) {
        const r = top + dr;
        const c = left + dc;
        if (r < 0 || r >= size || c < 0 || c >= size) continue;
        const inOuter = dr === 0 || dr === 6 || dc === 0 || dc === 6;
        const inInner = dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4;
        const inside = dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6;
        setFunc(r, c, inside && (inOuter || inInner) ? 1 : 0);
      }
    }
  };

  drawFinder(0, 0);
  drawFinder(0, size - 7);
  drawFinder(size - 7, 0);

  // 时序线与暗模块
  for (let i = 8; i < size - 8; i += 1) {
    setFunc(6, i, i % 2 === 0 ? 1 : 0);
    setFunc(i, 6, i % 2 === 0 ? 1 : 0);
  }
  setFunc(version * 4 + 9, 8, 1);

  // 对齐图形（仅跳过与三个角定位符重叠的位置，允许覆盖第 6 行/列时序线）
  const alignCoords = ALIGNMENT_POSITIONS[version];
  for (const ar of alignCoords) {
    for (const ac of alignCoords) {
      const overlapsFinder =
        (ar <= 8 && ac <= 8) || (ar <= 8 && ac >= size - 9) || (ar >= size - 9 && ac <= 8);
      if (overlapsFinder) continue;
      for (let dr = -2; dr <= 2; dr += 1) {
        for (let dc = -2; dc <= 2; dc += 1) {
          const dark =
            Math.abs(dr) === 2 || Math.abs(dc) === 2 || (dr === 0 && dc === 0) ? 1 : 0;
          setFunc(ar + dr, ac + dc, dark);
        }
      }
    }
  }

  // 预留格式信息区域（设为功能区，稍后随掩码写入）
  for (let i = 0; i <= 8; i += 1) {
    if (i !== 6) {
      isFunc[8][i] = 1;
      isFunc[i][8] = 1;
    }
  }
  for (let i = size - 8; i < size; i += 1) {
    isFunc[8][i] = 1;
    if (i > size - 8) {
      isFunc[i][8] = 1;
    }
  }

  // Version >= 7 时写入 18 位版本信息
  if (version >= 7) {
    const vBits = computeVersionBits(version);
    for (let i = 0; i < 18; i += 1) {
      const bit = (vBits >>> i) & 1;
      const a = Math.floor(i / 3);
      const b = size - 11 + (i % 3);
      setFunc(a, b, bit);
      setFunc(b, a, bit);
    }
  }

  // 5. Z 字形填充数据位
  let bitPtr = 0;
  let upward = true;
  for (let rightCol = size - 1; rightCol >= 1; rightCol -= 2) {
    if (rightCol === 6) rightCol -= 1; // 跳过第 6 列时序线
    for (let step = 0; step < size; step += 1) {
      const r = upward ? size - 1 - step : step;
      for (let offsetCol = 0; offsetCol < 2; offsetCol += 1) {
        const c = rightCol - offsetCol;
        if (!isFunc[r][c]) {
          baseMatrix[r][c] = bitPtr < streamBits.length ? streamBits[bitPtr] : 0;
          bitPtr += 1;
        }
      }
    }
    upward = !upward;
  }

  // 6. 评估 8 种掩码并挑选惩罚最低的最终矩阵
  const maskFns: Array<(r: number, c: number) => boolean> = [
    (r, c) => (r + c) % 2 === 0,
    (r) => r % 2 === 0,
    (_r, c) => c % 3 === 0,
    (r, c) => (r + c) % 3 === 0,
    (r, c) => (Math.floor(r / 2) + Math.floor(c / 3)) % 2 === 0,
    (r, c) => ((r * c) % 2) + ((r * c) % 3) === 0,
    (r, c) => (((r * c) % 2) + ((r * c) % 3)) % 2 === 0,
    (r, c) => (((r + c) % 2) + ((r * c) % 3)) % 2 === 0,
  ];

  let bestScore = Infinity;
  let bestMatrix = baseMatrix;

  for (let m = 0; m < 8; m += 1) {
    const candidate = baseMatrix.map((row, r) => {
      const copy = new Uint8Array(row);
      for (let c = 0; c < size; c += 1) {
        if (!isFunc[r][c] && maskFns[m](r, c)) {
          copy[c] ^= 1;
        }
      }
      return copy;
    });

    // 写入 15 位格式信息（ISO 18004：bit 14 为最高位，从 (8,0)/(size-1,8) 开始排布至 bit 0）
    const fmt = computeFormatBits(m);
    for (let i = 0; i <= 5; i += 1) candidate[8][i] = (fmt >>> (14 - i)) & 1;
    candidate[8][7] = (fmt >>> 8) & 1;
    candidate[8][8] = (fmt >>> 7) & 1;
    candidate[7][8] = (fmt >>> 6) & 1;
    for (let i = 9; i < 15; i += 1) candidate[14 - i][8] = (fmt >>> (14 - i)) & 1;

    for (let i = 0; i < 7; i += 1) candidate[size - 1 - i][8] = (fmt >>> (14 - i)) & 1;
    for (let i = 7; i < 15; i += 1) candidate[8][size - 15 + i] = (fmt >>> (14 - i)) & 1;

    const score = evaluatePenalty(candidate, size);
    if (score < bestScore) {
      bestScore = score;
      bestMatrix = candidate;
    }
  }

  return bestMatrix;
}

/**
 * 将二维码矩阵渲染为清晰无锯齿的内联 SVG 字符串（含标准 4 模块静默区白边）
 */
export function renderQrSvg(text: string, sizePx = 220): string {
  const matrix = encodeQrMatrix(text);
  const n = matrix.length;
  const quiet = 4;
  const total = n + quiet * 2;
  const rects: string[] = [];

  for (let r = 0; r < n; r += 1) {
    for (let c = 0; c < n; c += 1) {
      if (matrix[r][c] === 1) {
        rects.push(`<rect x="${c + quiet}" y="${r + quiet}" width="1" height="1"/>`);
      }
    }
  }

  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 ${total} ${total}" width="${sizePx}" height="${sizePx}" shape-rendering="crispEdges" role="img" aria-label="导入二维码"><rect width="${total}" height="${total}" fill="#FFFFFF"/><g fill="#111827">${rects.join('')}</g></svg>`;
}
