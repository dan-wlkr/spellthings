# spellthings

A spelling practice app for kids. You add your own weekly spellings and practise them through quick games, with stars, levels and streaks to keep it fun.

Live at [spellthings.danwalker.site](https://spellthings.danwalker.site)

## What's in it

- Games: Look, Cover, Write, Jumble, Gaps, Spelling Test and Test
- Words that stick: each right answer fills a box, three full boxes and a word is learnt, tricky words come back sooner
- Daily Challenge, Weekly Challenge and Daily Mix
- Built in word lists for each school year, plus your own lists
- Test: a real spelling test. Type the answers in the app and it marks them when handed in, or write them on paper (read out by the app or a grown-up, with a printable A4 answer sheet) for a grown-up to mark
- Several children on one device, each with their own progress

## Classes and scanning

Two features only work when spellthings is opened inside Claude:

- **Classes:** teachers set weekly spellings for their class, and families join with a class code
- **Scan a list:** photograph a spelling sheet and Claude turns it into a word list

On this site those parts are hidden, and everything else works as normal.

## Files

- `index.html` is the whole app
- `speech-worker.js` reads words aloud, so it works offline and sounds the same on every device

## iOS app

`ios/` has an Xcode project that wraps the app for iPhone and iPad. See [ios/README.md](ios/README.md).
