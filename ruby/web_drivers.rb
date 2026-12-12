# === web drivers (optcarrot-web) ===
# The browser's side of optcarrot: C functions in wasm/web.c, called directly (Spinel's ffi_func).
module CarrotWeb
  ffi_func :carrot_pixel,   %i[long long], :void  # (index, 0xRRGGBB) into the frame buffer
  ffi_func :carrot_present, [], :void              # show the frame; waits for the next display frame (JSPI)
  ffi_func :carrot_pad,     [], :long              # buttons held, bit n = Optcarrot::Pad constant n
end

module Optcarrot
  # Writes each frame into the page's canvas buffer, then lets the browser draw it.
  # Without --web it is the headless Video (always this class, so Spinel sees one video type).
  class WebVideo < Video
    def init
      super
      @web = $carrot_web == true
      @rgb = Array.new(@palette_rgb.length, 0)
      i = 0
      while i < @palette_rgb.length
        c = @palette_rgb[i]
        @rgb[i] = (c[0].to_i << 16) | (c[1].to_i << 8) | c[2].to_i
        i += 1
      end
    end

    def tick(output)
      return super(output) unless @web
      rgb = @rgb
      i = 0
      n = output.length
      while i < n
        CarrotWeb.carrot_pixel(i, rgb[output[i]])
        i += 1
      end
      CarrotWeb.carrot_present
      super(output)
    end
  end

  # Keyboard and gamepads, as one bitmask the page keeps up to date. Without --web: no input.
  class WebInput < Input
    def init
      @web = $carrot_web == true
      @held = 0
    end

    def tick(_frame, pads)
      return unless @web
      now = CarrotWeb.carrot_pad
      changed = now ^ @held
      b = 0
      while changed != 0 && b < 8
        if (changed >> b) & 1 == 1
          if (now >> b) & 1 == 1
            pads.keydown(0, b)
          else
            pads.keyup(0, b)
          end
        end
        b += 1
      end
      @held = now
    end
  end
end
