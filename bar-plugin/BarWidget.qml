import QtQuick
import Quickshell.Io
import qs.Commons as Commons
import qs.Ui

// Omarchy bar widget for Omapkg: polls installed sources (Omarchy,
// Pacman, AUR, Flatpak) via `omapkg summary --json`, lights up with
// an accent indicator when updates are waiting, and opens or focuses
// the desktop app on click.
BarWidget {
  id: root
  moduleName: "marciobbj.omapkg"

  property int updateCount: 0
  property int securityAlertCount: 0
  property string securitySeverity: ""
  readonly property bool hasPendingItems: root.securityAlertCount > 0 || root.updateCount > 0
  readonly property bool urgentSecurityAlert: root.securityAlertCount > 0 && (root.securitySeverity === "critical" || root.securitySeverity === "high")
  readonly property color indicatorColor: root.urgentSecurityAlert ? Commons.Color.urgent : Commons.Color.accent
  property bool checking: false
  readonly property string helperPath: decodeURIComponent(String(Qt.resolvedUrl("omapkg-bar-helper")).replace(/^file:\/\//, ""))

  function refresh() {
    if (checkProc.running) return
    root.checking = true
    checkProc.running = true
  }

  function applySummary(raw) {
    try {
      const parsed = JSON.parse(String(raw || "").trim())
      const count = Number(parsed && parsed.updatesCount)
      root.updateCount = isFinite(count) && count > 0 ? Math.floor(count) : 0
      const secCount = Number(parsed && parsed.securityAlertsCount)
      root.securityAlertCount = isFinite(secCount) && secCount > 0 ? Math.floor(secCount) : 0
      root.securitySeverity = parsed && parsed.highestSecuritySeverity ? String(parsed.highestSecuritySeverity) : ""
    } catch (e) {
      // Keep the previous counts on transient network or parse failures.
    }
  }

  function openApp() {
    Commons.Util.execArgv([root.helperPath, "open"])
  }

  function localizedTooltip() {
    const lang = String(Commons.I18n.language || "en")
    const n = root.updateCount
    const s = root.securityAlertCount
    if (lang.indexOf("pt") === 0) {
      if (root.checking && n === 0 && s === 0) return "Omapkg — Verificando…"
      const partsPt = []
      if (s > 0) partsPt.push(s + (s === 1 ? " alerta de segurança" : " alertas de segurança"))
      if (n > 0) partsPt.push(n + (n === 1 ? " atualização disponível" : " atualizações disponíveis"))
      return partsPt.length > 0 ? "Omapkg — " + partsPt.join(" · ") : "Omapkg — Tudo atualizado"
    }
    if (lang.indexOf("es") === 0) {
      if (root.checking && n === 0 && s === 0) return "Omapkg — Buscando…"
      const partsEs = []
      if (s > 0) partsEs.push(s + (s === 1 ? " alerta de seguridad" : " alertas de seguridad"))
      if (n > 0) partsEs.push(n + (n === 1 ? " actualización disponible" : " actualizaciones disponibles"))
      return partsEs.length > 0 ? "Omapkg — " + partsEs.join(" · ") : "Omapkg — Todo actualizado"
    }
    if (lang === "da") {
      if (root.checking && n === 0 && s === 0) return "Omapkg — Tjekker…"
      const partsDa = []
      if (s > 0) partsDa.push(s + (s === 1 ? " sikkerhedsadvarsel" : " sikkerhedsadvarsler"))
      if (n > 0) partsDa.push(n + (n === 1 ? " opdatering tilgængelig" : " opdateringer tilgængelige"))
      return partsDa.length > 0 ? "Omapkg — " + partsDa.join(" · ") : "Omapkg — Alt er opdateret"
    }
    if (lang === "de") {
      if (root.checking && n === 0 && s === 0) return "Omapkg — Prüfe…"
      const partsDe = []
      if (s > 0) partsDe.push(s + (s === 1 ? " Sicherheitswarnung" : " Sicherheitswarnungen"))
      if (n > 0) partsDe.push(n + (n === 1 ? " Update verfügbar" : " Updates verfügbar"))
      return partsDe.length > 0 ? "Omapkg — " + partsDe.join(" · ") : "Omapkg — Alles ist aktuell"
    }
    if (lang === "fr") {
      if (root.checking && n === 0 && s === 0) return "Omapkg — Vérification…"
      const partsFr = []
      if (s > 0) partsFr.push(s + (s === 1 ? " alerte de sécurité" : " alertes de sécurité"))
      if (n > 0) partsFr.push(n + (n === 1 ? " mise à jour disponible" : " mises à jour disponibles"))
      return partsFr.length > 0 ? "Omapkg — " + partsFr.join(" · ") : "Omapkg — Tout est à jour"
    }
    if (root.checking && n === 0 && s === 0) return "Omapkg — Checking…"
    const partsEn = []
    if (s > 0) partsEn.push(s + (s === 1 ? " security alert" : " security alerts"))
    if (n > 0) partsEn.push(n + (n === 1 ? " update available" : " updates available"))
    return partsEn.length > 0 ? "Omapkg — " + partsEn.join(" · ") : "Omapkg — Everything is up to date"
  }

  implicitWidth: root.vertical ? root.barSize : button.implicitWidth
  implicitHeight: root.vertical ? button.implicitHeight : root.barSize

  Commons.ShellIpc {
    target: "marciobbj.omapkg"

    function refresh(): void {
      root.broadcast("refresh")
    }
  }

  Process {
    id: checkProc
    command: [root.helperPath, "summary"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applySummary(text)
    }
    onExited: {
      root.checking = false
    }
  }

  Timer {
    interval: 1800000
    running: true
    repeat: true
    triggeredOnStart: true
    onTriggered: root.refresh()
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    // Nerd Font package-up icon when updates or security alerts exist, package box when clean.
    text: root.hasPendingItems ? "\udb81\udeb0" : "\udb80\udfd7"
    slotSize: Commons.Style.bar.statusSlot
    active: root.hasPendingItems
    activeColor: root.indicatorColor
    useActiveColor: true
    pressFeedbackButtons: Qt.LeftButton
    tooltipText: root.localizedTooltip()
    onPressed: function(b) {
      if (b === Qt.LeftButton) root.openApp()
    }
  }

  Rectangle {
    id: updateBadge
    enabled: false
    visible: root.hasPendingItems
    z: button.z + 1
    anchors.right: button.right
    anchors.rightMargin: root.vertical
      ? Math.max(Commons.Style.space(2), Math.round((root.barSize - button.canvasSize) / 2))
      : Commons.Style.space(3)
    anchors.top: button.top
    anchors.topMargin: root.vertical
      ? Commons.Style.space(2)
      : Math.max(Commons.Style.space(2), Math.round((root.barSize - button.canvasSize) / 2))
    width: Commons.Style.space(6)
    height: width
    radius: width / 2
    color: root.indicatorColor
  }
}
