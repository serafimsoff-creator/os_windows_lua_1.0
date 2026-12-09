local PAL = OS.PAL
local bgColors = {0x008080, 0x000080, 0x008000, 0x800080, 0x404040}
local win = {title = "Control Panel"}

function win:draw(x, y)
  local freeKB = math.floor(computer.freeMemory() / 1024)
  local totKB = math.floor(computer.totalMemory() / 1024)
  OS.text(x + 2, y + 1, "Desktop Color:", PAL.WIN_FG, PAL.WIN_BG)
  for i, col in ipairs(bgColors) do
    OS.text(x + 2 + (i - 1) * 4, y + 2, "[ ]", 0xFFFFFF, col)
  end
  OS.text(x + 2, y + 4, string.format("Memory: %d / %d KB Free", freeKB, totKB), PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 5, string.format("Screen: %dx%d", OS.W, OS.H), PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 7, "[Test Beep]  [Reboot]  [Shutdown]", PAL.WIN_FG, PAL.MENU_BG)
end

function win:onClick(rx, ry)
  if ry == 3 then
    local idx = math.floor((rx - 3) / 4) + 1
    if bgColors[idx] then PAL.DESKTOP = bgColors[idx] end
  elseif ry == 8 then
    if rx >= 3 and rx <= 13 then computer.beep(1000, 0.2)
    elseif rx >= 16 and rx <= 23 then computer.shutdown(true)
    elseif rx >= 26 and rx <= 35 then computer.shutdown(false) end
  end
end

return win

