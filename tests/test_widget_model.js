const assert = require("node:assert/strict")
const Model = require("../shell/Model.js")

assert.equal(Model.clampSensitivity(0), 0.5)
assert.equal(Model.clampSensitivity(4.13), 4.25)
assert.equal(Model.clampSensitivity(20), 6)
assert.equal(Model.sensitivityName(4), "Very fast")
assert.equal(Model.sensitivityName(9), "Lightning")
assert.equal(Model.sensitivityName(3), "Quick")
assert.equal(Model.sensitivityName(1), "Gentle")
assert.equal(Model.sensitivityName(0.5), "Featherlight")

assert.equal(Model.clampDeadZone(30.4, 0, 200), 30)
assert.equal(Model.clampDeadZone(500, 0, 200), 200)
assert.equal(Model.clampAcceleration(0.8, 0.1, 8), 0.8)
assert.equal(Model.clampAcceleration(9, 0.1, 8), 8)
assert.equal(Model.clampAcceleration(4, 0.1, 3), 3)
assert.equal(Model.clampAcceleration(0.01, 0.1, 8), 0.1)
assert.equal(Model.clampStartup("always-on"), "always-on")
assert.equal(Model.clampStartup("nonsense"), "last")
assert.equal(Model.clampThemeIcon(true), true)
assert.equal(Model.clampThemeIcon(false), false)
assert.equal(Model.clampThemeIcon("false"), false)
assert.equal(Model.clampThemeIcon(undefined), true)
assert.equal(Model.startupName("always-on"), "On")
assert.equal(Model.startupName("always-off"), "Off")
assert.equal(Model.startupName("last"), "Last session")
assert.equal(Model.accelerationName(0.5), "Flat")
assert.equal(Model.accelerationName(4), "Extreme")

assert.deepEqual(Model.parseStatus(JSON.stringify({
  available: true,
  enabled: true,
  middleModeEnabled: true,
  active: false,
  sensitivity: 5.25
})), {
  available: true,
  enabled: true,
  middleModeEnabled: true,
  active: false,
  sensitivity: 5.25
})

assert.deepEqual(Model.parseTuning(JSON.stringify({
  deadZone: 20,
  acceleration: 0.8,
  startup: "always-on",
  limits: {
    deadZone: [0, 200],
    acceleration: [0.1, 8],
    sensitivity: [0.1, 100]
  }
})), {
  deadZone: 20,
  acceleration: 0.8,
  startup: "always-on",
  themeIcon: true,
  deadZoneMin: 0,
  deadZoneMax: 200,
  accelerationMin: 0.1,
  accelerationMax: 8,
  sensitivityMin: 0.1,
  sensitivityMax: 100
})

assert.equal(Model.parseStatus("unknown request"), null)
assert.equal(Model.parseStatus('{"error":"not loaded"}'), null)
assert.equal(Model.parseTuning("unknown request"), null)
assert.equal(Model.parseTuning('{"deadZone":20}').startup, "last")
assert.equal(Model.parseTuning('{"deadZone":20}').themeIcon, true)
assert.equal(Model.parseTuning('{"deadZone":20,"themeIcon":false}').themeIcon, false)

console.log("Quattro widget model tests passed")
