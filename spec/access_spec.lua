require("spec.helper")

local Access = require("filesync/access")

describe("filesync.access", function()
    local now, access

    before_each(function()
        now = 1000
        access = Access.new(function() return now end)
    end)

    local function wrongCode()
        return access.code == "000000" and "000001" or "000000"
    end

    it("creates a 128-bit key and a six digit code", function()
        assert.is_truthy(access.key:match("^%x+$"))
        assert.are.equal(32, #access.key)
        assert.is_truthy(access.code:match("^%d%d%d%d%d%d$"))
    end)

    it("creates different secrets every time", function()
        assert.are_not.equal(access.key, Access.new(os.time).key)
    end)

    it("accepts only the exact key", function()
        assert.is_true(access:checkKey(access.key))
        assert.is_false(access:checkKey(nil))
        assert.is_false(access:checkKey(""))
        assert.is_false(access:checkKey(access.key:sub(1, -2)))
        assert.is_false(access:checkKey(access.key .. "0"))
        assert.is_false(access:checkKey(access.code))
    end)

    it("finds its cookie among others", function()
        assert.is_true(access:checkCookie("a=1; filesync_key=" .. access.key .. "; b=2"))
        assert.is_false(access:checkCookie(nil))
        assert.is_false(access:checkCookie(""))
        assert.is_false(access:checkCookie("filesync_key="))
        assert.is_false(access:checkCookie("other=" .. access.key))
        assert.is_false(access:checkCookie("xfilesync_key=" .. access.key))
    end)

    it("accepts the code with or without the space shown on screen", function()
        assert.is_true((access:tryCode(access.code)))
        assert.is_true((access:tryCode(access.code:sub(1, 3) .. " " .. access.code:sub(4))))
    end)

    it("rejects wrong and missing codes", function()
        local ok, reason = access:tryCode(wrongCode())
        assert.is_false(ok)
        assert.are.equal("wrong", reason)
        assert.is_false((access:tryCode(nil)))
        assert.is_false((access:tryCode("")))
    end)

    it("locks after too many wrong codes, even for the right one", function()
        for _ = 1, Access.MAX_ATTEMPTS - 1 do
            assert.are.equal("wrong", select(2, access:tryCode(wrongCode())))
        end
        assert.are.equal("locked", select(2, access:tryCode(wrongCode())))
        assert.are.equal("locked", select(2, access:tryCode(access.code)))
        now = now + Access.LOCKOUT_SECONDS
        assert.is_true((access:tryCode(access.code)))
    end)

    it("still accepts the key while codes are locked", function()
        for _ = 1, Access.MAX_ATTEMPTS do access:tryCode(wrongCode()) end
        assert.is_true(access:checkKey(access.key))
    end)
end)
