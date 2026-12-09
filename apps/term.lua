local PAL = OS.PAL
local win = {
  title = "Lua Terminal",
  history = {"Windows 1.01 Lua Shell", "Type Lua code and press Enter:"},
  input = ""
}

function win:log(str)
  for line in tostring(str):gmatch("[^\r\n]+") do
    table.insert(self.history, line)
  end
  while #self.history > 40 do
    table.remove(self.history, 1)
  end
end

function win:exec(cmd)
  self:log("> " .. cmd)
  local fn, err = load("return " .. cmd, "=term")
  if not fn then
    fn, err = load(cmd, "=term")
  end
  if not fn then
    self:log("Err: " .. tostring(err))
    return
  end
  local oldPrint = _G.print
  _G.print = function(...)
    local t = {}
    for i = 1, select("#", ...) do table.insert(t, tostring(select(i, ...))) end
    self:log(table.concat(t, " "))
  end
  local ok, res = pcall(fn)
  _G.print = oldPrint
  if not ok then
    self:log("Err: " .. tostring(res))
  elseif res ~= nil then
    self:log(tostring(res))
  end
end

function win:draw(x, y, w, h)
  OS.rect(x, y, w, h, 0x000000, 0x00FF00, " ")
  local listH = h - 1
  local start = math.max(1, #self.history - listH + 1)
  for i = 1, listH do
    local line = self.history[start + i - 1]
    if line then
      OS.text(x + 1, y + i - 1, unicode.sub(line, 1, w - 2), 0x00FF00, 0x000000)
    end
  end
  OS.text(x + 1, y + h - 1, unicode.sub("> " .. self.input .. "_", 1, w - 2), 0xFFFFFF, 0x000000)
end

function win:onKey(char, code)
  if code == 28 then
    if self.input ~= "" then
      local cmd = self.input
      self.input = ""
      self:exec(cmd)
    end
  elseif code == 14 then
    self.input = unicode.sub(self.input, 1, -2)
  elseif char >= 32 and char ~= 127 then
    self.input = self.input .. unicode.char(char)
  end
end

return win

