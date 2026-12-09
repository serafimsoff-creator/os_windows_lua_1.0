local PAL = OS.PAL
local win = {title = "Clock"}

function win:draw(x, y, w, h)
  local cx, cy = x + math.floor(w / 2), y + math.floor(h / 2)
  local up = math.floor(computer.uptime())
  local timeStr = string.format("%02d:%02d:%02d", math.floor(up / 3600) % 24, math.floor(up / 60) % 60, up % 60)
  OS.box(cx - 8, cy - 3, 17, 7, PAL.WIN_BG, PAL.BORDER)
  OS.text(cx - 4, cy - 1, "UPTIME", PAL.HIGHLIGHT, PAL.WIN_BG)
  OS.text(cx - 4, cy + 1, timeStr, PAL.ACCENT, PAL.WIN_BG)
end

return win

