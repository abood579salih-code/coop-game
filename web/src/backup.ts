import { cloud } from './cloud';
import { canon, parsePayload, type Payload } from './savedata';
import { gather, mergeIn, playerName } from './savelocal';

/**
 * BACKUP FILE: the same save as the cloud one, as a JSON file the player keeps.
 *
 *   backup.download()       saves shardborn-save-<name>-<yyyy-mm-dd>.json
 *   backup.load()           file picker -> validate -> merge (savedata.ts rules: nothing is lost) -> asks before
 *                           replacing settings and key bindings; resolves to a short message for the screen
 *   backup.loadText(text, replaceSettings?)   same without the picker (tests)
 */

const currentName = () => cloud.name || playerName();

function fileName(name: string): string {
  const safe = name.trim().replace(/[^\w-]+/g, '_').slice(0, 24) || 'player';
  const d = new Date();
  const ymd = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}-${String(d.getDate()).padStart(2, '0')}`;
  return `shardborn-save-${safe}-${ymd}.json`;
}

export const backup = {
  /** The save as a backup file's text. */
  text(): string { return JSON.stringify({ game: 'SHARDBORN', ...gather(currentName()) }, null, 1); },

  download(): void {
    const blob = new Blob([backup.text()], { type: 'application/json' });
    const a = document.createElement('a');
    a.href = URL.createObjectURL(blob);
    a.download = fileName(currentName());
    document.body.append(a);
    a.click();
    a.remove();
    setTimeout(() => URL.revokeObjectURL(a.href), 10_000);
  },

  /**
   * Merges a backup's text into this save. replaceSettings: true / false, or a function asked only when the
   * backup's settings or key bindings differ from the current ones (default: a confirm() dialog).
   */
  loadText(text: string, replaceSettings: boolean | (() => boolean) = () => confirm('Also replace your settings and key bindings with the ones in this backup?')): string {
    if (text.length > 1_000_000) return 'That file is too big to be a SHARDBORN backup';
    const p = parsePayload(text);
    if (p === 'newer') return 'That backup is from a newer version of the game: refresh the page first';
    if (!p) return 'That file is not a SHARDBORN backup';
    const local = gather(currentName());
    const differs = (p.settings && JSON.stringify(p.settings) !== JSON.stringify(local.settings)) || (p.bindings && JSON.stringify(p.bindings) !== JSON.stringify(local.bindings));
    const withSettings = !!differs && (typeof replaceSettings === 'function' ? replaceSettings() : replaceSettings);
    // replacing: the backup's settings win whatever their age; otherwise keep this computer's
    const other: Payload = withSettings ? { ...p, settingsAt: Date.now(), bindingsAt: Date.now() } : { ...p, settings: null, bindings: null, settingsAt: 0, bindingsAt: 0 };
    const before = canon(local);
    mergeIn(other, currentName(), withSettings);
    const after = gather(currentName());
    void cloud.flush();
    return canon(after) === before ? 'Backup loaded: you already had everything in it' : `Backup loaded: ${after.profile.shards} Shards, ${after.profile.talents.length} talents`;
  },

  /** File picker. Resolves to a message, or '' when cancelled. */
  load(): Promise<string> {
    return new Promise((resolve) => {
      const input = document.createElement('input');
      input.type = 'file'; input.accept = '.json,application/json';
      input.style.display = 'none';
      input.addEventListener('change', () => {
        const f = input.files?.[0];
        input.remove();
        if (!f) { resolve(''); return; }
        if (f.size > 1_000_000) { resolve('That file is too big to be a SHARDBORN backup'); return; }
        f.text().then((t) => resolve(backup.loadText(t)), () => resolve('Could not read that file'));
      });
      input.addEventListener('cancel', () => { input.remove(); resolve(''); });
      document.body.append(input);
      input.click();
    });
  },
};
