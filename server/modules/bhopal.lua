-- Bhopal Royale server runtime: match invites + short join codes.
-- Online matches are Nakama relayed matches: the host creates one and every
-- packet between players is relayed by this server. An invite / code just
-- carries the match id; joining it puts you in the host's match.

local nk = require("nakama")

local function invite_send(context, payload)
  local data = nk.json_decode(payload)
  if not data.user_id or not data.match_id then
    error("invite_send: user_id and match_id required")
  end
  nk.notifications_send({
    {
      user_id = data.user_id,
      subject = "Match invite",
      content = { match_id = data.match_id, from = context.username or data.from or "A friend" },
      code = 1001,
      persistent = false
    }
  })
  return nk.json_encode({ ok = true })
end

nk.register_rpc(invite_send, "invite_send")

-- ---- Short invite codes ----
-- The host creates a short code mapped to their match id; a friend types
-- the code to fetch it and join. Codes live in system-owned storage under
-- the "invite_codes" collection.
local SYSTEM_ID = "00000000-0000-0000-0000-000000000000"

local function gen_code()
  local u = string.gsub(nk.uuid_v4(), "-", "")
  return string.upper(string.sub(u, 1, 6))
end

local function code_create(context, payload)
  local data = nk.json_decode(payload)
  if not data.match_id or data.match_id == "" then
    error("match_id required")
  end
  local code = gen_code()
  nk.storage_write({
    {
      collection = "invite_codes",
      key = code,
      user_id = SYSTEM_ID,
      value = { match_id = data.match_id, from = context.username or "host" },
      permission_read = 2,
      permission_write = 0
    }
  })
  return nk.json_encode({ code = code })
end

local function code_resolve(context, payload)
  local data = nk.json_decode(payload)
  local code = string.upper(data.code or "")
  if code == "" then
    return nk.json_encode({ match_id = "" })
  end
  local objects = nk.storage_read({
    { collection = "invite_codes", key = code, user_id = SYSTEM_ID }
  })
  if #objects == 0 then
    return nk.json_encode({ match_id = "" })
  end
  return nk.json_encode({ match_id = objects[1].value.match_id or "", from = objects[1].value.from })
end

nk.register_rpc(code_create, "code_create")
nk.register_rpc(code_resolve, "code_resolve")
