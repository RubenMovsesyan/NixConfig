// Battery % over the last hours (Power.history, from UPower): a line with
// a soft fill, green where it was charging, a dashed line at the charge
// limit, and "6 h ago … now" underneath.

import QtQuick
import QtQuick.Layouts
import qs
import qs.ui

ColumnLayout {
    id: graph
    spacing: 2

    Canvas {
        id: canvas
        Layout.fillWidth: true
        Layout.preferredHeight: 70

        readonly property var points: Power.history
        onPointsChanged: requestPaint()
        onWidthChanged: requestPaint()

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const w = width, h = height;
            const end = Date.now() / 1000, start = end - Power.historyHours * 3600;
            const x = t => (t - start) / (end - start) * w;
            const y = v => h - 2 - v / 100 * (h - 4);

            // background and 50% line
            ctx.fillStyle = String(Theme.surface);
            ctx.globalAlpha = 0.5;
            ctx.fillRect(0, 0, w, h);
            ctx.globalAlpha = 0.4;
            ctx.strokeStyle = String(Theme.foreground);
            ctx.lineWidth = 1;
            ctx.beginPath(); ctx.moveTo(0, y(50)); ctx.lineTo(w, y(50)); ctx.stroke();

            // charge limit, dashed
            if (Power.limitSupported && Power.savedLimit < 100) {
                ctx.setLineDash([4, 4]);
                ctx.beginPath(); ctx.moveTo(0, y(Power.savedLimit)); ctx.lineTo(w, y(Power.savedLimit)); ctx.stroke();
                ctx.setLineDash([]);
            }
            ctx.globalAlpha = 1;

            const pts = points.filter(p => p.t >= start);
            if (pts.length < 2) return;

            // fill under the line
            ctx.beginPath();
            ctx.moveTo(x(pts[0].t), h);
            for (const p of pts) ctx.lineTo(x(p.t), y(p.v));
            ctx.lineTo(x(pts[pts.length - 1].t), h);
            ctx.closePath();
            ctx.fillStyle = String(Theme.accent);
            ctx.globalAlpha = 0.15;
            ctx.fill();
            ctx.globalAlpha = 1;

            // the line, one segment at a time (green while charging)
            ctx.lineWidth = 2;
            for (let i = 1; i < pts.length; i++) {
                ctx.strokeStyle = String(pts[i].charging ? Theme.green : Theme.accent);
                ctx.beginPath();
                ctx.moveTo(x(pts[i - 1].t), y(pts[i - 1].v));
                ctx.lineTo(x(pts[i].t), y(pts[i].v));
                ctx.stroke();
            }
        }

        Label {
            anchors.centerIn: parent
            visible: canvas.points.length < 2
            text: "No history yet"
            opacity: 0.6
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Label { text: Power.historyHours + " h ago"; opacity: 0.5; font.pixelSize: Theme.fontSize - 2 }
        Item { Layout.fillWidth: true }
        Label { text: "now"; opacity: 0.5; font.pixelSize: Theme.fontSize - 2 }
    }
}
