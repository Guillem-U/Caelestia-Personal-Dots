pcall(require, "monitors")
-- Configuraciones y atajos personalizados adicionales para Caelestia
-- NOTA: Atajos como terminal (SUPER+Return) se definen en hypr-vars.lua para evitar doble ejecución

-- 1. Fake Fullscreen (SUPER+F)
hl.bind("SUPER+F", hl.dsp.exec_cmd("hyprctl dispatch fullscreen 1"))

-- 2. Modo Juego Toggle (SUPER+G)
hl.bind("SUPER+G", hl.dsp.exec_cmd("caelestia shell gameMode toggle"))

-- 3. Alternar Desenfoque / Blur (SUPER+SHIFT+O)
hl.bind("SUPER+SHIFT+O", hl.dsp.exec_cmd("~/.config/hypr/scripts/ChangeBlur.sh"))

-- 4. Cambio de idioma de teclado global (SUPER+SPACE) y local (SUPER+SHIFT+SPACE)
hl.bind("SUPER+SPACE", hl.dsp.exec_cmd("~/.config/hypr/scripts/SwitchKeyboardLayout.sh"))
hl.bind("SUPER+SHIFT+SPACE", hl.dsp.exec_cmd("~/.config/hypr/scripts/Tak0-Per-Window-Switch.sh"))

-- 5. Dropdown Terminal (SUPER+SHIFT+Return)
hl.bind("SUPER+SHIFT+Return", hl.dsp.exec_cmd("~/.config/hypr/scripts/Dropterminal.sh kitty"))

-- 6. Ciclar al espacio de trabajo anterior rápidamente (SUPER+Tab)
-- hl.bind("SUPER+Tab", hl.dsp.exec_cmd("hyprctl dispatch workspace previous"))

-- 7. Selección y Efectos de Fondo de Pantalla
hl.bind("SUPER+W", hl.dsp.exec_cmd("~/.local/bin/waywallen"))
hl.bind("SUPER+SHIFT+W", hl.dsp.exec_cmd("~/.config/hypr/UserScripts/WallpaperEffects.sh"))
hl.bind("CTRL+ALT+W", hl.dsp.exec_cmd("~/.config/hypr/UserScripts/WallpaperRandom.sh"))

-- 8. Resolución de conflicto: Prioridad al Lanzador nativo de Caelestia en SUPER+D
-- TODO: Reasignar tecla para evitar conflicto con Caelestia
-- hl.bind("SUPER+D", hl.dsp.exec_cmd("discord"))

-- 9. Bluetooth Manager GUI (SUPER+ALT+B)
hl.bind("SUPER+ALT+B", hl.dsp.exec_cmd("blueman-manager"))

-- 10. Cheat Sheet / Key Hints (SUPER+H)
hl.bind("SUPER+H", hl.dsp.exec_cmd("~/.config/hypr/scripts/KeyHints.sh"))

-- 11. Desktop Overview / Dashboard (SUPER+A)
-- hl.bind("SUPER+A", hl.dsp.global("caelestia:dashboard"))

-- 12. Alternar layout simétrico (dwindle) / asimétrico (master)
hl.bind("SUPER+I", hl.dsp.exec_cmd("~/.config/hypr/scripts/ToggleLayout.sh"))
hl.bind("SUPER+SHIFT+I", hl.dsp.exec_cmd("hyprctl dispatch layoutmsg togglesplit"))
