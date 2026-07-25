import React from 'react';
import { Palette, Key } from 'lucide-react';

export type TabType = 'studio' | 'tilesets' | 'styles';

interface HeaderProps {
  activeTab: TabType;
  onTabChange: (tab: TabType) => void;
  onOpenApiKeyModal: () => void;
  hasApiKey: boolean;
}

export const Header: React.FC<HeaderProps> = ({
  activeTab,
  onTabChange,
  onOpenApiKeyModal,
  hasApiKey,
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

        <button className="api-key-btn" onClick={onOpenApiKeyModal}>
          <Key size={16} />
          <span>Kie.ai Key</span>
          <div className={`api-status-dot ${hasApiKey ? 'configured' : ''}`} />
        </button>
      </nav>
    </header>
  );
};
