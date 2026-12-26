--- Access control for the web server: pure logic, no KOReader dependencies.
---
--- Each session has two secrets with the same power:
---   key   128-bit value carried by the QR code, then kept in a cookie
---   code  6 digits shown on the e-reader, for people who type the URL
---
--- Wrong codes are rate-limited, since six digits alone could be guessed.

local Access = {}
Access.__index = Access

Access.COOKIE = "filesync_key"
Access.MAX_ATTEMPTS = 5
Access.LOCKOUT_SECONDS = 30

--- @param length number: how many random bytes to return
--- @return string
local function randomBytes(length)
    local f = io.open("/dev/urandom", "rb")
    local bytes = f and f:read(length)
    if f then f:close() end
    if not bytes or #bytes < length then
        -- Never start with a guessable secret; the caller reports the failure.
        error("no source of randomness")
    end
    return bytes
end

--- Compare without stopping at the first difference.
local function sameSecret(a, b)
    if type(a) ~= "string" or #a ~= #b then return false end
    local same = true
    for i = 1, #b do
        if a:byte(i) ~= b:byte(i) then same = false end
    end
    return same
end

--- @param now function: monotonic-enough clock, in seconds
function Access.new(now)
    local key = randomBytes(16):gsub(".", function(c)
        return string.format("%02x", c:byte())
    end)
    local a, b, c = randomBytes(3):byte(1, 3)
    return setmetatable({
        key = key,
        code = string.format("%06d", (a * 65536 + b * 256 + c) % 1000000),
        _now = now,
        _failed = 0,
        _locked_until = 0,
    }, Access)
end

function Access:checkKey(key)
    return sameSecret(key, self.key)
end

--- @param header string|nil: value of the Cookie request header
function Access:checkCookie(header)
    for name, value in (header or ""):gmatch("([^=;%s]+)=([^;%s]*)") do
        if name == Access.COOKIE and self:checkKey(value) then return true end
    end
    return false
end

--- @return boolean: true when the code is right
--- @return string|nil: "wrong" or "locked" otherwise
function Access:tryCode(code)
    local now = self._now()
    if now < self._locked_until then return false, "locked" end
    if sameSecret((code or ""):gsub("%s", ""), self.code) then
        self._failed = 0
        return true
    end
    self._failed = self._failed + 1
    if self._failed >= Access.MAX_ATTEMPTS then
        self._failed = 0
        self._locked_until = now + Access.LOCKOUT_SECONDS
        return false, "locked"
    end
    return false, "wrong"
end

--- Lax keeps the cookie off requests made by other websites, except plain
--- links, while still letting a QR scanner app open the page.
function Access:setCookieHeader()
    return Access.COOKIE .. "=" .. self.key .. "; Path=/; HttpOnly; SameSite=Lax"
end

return Access
