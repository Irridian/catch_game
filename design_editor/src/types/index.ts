export type ModelType = 'z-image' | 'google/nano-banana-2-lite';

export interface StylePreset {
  id: string;
  name: string;
  thumbnail: string;
  promptModifier: string;
  isBuiltIn?: boolean;
}

export interface GenerationParams {
  model: ModelType;
  prompt: string;
  stylePresetId: string;
  background: 'plain-neutral' | 'plain-white' | 'dark' | 'transparent';
  layoutSketchUrl?: string;
  gridRows: number;
  gridCols: number;
}

export interface GenerationHistoryItem {
  id: string;
  imageUrl: string;
  prompt: string;
  model: ModelType;
  timestamp: number;
  styleName: string;
  gridRows: number;
  gridCols: number;
}

export interface SlicedTile {
  id: string;
  dataUrl: string;
  row: number;
  col: number;
}
