import React from 'react';
import { builtInStyles } from './Sidebar';
import { Palette, Check, Plus } from 'lucide-react';

interface StylesViewProps {
  selectedStyleId: string;
  onSelectStyle: (id: string) => void;
}

export const StylesView: React.FC<StylesViewProps> = ({ selectedStyleId, onSelectStyle }) => {
  return (
    <div style={{ padding: 32, flex: 1, overflowY: 'auto', background: 'var(--bg-dark)' }}>
      <div style={{ marginBottom: 28 }}>
        <h1 style={{ fontSize: '1.75rem', fontWeight: 700, marginBottom: 6 }}>Game Style Reference Library</h1>
        <p style={{ color: 'var(--text-muted)' }}>
          Manage your aesthetic anchors and visual style references to maintain game-wide art consistency.
        </p>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(300px, 1fr))', gap: 20 }}>
        {builtInStyles.map((style) => (
          <div
            key={style.id}
            style={{
              background: 'var(--bg-sidebar)',
              border: selectedStyleId === style.id ? '2px solid var(--primary-accent)' : '1px solid var(--border-color)',
              borderRadius: 'var(--radius-lg)',
              overflow: 'hidden',
              display: 'flex',
              flexDirection: 'column',
            }}
          >
            <div style={{ height: 160, width: '100%', overflow: 'hidden', position: 'relative' }}>
              <img src={style.thumbnail} alt={style.name} style={{ width: '100%', height: '100%', objectFit: 'cover' }} />
              {selectedStyleId === style.id && (
                <div style={{ position: 'absolute', top: 12, right: 12, background: 'var(--primary-accent)', color: '#fff', padding: '4px 10px', borderRadius: 20, fontSize: '0.75rem', fontWeight: 600, display: 'flex', alignItems: 'center', gap: 4 }}>
                  <Check size={14} /> Active Style
                </div>
              )}
            </div>

            <div style={{ padding: 20, flex: 1, display: 'flex', flexDirection: 'column', justifyContent: 'space-between', gap: 14 }}>
              <div>
                <h3 style={{ fontSize: '1.1rem', fontWeight: 600, marginBottom: 6 }}>{style.name}</h3>
                <p style={{ fontSize: '0.82rem', color: 'var(--text-muted)', background: 'var(--bg-input)', padding: 10, borderRadius: 'var(--radius-md)', fontFamily: 'monospace' }}>
                  {style.promptModifier}
                </p>
              </div>

              <button
                className="tool-btn"
                style={{ width: '100%', justifyContent: 'center' }}
                onClick={() => onSelectStyle(style.id)}
              >
                <Palette size={16} />
                <span>{selectedStyleId === style.id ? 'Selected' : 'Select Style'}</span>
              </button>
            </div>
          </div>
        ))}
      </div>
    </div>
  );
};
