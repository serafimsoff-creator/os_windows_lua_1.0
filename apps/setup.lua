-- ============================================================================
-- Windows 1.01 Standalone Installer (/apps/setup.lua)
-- ============================================================================

local PAL = OS.PAL

local win = {
  title = "Windows 1.01 Setup",
  drives = {},
  selected = 1,
  status = "Select target drive and click [Install]"
}

function win:scanDrives()
  self.drives = {}
  for addr in component.list("filesystem") do
    if addr ~= computer.tmpAddress() then
      local p = component.proxy(addr)
      local isBoot = (addr == OS.bootAddr)
      local hasOS = p.exists("/init.lua") and p.exists("/apps")
      table.insert(self.drives, {
        addr = addr,
        proxy = p,
        label = p.getLabel() or "No Label",
        totalKB = math.floor(p.spaceTotal() / 1024),
        usedKB = math.floor(p.spaceUsed() / 1024),
        isRO = p.isReadOnly(),
        isBoot = isBoot,
        hasOS = hasOS
      })
    end
  end
  if self.selected > #self.drives then
    self.selected = math.max(1, #self.drives)
  end
end
win:scanDrives()

local function copyFile(srcFS, srcPath, dstFS, dstPath)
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
  return true
end

function win:installTo(target)
  if not OS.bootFS then
    self.status = "ERROR: Source system drive not found!"
    return
  end
  if target.isBoot then
    self.status = "ERROR: Cannot overwrite active boot drive!"
    computer.beep(300, 0.2)
    return
  end
  if target.isRO then
    self.status = "ERROR: Drive is Read-Only!"
    computer.beep(300, 0.2)
    return
  end

  local dst = target.proxy
  self.status = "Formatting " .. target.addr:sub(1, 6) .. "..."

  -- Очистка целевого диска
  for _, item in ipairs(dst.list("/") or {}) do
    dst.remove("/" .. item)
  end
  dst.makeDirectory("/apps")
  pcall(dst.setLabel, "Windows 1.01")

  -- Копирование ядра /init.lua
  if not copyFile(OS.bootFS, "/init.lua", dst, "/init.lua") then
    self.status = "ERROR: Failed to copy /init.lua!"
    return
  end

  -- Копирование всех программ из /apps/
  local count = 0
  for _, file in ipairs(OS.bootFS.list("/apps") or {}) do
    local clean = file:gsub("/$", "")
    if copyFile(OS.bootFS, "/apps/" .. clean, dst, "/apps/" .. clean) then
      count = count + 1
    end
  end

  computer.beep(1000, 0.1)
  computer.beep(1500, 0.15)
  self.status = string.format("SUCCESS! Installed %d apps to %s", count, target.addr:sub(1, 6))
  self:scanDrives()
end

function win:formatDrive(target)
  if target.isBoot or target.isRO then
    self.status = "ERROR: Drive is protected or active!"
    computer.beep(300, 0.2)
    return
  end
  for _, item in ipairs(target.proxy.list("/") or {}) do
    target.proxy.remove("/" .. item)
  end
  pcall(target.proxy.setLabel, "Empty")
  computer.beep(800, 0.1)
  self.status = "Formatted drive " .. target.addr:sub(1, 6)
  self:scanDrives()
end

function win:draw(x, y, w, h)
  -- Верхняя панель действий
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(x + 1, y, "[Install OS]  [Format]  [Rescan]  [Reboot]", PAL.WIN_FG, PAL.MENU_BG)

  OS.text(x + 1, y + 1, "Connected Drives & Floppies:", PAL.HIGHLIGHT, PAL.WIN_BG)

  -- Список дисков
  for i, d in ipairs(self.drives) do
    local rowY = y + 2 + i
    if rowY < y + h - 2 then
      local isSel = (i == self.selected)
      local bg = isSel and PAL.HIGHLIGHT or PAL.WIN_BG
      local fg = isSel and PAL.HIGH_TXT or PAL.WIN_FG
      OS.rect(x, rowY, w, 1, bg, fg, " ")

      local tag = d.isBoot and "[BOOT]" or (d.isRO and "[RO]" or (d.hasOS and "[WIN1]" or "[FREE]"))
      local line = string.format("%s %s (%s) %d/%dKB", tag, d.label, d.addr:sub(1, 6), d.usedKB, d.totalKB)
      OS.text(x + 1, rowY, unicode.sub(line, 1, w - 2), fg, bg)
    end
  end

  -- Нижняя строка статуса
  OS.rect(x, y + h - 1, w, 1, PAL.MENU_BG, PAL.ACCENT, " ")
  OS.text(x + 1, y + h - 1, unicode.sub(self.status, 1, w - 2), PAL.ACCENT, PAL.MENU_BG)
end

function win:onClick(rx, ry)
  local target = self.drives[self.selected]
  if ry == 1 then
    if rx >= 2 and rx <= 13 and target then
      self:installTo(target)
    elseif rx >= 16 and rx <= 23 and target then
      self:formatDrive(target)
    elseif rx >= 26 and rx <= 33 then
      self:scanDrives()
      self.status = "Drives rescanned."
    elseif rx >= 36 and rx <= 43 then
      computer.shutdown(true)
    end
  elseif ry >= 3 then
    local idx = ry - 2
    if self.drives[idx] then
      self.selected = idx
    end
  end
end

function win:onKey(_, code)
  if code == 200 and self.selected > 1 then
    self.selected = self.selected - 1
  elseif code == 208 and self.selected < #self.drives then
    self.selected = self.selected + 1
  elseif code == 28 and self.drives[self.selected] then
    self:installTo(self.drives[self.selected])
  end
end

return win

