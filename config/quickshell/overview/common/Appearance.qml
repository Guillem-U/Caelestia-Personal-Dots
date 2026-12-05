pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import "functions"

Singleton {
    id: root
    property QtObject m3colors
    property QtObject animation
    property QtObject animationCurves
    property QtObject colors
    property QtObject rounding
    property QtObject font
    property QtObject sizes

    m3colors: QtObject {
        property bool darkmode: true
        property color m3primary: "#8b4f3b"
        property color m3onPrimary: "#4c2700"
        property color m3primaryContainer: "#c28349"
        property color m3onPrimaryContainer: "#0d0400"
        property color m3secondary: "#e5bfa1"
        property color m3onSecondary: "#432b16"
        property color m3secondaryContainer: "#5c412a"
        property color m3onSecondaryContainer: "#d3ae90"
        property color m3background: "#fff8f6"
        property color m3onBackground: "#3e2f2b"
        property color m3surface: "#fff8f6"
        property color m3surfaceContainerLow: "#201a16"
        property color m3surfaceContainer: "#fee9e3"
        property color m3surfaceContainerHigh: "#2f2924"
        property color m3surfaceContainerHighest: "#f6ddd6"
        property color m3onSurface: "#3e2f2b"
        property color m3surfaceVariant: "#52443a"
        property color m3onSurfaceVariant: "#d6c3b5"
        property color m3inverseSurface: "#ece0d9"
        property color m3inverseOnSurface: "#362f2a"
        property color m3outline: "#8a7671"
        property color m3outlineVariant: "#52443a"
        property color m3shadow: "#000000"
    }

    colors: QtObject {
        property color colSubtext: m3colors.m3outline
        property color colLayer0: ColorUtils.applyAlpha(m3colors.m3background, 0.85)
        property color colOnLayer0: m3colors.m3onBackground
        property color colLayer0Border: ColorUtils.applyAlpha(m3colors.m3outline, 0.25)
        property color colLayer1: ColorUtils.applyAlpha(m3colors.m3surfaceContainer, 0.55)
        property color colOnLayer1: m3colors.m3onSurfaceVariant
        property color colOnLayer1Inactive: ColorUtils.mix(colOnLayer1, colLayer1, 0.45)
        property color colLayer1Hover: ColorUtils.applyAlpha(m3colors.m3primary, 0.18)
        property color colLayer1Active: ColorUtils.applyAlpha(m3colors.m3primary, 0.30)
        property color colLayer2: ColorUtils.applyAlpha(m3colors.m3surfaceContainerHighest, 0.70)
        property color colOnLayer2: m3colors.m3onSurface
        property color colLayer2Hover: ColorUtils.applyAlpha(m3colors.m3primary, 0.25)
        property color colLayer2Active: ColorUtils.applyAlpha(m3colors.m3primary, 0.40)
        property color colPrimary: m3colors.m3primary
        property color colPrimaryAlpha: ColorUtils.applyAlpha(m3colors.m3primary, 0.18)
        property color colPrimaryDim: ColorUtils.applyAlpha(m3colors.m3primary, 0.40)
        property color colLayer1Border: ColorUtils.applyAlpha(m3colors.m3outline, 0.18)
        property color colLayer1BorderHover: ColorUtils.applyAlpha(m3colors.m3primary, 0.45)
        property color colLayer2Border: ColorUtils.applyAlpha(m3colors.m3outline, 0.22)
        property color colLayer2BorderHover: ColorUtils.applyAlpha(m3colors.m3primary, 0.55)
        property color colOnPrimary: m3colors.m3onPrimary
        property color colSecondary: m3colors.m3secondary
        property color colSecondaryContainer: m3colors.m3secondaryContainer
        property color colOnSecondaryContainer: m3colors.m3onSecondaryContainer
        property color colTooltip: m3colors.m3inverseSurface
        property color colOnTooltip: m3colors.m3inverseOnSurface
        property color colShadow: ColorUtils.transparentize(m3colors.m3shadow, 0.7)
        property color colOutline: m3colors.m3outline
    }

    rounding: QtObject {
        property int unsharpen: 2
        property int verysmall: 8
        property int small: 12
        property int normal: 17
        property int large: 23
        property int full: 9999
        property int screenRounding: 16
        property int windowRounding: 10
    }

    font: QtObject {
        property QtObject family: QtObject {
            property string main: "Google Sans Flex, sans-serif"
            property string title: "Google Sans Flex, sans-serif"
            property string expressive: "Google Sans Flex, sans-serif"
        }
        property QtObject pixelSize: QtObject {
            property int smaller: 12
            property int small: 15
            property int normal: 16
            property int larger: 19
            property int huge: 22
        }
    }

    animationCurves: QtObject {
        readonly property list<real> expressiveDefaultSpatial: [0.38, 1.21, 0.22, 1.00, 1, 1]
        readonly property list<real> expressiveEffects: [0.34, 0.80, 0.34, 1.00, 1, 1]
        readonly property list<real> emphasizedDecel: [0.05, 0.7, 0.1, 1, 1, 1]
        readonly property real expressiveDefaultSpatialDuration: 500
        readonly property real expressiveEffectsDuration: 200
    }

    animation: QtObject {
        property QtObject elementMove: QtObject {
            property int duration: animationCurves.expressiveDefaultSpatialDuration
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.expressiveDefaultSpatial
            property Component numberAnimation: Component {
                NumberAnimation {
                    duration: root.animation.elementMove.duration
                    easing.type: root.animation.elementMove.type
                    easing.bezierCurve: root.animation.elementMove.bezierCurve
                }
            }
        }

        property QtObject elementMoveEnter: QtObject {
            property int duration: 400
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.emphasizedDecel
            property Component numberAnimation: Component {
                NumberAnimation {
                    duration: root.animation.elementMoveEnter.duration
                    easing.type: root.animation.elementMoveEnter.type
                    easing.bezierCurve: root.animation.elementMoveEnter.bezierCurve
                }
            }
        }

        property QtObject elementMoveFast: QtObject {
            property int duration: animationCurves.expressiveEffectsDuration
            property int type: Easing.BezierSpline
            property list<real> bezierCurve: animationCurves.expressiveEffects
            property Component numberAnimation: Component {
                NumberAnimation {
                    duration: root.animation.elementMoveFast.duration
                    easing.type: root.animation.elementMoveFast.type
                    easing.bezierCurve: root.animation.elementMoveFast.bezierCurve
                }
            }
        }
    }

    sizes: QtObject {
        property real elevationMargin: 10
    }
}
