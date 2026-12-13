import QtQuick
import QtQuick.Effects

// Phosphor text-shadow: assign as `layer.effect: Glow {}` with layer.enabled.
MultiEffect {
    property color tint: Theme.green
    shadowEnabled: true
    shadowColor: tint
    shadowBlur: 0.6
    shadowOpacity: 0.9
    shadowHorizontalOffset: 0
    shadowVerticalOffset: 0
    blurMax: 12
    autoPaddingEnabled: true
}
