-- Bhopal Royale server runtime: match invites.
-- A friend who invites you calls the "invite_send" RPC with your user id and
-- the host's tunnel address; Nakama pushes it to you as a real-time
-- notification (code 1001), which your game turns into a "JOIN / DECLINE"
-- popup. The address itself is the host's playit tunnel, so accepting just
-- connects you peer-to-peer like any other join.

local nk = require("nakama")

local function invite_send(context, payload)
  local data = nk.json_decode(payload)
  if not data.user_id or not data.address then
    error("invite_send: user_id and address required")
  end
  nk.notifications_send({
    {
      user_id = data.user_id,
      subject = "Match invite",
      content = { address = data.address, from = data.from or "A friend" },
      code = 1001,
      persistent = false
    }
  })
  return nk.json_encode({ ok = true })
end

nk.register_rpc(invite_send, "invite_send")

-- ---- Short invite codes ----
-- The host creates a short code mapped to their tunnel address; a friend
-- types the code to fetch the address and join. Codes live in system-owned
-- storage under the "invite_codes" collection.
local SYSTEM_ID = "00000000-0000-0000-0000-000000000000"

local function gen_code()
  local u = string.gsub(nk.uuid_v4(), "-", "")
  return string.upper(string.sub(u, 1, 6))
end

local function code_create(context, payload)
  local data = nk.json_decode(payload)
  if not data.address or data.address == "" then
    error("address required")
  end
  local code = gen_code()
  nk.storage_write({
    {
      collection = "invite_codes",
      key = code,
      user_id = SYSTEM_ID,
      value = { address = data.address, from = context.username or "host" },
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
    return nk.json_encode({ address = "" })
  end
  local objects = nk.storage_read({
    { collection = "invite_codes", key = code, user_id = SYSTEM_ID }
  })
  if #objects == 0 then
    return nk.json_encode({ address = "" })
  end
  return nk.json_encode({ address = objects[1].value.address, from = objects[1].value.from })
end

nk.register_rpc(code_create, "code_create")
nk.register_rpc(code_resolve, "code_resolve")
