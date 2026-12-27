# Farsi Reader

Practise reading Persian with real messages from the Telegram channels and groups you're in. The Persian comes first. Pinglish and English stay hidden until you ask for them.

A Mac app. It only reads Telegram: it never sends anything or marks messages as read.

## What you need

- A Mac with macOS 26 and Xcode 26 or later
- [Claude Code](https://claude.com/claude-code), signed in, for the translations
- A Telegram account

## Install

```bash
scripts/build-app.sh --install
```

The first build downloads Telegram's library (about 360 MB). Then open **Farsi Reader** from Applications in your home folder.

## Sign in

1. Sign in at [my.telegram.org](https://my.telegram.org), open **API development tools** and create an app. Any title and short name will do.
2. Copy the `api_id` and `api_hash` into Farsi Reader.
3. Enter your phone number, then the code Telegram sends you.

Only enter these in the app. To sign it out from your phone, open Telegram and go to Settings, then Devices.

## Use

- Press **+** to pick one of your chats or paste a Telegram link. For the group behind a channel's comments, paste the channel's link and tick the box.
- Read the Persian on the left, then press **Pinglish** or **English** beside a paragraph to check yourself. Right-click a message to show either for all of it. Words with a dotted underline are ones Claude isn't sure how to say.
- If something looks wrong, press **Try Again…** and say why if you know. A second model looks again and explains what it finds.
- Scroll up for older messages.
- **Settings** (the gear at the bottom left) changes the theme, and chooses light or dark. The **View** menu changes the text size and shows bots.

You can also open this folder in Claude Code and say what looks wrong. [AGENTS.md](AGENTS.md) tells it how to look up the message and correct it.

## Privacy

Your sign-in, chats and translations stay on your Mac. When you ask for a translation, that message goes to Claude, along with the few around it if it's from a group. Names of the people writing aren't sent, though names inside a message are.

See [design.md](design.md) for how it works and what's planned.
