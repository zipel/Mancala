/* The rules of Mancala (Kalah, six pits, four seeds) in C, as the reference for the watch app, and its nine opponents.
     clang -O2 -o /tmp/rules tools/rules.c
     /tmp/rules balance            how often each opponent beats the one below it
     /tmp/rules games > resources-test/games.json   games and searches, replayed by source/Tests.mc
   Places 0-5 are the pits of the lower side (0), 6 is its store; 7-12 and 13 belong to the upper side (1). Seeds go 0, 1 ... 13, 0. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

typedef struct { int p[14], turn, over; } Board;
static const Board START = { { 4, 4, 4, 4, 4, 4, 0, 4, 4, 4, 4, 4, 4, 0 }, 0, 0 };
static long looked; /* positions in the last search */

/* All seeds of a pit go round, one into each place but the other side's store. The last one in the own store: once more. The last one
   in an empty pit of the own side takes the seeds across, if there are any. When one side is empty, the rest goes to its owner. */
static void sow(Board *b, int pit) {
  int me = b->turn, store = me ? 13 : 6, skip = 19 - store, n = b->p[pit], k = pit, low = 0, high = 0;
  b->p[pit] = 0;
  while (n) { k = k == 13 ? 0 : k + 1; if (k == skip) continue; b->p[k]++; n--; }
  if (k != store && b->p[k] == 1 && (k > 6) == me && b->p[12 - k]) { b->p[store] += 1 + b->p[12 - k]; b->p[k] = b->p[12 - k] = 0; }
  for (int i = 0; i < 6; i++) { low += b->p[i]; high += b->p[7 + i]; }
  if (!low || !high) { b->p[6] += low; b->p[13] += high; for (int i = 0; i < 6; i++) b->p[i] = b->p[7 + i] = 0; b->over = 1; }
  if (k != store) b->turn = !me;
}

/* What a position is worth to the lower side, looking so many moves ahead. A second move in a row counts as one more. */
static int worth(const Board *b, int ahead, int low, int high) {
  int lead = b->p[6] - b->p[13]; looked++;
  if (b->over) return lead * 100;
  if (!ahead) return lead * 4;
  int best = b->turn ? 99999 : -99999;
  for (int i = 5; i >= 0 && low < high; i--) {
    int pit = b->turn * 7 + i; if (!b->p[pit]) continue;
    Board t = *b; sow(&t, pit); int x = worth(&t, ahead - 1, low, high);
    if (b->turn) { if (x < best) best = x; if (x < high) high = x; } else { if (x > best) best = x; if (x > low) low = x; }
  }
  return best;
}

/* How many moves an opponent looks ahead, and how often in a hundred it plays anything. The same table is in source/Rival.mc. */
static const int LEVELS[9][2] = { { 1, 80 }, { 1, 50 }, { 1, 25 }, { 1, 0 }, { 2, 15 }, { 2, 0 }, { 3, 0 }, { 4, 0 }, { 5, 0 } };
enum { NONE = 99999 };

static void rate(const Board *b, int ahead, int out[6]) {
  for (int i = 0; i < 6; i++) {
    out[i] = NONE; if (!b->p[b->turn * 7 + i]) continue;
    Board t = *b; sow(&t, b->turn * 7 + i); out[i] = worth(&t, ahead - 1, -99999, 99999);
  }
}
static int choose(const Board *b, int level) {
  int can[6], n = 0, rates[6], best[6], m = 0;
  for (int i = 0; i < 6; i++) if (b->p[b->turn * 7 + i]) can[n++] = i;
  if (rand() % 100 < LEVELS[level][1]) return can[rand() % n];
  looked = 0; rate(b, LEVELS[level][0], rates);
  for (int i = 0; i < 6; i++) if (rates[i] != NONE) {
    int x = m ? (rates[i] - rates[best[0]]) * (b->turn ? -1 : 1) : 0;
    if (x > 0) m = 0;
    if (x >= 0) best[m++] = i;
  }
  return best[rand() % m];
}
static void print(const int *p, int n) { printf("["); for (int i = 0; i < n; i++) printf("%s%d", i ? "," : "", p[i]); printf("]"); }

int main(int argc, char **argv) {
  if (argc > 1 && !strcmp(argv[1], "games")) {
    /* 24 whole games: the moves, a checksum, the end. Then positions with what each of the six moves is worth. */
    printf("{\"games\":[");
    for (int g = 0; g < 24; g++) {
      Board b = START; char way[200]; int n = 0; long sum = 1; srand(g + 1); b.turn = g % 5 == 4;
      printf("%s\n[%d,\"", g ? "," : "", b.turn);
      while (!b.over) {
        int i = choose(&b, g % 4 == 0 ? 0 : (g + n) % 6); sow(&b, b.turn * 7 + i); way[n++] = (char)('0' + i);
        for (int k = 0; k < 14; k++) sum = (sum * 31 + b.p[k]) % 1000003;
        sum = (sum * 31 + (b.over ? 2 : b.turn)) % 1000003;
      }
      way[n] = 0; printf("%s\",%ld,%d,%d]", way, sum, b.p[6], b.p[13]);
    }
    printf("\n],\"thoughts\":["); int out = 0;
    for (int g = 0; out < 30; g++) {
      Board b = START; int ahead = 1 + out % 5; srand(1000 + g); int stop = 4 + rand() % 30;
      while (!b.over && stop--) sow(&b, b.turn * 7 + choose(&b, rand() % 6));
      if (b.over) continue;
      int rates[6]; looked = 0; rate(&b, ahead, rates); if (looked > 170 || (ahead > 2 && looked < 40)) continue;
      printf("%s\n[", out++ ? "," : ""); print(b.p, 14); printf(",%d,%d,", b.turn, ahead); print(rates, 6); printf("]");
    }
    printf("\n]}\n"); return 0;
  }
  int games = argc > 2 ? atoi(argv[2]) : 400; srand(7);
  for (int level = 0; level < 9; level++) {
    int won = 0, drawn = 0; long most = 0, all = 0, moves = 0;
    for (int g = 0; g < games; g++) {
      Board b = START; int side = g % 2, below = level ? level - 1 : 0;
      while (!b.over) { int mine = b.turn == side; looked = 0; int i = choose(&b, mine ? level : below); if (mine) { all += looked; moves++; if (looked > most) most = looked; } sow(&b, b.turn * 7 + i); }
      int lead = b.p[6] - b.p[13]; if (side) lead = -lead; won += lead > 0; drawn += !lead;
    }
    printf("level %d (looks %d ahead, %2d%% anything): wins %2d%%, draws %2d%% against the one below; positions per move %ld, at most %ld\n", level + 1,
      LEVELS[level][0], LEVELS[level][1], 100 * won / games, 100 * drawn / games, all / moves, most);
  }
}
