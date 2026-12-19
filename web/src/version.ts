declare const __BUILD__: string;
export const BUILD: string = typeof __BUILD__ === 'string' ? __BUILD__ : 'dev';

/** Builds are named "YYYYMMDDHHMM-sha", so a plain string compare says which is newer. */
export function isNewer(a: string, b: string): boolean {
  return a > b;
}

/** Checks every minute whether a newer build has been published to the same link. */
export function watchForUpdates(onNewer: (build: string) => void): void {
  if (BUILD === 'dev') return;
  const check = async () => {
    try {
      const res = await fetch(`./version.json?t=${Date.now()}`, { cache: 'no-store' });
      if (!res.ok) return;
      const { build } = (await res.json()) as { build: string };
      if (build && build !== BUILD && isNewer(build, BUILD)) onNewer(build);
    } catch { /* offline: try again later */ }
  };
  setInterval(check, 60_000);
  document.addEventListener('visibilitychange', () => { if (!document.hidden) check(); });
}
