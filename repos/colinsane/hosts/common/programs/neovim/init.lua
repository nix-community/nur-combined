-- ENV VARS
-- VIMINIT=/path/to/init.lua to use a different vimrc

-- all we do from here is load everything in ~/.config/nvim/rc.d/, in sorted order.
-- `:source` dispatches on file extension (vimscript / lua) itself.
local dir = vim.fn.stdpath("config") .. "/rc.d"
for _, file in ipairs(vim.fn.sort(vim.fn.glob(dir .. "/*", true, true))) do
  vim.cmd.source(vim.fn.fnameescape(file))
end
