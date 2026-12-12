// A Fiber's first run happens on a stack of its own that JSPI can suspend (wasm/fiber_jspi.c).
// PTR is BigInt with -sMEMORY64=1 (the build substitutes it), else Number.
Module.preRun = (Module.preRun || []).concat([(module) => {
  module.ENV.SPINEL_FIBER_STACK = '256k';
  module.enterContext = (entry) => module._carrot_context_enter(PTR(entry));
}]);
