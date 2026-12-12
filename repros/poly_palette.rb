# Performance gap (Spinel ed262c0): optcarrot's palette is built with
# flat_map + `[(x * f).floor, 0xff].min`; the components come out untyped, so an
# Array filled from `(c[0] << 16) | (c[1] << 8) | c[2]` is a PolyArray and every
# use in the per-pixel loop goes through sp_PolyArray_get_m / sp_poly_add.
#   spinel poly_palette.rb -c -o x.c; grep -n "iv_rgb;" x.c      ->  sp_PolyArray * iv_rgb;
# With c[0].to_i etc. it is an sp_IntArray. All values are Integers in CRuby.
# Seen in optcarrot-web together with a second effect that this file does NOT
# reproduce in isolation: in the packed optcarrot, with @video able to be a
# Video or a WebVideo, WebVideo#tick received the IntArray as a boxed sp_RbVal
# (sp_poly_arr_get_hash per pixel). Making WebVideo the only video class fixed
# it. Both together had halved the native fps of the web build.
class Base
  def initialize(web)
    @palette_rgb = [[1.0, 0.8, 0.8], [0.8, 1.0, 0.7]].flat_map do |rf, gf, bf|
      [0x666666, 0x002a88].map do |rgb|
        r = [((rgb >> 16 & 0xff) * rf).floor, 0xff].min
        g = [((rgb >> 8 & 0xff) * gf).floor, 0xff].min
        b = [((rgb >> 0 & 0xff) * bf).floor, 0xff].min
        [r, g, b]
      end
    end
    init
  end

  def init
  end

  def tick(_output)
    0
  end
end

class Sub < Base
  def init
    @rgb = []
    i = 0
    while i < @palette_rgb.length
      c = @palette_rgb[i]
      @rgb << ((c[0] << 16) | (c[1] << 8) | c[2])
      i += 1
    end
  end

  def tick(output)
    s = 0
    i = 0
    n = output.length
    while i < n
      s += @rgb[output[i]]
      i += 1
    end
    s + super(output)
  end
end

video = ARGV.length > 0 ? Sub.new(true) : Base.new(false)
video = Sub.new(true) if ARGV.length > 1
pixels = Array.new(61440, 3)
t = 0
n = 0
while n < 100
  t += video.tick(pixels)
  n += 1
end
puts t
