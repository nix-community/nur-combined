" ENV VARS
" VIMINIT=/path/to/init.vim to use a different vimrc

" all we do from here is load each .vim or .lua file from ~/.config/nvim/rc.d/
let s:dir = expand('<sfile>:p:h')

let s:configs = glob(s:dir . '/rc.d/*.vim', v:true, v:true)
                    \ + glob(s:dir . '/rc.d/*.lua', v:true, v:true)
for s:file in sort(s:configs)
  execute 'source' fnameescape(s:file)
endfor

unlet! s:dir s:configs s:file
