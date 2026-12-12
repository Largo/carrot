set -e
P=Number; [ "$1" = 64 ] && P=BigInt; sed "s/PTR(/$P(/" /p/wasm/pre.js > /t/pre$1.js
SP=/sp; B=/t; MEM=$1
EMFLAGS="-sSUPPORT_LONGJMP=wasm"; [ "$MEM" = 64 ] && EMFLAGS="$EMFLAGS -sMEMORY64=1"
INC="-I$SP/lib -I$SP/lib/regexp -I$SP/lib/regexp/shim"
emcc -O2 -ffp-contract=off -w $EMFLAGS -DSP_INT_OVERFLOW_MODE_WRAP $INC $B/oc0.c /p/wasm/fiber_jspi.c $B/rt$MEM/rt.a -lm \
  --embed-file /t/optcarrot/examples/Lan_Master.nes@/tmp/judge/optcarrot/examples/Lan_Master.nes \
  -sJSPI -sJSPI_EXPORTS=carrot_context_enter -sEXPORTED_FUNCTIONS=_main,_carrot_context_enter \
  '-sDEFAULT_LIBRARY_FUNCS_TO_INCLUDE=$stackSave,$stackRestore' -sEXPORTED_RUNTIME_METHODS=ENV \
  --pre-js /t/pre$MEM.js -sEXIT_RUNTIME=1 -sSTACK_SIZE=4MB -sALLOW_MEMORY_GROWTH -sMAXIMUM_MEMORY=2GB -o $B/t$MEM/oc.js
