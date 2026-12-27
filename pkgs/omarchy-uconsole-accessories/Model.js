// The CLI owns the hardware. Treat missing or invalid data as unavailable,
// never as permission to switch an output on.
var outputs = ["usb", "gps", "lora", "sdr"]

// Store preset names, independent of the translated labels in the picker.
var icons = { radio: "󰐻", board: "󰚗", sliders: "", spectrum: "󱑽", plug: "" }

function iconFor(value) {
  if (typeof value === "string") {
    if (Object.keys(icons).includes(value)) return icons[value]
    // Nerd Font glyphs can span two UTF-16 code units.
    if (Array.from(value).length === 1 && !/[\s\x00-\x1f\x7f]/.test(value)) return value
  }
  return icons.radio
}

function read(text) {
  let reply
  try { reply = JSON.parse(text) } catch (_) { return null }
  if (!reply || !reply.power || typeof reply.power !== "object") return null
  const state = { count: 0, available: 0, rtc: null, power: {} }
  for (const name of outputs) {
    const value = reply.power[name]
    state.power[name] = typeof value === "boolean" ? value : null
    if (typeof value === "boolean") state.available++
    if (value === true) state.count++
  }
  if (typeof reply.rtc === "string" && /^rtc[0-9]+$/.test(reply.rtc)) state.rtc = reply.rtc
  return state
}

function request(state, name, confirmed) {
  if (!state || outputs.indexOf(name) < 0) return null
  const current = state.power[name]
  if (typeof current !== "boolean") return null
  if (confirmed) return name === "usb" && current ? ["off", "usb"] : null
  if (name === "usb" && current) return ["confirm"]
  return [current ? "off" : "on", name]
}

// Keep at most one explicit target per switch, in the order first clicked.
function enqueue(queue, action) {
  const index = queue.findIndex(item => item[1] === action[1])
  if (index < 0) queue.push(action)
  else queue[index] = action
}

function nextWrite(queue, state) {
  while (queue.length) {
    const action = queue.shift()
    const current = state.power[action[1]]
    if (typeof current === "boolean" && current !== (action[0] === "on")) return action
  }
  return null
}
