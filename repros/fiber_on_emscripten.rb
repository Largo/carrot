# Spinel's runtime refuses Fibers on Emscripten: SP_FIBER_STACK_MAP is defined
# as MAP_FAILED there (lib/sp_fiber.c), so Fiber.new raises
#   FiberError: failed to allocate fiber stack
# and <ucontext.h> swapcontext has no wasm implementation anyway.
# optcarrot's PPU runs in a Fiber, so this blocks it on wasm out of the box.
# Workaround (from RubyOS): sed the define to mmap, and link wasm/fiber_jspi.c,
# which implements makecontext/swapcontext with JSPI (-sJSPI).
f = Fiber.new { Fiber.yield 1; 2 }
puts f.resume
puts f.resume
