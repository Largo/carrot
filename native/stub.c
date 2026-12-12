/* The web drivers' C functions, for the native build (which never selects them). */
void carrot_pixel(long index, long rgb) { (void)index; (void)rgb; }
void carrot_present(void) {}
long carrot_pad(void) { return 0; }
