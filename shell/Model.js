function clampNumber(value, minimum, maximum, fallback, decimals) {
  var number = Number(value)
  if (!isFinite(number)) number = fallback
  number = Math.max(minimum, Math.min(maximum, number))
  var scale = Math.pow(10, decimals || 0)
  return Math.round(number * scale) / scale
}

// Sensitivity snaps to 0.25 steps, matching the wheel and arrow-key step. The
// widget stops at 6x; the engine still accepts higher values set elsewhere.
function clampSensitivity(value) {
  var number = Number(value)
  if (!isFinite(number)) return 4
  return Math.max(0.5, Math.min(6, Math.round(number * 4) / 4))
}

function clampDeadZone(value, minimum, maximum) {
  minimum = isFinite(minimum) ? Number(minimum) : 0
  maximum = isFinite(maximum) ? Number(maximum) : 200
  return clampNumber(value, minimum, maximum, 12, 0)
}

function clampAcceleration(value, minimum, maximum) {
  minimum = isFinite(minimum) ? Number(minimum) : 0.5
  maximum = isFinite(maximum) ? Number(maximum) : 3
  return clampNumber(value, minimum, maximum, 1.075, 2)
}

function clampStartup(value) {
  return value === "always-on" || value === "always-off" || value === "last" ? value : "last"
}

function clampThemeIcon(value) {
  return value !== false && value !== "false" && value !== 0 && value !== "0"
}

function sensitivityName(value) {
  var sensitivity = clampSensitivity(value)
  if (sensitivity >= 5.25) return "Lightning"
  if (sensitivity >= 4) return "Very fast"
  if (sensitivity >= 2.75) return "Quick"
  if (sensitivity >= 1.5) return "Balanced"
  if (sensitivity >= 0.75) return "Gentle"
  return "Featherlight"
}

function accelerationName(value) {
  var acceleration = clampAcceleration(value)
  if (acceleration < 0.7) return "Flat"
  if (acceleration < 1.3) return "Natural"
  if (acceleration < 2.2) return "Steep"
  return "Extreme"
}

function startupName(value) {
  var startup = clampStartup(value)
  if (startup === "always-on") return "On"
  if (startup === "always-off") return "Off"
  return "Last session"
}

function numberOr(value, fallback) {
  var number = Number(value)
  return isFinite(number) ? number : fallback
}

function rangeFrom(value, fallbackMinimum, fallbackMaximum) {
  var minimum = fallbackMinimum
  var maximum = fallbackMaximum
  if (Array.isArray(value) && value.length === 2) {
    minimum = numberOr(value[0], fallbackMinimum)
    maximum = numberOr(value[1], fallbackMaximum)
  }
  if (maximum <= minimum) {
    minimum = fallbackMinimum
    maximum = fallbackMaximum
  }
  return [minimum, maximum]
}

function parseStatus(raw) {
  try {
    var status = JSON.parse(String(raw || ""))
    if (!status || status.error || status.available !== true) return null
    return {
      available: true,
      enabled: status.enabled === true,
      middleModeEnabled: status.middleModeEnabled === true,
      active: status.active === true,
      sensitivity: clampSensitivity(status.sensitivity)
    }
  } catch (error) {
    return null
  }
}

function parseTuning(raw) {
  try {
    var tuning = JSON.parse(String(raw || ""))
    if (!tuning || typeof tuning !== "object") return null

    var limits = tuning.limits && typeof tuning.limits === "object" ? tuning.limits : {}
    var deadZoneRange = rangeFrom(limits.deadZone, 0, 200)
    var accelerationRange = rangeFrom(limits.acceleration, 0.5, 3)
    var sensitivityRange = rangeFrom(limits.sensitivity, 0.5, 10)

    return {
      deadZone: clampDeadZone(tuning.deadZone, deadZoneRange[0], deadZoneRange[1]),
      acceleration: clampAcceleration(tuning.acceleration, accelerationRange[0], accelerationRange[1]),
      startup: clampStartup(tuning.startup),
      themeIcon: clampThemeIcon(tuning.themeIcon),
      deadZoneMin: deadZoneRange[0],
      deadZoneMax: deadZoneRange[1],
      accelerationMin: accelerationRange[0],
      accelerationMax: accelerationRange[1],
      sensitivityMin: sensitivityRange[0],
      sensitivityMax: sensitivityRange[1]
    }
  } catch (error) {
    return null
  }
}

if (typeof module !== "undefined") {
  module.exports = {
    clampSensitivity: clampSensitivity,
    clampDeadZone: clampDeadZone,
    clampAcceleration: clampAcceleration,
    clampStartup: clampStartup,
    clampThemeIcon: clampThemeIcon,
    sensitivityName: sensitivityName,
    accelerationName: accelerationName,
    startupName: startupName,
    parseStatus: parseStatus,
    parseTuning: parseTuning
  }
}
