-- JSON decoding for test scripts: `status --json` outputs, test vectors. Pure Lua 5.1.
--
--   local json = require("dandori.json")
--   local status = json.decode(m:succeed("kekkai status --json"))
--
-- Objects become tables, arrays sequences, null nil (an absent key), numbers Lua numbers.

local M = {}

local escapes = { b = "\b", f = "\f", n = "\n", r = "\r", t = "\t", ['"'] = '"', ["\\"] = "\\", ["/"] = "/" }

---@param cp integer
---@return string
local function utf8(cp)
  if cp < 0x80 then
    return string.char(cp)
  elseif cp < 0x800 then
    return string.char(0xC0 + math.floor(cp / 0x40), 0x80 + cp % 0x40)
  elseif cp < 0x10000 then
    return string.char(0xE0 + math.floor(cp / 0x1000), 0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
  end
  return string.char(0xF0 + math.floor(cp / 0x40000), 0x80 + math.floor(cp / 0x1000) % 0x40,
    0x80 + math.floor(cp / 0x40) % 0x40, 0x80 + cp % 0x40)
end

---Decodes a JSON text; an error names the offset of what it cannot read.
---@param s string
---@return any
function M.decode(s)
  local pos = 1

  local function fail(msg)
    error(string.format("json: %s at offset %d", msg, pos), 0)
  end

  local function skip()
    pos = s:find("[^ \t\r\n]", pos) or #s + 1
  end

  local value

  local function str()
    local out = {}
    pos = pos + 1
    while true do
      local c = s:sub(pos, pos)
      if c == "" then
        fail("unterminated string")
      elseif c == '"' then
        pos = pos + 1
        return table.concat(out)
      elseif c == "\\" then
        local e = s:sub(pos + 1, pos + 1)
        if escapes[e] then
          out[#out + 1] = escapes[e]
          pos = pos + 2
        elseif e == "u" then
          local cp = tonumber(s:sub(pos + 2, pos + 5), 16) or fail("bad \\u escape")
          pos = pos + 6
          -- A surrogate pair is one code point.
          if cp >= 0xD800 and cp < 0xDC00 and s:sub(pos, pos + 1) == "\\u" then
            local low = tonumber(s:sub(pos + 2, pos + 5), 16)
            if low and low >= 0xDC00 and low < 0xE000 then
              cp = 0x10000 + (cp - 0xD800) * 0x400 + (low - 0xDC00)
              pos = pos + 6
            end
          end
          out[#out + 1] = utf8(cp)
        else
          fail("bad escape")
        end
      else
        local j = s:find('["\\]', pos) or #s + 1
        out[#out + 1] = s:sub(pos, j - 1)
        pos = j
      end
    end
  end

  local function array()
    local out = {}
    pos = pos + 1
    skip()
    if s:sub(pos, pos) == "]" then
      pos = pos + 1
      return out
    end
    while true do
      out[#out + 1] = value()
      skip()
      local c = s:sub(pos, pos)
      pos = pos + 1
      if c == "]" then
        return out
      elseif c ~= "," then
        fail("expected , or ]")
      end
    end
  end

  local function object()
    local out = {}
    pos = pos + 1
    skip()
    if s:sub(pos, pos) == "}" then
      pos = pos + 1
      return out
    end
    while true do
      skip()
      if s:sub(pos, pos) ~= '"' then
        fail("expected a key")
      end
      local k = str()
      skip()
      if s:sub(pos, pos) ~= ":" then
        fail("expected :")
      end
      pos = pos + 1
      out[k] = value()
      skip()
      local c = s:sub(pos, pos)
      pos = pos + 1
      if c == "}" then
        return out
      elseif c ~= "," then
        fail("expected , or }")
      end
    end
  end

  local literals = { ["true"] = true, ["false"] = false, ["null"] = nil }

  function value()
    skip()
    local c = s:sub(pos, pos)
    if c == "{" then
      return object()
    elseif c == "[" then
      return array()
    elseif c == '"' then
      return str()
    end
    for _, word in ipairs({ "true", "false", "null" }) do
      if s:sub(pos, pos + #word - 1) == word then
        pos = pos + #word
        return literals[word]
      end
    end
    local j = pos
    while s:sub(j, j):find("[%d%.eE+-]") do
      j = j + 1
    end
    if j > pos then
      -- gopher-lua's tonumber does not read exponents.
      local text = s:sub(pos, j - 1)
      local mantissa, exponent = text:match("^(.-)[eE]([+-]?%d+)$")
      local num = mantissa and tonumber(mantissa) and tonumber(exponent)
          and tonumber(mantissa) * 10 ^ tonumber(exponent)
        or tonumber(text)
        or fail("bad number")
      pos = j
      return num
    end
    fail("unexpected " .. (c == "" and "end" or c))
  end

  local result = value()
  skip()
  if pos <= #s then
    fail("trailing text")
  end
  return result
end

return M
