local USER = "serafimsoff-creator"
local REPO = "os_windows_lua_1.0"
local BRANCH = "main"

local component = require("component")
local computer = require("computer")
local internet = require("internet")
local term = require("term")

if not component.isAvailable("internet") then
  print("ERROR: Internet Card is required!")
  return
end

local BASE_URL = "https://raw"..string.char(46).."githubusercontent"..string.char(46).."com/"..USER.."/"..REPO.."/"..BRANCH.."/"

local function download(url)
  local ok, req = pcall(internet.request, url)
  if not ok or not req then return nil end
  local data = ""
  for chunk in req do
    data = data .. chunk
  end
  return data
end

local drives = {}
for addr in component.list("filesystem") do
  if addr ~= computer.tmpAddress() then
    local p = component.proxy(addr)
    if not p.isReadOnly() then
      table.insert(drives, {
        addr = addr,
        proxy = p,
        label = p.getLabel() or "No Label",
        size = math.floor(p.spaceTotal() / 1024)
      })
    end
  end
end

term.clear()
print("=== Windows 1.01 GitHub Installer ===")
for i, d in ipairs(drives) do
  print(string.format("[%d] %s (%s...) - %d KB", i, d.label, d.addr:sub(1, 8), d.size))
end

io.write("\nSelect target drive number: ")
local target = drives[tonumber(io.read())]
if not target then print("Cancelled.") return end

local dst = target.proxy

print("\nFetching file list from GitHub...")
local listData = download(BASE_URL .. "files.txt")
if not listData or listData == "" then
  print("ERROR: Cannot download files.txt!")
  return
end

print("Formatting target drive...")
for _, item in ipairs(dst.list("/") or {}) do
  dst.remove("/" .. item)
end
dst.makeDirectory("/apps")
pcall(dst.setLabel, "Windows 1.01")

for line in (listData .. "\n"):gmatch("(.-)\n") do
  local path = line:gsub("\r", ""):match("^%s*(.-)%s*$")
  if path ~= "" and not path:match("^#") then
    io.write("Downloading /" .. path .. " ... ")
    local content = download(BASE_URL .. path)
    if content then
      local h = dst.open("/" .. path, "w")
      dst.write(h, content)
      dst.close(h)
      print("OK (" .. #content .. " B)")
    else
      print("FAILED!")
    end
  end
end

print("\nInstallation complete! Remove OpenOS floppy and type 'reboot'.")
