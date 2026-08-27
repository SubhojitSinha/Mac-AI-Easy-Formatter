<div align="center">

# 🪄 Mac AI Easy Formatter

**Rewrite, sanitize, elaborate, or summarize any selected text — in any macOS app — with one hotkey.**

Built on [Hammerspoon](https://www.hammerspoon.org). Powered by your choice of **Gemini**, **Groq**, or a local **Ollama** model.

</div>

---

## ✨ What it does

Select text anywhere on your Mac — a Slack message, an email draft, a Notes doc, code comments — press **⌘⌥G**, and pick what you want done with it:

| # | Mood | What it does |
|---|------|--------------|
| 1 | **Professional** | Polishes tone and grammar |
| 2 | **Casual** | Makes it sound relaxed and conversational |
| 3 | **Elaborate** | Adds detail and context |
| 4 | **Concise** | Trims it down without losing meaning |
| 5 | **Sanitize** | Strips profanity / unprofessional language |
| 6 | **Empathetic** | Warms up the tone |
| 7 | **Assertive** | Makes it more direct and confident |
| 8 | **OpenProject Task** | Reformats rough notes into a task template |
| 9 | **Summarize** | Opens a popup with a clean, bulleted summary |

Every mood **replaces your selected text in place**. Summarize is the one exception — it opens a floating window instead, so your original text stays untouched.

<p align="center">
  <img src="assets/mood-picker-mockup.svg" alt="Mood picker showing options 1 through 9" width="600">
</p>

Summaries render as real Markdown — headings, bullet points, numbered lists, and **bold** key terms — in a dark, easy-to-read popup:

<p align="center">
  <img src="assets/summary-window-mockup.svg" alt="Summary popup window with bulleted summary" width="620">
</p>

> Mockups shown above — swap in real screenshots once you've tried it on your machine.

---

## 🧩 Requirements

- macOS
- [Hammerspoon](https://www.hammerspoon.org) (`brew install --cask hammerspoon`)
- An API key for **at least one** backend:
  - [Gemini](https://ai.google.dev/) API key, **or**
  - [Groq](https://console.groq.com/) API key, **or**
  - [Ollama](https://ollama.com) running locally with a model pulled (no key needed)

---

## 🚀 Installation

1. Install Hammerspoon and grant it **Accessibility** + **Input Monitoring** permission when macOS prompts (`System Settings → Privacy & Security`).
2. Copy both files from this repo into `~/.hammerspoon/`:
   ```bash
   cp init.lua summarize.lua ~/.hammerspoon/
   ```
3. Open `~/.hammerspoon/init.lua` and fill in the **CONFIG** section near the top — your API key(s) and which provider to use.
4. Click the Hammerspoon menu bar icon → **Reload Config** (or restart Hammerspoon).
5. Select some text anywhere, press **⌘⌥G**, and pick an option.

---

## ⚙️ Configuration

Everything lives at the top of `init.lua`:

```lua
-- Which backend powers BOTH the mood rewriter and Summarize.
-- Change this one line to switch everywhere at once.
AI_PROVIDER = "gemini"   -- "gemini" | "groq" | "ollama"

GEMINI_API_KEY = "..."
GEMINI_MODEL   = "gemini-2.5-flash"

GROQ_API_KEY = "..."
GROQ_MODEL   = "openai/gpt-oss-120b"

OLLAMA_MODEL = "llama3.2:1b"   -- expects `ollama serve` running locally
```

Switching providers is a one-line change — no other code needs to touch it. Ollama needs no key at all, just a running local server and a pulled model (`ollama pull llama3.2:1b`).

### Adding or editing moods

Moods live in the `MOODS` table in `init.lua`. Each one is just a name + a prompt:

```lua
{ name = "Casual", prompt = "Rewrite the following text in a casual, friendly tone..." }
```

Add, remove, or tweak entries freely — the picker updates automatically.

### Editing the summary prompt

The instruction sent to the AI for **Summarize** lives at the top of `summarize.lua` as `SUMMARY_PROMPT` — edit it directly to change tone, length, or format.

---

## ⌨️ Hotkeys

| Hotkey | Action |
|--------|--------|
| **⌘⌥G** | Open the mood/summarize picker for the selected text |
| **⌘⌥M** | Jump straight into a preset Google Meet room |

Change either binding via the `hs.hotkey.bind(...)` calls near the bottom of `init.lua`.

---

## 🔒 A note on API keys

`init.lua` is meant to live only at `~/.hammerspoon/init.lua` on your machine. If you're pushing this repo to GitHub, **do not commit your real API keys** — keep placeholder values in the repo and fill in real ones only in your local copy (or load them from an environment variable instead).

---

## 🛠 How it works

- **Hammerspoon** simulates ⌘C to grab your current selection, then ⌘V to paste the result back in place (for rewrite moods).
- `init.lua` owns the mood list, the picker UI, and a shared `callAI()` dispatcher that talks to Gemini, Groq, or Ollama depending on `AI_PROVIDER`.
- `summarize.lua` is a small module that reuses that same `callAI()` function, converts the AI's Markdown response into styled HTML, and renders it in a floating `hs.webview` window.

---

<div align="center">

Made for staying in flow — no copy-pasting into a chat window required.

</div>
