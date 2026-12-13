#pragma once

#include <cmath>
#include <sstream>
#include <string>

namespace Autoscroll {

    inline constexpr double MINIMUM_CONTROL_SENSITIVITY  = 0.1;
    inline constexpr double MAXIMUM_CONTROL_SENSITIVITY  = 100.0;
    inline constexpr double MINIMUM_CONTROL_DEAD_ZONE    = 0.0;
    inline constexpr double MAXIMUM_CONTROL_DEAD_ZONE    = 200.0;
    inline constexpr double MINIMUM_CONTROL_ACCELERATION = 0.1;
    inline constexpr double MAXIMUM_CONTROL_ACCELERATION = 8.0;

    enum class ControlAction {
        Status,
        Toggle,
        Enable,
        Disable,
        SetSensitivity,
        SetDeadZone,
        SetAcceleration,
        Invalid,
    };

    struct ControlRequest {
        ControlAction action       = ControlAction::Status;
        double        sensitivity  = 0.0;
        double        deadZone     = 0.0;
        double        acceleration = 0.0;
        std::string   error;
    };

    namespace Detail {
        [[nodiscard]] inline bool parseDecimal(const std::string& text, double& result) {
            try {
                size_t parsed = 0;
                const double value = std::stod(text, &parsed);
                if (parsed != text.size() || !std::isfinite(value))
                    return false;
                result = value;
                return true;
            } catch (...) {
                return false;
            }
        }

        [[nodiscard]] inline ControlRequest setNumber(const std::string& action, std::istringstream& stream,
                                                      const double minimum, const double maximum,
                                                      const std::string& rangeError) {
            std::string value;
            std::string extra;
            if (!(stream >> value) || (stream >> extra))
                return {.action = ControlAction::Invalid, .error = action + " requires exactly one number"};

            double number = 0.0;
            if (!parseDecimal(value, number) || number < minimum || number > maximum)
                return {.action = ControlAction::Invalid, .error = rangeError};

            if (action == "sensitivity")
                return {.action = ControlAction::SetSensitivity, .sensitivity = number, .error = {}};
            if (action == "dead-zone")
                return {.action = ControlAction::SetDeadZone, .deadZone = number, .error = {}};
            return {.action = ControlAction::SetAcceleration, .acceleration = number, .error = {}};
        }
    } // namespace Detail

    [[nodiscard]] inline ControlRequest parseControlRequest(const std::string& request) {
        std::istringstream stream(request);
        std::string        command;
        std::string        action;
        std::string        extra;

        stream >> command;
        if (command != "hypr-autoscroll")
            return {.action = ControlAction::Invalid, .error = "invalid command"};

        if (!(stream >> action) || action == "status") {
            if (stream >> extra)
                return {.action = ControlAction::Invalid, .error = "status does not accept arguments"};
            return {};
        }

        if (action == "toggle" || action == "on" || action == "off") {
            if (stream >> extra)
                return {.action = ControlAction::Invalid, .error = action + " does not accept arguments"};

            if (action == "toggle")
                return {.action = ControlAction::Toggle, .error = {}};
            if (action == "on")
                return {.action = ControlAction::Enable, .error = {}};
            return {.action = ControlAction::Disable, .error = {}};
        }

        if (action == "sensitivity")
            return Detail::setNumber(action, stream, MINIMUM_CONTROL_SENSITIVITY, MAXIMUM_CONTROL_SENSITIVITY,
                                     "sensitivity must be between 0.1 and 100");

        if (action == "dead-zone")
            return Detail::setNumber(action, stream, MINIMUM_CONTROL_DEAD_ZONE, MAXIMUM_CONTROL_DEAD_ZONE,
                                     "dead-zone must be between 0 and 200");

        if (action == "acceleration")
            return Detail::setNumber(action, stream, MINIMUM_CONTROL_ACCELERATION, MAXIMUM_CONTROL_ACCELERATION,
                                     "acceleration must be between 0.1 and 8");

        return {.action = ControlAction::Invalid,
                .error =
                    "expected one of: status, toggle, on, off, sensitivity <value>, dead-zone <value>, "
                    "acceleration <value>"};
    }

} // namespace Autoscroll
