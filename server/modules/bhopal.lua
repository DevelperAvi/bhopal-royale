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
