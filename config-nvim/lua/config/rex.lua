if not vim.env.REX_BLOCK or vim.fn.executable("rex") ~= 1 then
  -- we're not in rex, skip this file
  return
end

-- the following is like "christoomey/vim-tmux-navigator", but for rex.
-- the rex half is in `~/.config/rex/nvim-rex-navigator.lua`
local directions = { h = "left", j = "down", k = "up", l = "right" }

for key, direction in pairs(directions) do
  vim.keymap.set("n", "<C-" .. key .. ">", function()
    local window = vim.api.nvim_get_current_win()
    vim.cmd.wincmd(key)
    if vim.api.nvim_get_current_win() == window then
      vim.system({ "rex", "focus", direction }, { text = true }, function(result)
        if result.code ~= 0 then
          vim.schedule(function()
            vim.notify(vim.trim(result.stderr), vim.log.levels.WARN)
          end)
        end
      end)
    end
  end, { desc = "Navigate split " .. direction })
end
