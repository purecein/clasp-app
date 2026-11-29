# P7s 검증 보고 4 (사용자 확인 중 발견: 레이아웃 재귀 경고)

- 대상: 11903bf..83a661e (`[P7s] 레이아웃 재귀 경고 원인 조사 기록`)
- 계기: 사용자 보고. 실행 로그에 `It's not legal to call -layoutSubtreeIfNeeded on a view which is already being laid out … This will be logged only once` 경고가 찍힌다
- 판정: **통과(코드 수정 없음)**

## 확인한 것
- 우리 코드에는 `layoutSubtreeIfNeeded` 직접 호출이 없다(메인 세션 grep)
- implementer 조사: lldb로 `_NSDetectedLayoutRecursion`에 중단점을 걸었다. 앱 시작 직후, 설정 창을 열기 전에 걸린다. 스택에는 Clasp 프레임이 `main`뿐이고, 경로는 SwiftUI `App.main` → 씬 생성(FrontBoardServices) → AppKit 창 `_setFrameCommon:display:` → 프레임 변경 알림 옵저버(AppKit 내부)가 다시 `_setFrameCommon` → `layoutSubtreeIfNeeded`이다
- P7s 이전(bfe201c) 빌드에서도 같은 스택으로 걸린다. P7s 변경과 관계없이 전부터 있던 시스템 내부 경고다
- 우리 코드로 막을 곳이 없어 고치지 않았다. 경고 문구대로 한 번만 기록되고, 동작에는 영향이 없다(사용자 확인 1~6 정상)
- 커밋은 progress.md 기록뿐이다. 임시 worktree는 정리됐고(`git worktree list`에 main만 있음), Clasp·lldb 프로세스는 남아 있지 않다
- config.json: 그대로다. implementer가 적은 `f835cbfc…`는 MD5 값이다. SHA-256은 `a7fae51f…`로 앞서 잰 값과 같다

## 문제
- 없음. 앞으로 macOS가 이 경고를 오류로 바꾸면 다시 본다
