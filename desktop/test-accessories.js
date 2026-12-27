// Evaluate after the plugin's unmodified Model.js, in the same JS context.
function check(ok, message) {
  if (!ok) throw new Error(message)
}

for (const input of [undefined, null, 1, {}, "", " ", "unknown", "constructor"]) {
  check(iconFor(input) === "󰐻", "missing or invalid icon falls back to the radio tower")
}
for (const name of ["radio", "board", "sliders", "spectrum", "plug"]) {
  check(iconFor(name) === icons[name] && Array.from(icons[name]).length === 1, "icon preset " + name)
}
check(iconFor("plug") === "", "the original plug is still available")
check(iconFor("󰋋") === "󰋋", "a custom supplementary-plane glyph survives")

const empty = read('{"power":{"usb":false,"gps":null},"rtc":null}')
const live = read('{"power":{"usb":true,"gps":false,"lora":true,"sdr":false},"rtc":"rtc0"}')
check(read("bad JSON") === null && read("{}") === null, "reject missing status")
check(empty.available === 1 && empty.count === 0, "do not count unavailable outputs")
check(live.count === 2 && live.rtc === "rtc0", "decode the complete snapshot")
check(!request(empty, "gps") && !request(live, "unknown"), "no unknown writes")
check(!request(read('{"power":{"usb":"false"}}'), "usb"), "never coerce a string")
check(request(live, "gps").join(" ") === "on gps", "explicit on")
check(request(live, "lora").join(" ") === "off lora", "explicit off")
check(request(live, "usb")[0] === "confirm", "USB power-off needs confirmation")
check(request(live, "usb", true).join(" ") === "off usb", "confirmed USB off")
check(!request(empty, "usb", true), "a stale confirmation cannot turn USB on")

const pending = []
enqueue(pending, request(live, "gps"))
enqueue(pending, request(live, "lora"))
enqueue(pending, request(live, "gps"))
check(pending.length === 2, "coalesce only requests for the same output")
check(nextWrite(pending, live).join(" ") === "on gps", "preserve the first switch")
enqueue(pending, request(live, "sdr"))
check(nextWrite(pending, live).join(" ") === "off lora", "drain in order")
check(nextWrite(pending, live).join(" ") === "on sdr", "accept clicks during writes")
check(!nextWrite(pending, live), "drain each request once")

enqueue(pending, request(live, "usb", true))
enqueue(pending, request(live, "gps"))
enqueue(pending, request(live, "lora"))
const changed = read('{"power":{"usb":false,"gps":null,"lora":true}}')
check(nextWrite(pending, changed).join(" ") === "off lora", "skip satisfied and missing switches")
check(!nextWrite(pending, live), "discard stale requests")
