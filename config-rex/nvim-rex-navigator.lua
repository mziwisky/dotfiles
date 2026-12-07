-- this requires cooperation with neovim, as configured in ~/.config/nvim/lua/config/rex.lua
rex.action {
  name = "navigate_split",
  title = "Navigate Rex or Neovim Split",
  args = { key = "string", direction = "string" },
  run = function(ctx, args)
    local process = rex.block.call("com.superlogical.terminal", "process", {})
    local foreground = process and process.foreground
    local name = foreground and foreground.name
    if name and name:match("[^/]+$") == "nvim" then
      rex.client.queue("pane.send_key", { key = args.key })
    else
      rex.client.queue("pane.focus", { direction = args.direction, wrap = false })
    end
  end,
}

rex.bind("ctrl+h", "navigate_split", { key = "ctrl+h", direction = "left" })
rex.bind("ctrl+j", "navigate_split", { key = "ctrl+j", direction = "down" })
rex.bind("ctrl+k", "navigate_split", { key = "ctrl+k", direction = "up" })
rex.bind("ctrl+l", "navigate_split", { key = "ctrl+l", direction = "right" })
