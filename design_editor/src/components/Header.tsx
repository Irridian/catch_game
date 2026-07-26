import React from 'react';
import { Palette, Key, Clock } from 'lucide-react';

export type TabType = 'studio' | 'tilesets' | 'styles' | 'history';

interface HeaderProps {
  activeTab: TabType;
  onTabChange: (tab: TabType) => void;
  onOpenApiKeyModal: () => void;
  hasApiKey: boolean;
  historyCount: number;
}

export const Header: React.FC<HeaderProps> = ({
  activeTab,
  onTabChange,
  onOpenApiKeyModal,
  hasApiKey,
  historyCount,
}) => {
  return (
    <header className="app-header">
      <div className="brand-logo" style={{ cursor: 'pointer' }} onClick={() => onTabChange('studio')}>
        <Palette className="brand-icon" />
        <span>Artgen Studio</span>
      </div>

      <nav className="header-nav">
        <span
          className={`nav-link ${activeTab === 'studio' ? 'active' : ''}`}
          onClick={() => onTabChange('studio')}
        >
          Studio
        </span>
        <span
          className={`nav-link ${activeTab === 'tilesets' ? 'active' : ''}`}
          onClick={() => onTabChange('tilesets')}
        >
          Tilesets
        </span>
        <span
          className={`nav-link ${activeTab === 'styles' ? 'active' : ''}`}
          onClick={() => onTabChange('styles')}
        >
          Styles
        </span>
        <span
          className={`nav-link ${activeTab === 'history' ? 'active' : ''}`}
          onClick={() => onTabChange('history')}
          style={{ display: 'flex', alignItems: 'center', gap: 6 }}
        >
          <Clock size={15} />
          <span>History</span>
          {historyCount > 0 && (
            <span
              style={{
                background: 'var(--primary-accent)',
                color: '#fff',
                borderRadius: 10,
                padding: '1px 6px',
                fontSize: '0.7rem',
                fontWeight: 700,
              }}
            >
              {historyCount}
            </span>
          )}
        </span>

        <button className="api-key-btn" onClick={onOpenApiKeyModal}>
          <Key size={16} />
          <span>Kie.ai Key</span>
          <div className={`api-status-dot ${hasApiKey ? 'configured' : ''}`} />
        </button>
      </nav>
    </header>
  );
};
