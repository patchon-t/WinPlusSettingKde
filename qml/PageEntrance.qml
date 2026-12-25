import QtQuick
import "."

// Win11 entrance for a page's content (the title never moves):
//   "nav"  slide up from Theme.entranceOffset + fade
//   "push" slide in a little from the right + fade; "pop" from the left
// `content` fades, `shift` (a Translate on it) moves. Starts after `delay` ms,
// once the old page is gone.
Item {
    id: root
    property Item content
    property Translate shift
    visible: false

    function play(motion, delay) {
        anim.stop()
        const nav = motion === "nav"
        xAnim.from = motion === "push" ? Theme.drillOffset : motion === "pop" ? -Theme.drillOffset : 0
        yAnim.from = nav ? Theme.entranceOffset : 0
        fade.duration = nav ? Theme.durNormal : Theme.durFast
        content.opacity = 0
        shift.x = xAnim.from
        shift.y = yAnim.from
        wait.duration = delay
        anim.start()
    }

    SequentialAnimation {
        id: anim
        PauseAnimation { id: wait }
        ParallelAnimation {
            NumberAnimation { id: fade; target: root.content; property: "opacity"; from: 0; to: 1
                easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.decelerate }
            NumberAnimation { id: xAnim; target: root.shift; property: "x"; to: 0; duration: Theme.durPage
                easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.decelerate }
            NumberAnimation { id: yAnim; target: root.shift; property: "y"; to: 0; duration: Theme.durPage
                easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.decelerate }
        }
    }
}
