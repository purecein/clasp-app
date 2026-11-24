# P1 검증 보고 2

- 대상: ceb8e7c..44f1ad1 (`[P1] 종료 시 탭·IOHIDManager 해제를 동기 처리로 수정`)
- 판정: **통과**

## 확인한 것
- P1-review-1 주요 1: 해결됨. Clasp/Domain/KeypadInputModel.swift:49-54에서 `addObserver(forName: willTerminateNotification, queue: .main)` + `MainActor.assumeIsolated { shutdown() }`로 바꿨고, deinit에서 관찰자를 제거한다
- 실행으로 확인: 앱을 열고 `quit app "Clasp"`로 끄자 로그에 "이벤트 탭 중지 (알 수 없는 sender로 통과한 이벤트 0개)"와 "KeypadFinder 중지"가 남는다
- 빌드·테스트 성공, Swift 경고 없음
- 범위 밖 변경 없음

## 남은 경미 항목
- 정적 링크(MACH_O_TYPE=staticlib): 그대로 두고 사용자에게 알린다
- P1-result.md에 [사용자 확인] 4를 적을 칸이 없던 문제: 메인 세션이 6절을 추가했다
