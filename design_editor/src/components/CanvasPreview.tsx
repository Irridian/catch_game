import React, { useState, useRef } from 'react';
import { Download, Scissors, RefreshCw, Layers } from 'lucide-react';
import { SlicedTile } from '../types';
import { ImageProcessor } from '../services/imageProcessor';

interface CanvasPreviewProps {
  imageUrl: string | null;
  gridRows: number;
  gridCols: number;
  isGenerating: boolean;
  modelName: string;
}

export const CanvasPreview: React.FC<CanvasPreviewProps> = ({
  imageUrl,
  gridRows,
  gridCols,
  isGenerating,
  modelName,
}) => {
  const [slicedTiles, setSlicedTiles] = useState<SlicedTile[]>([]);
  const [showGridOverlay, setShowGridOverlay] = useState(true);
  const [isSlicing, setIsSlicing] = useState(false);
  const imgRef = useRef<HTMLImageElement>(null);

  const handleSliceGrid = async () => {
    if (!imgRef.current) return;
    setIsSlicing(true);
    try {
      const tiles = await ImageProcessor.sliceGridImage(imgRef.current, gridRows, gridCols);
      setSlicedTiles(tiles);
    } catch (e) {
      console.error('Error slicing grid:', e);
    } finally {
      setIsSlicing(false);
    }
  };

  const handleDownloadFullImage = () => {
    if (!imageUrl) return;
    ImageProcessor.downloadDataUrl(imageUrl, `artgen-sheet-${gridRows}x${gridCols}.png`);
  };

  const handleDownloadSingleTile = (tile: SlicedTile) => {
    ImageProcessor.downloadDataUrl(tile.dataUrl, `icon-${tile.row}-${tile.col}.png`);
  };

  return (
    <main className="workspace">
      <div className="workspace-header">
        <div className="workspace-title">
          <h1>Studio Asset Canvas</h1>
          <p className="workspace-subtitle">
            Generate high-quality illustrations locked to your style reference via <strong>{modelName}</strong>.
          </p>
        </div>

        {imageUrl && (
          <div className="canvas-toolbar">
            <button className="tool-btn" onClick={() => setShowGridOverlay(!showGridOverlay)}>
              <Layers size={16} />
              <span>{showGridOverlay ? 'Hide Grid' : 'Show Grid'}</span>
            </button>
            <button className="tool-btn" onClick={handleSliceGrid} disabled={isSlicing}>
              <Scissors size={16} />
              <span>{isSlicing ? 'Slicing...' : 'Slice Icons'}</span>
            </button>
            <button className="tool-btn" onClick={handleDownloadFullImage}>
              <Download size={16} />
              <span>Download Sheet</span>
            </button>
          </div>
        )}
      </div>

      <div className="canvas-wrapper">
        {imageUrl ? (
          <div className="preview-image-container">
            <img
              ref={imgRef}
              src={imageUrl}
              alt="Generated Game UI Sheet"
              crossOrigin="anonymous"
            />
            {showGridOverlay && gridRows > 1 && (
              <div
                className="grid-overlay"
                style={{
                  gridTemplateRows: `repeat(${gridRows}, 1fr)`,
                  gridTemplateColumns: `repeat(${gridCols}, 1fr)`,
                }}
              >
                {Array.from({ length: gridRows * gridCols }).map((_, idx) => (
                  <div key={idx} className="grid-cell" />
                ))}
              </div>
            )}
          </div>
        ) : (
          <div className="empty-state">
            <Layers className="empty-icon" />
            <h3 style={{ fontSize: '1.1rem', color: 'var(--text-main)' }}>No Generation Canvas Active</h3>
            <p style={{ maxWidth: 420 }}>
              Select a style reference and prompt on the left sidebar, then click <strong>Generate Sheet</strong> to build your game asset icons.
            </p>
          </div>
        )}
      </div>

      {/* Sliced Icons Gallery */}
      {slicedTiles.length > 0 && (
        <div className="tiles-panel">
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <h3 style={{ fontSize: '1rem', fontWeight: 600 }}>Extracted Individual Icons ({slicedTiles.length})</h3>
            <span style={{ fontSize: '0.8rem', color: 'var(--text-muted)' }}>Click icon to download PNG</span>
          </div>

          <div className="tiles-grid">
            {slicedTiles.map((tile) => (
              <div
                key={tile.id}
                className="tile-item"
                onClick={() => handleDownloadSingleTile(tile)}
                title={`Download Sprite (${tile.row + 1}, ${tile.col + 1})`}
              >
                <img src={tile.dataUrl} alt={`Tile ${tile.row}-${tile.col}`} />
              </div>
            ))}
          </div>
        </div>
      )}
    </main>
  );
};
