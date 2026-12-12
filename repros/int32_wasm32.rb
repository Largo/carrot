# Spinel on wasm32: Integer is intptr_t, so 32 bits. A literal that does not fit
# wraps silently, at compile time and with no warning (default --int-overflow=raise).
# Native x86-64 (and CRuby):  4294967295 / true / 1099511627776
# wasm32 (emcc, ed262c0):     -1 / false / RangeError "integer overflow in **"
# (the ** overflow is caught at run time; the literal is not)
x = 0xffffffff
puts x
puts x > 0
puts 2 ** 40
