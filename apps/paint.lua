local PAL = OS.PAL
local colors = {0x000000, 0xFFFFFF, 0xAA0000, 0x00AA00, 0x0000AA, 0xAAAA00, 0x00AAAA, 0xAA00AA}
local win = {title = "Paint", curColor = 1, canvas = {}}

function win:draw(x, y, w, h)
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(x + 1, y, "[Clear]", PAL.WIN_FG, PAL.MENU_BG)
  for i, col in ipairs(colors) do
    local mark = (i == self.curColor) and "[]" or "  "
    OS.text(x + 9 + (i - 1) * 2, y, mark, 0x808080, col)
  end
  for py = 1, h - 1 do
    if self.canvas[py] then
      for px, colIdx in pairs(self.canvas[py]) do
        if px <= w then OS.text(x + px - 1, y + py, " ", 0x000000, colors[colIdx]) end
      end
    end
  end
end

function win:onClick(rx, ry)
  if ry == 1 then
    if rx >= 2 and rx <= 8 then
      self.canvas = {}
    else
      local idx = math.floor((rx - 10) / 2) + 1
      if colors[idx] then self.curColor = idx end
    end
  else
    local cy = ry - 1
    self.canvas[cy] = self.canvas[cy] or {}
    self.canvas[cy][rx] = self.curColor
  end
end

return win

