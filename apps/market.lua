local PAL = OS.PAL
local dot = string.char(46)
local RAW = "https://raw" .. dot .. "githubusercontent" .. dot .. "com/serafimsoff-creator/plpos/main/"
local API_ISSUES = "https://api" .. dot .. "github" .. dot .. "com/repos/serafimsoff-creator/plpos/issues"

local win = {
  title = "PLPOS Market",
  catalog = {},
  selected = 1,
  scroll = 1,
  user = nil,
  token = nil,
  status = "Ready."
}

local function loadAuth()
  if OS.bootFS and OS.bootFS.exists("/plpos_id.cfg") then
    local f = OS.bootFS.open("/plpos_id.cfg", "r")
    if f then
      local d = OS.bootFS.read(f, math.huge) or ""
      OS.bootFS.close(f)
      win.user = d:match("user=([^\r\n]+)")
      win.token = d:match("token=([^\r\n]+)")
    end
  end
end

local function saveAuth()
  if not OS.bootFS then return end
  if not win.user or not win.token then
    if OS.bootFS.exists("/plpos_id.cfg") then OS.bootFS.remove("/plpos_id.cfg") end
    return
  end
  local f = OS.bootFS.open("/plpos_id.cfg", "w")
  if f then
    OS.bootFS.write(f, "user=" .. win.user .. "\ntoken=" .. win.token .. "\n")
    OS.bootFS.close(f)
  end
end

local function jsonEscape(s)
  return tostring(s):gsub('\\', '\\\\'):gsub('"', '\\"'):gsub('\n', '\\n'):gsub('\r', '')
end

local function httpReq(url, postBody, headers)
  local inetAddr = component.list("internet")()
  if not inetAddr then return nil, "No Internet Card" end
  local inet = component.proxy(inetAddr)
  local h = {["User-Agent"] = "PLPOS-Market"}
  if headers then for k, v in pairs(headers) do h[k] = v end end
  local ok, req = pcall(inet.request, url, postBody, h)
  if not ok or not req then return nil, "Request failed" end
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
  local nocache = "?t=" .. tostring(math.floor(computer.uptime() * 1000))
  local raw, err = httpReq(RAW .. "store" .. dot .. "txt" .. nocache)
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
  self.status = "Loaded " .. #self.catalog .. " apps."
end

function win:installApp(item)
  if not item or not OS.bootFS then return end
  local nocache = "?t=" .. tostring(math.floor(computer.uptime() * 1000))
  local code, err = httpReq(RAW .. "apps/" .. item.file .. nocache)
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
    computer.beep(1200, 0.1)
    self.status = "Installed " .. item.name .. "!"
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
    self.status = "Removed " .. item.name .. "."
  end
end

function win:loginFlow()
  OS.openDialog("PLPOS ID Login", "Enter Developer Nickname:", win.user or "", function(u)
    if u == "" then return end
    OS.openDialog("PLPOS ID Auth", "Paste GitHub Publish Token:", "", function(t)
      if t == "" then return end
      win.user = u
      win.token = t
      saveAuth()
      computer.beep(1200, 0.1)
      win.status = "Logged in as @" .. u
    end)
  end)
end

function win:publishFlow()
  if not self.user or not self.token then
    self:loginFlow()
    return
  end
  OS.openDialog("Publish 1/4", "Local file path:", "/apps/", function(path)
    if not OS.bootFS or not OS.bootFS.exists(path) or OS.bootFS.isDirectory(path) then
      self.status = "ERROR: File not found!"
      return
    end
    local f = OS.bootFS.open(path, "r")
    local code = ""
    while true do
      local c = OS.bootFS.read(f, math.huge)
      if not c then break end
      code = code .. c
    end
    OS.bootFS.close(f)
    local fname = path:match("([^/]+)$")
    if not fname or not fname:match("%.lua$") then
      self.status = "ERROR: Must be .lua file!"
      return
    end
    OS.openDialog("Publish 2/4", "App Title:", fname:gsub("%.lua$", ""), function(title)
      if title == "" then return end
      OS.openDialog("Publish 3/4", "Category (Games/Tools/System):", "Tools", function(cat)
        if cat == "" then cat = "Tools" end
        OS.openDialog("Publish 4/4", "Short Description:", "Created in PLPOS", function(desc)
          self.status = "Uploading " .. fname .. "..."
          local issueTitle = string.format("[APP] %s | %s | %s | %s | %s", fname, title, cat, self.user, desc)
          local issueBody = "```lua\n" .. code .. "\n```"
          local payload = string.format('{"title":"%s","body":"%s"}', jsonEscape(issueTitle), jsonEscape(issueBody))
          local res, err = httpReq(API_ISSUES, payload, {
            ["Authorization"] = "Bearer " .. self.token,
            ["Accept"] = "application/vnd.github+json",
            ["Content-Type"] = "application/json"
          })
          if res and res:find('"number"') then
            computer.beep(1000, 0.1)
            computer.beep(1500, 0.15)
            self.status = "Published! Appears in ~20s."
          else
            self.status = "Upload failed! Check token."
          end
        end)
      end)
    end)
  end)
end

loadAuth()
win:fetchStore()

function win:draw(x, y, w, h)
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  local topBar = self.user
    and string.format("[Ref] [Get] [Del] [+Publish] [@%s]", self.user)
    or  "[Ref] [Get] [Del] [Login to Publish]"
  OS.text(x + 1, y, unicode.sub(topBar, 1, w - 2), PAL.WIN_FG, PAL.MENU_BG)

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
    if rx >= 2 and rx <= 6 then self:fetchStore()
    elseif rx >= 8 and rx <= 12 then self:installApp(self.catalog[self.selected])
    elseif rx >= 14 and rx <= 18 then self:removeApp(self.catalog[self.selected])
    elseif rx >= 20 and rx <= 37 then
      if self.user and rx >= 30 then
        self.user, self.token = nil, nil
        saveAuth()
        self.status = "Logged out."
      else
        self:publishFlow()
      end
    end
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
