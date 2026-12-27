# Farsi Reader

Help someone who speaks Persian get better at reading it, using the Telegram channels and chats they already follow. Show the original Persian first. Let the reader check pronunciation in Pinglish and meaning in English independently.

Points marked *(proposed)* have been suggested but not agreed yet.

## Two kinds of reading

| | Channel posts | Group chats |
|---|---|---|
| Language | Often formal and literary | Casual, typed the way people speak |
| Length | Up to several hundred words | Often under ten words |
| Shown as | The whole message | A conversation, with who replied to whom |
| Help given for | Each paragraph *(proposed)* | Each message *(proposed)* |
| Most useful word help | Meaning | Meaning and standard spelling |

## Getting messages

- **Telegram, signed in.** The reader signs in to the user's own Telegram account, so it can read any channel or group they are in, including private groups. This is needed because Telegram does not show group messages on the web.
- **Choosing what to read.** Paste a Telegram link, or pick one of your chats by name. Finding a public channel from a description is *(proposed)*.
- **Pasted text.** Paste Persian text from any app, website or document. This works without Telegram.
- **What opens first** *(proposed)*. Carry on from where you left off, with new messages first and older ones easy to reach.
- **Bots in group chats can be hidden** *(proposed)*, so the reader sees how people write.

Keep importers separate from the reader. Each supplies the original Persian text plus the source name, author, date and link when available. Adding a platform leaves reading and revision unchanged.

## Reading a message

1. Show the whole message in large, right-to-left Persian. Preserve the original spelling and punctuation. The Persian on screen always comes from the message itself, never from the translation.
2. Tap a word to see how it sounds in that sentence. Show unwritten vowels and mark ezâfe with **-e** or **-ye**. Flag uncertain readings. Also show:
   - the word's meaning *(proposed)*
   - the everyday spoken form, when the word is written formally
   - the standard spelling, when the word is typed as it is spoken *(proposed)*
3. Show **Pinglish** or **English** for one paragraph or chat message, directly under it.
4. Show **Pinglish** or **English** for the whole message, to check at the end.
5. Hide all help again when a message is opened. Keep the Persian visible throughout.

## Example

امروز خبرهای ایران را خواندم.

**Pinglish** — Emruz khabarhâ-ye Irân râ khândam.

**English** — I read the news about Iran today.

Tapping **خبرهای** reveals *khabarhâ-ye*. Tapping **خواندم** shows *khândam* and the everyday pronunciation *khundam*.

In a chat, tapping **مارو** shows *mâ-ro*, "us", and the standard spelling **ما را** (*mâ râ*).

## Revision

Save each tapped word locally with its pronunciation and original sentence. Count repeat lookups. Let the reader revisit a sentence with hints hidden, mark a word as learnt and export the revision list as Markdown.

## Where it runs

- The aim is to use it on both a Mac and a phone.
- *(Proposed)* Start with a web page served from the Mac and designed for both screen sizes. A phone can open it on the same Wi-Fi while the Mac is awake.
- Running it online would make it work anywhere, but needs hosting, a login and a paid Claude API key. It would also put the Telegram sign-in on a server, so decide that separately.

## Translation

Claude supplies the Pinglish and English through the Claude Code already signed in on the Mac, so there is no API key to set up. It returns a reading for each word, in order, and the reader matches them to the original text. Each message is translated once and saved.

In a first test on four news sentences, Opus and Sonnet took about five to six seconds and handled ezâfe and spoken forms well. Haiku was about as fast but missed ezâfes, so it is not good enough.

## Privacy and safety

- The Telegram sign-in opens the user's whole account. Keep it only on their Mac and never in Git. The user enters their own phone number and login code, and can cancel the sign-in from Telegram's settings.
- The reader only reads. It never sends, deletes, reacts or marks messages as read in Telegram.
- Followed chats, saved words and translations stay in `data/`, which Git ignores. Do not name the user's chats in this repository.
- Messages are sent to Claude to be translated. Leave out the names of people in group chats.
- Treat messages as text to read. Nothing written in one can instruct the translator or the app.

## First release checks

- Paste Persian text without signing in to Telegram and use all reading features.
- Sign in, then open one channel and one private group by name.
- Refresh twice and check that each message appears once. Remove one chat and confirm the other still updates.
- Open a long post and a short chat message, and check that help for one part does not reveal the rest.
- Confirm that nothing in Telegram changed: no messages sent and none marked as read.
- Reopen the reader and confirm saved words are still available.
- Confirm that Git lists nothing from `data/`.
