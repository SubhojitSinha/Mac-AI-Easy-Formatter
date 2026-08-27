------------------------------------------------------------------
-- Summarize Selected Text
-- Triggered from the mood picker (⌘⌥G, then pick "Summarize" / ⌘9).
-- Uses the global callAI(text, instruction, callback) + AI_PROVIDER
-- defined at the top of init.lua — change AI_PROVIDER there to switch
-- between Gemini, Groq, and Ollama for both rewriting AND summarizing.
------------------------------------------------------------------

local SUMMARY_PROMPT = "Summarize the following text in a clear, easy-to-understand format. "
  .. "Use short bullet points and numbered lists where helpful, and bold key terms. "
  .. "Keep it concise. Respond in Markdown."

-- Minimal HTML escaping + inline Markdown (bold/italic/code) --------
local function escapeHtml(s)
  return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function inlineMd(s)
  s = s:gsub("%*%*(.-)%*%*", "<strong>%1</strong>")
  s = s:gsub("%*(.-)%*", "<em>%1</em>")
  s = s:gsub("`(.-)`", "<code>%1</code>")
  return s
end

-- Very small Markdown -> HTML converter (headers, bullets, numbered
-- lists, paragraphs) — enough to render AI summaries cleanly.
local function markdownToHtml(md)
  local out, inList, listType = {}, false, nil
  local function closeList()
    if inList then
      table.insert(out, listType == "ul" and "</ul>" or "</ol>")
      inList, listType = false, nil
    end
  end
  for line in (md .. "\n"):gmatch("(.-)\n") do
    local t = line:match("^%s*(.-)%s*$")
    local bullet = t:match("^[%*%-]%s+(.*)")
    local numbered = t:match("^%d+%.%s+(.*)")
    local h1 = t:match("^#%s+(.*)")
    local h2 = t:match("^##%s+(.*)")
    local h3 = t:match("^###%s+(.*)")
    if bullet then
      if not inList or listType ~= "ul" then closeList(); table.insert(out, "<ul>"); inList, listType = true, "ul" end
      table.insert(out, "<li>" .. inlineMd(escapeHtml(bullet)) .. "</li>")
    elseif numbered then
      if not inList or listType ~= "ol" then closeList(); table.insert(out, "<ol>"); inList, listType = true, "ol" end
      table.insert(out, "<li>" .. inlineMd(escapeHtml(numbered)) .. "</li>")
    else
      closeList()
      if h1 then table.insert(out, "<h2>" .. inlineMd(escapeHtml(h1)) .. "</h2>")
      elseif h2 then table.insert(out, "<h3>" .. inlineMd(escapeHtml(h2)) .. "</h3>")
      elseif h3 then table.insert(out, "<h4>" .. inlineMd(escapeHtml(h3)) .. "</h4>")
      elseif t ~= "" then table.insert(out, "<p>" .. inlineMd(escapeHtml(t)) .. "</p>")
      end
    end
  end
  closeList()
  return table.concat(out, "\n")
end

-- Popup window -------------------------------------------------------
local summaryWebview = nil

local function renderWindow(bodyHtml)
  if not summaryWebview then return end
  local html = [[
  <html><head><meta charset="utf-8"><style>
    body { background:#1e1e1e; color:#e6e6e6; font-family:-apple-system,Helvetica,Arial,sans-serif;
           font-size:14px; line-height:1.5; padding:16px; margin:0; }
    h2,h3,h4 { color:#fff; margin-top:0.6em; margin-bottom:0.3em; }
    ul, ol { padding-left:20px; margin:0.4em 0; }
    li { margin-bottom:4px; }
    p { margin:0.5em 0; }
    code { background:#333; padding:2px 4px; border-radius:3px; }
    .status { color:#888; font-style:italic; }
  </style></head><body>]] .. bodyHtml .. [[</body></html>]]
  summaryWebview:html(html)
end

local function showSummaryWindow()
  if summaryWebview then summaryWebview:delete(); summaryWebview = nil end
  local screen = hs.screen.mainScreen():frame()
  local w, h = 520, 420
  local rect = hs.geometry.rect(screen.x + (screen.w - w) / 2, screen.y + (screen.h - h) / 2, w, h)
  summaryWebview = hs.webview.new(rect)
    :windowStyle({ "titled", "closable", "resizable" })
    :windowTitle("AI Summary")
    :level(hs.drawing.windowLevels.floating)
  summaryWebview:show()
  renderWindow('<p class="status">Summarizing…</p>')
end

-- Main action ---------------------------------------------------------
-- Called with the text that was already grabbed by the mood picker —
-- no separate clipboard grab, no separate hotkey.
local function summarizeText(text)
  if not text or text:match("^%s*$") then
    hs.alert.show("No text selected")
    return
  end

  showSummaryWindow()

  callAI(text, SUMMARY_PROMPT, function(result, err)
    if err then
      renderWindow('<p style="color:#ff6b6b;">Error: ' .. escapeHtml(err) .. '</p>')
      print(err)
      return
    end
    renderWindow(markdownToHtml(result))
  end)
end

-- Exposed globally so init.lua's mood picker can call into this module.
Summarize = {
  summarizeText = summarizeText,
}
