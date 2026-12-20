import { El } from '../game/elements';
import type { Upgrade, UpgradeClass } from '../game/upgrades';
import { ABILITY } from './icons';

/**
 * Upgrade cards: an icon, a category, and a rarity that sets the frame, colour and how the card is revealed
 * (rare cards flare when they turn over, epic ones build up first and keep light rays behind them).
 */
export type Rarity = 'common' | 'rare' | 'epic' | 'legendary';

const svg = (body: string) => `<svg class="ic" viewBox="0 0 24 24" aria-hidden="true">${body}</svg>`;

/** Boost icons and categories, by upgrade id. */
const BOOST: Record<string, { tag: string; icon: string }> = {
  power: { tag: 'Damage', icon: svg('<path class="f" d="M12 1.8l2.9 6.6 7.1.7-5.4 4.7 1.6 7L12 17.1l-6.2 3.7 1.6-7L2 9.1l7.1-.7z"/>') },
  tempo: { tag: 'Speed', icon: svg('<path class="f" d="M3 4.5l8 7.5-8 7.5zM12 4.5l8 7.5-8 7.5z"/>') },
  focus: { tag: 'Cooldowns', icon: svg('<circle cx="12" cy="13" r="8"/><path d="M12 13V8.5M12 13l3 2M9.5 2.5h5M12 2.5V5"/>') },
  vigor: { tag: 'Survival', icon: svg('<path class="f" d="M12 21.2S3.2 15.6 3.2 9.4A4.8 4.8 0 0 1 12 6.6a4.8 4.8 0 0 1 8.8 2.8c0 6.2-8.8 11.8-8.8 11.8z"/><path class="cut" d="M7 12h2.6l1.3-2.6 1.8 5.2 1.3-2.6H17"/>') },
  reach: { tag: 'Area', icon: svg('<circle class="f" cx="12" cy="12" r="3"/><path d="M6 6a8.5 8.5 0 0 0 0 12M18 6a8.5 8.5 0 0 1 0 12M3 3a12.7 12.7 0 0 0 0 18M21 3a12.7 12.7 0 0 1 0 18"/>') },
  swift: { tag: 'Movement', icon: svg('<path class="f" d="M4 18.5c6 0 10-3.5 12-9l1.6-4.5 1.3 5 3.6 1.2-3.8 2C16.6 18 12 20.5 4 20.5z"/><path d="M2 13h6M4 9h5"/>') },
  momentum: { tag: 'Damage', icon: svg('<path d="M1.5 7.5h6M1 12h7.5M1.5 16.5h6"/><path class="f" d="M10.5 5l11 7-11 7z"/>') },
  battery: { tag: 'Ultimate', icon: svg('<rect x="2.5" y="6.5" width="17" height="11" rx="2"/><path d="M21.5 10v4"/><path class="f" d="M12.2 7.8l-4 5h3.2l-1.6 3.6 4.6-5.4h-3.2z"/>') },
};
const KEYSTONE_ICON = svg('<path class="f" d="M7 21.5L9.2 2.5h5.6L17 21.5z"/><path class="cut" d="M10.2 8h3.6M9.8 13.5h4.4"/>');
const SWAP_BADGE = svg('<path d="M4 9h13l-3.5-3.5M20 15H7l3.5 3.5"/>');

const SLOT_KEY: Record<string, 'basic' | 'tech' | 'move' | 'ult'> = { Basic: 'basic', Technique: 'tech', Move: 'move', Movement: 'move', Slide: 'move', Ultimate: 'ult', Ult: 'ult' };
const SLOT_TAG: Record<string, string> = { Basic: 'Basic attack', Technique: 'Technique', Move: 'Movement', Movement: 'Movement', Slide: 'Slide', Ultimate: 'Ultimate' };
const CLASS_NAME: Record<UpgradeClass, string> = { boost: 'Boost', evolution: 'Evolution', transformer: 'Transformer', keystone: 'Keystone', power: 'New power' };
const CLASS_RARITY: Record<UpgradeClass, Rarity> = { boost: 'common', evolution: 'rare', transformer: 'rare', keystone: 'epic', power: 'legendary' };

export function rarityOf(u: Upgrade, k: UpgradeClass): Rarity { return u.rarity ?? CLASS_RARITY[k]; }

/** The inside of one card. */
export function cardHtml(u: Upgrade, k: UpgradeClass, el: El, i: number): string {
  const r = rarityOf(u, k);
  const slot = u.slot ? SLOT_KEY[u.slot] : undefined;
  const icon = BOOST[u.id]?.icon ?? (k === 'keystone' ? KEYSTONE_ICON : slot ? ABILITY[el][slot] : ABILITY[el].tech);
  const tag = u.tag ?? BOOST[u.id]?.tag ?? (k === 'keystone' ? 'Tradeoff' : u.slot ? (SLOT_TAG[u.slot] ?? u.slot) : 'Ability');
  return `<i class="rays"></i><i class="flare"></i>
    <span class="rar">${r}</span><kbd class="key">${i + 1}</kbd>
    <div class="emb">${icon}${k === 'transformer' ? `<i class="swap">${SWAP_BADGE}</i>` : ''}</div>
    <strong>${u.name}</strong>
    <div class="meta"><span class="cls">${CLASS_NAME[k]}</span><span class="chip">${tag}</span></div>
    <span class="desc">${u.desc}</span>${u.cost ? `<span class="cost">${u.cost}</span>` : ''}`;
}
