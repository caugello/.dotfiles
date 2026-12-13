import QtQuick

// Translucent HUD panel: 1px dark-green border + phosphor corner brackets.
Rectangle {
    id: frame
    property color accent: Theme.green
    property int arm: Theme.bracket

    color: Theme.hudBg
    border.color: Theme.border
    border.width: 1

    component Arm: Rectangle { color: frame.accent; z: 10 }

    // top-left
    Arm { x: -1; y: -1; width: frame.arm; height: 2 }
    Arm { x: -1; y: -1; width: 2; height: frame.arm }
    // top-right
    Arm { x: frame.width - frame.arm + 1; y: -1; width: frame.arm; height: 2 }
    Arm { x: frame.width - 1; y: -1; width: 2; height: frame.arm }
    // bottom-left
    Arm { x: -1; y: frame.height - 1; width: frame.arm; height: 2 }
    Arm { x: -1; y: frame.height - frame.arm + 1; width: 2; height: frame.arm }
    // bottom-right
    Arm { x: frame.width - frame.arm + 1; y: frame.height - 1; width: frame.arm; height: 2 }
    Arm { x: frame.width - 1; y: frame.height - frame.arm + 1; width: 2; height: frame.arm }
}
