import React, { useState } from 'react';
import { X, Key, ExternalLink } from 'lucide-react';
import { kieService } from '../services/kieService';

interface ApiKeyModalProps {
  isOpen: boolean;
  onClose: () => void;
  onSave: (key: string) => void;
}

export const ApiKeyModal: React.FC<ApiKeyModalProps> = ({ isOpen, onClose, onSave }) => {
  const [keyInput, setKeyInput] = useState(kieService.getApiKey());

  if (!isOpen) return null;

  const handleSave = () => {
    onSave(keyInput.trim());
    onClose();
  };

  return (
    <div className="modal-overlay">
      <div className="modal-card">
        <div className="modal-header">
          <div style={{ display: 'flex', alignItems: 'center', gap: 10 }}>
            <Key className="brand-icon" size={20} />
            <h2 style={{ fontSize: '1.2rem', fontWeight: 600 }}>Kie.ai API Key</h2>
          </div>
          <button className="close-btn" onClick={onClose}>
            <X size={20} />
          </button>
        </div>

        <p style={{ fontSize: '0.88rem', color: 'var(--text-muted)' }}>
          Enter your <strong>Kie.ai API Key</strong> to enable high-quality asset generations with <code>z-image</code> and <code>google/nano-banana-2-lite</code>.
        </p>

        <div className="input-group">
          <label style={{ fontSize: '0.85rem', fontWeight: 500 }}>API Token</label>
          <input
            type="password"
            className="styled-select"
            placeholder="Paste your Kie.ai API Key here..."
            value={keyInput}
            onChange={(e) => setKeyInput(e.target.value)}
          />
          <span className="input-hint">
            Stored locally in your browser session or configured via <code>.env</code> file.
          </span>
        </div>

        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center', marginTop: 10 }}>
          <a
            href="https://kie.ai"
            target="_blank"
            rel="noopener noreferrer"
            style={{ fontSize: '0.85rem', color: 'var(--primary-accent)', display: 'flex', alignItems: 'center', gap: 4, textDecoration: 'none' }}
          >
            Get Key on Kie.ai <ExternalLink size={14} />
          </a>

          <button className="generate-btn" style={{ width: 'auto', padding: '10px 24px' }} onClick={handleSave}>
            Save Key
          </button>
        </div>
      </div>
    </div>
  );
};
