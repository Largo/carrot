#!/bin/sh
# Inside emsdk: a plain Spinel C file with JSPI fibers, wasm32:  build-plain.sh IN.c OUT.js
set -e
SP=/sp; B=/t; INC="-I$SP/lib -I$SP/lib/regexp -I$SP/lib/regexp/shim"
sed "s/PTR(/Number(/" /p/wasm/pre.js > /tmp/pre.js
emcc -O2 -w -sSUPPORT_LONGJMP=wasm $INC "$1" /p/wasm/fiber_jspi.c $B/rt32/rt.a -lm -sJSPI -sJSPI_EXPORTS=carrot_context_enter \
  -sEXPORTED_FUNCTIONS=_main,_carrot_context_enter '-sDEFAULT_LIBRARY_FUNCS_TO_INCLUDE=$stackSave,$stackRestore' \
  -sEXPORTED_RUNTIME_METHODS=ENV --pre-js /tmp/pre.js -sEXIT_RUNTIME=1 -sALLOW_MEMORY_GROWTH -o "$2"
