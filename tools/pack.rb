#!/usr/bin/env ruby
# optcarrot as one Ruby file for Spinel, with the browser drivers:
#   ruby tools/pack.rb OPTCARROT_DIR > carrot.rb
# 1. optcarrot's own tools/pack-for-spinel.rb (branch experiment/spinel)
# 2. Driver.load picks the web drivers when the program runs as `carrot --web`
# 3. ruby/web_drivers.rb, and a bootstrap that knows the two modes
oc = ARGV[0] or abort "usage: pack.rb OPTCARROT_DIR"
src = IO.popen(["ruby", File.join(oc, "tools/pack-for-spinel.rb")], &:read)
abort "pack-for-spinel failed" unless $?.success?

old_load = <<RUBY
      video = Video.new(conf)
      audio = Audio.new(conf)
      input = Input.new(conf, video)
RUBY
new_load = <<RUBY
      video = $carrot_web ? WebVideo.new(conf) : Video.new(conf)
      audio = Audio.new(conf)
      input = $carrot_web ? WebInput.new(conf, video) : Input.new(conf, video)
RUBY
src.sub!(old_load) { new_load } or abort "Driver.load not found"

boot = src.index("# === bootstrap ===") or abort "bootstrap not found"
src = src[0, boot] + File.read(File.join(__dir__, "../ruby/web_drivers.rb")) + <<RUBY
# === bootstrap (optcarrot-web) ===
# `carrot --web`: play, frames forever, web drivers. Anything else: optcarrot's --benchmark.
def main
  rom = "/Lan_Master.nes"
  $carrot_web = ARGV.length > 0 && ARGV[0] == "--web"
  argv = $carrot_web ? [rom] : ["-b", rom]
  i = $carrot_web ? 1 : 0
  while i < ARGV.length; argv << ARGV[i]; i += 1; end
  Optcarrot::NES.new(argv).run
end
main
RUBY
print src
