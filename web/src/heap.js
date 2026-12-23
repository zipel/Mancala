/* How seeds lie in a pit of 36: in one ring, two rings, or a ring round a single one, so that they never cover each other. At most 14 are
   shown, the number tells the rest. Also used by tools/picture.js. */
const HEAPS = Array.from({ length: 15 }, (_, n) => {
  const inner = n < 6 ? n : n < 9 ? 1 : n === 9 ? 2 : n < 13 ? 3 : 4, near = [0, 0, 10, 11.5, 14, 17][inner], far = n < 8 ? 19 : n === 8 ? 21 : n < 11 ? 25 : 27;
  return Array.from({ length: n }, (_, i) => {
    const a = i < inner ? 2 * Math.PI * i / inner + 0.6 * n : 2 * Math.PI * (i - inner) / (n - inner) + 0.6 * n + 0.4, r = i < inner ? near : far;
    return [r * Math.cos(a), r * Math.sin(a)];
  });
});
const heap = n => HEAPS[Math.min(n, 14)];
if (typeof module !== 'undefined') module.exports = { heap };
