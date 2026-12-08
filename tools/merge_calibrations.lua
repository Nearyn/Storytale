-- usage: texlua merge_cal.lua SavedVariables Storytale_Core.lua
dofile(arg[1])
local ex = DialogueWheelE_Extra or {}
local src = io.open(arg[2]):read("a")
local report = {}
local function key(k) if type(k) == "number" then return "[" .. k .. "]" end return k end
local function line(k, e)
  local pts = {}
  for _, p in ipairs(e.pts or {}) do pts[#pts+1] = p end
  if #pts == 0 and e.x then pts = { { z = 1, x = e.x, y = e.y } } end
  table.sort(pts, function(a, b) return a.z < b.z end)
  local parts = {}
  for _, p in ipairs(pts) do parts[#parts+1] = string.format("{ z = %.2f, x = %.1f, y = %.1f }", p.z, p.x, p.y) end
  return "    " .. key(k) .. " = { pts = { " .. table.concat(parts, ", ") .. " } },"
end
for _, pair in ipairs({ { "ModelOffset", "DWE.MODEL_BUBBLE = DWE.MODEL_BUBBLE or {" }, { "ModelWheel", "DWE.MODEL_WHEEL = DWE.MODEL_WHEEL or {" } }) do
  local t = _G["DialogueWheelE_" .. pair[1]] or ex[pair[1]]
  if type(t) == "table" then
    local s0 = src:find(pair[2], 1, true); local e0 = src:find("\n}", s0, true)
    local block = src:sub(s0, e0)
    for k, e in pairs(t) do
      if type(e) == "table" then
        local new = line(k, e)
        local pat = "\n    " .. key(k):gsub("%p", "%%%0") .. " = [^\n]*"
        local a, b = block:find(pat)
        if a then
          local old = block:sub(a + 1, b):gsub("%s*%-%-.*$", "")
          if old ~= new then block = block:sub(1, a) .. new .. block:sub(b + 1); report[#report+1] = pair[1] .. " changed " .. tostring(k) end
        else
          local last = #block - 1
          block = block:sub(1, last) .. new .. "\n" .. block:sub(last + 1)
          report[#report+1] = pair[1] .. " added " .. tostring(k)
        end
      end
    end
    src = src:sub(1, s0 - 1) .. block .. src:sub(e0 + 1)
  end
end
io.open(arg[2], "w"):write(src)
for _, r in ipairs(report) do print(r) end
print(#report .. " changes")
