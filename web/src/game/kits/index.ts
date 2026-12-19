import { El } from '../elements';
import type { Combat } from '../combat';
import type { Kit } from './kit';
import { airKit } from './air';
import { earthKit } from './earth';
import { fireKit } from './fire';
import { lightningKit } from './lightning';
import { waterKit } from './water';

export function makeKit(el: El, c: Combat, remote = false): Kit {
  switch (el) {
    case El.Fire: return fireKit(c, remote);
    case El.Water: return waterKit(c, remote);
    case El.Earth: return earthKit(c, remote);
    case El.Lightning: return lightningKit(c, remote);
    case El.Air: return airKit(c, remote);
  }
}
