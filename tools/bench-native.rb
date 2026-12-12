#!/usr/bin/env ruby
# optcarrot --benchmark (180 frames, fps of the last 10) on this machine, median of RUNS runs, interleaved:
#   Spinel native  optcarrot's own pack-for-spinel.rb output, compiled by Spinel, gcc -O2 (no web drivers)
#   CRuby 4.0      ruby -Ilib bin/optcarrot --benchmark          (interpreter)
#   YJIT           ruby --yjit -Ilib bin/optcarrot --benchmark
# Writes bench/native.json.
require "json"
require "time"
T = ENV["T"] || "/tmp/spinel-promo-optcarrot-web"
SP = ENV["SPINEL"] || "/root/workspace/rubyos/vendor/spinel"
OC = "#{T}/optcarrot"
ROM = "#{OC}/examples/Lan_Master.nes"
RUNS = (ENV["RUNS"] || 3).to_i
Dir.chdir(File.expand_path("..", __dir__))
system("ruby #{OC}/tools/pack-for-spinel.rb > #{T}/upstream-native.rb", exception: true)
system("#{SP}/spinel --int-overflow=wrap #{T}/upstream-native.rb -c --no-line-map -o #{T}/upstream-native.c > /dev/null", exception: true)
system("gcc -O2 -w -DSP_INT_OVERFLOW_MODE_WRAP -I#{SP}/lib #{T}/upstream-native.c #{SP}/lib/libspinel_rt.a -lm -lpthread -o #{T}/upstream-native", exception: true)
cmds = {
  "spinel" => [["#{T}/upstream-native"], {}],
  "cruby" => [["ruby", "-Ilib", "bin/optcarrot", "--benchmark", "examples/Lan_Master.nes"], { chdir: OC }],
  "yjit" => [["ruby", "--yjit", "-Ilib", "bin/optcarrot", "--benchmark", "examples/Lan_Master.nes"], { chdir: OC }],
}
res = Hash.new { |h, k| h[k] = [] }
RUNS.times do |i|
  cmds.each do |name, (cmd, opt)|
    out = IO.popen(cmd, **opt, &:read)
    fps = out[/fps: ([\d.]+)/, 1].to_f
    sum = out[/checksum: (\d+)/, 1].to_i
    abort "#{name}: checksum #{sum}" unless sum == 59662
    res[name] << fps
    warn format("run %d %-7s %8.1f fps  checksum %d  (load %s)", i + 1, name, fps, sum, File.read("/proc/loadavg").split[0])
  end
end
median = ->(a) { a.sort[a.size / 2] }
out = {
  date: Time.now.utc.iso8601, cpu: File.read("/proc/cpuinfo")[/model name\s*: (.*)/, 1], ruby: RUBY_DESCRIPTION,
  spinel: `git -C #{SP} rev-parse --short HEAD`.strip, runs: res, median: res.transform_values(&median),
}
require "time"
File.write("bench/native.json", JSON.pretty_generate(out) + "\n")
puts JSON.pretty_generate(out[:median])
