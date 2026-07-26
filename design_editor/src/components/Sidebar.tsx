import React from 'react';
import { ModelType, StylePreset } from '../types';
import { Sparkles, Layers, Image as ImageIcon } from 'lucide-react';

interface SidebarProps {
  model: ModelType;
  setModel: (m: ModelType) => void;
  stylePresetId: string;
  setStylePresetId: (id: string) => void;
  prompt: string;
  setPrompt: (p: string) => void;
  background: 'plain-neutral' | 'plain-white' | 'dark' | 'transparent';
  setBackground: (bg: 'plain-neutral' | 'plain-white' | 'dark' | 'transparent') => void;
  framing: 'container-boxes' | 'plain-floating';
  setFraming: (f: 'container-boxes' | 'plain-floating') => void;
  gridSize: string;
  setGridSize: (gs: string) => void;
  isGenerating: boolean;
  statusMessage: string;
  onGenerate: () => void;
}

export const builtInStyles: StylePreset[] = [
  {
    id: 'inky',
    name: 'Inky RPG',
    thumbnail: 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?w=200&auto=format&fit=crop&q=80',
    promptModifier: 'thick outlines, simple linework, game UI icons, low detail, dark ink style, cohesive colors',
    isBuiltIn: true,
  },
  {
    id: 'flat-vector',
    name: 'Flat Vector',
    thumbnail: 'https://images.unsplash.com/photo-1618005182384-a83a8bd57fbe?w=200&auto=format&fit=crop&q=80',
    promptModifier: 'clean vector style, modern game UI icon, vibrant colors, flat design, crisp edges, minimal shading',
    isBuiltIn: true,
  },
  {
    id: 'dark-fantasy',
    name: 'Dark Fantasy',
    thumbnail: 'https://images.unsplash.com/photo-1518709268805-4e9042af9f23?w=200&auto=format&fit=crop&q=80',
    promptModifier: 'gritty dark fantasy RPG style, detailed shading, metallic rim light, epic game icon',
    isBuiltIn: true,
  },
  {
    id: 'neon-cyber',
    name: 'Neon Cyberpunk',
    thumbnail: 'https://images.unsplash.com/photo-1550745165-9bc0b252726f?w=200&auto=format&fit=crop&q=80',
    promptModifier: 'glowing neon style, cyberpunk tech UI icon, dark glassmorphism background, cyan and magenta glow',
    isBuiltIn: true,
  },
  {
    id: 'chibi-anime',
    name: 'Chibi Anime Pet',
    thumbnail: 'https://images.unsplash.com/photo-1563089145-599997674d42?w=200&auto=format&fit=crop&q=80',
    promptModifier: 'cute chibi anime style, vibrant soft pastel colors, rounded shiny surfaces, playful game icon',
    isBuiltIn: true,
  },
  {
    id: 'pixel-art',
    name: '16-Bit Pixel Art',
    thumbnail: 'https://images.unsplash.com/photo-1550751827-4bd374c3f58b?w=200&auto=format&fit=crop&q=80',
    promptModifier: 'retro 16-bit pixel art style, crisp pixels, arcade game item sprite, vivid palette',
    isBuiltIn: true,
  },
];

export const Sidebar: React.FC<SidebarProps> = ({
  model,
  setModel,
  stylePresetId,
  setStylePresetId,
  prompt,
  setPrompt,
  background,
  setBackground,
  framing,
  setFraming,
  gridSize,
  setGridSize,
  isGenerating,
  statusMessage,
  onGenerate,
}) => {
  return (
    <aside className="sidebar">
      {/* Model Selection */}
      <div className="input-group">
        <span className="section-title">AI Model (Kie.ai)</span>
        <div className="model-toggle">
          <button
            className={`model-btn ${model === 'z-image' ? 'active' : ''}`}
            onClick={() => setModel('z-image')}
          >
            Z-Image
          </button>
          <button
            className={`model-btn ${model === 'google/nano-banana-2-lite' ? 'active' : ''}`}
            onClick={() => setModel('google/nano-banana-2-lite')}
          >
            Nano Banana 2 Lite
          </button>
        </div>
      </div>

      {/* Style Presets */}
      <div className="input-group">
        <div style={{ display: 'flex', justifyContent: 'space-between', alignItems: 'center' }}>
          <span className="section-title">Style Reference</span>
        </div>
        <div className="style-grid">
          {builtInStyles.map((preset) => (
            <div
              key={preset.id}
              className={`style-card ${stylePresetId === preset.id ? 'active' : ''}`}
              onClick={() => setStylePresetId(preset.id)}
            >
              <img src={preset.thumbnail} alt={preset.name} />
              <div
                style={{
                  position: 'absolute',
                  bottom: 0,
                  inset: 'auto 0 0 0',
                  background: 'rgba(0,0,0,0.7)',
                  padding: '2px 4px',
                  fontSize: '0.7rem',
                  textAlign: 'center',
                }}
              >
                {preset.name}
              </div>
            </div>
          ))}
        </div>
      </div>

      {/* Subject Prompt */}
      <div className="input-group">
        <span className="section-title">Subject</span>
        <textarea
          className="styled-textarea"
          value={prompt}
          onChange={(e) => setPrompt(e.target.value)}
          placeholder="Describe items, icons, or tileset..."
        />
        <span className="input-hint">
          Be specific about subjects (e.g. deck of cards, heart, potion, shield, key, coins).
        </span>
      </div>

      {/* Grid Layout Option */}
      <div className="input-group">
        <span className="section-title">Grid Layout</span>
        <select
          className="styled-select"
          value={gridSize}
          onChange={(e) => setGridSize(e.target.value)}
        >
          <option value="5x5">5x5 Sheet (25 icons)</option>
          <option value="4x4">4x4 Sheet (16 icons)</option>
          <option value="3x3">3x3 Sheet (9 icons)</option>
          <option value="1x1">Single Asset (1 icon)</option>
        </select>
      </div>

      {/* Framing / Container Mode */}
      <div className="input-group">
        <span className="section-title">Icon Framing</span>
        <select
          className="styled-select"
          value={framing}
          onChange={(e) => setFraming(e.target.value as any)}
        >
          <option value="container-boxes">Dark Container Boxes (Recommended)</option>
          <option value="plain-floating">Freeform Floating Icons</option>
        </select>
        <span className="input-hint">
          Container boxes force the AI to render uniform square tiles around each icon for 100% perfect grid alignment.
        </span>
      </div>

      {/* Background Selector */}
      <div className="input-group">
        <span className="section-title">Background</span>
        <select
          className="styled-select"
          value={background}
          onChange={(e) => setBackground(e.target.value as any)}
        >
          <option value="plain-neutral">Plain neutral</option>
          <option value="plain-white">Pure white background</option>
          <option value="dark">Dark background</option>
          <option value="transparent">Isolated on solid green (for keying)</option>
        </select>
      </div>

      {/* Generate Button */}
      <button className="generate-btn" onClick={onGenerate} disabled={isGenerating}>
        {isGenerating ? (
          <>
            <div className="loader-spinner" />
            <span>Generating...</span>
          </>
        ) : (
          <>
            <Sparkles size={18} />
            <span>Generate Sheet</span>
          </>
        )}
      </button>

      {isGenerating && statusMessage && (
        <span style={{ fontSize: '0.8rem', color: 'var(--primary-accent)', textAlign: 'center' }}>
          {statusMessage}
        </span>
      )}
    </aside>
  );
};
