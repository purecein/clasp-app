# P1 관문 결과 (사용자 기입)

- 확인일: 2026-11-24 (2차 확인, d681250 빌드)
- 판정(통과/실패/일부): **통과** — 사용자가 확인 1~3(키패드 차단, Mac 키보드 정상, 차단 끔·종료 후 입력 복귀)이 모두 정상이라고 알림. 아래 값은 메인 세션이 `log show`로 진단 로그를 정리한 것

## 준비
1. Clasp를 빌드해 실행한다(메뉴바에 키보드 아이콘). 메뉴에 "키패드: 찾음", A/B registry ID가 보여야 한다.
2. Karabiner-Elements가 실행 중이면 이 키패드의 Modify events를 꺼 둔다(P1은 IOHIDManagerOpen을 호출하지 않으므로 필수는 아님).
3. 메뉴에서 "입력 차단"이 체크된 상태인지(기본 켬), "입력 차단: 동작 중"이 보이는지 확인한다.
4. 메뉴에서 "진단 로그"를 켠다(기본 꺼짐). 입력 차단을 끄면 탭이 없어 진단 로그도 남지 않는다.
5. 터미널에서 로그를 본다(진단 줄은 info 레벨이라 `--level info` 이상이 필요하다. zsh에서는 `/usr/bin/log`로 쓴다).

```
/usr/bin/log stream --predicate 'subsystem == "Clasp" AND category == "input"' --level info
```

device 로그(장치 연결·해제, registry ID)까지 보려면 `category == "input"` 조건을 빼거나 `OR category == "device"`를 붙인다.

로그 한 줄의 형식:
`key type=<10 keyDown | 11 keyUp | 12 flagsChanged> keyCode=<n> sender=<hex> A.device=<hex> A.events=<hex,...> B.device=<hex> B.events=<hex,...> matchA=<none|device|eventService> matchB=<none|device|eventService> action=<drop|pass>`
(device = AppleUserHIDDevice, events = 그 하위 IOHIDEventService. sender는 events와 일치해야 한다)

## 1. 키패드 키 이벤트의 sender ID가 0이 아닌가
- **O (0이 아님).** 진단 로그의 키패드 이벤트 94건(keyDown 47, keyUp 47) 모두 sender=0x100003774. 키패드 flagsChanged는 없었음
- 로그에 남은 keyDown keyCode는 21종: 0, 1, 2, 3, 7, 9, 11, 12, 13, 14, 15, 17, 31, 32, 34, 35, 37, 38, 40, 45, 46 (A~X 중 C(8), G(5), H(4)를 뺀 21개)
  - C·G·H 세 키는 진단 로그를 켠 구간에 기록이 없다(눌렀을 때 진단 로그가 꺼져 있었을 수 있음). 사용자는 24키 모두 입력되지 않았다고 확인함

## 2. sender가 A·B 중 어느 registry ID와 일치하는가
| 이벤트 | matchA | matchB | 비고 |
|---|---|---|---|
| keyDown | eventService | none | 전부 drop |
| keyUp | eventService | none | 전부 drop |
| flagsChanged(수정키 키) | - | - | 키패드 flagsChanged 없음 |

- 메뉴에 표시된 A: device 0x100003769 / eventServices 0x100003774, B: device 0x100003768 / eventServices 0x100003776
- 결론: **A의 IOHIDEventService**(AppleUserHIDEventService 0x100003774). A·B 장치 ID(AppleUserHIDDevice)와는 일치하지 않음. B의 이벤트 서비스(0x100003776)와 일치한 이벤트는 없음
- sender가 0x100003774이면서 pass된 이벤트: 0건

## 3. 다른 키보드(Mac 키보드)의 sender ID는 다른가
| 키보드 | 눌러 본 키 | sender | A·B와 다름(O/X) | action(pass이어야 함) |
|---|---|---|---|---|
| Mac 내장 키보드 | 타이핑(문자, ←, Delete, 수정키 ⌘·⇧·CapsLock 등) | 0x100001c0c | O | pass (32건 전부) |

- Mac 키보드 입력은 그대로 입력되었는가: 예 (사용자 확인)

## 4. 24키 중 새어 나온 키 (문자가 입력된 키)
- 새어 나온 키: **없음** (사용자 확인)
- sender가 0이거나 IOHID 이벤트가 없어 통과된 이벤트: 1건(`type=12 flagsChanged keyCode=255 sender=nil`, 종료할 때 "알 수 없는 sender로 통과한 이벤트 1개"). 문자 입력과는 무관하다. 어디서 왔는지는 미확인

## 5. 권한 요청 흐름
- 이번 확인 중 권한 상태(시작 로그): AXIsProcessTrusted=true, IOHIDCheckAccess(ListenEvent)=0(granted), CGPreflightListenEventAccess=true. P0에서 준 손쉬운 사용 권한이 그대로 유지됨
- 입력 모니터링 권한을 별도로 요청받았는가: 이 Mac은 이미 granted 상태라 판단하지 못함(미확인). 손쉬운 사용만으로 cghidEventTap 활성 탭 생성과 차단이 됨
- 권한이 없을 때 메뉴 표시, 권한을 준 뒤 탭 재생성: 시험하지 않음(미확인)

## 6. 입력 차단 끔 / Clasp 종료 후 (D1-R2)
| 상태 | 키패드가 원래 설정대로 입력하는가(O/X) | 메모 |
|---|---|---|
| Clasp 실행 중, 입력 차단 끔 | O | 사용자 확인 |
| Clasp 종료 후 | O | 사용자 확인. 종료 로그 "이벤트 탭 중지", "KeypadFinder 중지" |

## 7. 메모
- 1차 확인(2026-11-24, 44f1ad1 빌드): 입력 차단을 켰는데도 24키가 모두 입력됨(사용자 확인). 로그 분석(메인 세션):
  - 키패드 이벤트 sender=0x100003774(0이 아님). A=0x100003769, B=0x100003768과 모두 불일치 → action=pass
  - ioreg: 0x100003774는 인터페이스 A의 AppleUserHIDDevice(0x100003769) → IOHIDInterface(0x100003773) → **AppleUserHIDEventService**("SayoDevice 6x4F", PrimaryUsage 6)
  - Mac 키보드 sender=0x100001c0c(키패드와 다름)
  - 사용자 결정: 대조 대상을 A·B 아래 IOHIDEventService registry ID로 바꿔 다시 확인
- 사용자 확인 4(입력 차단 끔 → 키패드 입력, Clasp 종료 후 입력 복귀): 확인됨(사용자, 2026-11-24). 6절 참고
- 사용자 확인 6(Chat 대화방에서 D1 결정): 확인됨(사용자, 2026-11-24). 폴백(seize + root 헬퍼)으로 가지 않고 CGEventTap + sender ID 대조 방식을 유지한다. 대조 대상은 인터페이스 아래의 IOHIDEventService registry ID다
