import QtQuick

// A damped spring that chases `target`. Unlike a NumberAnimation it keeps its
// velocity when the target changes mid-flight, so a resize that gets
// interrupted bends smoothly into the new one instead of restarting.
//
//   Spring { id: w; target: 200 }   ...   width: w.value
QtObject {
    id: root

    property real target: 0
    // Start at the target, but as a one-time assignment: a binding
    // (`value: target`) would make value jump along with every target change
    // and the spring would never move.
    property real value: 0
    property real velocity: 0
    Component.onCompleted: value = target

    property real stiffness: 320    // higher = faster
    property real damping: 0.78     // 1 = no overshoot, lower = bouncier

    readonly property bool settled:
        Math.abs(value - target) < 0.25 && Math.abs(velocity) < 2

    function snap() {
        value = target
        velocity = 0
    }

    property FrameAnimation _anim: FrameAnimation {
        running: !root.settled
        onTriggered: {
            // clamp dt so a dropped frame doesn't make the spring explode
            const dt = Math.min(frameTime, 1 / 30)
            const c = 2 * Math.sqrt(root.stiffness) * root.damping
            const accel = -root.stiffness * (root.value - root.target) - c * root.velocity
            root.velocity += accel * dt
            root.value += root.velocity * dt
            if (root.settled) root.snap()
        }
    }
}
