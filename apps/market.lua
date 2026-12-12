local PAL, dot = OS.PAL, string.char(46)
local RAW = "https://raw" .. dot .. "githubusercontent" .. dot .. "com/serafimsoff-creator/plpos/main/"
local GATEWAY = "https://tiny-cake-d4eeplpos" .. dot .. "serafimsoff" .. dot .. "workers" .. dot .. "dev"
local win = {title = "PLPOS Market", catalog = {}, selected = 1, scroll = 1, status = "Ready."}

local function loadAuth()
  if OS.bootFS and OS.bootFS.exists("/plpos_id.cfg") then
    local f = OS.bootFS.open("/plpos_id.cfg", "r")
    local d = f and OS.bootFS.read(f, math.huge) or ""
    if f then OS.bootFS.close(f) end
    win.user, win.token = d:match("user=([^\r\n]+)"), d:match("token=([^\r\n]+)")
  end
end

local function saveAuth()
  if not OS.bootFS then return end
  if not win.user then OS.bootFS.remove("/plpos_id.cfg") return end
  local f = OS.bootFS.open("/plpos_id.cfg", "w")
  if f then OS.bootFS.write(f, "user="..win.user.."\ntoken="..win.token.."\n") OS.bootFS.close(f) end
end
local function http(u, body, hdr)
  local ia = component.list("internet")()
  if not ia then return nil, "No Internet" end
  local h = {["User-Agent"] = "PLPOS"}
  if hdr then for k, v in pairs(hdr) do h[k] = v end end
  local ok, r = pcall(component.proxy(ia).request, u, body, h)
  if not ok or not r then return nil, "Net Error" end
  local d = ""
  while true do local c = r.read(math.huge) if not c then break end d = d .. c end
  pcall(r.close)
  return d
end

function win:fetchStore()
  local raw = http(RAW .. "store" .. dot .. "txt?t=" .. math.floor(computer.uptime() * 1000))
  if not raw then self.status = "Store load error" return end
  self.catalog = {}
  for l in (raw .. "\n"):gmatch("([^\r\n]*)\r?\n") do
    local fl, nm, ct, ds = l:match("^([^|]+)|([^|]+)|([^|]+)|(.*)$")
    if fl then table.insert(self.catalog, {file=fl, name=nm, cat=ct, desc=ds, installed=OS.bootFS and OS.bootFS.exists("/apps/"..fl)}) end
  end
  self.selected, self.scroll, self.status = 1, 1, "Loaded " .. #self.catalog .. " apps."
end
function win:installApp(it)
  if not it then return end
  local c = http(RAW .. "apps/" .. it.file .. "?t=" .. math.floor(computer.uptime() * 1000))
  if c and #c > 10 then
    local f = OS.bootFS.open("/apps/" .. it.file, "w")
    OS.bootFS.write(f, c) OS.bootFS.close(f)
    it.installed, self.status = true, "Installed " .. it.name .. "!"
  end
end

function win:publishFlow()
  if not self.user then
    OS.openDialog("Login 1/2", "Nickname:", "", function(u)
      if u ~= "" then OS.openDialog("Login 2/2", "GitHub Token:", "", function(t) if t ~= "" then self.user, self.token = u, t saveAuth() self.status = "Logged in: @"..u end end) end
    end) return
  end
  OS.openDialog("Publish 1/3", "File path:", "/apps/", function(p)
    if not OS.bootFS.exists(p) then self.status = "File not found!" return end
    local f = OS.bootFS.open(p, "r") local code = OS.bootFS.read(f, math.huge) or "" OS.bootFS.close(f)
    local fn = p:match("([^/]+)$")
    OS.openDialog("Publish 2/3", "Title:", fn:gsub("%.lua$", ""), function(ti)
      OS.openDialog("Publish 3/3", "Description:", "By " .. self.user, function(ds)
        local esc = function(x) return x:gsub('\\','\\\\'):gsub('"','\\"'):gsub('\n','\\n'):gsub('\r','') end
        local pay = string.format('{"title":"[APP] %s | %s | Tools | %s | %s","body":"```lua\\n%s\\n```"}', fn, esc(ti), esc(self.user), esc(ds), esc(code))
        local res = http(API, pay, {["Authorization"]="Bearer "..self.token, ["Content-Type"]="application/json"})
        self.status = (res and res:find('"number"')) and "Published! Wait 20s." or "Upload failed!"
      end)
    end)
  end)
end

loadAuth() win:fetchStore()
function win:draw(x, y, w, h)
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(x+1, y, self.user and ("[Ref] [Get] [+Publish] [@"..self.user.."]") or "[Ref] [Get] [Login to Publish]", PAL.WIN_FG, PAL.MENU_BG)
  for i = 1, h - 4 do
    local it = self.catalog[self.scroll + i - 1]
    if it then
      local s = (self.scroll + i - 1 == self.selected)
      OS.rect(x, y+i, w, 1, s and PAL.HIGHLIGHT or PAL.WIN_BG, s and PAL.HIGH_TXT or PAL.WIN_FG, " ")
      OS.text(x+1, y+i, unicode.sub(string.format("[%s] %s %s", it.cat, it.name, it.installed and "[OK]" or "[GET]"), 1, w-2), s and PAL.HIGH_TXT or PAL.WIN_FG, s and PAL.HIGHLIGHT or PAL.WIN_BG)
    end
  end
  local cur = self.catalog[self.selected]
  OS.rect(x, y+h-3, w, 2, PAL.MENU_BG, PAL.WIN_FG, " ")
  if cur then OS.text(x+1, y+h-3, unicode.sub(cur.desc, 1, w-2), PAL.WIN_FG, PAL.MENU_BG) end
  OS.text(x+1, y+h-1, unicode.sub(self.status, 1, w-2), PAL.ACCENT, PAL.MENU_BG)
end

function win:onClick(rx, ry, _, h)
  if ry == 1 then
    if rx <= 6 then self:fetchStore() elseif rx <= 12 then self:installApp(self.catalog[self.selected]) else self:publishFlow() end
  elseif ry >= 2 and ry <= h - 4 then
    local idx = self.scroll + ry - 2
    if self.catalog[idx] then if self.selected == idx then self:installApp(self.catalog[idx]) else self.selected = idx end end
  end
end
return win
