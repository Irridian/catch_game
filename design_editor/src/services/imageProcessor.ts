import { SlicedTile } from '../types';

export class ImageProcessor {
  /**
   * Slices a grid image into an array of individual tile Data URLs
   */
  static sliceGridImage(
    imgElement: HTMLImageElement,
    rows: number = 5,
    cols: number = 5
  ): Promise<SlicedTile[]> {
    return new Promise((resolve) => {
      const tiles: SlicedTile[] = [];
      const canvas = document.createElement('canvas');
      const ctx = canvas.getContext('2d');

      if (!ctx) {
        resolve([]);
        return;
      }

      const tileWidth = Math.floor(imgElement.naturalWidth / cols);
      const tileHeight = Math.floor(imgElement.naturalHeight / rows);

      canvas.width = tileWidth;
      canvas.height = tileHeight;

      let index = 0;
      for (let r = 0; r < rows; r++) {
        for (let c = 0; c < cols; c++) {
          ctx.clearRect(0, 0, tileWidth, tileHeight);
          ctx.drawImage(
            imgElement,
            c * tileWidth,
            r * tileHeight,
            tileWidth,
            tileHeight,
            0,
            0,
            tileWidth,
            tileHeight
          );

          const dataUrl = canvas.toDataURL('image/png');
          tiles.push({
            id: `tile-${r}-${c}-${index++}`,
            dataUrl,
            row: r,
            col: c,
          });
        }
      }

      resolve(tiles);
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
