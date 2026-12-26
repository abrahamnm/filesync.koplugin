-- Stub heavy KOReader dependencies that httpserver.lua requires at load time
-- Controllable clock so _sendAll's idle deadline can be exercised without
-- real waiting; tests advance it via socket_stub.advance().
local socket_stub = {
    bind = function() return nil, "stub" end,
    _now = 0,
}
function socket_stub.gettime() return socket_stub._now end
function socket_stub.advance(seconds) socket_stub._now = socket_stub._now + seconds end
package.loaded["socket"] = socket_stub
package.loaded["ui/uimanager"] = {
    scheduleIn = function() end,
    show = function() end,
}

local HttpServer = require("filesync/httpserver")

-- Create a fresh instance for testing so we don't pollute the module table
local function new_server()
    return HttpServer:new()
end

describe("filesync.httpserver", function()

    describe("_urlDecode", function()
        local server

        before_each(function()
            server = new_server()
        end)

        it("decodes a plain string unchanged", function()
            assert.are.equal("hello", server:_urlDecode("hello"))
        end)

        it("decodes plus as space", function()
            assert.are.equal("hello world", server:_urlDecode("hello+world"))
        end)

        it("decodes percent-encoded characters", function()
            assert.are.equal("hello world", server:_urlDecode("hello%20world"))
        end)

        it("decodes slash encoding", function()
            assert.are.equal("/path/to/file", server:_urlDecode("%2Fpath%2Fto%2Ffile"))
        end)

        it("decodes special characters", function()
            assert.are.equal("a&b=c", server:_urlDecode("a%26b%3Dc"))
        end)

        it("handles mixed encoding", function()
            assert.are.equal("hello world & goodbye", server:_urlDecode("hello+world+%26+goodbye"))
        end)

        it("handles empty string", function()
            assert.are.equal("", server:_urlDecode(""))
        end)

        it("passes through unencoded characters", function()
            assert.are.equal("abc123", server:_urlDecode("abc123"))
        end)

        it("decodes unicode percent sequences", function()
            -- %C3%A9 is UTF-8 for e-acute
            assert.are.equal("\xC3\xA9", server:_urlDecode("%C3%A9"))
        end)
    end)

    describe("_parseQuery", function()
        local server

        before_each(function()
            server = new_server()
        end)

        it("returns empty table for nil", function()
            assert.are.same({}, server:_parseQuery(nil))
        end)

        it("returns empty table for empty string", function()
            assert.are.same({}, server:_parseQuery(""))
        end)

        it("parses a single key-value pair", function()
            local result = server:_parseQuery("key=value")
            assert.are.equal("value", result.key)
        end)

        it("parses multiple key-value pairs", function()
            local result = server:_parseQuery("a=1&b=2&c=3")
            assert.are.equal("1", result.a)
            assert.are.equal("2", result.b)
            assert.are.equal("3", result.c)
        end)

        it("decodes percent-encoded keys and values", function()
            local result = server:_parseQuery("path=%2Fbooks%2Fnovel.epub")
            assert.are.equal("/books/novel.epub", result.path)
        end)

        it("decodes plus signs in values", function()
            local result = server:_parseQuery("filter=my+book")
            assert.are.equal("my book", result.filter)
        end)

        it("handles key with empty value", function()
            local result = server:_parseQuery("key=")
            assert.are.equal("", result.key)
        end)

        it("handles key without equals sign", function()
            local result = server:_parseQuery("flag")
            assert.are.equal("", result.flag)
        end)

        it("parses a realistic files API query", function()
            local result = server:_parseQuery("path=%2F&sort=name&order=asc&filter=")
            assert.are.equal("/", result.path)
            assert.are.equal("name", result.sort)
            assert.are.equal("asc", result.order)
            assert.are.equal("", result.filter)
        end)
    end)

    describe("_extractBoundary", function()
        local server

        before_each(function()
            server = new_server()
        end)

        it("extracts boundary from standard Content-Type", function()
            assert.are.equal("----WebKitFormBoundaryABC123",
                server:_extractBoundary("multipart/form-data; boundary=----WebKitFormBoundaryABC123"))
        end)

        it("extracts boundary without semicolon separator", function()
            assert.are.equal("myboundary",
                server:_extractBoundary("multipart/form-data; boundary=myboundary"))
        end)

        it("returns nil for missing boundary", function()
            assert.is_nil(server:_extractBoundary("multipart/form-data"))
        end)

        it("returns nil for non-multipart content type", function()
            assert.is_nil(server:_extractBoundary("application/json"))
        end)

        it("returns nil for nil input", function()
            assert.is_nil(server:_extractBoundary(nil))
        end)

        it("extracts boundary with extra parameters after it", function()
            assert.are.equal("bound123",
                server:_extractBoundary("multipart/form-data; boundary=bound123; charset=utf-8"))
        end)

        it("handles boundary with hyphens", function()
            assert.are.equal("------WebKitFormBoundaryXYZ",
                server:_extractBoundary("multipart/form-data; boundary=------WebKitFormBoundaryXYZ"))
        end)
    end)

    describe("_extractUploadFilename", function()
        local server

        before_each(function()
            server = new_server()
        end)

        it("extracts a simple filename", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename="book.epub"'
            assert.are.equal("book.epub", server:_extractUploadFilename(headers, nil))
        end)

        it("strips Windows path components", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename="C:\\Users\\test\\book.epub"'
            assert.are.equal("book.epub", server:_extractUploadFilename(headers, nil))
        end)

        it("strips Unix path components", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename="/home/user/documents/book.pdf"'
            assert.are.equal("book.pdf", server:_extractUploadFilename(headers, nil))
        end)

        it("fixes iOS Safari .epub.zip suffix", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename="novel.epub.zip"'
            assert.are.equal("novel.epub", server:_extractUploadFilename(headers, nil))
        end)

        it("fixes iOS Safari .cbz.zip suffix", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename="comic.cbz.zip"'
            assert.are.equal("comic.cbz", server:_extractUploadFilename(headers, nil))
        end)

        it("does not strip .zip from regular zip files", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename="archive.zip"'
            assert.are.equal("archive.zip", server:_extractUploadFilename(headers, nil))
        end)

        it("returns nil for missing filename", function()
            local headers = 'Content-Disposition: form-data; name="files"'
            local result, err = server:_extractUploadFilename(headers, nil)
            assert.is_nil(result)
            assert.is_not_nil(err)
        end)

        it("returns nil for empty filename", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename=""'
            local result, err = server:_extractUploadFilename(headers, nil)
            assert.is_nil(result)
            assert.is_not_nil(err)
        end)

        it("handles filename with spaces", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename="my book (2024).epub"'
            assert.are.equal("my book (2024).epub", server:_extractUploadFilename(headers, nil))
        end)

        it("handles multiline headers", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename="test.pdf"\r\nContent-Type: application/pdf'
            assert.are.equal("test.pdf", server:_extractUploadFilename(headers, nil))
        end)

        it("handles filename with unicode characters", function()
            local headers = 'Content-Disposition: form-data; name="files"; filename="libro-español.epub"'
            assert.are.equal("libro-español.epub", server:_extractUploadFilename(headers, nil))
        end)
    end)

    --- Regression coverage for issue #53: the Kindle froze on the QR screen
    --- when the hotspot went away mid-upload.  The drain loop that runs after
    --- a failed upload treated receive()'s empty `partial` string as progress
    --- and looped forever, blocking the UI thread with no way out but a hard
    --- reset.  Each test caps the call count so a regression fails loudly
    --- instead of hanging the suite.
    describe("_drainBody", function()
        local server

        before_each(function()
            server = new_server()
        end)

        --- Mock client whose receive() replays `script` and then repeats its
        --- last entry forever, recording how many times it was called.
        local function mock_client(script)
            local client = { calls = 0 }
            function client:receive()
                self.calls = self.calls + 1
                if self.calls > 1000 then error("runaway drain loop") end
                local step = script[math.min(self.calls, #script)]
                return step[1], step[2], step[3]
            end
            return client
        end

        it("stops on a timeout with an empty partial", function()
            -- Peer vanished (hotspot off): (nil, "timeout", "") forever.
            local client = mock_client({ { nil, "timeout", "" } })
            server:_drainBody(client, 4096)
            assert.are.equal(1, client.calls)
        end)

        it("stops on a closed connection with an empty partial", function()
            local client = mock_client({ { nil, "closed", "" } })
            server:_drainBody(client, 4096)
            assert.are.equal(1, client.calls)
        end)

        it("stops when receive returns no partial at all", function()
            local client = mock_client({ { nil, "closed", nil } })
            server:_drainBody(client, 4096)
            assert.are.equal(1, client.calls)
        end)

        it("consumes the expected bytes and stops", function()
            local client = mock_client({
                { string.rep("x", 100) },
                { string.rep("x", 100) },
                { nil, "timeout", "" },
            })
            server:_drainBody(client, 200)
            assert.are.equal(2, client.calls)
        end)

        it("counts a non-empty partial as progress, then stops", function()
            local client = mock_client({
                { nil, "timeout", string.rep("x", 50) },
                { nil, "timeout", "" },
            })
            server:_drainBody(client, 50)
            assert.are.equal(1, client.calls)
        end)

        it("does nothing when there is nothing left to drain", function()
            local client = mock_client({ { nil, "timeout", "" } })
            server:_drainBody(client, 0)
            assert.are.equal(0, client.calls)
        end)

        it("does nothing when more was read than announced", function()
            local client = mock_client({ { nil, "timeout", "" } })
            server:_drainBody(client, -10)
            assert.are.equal(0, client.calls)
        end)
    end)

    --- Regression coverage for issue #54: _sendAll spun forever once a client
    --- went away mid-response, freezing KOReader hard enough to need a reset.
    --- send() reports the last byte written within [i, j], which equals the
    --- current `sent` when nothing goes out, so only a strictly larger index
    --- is progress.  Each test caps the call count so a regression fails
    --- loudly instead of hanging the suite.
    describe("_sendAll", function()
        local server

        before_each(function()
            server = new_server()
            socket_stub._now = 0
        end)

        --- Mock client whose send() replays `script` and then repeats its last
        --- entry forever, recording how many times it was called.  Each entry
        --- is returned verbatim as (bytes, err, partial).
        local function mock_client(script)
            local client = { calls = 0 }
            function client:send()
                self.calls = self.calls + 1
                if self.calls > 1000 then error("runaway send loop") end
                local step = script[math.min(self.calls, #script)]
                return step[1], step[2], step[3]
            end
            return client
        end

        it("returns the byte count when the whole buffer goes out at once", function()
            local client = mock_client({ { 10 } })
            assert.are.equal(10, server:_sendAll(client, string.rep("x", 10)))
            assert.are.equal(1, client.calls)
        end)

        it("resumes after a partial write", function()
            local client = mock_client({ { 4 }, { 10 } })
            assert.are.equal(10, server:_sendAll(client, string.rep("x", 10)))
            assert.are.equal(2, client.calls)
        end)

        it("gives up at once when the peer closed after a partial write", function()
            -- The freeze: partial == sent (4), which the old code read as progress.
            local client = mock_client({ { 4 }, { nil, "closed", 4 } })
            local ok, err = server:_sendAll(client, string.rep("x", 10))
            assert.is_nil(ok)
            assert.are.equal("closed", err)
            assert.are.equal(2, client.calls)
        end)

        it("gives up at once when the network is unreachable", function()
            local client = mock_client({ { 4 }, { nil, "Network is unreachable", 4 } })
            local ok, err = server:_sendAll(client, string.rep("x", 10))
            assert.is_nil(ok)
            assert.are.equal("Network is unreachable", err)
            assert.are.equal(2, client.calls)
        end)

        it("gives up when nothing was sent at all", function()
            local client = mock_client({ { nil, "closed", 0 } })
            local ok, err = server:_sendAll(client, string.rep("x", 10))
            assert.is_nil(ok)
            assert.are.equal("closed", err)
            assert.are.equal(1, client.calls)
        end)

        it("retries a timeout while inside the idle budget", function()
            local client = mock_client({ { 4 }, { nil, "timeout", 4 }, { 10 } })
            assert.are.equal(10, server:_sendAll(client, string.rep("x", 10)))
            assert.are.equal(3, client.calls)
        end)

        it("gives up on a timeout that never makes progress", function()
            local client = mock_client({ { 4 }, { nil, "timeout", 4 } })
            -- Each retry burns CONNECTION_TIMEOUT of wall clock.
            local real_send = client.send
            function client:send(...)
                socket_stub.advance(2)
                return real_send(self, ...)
            end
            local ok, err = server:_sendAll(client, string.rep("x", 10))
            assert.is_nil(ok)
            assert.are.equal("timeout", err)
            -- 15s budget / 2s per retry, not 1000.
            assert.is_true(client.calls < 12)
        end)

        it("extends the idle budget whenever bytes actually move", function()
            -- A slow but live peer: one byte per call, each taking 2s. Without
            -- the extension the 15s budget would cut it off partway.
            local client = { calls = 0, sent = 0 }
            function client:send()
                self.calls = self.calls + 1
                if self.calls > 1000 then error("runaway send loop") end
                socket_stub.advance(2)
                self.sent = self.sent + 1
                if self.sent >= 20 then return 20 end
                return nil, "timeout", self.sent
            end
            assert.are.equal(20, server:_sendAll(client, string.rep("x", 20)))
            assert.are.equal(20, client.calls)
        end)

        it("sends nothing for an empty buffer", function()
            local client = mock_client({ { 0 } })
            assert.are.equal(0, server:_sendAll(client, ""))
            assert.are.equal(0, client.calls)
        end)
    end)

    --- Safe mode must refuse to store anything KOReader could run (its own
    --- plugins, patches and settings are all .lua files under root_dir).
    describe("POST /api/upload file types", function()
        local previous_manager, previous_lfs, real_open, safe_mode, opened

        before_each(function()
            safe_mode = true
            opened = {}
            previous_manager = package.loaded["filesync/filesyncmanager"]
            package.loaded["filesync/filesyncmanager"] = {
                getSafeMode = function() return safe_mode end,
            }
            previous_lfs = package.loaded["lfs"]
            package.loaded["lfs"] = {attributes = function() return {mode = "directory"} end}
            package.loaded["filesync/fileops"] = nil
            real_open = io.open
            io.open = function(path)
                table.insert(opened, path)
                return {write = function() return true end, close = function() end}
            end
        end)

        after_each(function()
            io.open = real_open
            package.loaded["lfs"] = previous_lfs
            package.loaded["filesync/fileops"] = nil
            package.loaded["filesync/filesyncmanager"] = previous_manager
        end)

        -- Push one multipart body through the real streaming parser and
        -- return the HTTP status it answers with.
        local function upload(...)
            local parts = {}
            for _, name in ipairs({...}) do
                table.insert(parts, '--XX\r\nContent-Disposition: form-data; name="file"; filename="'
                    .. name .. '"\r\n\r\ndata\r\n')
            end
            local body = table.concat(parts) .. "--XX--\r\n"
            local client, pos = {settimeout = function() end}, 1
            function client:receive(n)
                local data = body:sub(pos, pos + n - 1)
                pos = pos + #data
                return data
            end
            local server, status = new_server(), nil
            server._fileops = require("filesync/fileops")
            server._fileops:setRootDir("/mnt/us")
            server._sendJSON = function(_self, _client, code) status = code end
            server:_handleStreamingUpload(client, #body, "multipart/form-data; boundary=XX", "/koreader")
            return status
        end

        it("refuses unlisted types in safe mode without opening a file", function()
            for _, name in ipairs({"main.lua", "MAIN.LUA", "a.epub.lua", "main.lua.", "KoboRoot.tgz", "run.sh", "config"}) do
                assert.are.equal(403, upload(name), name)
            end
            assert.are.same({}, opened)
        end)

        it("still stores books in safe mode", function()
            assert.are.equal(200, upload("book.epub"))
            assert.are.equal(200, upload("novel.epub.zip")) -- iOS Safari suffix
            assert.are.same({"/mnt/us/koreader/book.epub", "/mnt/us/koreader/novel.epub"}, opened)
        end)

        it("skips only the refused part of a mixed upload", function()
            assert.are.equal(200, upload("main.lua", "book.epub"))
            assert.are.same({"/mnt/us/koreader/book.epub"}, opened)
        end)

        it("stores any type when safe mode is off", function()
            safe_mode = false
            assert.are.equal(200, upload("main.lua"))
            assert.are.same({"/mnt/us/koreader/main.lua"}, opened)
        end)
    end)

    describe("GET /api/health", function()
        local JSON = require("filesync/json")
        local DeviceInfo = require("filesync/deviceinfo")
        local previous_manager

        before_each(function()
            -- _route asks the manager for safe mode on every API call.
            previous_manager = package.loaded["filesync/filesyncmanager"]
            package.loaded["filesync/filesyncmanager"] = {
                getSafeMode = function() return true end,
            }
        end)

        after_each(function()
            package.loaded["filesync/filesyncmanager"] = previous_manager
        end)

        -- Send a request through the real router and _sendJSON, capture the
        -- raw HTTP response, and return its status line and decoded body.
        local function get_health(server)
            local raw
            server._sendAll = function(_self, _client, data) raw = data end
            server:_route({}, "GET", "/api/health", "", {}, nil)
            assert.is_not_nil(raw)
            local status_line = raw:match("^([^\r\n]+)")
            local body = raw:match("\r\n\r\n(.*)$")
            local decoded = JSON.decode(body)
            assert.is_not_nil(decoded, "health body is not valid JSON: " .. tostring(body))
            return status_line, decoded
        end

        local function kobo_colour()
            local yes = function() return true end
            local no = function() return false end
            return {
                model = "Kobo_monza",
                screen = {
                    -- Rotated to landscape right now; native size is portrait.
                    getWidth = function() return 1680 end,
                    getHeight = function() return 1264 end,
                    getScreenWidth = function() return 1264 end,
                    getScreenHeight = function() return 1680 end,
                    getDPI = function() return 300 end,
                    isColorEnabled = function() return true end,
                },
                isKobo = yes, isKindle = no, isPocketBook = no, isAndroid = no,
                isRemarkable = no, isCervantes = no, isSDL = no,
                hasColorScreen = yes,
            }
        end

        it("keeps the existing fields unchanged and adds the device block", function()
            local server = HttpServer:new{
                root_dir = "/mnt/onboard",
                device_info_provider = DeviceInfo.provider(kobo_colour(), {
                    getCurrentRevision = function() return "v2025.08" end,
                }),
            }
            server._fileops = {}
            local status_line, body = get_health(server)
            assert.are.equal("HTTP/1.1 200 OK", status_line)
            assert.are.same({
                status = "ok",
                root_dir = "/mnt/onboard",
                fileops_loaded = true,
                device = {
                    model = "Kobo_monza",
                    platform = "kobo",
                    screen = { width = 1264, height = 1680, dpi = 300 },
                    color_screen = true,
                    color_enabled = true,
                    koreader_version = "v2025.08",
                },
            }, body)
        end)

        it("answers in safe mode and outside it", function()
            for _, safe in ipairs({ true, false }) do
                package.loaded["filesync/filesyncmanager"] = {
                    getSafeMode = function() return safe end,
                }
                local server = HttpServer:new{
                    root_dir = "/mnt/onboard",
                    device_info_provider = function() return { platform = "kobo" } end,
                }
                local _, body = get_health(server)
                assert.are.same({ platform = "kobo" }, body.device)
            end
        end)

        it("omits the device block when no provider is set", function()
            local server = HttpServer:new{ root_dir = "/mnt/us" }
            local status_line, body = get_health(server)
            assert.are.equal("HTTP/1.1 200 OK", status_line)
            assert.are.same({ status = "ok", root_dir = "/mnt/us", fileops_loaded = false }, body)
        end)

        it("still answers when the provider throws", function()
            local server = HttpServer:new{
                root_dir = "/mnt/us",
                device_info_provider = function() error("device exploded") end,
            }
            server._fileops = {}
            local status_line, body = get_health(server)
            assert.are.equal("HTTP/1.1 200 OK", status_line)
            assert.are.same({ status = "ok", root_dir = "/mnt/us", fileops_loaded = true }, body)
        end)

        it("still answers when every device API throws", function()
            local boom = function() error("boom") end
            local device = setmetatable({ screen = setmetatable({}, { __index = boom }) },
                                        { __index = boom })
            local server = HttpServer:new{
                root_dir = "/mnt/us",
                device_info_provider = DeviceInfo.provider(device, { getCurrentRevision = boom }),
            }
            local status_line, body = get_health(server)
            assert.are.equal("HTTP/1.1 200 OK", status_line)
            assert.are.equal("ok", body.status)
            assert.are.same({ platform = "other" }, body.device)
        end)

        it("ignores a provider that returns something other than a table", function()
            for _, bad in ipairs({ "nope", 42, true }) do
                local server = HttpServer:new{
                    root_dir = "/mnt/us",
                    device_info_provider = function() return bad end,
                }
                local _, body = get_health(server)
                assert.is_nil(body.device)
            end
            -- An empty table would encode as [] and must be left out too.
            local server = HttpServer:new{
                root_dir = "/mnt/us",
                device_info_provider = function() return {} end,
            }
            local _, body = get_health(server)
            assert.is_nil(body.device)
        end)
    end)

    describe("access control", function()
        local Access = require("filesync/access")
        local server, sent, routed, uploaded, previous_settings

        -- Feed one raw request through _handleClient.
        local function request(raw)
            local head, body = raw:match("^(.-\r\n\r\n)(.*)$")
            local lines = {}
            for line in head:gmatch("(.-)\r\n") do lines[#lines + 1] = line end
            sent, routed, uploaded = "", nil, false
            local client = {
                settimeout = function() end,
                close = function() end,
                receive = function(_, what)
                    if type(what) == "number" then
                        local part = body:sub(1, what)
                        body = body:sub(what + 1)
                        return part
                    end
                    return table.remove(lines, 1)
                end,
            }
            server:_handleClient(client)
            return tonumber(sent:match("^HTTP/1.1 (%d+)"))
        end

        local function get(path, cookie)
            return request("GET " .. path .. " HTTP/1.1\r\nHost: x\r\n"
                .. (cookie and "Cookie: " .. cookie .. "\r\n" or "") .. "\r\n")
        end

        local function login(code)
            local body = "code=" .. code
            return request("POST /login HTTP/1.1\r\nContent-Length: " .. #body .. "\r\n\r\n" .. body)
        end

        after_each(function() _G.G_reader_settings = previous_settings end)

        before_each(function()
            -- The code page is translated, which reads the language setting.
            previous_settings = _G.G_reader_settings
            _G.G_reader_settings = { readSetting = function() return "en" end }
            server = HttpServer:new{ access = Access.new(function() return 0 end) }
            server._sendAll = function(_, _client, data) sent = sent .. data return true end
            server._route = function(_, _client, _method, path) routed = path end
            server._handleStreamingUpload = function() uploaded = true end
        end)

        it("does not get in the way when it is off", function()
            server.access = nil
            get("/api/files")
            assert.are.equal("/api/files", routed)
        end)

        it("refuses every API route without the cookie", function()
            for _, path in ipairs({ "/api/files", "/api/download?path=/a.epub", "/api/health", "/api/lang" }) do
                assert.are.equal(401, get(path))
                assert.is_nil(routed)
            end
        end)

        it("refuses uploads without the cookie", function()
            assert.are.equal(401, request("POST /api/upload?path=/ HTTP/1.1\r\nContent-Length: 5\r\n\r\nhello"))
            assert.is_false(uploaded)
        end)

        it("shows the code page without leaking the secrets", function()
            assert.are.equal(401, get("/"))
            assert.is_truthy(sent:find('action="/login"', 1, true))
            assert.is_nil(sent:find(server.access.key, 1, true))
            assert.is_nil(sent:find(server.access.code, 1, true))
        end)

        it("swaps the QR key for a cookie", function()
            assert.are.equal(303, get("/?key=" .. server.access.key))
            local cookie = sent:match("Set%-Cookie: ([^;]+)")
            get("/api/files", cookie)
            assert.are.equal("/api/files", routed)
        end)

        it("refuses a wrong QR key", function()
            assert.are.equal(401, get("/?key=0000"))
        end)

        it("swaps the typed code for a cookie", function()
            assert.are.equal(303, login(server.access.code))
            assert.is_truthy(sent:find(server.access.key, 1, true))
        end)

        it("refuses a wrong code and an oversized form", function()
            assert.are.equal(401, login("nope"))
            assert.are.equal(401, login(string.rep("0", 5000)))
        end)

        it("does not accept the key as an API parameter", function()
            assert.are.equal(401, get("/api/files?key=" .. server.access.key))
        end)
    end)
end)
