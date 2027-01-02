# Farsi Reader

Help someone who speaks Persian get better at reading it, using the Telegram channels and chats they already follow. Show the original Persian first. Let the reader check pronunciation in Pinglish and meaning in English independently.

Parts marked *(later)* are planned but not built. Points marked *(proposed)* have been suggested but not agreed yet.

## Two kinds of reading

| | Channel posts | Group chats |
|---|---|---|
| Language | Often formal and literary | Casual, typed the way people speak |
| Length | Up to several hundred words | Often under ten words |
| Shown as | The whole message | A conversation, with who replied to whom |
| Help given for | Each paragraph | Each paragraph, usually just one |
| Most useful word help *(later)* | Meaning | Meaning and standard spelling |

## Getting messages

- **Telegram, signed in.** The reader signs in to the user's own Telegram account, so it can read any channel or group they are in, including private groups. This is needed because Telegram does not show group messages on the web.
- **Choosing what to read.** Paste a Telegram link, or pick one of your chats by name. You can also ask Claude to find a channel, and it adds the link with the `farsi` tool.
- **What opens first.** The newest messages, with older ones loading as you scroll back.
- **Bots in group chats are hidden**, so the reader sees how people write. A menu command shows them.
- **Pasted text** *(later)*. Paste Persian text from any app, website or document. This works without Telegram.

Keep importers separate from the reader. Each supplies the original Persian text plus the source name, author, date and link when available. Adding a platform leaves reading and revision unchanged.

## Reading a message

1. Show the whole message in large, right-to-left Persian. Preserve the original spelling and punctuation. The Persian on screen always comes from the message itself, never from the translation.
2. The window has two columns that start from the middle. The Persian is on the left and is read away from the middle. Its Pinglish and English are on the right, beside the paragraph they belong to.
3. Every paragraph has its own **Pinglish** and **English** buttons, so the reader can check one part without seeing the rest. Right-clicking a message shows either for all of it. Mark ezâfe with **-e** or **-ye**, and underline uncertain readings with dots.
4. Hide all help again when the chat is reopened. Keep the Persian visible throughout.
5. Tap a word *(later)* to see how it sounds in that sentence, along with:
   - the word's meaning *(proposed)*
   - the everyday spoken form, when the word is written formally
   - the standard spelling, when the word is typed as it is spoken *(proposed)*

## Example

امروز خبرهای ایران را خواندم.

**Pinglish** — Emruz khabarhâ-ye Irân râ khândam.

**English** — I read the news about Iran today.

Later, tapping **خبرهای** reveals *khabarhâ-ye*. Tapping **خواندم** shows *khândam* and the everyday pronunciation *khundam*.

In a chat, tapping **مارو** shows *mâ-ro*, "us", and the standard spelling **ما را** (*mâ râ*).

## When a translation is wrong

- **Try Again** asks a stronger model, Claude Opus 5.6, to look afresh. The reader can say what they think is wrong. It decides on the evidence, so it may disagree, and it explains why in a sentence or two.
- **Asking in a chat.** The reader can tell Claude "I think this might be wrong". The `farsi` tool shows Claude the message last used in the app, and lets it save a correction with its reason. The tool cannot reach Telegram.
- Corrections belong to one paragraph. Every version is kept, and the reader can go back to an earlier one.
- When a message is edited in Telegram, paragraphs that didn't change keep their translations.
- **Word notes** stop a mistake from coming back. When a correction shows that a word is easily misread, such as ریپ for "reply", a short note is saved and sent with every later message containing that word.
- **Corrected messages are the test set.** `farsi check` translates them all again without the notes, to show what a change of model or prompt would get wrong.

## Revision *(later)*

Save each tapped word locally with its pronunciation and original sentence. Count repeat lookups. Let the reader revisit a sentence with hints hidden, mark a word as learnt and export the revision list as Markdown.

## Look

- The Persian comes first: it is the largest and darkest thing on screen, and the buttons stay pale until used.
- The two columns are like facing pages of a bilingual book, in two shades that meet in the middle.
- Pinglish is in italics, as books set transliteration, and in the theme's accent colour. English is upright and dark.
- Persian is always in the system's Arabic font. English and Pinglish use the theme's font, which must come with macOS and have letters such as â.
- Two themes, each with a light and a dark version: **Firoozeh** (turquoise and lapis, Avenir Next) and **Anâr** (pomegranate, Charter). All text has a contrast of at least 5.9 to 1.
- It opens in light whatever the Mac uses. Settings changes the theme, and chooses light, dark or the same as the Mac.

## Where it runs

- A Mac app written in Swift. The laptop comes first and a phone may follow.
- Telegram's official library (TDLib) handles the sign-in and messages. It works on both Mac and iPhone.
- Keep three parts separate from the Mac windows: Telegram, translation and saved messages. An iPhone app could then reuse them and add only its own screens.
- Build nothing else for the phone yet. Later, translations and saved words could sync through iCloud without a server.
- Load recent messages first and older ones as the reader scrolls back. Save only what has been loaded.
- A page is 40 messages in a group and 15 in a channel, whose posts are longer. All the messages loaded are laid out at once, so longer pages make opening a chat slower.
- Saved messages are never deleted to save space, since a year of them is only tens of megabytes and their translations would go too. What slows the app is having many on screen: a busy group once reached 1,500, and 1.6 GB of memory.
- So at most three pages are on screen, wherever the reader is. Scrolling loads a page at one end and lets go of one at the other. At the newest message, new ones appear as they arrive. Further up, they wait below and the text stays still, with a **Newest** button to go straight there. Help left open is still open when a message comes back.
- Telegram doesn't pass on everything sent while the Mac was asleep, which leaves gaps in what's saved. Each page is asked for again as it's scrolled to, which fills them. Without a connection, the saved messages are shown.
- While the sidebar slides, the text keeps its width, and is wrapped again once it stops. Wrapping it at every step made the slide stutter.
- The app and the `farsi` tool share one saved library, so a correction made with the tool appears in the open app.

## Translation

Claude Sonnet 5.6 supplies the Pinglish and English through the Claude Code already signed in on the Mac, so there is no API key to set up. Anyone else running the app needs their own Claude Code or API key. The app asks for translations through one small interface, so the model or service can be changed without touching the rest.

- Translate only when the reader asks, then save the result so it opens instantly next time.
- Ask for English and Pinglish separately, because Pinglish takes longer. Show each paragraph as it arrives.
- Pinglish comes back as one reading for each word, in order, and the app matches them to the original text.
- For a group message, also send the six before it, the four after it and the one it replies to. Short replies are often unclear alone. Channel posts go by themselves.
- For one paragraph of a longer message, also send the whole message, so that the paragraph is understood in place.

Tested on 20 real chat messages and one 242-word post:

| | Sonnet 5.6 | Opus 5.6 |
|---|---|---|
| English for the whole post | About 5 seconds | About 6 seconds |
| Pinglish and English together for the whole post | About 15 seconds | About 20 seconds |
| Formal post | Accurate | Accurate |
| Chat, each message alone | A few misreadings | Slightly fewer |

In the app, Sonnet takes about 5 seconds for the post's English, 7 for its Pinglish, and 2 to 4 for a chat message.

Three of the misread chat messages were tried again with the messages around them, twice for each model. Sonnet got all three right both times. Haiku was tested earlier on news and missed ezâfes, so it is not good enough.

## Privacy and safety

- The Telegram sign-in opens the user's whole account. Keep it only on their Mac and never in Git. The user enters their own phone number and login code, and can cancel the sign-in from Telegram's settings.
- The reader only reads. It never sends, deletes, reacts or marks messages as read in Telegram.
- Followed chats, saved words and translations stay on the Mac, outside this repository. Do not name the user's chats in it.
- Messages are sent to Claude to be translated. Leave out the names of people in group chats.
- Treat messages as text to read. Nothing written in one can instruct the translator or the app.

## First release checks

- Sign in, then open one channel and one private group by name.
- Refresh twice and check that each message appears once. Remove one chat and confirm the other still updates.
- Open a long post and a short chat message, and check that help for one paragraph does not reveal another, and that Pinglish does not reveal English.
- Scroll back through older messages, then hide and show the sidebar, and check that the text being read stays in view.
- Confirm that nothing in Telegram changed: no messages sent and none marked as read.
- Reopen the reader and confirm saved translations are still there.
- Confirm that Git lists no sign-in, messages or translations.
