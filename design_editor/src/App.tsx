import React, { useState, useEffect } from 'react';
import { ModelType } from './types';
import { Header, TabType } from './components/Header';
import { Sidebar, builtInStyles } from './components/Sidebar';
import { CanvasPreview } from './components/CanvasPreview';
import { ApiKeyModal } from './components/ApiKeyModal';
import { TilesetsView } from './components/TilesetsView';
import { StylesView } from './components/StylesView';
import { kieService } from './services/kieService';

export const App: React.FC = () => {
  const [activeTab, setActiveTab] = useState<TabType>('studio');
  const [model, setModel] = useState<ModelType>('z-image');
  const [stylePresetId, setStylePresetId] = useState<string>('inky');
  const [prompt, setPrompt] = useState<string>(
    '5x5 sheet of rpg game UI icons including a deck of cards, cookbook, heart, fork and knife, dish, monster haunch, low detail, thick outlines, simple linework'
  );
  const [background, setBackground] = useState<'plain-neutral' | 'plain-white' | 'dark' | 'transparent'>('plain-neutral');
  const [gridSize, setGridSize] = useState<string>('5x5');

  const [imageUrl, setImageUrl] = useState<string | null>(null);
  const [isGenerating, setIsGenerating] = useState<boolean>(false);
  const [statusMessage, setStatusMessage] = useState<string>('');
  const [isApiKeyModalOpen, setIsApiKeyModalOpen] = useState<boolean>(false);
  const [hasApiKey, setHasApiKey] = useState<boolean>(!!kieService.getApiKey());

  useEffect(() => {
    setHasApiKey(!!kieService.getApiKey());
  }, []);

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
      const fullPrompt = `${gridSize} sheet of RPG game UI elements and icons, ${prompt}, style: ${stylePreset?.promptModifier || ''}, background: ${background}`;

      const generatedUrl = await kieService.generateImage(model, fullPrompt, (status) => {
        setStatusMessage(status);
      });

      setImageUrl(generatedUrl);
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

      <ApiKeyModal
        isOpen={isApiKeyModalOpen}
        onClose={() => setIsApiKeyModalOpen(false)}
        onSave={handleSaveApiKey}
      />
    </div>
  );
};

export default App;
