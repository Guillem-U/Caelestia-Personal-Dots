-- Anulaciones de variables para adaptar atajos de Caelestia a Keybindsold.conf
return {
    touchpadScrollFactor = 1.0,
    fileExplorer = "dolphin",
    editor = "antigravity",
    -- Aplicación de terminal y atajos
    terminal = "kitty",
    kbTerminal = "SUPER+Return",
    
    -- Navegador web (SUPER+B)
    browser = 'xdg-open "https://"',
    kbBrowser = "SUPER+B",
    
    -- Explorador de archivos (SUPER+E)
    kbFileExplorer = "SUPER+E",
    
    -- Modo ventana flotante (ALT+Space)
    kbToggleWindowFloating = "ALT+Space",
    
    -- Pantalla completa estándar (SUPER+SHIFT+F)
    kbWindowFullscreen = "SUPER+SHIFT+F",
    
    -- Cerrar ventana activa (SUPER+Q)
    kbCloseWindow = "SUPER+Q",
    kbCloseAllOfType = "SUPER+CTRL+Q",
    kbKillProcess = "SUPER+SHIFT+Q",
    
    -- Agrupar ventanas (SUPER+SHIFT+G)
    kbToggleGroup = "SUPER+SHIFT+G",
    
    -- Bloquear pantalla (SUPER+J y CTRL+ALT+L)
    kbLock = { "SUPER + J", "CTRL+ALT+L" },
    
    -- Bloquear e hibernar (SUPER+SHIFT+J)
    sleepGestureCmd = "hyprctl dispatch global caelestia:lock; caelestia shell lock lock; systemctl hibernate || systemctl suspend-then-hibernate",
    kbSleep = { "SUPER + SHIFT + J", "SUPER + SHIFT + L" },
    
    -- Menú de apagado / Sesión (CTRL+ALT+P y CTRL+ALT+Delete)
    kbSession = { "CTRL + ALT + P", "CTRL + ALT + Delete" },
    
    -- Portapapeles nativo de Caelestia (SUPER+V)
    kbClipboard = "SUPER+V",
    
    -- Captura de pantalla (SUPER+SHIFT+S)
    kbScreenshotFreeze = "SUPER+SHIFT+S",
    
    -- Lanzador de aplicaciones Caelestia en SUPER+D y SUPER sola
    kbLauncher = "SUPER+D",
    
    -- Reasignar la workspace de comunicación (Discord) para evitar conflicto con SUPER+D
    -- TODO: Reasignar tecla para evitar conflicto con Caelestia
    kbCommunicationWs = "SUPER+ALT+D",

    -- Special Workspace (Cajón / Scratchpad)
    kbMoveWinToWsSpecial = "SUPER + SHIFT + Up",
    kbMoveWinFromWsSpecial = "SUPER + SHIFT + Down",

    -- Ciclar espacios de trabajo (SUPER+Tab siguiente / SUPER+SHIFT+Tab anterior)
    kbNextWs = { "CTRL + SUPER + Right", "SUPER + Page_Down", "SUPER + mouse_down" },
    kbCycleWsNext = "SUPER + Tab",
    kbCycleWsPrev = { "SUPER + SHIFT + Tab", "SUPER + SHIFT + ISO_Left_Tab", "SUPER + ISO_Left_Tab" },
    kbPrevWs = { "CTRL + SUPER + Left", "SUPER + Page_Up", "SUPER + mouse_up" },
    kbSettings = "SUPER + ALT + W",
    kbWindowCycleNext = "ALT + TAB",
    kbWindowCyclePrev = { "SHIFT + ALT + TAB", "SHIFT + ALT + ISO_Left_Tab", "ALT + ISO_Left_Tab" },
}
