# Folder Creator

Creates your project folder structure in one go, inside whatever folder you're looking at.

**Download:** [FolderCreator_Setup.exe](https://github.com/Bin-Abdulla/FolderCreator-pro/releases/latest/download/FolderCreator_Setup.exe)

## Use it

- Open any folder in File Explorer and press **Ctrl + Shift + F**, or
- Right-click inside a folder and choose **Create project folders**
  (on Windows 11 it's under *Show more options*).

Default folders: `Assets`, `PSD + AI`, `Ae`, `Pr`, `Render`, `Music`, `Sfx`, `VO`.

## Change the shortcut or the folders

Open **Folder Creator** from the Start menu (or click its icon in the taskbar tray).
Change what you want and press **Save**. Settings are kept per user in
`%APPDATA%\FolderCreator\settings.ini`.

## How it's built

- `src/FolderCreator.ahk` — the whole app (AutoHotkey v2, compiled to one small exe, nothing else to install).
- `installer/FolderCreator.iss` — the Inno Setup installer.
- `.github/workflows/build.yml` — on every push: checks the script, compiles it, tests it on Windows, builds the installer, tests install/uninstall, then publishes a release.
