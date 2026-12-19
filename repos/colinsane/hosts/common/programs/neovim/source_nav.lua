-- navigate between a C source file and its corresponding header.
-- press `H` to toggle `.c` <-> `.h`

local function toggle_header_source()
  local new_ext = vim.fn.expand("%:e") == "c" and "h" or "c"
  local newfile = vim.fn.expand("%:r") .. "." .. new_ext
  vim.cmd.edit(vim.fn.fnameescape(newfile))
end

vim.keymap.set("n", "H", toggle_header_source, { desc = "cycle between .h <-> .c files" })
