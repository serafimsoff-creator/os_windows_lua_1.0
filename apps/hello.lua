local win = {title = "Hello"}
function win:draw(x, y)
  OS.text(x + 2, y + 1, "Published via PLPOS Market!", OS.PAL.HIGHLIGHT, OS.PAL.WIN_BG)
end
return win
