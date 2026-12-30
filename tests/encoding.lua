-- Offline stand-in for C_EncodingUtil (base64, zlib via LibDeflate, CBOR decode)
local LibDeflate = dofile("E:/VScode/TipTac/TipTacOptions/Libs/LibDeflate/LibDeflate.lua")
local b64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local rev = {} for i = 1, 64 do rev[b64:byte(i)] = i - 1 end
local function DecodeBase64(s)
  local out, n, bits, val = {}, 0, 0, 0
  for i = 1, #s do
    local c = rev[s:byte(i)]
    if c then
      val = val * 64 + c; bits = bits + 6
      if bits >= 8 then
        bits = bits - 8
        local byte = math.floor(val / 2 ^ bits)
        val = val - byte * 2 ^ bits
        n = n + 1; out[n] = string.char(byte)
      end
    end
  end
  return table.concat(out)
end
local function DecompressString(s, method)
  if method == 1 then return LibDeflate:DecompressZlib(s)
  elseif method == 0 or method == nil then return LibDeflate:DecompressDeflate(s) end
  error("unsupported method " .. tostring(method))
end
local function DeserializeCBOR(s)
  local pos = 1
  local item
  local function u(n) local v = 0 for i = 0, n - 1 do v = v * 256 + s:byte(pos + i) end pos = pos + n return v end
  local function arg(info)
    if info < 24 then return info elseif info == 24 then return u(1) elseif info == 25 then return u(2)
    elseif info == 26 then return u(4) elseif info == 27 then return u(8) end
    error("cbor info " .. info)
  end
  function item()
    local ib = s:byte(pos); pos = pos + 1
    local major, info = math.floor(ib / 32), ib % 32
    if major == 0 then return arg(info)
    elseif major == 1 then return -1 - arg(info)
    elseif major == 2 or major == 3 then local n = arg(info) local str = s:sub(pos, pos + n - 1) pos = pos + n return str
    elseif major == 4 then local n = arg(info) local t = {} for i = 1, n do t[i] = item() end return t
    elseif major == 5 then local n = arg(info) local t = {} for _ = 1, n do local k = item() t[k] = item() end return t
    elseif major == 6 then arg(info) return item()
    else
      if info == 20 then return false elseif info == 21 then return true elseif info == 22 or info == 23 then return nil
      elseif info == 25 then -- half float
        local h = u(2); local e = math.floor(h / 1024) % 32; local m = h % 1024; local sgn = h >= 32768 and -1 or 1
        if e == 0 then return sgn * m * 2 ^ -24 elseif e == 31 then return sgn * math.huge end
        return sgn * (1 + m / 1024) * 2 ^ (e - 15)
      elseif info == 26 then
        local b = u(4); local sgn = b >= 2^31 and -1 or 1; b = b % 2^31
        local e = math.floor(b / 2^23); local m = b % 2^23
        if e == 0 then return sgn * m * 2^-149 end
        return sgn * (1 + m / 2^23) * 2 ^ (e - 127)
      elseif info == 27 then
        local hi, lo = u(4), u(4); local sgn = hi >= 2^31 and -1 or 1; hi = hi % 2^31
        local e = math.floor(hi / 2^20); local m = (hi % 2^20) * 2^32 + lo
        if e == 0 then return sgn * m * 2^-1074 end
        return sgn * (1 + m / 2^52) * 2 ^ (e - 1023)
      end
      error("cbor simple " .. info)
    end
  end
  return item()
end
C_EncodingUtil = { DecodeBase64 = DecodeBase64, DecompressString = DecompressString, DeserializeCBOR = DeserializeCBOR }
