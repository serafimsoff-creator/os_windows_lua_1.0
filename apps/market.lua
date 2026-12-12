local PAL = OS.PAL
local win = {
  title = "PLPOS Market",
  catalog = {},
  selected = 1,
  scroll = 1,
  status = "Click [Refresh] to load catalog."
}

local dot = string.char(46)
local RAW = "https://raw" .. dot .. "githubusercontent" .. dot .. "com/serafimsoff-creator/plpos/main/"

local function dl(url)
  local inetAddr = component.list("internet")()
  if not inetAddr then return nil, "No Internet Card" end
  local inet = component.proxy(inetAddr)
  local nocache = "?t=" .. tostring(math.floor(computer.uptime() * 1000))
  local ok, req = pcall(inet.request, url .. nocache)
  if not ok or not req then return nil, "Connection failed" end
  local d = ""
  while true do
    local c, e = req.read(math.huge)
    if c then d = d .. c elseif e then return nil, tostring(e) else break end
  end
  pcall(req.close)
  return d
end
function win:checkInstalled()
  for _, item in ipairs(self.catalog) do
    item.installed = OS.bootFS and OS.bootFS.exists("/apps/" .. item.file) or false
  end
end

function win:fetchStore()
  local raw, err = dl(RAW .. "store" .. dot .. "txt")
  if not raw or raw == "" then
    self.status = "ERROR: " .. tostring(err or "store.txt missing")
    return
  end
  self.catalog = {}
  for line in (raw .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    local file, name, cat, desc = line:match("^([^|]+)|([^|]+)|([^|]+)|(.*)$")
    if file and name then
      table.insert(self.catalog, {
        file = file:match("^%s*(.-)%s*$"),
        name = name:match("^%s*(.-)%s*$"),
        cat  = cat:match("^%s*(.-)%s*$"),
        desc = desc:match("^%s*(.-)%s*$"),
        installed = false
      })
    end
  end
  self:checkInstalled()
  self.selected, self.scroll = 1, 1
  computer.beep(1100, 0.08)
  self.status = "Loaded " .. #self.catalog .. " apps."
end

function win:installApp(item)
  if not item or not OS.bootFS then return end
  local code, err = dl(RAW .. "apps/" .. item.file)
  if not code or code == "" then
    self.status = "ERROR: " .. tostring(err or "Download failed")
    return
  end
  if not OS.bootFS.exists("/apps") then OS.bootFS.makeDirectory("/apps") end
  local h = OS.bootFS.open("/apps/" .. item.file, "w")
  if h then
    OS.bootFS.write(h, code)
    OS.bootFS.close(h)
    item.installed = true
    computer.beep(1000, 0.08)
    computer.beep(1400, 0.12)
    self.status = "Installed " .. item.name .. "! Click [Ref] in [Programs]."
  end
end

function win:removeApp(item)
  if not item or not OS.bootFS then return end
  if item.file == "exec.lua" or item.file == "market.lua" or item.file == "update.lua" then
    self.status = "Protected system app!"
    return
  end
  local path = "/apps/" .. item.file
  if OS.bootFS.exists(path) then
    OS.bootFS.remove(path)
    item.installed = false
    computer.beep(700, 0.08)
    self.status = "Removed " .. item.name .. "."
  end
end

win:fetchStore()

function win:draw(x, y, w, h)
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(x + 1, y, "[Refresh]  [Install]  [Uninstall]", PAL.WIN_FG, PAL.MENU_BG)
  local listH = h - 5
  if listH <= 0 then return end
  if self.selected < self.scroll then self.scroll = self.selected end
  if self.selected >= self.scroll + listH then self.scroll = self.selected - listH + 1 end

  for i = 1, listH do
    local idx = self.scroll + i - 1
    local item = self.catalog[idx]
    local rowY = y + i
    if item then
      local isSel = (idx == self.selected)
      local bg = isSel and PAL.HIGHLIGHT or PAL.WIN_BG
      local fg = isSel and PAL.HIGH_TXT or PAL.WIN_FG
      OS.rect(x, rowY, w, 1, bg, fg, " ")
      local badge = item.installed and "[OK]" or "[GET]"
      local left = string.format("[%s] %s", item.cat, item.name)
      OS.text(x + 1, rowY, unicode.sub(left, 1, w - #badge - 3), fg, bg)
      OS.text(x + w - #badge - 1, rowY, badge, isSel and fg or (item.installed and 0x008000 or PAL.HIGHLIGHT), bg)
    else
      OS.rect(x, rowY, w, 1, PAL.WIN_BG, PAL.WIN_FG, " ")
    end
  end

  local cardY = y + listH + 1
  OS.rect(x, cardY, w, 3, PAL.MENU_BG, PAL.WIN_FG, " ")
  local cur = self.catalog[self.selected]
  if cur then
    OS.text(x + 1, cardY, unicode.sub(cur.name .. " (" .. cur.file .. ")", 1, w - 2), PAL.HIGHLIGHT, PAL.MENU_BG)
    OS.text(x + 1, cardY + 1, unicode.sub(cur.desc, 1, w - 2), PAL.WIN_FG, PAL.MENU_BG)
  end
  OS.rect(x, y + h - 1, w, 1, PAL.MENU_BG, PAL.ACCENT, " ")
  OS.text(x + 1, y + h - 1, unicode.sub(self.status, 1, w - 2), PAL.ACCENT, PAL.MENU_BG)
end

function win:onClick(rx, ry, _, h)
  local listH = h - 5
  if ry == 1 then
    if rx >= 2 and rx <= 10 then self:fetchStore()
    elseif rx >= 13 and rx <= 21 then self:installApp(self.catalog[self.selected])
    elseif rx >= 24 and rx <= 34 then self:removeApp(self.catalog[self.selected]) end
  elseif ry >= 2 and ry <= listH + 1 then
    local idx = self.scroll + (ry - 2)
    if self.catalog[idx] then
      if self.selected == idx then self:installApp(self.catalog[idx]) else self.selected = idx end
    end
  end
end

function win:onKey(_, code)
  if code == 200 and self.selected > 1 then self.selected = self.selected - 1
  elseif code == 208 and self.selected < #self.catalog then self.selected = self.selected + 1
  elseif code == 28 then self:installApp(self.catalog[self.selected]) end
end

return win
