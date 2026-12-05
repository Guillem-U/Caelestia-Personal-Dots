#!/usr/bin/env python3
import signal
import subprocess
import gi

gi.require_version("Gtk", "3.0")
gi.require_version("AyatanaAppIndicator3", "0.1")
from gi.repository import AyatanaAppIndicator3, Gtk


def toggle_pavucontrol(_widget=None) -> None:
    res = subprocess.run(["pgrep", "-x", "pavucontrol"], capture_output=True)
    if res.returncode == 0:
        subprocess.run(["pkill", "-x", "pavucontrol"], check=False)
    else:
        subprocess.Popen(["pavucontrol"], start_new_session=True)


def main() -> int:
    signal.signal(signal.SIGINT, signal.SIG_DFL)
    signal.signal(signal.SIGTERM, signal.SIG_DFL)

    indicator = AyatanaAppIndicator3.Indicator.new(
        "pavucontrol-tray",
        "multimedia-volume-control",
        AyatanaAppIndicator3.IndicatorCategory.APPLICATION_STATUS,
    )
    indicator.set_status(AyatanaAppIndicator3.IndicatorStatus.ACTIVE)
    indicator.set_title("Control de Volumen (Pavucontrol)")

    menu = Gtk.Menu()

    item_open = Gtk.MenuItem(label="Abrir / Cerrar Pavucontrol")
    item_open.connect("activate", toggle_pavucontrol)
    menu.append(item_open)

    menu.append(Gtk.SeparatorMenuItem())

    item_quit = Gtk.MenuItem(label="Quitar icono")
    item_quit.connect("activate", lambda *_: Gtk.main_quit())
    menu.append(item_quit)

    menu.show_all()
    indicator.set_menu(menu)
    indicator.set_secondary_activate_target(item_open)

    Gtk.main()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
