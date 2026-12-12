/* The page's side of the web drivers (ruby/web_drivers.rb).
 *
 * Ruby writes each frame pixel by pixel into `frame` (RGBA), then calls
 * carrot_present. That hands the frame to the page and, when it is time,
 * waits for the browser: an EM_ASYNC_JS call suspends the whole wasm stack
 * with JSPI, so optcarrot's main loop stays a plain loop.
 *
 *   limited (default): wait for the next display frame whose time has come
 *                      to keep 60 frames a second
 *   turbo:             run on, and yield only about every 16 ms of work, so
 *                      the page can draw, read keys and update the meter
 */
#include <emscripten.h>
#include <stdint.h>

static uint8_t frame[256 * 240 * 4];

void carrot_pixel(long index, long rgb) {
  uint8_t *p = frame + ((uint32_t)index << 2);
  p[0] = (uint8_t)(rgb >> 16);
  p[1] = (uint8_t)(rgb >> 8);
  p[2] = (uint8_t)rgb;
  p[3] = 255;
}

/* 1 when the page wants a turn now; counts the frame either way */
EM_JS(int, page_frame_done, (void *pixels), {
  return Module.carrotFrame(Number(pixels));
});

EM_ASYNC_JS(void, page_wait, (void), {
  await Module.carrotWait();
});

void carrot_present(void) {
  if (page_frame_done(frame)) page_wait();
}

EM_JS(int, page_pad, (void), {
  return Module.carrotPad ? Module.carrotPad() : 0;
});

long carrot_pad(void) { return page_pad(); }
