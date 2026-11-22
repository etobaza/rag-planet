--!strict

local RateLimit = require("../src/shared/Utils/RateLimit")

local limit = RateLimit.new(2, 3600)

assert(limit:Allow("a"), "first request is allowed")
assert(limit:Allow("a"), "second request is allowed")
assert(not limit:Allow("a"), "request over the limit is rejected")
assert(limit:Allow("b"), "keys are limited separately")

limit:Remove("a")
assert(limit:Allow("a"), "a removed key starts with a full bucket")

assert(not pcall(RateLimit.new, 0, 1), "count below one is rejected")
assert(not pcall(RateLimit.new, 1, 0), "non-positive window is rejected")
