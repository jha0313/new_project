# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 프로젝트 성격

30분 MVP로 만든 **랜덤 식단 룰렛** — "오늘 점심 뭐 먹지?" 결정 도구. 의존성·빌드 도구·번들러 없이 단일 HTML 파일(`index.html`)에 HTML/CSS/JS가 모두 인라인으로 들어 있다. Node, npm, Python — 어떤 런타임도 필요 없다.

코드를 추가할 때 **새 패키지·새 파일·새 모듈 시스템을 도입하지 말 것**. 단일 파일 구조를 유지하는 것이 이 프로젝트의 의도다. 변경은 `index.html` 안에서 외과적으로.

## 실행 / 검증

```sh
open index.html        # macOS에서 기본 브라우저로 열기
```

자동화된 테스트·린트·빌드 스크립트는 의도적으로 두지 않았다. 검증은 브라우저에서 직접 룰렛을 돌려보고 다음을 확인:

1. 카테고리 칩 토글 시 룰렛 섹터가 즉시 재구성되는가
2. "돌리기" 3회 후 직전 3개 메뉴가 후보에서 빠지는가 (콘솔에서 `getCandidates()` 호출로 확인 가능)
3. 새로고침 후 필터·히스토리가 복원되는가

## 아키텍처 핵심

`index.html` 내부 `<script>` 블록의 구조:

- `MENUS` (상수): 카테고리별 메뉴 데이터. **한식/일식/양식/중식 4종 고정**. 카테고리 추가 시 `COLORS` 팔레트(섹터 색상)와 `state.filters` 초기값도 함께 수정 필요.
- `state`: `{ filters, history }` — 두 개 모두 `localStorage` 키 `meal-roulette-v1`에 직렬화.
- `getCandidates()`: 선택된 카테고리 메뉴 ∪ − **최근 3개 메뉴**. 후보가 0이 되면 최근 제외를 자동 무시(빈 룰렛 방지).
- `drawWheel()`: Canvas 720×720(고DPI용). **좌표계 주의** — Canvas는 0°가 3시 방향이므로 `ctx.rotate(-Math.PI/2)`로 시작점을 12시로 옮겨 그린다.
- `spin()`: 결과 인덱스를 **먼저 추첨**한 뒤, 12시 화살표가 그 섹터 중심에 정확히 멈추도록 최종 회전각을 역산. CSS `transform: rotate()`로 wheel `<canvas>` 자체를 회전(easeOutCubic, 3.8초). `wheelRotation`을 누적해 다음 spin이 자연스럽게 이어진다 — 0으로 리셋하지 말 것.

## 회전 각도 계산 (수정 시 반드시 이해할 것)

```
화살표 위치 (12시 기준 시계방향 각도) = (-wheelRotation) mod 360
목표 섹터 중심 각도                   = idx * (360/N) + (360/N)/2
필요한 추가 회전 Δ mod 360            = (-targetCenter - wheelRotation) mod 360
최종 회전                             = wheelRotation + (5~7바퀴) * 360 + Δ
```

CSS `rotate(deg)`는 시계방향, Canvas `ctx.rotate(rad)`도 시계방향이지만 0° 기준이 다르다. 이 두 좌표계 차이를 잘못 다루면 화살표가 결과와 다른 섹터를 가리킨다.

## 프로젝트 로컬 `.claude/` 셋업

이 저장소에는 프로젝트 한정 Claude Code 설정이 들어 있다:

- `.claude/skills/code-review/SKILL.md` — 7가지 항목(정확성·보안·단순함·가독성·에러처리·성능·테스트)으로 검토하는 스킬. "코드 리뷰", "review" 등으로 트리거.
- `.claude/agents/code-reviewer.md` — 위 스킬을 자동 호출하는 격리된 서브에이전트. 메인 컨텍스트와 독립적으로 코드를 읽고 검토만 한다(수정 금지).
- `.claude/hooks/pre-commit-check.sh` + `.claude/settings.json` — Bash로 `git commit`을 실행하기 직전 가로채는 `PreToolUse` 훅. `package.json`이 있으면 `npm run lint`/`build`/`test`를, Python 프로젝트면 `ruff`+`pytest`를 실행해 실패 시 커밋을 차단한다. 단일 HTML 프로젝트인 현재는 "실행할 스크립트 없음 — 통과"로 동작. `git commit --no-verify`로 우회 가능.

훅을 수정한 경우 새 세션에서 작동시키려면 `/hooks`를 한 번 열거나 Claude Code를 재시작해야 한다(settings watcher가 세션 시작 시 존재한 파일만 감시함).
