# Farsi Reader

Help a fluent Persian speaker practise reading posts they already follow. Show the original Persian first. Let the reader check pronunciation in Pinglish and meaning in English independently.

## Adding content

- Paste Persian text from any app, website or document. No source setup is required.
- Paste a public link to import a single post. If the reader cannot retrieve the Persian original, ask for the text. Never reconstruct it from an English translation.
- Add or remove supported channels, accounts or feeds by URL. On opening, show up to five new posts across all sources, skipping duplicates.

Keep importers separate from the reader. Each supplies the original Persian text plus the source name, author, date and link when available. Adding a platform leaves reading and revision unchanged.

For the first release, support automatic imports from any accessible public Telegram channel. Other platforms work through pasted text until their importers are available. Screenshot support can follow later.

## Reading a post

1. Show one sentence at a time in large, right-to-left Persian. Preserve the original spelling and punctuation.
2. Tap a word to see how it sounds in that sentence. Show unwritten vowels and mark ezâfe with **-e** or **-ye**. Flag uncertain readings.
3. Toggle **Pinglish** to reveal the whole sentence in Latin letters. Keep the written wording and show a familiar spoken form separately when useful.
4. Toggle **English** to check the meaning. Keep the Persian visible throughout.
5. Use **Next** or **Back** to move between sentences. Hide both answers on each new sentence.

## Example

امروز خبرهای ایران را خواندم.

**Pinglish** — Emruz khabarhâ-ye Irân râ khândam.

**English** — I read the news about Iran today.

Tapping **خبرهای** reveals *khabarhâ-ye*. Tapping **خواندم** shows *khândam* and the everyday pronunciation *khundam*.

## Revision

Save each tapped word locally with its pronunciation and original sentence. Count repeat lookups. Let the reader revisit a sentence with hints hidden, mark a word as learnt and export the revision list as Markdown.

## First release checks

- With no sources configured, paste Persian text and use all reading features.
- Follow two channels, refresh twice and check that each post appears once. Remove one channel and confirm the other still updates.
- Import a sentence by link and paste the same sentence manually. Check that both give the same reading and independent hints.
- Reopen the reader and confirm saved words are still available.
