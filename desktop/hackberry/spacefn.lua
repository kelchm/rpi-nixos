
-- The Q20 firmware emits two extra keys when Space is held. Do not
-- repurpose those keys on a USB keyboard plugged into the handheld.
local q20 = { inclusive = true, list = { "zitaotech-hackberrypiq20" } }
o.bind("code:191", "Previous workspace", hl.dsp.focus({ workspace = "r-1" }), { device = q20 })
o.bind("code:192", "Next workspace", hl.dsp.focus({ workspace = "r+1" }), { device = q20 })
