import QtQuick
import QtQuick.Controls as Controls
import qs.lcars
import qs.services

Item {
    id: root

    readonly property int bodyWidth: Theme.px(400)
    readonly property int bodyHeight: Theme.px(476)
    readonly property int sideRailWidth: Theme.columnWidth
    readonly property int bottomRailHeight: Theme.railThickness
    readonly property int elbowWidth: Theme.columnWidth + Theme.elbowArm
    readonly property int elbowHeight: Theme.frameEdgeHeight - 2
    readonly property int elbowX: width - elbowWidth
    readonly property int elbowY: height - elbowHeight
    readonly property int railGapToElbow: Theme.px(8)

    implicitWidth: bodyWidth + sideRailWidth
    implicitHeight: bodyHeight + bottomRailHeight
    width: implicitWidth
    height: implicitHeight

    property int monthOffset: 0
    readonly property date today: Time.now
    readonly property date viewedMonth: new Date(today.getFullYear(), today.getMonth() + monthOffset, 1)
    readonly property var calendarLocale: Qt.locale()
    readonly property string monthName: calendarLocale.toString(viewedMonth, "MMMM").toUpperCase()
    readonly property int year: viewedMonth.getFullYear()
    readonly property bool leapYear: isLeapYear(today.getFullYear())
    readonly property int yearLength: leapYear ? 366 : 365
    readonly property int yearDay: dayOfYear(today)
    readonly property int daysRemaining: yearLength - yearDay
    readonly property real yearProgress: yearDay / yearLength
    readonly property var isoWeek: isoWeekInfo(today)
    readonly property string weekRange: isoWeekRange(today)

    readonly property int firstRailSegmentHeight: Theme.px(132)
    readonly property int secondRailSegmentY: firstRailSegmentHeight + Theme.gap
    readonly property int secondRailSegmentHeight: Theme.px(132)
    readonly property int thirdRailSegmentY: secondRailSegmentY + secondRailSegmentHeight + Theme.gap
    readonly property int thirdRailSegmentHeight:
        Math.max(0, elbowY - railGapToElbow - thirdRailSegmentY)
    readonly property int bottomRailEnd: elbowX - railGapToElbow
    readonly property int bottomSegmentWidth:
        Math.floor((bottomRailEnd - Theme.gap * 2) / 3)
    readonly property int finalBottomSegmentWidth:
        bottomRailEnd - bottomSegmentWidth * 2 - Theme.gap * 2

    function isLeapYear(value: int): bool {
        return value % 4 === 0 && (value % 100 !== 0 || value % 400 === 0)
    }

    function dayOfYear(value: date): int {
        const current = Date.UTC(value.getFullYear(), value.getMonth(), value.getDate())
        const start = Date.UTC(value.getFullYear(), 0, 1)
        return Math.floor((current - start) / 86400000) + 1
    }

    function isoWeekInfo(value: date): var {
        const thursday = new Date(Date.UTC(value.getFullYear(), value.getMonth(), value.getDate()))
        const weekday = (thursday.getUTCDay() + 6) % 7
        thursday.setUTCDate(thursday.getUTCDate() - weekday + 3)

        const weekYear = thursday.getUTCFullYear()
        const firstThursday = new Date(Date.UTC(weekYear, 0, 4))
        const firstWeekday = (firstThursday.getUTCDay() + 6) % 7
        firstThursday.setUTCDate(firstThursday.getUTCDate() - firstWeekday + 3)
        return {
            week: Math.floor((thursday.getTime() - firstThursday.getTime()) / 604800000) + 1,
            year: weekYear
        }
    }

    function isoWeekRange(value: date): string {
        const start = new Date(value.getFullYear(), value.getMonth(), value.getDate())
        start.setDate(start.getDate() - ((start.getDay() + 6) % 7))
        const end = new Date(start.getFullYear(), start.getMonth(), start.getDate() + 6)
        const startMonth = calendarLocale.toString(start, "MMM").toUpperCase()
        const endMonth = calendarLocale.toString(end, "MMM").toUpperCase()
        if (startMonth === endMonth)
            return startMonth + " " + start.getDate() + " - " + end.getDate()
        return startMonth + " " + start.getDate() + " - " + endMonth + " " + end.getDate()
    }

    Rectangle {
        width: root.bodyWidth
        height: root.bodyHeight
        color: Theme.black
        border.width: Theme.borderWidth
        border.color: Theme.slate900
    }

    Label {
        x: Theme.px(20)
        y: Theme.px(20)
        width: root.bodyWidth - Theme.px(40)
        height: Theme.px(20)
        text: "CALENDAR"
        color: Theme.blue
        size: Theme.fontItem
    }
    Label {
        x: Theme.px(20)
        y: Theme.px(38)
        width: root.bodyWidth - Theme.px(40)
        height: Theme.px(16)
        text: "03-" + Qt.formatDate(root.today, "MMdd")
        color: Theme.slate700
        size: Theme.fontMicro
        horizontalAlignment: Text.AlignRight
    }
    Hairline {
        x: Theme.px(20)
        y: Theme.px(47)
        width: root.bodyWidth - Theme.px(40)
        height: Theme.borderWidth
        color: Theme.hairline
    }

    Label {
        x: Theme.px(20)
        y: Theme.px(60)
        width: Theme.px(240)
        height: Theme.px(34)
        text: root.monthName
        color: Theme.coral
        size: Theme.fontHeadline
    }
    Label {
        x: Theme.px(20)
        y: Theme.px(91)
        width: Theme.px(220)
        height: Theme.px(18)
        text: root.year + " · LOCAL TIME"
        color: Theme.blue
        size: Theme.fontLabel
    }
    Button {
        x: root.bodyWidth - Theme.px(130)
        y: Theme.px(62)
        width: Theme.px(42)
        height: Theme.px(28)
        label: ""
        normalColor: Theme.black
        outlineColor: Theme.slate700
        onClicked: root.monthOffset--
        Label {
            anchors.centerIn: parent
            text: "<"
            color: Theme.slate300
            size: Theme.fontValue
            horizontalAlignment: Text.AlignHCenter
        }
    }
    Button {
        x: root.bodyWidth - Theme.px(74)
        y: Theme.px(62)
        width: Theme.px(42)
        height: Theme.px(28)
        label: ""
        active: false
        normalColor: Theme.slate500
        outlineColor: Theme.slate500
        onClicked: root.monthOffset++
        Label {
            anchors.centerIn: parent
            text: ">"
            color: Theme.black
            size: Theme.fontValue
            horizontalAlignment: Text.AlignHCenter
        }
    }
    Button {
        x: root.bodyWidth - Theme.px(130)
        y: Theme.px(92)
        width: Theme.px(42)
        height: Theme.px(22)
        label: "YR-"
        labelSize: Theme.fontMicro
        normalColor: Theme.black
        outlineColor: Theme.slate700
        normalTextColor: Theme.slate300
        onClicked: root.monthOffset -= 12
    }
    Button {
        x: root.bodyWidth - Theme.px(74)
        y: Theme.px(92)
        width: Theme.px(42)
        height: Theme.px(22)
        label: "YR+"
        labelSize: Theme.fontMicro
        active: true
        activeColor: Theme.slate500
        outlineColor: Theme.slate500
        onClicked: root.monthOffset += 12
    }
    Hairline {
        x: Theme.px(20)
        y: Theme.px(118)
        width: root.bodyWidth - Theme.px(40)
        height: Theme.borderWidth
        color: Theme.hairline
    }

    Controls.DayOfWeekRow {
        x: Theme.px(22)
        y: Theme.px(132)
        width: Theme.px(334)
        height: Theme.px(24)
        locale: root.calendarLocale
        background: Item {}
        delegate: Label {
            required property string shortName
            text: shortName.slice(0, 2).toUpperCase()
            color: Theme.blue
            size: Theme.fontLabel
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    Controls.MonthGrid {
        id: monthGrid
        x: Theme.px(22)
        y: Theme.px(154)
        width: Theme.px(334)
        height: Theme.px(248)
        month: root.viewedMonth.getMonth()
        year: root.viewedMonth.getFullYear()
        locale: root.calendarLocale
        clip: true
        background: Item {}
        delegate: Rectangle {
            id: dayCell
            required property var model
            readonly property bool weekend:
                model.date.getDay() === 0 || model.date.getDay() === 6
            color: model.today ? Theme.blue : "transparent"
            border.width: Theme.borderWidth
            border.color: Theme.slate900

            Label {
                anchors.fill: parent
                text: monthGrid.locale.toString(model.date, "d")
                color: model.today ? Theme.black
                     : model.month === monthGrid.month
                       ? (dayCell.weekend ? Theme.coral : Theme.slate300)
                       : Theme.slate700
                size: Theme.fontBody
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    Hairline {
        x: Theme.px(20)
        y: Theme.px(418)
        width: Theme.px(360)
        height: Theme.borderWidth
        color: Theme.hairline
    }
    Rectangle {
        x: Theme.px(20)
        y: Theme.px(435)
        width: Theme.px(10)
        height: Theme.px(10)
        color: Theme.blue
    }
    Label {
        x: Theme.px(38)
        y: Theme.px(425)
        width: Theme.px(342)
        height: Theme.px(28)
        text: "TODAY · " + calendarLocale.toString(today, "dddd, MMMM d").toUpperCase()
        color: Theme.slate300
        size: Theme.fontLabel
    }

    Rectangle {
        x: root.bodyWidth
        y: 0
        width: root.sideRailWidth
        height: root.firstRailSegmentHeight
        color: Theme.slate100
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: Theme.px(12)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(20)
        text: "ISO WEEK"
        color: Theme.black
        size: Theme.fontLabel
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: Theme.px(36)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(32)
        text: String(root.isoWeek.week).padStart(2, "0")
        color: Theme.black
        size: Theme.fontHeadline
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: Theme.px(73)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(20)
        text: root.weekRange
        color: Theme.black
        size: Theme.fontLabel
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: Theme.px(101)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(16)
        text: "ISO WEEK YEAR " + root.isoWeek.year
        color: Theme.slate700
        size: Theme.fontMicro
    }

    Rectangle {
        x: root.bodyWidth
        y: root.secondRailSegmentY
        width: root.sideRailWidth
        height: root.secondRailSegmentHeight
        color: Theme.slate700
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: root.secondRailSegmentY + Theme.px(16)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(20)
        text: "YEAR TYPE"
        color: Theme.blue
        size: Theme.fontLabel
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: root.secondRailSegmentY + Theme.px(39)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(28)
        text: root.leapYear ? "LEAP YEAR" : "COMMON YEAR"
        color: Theme.slate100
        size: Theme.fontItem
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: root.secondRailSegmentY + Theme.px(65)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(22)
        text: root.yearLength + " DAYS"
        color: Theme.coral
        size: Theme.fontBody
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: root.secondRailSegmentY + Theme.px(88)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(18)
        text: root.leapYear ? "LEAP DAY INCLUDED" : "NOT A LEAP YEAR"
        color: Theme.slate300
        size: Theme.fontMicro
    }

    Rectangle {
        x: root.bodyWidth
        y: root.thirdRailSegmentY
        width: root.sideRailWidth
        height: root.thirdRailSegmentHeight
        color: Theme.slate300
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: root.thirdRailSegmentY + Theme.px(12)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(20)
        text: "YEAR PROGRESS"
        color: Theme.black
        size: Theme.fontLabel
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: root.thirdRailSegmentY + Theme.px(36)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(28)
        text: root.yearDay + " / " + root.yearLength
        color: Theme.black
        size: Theme.fontValue
    }
    Rectangle {
        id: progressTrack
        x: root.bodyWidth + Theme.px(16)
        y: root.thirdRailSegmentY + Theme.px(72)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(8)
        radius: height / 2
        color: Theme.slate700
    }
    Rectangle {
        x: progressTrack.x
        y: progressTrack.y
        width: Math.round(progressTrack.width * root.yearProgress)
        height: progressTrack.height
        radius: height / 2
        color: Theme.blue
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: root.thirdRailSegmentY + Theme.px(87)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(20)
        text: Math.round(root.yearProgress * 100) + "% COMPLETE"
        color: Theme.black
        size: Theme.fontLabel
    }
    Label {
        x: root.bodyWidth + Theme.px(16)
        y: root.thirdRailSegmentY + Theme.px(110)
        width: root.sideRailWidth - Theme.px(32)
        height: Theme.px(20)
        text: root.daysRemaining + " DAYS LEFT"
        color: Theme.black
        size: Theme.fontLabel
    }

    Rectangle {
        x: 0
        y: root.bodyHeight
        width: root.bottomSegmentWidth
        height: root.bottomRailHeight
        color: Theme.slate100
    }
    Rectangle {
        x: root.bottomSegmentWidth + Theme.gap
        y: root.bodyHeight
        width: root.bottomSegmentWidth
        height: root.bottomRailHeight
        color: Theme.slate700
    }
    Rectangle {
        x: root.bottomSegmentWidth * 2 + Theme.gap * 2
        y: root.bodyHeight
        width: root.finalBottomSegmentWidth
        height: root.bottomRailHeight
        color: Theme.slate300
    }

    Elbow {
        x: root.elbowX
        y: root.elbowY
        width: root.elbowWidth
        height: root.elbowHeight
        corner: "bottomRight"
        columnWidth: Theme.columnWidth
        armThickness: Theme.railThickness
        outerRadius: Theme.elbowOuterRadius
        innerRadius: Theme.elbowInnerRadius
        color: Theme.slate500
    }
}
