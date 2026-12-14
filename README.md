# Handy STT - permanent setup for Windows

Makes the Handy speech-to-text app reliable on every boot: exactly one main instance, English only,
the model stays loaded, reliable paste, and a guard that self-tests and repairs itself.

## One-line install

Open PowerShell and run:

```powershell
irm https://raw.githubusercontent.com/Michaelunkai/handy-setup/main/install.ps1 | iex
```

## What it does

- installs Handy if it is missing, and the whisper-large-v3-turbo Q8_0 model if it is missing
- locks the settings: selected model whisper-large-v3-turbo-Q8_0, model_unload_timeout=never,
  reliable_paste=true, paste_method=ctrl_v, spoken_languages=[en], selected_language=en, app_language=en-US
- disables the self-updater so the working version is never replaced
- installs a guard that runs every 15 minutes and at every logon: it enforces one main instance,
  repairs settings, runs a real hotkey self-test (presses the chord twice) and restarts Handy if it fails

## Requirements

- Windows 10/11, PowerShell 5.1+, Handy 0.10.x, a working microphone
- Optional: move app, settings and models to another drive with scripts/handy-move-to-f.ps1
  (edit the target path at the top of that file first)

## Verify

- open %LOCALAPPDATA%\handy-guard.log - the last line should read OK with hotkey=True
- press the hotkey, speak, press it again: the text is pasted into the focused window

## Notes

- The hotkey chord used by the self-test is set by $ChordKeys at the top of scripts/handy-guard.ps1 (default ctrl+alt+win).
- Backups of the settings file are written next to it as settings_store.json.bak-<timestamp>.