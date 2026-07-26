import React, { useState, useEffect } from 'react';
import { ModelType, GenerationHistoryItem } from './types';
import { Header, TabType } from './components/Header';
import { Sidebar, builtInStyles } from './components/Sidebar';
import { CanvasPreview } from './components/CanvasPreview';
import { ApiKeyModal } from './components/ApiKeyModal';
import { TilesetsView } from './components/TilesetsView';
import { StylesView } from './components/StylesView';
import { HistoryView } from './components/HistoryView';
import { kieService } from './services/kieService';

const HISTORY_STORAGE_KEY = 'ARTGEN_GENERATION_HISTORY';

export const App: React.FC = () => {
  const [activeTab, setActiveTab] = useState<TabType>('studio');
  const [model, setModel] = useState<ModelType>('z-image');
  const [stylePresetId, setStylePresetId] = useState<string>('inky');
  const [prompt, setPrompt] = useState<string>(
    '5x5 sheet of rpg game UI icons including a deck of cards, cookbook, heart, fork and knife, dish, monster haunch, low detail, thick outlines, simple linework'
  );
  const [background, setBackground] = useState<'plain-neutral' | 'plain-white' | 'dark' | 'transparent'>('plain-neutral');
  const [framing, setFraming] = useState<'container-boxes' | 'plain-floating'>('container-boxes');
  const [gridSize, setGridSize] = useState<string>('5x5');

  const [imageUrl, setImageUrl] = useState<string | null>(null);
  const [isGenerating, setIsGenerating] = useState<boolean>(false);
  const [statusMessage, setStatusMessage] = useState<string>('');
  const [isApiKeyModalOpen, setIsApiKeyModalOpen] = useState<boolean>(false);
  const [hasApiKey, setHasApiKey] = useState<boolean>(!!kieService.getApiKey());

  const [history, setHistory] = useState<GenerationHistoryItem[]>(() => {
    try {
      const saved = localStorage.getItem(HISTORY_STORAGE_KEY);
      return saved ? JSON.parse(saved) : [];
    } catch {
      return [];
    }
  });

  useEffect(() => {
    setHasApiKey(!!kieService.getApiKey());
  }, []);

  useEffect(() => {
    try {
      localStorage.setItem(HISTORY_STORAGE_KEY, JSON.stringify(history));
    } catch (e) {
      console.error('Failed to save history to localStorage:', e);
    }
  }, [history]);

  const parseGridDimensions = (gs: string) => {
    const parts = gs.split('x').map(Number);
    return { rows: parts[0] || 5, cols: parts[1] || 5 };
  };

  const { rows: gridRows, cols: gridCols } = parseGridDimensions(gridSize);

  const handleSaveApiKey = (key: string) => {
    kieService.setApiKey(key);
    setHasApiKey(!!key);
  };

  const handleSelectTemplate = (newPrompt: string, newGridSize: string, newStyleId: string) => {
    setPrompt(newPrompt);
    setGridSize(newGridSize);
    setStylePresetId(newStyleId);
    setActiveTab('studio');
  };

  const handleSelectStyle = (styleId: string) => {
    setStylePresetId(styleId);
    setActiveTab('studio');
  };

  const handleLoadHistoryItem = (item: GenerationHistoryItem) => {
    setPrompt(item.prompt);
    setModel(item.model);
    setGridSize(`${item.gridRows}x${item.gridCols}`);
    setImageUrl(item.imageUrl);
    setActiveTab('studio');
  };

  const handleDeleteHistoryItem = (id: string) => {
    setHistory((prev) => prev.filter((item) => item.id !== id));
  };

  const handleClearHistory = () => {
    if (confirm('Are you sure you want to clear all generation history?')) {
      setHistory([]);
    }
  };

  const handleGenerate = async () => {
    const apiKey = kieService.getApiKey();

    if (!apiKey) {
      setIsApiKeyModalOpen(true);
      return;
    }

    setIsGenerating(true);
    setStatusMessage('Starting task...');

    try {
      const stylePreset = builtInStyles.find((s) => s.id === stylePresetId);
      const framingPrompt =
        framing === 'container-boxes'
          ? 'each icon rendered inside a dark rounded square container box tile, uniform grid layout'
          : 'isolated floating game icons';

      const fullPrompt = `${gridSize} sheet of RPG game UI elements, ${prompt}, ${framingPrompt}, style: ${stylePreset?.promptModifier || ''}, background: ${background}`;

      const generatedUrl = await kieService.generateImage(model, fullPrompt, (status) => {
        setStatusMessage(status);
      });

      setImageUrl(generatedUrl);

      // Save to History
      const newHistoryItem: GenerationHistoryItem = {
        id: `gen-${Date.now()}`,
        imageUrl: generatedUrl,
        prompt,
        model,
        timestamp: Date.now(),
        styleName: stylePreset?.name || 'Custom',
        gridRows,
        gridCols,
      };

      setHistory((prev) => [newHistoryItem, ...prev]);
    } catch (error: any) {
      console.error('Generation Error:', error);
      alert(`Generation Error: ${error.message || error}`);
    } finally {
      setIsGenerating(false);
      setStatusMessage('');
    }
  };

  return (
    <div className="app-container">
      <Header
        activeTab={activeTab}
        onTabChange={setActiveTab}
        onOpenApiKeyModal={() => setIsApiKeyModalOpen(true)}
        hasApiKey={hasApiKey}
        historyCount={history.length}
      />

      {activeTab === 'studio' && (
        <div className="main-layout">
          <Sidebar
            model={model}
            setModel={setModel}
            stylePresetId={stylePresetId}
            setStylePresetId={setStylePresetId}
            prompt={prompt}
            setPrompt={setPrompt}
            background={background}
            setBackground={setBackground}
            framing={framing}
            setFraming={setFraming}
            gridSize={gridSize}
            setGridSize={setGridSize}
            isGenerating={isGenerating}
            statusMessage={statusMessage}
            onGenerate={handleGenerate}
          />

          <CanvasPreview
            imageUrl={imageUrl}
            gridRows={gridRows}
            gridCols={gridCols}
            isGenerating={isGenerating}
            modelName={model === 'z-image' ? 'Z-Image' : 'Google Nano Banana 2 Lite'}
          />
        </div>
      )}

      {activeTab === 'tilesets' && (
        <TilesetsView onSelectPreset={handleSelectTemplate} />
      )}

      {activeTab === 'styles' && (
        <StylesView
          selectedStyleId={stylePresetId}
          onSelectStyle={handleSelectStyle}
        />
      )}

      {activeTab === 'history' && (
        <HistoryView
          history={history}
          onLoadIntoStudio={handleLoadHistoryItem}
          onClearHistory={handleClearHistory}
          onDeleteItem={handleDeleteHistoryItem}
        />
      )}

      <ApiKeyModal
        isOpen={isApiKeyModalOpen}
        onClose={() => setIsApiKeyModalOpen(false)}
        onSave={handleSaveApiKey}
      />
    </div>
  );
};

export default App;
