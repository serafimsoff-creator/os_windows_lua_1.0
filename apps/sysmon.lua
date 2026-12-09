local PAL = OS.PAL
local rsAddr = component.list("redstone")()
local rs = rsAddr and component.proxy(rsAddr) or nil
local sides = {"Bottom", "Top", "Back", "Front", "Right", "Left"}

local win = {title = "Hardware & RS"}

function win:draw(x, y, w, h)
  OS.text(x + 1, y, "Redstone Control (Click side to toggle):", PAL.HIGHLIGHT, PAL.WIN_BG)
  if rs then
    for s = 0, 5 do
      local val = rs.getOutput(s)
      local sy = y + 1 + s
      if sy < y + h then
        local bg = (val > 0) and 0x00AA00 or 0xAA0000
        OS.text(x + 2, sy, string.format("[%s: %2d]", sides[s + 1], val), 0xFFFFFF, bg)
      end
    end
  else
    OS.text(x + 2, y + 1, "No Redstone Card installed", PAL.ACCENT, PAL.WIN_BG)
  end

  local devY = y + 8
  if devY < y + h then
    OS.text(x + 1, devY, "Connected Components:", PAL.HIGHLIGHT, PAL.WIN_BG)
    local row = 1
    for addr, ctype in component.list() do
      if devY + row < y + h then
        OS.text(x + 2, devY + row, ctype .. " (" .. addr:sub(1, 6) .. ")", PAL.WIN_FG, PAL.WIN_BG)
        row = row + 1
      end
    end
  end
end

function win:onClick(rx, ry)
  if not rs then return end
  local side = ry - 2
  if side >= 0 and side <= 5 and rx >= 2 and rx <= 14 then
    local cur = rs.getOutput(side)
    rs.setOutput(side, cur > 0 and 0 or 15)
    computer.beep(cur > 0 and 600 or 1000, 0.05)
  end
end

return win

