-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },
      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

-- Setup lazy.nvim
require("lazy").setup({
  spec = {
    { import = "plugins" }
  },
  -- Configure any other settings here. See the documentation for more details.
  checker = {
    enabled = true, -- automatically check for plugin updates
    notify = false, -- don't do the annoying notification (i have a statusline item)
    frequency = 259200, -- check once every 3 days
  },
  -- added the following to fix a memory leak which no longer exists since enabling ui2 -- now the
  -- multi-line messages spewed by this flaky watcher are just a little annoying, but don't bring my
  -- computer to its knees.  i guess if it gets too annoying, uncomment.
  -- -- the watcher sporadically fails to find lua/plugins/ in long-lived sessions and reports every
  -- -- file deleted, then added, reloading the whole spec each time. `:Lazy reload` by hand instead.
  -- change_detection = { enabled = false },
})

