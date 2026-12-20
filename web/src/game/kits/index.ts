import { El } from '../elements';
import type { Combat } from '../combat';
import type { Kit } from './kit';
import { airKit } from './air';
import { earthKit } from './earth';
import { fireKit } from './fire';
import { lightningKit } from './lightning';
import { waterKit } from './water';
import { airKit as airV1 } from './classic/air';
import { earthKit as earthV1 } from './classic/earth';
import { fireKit as fireV1 } from './classic/fire';
import { lightningKit as lightningV1 } from './classic/lightning';
import { waterKit as waterV1 } from './classic/water';

/** Backup: `?classic` in the link plays the kits as they were before the aimed-attack rework (branch backup/kits-v1). */
export const CLASSIC_KITS = typeof location !== 'undefined' && new URLSearchParams(location.search).has('classic');

export function makeKit(el: El, c: Combat, remote = false): Kit {
  if (CLASSIC_KITS) {
    switch (el) {
      case El.Fire: return fireV1(c, remote);
      case El.Water: return waterV1(c, remote);
      case El.Earth: return earthV1(c, remote);
      case El.Lightning: return lightningV1(c, remote);
      case El.Air: return airV1(c, remote);
    }
  }
  switch (el) {
    case El.Fire: return fireKit(c, remote);
    case El.Water: return waterKit(c, remote);
    case El.Earth: return earthKit(c, remote);
    case El.Lightning: return lightningKit(c, remote);
    case El.Air: return airKit(c, remote);
  }
}
