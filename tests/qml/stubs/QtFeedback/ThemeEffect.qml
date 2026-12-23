import QtQuick 2.15
// Stand-in for QtFeedback's ThemeEffect: play() records the effect in
// FeedbackLog.played, for tests.
QtObject {
    enum Effect { Undefined, Press, Release, PressWeak, ReleaseWeak, PressStrong, ReleaseStrong }
    property int effect
    function play() { FeedbackLog.played = FeedbackLog.played.concat([effect]) }
}
