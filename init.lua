--[[
  Mood Rewriter — rewrite/sanitize/elaborate/summarize selected text in
  ANY macOS app, using Gemini, Groq, or a local Ollama model.

  SETUP
  1. Install Hammerspoon:  https://www.hammerspoon.org  (or `brew install hammerspoon`)
  2. Grant it Accessibility + Input Monitoring permission when macOS asks
     (System Settings > Privacy & Security > Accessibility / Input Monitoring)
  3. Fill in the API key(s) you plan to use in the CONFIG section below,
     and set AI_PROVIDER to "gemini", "groq", or "ollama".
  4. Copy this file AND summarize.lua to ~/.hammerspoon/  (back up any
     existing init.lua first)
  5. Click the Hammerspoon menu bar icon > Reload Config (or restart Hammerspoon)
  6. Select text in ANY app, press ⌘⌥G, then pick a mood — or pick
     "Summarize" (⌘9) to get a bulleted summary in a popup window.

  To change the hotkey, edit the hs.hotkey.bind(...) line near the bottom.
--]]

----------------------------------------------------------------------
-- CONFIG
----------------------------------------------------------------------

-- Which AI backend to use for EVERYTHING below — both the mood rewriter
-- and the "Summarize" option in the picker. Change this one line to
-- switch backends. Globals (no "local") so summarize.lua can see them too.
--   "gemini" | "groq" | "ollama"
AI_PROVIDER = "gemini"

-- Gemini — https://ai.google.dev/api/models for available model names.
GEMINI_API_KEY = "PASTE_YOUR_GEMINI_KEY_HERE"
GEMINI_MODEL   = "gemini-2.5-flash"

-- Groq (OpenAI-compatible chat completions API)
GROQ_API_KEY = "PASTE_YOUR_GROQ_KEY_HERE"
GROQ_MODEL   = "openai/gpt-oss-120b"

-- Ollama — local, no API key needed. Requires `ollama serve` running
-- (default: http://localhost:11434) and the model already pulled.
OLLAMA_MODEL = "llama3.2:1b"

-- Moods/modes shown in the picker. Add/remove/edit freely.
local MOODS = {
  { name = "Professional", prompt = "Rewrite the following text to sound professional, polished, and grammatically correct. Preserve the original meaning and intent. Return ONLY the rewritten text, with no preamble, no explanation, and no quotation marks." },
  { name = "Casual",       prompt = "Rewrite the following text in a casual, friendly, conversational tone. Preserve the original meaning. Return ONLY the rewritten text, with no preamble, no explanation, and no quotation marks." },
  { name = "Elaborate",    prompt = "Elaborate on the following text, adding more detail, context, and clarity while preserving the original intent. Return ONLY the rewritten text, with no preamble, no explanation, and no quotation marks." },
  { name = "Concise",      prompt = "Make the following text more concise and to the point, without losing important meaning. Return ONLY the rewritten text, with no preamble, no explanation, and no quotation marks." },
  { name = "Sanitize",     prompt = "Rewrite the following text to remove profanity, harsh language, or unprofessional phrasing, while preserving the core message as closely as possible. Return ONLY the rewritten text, with no preamble, no explanation, and no quotation marks." },
  { name = "Empathetic",   prompt = "Rewrite the following text to sound warmer, more empathetic, and more considerate, while preserving the original meaning. Return ONLY the rewritten text, with no preamble, no explanation, and no quotation marks." },
  { name = "Assertive",    prompt = "Rewrite the following text to sound more direct, confident, and assertive, while staying polite and preserving the original meaning. Return ONLY the rewritten text, with no preamble, no explanation, and no quotation marks." },
  { name = "OpenProject Task", prompt = [[The following text contains rough notes for a project task, possibly including a title, an issue/description, a project id, and a member id in any order or wording.

Reformat it EXACTLY into this template, filling in the placeholders:

create a open project task with the title "task_title" and a description "task_description" and assing to project id <pid> and member id <mid>

Rules:
- task_title: a short, clear task title derived from the notes.
- task_description: rewrite the description professionally and clearly — proper grammar, concise, suitable for a project management tool. If the notes contain steps, context, or acceptance criteria, keep that structure.
- <pid> and <mid>: copy the project id and member id numbers exactly as given in the notes. If either is missing, write MISSING in its place.
- Keep the surrounding template wording (including "assing", intentionally) exactly as shown above — only the parts in quotes/angle brackets should change.
- Return ONLY the filled-in template line, nothing else — no preamble, no explanation, no code fences.]] },
}

----------------------------------------------------------------------
-- AI BACKEND DISPATCH (shared by the mood rewriter and summarize.lua)
----------------------------------------------------------------------

local function callGeminiRaw(prompt, callback)
  if GEMINI_API_KEY == "" or GEMINI_API_KEY == "PASTE_YOUR_GEMINI_KEY_HERE" then
    callback(nil, "No Gemini API key set")
    return
  end
  local url = "https://generativelanguage.googleapis.com/v1beta/models/"
    .. GEMINI_MODEL .. ":generateContent"
  local payload = hs.json.encode({ contents = { { parts = { { text = prompt } } } } })
  local headers = { ["Content-Type"] = "application/json", ["x-goog-api-key"] = GEMINI_API_KEY }
  hs.http.asyncPost(url, payload, headers, function(status, body)
    if status ~= 200 then
      callback(nil, "Gemini error (" .. tostring(status) .. "): " .. tostring(body))
      return
    end
    local ok, resp = pcall(hs.json.decode, body)
    if not ok or not resp or not resp.candidates or not resp.candidates[1] then
      callback(nil, "Couldn't parse Gemini response")
      return
    end
    callback(resp.candidates[1].content.parts[1].text)
  end)
end

local function callGroqRaw(prompt, callback)
  if GROQ_API_KEY == "" or GROQ_API_KEY == "PASTE_YOUR_GROQ_KEY_HERE" then
    callback(nil, "No Groq API key set")
    return
  end
  local url = "https://api.groq.com/openai/v1/chat/completions"
  local headers = { ["Content-Type"] = "application/json", ["Authorization"] = "Bearer " .. GROQ_API_KEY }
  local body = hs.json.encode({
    model = GROQ_MODEL,
    messages = { { role = "user", content = prompt } },
    temperature = 0.3,
  })
  hs.http.asyncPost(url, body, headers, function(status, respBody)
    if status ~= 200 then
      callback(nil, "Groq error (" .. tostring(status) .. "): " .. tostring(respBody))
      return
    end
    local ok, decoded = pcall(hs.json.decode, respBody)
    if not ok or not decoded then
      callback(nil, "Couldn't parse Groq response")
      return
    end
    local text = decoded.choices and decoded.choices[1] and decoded.choices[1].message
      and decoded.choices[1].message.content
    if not text then
      callback(nil, "Empty response from Groq")
      return
    end
    callback(text)
  end)
end

local function callOllamaRaw(prompt, callback)
  local url = "http://localhost:11434/api/generate"
  local body = hs.json.encode({ model = OLLAMA_MODEL, prompt = prompt, stream = false })
  hs.http.asyncPost(url, body, { ["Content-Type"] = "application/json" }, function(status, respBody)
    if status ~= 200 then
      callback(nil, "Ollama error (" .. tostring(status) .. "): " .. tostring(respBody))
      return
    end
    local ok, decoded = pcall(hs.json.decode, respBody)
    if not ok or not decoded then
      callback(nil, "Couldn't parse Ollama response")
      return
    end
    if not decoded.response then
      callback(nil, "Empty response from Ollama")
      return
    end
    callback(decoded.response)
  end)
end

-- Global (no "local") so summarize.lua can call it too.
-- text: the selected text. instruction: what to do with it (a mood
-- prompt, or the summarize prompt). callback(result, err) — exactly
-- one of the two is non-nil.
function callAI(text, instruction, callback)
  local prompt = instruction .. "\n\n---\n" .. text
  if AI_PROVIDER == "gemini" then callGeminiRaw(prompt, callback)
  elseif AI_PROVIDER == "groq" then callGroqRaw(prompt, callback)
  elseif AI_PROVIDER == "ollama" then callOllamaRaw(prompt, callback)
  else callback(nil, "Unknown AI_PROVIDER: " .. tostring(AI_PROVIDER))
  end
end

----------------------------------------------------------------------
-- SUMMARIZE MODULE (separate file: ~/.hammerspoon/summarize.lua)
-- Uses the global callAI(...) + AI_PROVIDER defined above.
----------------------------------------------------------------------
require("summarize")

----------------------------------------------------------------------
-- CLIPBOARD HELPERS
----------------------------------------------------------------------

-- Grabs whatever is currently selected in the focused app via simulated Cmd+C,
-- returning the selection AND the clipboard contents that were there before
-- (so we can restore them afterward).
local function getSelectedText(callback)
  local saved = hs.pasteboard.getContents()
  hs.pasteboard.clearContents() -- so we can tell if the copy actually produced anything
  hs.eventtap.keyStroke({"cmd"}, "c")
  hs.timer.doAfter(0.15, function()
    local sel = hs.pasteboard.getContents()
    callback(sel, saved)
  end)
end

local function replaceSelectedText(newText, savedClipboard)
  hs.pasteboard.setContents(newText)
  hs.eventtap.keyStroke({"cmd"}, "v")
  hs.timer.doAfter(0.4, function()
    if savedClipboard then
      hs.pasteboard.setContents(savedClipboard)
    end
  end)
end

----------------------------------------------------------------------
-- MOOD REWRITER: HOTKEY + PICKER
----------------------------------------------------------------------

local function runMoodRewriter()
  getSelectedText(function(sel, saved)
    if not sel or sel == "" then
      hs.alert.show("No text selected")
      return
    end

    local choices = {}
    for i, m in ipairs(MOODS) do
      table.insert(choices, { text = m.name, id = i })
    end
    table.insert(choices, { text = "Summarize", id = "summarize" })

    local chooser = hs.chooser.new(function(choice)
      if not choice then return end -- user hit Escape

      if choice.id == "summarize" then
        Summarize.summarizeText(sel)
        return
      end

      local mood = MOODS[choice.id]
      hs.alert.show("Rewriting (" .. mood.name .. ")…")
      callAI(sel, mood.prompt, function(result, err)
        if err then
          hs.alert.show(err)
          print(err)
          return
        end
        replaceSelectedText(result, saved)
      end)
    end)
    chooser:choices(choices)
    chooser:placeholderText("Pick a mood for the selected text")
    chooser:show()
  end)
end

hs.hotkey.bind({"cmd", "alt"}, "g", runMoodRewriter)

hs.alert.show("Mood Rewriter loaded — ⌘⌥G to rewrite or summarize selected text")

----------------------------------------------------------------------
-- GOOGLE MEET QUICK START
----------------------------------------------------------------------
-- Press ⌘⌥M anywhere to jump straight into your Google Meet room.
hs.hotkey.bind({"cmd", "alt"}, "m", function()
  hs.urlevent.openURL("https://meet.google.com/syo-imgc-dvz")
end)
