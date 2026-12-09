local PAL = OS.PAL
local target = ...
local win = {
  title = "Notepad",
  fs = (type(target) == "table" and target.fs) or OS.bootFS,
  file = (type(target) == "table" and target.path) or "/note.txt",
  lines = {""},
  cx = 1, cy = 1, scrollY = 1
}

function win:loadTarget(t)
  if type(t) == "table" then
    self.fs = t.fs or self.fs
    self.file = t.path or self.file
  elseif type(t) == "string" then
    self.file = t
  end
  self.title = "Notepad - " .. (self.file:match("[^/]+$") or self.file)
  self.lines = {""}
  if self.fs and self.fs.exists(self.file) and not self.fs.isDirectory(self.file) then
    local f = self.fs.open(self.file, "r")
    if f then
      local data = ""
      repeat local c = self.fs.read(f, math.huge) data = data .. (c or "") until not c
      self.fs.close(f)
      self.lines = OS.splitLines(data)
    end
  end
  self.cx, self.cy, self.scrollY = 1, 1, 1
end
if target then win:loadTarget(target) end

function win:saveFile()
  if not self.fs then return end
  local f = self.fs.open(self.file, "w")
  if f then
    self.fs.write(f, table.concat(self.lines, "\n"))
    self.fs.close(f)
    computer.beep(1200, 0.05)
  end
end

function win:draw(x, y, w, h)
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(x + 1, y, "[Save] [SaveAs] [RunLua] " .. unicode.sub(self.file, 1, w - 26), PAL.WIN_FG, PAL.MENU_BG)
  local editH = h - 1
  if editH <= 0 then return end
  if self.cy < self.scrollY then self.scrollY = self.cy end
  if self.cy >= self.scrollY + editH then self.scrollY = self.cy - editH + 1 end

  for i = 1, editH do
    local lineIdx = self.scrollY + i - 1
    local lineStr = self.lines[lineIdx] or ""
    OS.text(x + 1, y + i, unicode.sub(lineStr, 1, w - 2), PAL.WIN_FG, PAL.WIN_BG)
    if lineIdx == self.cy and self.cx <= w - 2 then
      local curChar = unicode.sub(lineStr, self.cx, self.cx)
      if curChar == "" then curChar = " " end
      OS.text(x + self.cx, y + i, curChar, PAL.WIN_BG, PAL.WIN_FG)
    end
  end
end

function win:onClick(rx, ry)
  if ry == 1 then
    if rx >= 2 and rx <= 7 then self:saveFile()
    elseif rx >= 9 and rx <= 16 then
      OS.openDialog("Save As", "File path:", self.file, function(val)
        if val ~= "" then
          self.file = (val:sub(1, 1) == "/") and val or ("/" .. val)
          self.title = "Notepad - " .. (self.file:match("[^/]+$") or self.file)
          self:saveFile()
        end
      end)
    elseif rx >= 18 and rx <= 25 then
      local fn, err = load(table.concat(self.lines, "\n"), "=notepad")
      if fn then
        local ok, runErr = pcall(fn)
        if not ok then OS.openDialog("Run Error", tostring(runErr):sub(1, 34), "", function() end) end
      else
        OS.openDialog("Syntax Error", tostring(err):sub(1, 34), "", function() end)
      end
    end
  else
    local targetY = self.scrollY + (ry - 2)
    if targetY >= 1 and targetY <= #self.lines then
      self.cy = targetY
      self.cx = math.min(rx, unicode.len(self.lines[self.cy]) + 1)
    end
  end
end

function win:onKey(char, code)
  local line = self.lines[self.cy] or ""
  if code == 200 and self.cy > 1 then
    self.cy = self.cy - 1
    self.cx = math.min(self.cx, unicode.len(self.lines[self.cy]) + 1)
  elseif code == 208 and self.cy < #self.lines then
    self.cy = self.cy + 1
    self.cx = math.min(self.cx, unicode.len(self.lines[self.cy]) + 1)
  elseif code == 203 and self.cx > 1 then
    self.cx = self.cx - 1
  elseif code == 205 and self.cx <= unicode.len(line) then
    self.cx = self.cx + 1
  elseif code == 28 then
    local left = unicode.sub(line, 1, self.cx - 1)
    local right = unicode.sub(line, self.cx)
    self.lines[self.cy] = left
    table.insert(self.lines, self.cy + 1, right)
    self.cy = self.cy + 1
    self.cx = 1
  elseif code == 14 then
    if self.cx > 1 then
      self.lines[self.cy] = unicode.sub(line, 1, self.cx - 2) .. unicode.sub(line, self.cx)
      self.cx = self.cx - 1
    elseif self.cy > 1 then
      local prev = self.lines[self.cy - 1]
      self.cx = unicode.len(prev) + 1
      self.lines[self.cy - 1] = prev .. line
      table.remove(self.lines, self.cy)
      self.cy = self.cy - 1
    end
  elseif char >= 32 and char ~= 127 then
    self.lines[self.cy] = unicode.sub(line, 1, self.cx - 1) .. unicode.char(char) .. unicode.sub(line, self.cx)
    self.cx = self.cx + 1
  end
end

return win

