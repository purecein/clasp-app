# P1 검증 보고 3 (관문 1차 확인 후 수정)

- 대상: 46e48bc..d681250 (`[P1] sender 대조 대상을 인터페이스 하위 IOHIDEventService로 변경`)
- 계기: 사용자 확인 2에서 입력 차단을 켰는데도 24키가 입력됨. 키패드 sender(0x100003774)가 A·B 장치 ID와 달랐고, 인터페이스 A 아래 AppleUserHIDEventService의 ID였다(P1-result.md 7절). 사용자가 대조 대상을 바꾸기로 결정했다
- 판정: **통과**

## 확인한 것
- KeypadFinder.swift: 장치 서비스 아래를 서비스 플레인에서 재귀로 돌며 `IOHIDEventService`를 따르는 항목의 registry ID를 모은다. iterator와 entry는 모두 release한다
- 핫플러그: `IOServiceAddMatchingNotification(kIOFirstMatchNotification, "IOHIDEventService")`가 메인 런루프에 있다. 새 서비스가 나타나면 다시 계산한다. stop()에서 iterator와 알림 포트를 해제한다. 실제로 꽂았다 빼 보며 확인하지는 않았고 코드로만 확인했다
- SuppressionPolicy: sender가 0/nil이면 통과, ID가 없으면 전부 통과. A·B의 이벤트 서비스 ID나 장치 ID와 같을 때만 버린다. Mac 키보드 sender(0x100001c0c)는 어느 집합에도 없어 통과한다. 테스트 9개 통과
- 진단 로그에 sender, A.device, A.events, B.device, B.events, matchA/matchB(none/device/eventService), action이 모두 `.public`으로 남는다
- 실행 확인: A deviceID=0x100003769 eventServices=0x100003774, B deviceID=0x100003768 eventServices=0x100003776. ioreg의 AppleUserHIDEventService 두 개("SayoDevice 6x4F")와 같다. 종료할 때 해제 로그도 남는다
- 빌드·테스트 성공, Swift 경고 없음. 범위 밖 변경 없음
- 설계와 달라진 점(대조 대상)과 사용자 결정이 progress.md에 적혀 있다

## 문제
- 없음
