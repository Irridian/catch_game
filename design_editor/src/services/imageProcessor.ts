import { SlicedTile } from '../types';

export interface GridSliceOptions {
  marginTopPercent?: number;
  marginBottomPercent?: number;
  marginLeftPercent?: number;
  marginRightPercent?: number;
  rowGapPercent?: number;
  colGapPercent?: number;
  autoTrim?: boolean;          // Auto-trim white/background borders from extracted tiles
  removeBackground?: boolean;  // Make outer white background transparent
  useSmartDetection?: boolean; // Use Computer Vision contour box detection
}

export interface BoundingBox {
  minX: number;
  minY: number;
  maxX: number;
  maxY: number;
  w: number;
  h: number;
}

export class ImageProcessor {
  /**
   * Slices a grid image with independent margins, gaps, auto-trim, and background transparency.
   */
  static sliceGridImage(
    imgElement: HTMLImageElement,
    rows: number = 5,
    cols: number = 5,
    options: GridSliceOptions = {}
  ): Promise<SlicedTile[]> {
    if (options.useSmartDetection) {
      return ImageProcessor.detectAndSliceObjectBoxes(imgElement, !!options.removeBackground);
    }

    return new Promise((resolve) => {
      const tiles: SlicedTile[] = [];
      const canvas = document.createElement('canvas');
      const ctx = canvas.getContext('2d');

      if (!ctx) {
        resolve([]);
        return;
      }

      const imgW = imgElement.naturalWidth;
      const imgH = imgElement.naturalHeight;

      const marginTop = ((options.marginTopPercent ?? 5.5) / 100) * imgH;
      const marginBottom = ((options.marginBottomPercent ?? 5.5) / 100) * imgH;
      const marginLeft = ((options.marginLeftPercent ?? 5.5) / 100) * imgW;
      const marginRight = ((options.marginRightPercent ?? 5.5) / 100) * imgW;

      const availableW = Math.max(1, imgW - marginLeft - marginRight);
      const availableH = Math.max(1, imgH - marginTop - marginBottom);

      const colGapPct = (options.colGapPercent ?? 1.5) / 100;
      const rowGapPct = (options.rowGapPercent ?? 1.5) / 100;

      const totalGapW = availableW * colGapPct * (cols - 1);
      const totalGapH = availableH * rowGapPct * (rows - 1);

      const tileW = Math.max(1, (availableW - totalGapW) / cols);
      const tileH = Math.max(1, (availableH - totalGapH) / rows);

      const gapW = cols > 1 ? availableW * colGapPct : 0;
      const gapH = rows > 1 ? availableH * rowGapPct : 0;

      canvas.width = Math.floor(tileW);
      canvas.height = Math.floor(tileH);

      let index = 0;
      for (let r = 0; r < rows; r++) {
        for (let c = 0; c < cols; c++) {
          const srcX = Math.floor(marginLeft + c * (tileW + gapW));
          const srcY = Math.floor(marginTop + r * (tileH + gapH));

          ctx.clearRect(0, 0, canvas.width, canvas.height);
          ctx.drawImage(
            imgElement,
            srcX,
            srcY,
            Math.floor(tileW),
            Math.floor(tileH),
            0,
            0,
            canvas.width,
            canvas.height
          );

          let finalDataUrl = '';

          if (options.autoTrim || options.removeBackground) {
            finalDataUrl = ImageProcessor.processTileCanvas(
              canvas,
              !!options.autoTrim,
              !!options.removeBackground
            );
          } else {
            finalDataUrl = canvas.toDataURL('image/png');
          }

          tiles.push({
            id: `tile-${r}-${c}-${index++}`,
            dataUrl: finalDataUrl,
            row: r,
            col: c,
          });
        }
      }

      resolve(tiles);
    });
  }

  /**
   * Computer Vision Smart Object Detector:
   * Finds every distinct container box (dark rounded square) on the canvas
   * using 2D connected component analysis, regardless of grid geometry or gaps.
   */
  static detectAndSliceObjectBoxes(
    imgElement: HTMLImageElement,
    removeBg: boolean = false
  ): Promise<SlicedTile[]> {
    return new Promise((resolve) => {
      const w = imgElement.naturalWidth;
      const h = imgElement.naturalHeight;

      const canvas = document.createElement('canvas');
      canvas.width = w;
      canvas.height = h;
      const ctx = canvas.getContext('2d');

      if (!ctx) {
        resolve([]);
        return;
      }

      ctx.drawImage(imgElement, 0, 0);
      const imgData = ctx.getImageData(0, 0, w, h);
      const data = imgData.data;

      // Detect background color by sampling 4 corners
      const sample = (x: number, y: number) => {
        const idx = (y * w + x) * 4;
        return [data[idx], data[idx + 1], data[idx + 2]];
      };

      const c1 = sample(2, 2);
      const c2 = sample(w - 3, 2);
      const c3 = sample(2, h - 3);
      const c4 = sample(w - 3, h - 3);

      const bgR = (c1[0] + c2[0] + c3[0] + c4[0]) / 4;
      const bgG = (c1[1] + c2[1] + c3[1] + c4[1]) / 4;
      const bgB = (c1[2] + c2[2] + c3[2] + c4[2]) / 4;

      const isContent = (x: number, y: number) => {
        const i = (y * w + x) * 4;
        const diff =
          Math.abs(data[i] - bgR) +
          Math.abs(data[i + 1] - bgG) +
          Math.abs(data[i + 2] - bgB);
        return diff > 24;
      };

      const scale = 2; // 2x downsample for high-speed clustering
      const sw = Math.floor(w / scale);
      const sh = Math.floor(h / scale);
      const visited = new Uint8Array(sw * sh);

      const rawBoxes: BoundingBox[] = [];

      for (let sy = 0; sy < sh; sy++) {
        for (let sx = 0; sx < sw; sx++) {
          const idx = sy * sw + sx;
          if (visited[idx]) continue;
          visited[idx] = 1;

          const origX = sx * scale;
          const origY = sy * scale;

          if (!isContent(origX, origY)) continue;

          let minX = origX;
          let maxX = origX;
          let minY = origY;
          let maxY = origY;

          const queue: number[] = [sx, sy];
          let qHead = 0;

          while (qHead < queue.length) {
            const cx = queue[qHead++];
            const cy = queue[qHead++];

            const px = cx * scale;
            const py = cy * scale;

            if (px < minX) minX = px;
            if (px > maxX) maxX = px;
            if (py < minY) minY = py;
            if (py > maxY) maxY = py;

            const neighbors = [
              [cx + 1, cy],
              [cx - 1, cy],
              [cx, cy + 1],
              [cx, cy - 1],
            ];

            for (const [nx, ny] of neighbors) {
              if (nx >= 0 && nx < sw && ny >= 0 && ny < sh) {
                const nIdx = ny * sw + nx;
                if (!visited[nIdx]) {
                  visited[nIdx] = 1;
                  if (isContent(nx * scale, ny * scale)) {
                    queue.push(nx, ny);
                  }
                }
              }
            }
          }

          const boxW = maxX - minX + 1;
          const boxH = maxY - minY + 1;

          if (boxW > w * 0.06 && boxH > h * 0.06 && boxW < w * 0.9 && boxH < h * 0.9) {
            rawBoxes.push({ minX, minY, maxX, maxY, w: boxW, h: boxH });
          }
        }
      }

      // Merge overlapping bounding boxes
      const mergedBoxes: BoundingBox[] = [];
      for (const b of rawBoxes) {
        let merged = false;
        for (const m of mergedBoxes) {
          if (
            b.minX <= m.maxX + 12 &&
            b.maxX >= m.minX - 12 &&
            b.minY <= m.maxY + 12 &&
            b.maxY >= m.minY - 12
          ) {
            m.minX = Math.min(m.minX, b.minX);
            m.minY = Math.min(m.minY, b.minY);
            m.maxX = Math.max(m.maxX, b.maxX);
            m.maxY = Math.max(m.maxY, b.maxY);
            m.w = m.maxX - m.minX + 1;
            m.h = m.maxY - m.minY + 1;
            merged = true;
            break;
          }
        }
        if (!merged) {
          mergedBoxes.push({ ...b });
        }
      }

      // Sort boxes top-to-bottom, left-to-right into grid reading order
      mergedBoxes.sort((a, b) => {
        const rowDiff = Math.floor(a.minY / (h * 0.12)) - Math.floor(b.minY / (h * 0.12));
        if (rowDiff !== 0) return rowDiff;
        return a.minX - b.minX;
      });

      const tiles: SlicedTile[] = [];
      let index = 0;

      for (const box of mergedBoxes) {
        const tileCanvas = document.createElement('canvas');
        tileCanvas.width = box.w;
        tileCanvas.height = box.h;
        const tileCtx = tileCanvas.getContext('2d');

        if (tileCtx) {
          tileCtx.drawImage(
            canvas,
            box.minX,
            box.minY,
            box.w,
            box.h,
            0,
            0,
            box.w,
            box.h
          );

          let dataUrl = '';
          if (removeBg) {
            dataUrl = ImageProcessor.processTileCanvas(tileCanvas, false, true);
          } else {
            dataUrl = tileCanvas.toDataURL('image/png');
          }

          tiles.push({
            id: `smart-tile-${index++}`,
            dataUrl,
            row: Math.floor(index / 4),
            col: index % 4,
          });
        }
      }

      // If smart detection found boxes, return them! Otherwise fallback to normal slice.
      if (tiles.length > 0) {
        resolve(tiles);
      } else {
        // Fallback to standard slice if no distinct contours detected
        ImageProcessor.sliceGridImage(imgElement, 4, 4, { removeBackground: removeBg }).then(resolve);
      }
    });
  }

  /**
   * Trims white/background borders from a tile canvas and/or removes background color.
   */
  /**
   * Trims white/background borders from a tile canvas and/or removes background color
   * using Outer Flood Fill (protecting internal white pixels inside the icon art).
   */
  public static processTileCanvas(
    tileCanvas: HTMLCanvasElement,
    autoTrim: boolean,
    removeBg: boolean
  ): string {
    const ctx = tileCanvas.getContext('2d');
    if (!ctx) return tileCanvas.toDataURL('image/png');

    const w = tileCanvas.width;
    const h = tileCanvas.height;
    const imgData = ctx.getImageData(0, 0, w, h);
    const data = imgData.data;

    // Background color sampled from outer corner
    const bgR = data[0];
    const bgG = data[1];
    const bgB = data[2];

    const isBgColor = (x: number, y: number) => {
      const idx = (y * w + x) * 4;
      const r = data[idx];
      const g = data[idx + 1];
      const b = data[idx + 2];
      const diff = Math.abs(r - bgR) + Math.abs(g - bgG) + Math.abs(b - bgB);
      return diff < 42; // Color tolerance for background
    };

    // Flood Fill queue starting strictly from the outer 4 borders
    const isBgPixel = new Uint8Array(w * h);
    const queue: number[] = [];

    // Add top & bottom border pixels
    for (let x = 0; x < w; x++) {
      if (isBgColor(x, 0)) {
        const idx = x;
        isBgPixel[idx] = 1;
        queue.push(x, 0);
      }
      if (isBgColor(x, h - 1)) {
        const idx = (h - 1) * w + x;
        isBgPixel[idx] = 1;
        queue.push(x, h - 1);
      }
    }

    // Add left & right border pixels
    for (let y = 0; y < h; y++) {
      if (isBgColor(0, y)) {
        const idx = y * w;
        if (!isBgPixel[idx]) {
          isBgPixel[idx] = 1;
          queue.push(0, y);
        }
      }
      if (isBgColor(w - 1, y)) {
        const idx = y * w + (w - 1);
        if (!isBgPixel[idx]) {
          isBgPixel[idx] = 1;
          queue.push(w - 1, y);
        }
      }
    }

    // Run 4-directional Flood Fill from borders
    let qHead = 0;
    while (qHead < queue.length) {
      const cx = queue[qHead++];
      const cy = queue[qHead++];

      const neighbors = [
        [cx + 1, cy],
        [cx - 1, cy],
        [cx, cy + 1],
        [cx, cy - 1],
      ];

      for (const [nx, ny] of neighbors) {
        if (nx >= 0 && nx < w && ny >= 0 && ny < h) {
          const nIdx = ny * w + nx;
          if (!isBgPixel[nIdx] && isBgColor(nx, ny)) {
            isBgPixel[nIdx] = 1;
            queue.push(nx, ny);
          }
        }
      }
    }

    // Find bounding box of content (pixels NOT in outer background)
    let minX = w;
    let maxX = 0;
    let minY = h;
    let maxY = 0;

    for (let y = 0; y < h; y++) {
      for (let x = 0; x < w; x++) {
        const idx = y * w + x;
        const pixelIdx = idx * 4;

        if (isBgPixel[idx]) {
          if (removeBg) {
            // Erode alpha ONLY for outer background pixels
            data[pixelIdx + 3] = 0;
          }
        } else {
          // Internal content pixel (protected!)
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
    }

    if (removeBg) {
      ctx.putImageData(imgData, 0, 0);
    }

    if (autoTrim && minX < maxX && minY < maxY) {
      const cropW = maxX - minX + 1;
      const cropH = maxY - minY + 1;
      const trimCanvas = document.createElement('canvas');
      trimCanvas.width = cropW;
      trimCanvas.height = cropH;
      const trimCtx = trimCanvas.getContext('2d');

      if (trimCtx) {
        trimCtx.drawImage(tileCanvas, minX, minY, cropW, cropH, 0, 0, cropW, cropH);
        return trimCanvas.toDataURL('image/png');
      }
    }

    return tileCanvas.toDataURL('image/png');
  }

  /**
   * Auto-detects grid container bounds by analyzing background color contrast.
   */
  static autoDetectMargins(imgElement: HTMLImageElement): Promise<{
    marginTop: number;
    marginBottom: number;
    marginLeft: number;
    marginRight: number;
  }> {
    return new Promise((resolve) => {
      const canvas = document.createElement('canvas');
      const ctx = canvas.getContext('2d');
      if (!ctx) {
        resolve({ marginTop: 5.5, marginBottom: 5.5, marginLeft: 5.5, marginRight: 5.5 });
        return;
      }

      const w = imgElement.naturalWidth;
      const h = imgElement.naturalHeight;

      canvas.width = w;
      canvas.height = h;
      ctx.drawImage(imgElement, 0, 0);

      const imgData = ctx.getImageData(0, 0, w, h);
      const data = imgData.data;

      const getPixel = (x: number, y: number) => {
        const i = (y * w + x) * 4;
        return [data[i], data[i + 1], data[i + 2]];
      };

      const c1 = getPixel(2, 2);
      const c2 = getPixel(w - 3, 2);
      const c3 = getPixel(2, h - 3);
      const c4 = getPixel(w - 3, h - 3);

      const bgR = (c1[0] + c2[0] + c3[0] + c4[0]) / 4;
      const bgG = (c1[1] + c2[1] + c3[1] + c4[1]) / 4;
      const bgB = (c1[2] + c2[2] + c3[2] + c4[2]) / 4;

      const isContentPixel = (x: number, y: number) => {
        const i = (y * w + x) * 4;
        const diff =
          Math.abs(data[i] - bgR) +
          Math.abs(data[i + 1] - bgG) +
          Math.abs(data[i + 2] - bgB);
        return diff > 24;
      };

      let minX = w;
      let maxX = 0;
      let minY = h;
      let maxY = 0;

      const step = Math.max(1, Math.floor(Math.min(w, h) / 300));

      for (let y = 0; y < h; y += step) {
        for (let x = 0; x < w; x += step) {
          if (isContentPixel(x, y)) {
            if (x < minX) minX = x;
            if (x > maxX) maxX = x;
            if (y < minY) minY = y;
            if (y > maxY) maxY = y;
          }
        }
      }

      if (minX >= maxX || minY >= maxY) {
        resolve({ marginTop: 5.5, marginBottom: 5.5, marginLeft: 5.5, marginRight: 5.5 });
        return;
      }

      const marginTop = (minY / h) * 100;
      const marginBottom = ((h - maxY) / h) * 100;
      const marginLeft = (minX / w) * 100;
      const marginRight = ((w - maxX) / w) * 100;

      resolve({
        marginTop: Math.max(0, Math.min(30, parseFloat(marginTop.toFixed(1)))),
        marginBottom: Math.max(0, Math.min(30, parseFloat(marginBottom.toFixed(1)))),
        marginLeft: Math.max(0, Math.min(30, parseFloat(marginLeft.toFixed(1)))),
        marginRight: Math.max(0, Math.min(30, parseFloat(marginRight.toFixed(1)))),
      });
    });
  }

  /**
   * Triggers download of a single data URL as PNG
   */
  static downloadDataUrl(dataUrl: string, filename: string) {
    const link = document.createElement('a');
    link.href = dataUrl;
    link.download = filename;
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  }
}
