local PAL = OS.PAL
local modemAddr = component.list("modem")()
local modem = modemAddr and component.proxy(modemAddr) or nil
local PORT = 100

if modem then
  modem.open(PORT)
end

local win = {
  title = "NetChat (Port " .. PORT .. ")",
  messages = {},
  input = ""
}

if modem then
  table.insert(win.messages, "Modem ready: " .. modemAddr:sub(1, 8))
  table.insert(win.messages, "Press [Sync] or type message:")
else
  table.insert(win.messages, "ERROR: No Modem installed!")
end

function win:checkMail()
  -- Читаем входящие сообщения через короткий опрос очереди
  local ev = {computer.pullSignal(0.05)}
  if ev[1] == "modem_message" and ev[4] == PORT then
    local sender = tostring(ev[3]):sub(1, 5)
    table.insert(self.messages, "[" .. sender .. "]: " .. tostring(ev[6]))
    computer.beep(1100, 0.05)
  end
end

function win:draw(x, y, w, h)
  if modem then self:checkMail() end
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(x + 1, y, "[Clear] [Ping]", PAL.WIN_FG, PAL.MENU_BG)

  local listH = h - 2
  local start = math.max(1, #self.messages - listH + 1)
  for i = 1, listH do
    local msg = self.messages[start + i - 1]
    if msg then
      OS.text(x + 1, y + i, unicode.sub(msg, 1, w - 2), PAL.WIN_FG, PAL.WIN_BG)
    end
  end
  OS.rect(x, y + h - 1, w, 1, 0xE0E0E0, 0x000000, " ")
  OS.text(x + 1, y + h - 1, unicode.sub("Say: " .. self.input .. "_", 1, w - 2), 0x000000, 0xE0E0E0)
end

function win:onClick(rx, ry)
  if ry == 1 then
    if rx >= 2 and rx <= 8 then
      self.messages = {}
    elseif rx >= 10 and rx <= 15 and modem then
      modem.broadcast(PORT, "PING!")
      table.insert(self.messages, "[Me]: PING!")
    end
  end
end

function win:onKey(char, code)
  if code == 28 and self.input ~= "" then
    if modem then
      modem.broadcast(PORT, self.input)
      table.insert(self.messages, "[Me]: " .. self.input)
    end
    self.input = ""
  elseif code == 14 then
    self.input = unicode.sub(self.input, 1, -2)
  elseif char >= 32 and char ~= 127 then
    self.input = self.input .. unicode.char(char)
  end
end

return win

