" let the terminal handle mouse events, that way i get OS-level ctrl+shift+c/etc
" this used to be default, until <https://github.com/neovim/neovim/pull/19290>
set mouse=

" copy/paste to system clipboard
set clipboard=unnamedplus

" screw tabs; always expand them into spaces
set expandtab

" at least don't open files with sections folded by default
set nofoldenable

" allow text substitutions for certain glyphs.
" higher number = more aggressive substitution (0, 1, 2, 3)
" i only make use of this for tex, but it's unclear how to
" apply that *just* to tex and retain the SyntaxRange stuff.
set conceallevel=2

" horizontal rule under the active line
" set cursorline

" highlight trailing space & related syntax errors (doesn't seem to work??)
" let c_space_errors=1
" let python_space_errors=1

" enable highlighting of leading/trailing spaces,
" and especially tabs
" source: https://www.reddit.com/r/neovim/comments/chlmfk/highlight_trailing_whitespaces_in_neovim/
set list
set listchars=tab:▷\·,trail:·,extends:◣,precedes:◢,nbsp:○

" use tab completion to see all colorscheme options:
" :colorscheme <tab>
" colors can be more finely set by editing ~/.config/nvim/colors/$colorscheme
" see: <https://neovim.io/doc/user/usr_06.html>

" black-on-white schemes:
" colorscheme delek
" colorscheme shine
colorscheme vim
" colorscheme zellner
"
" use the terminal's ANSI palette for syntax highlighting.
set notermguicolors

" when using vim to view manpages
"   (`:Man topic` or `MANPAGER='nvim +Man!' man topic` or `vim man://topic`),
" instruct `man` to output unwrapped buffers, and let vim soft-wrap them.
" this allows one to resize the terminal and have the manpage be re-rendered.
" see: <https://github.com/neovim/neovim/issues/11436>
let g:man_hardwrap=0

" netrw builtin filebrowser
" 'i' = case *I*nsensitive sorting
" it's (likely) the `how` field from <https://neovim.io/doc/user/builtin.html#sort()>
let g:netrw_sort_options="i"
" reset the default "sort sequence", which otherwise sorts vaguely by _suffix_
" instead of file name. this is a list of regular expressions, where names
" matching earlier entries are grouped higher than names matching later entries.
" - '[\/]$' matches directories (and possibly symlinks whose content ends in a /).
"   use it to place directories above non-directory entries
let g:netrw_sort_sequence="[\/]$,*"
" let g:netrw_sort_sequence="*"
