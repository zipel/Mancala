# Mancala

The old seed game for round Garmin watches, laid out as a ring round the dial. Take the seeds of one of your pits and drop one
into each next place. Whoever has the most seeds in their store at the end wins. Play against the watch, which gets better every
time you win, or against a friend on the same watch. Free, no account, no internet, no permissions.

**[Play it in your browser](https://zipel.github.io/mancala/)**, with the same rules and the same nine opponents as on the watch.

![Three screens: a pit chosen that will catch a seed, seeds going round, and a level won](docs/images/screens.png)

- **Buttons:** Up and Down choose a pit, Start sows it, Back opens the pause list.
- **Touch:** tap a pit to choose it, tap it again to sow it.
- **Thick white ring:** the pit you chose. **Thin white ring:** where its last seed will fall. **Red ring:** seeds it will catch.
- **Nine levels:** a win takes you one up, a loss keeps you where you are.
- Leave at any time: the game goes on where you left it.

It runs on 118 round watches with Connect IQ, from the fēnix 5 and Forerunner 55 to the fēnix 8.

## The rules (Kalah)

1. Each side has six pits with four seeds each, and a store. Gold is yours: the lower pits and the store on the right.
2. Seeds go round against the clock, one into each place, but never into the other side's store.
3. If your last seed falls into your own store, you get an extra turn.
4. If your last seed falls into an empty pit of yours and there are seeds in the pit across, all of them go to your store.
5. When one side has no seeds left, the game is over, and the seeds on the other side go to that side's store.

## Building it

You need the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) and a developer key.

```
./build.sh run            build it and start it in the simulator (fēnix 8 47 mm)
./build.sh test           run the unit tests in the simulator
./build.sh demo           watch it play by itself
./build.sh release        the file to copy to a watch's GARMIN/APPS folder
```

`tools/rules.c` holds the same rules and the same opponents in C. It lets each level play against the one below, which it beats in
60 to 74% of the games, and it records games and decisions that the tests replay on the watch.

The digits are drawn from Roboto Condensed Bold (Apache License 2.0) by `tools/make-digits.js`.
