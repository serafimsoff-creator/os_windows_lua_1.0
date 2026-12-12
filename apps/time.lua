-- ============================================================================
-- PLPOS 1.0 Date & Time Settings (/apps/time.lua)
-- ============================================================================

local PAL = OS.PAL

local win = {
  title = "Time & Date",
  status = "Adjust timezone offset or clock mode."
}

local function saveConfig()
  if not OS.bootFS then return end
  local h = OS.bootFS.open("/time.cfg", "w")
  if h then
    OS.bootFS.write(h, string.format("offset=%d\nmode=%s\n", OS.timeOffset or 0, OS.timeMode or "real"))
    OS.bootFS.close(h)
  end
end

function win:draw(x, y, w)
  local off = OS.timeOffset or 0
  local mode = OS.timeMode or "real"
  local sign = (off >= 0) and "+" or ""

  -- Текущее рассчитанное время
  local nowStr = OS.getTimeString and OS.getTimeString() or "00:00"

  OS.text(x + 2, y + 1, "Current Clock:  " .. nowStr, PAL.HIGHLIGHT, PAL.WIN_BG)
  OS.text(x + 2, y + 3, "Timezone Offset: UTC " .. sign .. tostring(off) .. "h", PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 4, "[-1 Hour]   [Reset 0]   [+1 Hour]", PAL.HIGH_TXT, PAL.HIGHLIGHT)

  local modeLabel = (mode == "game") and "Minecraft World Time" or "Real / Server Time"
  OS.text(x + 2, y + 6, "Clock Mode: " .. modeLabel, PAL.WIN_FG, PAL.WIN_BG)
  OS.text(x + 2, y + 7, "[Switch Mode]   [Save & Apply]", PAL.WIN_FG, PAL.MENU_BG)

  OS.text(x + 2, y + 9, unicode.sub(self.status, 1, w - 4), PAL.ACCENT, PAL.WIN_BG)
end

function win:onClick(rx, ry)
  if ry == 5 then
    if rx >= 3 and rx <= 11 then
      OS.timeOffset = math.max(-12, math.min(14, (OS.timeOffset or 0) - 1))
      saveConfig()
      self.status = "Timezone set to " .. OS.timeOffset .. "h"
    elseif rx >= 15 and rx <= 23 then
      OS.timeOffset = 0
      saveConfig()
      self.status = "Timezone reset to 0h"
    elseif rx >= 27 and rx <= 35 then
      OS.timeOffset = math.max(-12, math.min(14, (OS.timeOffset or 0) + 1))
      saveConfig()
      self.status = "Timezone set to +" .. OS.timeOffset .. "h"
    end
  elseif ry == 8 then
    if rx >= 3 and rx <= 15 then
      OS.timeMode = (OS.timeMode == "game") and "real" or "game"
      saveConfig()
      self.status = "Switched to " .. OS.timeMode .. " mode."
    elseif rx >= 19 and rx <= 32 then
      saveConfig()
      computer.beep(1100, 0.1)
      self.status = "Saved to /time.cfg!"
    end
  end
end

return win
