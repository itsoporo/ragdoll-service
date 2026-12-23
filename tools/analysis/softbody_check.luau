-- Headless stability check for the SoftBody integrator (pure-math core, no Studio).
-- Run from the repo root: tools/analysis/bin/luau.exe tools/analysis/softbody_check.luau
local SoftBody = require("../../src/client/SoftBody")
local t0 = os.clock()
SoftBody.selfTest()
print(string.format("SoftBody.selfTest ok (%.2f s)", os.clock() - t0))
