#!/usr/bin/env ruby
# bench/native.json + bench/wasm32.json -> web/results.json (the page's chart and table)
require "json"
Dir.chdir(File.expand_path("..", __dir__))
n = JSON.parse(File.read("bench/native.json"))
w = JSON.parse(File.read("bench/wasm32.json"))
rows = [
  { label: "Spinel, native x86-64", kind: "spinel", fps: n["median"]["spinel"], detail: "Spinel #{n["spinel"]}, gcc -O2" },
  { label: "Spinel, wasm in Chromium", kind: "spinel", fps: w["bench_median"], detail: "this page's carrot.wasm (wasm32), headless Chromium #{w["chromium"]}" },
  { label: "CRuby 4.0 + YJIT", kind: "cruby", fps: n["median"]["yjit"], detail: "ruby --yjit, #{n["ruby"][/ruby \S+/]}" },
  { label: "CRuby 4.0", kind: "cruby", fps: n["median"]["cruby"], detail: "ruby, interpreter" },
]
method = "optcarrot --benchmark: 180 frames of Lan Master, fps over the last 10, video checksum 59662 in every run. " \
  "Median of 3 runs on one machine (#{n["cpu"]}), #{n["date"][0, 10]}. Playing with the limit off (turbo), " \
  "the page itself runs #{w["turbo_median"].round} fps over 600 frames while drawing and reading input."
File.write("web/results.json", JSON.pretty_generate(rows: rows, method: method, turbo_fps: w["turbo_median"]) + "\n")
puts method
