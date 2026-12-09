-- ============================================================================
-- Windows 1.01 Modular Kernel v2.0 (Double Buffering + Programs Menu)
-- ============================================================================

local gpu = component.proxy(component.list("gpu")())
local screen = component.list("screen")()
gpu.bind(screen)

local maxW, maxH = gpu.maxResolution()
local W = math.min(maxW, 80)
local H = math.min(maxH, 25)
gpu.setResolution(W, H)

local bootAddr = computer.getBootAddress and computer.getBootAddress()
if not bootAddr then
  for addr in component.list("filesystem") do
    if addr ~= computer.tmpAddress() then
      bootAddr = addr
      break
    end
  end
end
local bootFS = bootAddr and component.proxy(bootAddr) or nil

-- ============================================================================
-- Двойной буфер экрана (Double Buffering — устраняет любое мерцание)
-- ============================================================================
local curCh, curFg, curBg = {}, {}, {}
local oldCh, oldFg, oldBg = {}, {}, {}

for y = 1, H do
  curCh[y], curFg[y], curBg[y] = {}, {}, {}
  oldCh[y], oldFg[y], oldBg[y] = {}, {}, {}
  for x = 1, W do
    curCh[y][x], curFg[y][x], curBg[y][x] = " ", 0xFFFFFF, 0x000000
    oldCh[y][x], oldFg[y][x], oldBg[y][x] = "\0", -1, -1
  end
end

local function flushScreen()
  local lastFg, lastBg = -1, -1
  for y = 1, H do
    local x = 1
    while x <= W do
      local ch = curCh[y][x]
      local fg = curFg[y][x]
      local bg = curBg[y][x]
      if ch ~= oldCh[y][x] or fg ~= oldFg[y][x] or bg ~= oldBg[y][x] then
        local run = {ch}
        oldCh[y][x], oldFg[y][x], oldBg[y][x] = ch, fg, bg
        local nx = x + 1
        while nx <= W do
          local nch, nfg, nbg = curCh[y][nx], curFg[y][nx], curBg[y][nx]
          if (nch ~= oldCh[y][nx] or nfg ~= oldFg[y][nx] or nbg ~= oldBg[y][nx])
             and nbg == bg and (nch == " " or nfg == fg) then
            table.insert(run, nch)
            oldCh[y][nx], oldFg[y][nx], oldBg[y][nx] = nch, nfg, nbg
            nx = nx + 1
          else
            break
          end
        end
        if bg ~= lastBg then gpu.setBackground(bg) lastBg = bg end
        if fg ~= lastFg then gpu.setForeground(fg) lastFg = fg end
        gpu.set(x, y, table.concat(run))
        x = nx
      else
        x = x + 1
      end
    end
  end
end

-- ============================================================================
-- Глобальное API ОС (для всех приложений в /apps/)
-- ============================================================================
_G.OS = {
  W = W,
  H = H,
  bootAddr = bootAddr,
  bootFS = bootFS,
  PAL = {
    DESKTOP   = 0x008080,
    WIN_BG    = 0xFFFFFF,
    WIN_FG    = 0x000000,
    TITLE_ACT = 0x000080,
    TITLE_INA = 0x808080,
    TITLE_TXT = 0xFFFFFF,
    MENU_BG   = 0xC0C0C0,
    BORDER    = 0x000000,
    HIGHLIGHT = 0x0000AA,
    HIGH_TXT  = 0xFFFFFF,
    ACCENT    = 0xAA0000
  }
}

function OS.rect(x, y, w, h, bg, fg, ch)
  ch = ch or " "
  for py = math.max(1, y), math.min(H, y + h - 1) do
    for px = math.max(1, x), math.min(W, x + w - 1) do
      curCh[py][px] = ch
      if fg then curFg[py][px] = fg end
      if bg then curBg[py][px] = bg end
    end
  end
end

function OS.text(x, y, str, fg, bg)
  if y < 1 or y > H then return end
  str = tostring(str)
  local len = unicode.len(str)
  for i = 1, len do
    local px = x + i - 1
    if px >= 1 and px <= W then
      curCh[y][px] = unicode.sub(str, i, i)
      if fg then curFg[y][px] = fg end
      if bg then curBg[y][px] = bg end
    end
  end
end

function OS.box(x, y, w, h, bg, fg)
  OS.rect(x, y, w, h, bg, fg, " ")
  if w >= 2 and h >= 2 then
    OS.text(x, y, "+" .. string.rep("-", w - 2) .. "+", fg, bg)
    OS.text(x, y + h - 1, "+" .. string.rep("-", w - 2) .. "+", fg, bg)
    for i = 1, h - 2 do
      OS.text(x, y + i, "|", fg, bg)
      OS.text(x + w - 1, y + i, "|", fg, bg)
    end
  end
end

function OS.inRect(px, py, x, y, w, h)
  return px >= x and px < x + w and py >= y and py < y + h
end

function OS.splitLines(str)
  local res = {}
  local pos = 1
  local len = #str
  while pos <= len do
    local nl = str:find("\n", pos, true)
    if nl then
      table.insert(res, str:sub(pos, nl - 1):gsub("\r$", ""))
      pos = nl + 1
    else
      table.insert(res, str:sub(pos):gsub("\r$", ""))
      break
    end
  end
  if #res == 0 then res = {""} end
  return res
end

-- ============================================================================
-- Оконный менеджер и меню Programs
-- ============================================================================
local windows = {}
local minimized = {}
local activeIdx = 1
local sysMenuOpen = false
local progMenuOpen = false
local progList = {}
local progScroll = 1
local dialog = nil

local function refreshPrograms()
  progList = {}
  if bootFS and bootFS.exists("/apps") then
    local list = bootFS.list("/apps") or {}
    table.sort(list)
    for _, f in ipairs(list) do
      local id = f:match("^(.+)%.lua$")
      if id then
        table.insert(progList, id)
      end
    end
  end
end

function OS.openDialog(title, prompt, initial, callback)
  dialog = {
    title = title,
    prompt = prompt,
    value = initial or "",
    callback = callback
  }
end

function OS.openApp(id, arg)
  for i, w in ipairs(windows) do
    if w.id == id then
      activeIdx = i
      if arg and w.loadTarget then w:loadTarget(arg) end
      return
    end
  end
  for i, w in ipairs(minimized) do
    if w.id == id then
      table.remove(minimized, i)
      if #windows >= 2 then table.insert(minimized, table.remove(windows, 1)) end
      table.insert(windows, w)
      activeIdx = #windows
      if arg and w.loadTarget then w:loadTarget(arg) end
      return
    end
  end

  local path = "/apps/" .. id .. ".lua"
  if not bootFS or not bootFS.exists(path) then
    OS.openDialog("Error", "App not found: " .. path, "", function() end)
    return
  end

  local h = bootFS.open(path, "r")
  local code = ""
  repeat
    local c = bootFS.read(h, math.huge)
    code = code .. (c or "")
  until not c
  bootFS.close(h)

  local fn, err = load(code, "=" .. path)
  if not fn then
    OS.openDialog("Syntax Error", tostring(err):sub(1, 34), "", function() end)
    return
  end

  local ok, newWin = pcall(fn, arg)
  if not ok or type(newWin) ~= "table" then
    OS.openDialog("App Error", tostring(newWin):sub(1, 34), "", function() end)
    return
  end

  newWin.id = id
  if #windows >= 2 then
    table.insert(minimized, table.remove(windows, 1))
  end
  table.insert(windows, newWin)
  activeIdx = #windows
end

local function bootSplash()
  computer.beep(880, 0.08)
  computer.beep(1174, 0.12)
  OS.rect(1, 1, W, H, 0x000080, 0xFFFFFF, " ")
  local cx, cy = math.floor(W / 2), math.floor(H / 2)
  OS.rect(cx - 12, cy - 5, 11, 4, 0x00AAAA, 0xFFFFFF, " ")
  OS.rect(cx + 1,  cy - 5, 11, 4, 0x00AAAA, 0xFFFFFF, " ")
  OS.rect(cx - 12, cy,     11, 4, 0x00AAAA, 0xFFFFFF, " ")
  OS.rect(cx + 1,  cy,     11, 4, 0x00AAAA, 0xFFFFFF, " ")
  OS.text(cx - 10, cy + 6, "Microsoft Windows 1.01", 0xFFFFFF, 0x000080)
  OS.text(cx - 12, cy + 7, "Double-Buffered Modular OS", 0xC0C0C0, 0x000080)
  flushScreen()
  local deadline = computer.uptime() + 1.0
  while computer.uptime() < deadline do
    local ev = {computer.pullSignal(deadline - computer.uptime())}
    if ev[1] == "touch" or ev[1] == "key_down" then break end
  end
end

local function drawUI()
  local PAL = OS.PAL
  OS.rect(1, 2, W, H - 2, PAL.DESKTOP, 0xFFFFFF, " ")

  -- Верхняя панель
  OS.rect(1, 1, W, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(2, 1, "[System]", PAL.WIN_FG, sysMenuOpen and PAL.HIGHLIGHT or PAL.MENU_BG)
  OS.text(11, 1, "[Programs]", PAL.WIN_FG, progMenuOpen and PAL.HIGHLIGHT or PAL.MENU_BG)
  OS.text(23, 1, "Exec  Notepad  Calc  Control", PAL.WIN_FG, PAL.MENU_BG)
  OS.text(W - 6, 1, "[Tile]", PAL.WIN_FG, PAL.MENU_BG)

  -- Отрисовка окон
  local areaY, areaH = 2, H - 2
  for i, win in ipairs(windows) do
    local wx, ww
    if #windows == 1 then
      wx, ww = 1, W
    else
      local half = math.floor(W / 2)
      if i == 1 then wx, ww = 1, half else wx, ww = half + 1, W - half end
    end
    win._rect = {x = wx, y = areaY, w = ww, h = areaH}

    OS.box(wx, areaY, ww, areaH, PAL.WIN_BG, PAL.BORDER)
    local tBg = (i == activeIdx) and PAL.TITLE_ACT or PAL.TITLE_INA
    OS.rect(wx + 1, areaY, ww - 2, 1, tBg, PAL.TITLE_TXT, " ")
    OS.text(wx + 2, areaY, unicode.sub(win.title or win.id, 1, ww - 10), PAL.TITLE_TXT, tBg)
    OS.text(wx + ww - 7, areaY, "[_][X]", PAL.TITLE_TXT, tBg)

    if win.draw then
      win:draw(wx + 1, areaY + 1, ww - 2, areaH - 2)
    end
  end

  -- Нижний трей
  OS.rect(1, H, W, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  local tx = 2
  for _, mw in ipairs(minimized) do
    local tag = "[" .. (mw.title or mw.id) .. "]"
    OS.text(tx, H, tag, PAL.WIN_FG, 0xA0A0A0)
    mw._trayX = {tx, tx + unicode.len(tag) - 1}
    tx = tx + unicode.len(tag) + 2
  end
  OS.text(W - 14, H, "Windows 1.01", PAL.WIN_FG, PAL.MENU_BG)

  -- Меню [System]
  if sysMenuOpen then
    OS.box(2, 2, 20, 8, PAL.MENU_BG, PAL.BORDER)
    OS.text(4, 3, "Programs  >", PAL.WIN_FG, PAL.MENU_BG)
    OS.text(4, 4, "About Windows", PAL.WIN_FG, PAL.MENU_BG)
    OS.text(4, 5, "Tile Swap", PAL.WIN_FG, PAL.MENU_BG)
    OS.text(4, 6, "Reboot PC", PAL.WIN_FG, PAL.MENU_BG)
    OS.text(4, 7, "Shutdown PC", PAL.WIN_FG, PAL.MENU_BG)
  end

  -- Выпадающее меню [Programs] (вмещает сколько угодно программ с прокруткой)
  if progMenuOpen then
    local maxVis = math.min(14, H - 5)
    local boxH = math.max(4, maxVis + 3)
    local boxW = 22
    local px = sysMenuOpen and 21 or 11
    OS.box(px, 2, boxW, boxH, PAL.MENU_BG, PAL.BORDER)
    OS.text(px + 2, 2, string.format("Apps (%d)", #progList), PAL.TITLE_TXT, PAL.TITLE_ACT)
    for i = 1, maxVis do
      local idx = progScroll + i - 1
      local id = progList[idx]
      if id then
      local label = id:sub(1, 1):upper() .. id:sub(2)
OS.text(px + 2, 2 + i, unicode.sub(label, 1, boxW - 4), PAL.WIN_FG, PAL.MENU_BG)
end
end
OS.text(px + 2, 2 + boxH - 1, "[Up] [Dn] [Ref]", PAL.HIGHLIGHT, PAL.MENU_BG)
end
-- Модальный диалог
if dialog then
local dw, dh = 40, 7
local dx, dy = math.floor((W - dw) / 2), math.floor((H - dh) / 2)
OS.box(dx, dy, dw, dh, PAL.MENU_BG, PAL.BORDER)
OS.rect(dx + 1, dy, dw - 2, 1, PAL.TITLE_ACT, PAL.TITLE_TXT, " ")
OS.text(dx + 2, dy, dialog.title, PAL.TITLE_TXT, PAL.TITLE_ACT)
OS.text(dx + 2, dy + 2, dialog.prompt, PAL.WIN_FG, PAL.MENU_BG)
OS.rect(dx + 2, dy + 3, dw - 4, 1, 0x000000, 0xFFFFFF, " ")
OS.text(dx + 2, dy + 3, unicode.sub(dialog.value .. "_", 1, dw - 4), 0xFFFFFF, 0x000000)
OS.text(dx + 2, dy + 5, "[OK]  [Cancel]", PAL.WIN_FG, PAL.MENU_BG)
end
flushScreen()
end
bootSplash()
refreshPrograms()
OS.openApp("exec")
while true do
drawUI()
local ev = {computer.pullSignal(0.5)}
local name = ev[1]
if name == "scroll" and progMenuOpen then
local dir = ev[5]
local maxVis = math.min(14, H - 5)
if dir < 0 and progScroll + maxVis <= #progList then
progScroll = progScroll + 1
elseif dir > 0 and progScroll > 1 then
progScroll = progScroll - 1
end
elseif name == "touch" then
local x, y, btn = ev[3], ev[4], ev[5]
if dialog then
local dw, dh = 40, 7
local dx, dy = math.floor((W - dw) / 2), math.floor((H - dh) / 2)
if y == dy + 5 then
if x >= dx + 2 and x <= dx + 5 then
local cb, val = dialog.callback, dialog.value
dialog = nil
if cb then cb(val) end
elseif x >= dx + 8 and x <= dx + 15 then
dialog = nil
end
end
elseif progMenuOpen then
local maxVis = math.min(14, H - 5)
local boxH = math.max(4, maxVis + 3)
local boxW = 22
local px = sysMenuOpen and 21 or 11
if OS.inRect(x, y, px, 2, boxW, boxH) then
if y == 2 + boxH - 1 then
if x >= px + 2 and x <= px + 5 and progScroll > 1 then
progScroll = progScroll - 1
elseif x >= px + 7 and x <= px + 10 and progScroll + maxVis <= #progList then
progScroll = progScroll + 1
elseif x >= px + 12 and x <= px + 16 then
refreshPrograms()
progScroll = 1
end
else
local idx = progScroll + (y - 3)
if progList[idx] then
local targetId = progList[idx]
progMenuOpen = false
sysMenuOpen = false
OS.openApp(targetId)
end
end
else
progMenuOpen = false
sysMenuOpen = false
end
elseif sysMenuOpen then
if OS.inRect(x, y, 2, 2, 20, 8) then
if y == 3 then
refreshPrograms()
progMenuOpen = true
else
sysMenuOpen = false
if y == 4 then OS.openDialog("About", "Windows 1.01 Modular v2.0", "", function() end)
elseif y == 5 and #windows == 2 then windows[1], windows[2] = windows[2], windows[1]
elseif y == 6 then computer.shutdown(true)
elseif y == 7 then computer.shutdown(false) end
end
else
sysMenuOpen = false
end
elseif y == 1 then
if x >= 2 and x <= 9 then
sysMenuOpen = not sysMenuOpen
progMenuOpen = false
elseif x >= 11 and x <= 20 then
refreshPrograms()
progMenuOpen = not progMenuOpen
sysMenuOpen = false
elseif x >= 23 and x <= 26 then OS.openApp("exec")
elseif x >= 29 and x <= 35 then OS.openApp("notepad")
elseif x >= 38 and x <= 41 then OS.openApp("calc")
elseif x >= 44 and x <= 50 then OS.openApp("control")
elseif x >= W - 6 and x <= W - 1 and #windows == 2 then
windows[1], windows[2] = windows[2], windows[1]
end
elseif y == H then
for _, mw in ipairs(minimized) do
if mw._trayX and x >= mw._trayX[1] and x <= mw._trayX[2] then
OS.openApp(mw.id)
break
end
end
else
for i, win in ipairs(windows) do
local r = win._rect
if r and OS.inRect(x, y, r.x, r.y, r.w, r.h) then
activeIdx = i
if y == r.y then
if x >= r.x + r.w - 7 and x <= r.x + r.w - 5 then
table.insert(minimized, table.remove(windows, i))
activeIdx = math.max(1, #windows)
elseif x >= r.x + r.w - 4 and x <= r.x + r.w - 2 then
table.remove(windows, i)
activeIdx = math.max(1, #windows)
end
elseif win.onClick and OS.inRect(x, y, r.x + 1, r.y + 1, r.w - 2, r.h - 2) then
win:onClick(x - r.x, y - r.y, r.w - 2, r.h - 2, btn)
end
break
end
end
end
elseif name == "key_down" then
local char, code = ev[3], ev[4]
if dialog then
if code == 28 then
local cb, val = dialog.callback, dialog.value
dialog = nil
if cb then cb(val) end
elseif code == 1 then
dialog = nil
elseif code == 14 then
dialog.value = unicode.sub(dialog.value, 1, -2)
elseif char >= 32 and char ~= 127 then
dialog.value = dialog.value .. unicode.char(char)
end
elseif windows[activeIdx] and windows[activeIdx].onKey then
windows[activeIdx]:onKey(char, code)
end
end
end
