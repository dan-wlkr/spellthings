# spellthings

A spelling practice app for kids and their parents. A grown-up types in the spellings that came home from school, and the child practises them through quick games, with stars, levels and streaks to keep it fun.

Live at [spellthings.danwalker.site](https://spellthings.danwalker.site)

## What's in it

- Games: Look, Cover, Write, Jumble, Gaps and Spelling Test
- Words that stick: each right answer fills a box, three full boxes and a word is learnt, tricky words come back sooner
- Daily Challenge, Weekly Challenge and Daily Mix
- Your own lists: type or paste the week's spellings (or add them while setting up a child) and they're ready to play. One list can go to several children at once
- Built in word lists for each school year
- Several children on one device, each with their own progress

## Phase 1: families

This first phase is for parents and children. Teacher mode, classes and class codes are switched off for now (`SCHOOLS` in `index.html`) and will come back when schools are added.

## Family accounts and sync

A grown-up can sign in from Settings → Family (email and a code, no passwords). The children, their lists and their progress are then saved online and shared with every grown-up in the family. Invite another grown-up from the same panel: they get a link or an 8 letter code. Children never sign in.

The app still plays from the copy on the device, so it works offline. Changes go up in the background and changes from other devices are merged in (each child is one record, and edits made on two devices at once are merged field by field). Sound and the Daily Mix stay per device.

The backend is [Supabase](https://supabase.com). The tables, access rules and family actions are in `supabase/migrations`.

## Scanning

**Scan a list** (photograph a spelling sheet and Claude turns it into a word list) only works when spellthings is opened inside Claude. On this site the button is hidden, and everything else works as normal.

## Files

- `index.html` is the whole app
- `speech-worker.js` reads words aloud, so it works offline and sounds the same on every device
- `supabase/migrations` sets up the database for family accounts
- `share.png` is the preview image shown when a link to the site is shared (WhatsApp, Messages, etc.)
