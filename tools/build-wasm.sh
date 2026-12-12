#!/bin/sh
# Inside emscripten/emsdk (tools/emrun.sh): /t/carrot.c -> /t/site/carrot.{js,wasm}
set -e
SP=/sp; B=/t
EMFLAGS="-sSUPPORT_LONGJMP=wasm -sMEMORY64=1"
INC="-I$SP/lib -I$SP/lib/regexp -I$SP/lib/regexp/shim"
OPT="-O2 -ffp-contract=off -w $EMFLAGS"
[ -f $B/rt64/rt.a ] || SPINEL=$SP B=$B/rt64 MEM=64 /p/tools/build-rt.sh
mkdir -p $B/obj $B/site
sed "s/PTR(/BigInt(/" /p/wasm/pre.js > $B/obj/pre.js
emcc $OPT -DSP_INT_OVERFLOW_MODE_WRAP $INC -c $B/carrot.c -o $B/obj/carrot.o
emcc $OPT -c /p/wasm/web.c -o $B/obj/web.o
emcc $OPT -c /p/wasm/fiber_jspi.c -o $B/obj/fiber_jspi.o
emcc -O2 $EMFLAGS $B/obj/carrot.o $B/obj/web.o $B/obj/fiber_jspi.o $B/rt64/rt.a -lm \
  --embed-file /t/optcarrot/examples/Lan_Master.nes@/Lan_Master.nes \
  -sJSPI -sJSPI_EXPORTS=carrot_context_enter -sEXPORTED_FUNCTIONS=_main,_carrot_context_enter \
  '-sDEFAULT_LIBRARY_FUNCS_TO_INCLUDE=$stackSave,$stackRestore' -sEXPORTED_RUNTIME_METHODS=ENV,HEAPU8 \
  --pre-js $B/obj/pre.js -sMODULARIZE -sEXPORT_NAME=createCarrot -sENVIRONMENT=web -sEXIT_RUNTIME=1 \
  -sSTACK_SIZE=4MB -sALLOW_MEMORY_GROWTH -sMAXIMUM_MEMORY=2GB -o $B/site/carrot.js
ls -l $B/site/carrot.js $B/site/carrot.wasm
