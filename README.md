![ Home ](screenshots/1.png)
![ Editing ](screenshots/2.png)
![ File Manager ](screenshots/3.png)
## Honourable Mentions

For the greetd rice credit goes to[ Darsh-A ](https://github.com/Darsh-A). Did cool work on greetd. 

## Installation

#### Standard Installation
```bash 
git clone https://github.com/somniasum/r3dstar
cd r3dstar
chmod +x install.sh && ./install.sh --all
```

#### Fedora Minimal Installation
```bash
git clone https://github.com/somniasum/r3dstar
cd r3dstar
chmod +x bootstrap.sh
```

## Steam Optimization
> [!NOTE]
> You can change the resolution to your needs
### Frame Limiter
This configuration will set a cap on gaming framerates to improve performance, sometimes it could look a bit choppy.

```txt
PROTON_USE_NTSYNC=1 gamemoderun gamescope -f --force-grab-cursor -w 960 -h 540 -W 1366 -H 768 -r 30 -- %command%
``` 

### No Frame Limiter
This one has no framerate cap. So gameplay could be smooth but still have some performance.

```txt
PROTON_USE_NTSYNC=1 gamemoderun gamescope -f --force-grab-cursor -w 960 -h 540 -W 1366 -H 768 -- %command%
``` 

## Keybinds 

Use `SUPER + /` to open up the keybind list.

### Apps and tools

| Keys                        | Action                                                |
|-----------------------------|-------------------------------------------------------|
| SUPER+/                     | keybind cheat sheet                                   |
| SUPER+Return                | terminal                                              |
| SUPER+w                     | browser                                               |
| SUPER+d                     | app launcher                                          |
| SUPER+SHIFT+d               | run any command from `$PATH`                          |
| SUPER+\`                    | scratchpad terminal (press again to hide)             |
| SUPER+c                     | scratchpad hex/endian REPL                            |
| SUPER+v                     | clipboard history                                     |
| SUPER+SHIFT+v               | wipe clipboard history                                |
| SUPER+CTRL+l                | lock screen                                           |
| SUPER+ESC                | power menu (lock, logout, suspend, reboot, shutdown)  |

### Screenshots

| Keys                        | Action                                                |
|-----------------------------|-------------------------------------------------------|
| PRINT / SUPER+s             | select an area (copied to clipboard and saved)        |
| SHIFT+PRINT / SUPER+SHIFT+s | full screen                                           |
| SUPER+Alt+PRINT             | screen record desktop                                 |
| SUPER+SHIFT+PRINT           | select screen record desktop                          |
| SUPER+PRINT                 | focused window                                        |
| SUPER+SHIFT+o               | OCR: select text on screen, it lands in the clipboard |


### Windows

| Keys                        | Action                                                |
|-----------------------------|-------------------------------------------------------|
| SUPER+q                     | close window                                          |
| SUPER+SHIFT+q               | quit Hyprland                                         |
| SUPER+J / K                 | focus next / previous                                 |
| SUPER+SHIFT+J / K           | move the window down / up the stack                   |
| SUPER+H / L                 | shrink / grow master area                             |
| SUPER+I / O                 | more / fewer windows in master                        |
| SUPER+SPACE                 | promote window to master                              |
| SUPER+SHIFT+SPACE           | toggle floating                                       |
| SUPER+p                     | pin a floating window to every workspace              |
| SUPER+m                     | monocle (maximize, keeps the bar)                     |
| SUPER+f                     | real fullscreen                                       |
| SUPER+1-9, SUPER+SHIFT+1-9  | go to / move window to workspace                      |
| SUPER+Tab                   | previous workspace                                    |
| SUPER+drag                  | left = move, right = resize                           |

### System

| Keys                        | Action                                                |
|-----------------------------|-------------------------------------------------------|
| SUPER+F10                   | game mode on / off                                    |
| SUPER+b                     | hide / show the bar                                   |
| SUPER+SHIFT+r               | reload the config                                     |
| SUPER+F1 / F2 / F3          | mute / volume down / volume up                        |
| SUPER+F4                    | mute microphone                                       |
| SUPER+F5 / F6 / F7          | previous / play-pause / next track                    |



