/* The wooden board under the drawn watch, as an SVG: a carved Mancala board with glass seeds, the way they lie in a real game. 1000 units are
   the width of the drawn watch, 0 is its middle; the board reaches beyond the edges of a narrow page. */
const { heap } = require('../src/heap.js');
const SEEDS = ['#ff6b6b', '#ffd166', '#4ecdc4', '#c38bff', '#8fe36b', '#ff9f5a', '#7fb2ff'];                      // as in src/view.js
const POSITION = [1, 2, 4, 5, 2, 3, 9, 1, 2, 5, 2, 0, 5, 7]; // places 0 to 13, as in src/rules.js, after 20 moves of a recorded game
const PIT = 99, ROW = 166, COLUMNS = [-1074, -838, -602, 602, 838, 1074], STORE = 1298;

let seed = 11; const any = n => (seed = seed * 48271 % 2147483647) % n;
const bead = (x, y, color, r) => `<use href="#bead" transform="translate(${x.toFixed(1)} ${y.toFixed(1)}) scale(${(r / 30).toFixed(3)})" color="${color}"/>`;

function pit(x, y, place) {
  const n = POSITION[place], k = PIT / 36 * 0.93;
  return `<g transform="translate(${x} ${y})"><circle r="${PIT + 13}" fill="none" stroke="${place > 6 ? '#4fc3f7' : '#ffcf33'}" stroke-width="5"/><circle r="${PIT}" fill="url(#bowl)"/><circle r="${PIT - 3}" fill="none" stroke="url(#lip)" stroke-width="7"/>`
    + heap(n).map(([dx, dy], i) => bead(dx * k, dy * k, SEEDS[(place * 3 + i) % SEEDS.length], (n < 9 ? 9 : 8) * k)).join('') + '</g>';
}

// A store at one end: seeds in rows of two and three, a little out of line.
function store(x, place) {
  let left = POSITION[place], spots = [];
  for (let row = 0; left > 0; row++) for (let i = 0, many = Math.min(left, row % 2 ? 1 : 2); i < many; i++, left--) spots.push([(i - (many - 1) / 2) * 62 + any(13) - 6, row * 50 + any(9) - 4]);
  const top = Math.max(...spots.map(s => s[1])) / 2;
  return `<g transform="translate(${x} 0)"><rect x="-90" y="-286" width="180" height="572" rx="90" fill="none" stroke="${place > 6 ? '#4fc3f7' : '#ffcf33'}" stroke-width="5"/><rect x="-76" y="-272" width="152" height="544" rx="76" fill="url(#bowl2)"/><rect x="-73" y="-269" width="146" height="538" rx="73" fill="none" stroke="url(#lip)" stroke-width="7"/>`
    + spots.map(([dx, dy], i) => bead(dx, dy - top, SEEDS[(place + i * 2) % SEEDS.length], 26)).join('') + '</g>';
}

// Lines along the wood that bend a little.
function grain() {
  let d = '';
  for (let y = -350; y < 372; y += 18 + any(22)) {
    const bend = any(30) - 15, wave = 3 + any(9);
    d += `M-1440 ${y}C-900 ${y + bend} -600 ${y - bend} 0 ${y + wave}S900 ${y - wave} 1440 ${y + bend}`;
  }
  return `<path d="${d}" fill="none" stroke="#5a3214" stroke-width="3.5" opacity=".2" clip-path="url(#shape)"/>`;
}

function picture() {
  const rect = (y, more) => `<rect x="-1412" y="${y - 384}" width="2824" height="768" rx="210" ${more}/>`;
  return `<svg class="board" viewBox="-1500 -500 3000 1000" aria-hidden="true"><defs>
<linearGradient id="wood" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#c98f55"/><stop offset=".5" stop-color="#ab7039"/><stop offset="1" stop-color="#8e5729"/></linearGradient>
<radialGradient id="bowl" cy=".62" r=".62"><stop offset="0" stop-color="#7a4c24"/><stop offset="1" stop-color="#371f0e"/></radialGradient>
<linearGradient id="bowl2" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#371f0e"/><stop offset=".75" stop-color="#6d4320"/><stop offset="1" stop-color="#553216"/></linearGradient>
<linearGradient id="lip" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1d0f05" stop-opacity=".75"/><stop offset=".55" stop-color="#1d0f05" stop-opacity="0"/><stop offset="1" stop-color="#ffd9a3" stop-opacity=".7"/></linearGradient>
<radialGradient id="glass" cx=".36" cy=".3" r=".78"><stop offset="0" stop-color="#fff" stop-opacity=".7"/><stop offset=".3" stop-color="#fff" stop-opacity=".08"/><stop offset=".62" stop-color="#000" stop-opacity="0"/><stop offset="1" stop-color="#000" stop-opacity=".42"/></radialGradient>
<clipPath id="shape">${rect(0, '')}</clipPath>
<g id="bead"><ellipse cx="4" cy="10" rx="31" ry="29" fill="#120802" opacity=".45"/><circle r="30" fill="currentColor"/><circle r="30" fill="url(#glass)"/><ellipse cx="-10" cy="-13" rx="7" ry="5" fill="#fff" opacity=".9" transform="rotate(-35 -10 -13)"/></g>
</defs>${rect(34, 'fill="#000" opacity=".28"')}${rect(20, 'fill="#5d3616"')}${rect(0, 'fill="url(#wood)"')}${grain()}${rect(3, 'fill="none" stroke="#f0c48c" stroke-width="5" opacity=".5"').replace('height="768"', 'height="762"')}`
    + COLUMNS.map((x, i) => pit(x, ROW, i) + pit(x, -ROW, 12 - i)).join('') + store(STORE, 6) + store(-STORE, 13) + '</svg>';
}
// The buttons to try a level.
const levels = () => [0, 1, 2, 3, 4, 5, 6, 7, 8].map(i => `<button data-level="${i}" aria-label="Level ${i + 1}">${i + 1}</button>`).join('');

module.exports = { picture, levels };
