-- Karma of Warcraft - SHA-256 in plain Lua arithmetic.
-- Used for the per-target account token (see Core.lua, ns.AccountToken): a keyed hash
-- is what makes the tokens of one account impossible to link across different targets.
-- It uses no library at all: the game's `bit` library lacks rotate/tobit/tohex (and differs between clients),
-- so everything is done with + - * / % and a small nibble table.
-- ns.SHA256(text) returns 64 lowercase hex characters. A self-test runs when the file loads;
-- if it fails, ns.SHA256 returns nil (the addon then simply sends no account token).

local _, ns = ...

local K = {
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5,
    0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3,
    0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc,
    0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7,
    0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13,
    0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3,
    0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5,
    0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208,
    0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
}
local H0 = {
    0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a,
    0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19,
}

local P32 = 4294967296
local floor = math.floor

-- 4-bit XOR / AND tables
local XOR, AND = {}, {}
for a = 0, 15 do
    XOR[a], AND[a] = {}, {}
    for b = 0, 15 do
        local x, y, rx, ra, v = a, b, 0, 0, 1
        for _ = 1, 4 do
            local xb, yb = x % 2, y % 2
            if xb ~= yb then rx = rx + v end
            if xb == 1 and yb == 1 then ra = ra + v end
            x, y, v = (x - xb) / 2, (y - yb) / 2, v * 2
        end
        XOR[a][b], AND[a][b] = rx, ra
    end
end

-- 32-bit operations on non-negative integers below 2^32
local function bxor(a, b)
    local r, v = 0, 1
    for _ = 1, 8 do
        local na, nb = a % 16, b % 16
        r = r + XOR[na][nb] * v
        a, b, v = (a - na) / 16, (b - nb) / 16, v * 16
    end
    return r
end

local function band(a, b)
    local r, v = 0, 1
    for _ = 1, 8 do
        local na, nb = a % 16, b % 16
        r = r + AND[na][nb] * v
        a, b, v = (a - na) / 16, (b - nb) / 16, v * 16
    end
    return r
end

local POW = {}
for n = 0, 32 do POW[n] = 2 ^ n end
local function rshift(x, n) return floor(x / POW[n]) end
local function lshift(x, n) return (x * POW[n]) % P32 end
local function ror(x, n) return floor(x / POW[n]) + (x * POW[32 - n]) % P32 end
local function bnot(x) return P32 - 1 - x end

local function Hash(msg)
    local len = #msg
    local bitlen = len * 8
    local hi, lo = floor(bitlen / P32), bitlen % P32
    msg = msg .. "\128" .. string.rep("\0", (55 - len) % 64) .. string.char(
        floor(hi / 16777216) % 256, floor(hi / 65536) % 256, floor(hi / 256) % 256, hi % 256,
        floor(lo / 16777216) % 256, floor(lo / 65536) % 256, floor(lo / 256) % 256, lo % 256)

    local H = { H0[1], H0[2], H0[3], H0[4], H0[5], H0[6], H0[7], H0[8] }
    local w = {}
    for chunk = 1, #msg, 64 do
        for i = 0, 15 do
            local a, b, c, d = msg:byte(chunk + i * 4, chunk + i * 4 + 3)
            w[i] = a * 16777216 + b * 65536 + c * 256 + d
        end
        for i = 16, 63 do
            local x, y = w[i - 15], w[i - 2]
            local s0 = bxor(bxor(ror(x, 7), ror(x, 18)), rshift(x, 3))
            local s1 = bxor(bxor(ror(y, 17), ror(y, 19)), rshift(y, 10))
            w[i] = (w[i - 16] + s0 + w[i - 7] + s1) % P32
        end
        local a, b, c, d, e, f, g, h = H[1], H[2], H[3], H[4], H[5], H[6], H[7], H[8]
        for i = 0, 63 do
            local S1 = bxor(bxor(ror(e, 6), ror(e, 11)), ror(e, 25))
            local ch = bxor(g, band(e, bxor(f, g)))
            local t1 = (h + S1 + ch + K[i + 1] + w[i]) % P32
            local S0 = bxor(bxor(ror(a, 2), ror(a, 13)), ror(a, 22))
            local ab = bxor(a, b)
            local maj = bxor(band(a, b), band(c, ab))
            local t2 = (S0 + maj) % P32
            h, g, f, e, d, c, b, a = g, f, e, (d + t1) % P32, c, b, a, (t1 + t2) % P32
        end
        H[1] = (H[1] + a) % P32; H[2] = (H[2] + b) % P32; H[3] = (H[3] + c) % P32; H[4] = (H[4] + d) % P32
        H[5] = (H[5] + e) % P32; H[6] = (H[6] + f) % P32; H[7] = (H[7] + g) % P32; H[8] = (H[8] + h) % P32
    end
    local out = {}
    for i = 1, 8 do out[i] = string.format("%08x", H[i]) end
    return table.concat(out)
end

local ok = pcall(function()
    ns.hashSelfTest = Hash("abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad"
end)
if ok and ns.hashSelfTest then
    ns.SHA256 = Hash
else
    ns.hashSelfTest = false
    ns.SHA256 = function() return nil end
end
