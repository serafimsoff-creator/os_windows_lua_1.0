local PAL = OS.PAL
local GW, GH, MINES = 12, 9, 15
local win = {title = "Minesweeper", grid = {}, state = "play"}

function win:reset()
  self.state = "play"
  self.grid = {}
  for y = 1, GH do
    self.grid[y] = {}
    for x = 1, GW do
      self.grid[y][x] = {mine = false, open = false, flag = false, adj = 0}
    end
  end
  local placed = 0
  while placed < MINES do
    local rx, ry = math.random(1, GW), math.random(1, GH)
    if not self.grid[ry][rx].mine then
      self.grid[ry][rx].mine = true
      placed = placed + 1
    end
  end
  for y = 1, GH do
    for x = 1, GW do
      local c = 0
      for dy = -1, 1 do
        for dx = -1, 1 do
          local nx, ny = x + dx, y + dy
          if nx >= 1 and nx <= GW and ny >= 1 and ny <= GH and self.grid[ny][nx].mine then
            c = c + 1
          end
        end
      end
      self.grid[y][x].adj = c
    end
  end
end
win:reset()

function win:reveal(x, y)
  if x < 1 or x > GW or y < 1 or y > GH then return end
  local cell = self.grid[y][x]
  if cell.open or cell.flag then return end
  cell.open = true
  if cell.mine then
    self.state = "lose"
    computer.beep(250, 0.3)
    return
  end
  if cell.adj == 0 then
    for dy = -1, 1 do
      for dx = -1, 1 do
        if dx ~= 0 or dy ~= 0 then self:reveal(x + dx, y + dy) end
      end
    end
  end
  -- Проверка победы
  local closedSafe = 0
  for yy = 1, GH do
    for xx = 1, GW do
      if not self.grid[yy][xx].mine and not self.grid[yy][xx].open then
        closedSafe = closedSafe + 1
      end
    end
  end
  if closedSafe == 0 then
    self.state = "win"
    computer.beep(1200, 0.2)
  end
end

local numColors = {0x0000AA, 0x008000, 0xAA0000, 0x000080, 0x800000, 0x008080, 0x000000, 0x808080}

function win:draw(x, y, w, h)
  local stText = (self.state == "win" and "YOU WIN!") or (self.state == "lose" and "BOOM!") or "LMB:Open RMB:Flag"
  OS.rect(x, y, w, 1, PAL.MENU_BG, PAL.WIN_FG, " ")
  OS.text(x + 1, y, "[New] " .. stText, PAL.WIN_FG, PAL.MENU_BG)

  for gy = 1, GH do
    for gx = 1, GW do
      local sx, sy = x + gx * 2, y + 1 + gy
      if sy < y + h and sx + 1 < x + w then
        local c = self.grid[gy][gx]
        if not c.open and self.state == "play" then
          if c.flag then
            OS.text(sx, sy, "F", 0xAA0000, 0xC0C0C0)
          else
            OS.text(sx, sy, "#", 0x404040, 0xC0C0C0)
          end
        elseif c.mine then
          OS.text(sx, sy, "*", 0xFFFFFF, 0xAA0000)
        elseif c.adj > 0 then
          OS.text(sx, sy, tostring(c.adj), numColors[c.adj] or 0x000000, 0xE8E8E8)
        else
          OS.text(sx, sy, ".", 0xA0A0A0, 0xE8E8E8)
        end
      end
    end
  end
end

function win:onClick(rx, ry, _, _, button)
  if ry == 1 and rx >= 2 and rx <= 6 then
    self:reset()
    return
  end
  if self.state ~= "play" then return end
  local gx = math.floor(rx / 2)
  local gy = ry - 1
  if gx >= 1 and gx <= GW and gy >= 1 and gy <= GH then
    if button == 1 then -- ПКМ
      if not self.grid[gy][gx].open then
        self.grid[gy][gx].flag = not self.grid[gy][gx].flag
      end
    else -- ЛКМ
      self:reveal(gx, gy)
    end
  end
end

return win

