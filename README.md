# ThinkPad X230 桌面設定備份

ThinkPad X230（Arch Linux）的桌面設定：Hyprland 0.57（Lua 設定）+ Dux Shell（dms）+ Claude 做的各種修改。
**這個倉庫是公開的。** 任何人都看得到，不要放進密碼、金鑰或私人資料。

## 裡面有什麼

| 位置 | 內容 |
|---|---|
| `home/` | 家目錄裡的設定，路徑和實際位置一樣（`home/.config/hypr` 就是 `~/.config/hypr`） |
| `system/` | 為這套桌面加的系統檔案（`/etc`、`/usr/local`），還原時會放回去 |
| `reference/` | 安裝系統時改的設定（開機、核心、套件來源），**只供參考，不會自動還原** |
| `packages/` | 安裝的套件清單：`pacman.txt`（官方）、`aur.txt`（AUR）、`flatpak.txt`（Flatpak App） |
| `dconf.ini` | GTK 主題、圖示、深色模式 |
| `files.txt` | 要備份哪些檔案的清單，想多備份或少備份什麼就改這裡 |
| `sync.sh` | 把筆電目前的設定複製進這個資料夾 |
| `restore.sh` | 把這裡的設定放回筆電 |

主要的設定：

- `home/.config/hypr/hyprland.lua`：Hyprland 主設定，Claude 加的部分在 `USER_ADDITIONS` 區塊（最小化、標題列按鈕、三段電源模式的外觀等）
- `home/.config/dms/`：Dux Shell 的設定、外掛（ControlIsland、ImeIndicator、BackgroundApps）
- `home/.local/bin/`：Claude 寫的小工具，每個檔案開頭都有說明
  - `dms-ui-patch`：Dux Shell 介面的 20 項修改（Dock 點擊最小化、GPU 使用率小工具、設定裡的藍牙頁和多螢幕模式等）
  - `claude-power-saver`：三段電源模式（效能、平衡、節能）
  - `claude-focus-mode`：F11 專注模式
  - `mpris-control-bridge`：讓 QQ 音樂可以用媒體按鍵控制
  - `claude-background-apps`：右上角「⌄」小島（BackgroundApps 外掛，像 Windows 的 ^）用的偵測程式：找出視窗都關了但還在執行的 App（例如 QQ 音樂），箭頭上的小圓點代表有這種 App；小窗可以重新打開或結束它（2026-12-17，取代原本的系統匣小島）
  - `claude-display-mode`：多螢幕模式，在「設定 → 螢幕」最上面的「Multiple displays」卡片切換：Extend（延伸，每個螢幕各自一個桌面）或 Mirror（同步，其他螢幕顯示和筆電一樣的畫面，之後插上的螢幕也會同步）。選擇存在 `~/.local/state/claude-display-mode`（沒有備份，預設延伸），同步由 `hyprland.lua` 的 `apply_display_mode` 完成（2026-12-17）
- 新的外接螢幕預設沒有桌面小工具，接過的螢幕保留原本的（`dms-ui-patch` 第 20 項，2026-12-28）。每個螢幕的開關在「設定 → Desktop widgets → Widgets on each display」，存在 `~/.local/state/claude-widget-displays.json`（沒有備份，因為小工具位置也沒有備份）
- `system/usr/local/bin/claude-gpu-usage` + `system/etc/systemd/system/claude-gpu-usage.service`：桌面小工具的 GPU 使用率

## 改了設定之後，更新備份

在筆電的終端機（kitty）執行：

```sh
cd ~/x230-dotfiles
./sync.sh
git status
git add -A
git commit -m "這次改了什麼"
git push
```

`git status` 會列出跟上次備份比起來改了哪些檔案；`git diff` 可以看到改了哪幾行。

## 檢查和還原

```sh
./restore.sh            # 只檢查：列出筆電上和備份不一樣的檔案，不會改任何東西
./restore.sh --apply    # 把備份的設定放回筆電（系統檔案會用 sudo）
```

改壞了想回到以前某一版：

```sh
git log --oneline       # 找到想要的版本編號，例如 1a2b3c4
git checkout 1a2b3c4
./restore.sh --apply
git switch main         # 回到最新版
```

還原後重新啟動 Dux Shell（`systemctl --user restart dms`）或登出再登入，才會看到全部改變。

## 重灌系統後完整還原

1. 安裝 Arch Linux（使用者名稱用 `ianchen1101`，很多設定寫了這個路徑），參考 `reference/` 裡的開機和核心設定。
2. 安裝 git 和 GitHub CLI，登入後下載這個倉庫：
   ```sh
   sudo pacman -S git github-cli
   gh auth login
   gh repo clone x230-dotfiles ~/x230-dotfiles
   ```
3. 安裝套件，再放回設定：
   ```sh
   cd ~/x230-dotfiles
   ./restore.sh --packages
   ./restore.sh --apply
   ```
4. 需要手動做的事：
   - **AUR 套件**（`packages/aur.txt`）：`broadcom-bt-firmware`（藍牙韌體）。
   - **標題列按鈕外掛（hyprbars）**：要針對 Hyprland 版本自己編譯，步驟在 `home/src/README-claude.txt`。先下載原始碼：`git clone https://github.com/hyprwm/hyprland-plugins ~/src/hyprland-plugins`。
   - **Parsec 的硬體解碼**：要從系統複製 i965 驅動到 Parsec，步驟在 `home/.var/app/com.parsecgaming.parsec/i965/README.txt`。
   - **字型**：標楷體和 Times New Roman 是微軟的字型，沒有放在這裡。從 Windows 電腦的 `C:\Windows\Fonts` 複製：`kaiu.ttf` 放到 `/usr/share/fonts/windows/`，`times.ttf`、`timesbd.ttf`、`timesbi.ttf`、`timesi.ttf` 放到 `/usr/share/fonts/corefonts/`，再執行 `sudo fc-cache -f`。
   - **桌布**：在設定裡選 `~/Pictures/wallpapers/thinkpad-mountain.jpg`。
   - **天氣**：在設定裡重新選地點。
   - 各個 App（Chrome、Steam、QQ 音樂、Parsec）重新登入。

## 刻意沒有備份的東西

- 密碼、WiFi 連線、SSH 私鑰、瀏覽器資料（Chrome 用 Google 帳號同步）、各 App 的登入狀態
- 新酷音的打字習慣字庫、Dux Shell 的使用紀錄（天氣位置、搜尋紀錄）
- 可以重新產生的東西：Dux Shell 修改後的介面（`dms-ui-patch` 會重做）、黃色資料夾圖示（`papirus-yellow-folders` 會重做）、hyprbars 外掛檔
- Claude Code 本身和它的對話紀錄（工作日誌另外存在家裡的電腦）

## 注意

- `system/etc/sudoers.d/` 讓這個帳號用 sudo 不用輸入密碼，`authorized_keys` 允許作者的電腦用 SSH 登入，還原時都會放回去。**別人要參考這份設定時，不要直接執行 `./restore.sh --apply`。**
- 不要把密碼、金鑰加進 `files.txt`。
- 要網頁登入的 WiFi（學校 NTUT 等）：`claude-wifi-login`（背景服務）發現網路被擋時，自動在 Chrome 開登入頁或流量提醒頁的分頁，沒有獨立視窗和通知（2026-12-22，取代 `claude-captive-portal` 小視窗；當天已在真的 NTUT 驗證登入頁）。Chrome 內建的偵測要先開網站才會動，所以不能只靠它。
- 在 Chrome 硬體解碼的部分，Chrome 的 Flatpak 環境換版本時（例如 25.08 換 26.08）要重新測試 YouTube 影片是否還用 GPU 解碼。
