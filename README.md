# Clasp

[한국어](#clasp) | [English](#english)

SayoDevice 6x4F 키패드의 24개 키를 **앱 전용 단축키**로 쓰게 해 주는 macOS 메뉴바 앱입니다.

키마다 대상 앱 하나와 동작 하나를 배정합니다. 그 앱이 앞에 있을 때 키를 누르면 배정한 동작(키 조합, 키 순서, 메뉴 항목, 앱 열기)이 실행됩니다. 키 LED에는 대상 앱이 실행 중인지 표시됩니다.

## 주요 기능

- **키 = 앱 + 동작**: 키 하나에 대상 앱 하나와 동작 하나를 배정합니다.
- **동작 종류**
  | 종류 | 설명 | 예 |
  |---|---|---|
  | 키 조합 | 단축키 하나를 보냅니다 | `⌘B` |
  | 키 순서 | 단축키 여러 개를 단계별 지연을 두고 차례로 보냅니다 | `⌘A` → `⌥⌘E` |
  | 메뉴 | 메뉴 경로로 메뉴 항목을 실행합니다. 앱 메뉴에서 바로 고를 수 있습니다 | `파일 › 플러그인 추가 기능 › 크롭 4:5` |
  | 앱 열기 | 대상 앱을 실행하거나 앞으로 가져옵니다 | — |
- **LED 상태 표시**: 대상 앱이 실행 중이면 키 LED가 켜지고, 아니면 꺼집니다. 앱 열기 키는 항상 켜져 있습니다.
- **LED 색과 효과**: 키 라벨이 잘 보이는 색 팔레트, HEX 입력, 장치에서 미리보기. 효과는 켜짐 유지, 계속 깜박임, 누르면 반응 중에서 고릅니다.
- **원래 키 입력 차단**: 키패드가 원래 보내는 키 입력이 다른 앱에 전달되지 않게 막습니다.
- **키 찾기**: 설정 창이 열려 있을 때 실제 키를 누르면 해당 칸이 선택됩니다. 이때는 동작이 실행되지 않습니다.
- **여러 키 한 번에 편집**: 대상 앱, LED 색, LED 효과를 여러 키에 한 번에 지정합니다.
- **키 누름 표시**: 키를 누르면 음량 표시처럼 화면 가운데에 키 이름, 대상 앱, 동작, 실행 결과가 잠깐 나타납니다.
- **앱 플러그인 관리**: 함께 제공하는 Lightroom Classic 플러그인(ClaspLR)을 설치, 업데이트, 제거합니다.
- **기타**: 일시 정지/다시 시작, 로그인 시 실행. 종료하면 모든 키 LED를 끕니다.

## 요구 사항

- Apple Silicon Mac, macOS 27 (Golden Gate) 이상
- Xcode 27.2 / Swift 6.4.2
- SayoDevice 6x4F (USB 연결)
- 권한: **손쉬운 사용** (키 전송, 메뉴 실행, 입력 차단에 필요)

> 개인용 프로젝트라 App Store나 Developer ID로 배포하지 않습니다. 직접 빌드해서 사용합니다.

## 빌드와 실행

1. `Clasp.xcodeproj`를 Xcode로 엽니다.
2. Signing & Capabilities에서 본인 개발 팀을 선택합니다. App Sandbox는 사용하지 않습니다.
3. `Clasp` 스킴으로 빌드하고 실행합니다.
4. 메뉴바 아이콘에서 **설정…** 을 엽니다. 선택한 장치가 없으면 장치 선택 화면이 먼저 열립니다.
5. 처음 실행하면 **시스템 설정 › 개인정보 보호 및 보안 › 손쉬운 사용**에서 Clasp를 허용합니다.

설정 파일 위치: `~/Library/Application Support/Clasp/config.json`

## Lightroom Classic 플러그인 (ClaspLR)

`plugins/lightroom/ClaspLR.lrplugin`은 메뉴에 없는 작업을 메뉴 항목으로 만들어 주는 Lightroom Classic 플러그인입니다. Clasp에서는 이 항목을 일반 **메뉴** 동작으로 호출합니다.

- `파일 › 플러그인 추가 기능 › 크롭 4:5`: 기존 크롭 영역(크롭이 없으면 사진 전체) 안에서 가장 큰 4:5 크롭(가로 사진은 5:4)을 가운데에 맞춥니다. 회전되거나 기울기가 보정된 사진도 지원합니다.
- 설치: Clasp 설정 창 › **앱 플러그인**에서 설치합니다. 설치 위치는 `~/Library/Application Support/Adobe/Lightroom/Modules`입니다.

## 프로젝트 구조

| 경로 | 내용 |
|---|---|
| `Clasp/` | 앱 (UI, Coordinator, Domain) |
| `ClaspDevice/` | 장치 계층 프레임워크 (HID 통신, 프레임 코덱, 입력 차단) |
| `ClaspTests/`, `ClaspDeviceTests/` | 단위 테스트 (Swift Testing) |
| `plugins/lightroom/` | ClaspLR Lightroom Classic 플러그인 |
| `docs/clasp-design.md` | 설계 문서 (한국어) |

---

## English

Clasp is a macOS menu bar app that turns the 24 keys of a SayoDevice 6x4F keypad into **app-specific shortcuts**.

Each key is assigned one target app and one action. When that app is in front and you press the key, the assigned action runs (keystroke, key sequence, menu item, or open app). Each key's LED shows whether its target app is running.

### Features

- **Key = app + action**: Each key is bound to one target app and one action.
- **Action types**
  | Type | Description | Example |
  |---|---|---|
  | Keystroke | Sends a single shortcut | `⌘B` |
  | Key sequence | Sends several shortcuts in order, with a delay between steps | `⌘A` → `⌥⌘E` |
  | Menu | Runs a menu item by its menu path. You can pick it straight from the app's menus | `File › Plug-in Extras › 크롭 4:5` |
  | Open app | Launches the target app or brings it to the front | — |
- **LED status**: A key's LED is on while its target app is running and off otherwise. Open-app keys always stay lit.
- **LED color and effects**: A palette of colors that keep key labels readable, HEX input, and on-device preview. Effects: steady on, continuous blink, or react on press.
- **Original key input blocking**: The keypad's own key events are kept from reaching other apps.
- **Key finder**: While the Settings window is open, pressing a physical key selects its cell in the grid. Actions do not run during this time.
- **Bulk editing**: Set the target app, LED color, and LED effect for several keys at once.
- **Press HUD**: When you press a key, a HUD in the center of the screen (like the volume overlay) briefly shows the key name, target app, action, and result.
- **App plug-in management**: Install, update, and remove the bundled Lightroom Classic plug-in (ClaspLR).
- **Other**: Pause/resume and launch at login. All key LEDs turn off when Clasp quits.

### Requirements

- Apple silicon Mac, macOS 27 (Golden Gate) or later
- Xcode 27.2 / Swift 6.4.2
- SayoDevice 6x4F (USB)
- Permission: **Accessibility** (needed to send keystrokes, run menu items, and block input)

> This is a personal project and is not distributed through the App Store or with a Developer ID. Build it yourself to use it.

### Build and Run

1. Open `Clasp.xcodeproj` in Xcode.
2. Under Signing & Capabilities, select your own development team. App Sandbox is not used.
3. Build and run the `Clasp` scheme.
4. Open **Settings…** from the menu bar icon. If no device is selected yet, the device chooser opens first.
5. On first launch, allow Clasp in **System Settings › Privacy & Security › Accessibility**.

Configuration file: `~/Library/Application Support/Clasp/config.json`

### Lightroom Classic Plug-in (ClaspLR)

`plugins/lightroom/ClaspLR.lrplugin` is a Lightroom Classic plug-in that exposes tasks not available in the menus as menu items. Clasp calls those items with a regular **Menu** action.

- `File › Plug-in Extras › 크롭 4:5` (Crop 4:5): Within the existing crop (or the whole photo if there is no crop), sets the largest centered 4:5 crop (5:4 for landscape photos). Rotated and straightened photos are supported.
- Installation: Install it from Clasp Settings › **App Plug-ins**. The install location is `~/Library/Application Support/Adobe/Lightroom/Modules`.

### Project Structure

| Path | Contents |
|---|---|
| `Clasp/` | App (UI, Coordinator, Domain) |
| `ClaspDevice/` | Device layer framework (HID communication, frame codec, input blocking) |
| `ClaspTests/`, `ClaspDeviceTests/` | Unit tests (Swift Testing) |
| `plugins/lightroom/` | ClaspLR Lightroom Classic plug-in |
| `docs/clasp-design.md` | Design document (Korean) |
