-- ============================================================================
-- PLPOS 1.0 Full System Updater (/apps/update.lua — Anti-Cache)
-- ============================================================================

local PAL = OS.PAL
local win = {
  title = "System Updater",
  status = "Press [Update All] or Enter key to start."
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

  computer.beep(800, 0.05)
  local inet = component.proxy(inetAddr)
  local dot = string.char(46)
  local USER = "serafimsoff-creator"
  local REPO = "plpos"
  local BRANCH = "main"
  local nocache = "?t=" .. tostring(math.floor(computer.uptime() * 1000))

  local RAW_URL = "https://raw" .. dot .. "githubusercontent" .. dot .. "com/" .. USER .. "/" .. REPO .. "/" .. BRANCH .. "/"
  local API_URL = "https://api" .. dot .. "github" .. dot .. "com/repos/" .. USER .. "/" .. REPO .. "/git/trees/" .. BRANCH .. "?recursive=1"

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

  -- 1. Скачиваем свежий /init.lua в обход кэша
  local initCode = download(RAW_URL .. "init" .. dot .. "lua" .. nocache)
  if not initCode or #initCode < 100 then
    self.status = "ERROR: Failed to download /init.lua!"
    computer.beep(300, 0.2)
    return
  end

  local hInit = OS.bootFS.open("/init.lua", "w")
  if not hInit then
    self.status = "ERROR: Cannot write /init.lua!"
    return
  end
  OS.bootFS.write(hInit, initCode)
  OS.bootFS.close(hInit)

  -- 2. Скачиваем все файлы из /apps/ в обход кэша
  local json = download(API_URL)
  if not json or json == "" then
    self.status = "WARNING: init.lua updated, API limit for /apps/"
    computer.beep(600, 0.2)
    return
  end

  if not OS.bootFS.exists("/apps") then
    OS.bootFS.makeDirectory("/apps")
  end

  local appCount = 0
  for path in json:gmatch('"path"%s*:%s*"([^"]+)"') do
    if path:match("^apps/[^/]+%.lua$") then
      local content = download(RAW_URL .. path .. nocache)
      if content and content ~= "" then
        local h = OS.bootFS.open("/" .. path, "w")
        if h then
          OS.bootFS.write(h, content)
          OS.bootFS.close(h)
          appCount = appCount + 1
        end
      end
    end
  end

  computer.beep(1000, 0.1)
  computer.beep(1500, 0.15)
  self.status = string.format("DONE! init.lua (%dB) + %d apps. Click [Reboot]!", #initCode, appCount)
end

function win:draw(x, y, w)
  OS.text(x + 2, y + 1, "Repo: serafimsoff-creator/plpos", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 2, "Full Update: /init.lua + all /apps/*.lua", PAL.HIGHLIGHT, PAL.WIN_BG)
  OS.text(x + 2, y + 4, "[Update All]", PAL.HIGH_TXT, PAL.HIGHLIGHT)
  OS.text(x + 17, y + 4, "[Reboot PC]", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(x + 2, y + 6, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry >= 3 and ry <= 6 then
    if rx >= 2 and rx <= 16 then
      self:runUpdate()
    elseif rx >= 17 and rx <= 30 then
      computer.shutdown(true)
    end
  end
end

function win:onKey(_, code)
  if code == 28 then
    self:runUpdate()
  end
end

return win
