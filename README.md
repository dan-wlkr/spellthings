# spellthings

A spelling practice app for kids and their parents. A grown-up types in the spellings that came home from school, and the child practises them through quick games, with stars, levels and streaks to keep it fun.

Live at [spellthings.danwalker.site](https://spellthings.danwalker.site)

## What's in it

- Games: Look, Cover, Write, Jumble, Gaps, Spelling Test and Test
- Words that stick: each right answer fills a box, three full boxes and a word is learnt, tricky words come back sooner
- Daily Challenge, Weekly Challenge and Daily Mix
- Your own lists: type or paste the week's spellings (or add them while setting up a child) and they're ready to play. One list can go to several children at once
- Built in word lists for each school year
- Test: a real spelling test. Type the answers in the app and it marks them when handed in, or write them on paper (read out by the app or a grown-up, with a printable A4 answer sheet) for a grown-up to mark
- Several children on one device, each with their own progress

## Phase 1: families

This first phase is for parents and children. Teacher mode, classes and class codes are switched off for now (`SCHOOLS` in `index.html`) and will come back when schools are added.

## Scanning

**Scan a list** (photograph a spelling sheet and Claude turns it into a word list) only works when spellthings is opened inside Claude. On this site the button is hidden, and everything else works as normal.

## Files

- `index.html` is the whole app
- `speech-worker.js` reads words aloud, so it works offline and sounds the same on every device
