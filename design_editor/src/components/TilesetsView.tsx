import React from 'react';
import { Sparkles, Smile, Shield, Award, Footprints } from 'lucide-react';

interface TilesetsViewProps {
  onSelectPreset: (prompt: string, gridSize: string, styleId: string) => void;
}

export interface TilesetTemplate {
  id: string;
  name: string;
  category: string;
  gridSize: string;
  styleId: string;
  prompt: string;
  description: string;
  replacesEmoji: string;
  icon: any;
  isGameCatchCustom?: boolean;
}

export const tilesetTemplates: TilesetTemplate[] = [
  {
    id: 'gamecatch-avatars',
    name: 'GameCatch: Avatars (🦊 🐼 🐨 🐯 🐸)',
    category: 'GameCatch UI Replacements',
    gridSize: '5x5',
    styleId: 'flat-vector',
    prompt: '5x5 sheet of cute animal game profile avatars, fox head, panda head, koala head, tiger head, frog head, rounded avatar frames, colorful vibrant animal portraits',
    description: 'Replaces raw emoji avatars (🦊, 🐼, 🐨, 🐯, 🐸) in Profile and Map screens with stylized game avatar icons.',
    replacesEmoji: '🦊 🐼 🐨 🐯 🐸',
    icon: Smile,
    isGameCatchCustom: true,
  },
  {
    id: 'gamecatch-animal-types',
    name: 'GameCatch: Animal Types (🐱 🐶 🐦 🐾 🤕)',
    category: 'GameCatch UI Replacements',
    gridSize: '4x4',
    styleId: 'flat-vector',
    prompt: '4x4 sheet of pet category icons, cat head icon, dog head icon, bird icon, paw print icon, injured pet bandage badge, pet food bowl, pet collar',
    description: 'Replaces pet type emojis (🐱 Cats, 🐶 Dogs, 🐦 Birds, 🐾 Paws, 🤕 Trauma) in Fusion and Walk screens.',
    replacesEmoji: '🐱 🐶 🐦 🐾 🤕',
    icon: Footprints,
    isGameCatchCustom: true,
  },
  {
    id: 'gamecatch-combat-zones',
    name: 'GameCatch: Combat Zones & Actions (🗣️ 🛡️ 🐾 🦵 🐈 ⚔️ 💥)',
    category: 'GameCatch UI Replacements',
    gridSize: '4x4',
    styleId: 'inky',
    prompt: '4x4 sheet of combat zone UI icons, head target icon, chest shield armor, front paws strike, hind leg paw, cat tail icon, crossed swords attack icon, hit explosion star icon',
    description: 'Replaces combat zone emojis (Head 🗣️, Chest 🛡️, Front Paws 🐾, Hind Legs 🦵, Tail 🐈, Strike ⚔️, Hit 💥) in Battle Screen.',
    replacesEmoji: '🗣️ 🛡️ 🐾 🦵 🐈 ⚔️ 💥',
    icon: Shield,
    isGameCatchCustom: true,
  },
  {
    id: 'gamecatch-badges',
    name: 'GameCatch: Profile Achievement Badges (🐱 ☀️ 🛣️ 🧭)',
    category: 'GameCatch UI Replacements',
    gridSize: '4x4',
    styleId: 'inky',
    prompt: '4x4 sheet of game achievement badges, cat lover badge, early bird sun medal, long walker highway badge, explorer compass medal, golden trophy badge',
    description: 'Replaces achievement badge emojis (Cat Lover 🐱, Early Bird ☀️, Long Walker 🛣️, Explorer 🧭) in Profile Screen.',
    replacesEmoji: '🐱 ☀️ 🛣️ 🧭',
    icon: Award,
    isGameCatchCustom: true,
  },
];

export const TilesetsView: React.FC<TilesetsViewProps> = ({ onSelectPreset }) => {
  return (
    <div style={{ padding: 32, flex: 1, overflowY: 'auto', background: 'var(--bg-dark)' }}>
      <div style={{ marginBottom: 28 }}>
        <h1 style={{ fontSize: '1.75rem', fontWeight: 700, marginBottom: 6 }}>GameCatch Replacement Templates</h1>
        <p style={{ color: 'var(--text-muted)' }}>
          Exact icon templates designed to replace the current text emojis in <strong>GameCatch</strong> code (Avatars, Animal Types, Battle Zones & Badges).
        </p>
      </div>

      <div style={{ display: 'grid', gridTemplateColumns: 'repeat(auto-fill, minmax(320px, 1fr))', gap: 20 }}>
        {tilesetTemplates.map((template) => {
          const IconComp = template.icon;
          return (
            <div
              key={template.id}
              style={{
                background: 'var(--bg-sidebar)',
                border: '1px solid var(--primary-accent)',
                borderRadius: 'var(--radius-lg)',
                padding: 24,
                display: 'flex',
                flexDirection: 'column',
                justifyContent: 'space-between',
                gap: 16,
                position: 'relative',
              }}
            >
              <div>
                <div style={{ display: 'flex', alignItems: 'center', gap: 10, marginBottom: 12 }}>
                  <div style={{ padding: 10, borderRadius: 'var(--radius-md)', background: 'var(--bg-input)', color: 'var(--primary-accent)' }}>
                    <IconComp size={22} />
                  </div>
                  <div>
                    <h3 style={{ fontSize: '1.05rem', fontWeight: 600 }}>{template.name}</h3>
                    <span style={{ fontSize: '0.78rem', color: 'var(--text-muted)' }}>{template.category} • {template.gridSize} Grid</span>
                  </div>
                </div>

                <p style={{ fontSize: '0.86rem', color: 'var(--text-muted)', lineHeight: 1.45, marginBottom: 12 }}>
                  {template.description}
                </p>

                <div style={{ background: 'var(--bg-input)', padding: '6px 12px', borderRadius: 'var(--radius-sm)', fontSize: '0.78rem', color: 'var(--primary-accent)' }}>
                  Replaces Emojis: <strong>{template.replacesEmoji}</strong>
                </div>
              </div>

              <button
                className="tool-btn"
                style={{ width: '100%', justifyContent: 'center', background: 'var(--primary-accent)', color: '#fff', border: 'none', marginTop: 12 }}
                onClick={() => onSelectPreset(template.prompt, template.gridSize, template.styleId)}
              >
                <Sparkles size={16} />
                <span>Use Template in Studio</span>
              </button>
            </div>
          );
        })}
      </div>
    </div>
  );
};
