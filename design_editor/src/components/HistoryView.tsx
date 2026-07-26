import React from 'react';
import { GenerationHistoryItem } from '../types';
import { Clock, Download, ExternalLink, Trash2, Sparkles } from 'lucide-react';
import { ImageProcessor } from '../services/imageProcessor';

interface HistoryViewProps {
  history: GenerationHistoryItem[];
  onLoadIntoStudio: (item: GenerationHistoryItem) => void;
  onClearHistory: () => void;
  onDeleteItem: (id: string) => void;
}

export const HistoryView: React.FC<HistoryViewProps> = ({
  history,
  onLoadIntoStudio,
  onClearHistory,
  onDeleteItem,
}) => {
  return (
    <div style={{ padding: 32, flex: 1, overflowY: 'auto', background: 'var(--bg-dark)' }}>
      <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 28 }}>
        <div>
          <h1 style={{ fontSize: '1.75rem', fontWeight: 700, marginBottom: 6 }}>Generation History</h1>
          <p style={{ color: 'var(--text-muted)' }}>
            All your generated asset sheets, prompts, and models saved locally in your browser.
          </p>
        </div>

        {history.length > 0 && (
          <button
            className="tool-btn"
            style={{ color: '#ff4d4f', borderColor: 'rgba(255, 77, 79, 0.3)' }}
            onClick={onClearHistory}
          >
            <Trash2 size={16} />
            <span>Clear All History</span>
          </button>
        )}
      </div>

      {history.length === 0 ? (
        <div className="empty-state" style={{ padding: '80px 0' }}>
          <Clock className="empty-icon" />
          <h3 style={{ fontSize: '1.1rem', color: 'var(--text-main)' }}>No Saved Generations Yet</h3>
          <p style={{ maxWidth: 400 }}>
            Generations created in the Studio will automatically appear here so you never lose an asset sheet.
          </p>
        </div>
      ) : (
        <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(320px, 1fr))', gap: 24 }}>
          {history.map((item) => {
            const dateStr = new Date(item.timestamp).toLocaleString();
            return (
              <div
                key={item.id}
                style={{
                  background: 'var(--bg-sidebar)',
                  border: '1px solid var(--border-color)',
                  borderRadius: 'var(--radius-lg)',
                  overflow: 'hidden',
                  display: 'flex',
                  flexDirection: 'column',
                  gap: 16,
                }}
              >
                <div style={{ height: 220, background: '#000', position: 'relative', overflow: 'hidden' }}>
                  <img
                    src={item.imageUrl}
                    alt={item.prompt}
                    style={{ width: '100%', height: '100%', objectFit: 'contain' }}
                  />
                  <div style={{ position: 'absolute', top: 10, right: 10, display: 'flex', gap: 6 }}>
                    <button
                      onClick={() => onDeleteItem(item.id)}
                      style={{
                        background: 'rgba(0,0,0,0.6)',
                        border: 'none',
                        color: '#ff4d4f',
                        padding: 6,
                        borderRadius: 6,
                        cursor: 'pointer',
                      }}
                      title="Delete from history"
                    >
                      <Trash2 size={14} />
                    </button>
                  </div>
                </div>

                <div style={{ padding: '0 20px 20px 20px', display: 'flex', flexDirection: 'column', gap: 14, flex: 1, justifyContent: 'space-between' }}>
                  <div>
                    <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginBottom: 8 }}>
                      <span style={{ fontSize: '0.75rem', color: 'var(--primary-accent)', fontWeight: 600 }}>
                        {item.model === 'z-image' ? 'Z-Image' : 'Nano Banana 2 Lite'} • {item.gridRows}x{item.gridCols} Sheet
                      </span>
                      <span style={{ fontSize: '0.72rem', color: 'var(--text-muted)' }}>{dateStr}</span>
                    </div>

                    <p style={{ fontSize: '0.85rem', color: 'var(--text-main)', display: '-webkit-box', WebkitLineClamp: 3, WebkitBoxOrient: 'vertical', overflow: 'hidden', lineHeight: 1.45 }}>
                      "{item.prompt}"
                    </p>
                  </div>

                  <div style={{ display: 'flex', gap: 10 }}>
                    <button
                      className="tool-btn"
                      style={{ flex: 1, justifyContent: 'center', background: 'var(--primary-accent)', color: '#fff', border: 'none' }}
                      onClick={() => onLoadIntoStudio(item)}
                    >
                      <Sparkles size={16} />
                      <span>Open in Studio & Slice</span>
                    </button>

                    <button
                      className="tool-btn"
                      style={{ padding: '10px 14px' }}
                      onClick={() => ImageProcessor.downloadDataUrl(item.imageUrl, `artgen-sheet-${item.id}.png`)}
                      title="Download Sheet"
                    >
                      <Download size={16} />
                    </button>
                  </div>
                </div>
              </div>
            );
          })}
        </div>
      )}
    </div>
  );
};
