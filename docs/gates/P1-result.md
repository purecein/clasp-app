# P1 관문 결과 (사용자 기입)

- 확인일:
- 판정(통과/실패/일부):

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
24키 중 몇 개(수정키가 들어간 키 포함)를 눌러 sender 값을 기록한다.

| Key 위치/문자 | keyCode | sender | 0이 아님(O/X) |
|---|---|---|---|
| | | | |

## 2. sender가 A·B 중 어느 registry ID와 일치하는가
| 이벤트 | matchA | matchB | 비고 |
|---|---|---|---|
| keyDown | | | |
| keyUp | | | |
| flagsChanged(수정키 키) | | | |

- 메뉴에 표시된 A: , B:
- 결론(A / B / 둘 다 / 없음):

## 3. 다른 키보드(Mac 키보드)의 sender ID는 다른가
| 키보드 | 눌러 본 키 | sender | A·B와 다름(O/X) | action(pass이어야 함) |
|---|---|---|---|---|
| Mac 내장 키보드 | | | | |
| (다른 외장 키보드가 있으면) | | | | |

- Mac 키보드 입력은 그대로 입력되었는가:

## 4. 24키 중 새어 나온 키 (문자가 입력된 키)
24키를 전부 눌러 본다(진단 로그를 켠 상태). 터미널이나 텍스트 편집기에 문자가 찍히면 기록한다.

| Key 위치 | 설정된 문자 | 새어 나옴(O/X) | 로그의 sender/action |
|---|---|---|---|
| | | | |

- 새어 나온 키 없음 / 있음:
- sender가 0이거나 로그가 아예 없던 이벤트(통과된 이벤트):

## 5. 권한 요청 흐름
| 단계 | 어떤 권한을 물었는가(손쉬운 사용 / 입력 모니터링 / 없음) | 몇 번 | 메모 |
|---|---|---|---|
| 처음 실행 | | | |
| 다시 빌드 후 실행 | | | |

- 권한이 없을 때 메뉴 표시("입력 차단: 손쉬운 사용 권한 없음(탭 생성 실패)")가 맞게 나왔는가:
- 권한을 준 뒤 메뉴를 다시 열면 탭이 다시 만들어져 "동작 중"이 되는가:
- 입력 모니터링 권한을 별도로 요청받았는가:

## 6. 입력 차단 끔 / Clasp 종료 후 (D1-R2)
| 상태 | 키패드가 A~X를 입력하는가(O/X) | 메모 |
|---|---|---|
| Clasp 실행 중, 입력 차단 끔 | | |
| Clasp 종료 후 | | |

## 7. 메모
- 1차 확인(2026-11-24, 44f1ad1 빌드): 입력 차단을 켰는데도 24키가 모두 입력됨(사용자 확인). 로그 분석(메인 세션):
  - 키패드 이벤트 sender=0x100003774(0이 아님). A=0x100003769, B=0x100003768과 모두 불일치 → action=pass
  - ioreg: 0x100003774는 인터페이스 A의 AppleUserHIDDevice(0x100003769) → IOHIDInterface(0x100003773) → **AppleUserHIDEventService**("SayoDevice 6x4F", PrimaryUsage 6)
  - Mac 키보드 sender=0x100001c0c(키패드와 다름)
  - 사용자 결정: 대조 대상을 A·B 아래 IOHIDEventService registry ID로 바꿔 다시 확인
-
