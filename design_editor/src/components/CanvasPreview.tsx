import React, { useState, useRef, useEffect } from 'react';
import { Download, Scissors, Layers, Sliders, RotateCcw, Wand2, Move } from 'lucide-react';
import { SlicedTile } from '../types';
import { ImageProcessor, GridSliceOptions } from '../services/imageProcessor';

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
  const [showCalibrationPanel, setShowCalibrationPanel] = useState(true);
  const [isSlicing, setIsSlicing] = useState(false);
  const [isAutoDetecting, setIsAutoDetecting] = useState(false);

  // Independent Margin & Gap Sliders (%)
  // Auto-Crop & Transparency & Smart Detection Options
  const [autoTrim, setAutoTrim] = useState<boolean>(true);
  const [removeBg, setRemoveBg] = useState<boolean>(false);
  const [useSmartDetection, setUseSmartDetection] = useState<boolean>(true);
  const [marginTop, setMarginTop] = useState<number>(5.5);
  const [marginBottom, setMarginBottom] = useState<number>(5.5);
  const [marginLeft, setMarginLeft] = useState<number>(5.5);
  const [marginRight, setMarginRight] = useState<number>(5.5);

  const [colGap, setColGap] = useState<number>(1.5);
  const [rowGap, setRowGap] = useState<number>(1.5);

  const imgRef = useRef<HTMLImageElement>(null);
  const containerRef = useRef<HTMLDivElement>(null);

  // Dragging state
  const draggingSideRef = useRef<string | null>(null);

  // Clear sliced tiles when image changes
  useEffect(() => {
    setSlicedTiles([]);
  }, [imageUrl]);

  const handleAutoDetect = async () => {
    if (!imgRef.current) return;
    setIsAutoDetecting(true);
    try {
      const bounds = await ImageProcessor.autoDetectMargins(imgRef.current);
      setMarginTop(bounds.marginTop);
      setMarginBottom(bounds.marginBottom);
      setMarginLeft(bounds.marginLeft);
      setMarginRight(bounds.marginRight);
    } catch (e) {
      console.error('Auto detect failed:', e);
    } finally {
      setIsAutoDetecting(false);
    }
  };

  const handleSliceGrid = async () => {
    if (!imgRef.current) return;
    setIsSlicing(true);
    try {
      const options: GridSliceOptions = {
        marginTopPercent: marginTop,
        marginBottomPercent: marginBottom,
        marginLeftPercent: marginLeft,
        marginRightPercent: marginRight,
        colGapPercent: colGap,
        rowGapPercent: rowGap,
        autoTrim: autoTrim,
        removeBackground: removeBg,
        useSmartDetection: useSmartDetection,
      };
      const tiles = await ImageProcessor.sliceGridImage(
        imgRef.current,
        gridRows,
        gridCols,
        options
      );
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
    ImageProcessor.downloadDataUrl(tile.dataUrl, `icon-${tile.row + 1}-${tile.col + 1}.png`);
  };

  const resetCalibration = () => {
    setMarginTop(5.5);
    setMarginBottom(5.5);
    setMarginLeft(5.5);
    setMarginRight(5.5);
    setColGap(1.5);
    setRowGap(1.5);
  };

  // Dragging Handlers for Margin Handles
  const startDrag = (side: string, e: React.MouseEvent) => {
    e.preventDefault();
    e.stopPropagation();
    draggingSideRef.current = side;

    const onMouseMove = (moveEvent: MouseEvent) => {
      if (!containerRef.current || !draggingSideRef.current) return;
      const rect = containerRef.current.getBoundingClientRect();
      const relX = ((moveEvent.clientX - rect.left) / rect.width) * 100;
      const relY = ((moveEvent.clientY - rect.top) / rect.height) * 100;

      const sideStr = draggingSideRef.current;
      if (sideStr.includes('top')) {
        setMarginTop(Math.max(0, Math.min(45, parseFloat(relY.toFixed(1)))));
      }
      if (sideStr.includes('bottom')) {
        setMarginBottom(Math.max(0, Math.min(45, parseFloat((100 - relY).toFixed(1)))));
      }
      if (sideStr.includes('left')) {
        setMarginLeft(Math.max(0, Math.min(45, parseFloat(relX.toFixed(1)))));
      }
      if (sideStr.includes('right')) {
        setMarginRight(Math.max(0, Math.min(45, parseFloat((100 - relX).toFixed(1)))));
      }
    };

    const onMouseUp = () => {
      draggingSideRef.current = null;
      window.removeEventListener('mousemove', onMouseMove);
      window.removeEventListener('mouseup', onMouseUp);
    };

    window.addEventListener('mousemove', onMouseMove);
    window.addEventListener('mouseup', onMouseUp);
  };

  // Helper to compute overlay cell styles (%)
  const getCellPositionStyle = (r: number, c: number) => {
    const availableW = 100 - marginLeft - marginRight;
    const availableH = 100 - marginTop - marginBottom;

    const totalGapW = availableW * (colGap / 100) * (gridCols - 1);
    const totalGapH = availableH * (rowGap / 100) * (gridRows - 1);

    const cellW = (availableW - totalGapW) / gridCols;
    const cellH = (availableH - totalGapH) / gridRows;

    const stepW = gridCols > 1 ? cellW + availableW * (colGap / 100) : 0;
    const stepH = gridRows > 1 ? cellH + availableH * (rowGap / 100) : 0;

    const left = marginLeft + c * stepW;
    const top = marginTop + r * stepH;

    return {
      left: `${left}%`,
      top: `${top}%`,
      width: `${cellW}%`,
      height: `${cellH}%`,
    };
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
            <button
              className={`tool-btn ${showCalibrationPanel ? 'active' : ''}`}
              onClick={() => setShowCalibrationPanel(!showCalibrationPanel)}
            >
              <Sliders size={16} />
              <span>Calibrate Grid</span>
            </button>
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

      {/* Grid Alignment Calibration Controls */}
      {imageUrl && showCalibrationPanel && (
        <div
          style={{
            background: 'var(--bg-sidebar)',
            border: '1px solid var(--border-color)',
            borderRadius: 'var(--radius-md)',
            padding: '16px 20px',
            display: 'flex',
            flexDirection: 'column',
            gap: '16px',
          }}
        >
          <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
            <span style={{ fontSize: '0.88rem', fontWeight: 600, color: 'var(--text-main)' }}>
              Interactive Drag & Sliders Alignment (Drag handles on canvas)
            </span>

            <div style={{ display: 'flex', gap: '10px' }}>
              <button
                onClick={handleAutoDetect}
                disabled={isAutoDetecting}
                style={{
                  background: 'var(--primary-accent)',
                  border: 'none',
                  color: '#fff',
                  borderRadius: 'var(--radius-sm)',
                  padding: '6px 14px',
                  cursor: 'pointer',
                  display: 'flex',
                  alignItems: 'center',
                  gap: 6,
                  fontSize: '0.8rem',
                  fontWeight: 600,
                }}
              >
                <Wand2 size={14} /> {isAutoDetecting ? 'Detecting...' : 'Auto-Fit Grid Bounds'}
              </button>

              <button
                onClick={resetCalibration}
                style={{
                  background: 'var(--bg-input)',
                  border: '1px solid var(--border-color)',
                  color: 'var(--text-muted)',
                  borderRadius: 'var(--radius-sm)',
                  padding: '6px 12px',
                  cursor: 'pointer',
                  display: 'flex',
                  alignItems: 'center',
                  gap: 6,
                  fontSize: '0.8rem',
                }}
              >
                <RotateCcw size={14} /> Reset
              </button>
            </div>
          </div>

          <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(130px, 1fr))', gap: '16px' }}>
            <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
              <span style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>Top Margin ({marginTop.toFixed(1)}%)</span>
              <input
                type="range"
                min="0"
                max="30"
                step="0.1"
                value={marginTop}
                onChange={(e) => setMarginTop(parseFloat(e.target.value))}
              />
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
              <span style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>Bottom Margin ({marginBottom.toFixed(1)}%)</span>
              <input
                type="range"
                min="0"
                max="30"
                step="0.1"
                value={marginBottom}
                onChange={(e) => setMarginBottom(parseFloat(e.target.value))}
              />
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
              <span style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>Left Margin ({marginLeft.toFixed(1)}%)</span>
              <input
                type="range"
                min="0"
                max="30"
                step="0.1"
                value={marginLeft}
                onChange={(e) => setMarginLeft(parseFloat(e.target.value))}
              />
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
              <span style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>Right Margin ({marginRight.toFixed(1)}%)</span>
              <input
                type="range"
                min="0"
                max="30"
                step="0.1"
                value={marginRight}
                onChange={(e) => setMarginRight(parseFloat(e.target.value))}
              />
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
              <span style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>Column Gap ({colGap.toFixed(1)}%)</span>
              <input
                type="range"
                min="0"
                max="8"
                step="0.1"
                value={colGap}
                onChange={(e) => setColGap(parseFloat(e.target.value))}
              />
            </div>

            <div style={{ display: 'flex', flexDirection: 'column', gap: 4 }}>
              <span style={{ fontSize: '0.76rem', color: 'var(--text-muted)' }}>Row Gap ({rowGap.toFixed(1)}%)</span>
              <input
                type="range"
                min="0"
                max="8"
                step="0.1"
                value={rowGap}
                onChange={(e) => setRowGap(parseFloat(e.target.value))}
              />
            </div>
          </div>

          <div style={{ display: 'flex', gap: '24px', flexWrap: 'wrap', alignItems: 'center', paddingTop: '12px', borderTop: '1px solid var(--border-color)' }}>
            <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: '0.82rem', color: 'var(--primary-accent)', fontWeight: 600, cursor: 'pointer' }}>
              <input
                type="checkbox"
                checked={useSmartDetection}
                onChange={(e) => setUseSmartDetection(e.target.checked)}
              />
              <span>🧠 <strong>Smart Contour Object Detection</strong> (Detects individual dark boxes automatically via Computer Vision)</span>
            </label>

            <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: '0.82rem', color: 'var(--text-main)', cursor: 'pointer' }}>
              <input
                type="checkbox"
                checked={autoTrim}
                onChange={(e) => setAutoTrim(e.target.checked)}
              />
              <span>✂️ <strong>Auto-Crop Padding</strong></span>
            </label>

            <label style={{ display: 'flex', alignItems: 'center', gap: 8, fontSize: '0.82rem', color: 'var(--text-main)', cursor: 'pointer' }}>
              <input
                type="checkbox"
                checked={removeBg}
                onChange={(e) => setRemoveBg(e.target.checked)}
              />
              <span>💧 <strong>Transparent Background</strong></span>
            </label>
          </div>
        </div>
      )}

      <div className="canvas-wrapper">
        {imageUrl ? (
          <div className="preview-image-container" ref={containerRef}>
            <img
              ref={imgRef}
              src={imageUrl}
              alt="Generated Game UI Sheet"
              crossOrigin="anonymous"
            />
            {showGridOverlay && (
              <div
                style={{
                  position: 'absolute',
                  inset: 0,
                }}
              >
                {/* Cells Overlay */}
                {Array.from({ length: gridRows }).map((_, r) =>
                  Array.from({ length: gridCols }).map((_, c) => {
                    const style = getCellPositionStyle(r, c);
                    return (
                      <div
                        key={`cell-${r}-${c}`}
                        style={{
                          position: 'absolute',
                          border: '1.5px dashed var(--primary-accent)',
                          borderRadius: '6px',
                          boxShadow: '0 0 4px rgba(200, 100, 40, 0.4)',
                          pointerEvents: 'none',
                          ...style,
                        }}
                      />
                    );
                  })
                )}

                {/* Interactive Drag Handles on Canvas Bounding Box */}
                {showCalibrationPanel && (
                  <>
                    {/* Top Edge Handle */}
                    <div
                      onMouseDown={(e) => startDrag('top', e)}
                      style={{
                        position: 'absolute',
                        top: `${marginTop}%`,
                        left: `${marginLeft}%`,
                        width: `${100 - marginLeft - marginRight}%`,
                        height: '6px',
                        transform: 'translateY(-50%)',
                        background: '#ff9f43',
                        cursor: 'ns-resize',
                        zIndex: 10,
                      }}
                      title="Drag to adjust Top Margin"
                    />

                    {/* Bottom Edge Handle */}
                    <div
                      onMouseDown={(e) => startDrag('bottom', e)}
                      style={{
                        position: 'absolute',
                        bottom: `${marginBottom}%`,
                        left: `${marginLeft}%`,
                        width: `${100 - marginLeft - marginRight}%`,
                        height: '6px',
                        transform: 'translateY(50%)',
                        background: '#ff9f43',
                        cursor: 'ns-resize',
                        zIndex: 10,
                      }}
                      title="Drag to adjust Bottom Margin"
                    />

                    {/* Left Edge Handle */}
                    <div
                      onMouseDown={(e) => startDrag('left', e)}
                      style={{
                        position: 'absolute',
                        top: `${marginTop}%`,
                        left: `${marginLeft}%`,
                        height: `${100 - marginTop - marginBottom}%`,
                        width: '6px',
                        transform: 'translateX(-50%)',
                        background: '#ff9f43',
                        cursor: 'ew-resize',
                        zIndex: 10,
                      }}
                      title="Drag to adjust Left Margin"
                    />

                    {/* Right Edge Handle */}
                    <div
                      onMouseDown={(e) => startDrag('right', e)}
                      style={{
                        position: 'absolute',
                        top: `${marginTop}%`,
                        left: `${100 - marginRight}%`,
                        height: `${100 - marginTop - marginBottom}%`,
                        width: '6px',
                        transform: 'translateX(-50%)',
                        background: '#ff9f43',
                        cursor: 'ew-resize',
                        zIndex: 10,
                      }}
                      title="Drag to adjust Right Margin"
                    />

                    {/* Top-Left Corner Handle */}
                    <div
                      onMouseDown={(e) => startDrag('top-left', e)}
                      style={{
                        position: 'absolute',
                        top: `${marginTop}%`,
                        left: `${marginLeft}%`,
                        width: '14px',
                        height: '14px',
                        background: '#fff',
                        border: '2px solid var(--primary-accent)',
                        borderRadius: '50%',
                        transform: 'translate(-50%, -50%)',
                        cursor: 'nwse-resize',
                        zIndex: 12,
                      }}
                      title="Drag corner"
                    />

                    {/* Top-Right Corner Handle */}
                    <div
                      onMouseDown={(e) => startDrag('top-right', e)}
                      style={{
                        position: 'absolute',
                        top: `${marginTop}%`,
                        left: `${100 - marginRight}%`,
                        width: '14px',
                        height: '14px',
                        background: '#fff',
                        border: '2px solid var(--primary-accent)',
                        borderRadius: '50%',
                        transform: 'translate(50%, -50%)',
                        cursor: 'nesw-resize',
                        zIndex: 12,
                      }}
                      title="Drag corner"
                    />

                    {/* Bottom-Left Corner Handle */}
                    <div
                      onMouseDown={(e) => startDrag('bottom-left', e)}
                      style={{
                        position: 'absolute',
                        top: `${100 - marginBottom}%`,
                        left: `${marginLeft}%`,
                        width: '14px',
                        height: '14px',
                        background: '#fff',
                        border: '2px solid var(--primary-accent)',
                        borderRadius: '50%',
                        transform: 'translate(-50%, -50%)',
                        cursor: 'nesw-resize',
                        zIndex: 12,
                      }}
                      title="Drag corner"
                    />

                    {/* Bottom-Right Corner Handle */}
                    <div
                      onMouseDown={(e) => startDrag('bottom-right', e)}
                      style={{
                        position: 'absolute',
                        top: `${100 - marginBottom}%`,
                        left: `${100 - marginRight}%`,
                        width: '14px',
                        height: '14px',
                        background: '#fff',
                        border: '2px solid var(--primary-accent)',
                        borderRadius: '50%',
                        transform: 'translate(50%, -50%)',
                        cursor: 'nwse-resize',
                        zIndex: 12,
                      }}
                      title="Drag corner"
                    />
                  </>
                )}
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
