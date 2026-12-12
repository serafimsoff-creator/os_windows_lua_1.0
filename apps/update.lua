-- ============================================================================
-- Windows 1.01 Auto-Tree GitHub Updater (/apps/update.lua — без files.txt)
-- ============================================================================

local PAL = OS.PAL
local win = {
  title = "GitHub Updater",
  status = "Ready (Auto-scans GitHub repo without files.txt)"
}

function win:runUpdate()
  local inetAddr = component.list("internet")()
  if not inetAddr then
    self.status = "ERROR: Internet Card not found!"
    computer.beep(300, 0.2)
    return
  end
  if not OS.bootFS then
    self.status = "ERROR: Boot drive not found!"
    return
  end

  local inet = component.proxy(inetAddr)
  local dot = string.char(46)
  local USER = "serafimsoff-creator"
  local REPO = "os_windows_lua_1" .. dot .. "0"
  local BRANCH = "main"

  local API_URL = "https://api" .. dot .. "github" .. dot .. "com/repos/" .. USER .. "/" .. REPO .. "/git/trees/" .. BRANCH .. "?recursive=1"
  local RAW_URL = "https://raw" .. dot .. "githubusercontent" .. dot .. "com/" .. USER .. "/" .. REPO .. "/" .. BRANCH .. "/"

  local function download(url)
    local ok, req = pcall(inet.request, url, nil, {["User-Agent"] = "OpenComputers"})
    if not ok or not req then return nil end
    local data = ""
    while true do
      local chunk, err = req.read(math.huge)
      if chunk then
        data = data .. chunk
      elseif err then
        return nil
      else
        break
      end
    end
    pcall(req.close)
    return data
  end

  self.status = "Scanning GitHub repository tree..."
  local json = download(API_URL)
  if not json or json == "" then
    self.status = "ERROR: GitHub API request failed!"
    computer.beep(300, 0.2)
    return
  end

  -- Собираем init.lua и все .lua файлы из папки apps/
  local targets = {}
  for path in json:gmatch('"path"%s*:%s*"([^"]+)"') do
    if path == "init.lua" or path:match("^apps/[^/]+%.lua$") then
      table.insert(targets, path)
    end
  end

  if #targets == 0 then
    self.status = "ERROR: No Lua files found in repo!"
    computer.beep(300, 0.2)
    return
  end

  if not OS.bootFS.exists("/apps") then
    OS.bootFS.makeDirectory("/apps")
  end

  local count = 0
  for _, path in ipairs(targets) do
    local content = download(RAW_URL .. path)
    if content and content ~= "" then
      local h = OS.bootFS.open("/" .. path, "w")
      if h then
        OS.bootFS.write(h, content)
        OS.bootFS.close(h)
        count = count + 1
      end
    end
  end

  computer.beep(1000, 0.1)
  computer.beep(1500, 0.15)
  self.status = "Updated " .. count .. " files! Click [Reboot PC]."
end

function win:draw(x, y, w)
  OS.text(x + 2, y + 1, "Source: serafimsoff-creator/os_windows_lua_1.0", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 2, "Mode: Automatic GitHub Tree Scan (No files.txt)", PAL.HIGHLIGHT, PAL.WIN_BG)
  OS.text(x + 2, y + 4, "[Update Now]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 17, y + 4, "[Reboot PC]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 6, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry == 5 then
    if rx >= 3 and rx <= 14 then
      self:runUpdate()
    elseif rx >= 18 and rx <= 28 then
      computer.shutdown(true)
    end
  end
end

return win
