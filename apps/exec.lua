-- ============================================================================
-- MS-DOS Executive Pro (/apps/exec.lua)
-- ============================================================================

local PAL = OS.PAL
local drives = {}
for addr in component.list("filesystem") do
  if addr ~= computer.tmpAddress() then
    table.insert(drives, addr)
  end
end
if #drives == 0 and OS.bootAddr then
  table.insert(drives, OS.bootAddr)
end

-- Общий буфер обмена (сохраняется даже при переключении дисков A: -> B:)
local clipboard = {
  fs = nil,
  path = nil,
  name = nil,
  cut = false
}

local win = {
  title = "MS-DOS Executive",
  drives = drives,
  driveIdx = 1,
  path = "/",
  files = {},
  selected = 1,
  scroll = 1
}

function win:getFS()
  local addr = self.drives[self.driveIdx]
  return addr and component.proxy(addr) or nil
end

function win:joinPath(base, name)
  if base == "/" then return "/" .. name end
  return base .. "/" .. name
end

-- Рекурсивное копирование файлов и папок (в том числе между разными дисками)
function win:copyRecursive(srcFS, srcPath, dstFS, dstPath)
  if srcFS.isDirectory(srcPath) then
    dstFS.makeDirectory(dstPath)
    for _, child in ipairs(srcFS.list(srcPath) or {}) do
      local clean = child:gsub("/$", "")
      self:copyRecursive(
        srcFS,
        self:joinPath(srcPath, clean),
        dstFS,
        self:joinPath(dstPath, clean)
      )
    end
  else
    local hIn = srcFS.open(srcPath, "r")
    if not hIn then return false end
    local hOut = dstFS.open(dstPath, "w")
    if not hOut then
      srcFS.close(hIn)
      return false
    end
    repeat
      local chunk = srcFS.read(hIn, math.huge)
      if chunk then dstFS.write(hOut, chunk) end
    until not chunk
    srcFS.close(hIn)
    dstFS.close(hOut)
  end
  return true
end

function win:refresh()
  self.files = {}
  if self.path ~= "/" then
    table.insert(self.files, {name = "..", isDir = true, size = 0})
  end
  local fs = self:getFS()
  if fs then
    local list = fs.list(self.path) or {}
    table.sort(list, function(a, b)
      local aDir = a:sub(-1) == "/"
      local bDir = b:sub(-1) == "/"
      if aDir ~= bDir then return aDir end
      return a:lower() < b:lower()
    end)
    for _, f in ipairs(list) do
      local clean = f:gsub("/$", "")
      local full = self:joinPath(self.path, clean)
      local isDir = fs.isDirectory(full)
      local size = isDir and 0 or (fs.size(full) or 0)
      table.insert(self.files, {name = clean, isDir = isDir, size = size})
    end
  end
  if self.selected > #self.files then
    self.selected = math.max(1, #self.files)
  end
  if self.selected < 1 then self.selected = 1 end
end
win:refresh()

function win:draw(x, y, w, h)
  -- Строка 1: Создание, редактирование, переименование, удаление, свойства
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(x + 1, y, "[+File] [+Dir] [Edit] [Ren] [Del] [Info]", PAL.WIN_FG, PAL.MENU_BG)

  -- Строка 2: Буфер обмена и обновление
  OS.rect(x, y + 1, w, 1, 0xDCDCDC, PAL.WIN_FG, " ")
  local pasteLabel = clipboard.name and ("[Paste:" .. unicode.sub(clipboard.name, 1, 8) .. "]") or "[Paste]"
  OS.text(x + 1, y + 1, "[Copy] [Cut] " .. pasteLabel .. " [Ref]", PAL.WIN_FG, 0xDCDCDC)

  -- Строка 3: Выбор дисков (A:, B:...) и текущий путь
  OS.rect(x, y + 2, w, 1, PAL.WIN_BG, PAL.WIN_FG, " ")
  local dx = x + 1
  for i, _ in ipairs(self.drives) do
    local letter = string.char(64 + i) .. ":"
    local isCur = (i == self.driveIdx)
    OS.text(dx, y + 2, "[" .. letter .. "]", isCur and PAL.HIGH_TXT or PAL.WIN_FG, isCur and PAL.HIGHLIGHT or PAL.MENU_BG)
    dx = dx + 5
  end
  OS.text(dx + 1, y + 2, unicode.sub(self.path, 1, w - (dx - x) - 2), PAL.HIGHLIGHT, PAL.WIN_BG)

  -- Список файлов и папок
  local listH = h - 4
  if listH <= 0 then return end
  if self.selected < self.scroll then self.scroll = self.selected end
  if self.selected >= self.scroll + listH then self.scroll = self.selected - listH + 1 end

  for i = 1, listH do
    local idx = self.scroll + i - 1
    local item = self.files[idx]
    local rowY = y + 2 + i
    if item then
      local isSel = (idx == self.selected)
      local bg = isSel and PAL.HIGHLIGHT or PAL.WIN_BG
      local fg = isSel and PAL.HIGH_TXT or PAL.WIN_FG
      OS.rect(x, rowY, w, 1, bg, fg, " ")
      local label = item.isDir and ("[" .. item.name .. "]") or item.name
      local sz = item.isDir and "<DIR>" or (tostring(item.size) .. "B")
      OS.text(x + 1, rowY, unicode.sub(label, 1, w - 9), fg, bg)
      OS.text(x + w - #sz - 1, rowY, sz, fg, bg)
    else
      OS.rect(x, rowY, w, 1, PAL.WIN_BG, PAL.WIN_FG, " ")
    end
  end

  -- Нижняя строка статуса диска (свободное место и количество объектов)
  local fs = self:getFS()
  local freeKB, totKB = 0, 0
  if fs then
    totKB = math.floor(fs.spaceTotal() / 1024)
    freeKB = math.max(0, totKB - math.floor(fs.spaceUsed() / 1024))
  end
  OS.rect(x, y + h - 1, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  local status = string.format("Items: %d | Free: %d/%d KB", #self.files, freeKB, totKB)
  OS.text(x + 1, y + h - 1, unicode.sub(status, 1, w - 2), PAL.WIN_FG, PAL.MENU_BG)
end

function win:openSelected(forceEdit)
  local item = self.files[self.selected]
  local fs = self:getFS()
  if not item or not fs then return end

  if item.name == ".." then
    self.path = self.path:match("^(.*)/[^/]+$") or "/"
    if self.path == "" then self.path = "/" end
    self.selected, self.scroll = 1, 1
    self:refresh()
  elseif item.isDir then
    self.path = self:joinPath(self.path, item.name)
    self.selected, self.scroll = 1, 1
    self:refresh()
  else
    local full = self:joinPath(self.path, item.name)
    if not forceEdit and item.name:match("%.lua$") then
      local h = fs.open(full, "r")
      if h then
        local code = ""
        repeat
          local c = fs.read(h, math.huge)
          code = code .. (c or "")
        until not c
        fs.close(h)
        local fn, err = load(code, "=" .. item.name)
        if fn then
          local ok, runErr = pcall(fn)
          if not ok then
            OS.openDialog("Runtime Error", tostring(runErr):sub(1, 34), "", function() end)
          end
        else
          OS.openDialog("Syntax Error", tostring(err):sub(1, 34), "", function() end)
        end
      end
    else
      OS.openApp("notepad", {fs = fs, path = full})
    end
  end
end

function win:onClick(rx, ry, _, h)
  local fs = self:getFS()
  local item = self.files[self.selected]

  -- Панель 1: [+File] [+Dir] [Edit] [Ren] [Del] [Info]
  if ry == 1 then
    if rx >= 2 and rx <= 8 then
      OS.openDialog("New File", "Filename:", "script.lua", function(val)
        if val ~= "" and fs then
          local full = self:joinPath(self.path, val)
          local f = fs.open(full, "w")
          if f then fs.write(f, "-- New file") fs.close(f) end
          self:refresh()
        end
      end)
    elseif rx >= 10 and rx <= 15 then
      OS.openDialog("New Folder", "Folder name:", "folder", function(val)
        if val ~= "" and fs then
          fs.makeDirectory(self:joinPath(self.path, val))
          self:refresh()
        end
      end)
    elseif rx >= 17 and rx <= 22 then
      if item and not item.isDir then
        self:openSelected(true)
      end
    elseif rx >= 24 and rx <= 28 then
      if item and item.name ~= ".." and fs then
        OS.openDialog("Rename", "New name:", item.name, function(val)
          if val ~= "" and val ~= item.name then
            fs.rename(self:joinPath(self.path, item.name), self:joinPath(self.path, val))
            self:refresh()
          end
        end)
      end
    elseif rx >= 30 and rx <= 34 then
      if item and item.name ~= ".." and fs then
        fs.remove(self:joinPath(self.path, item.name))
        self:refresh()
      end
    elseif rx >= 36 and rx <= 41 then
      if item and item.name ~= ".." and fs then
        local full = self:joinPath(self.path, item.name)
        local kind = item.isDir and "Directory" or ("File (" .. item.size .. " B)")
        OS.openDialog("Properties", kind .. ": " .. item.name, full, function() end)
      end
    end

 -- Панель 2: [Copy] [Cut] [Paste] [Ref]
  elseif ry == 2 then
    if rx >= 2 and rx <= 7 then
      if item and item.name ~= ".." and fs then
        clipboard = {fs = fs, path = self:joinPath(self.path, item.name), name = item.name, cut = false}
        computer.beep(1000, 0.04)
      end
    elseif rx >= 9 and rx <= 13 then
      if item and item.name ~= ".." and fs then
        clipboard = {fs = fs, path = self:joinPath(self.path, item.name), name = item.name, cut = true}
        computer.beep(900, 0.04)
      end
    elseif rx >= 15 and rx <= 29 then
      if clipboard.fs and clipboard.name and fs then
        local dstPath = self:joinPath(self.path, clipboard.name)
        if clipboard.path ~= dstPath or clipboard.fs ~= fs then
          if self:copyRecursive(clipboard.fs, clipboard.path, fs, dstPath) then
            if clipboard.cut then
              clipboard.fs.remove(clipboard.path)
              clipboard = {fs = nil, path = nil, name = nil, cut = false}
            end
            computer.beep(1200, 0.05)
            self:refresh()
          end
        end
      end
    elseif rx >= 30 and rx <= 36 then
      self:refresh()
    end

  -- Панель 3: Выбор дисков [A:] [B:]...
  elseif ry == 3 then
    local idx = math.floor((rx - 2) / 5) + 1
    if self.drives[idx] then
      self.driveIdx = idx
      self.path, self.selected, self.scroll = "/", 1, 1
      self:refresh()
    end

  -- Список файлов
  elseif ry >= 4 and ry < h then
    local idx = self.scroll + (ry - 4)
    if self.files[idx] then
      if self.selected == idx then
        self:openSelected(false)
      else
        self.selected = idx
      end
    end
  end
end

function win:onKey(_, code)
  if code == 200 and self.selected > 1 then
    self.selected = self.selected - 1
  elseif code == 208 and self.selected < #self.files then
  self.selected = self.selected + 1
elseif code == 28 then
self:openSelected(false)
elseif code == 211 then -- Клавиша Delete
local item = self.files[self.selected]
local fs = self:getFS()
if item and item.name ~= ".." and fs then
fs.remove(self:joinPath(self.path, item.name))
self:refresh()
end
end
end
return win
