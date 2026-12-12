#!/bin/sh
# Inside emscripten/emsdk (tools/emrun.sh): /t/carrot.c -> /t/site/carrot.{js,wasm}
set -e
SP=/sp; B=/t; MEM=${MEM:-64}; C=${C:-$B/carrot.c}; OUT=${OUT:-$B/site}
EMFLAGS="-sSUPPORT_LONGJMP=wasm"; PTR=Number
[ "$MEM" = 64 ] && EMFLAGS="$EMFLAGS -sMEMORY64=1" && PTR=BigInt
INC="-I$SP/lib -I$SP/lib/regexp -I$SP/lib/regexp/shim"
OPT="${COPT:--O2} -ffp-contract=off -w $EMFLAGS"
[ -f $B/rt$MEM/rt.a ] || SPINEL=$SP B=$B/rt$MEM MEM=$MEM /p/tools/build-rt.sh
O=$B/obj$MEM; mkdir -p $O $OUT
sed "s/PTR(/$PTR(/" /p/wasm/pre.js > $O/pre.js
emcc $OPT -DSP_INT_OVERFLOW_MODE_WRAP $INC -c $C -o $O/carrot.o
emcc $OPT -c /p/wasm/web.c -o $O/web.o
emcc $OPT -c /p/wasm/fiber_jspi.c -o $O/fiber_jspi.o
emcc -O2 $EMFLAGS $O/carrot.o $O/web.o $O/fiber_jspi.o $B/rt$MEM/rt.a -lm \
  --embed-file /t/optcarrot/examples/Lan_Master.nes@/Lan_Master.nes \
  -sJSPI -sJSPI_EXPORTS=carrot_context_enter -sEXPORTED_FUNCTIONS=_main,_carrot_context_enter \
  '-sDEFAULT_LIBRARY_FUNCS_TO_INCLUDE=$stackSave,$stackRestore' -sEXPORTED_RUNTIME_METHODS=ENV,HEAPU8 \
  --pre-js $O/pre.js -sMODULARIZE -sEXPORT_NAME=createCarrot -sENVIRONMENT=web -sEXIT_RUNTIME=1 \
  -sSTACK_SIZE=4MB -sALLOW_MEMORY_GROWTH -sMAXIMUM_MEMORY=2GB -o $OUT/carrot.js
ls -l $OUT/carrot.js $OUT/carrot.wasm
