#!/usr/bin/env bash
#
# review-push-code.sh
#
# pre-push 시점에 "push 대상 diff"를 .claude/review 기준 문서로 LLM 리뷰한다.
# eslint 같은 스타일 검사가 아니라, review 문서 기준의 "명백한 품질 리스크"만 잡는다.
#
# 차단 기준:
#   - High >= 1            → 차단
#   - Medium 합계 >= 3     → 차단
#   - Medium <= 2 & High 0 → 허용
#
# stdin: git pre-push 가 넘기는 "<local ref> <local sha> <remote ref> <remote sha>" 라인들.
# argv : $1=remote name, $2=remote url (pre-push 규약). 사용하지 않아도 무방.

set -euo pipefail

# ---------------------------------------------------------------------------
# 설정
# ---------------------------------------------------------------------------
REPO_ROOT="$(git rev-parse --show-toplevel)"
cd "$REPO_ROOT"

JS_REVIEW_DOC=".claude/review/javascript-review.md"
TS_REVIEW_DOC=".claude/review/typescript-review.md"

HIGH_BLOCK_THRESHOLD=1     # High 가 이 값 이상이면 차단
MEDIUM_BLOCK_THRESHOLD=3   # Medium 합계가 이 값 이상이면 차단

# 리뷰에 쓸 claude CLI 인자. 모델은 CLAUDE_REVIEW_MODEL 로 덮어쓸 수 있다.
CLAUDE_ARGS=(-p --output-format text)
if [ -n "${CLAUDE_REVIEW_MODEL:-}" ]; then
  CLAUDE_ARGS+=(--model "$CLAUDE_REVIEW_MODEL")
fi

# ---------------------------------------------------------------------------
# 유틸
# ---------------------------------------------------------------------------
err()  { printf '%s\n' "$*" >&2; }

is_zero_sha() { [[ "$1" =~ ^0+$ ]]; }

# ---------------------------------------------------------------------------
# 1) push 대상 diff 범위(base) 계산
# ---------------------------------------------------------------------------
remote_base_sha=""
local_tip=""

# pre-push stdin 활용: 첫 번째 "삭제가 아닌" ref 한 건을 본다.
# stdin 이 터미널이면(수동 실행) 건너뛴다.
if [ ! -t 0 ]; then
  while read -r local_ref local_sha remote_ref remote_sha; do
    [ -z "${local_ref:-}" ] && continue
    # local sha 가 all-zero = 브랜치 삭제 push → 리뷰 대상 없음
    is_zero_sha "$local_sha" && continue
    local_tip="$local_sha"
    # remote sha 가 all-zero = 신규 브랜치 첫 push → base 는 fallback 으로
    if ! is_zero_sha "$remote_sha"; then
      remote_base_sha="$remote_sha"
    fi
    break
  done
fi

TIP="${local_tip:-HEAD}"

resolve_base() {
  # 1순위: stdin 으로 받은 remote sha (기존 브랜치 push). 로컬에 존재할 때만.
  if [ -n "$remote_base_sha" ] && \
     git rev-parse --verify --quiet "${remote_base_sha}^{commit}" >/dev/null 2>&1; then
    printf '%s' "$remote_base_sha"; return 0
  fi
  # 2순위: 현재 브랜치 upstream
  local up
  if up="$(git rev-parse --abbrev-ref --symbolic-full-name '@{upstream}' 2>/dev/null)" \
     && [ -n "$up" ]; then
    printf '%s' "$up"; return 0
  fi
  # 3순위: origin/develop
  if git rev-parse --verify --quiet origin/develop >/dev/null 2>&1; then
    printf '%s' "origin/develop"; return 0
  fi
  # 4순위: origin/main
  if git rev-parse --verify --quiet origin/main >/dev/null 2>&1; then
    printf '%s' "origin/main"; return 0
  fi
  return 1
}

if ! BASE="$(resolve_base)"; then
  err "ERROR: 리뷰 base 를 결정할 수 없습니다 (stdin remote / upstream / origin/develop / origin/main 모두 없음)."
  err "       원격 브랜치를 먼저 'git fetch' 했는지 확인하세요."
  exit 1
fi

# 세-점(...) diff = merge-base(BASE, TIP)..TIP → "이 브랜치에서 갈라진 이후의 변경"
RANGE="${BASE}...${TIP}"

# ---------------------------------------------------------------------------
# 2) 리뷰 대상 파일 선별
#    포함: js/jsx/ts/tsx | 제외: 삭제 파일, 벤더/빌드 디렉터리, 코드젠 산출물
# ---------------------------------------------------------------------------
CHANGED_FILES=()
while IFS= read -r line; do
  [ -n "$line" ] && CHANGED_FILES+=("$line")
done < <(
  git diff --name-only --diff-filter=d "$RANGE" -- \
    '*.js' '*.jsx' '*.ts' '*.tsx' \
    ':(exclude)node_modules/**'       ':(exclude)**/node_modules/**' \
    ':(exclude)dist/**'               ':(exclude)**/dist/**' \
    ':(exclude)build/**'              ':(exclude)**/build/**' \
    ':(exclude).next/**'             ':(exclude)**/.next/**' \
    ':(exclude)coverage/**'           ':(exclude)**/coverage/**' \
    ':(exclude)__generated__/**'      ':(exclude)**/__generated__/**' \
    ':(exclude)*.generated.*'         ':(exclude)*.gen.*' \
    2>/dev/null \
  | grep -vE '(^|/)(node_modules|dist|build|\.next|coverage|__generated__)/' \
  | grep -vE '\.generated\.[^/]+$' \
  | grep -vE '\.gen\.[^/]+$' \
  || true
)

if [ "${#CHANGED_FILES[@]}" -eq 0 ]; then
  echo "JS/TS 변경 없음 — 코드 리뷰를 건너뜁니다. (push 허용)"
  exit 0
fi

# *.ts / *.tsx 포함 여부
HAS_TS=0
for f in "${CHANGED_FILES[@]}"; do
  case "$f" in
    *.ts|*.tsx) HAS_TS=1; break ;;
  esac
done

# 리뷰할 실제 diff 본문 (선별된 파일로만 한정)
DIFF_CONTENT="$(git diff "$RANGE" -- "${CHANGED_FILES[@]}")"

# ---------------------------------------------------------------------------
# 3) claude CLI 확인
# ---------------------------------------------------------------------------
if ! command -v claude >/dev/null 2>&1; then
  err "ERROR: 'claude' CLI 를 찾을 수 없습니다. Claude Code CLI 설치/PATH 를 확인하세요."
  err "       (예: which claude). push 를 차단합니다."
  exit 1
fi

# ---------------------------------------------------------------------------
# 4) 리뷰 프롬프트 생성 + 실행
# ---------------------------------------------------------------------------
build_prompt() {
  # $1: 리뷰 라벨, $2: 리뷰 기준표 내용
  local label="$1" rubric="$2"
  cat <<PROMPT
당신은 코드 리뷰 어시스턴트다. 아래 "리뷰 기준표"만 사용해 "변경 DIFF"를 리뷰한다.

[엄격 규칙]
- 변경 DIFF 의 추가/수정된 라인만 평가한다. 이번 diff 가 건드리지 않은 기존 코드는 지적하지 않는다.
- 명백한 위반만 지적한다. 애매하면 지적하지 않는다.
- 이건 eslint 같은 스타일 검사가 아니다. 포매팅/세미콜론/따옴표/취향은 지적하지 않는다.
- 이 리뷰 기준표 외의 rules/patterns 문서는 읽지 않는다. 기준표가 명시적으로 patterns 참조를 지시할 때만 참고한다.
- 도구(파일 읽기 등)를 사용하지 마라. 판단에 필요한 정보는 모두 아래에 인라인으로 제공된다.
- 지적 내용은 한국어로 작성한다.

[지적 출력 형식] (지적이 있을 때만, 항목마다)
[심각도] {항목번호} §{원칙} — {파일}:{라인}
무엇이: <탐지된 코드>
왜: <품질 리스크 한 줄>
제안: <수정 방향>

명백한 위반이 전혀 없으면 다음 한 줄만 출력한다:
이 diff에서 규칙 위반 없음

[필수] 출력의 맨 마지막에 아래 3줄을 정확히 이 형식으로 출력하고, 그 뒤에는 아무것도 출력하지 마라:
HIGH_COUNT=<정수>
MEDIUM_COUNT=<정수>
REVIEW_DECISION=PASS|BLOCK
판정 규칙: HIGH_COUNT>=1 또는 MEDIUM_COUNT>=3 이면 REVIEW_DECISION=BLOCK, 아니면 PASS.
(리뷰 라벨: ${label})

===== 리뷰 기준표 시작 =====
${rubric}
===== 리뷰 기준표 끝 =====

===== 변경 DIFF 시작 =====
${DIFF_CONTENT}
===== 변경 DIFF 끝 =====
PROMPT
}

CLAUDE_OK=1
run_review() {
  # $1: 리뷰 기준표 경로, $2: 라벨. stdout 으로 claude 출력 그대로 반환.
  local doc_path="$1" label="$2"
  local rubric prompt out status
  rubric="$(cat "$doc_path")"
  prompt="$(build_prompt "$label" "$rubric")"
  CLAUDE_OK=1
  set +e
  # DISABLE_OMC: 리뷰 서브프로세스에서 OMC 훅 간섭 제거 (있으면 적용, 없으면 무해)
  out="$(printf '%s' "$prompt" | DISABLE_OMC=1 claude "${CLAUDE_ARGS[@]}" 2>&1)"
  status=$?
  set -e
  [ $status -ne 0 ] && CLAUDE_OK=0
  printf '%s' "$out"
}

# claude 출력에서 HIGH/MEDIUM 카운트 추출. 메타가 없으면 1 반환(파싱 실패).
extract_counts() {
  local out="$1" h m
  printf '%s\n' "$out" | grep -qE '^REVIEW_DECISION=' || return 1
  h="$(printf '%s\n' "$out" | grep -E '^HIGH_COUNT='   | tail -1 | tr -dc '0-9')"
  m="$(printf '%s\n' "$out" | grep -E '^MEDIUM_COUNT=' | tail -1 | tr -dc '0-9')"
  printf '%s %s' "${h:-0}" "${m:-0}"
}

TOTAL_HIGH=0
TOTAL_MEDIUM=0
SUMMARY=()
FULL_REPORT=""

review_one() {
  # $1: 기준표 경로, $2: 라벨
  local doc="$1" label="$2" out counts h m
  echo "▶ [$label] 리뷰 실행 중..."
  out="$(run_review "$doc" "$label")"

  if [ "$CLAUDE_OK" -ne 1 ]; then
    err ""
    err "ERROR: [$label] Claude CLI 실행 실패 — push 를 차단합니다."
    err "       인증되지 않았다면 터미널에서 'claude' 를 한 번 실행해 로그인하세요."
    err "----- claude 출력 -----"
    printf '%s\n' "$out" >&2
    exit 1
  fi

  if ! counts="$(extract_counts "$out")"; then
    err ""
    err "ERROR: [$label] 리뷰 메타 정보를 파싱하지 못했습니다 — push 를 차단합니다."
    err "----- claude 출력 -----"
    printf '%s\n' "$out" >&2
    exit 1
  fi

  h="${counts% *}"
  m="${counts#* }"
  TOTAL_HIGH=$((TOTAL_HIGH + h))
  TOTAL_MEDIUM=$((TOTAL_MEDIUM + m))
  SUMMARY+=("[$label] High=$h Medium=$m")
  FULL_REPORT="${FULL_REPORT}
========================================
[$label] (High=$h, Medium=$m)
========================================
${out}
"
}

# 4-1) JS 로직 리뷰는 JS/TS 모두에 적용 → 항상 1회
review_one "$JS_REVIEW_DOC" "javascript-review"

# 4-2) ts/tsx 가 있으면 TS 타입 리뷰 1회 추가
if [ "$HAS_TS" -eq 1 ]; then
  review_one "$TS_REVIEW_DOC" "typescript-review"
fi

# ---------------------------------------------------------------------------
# 5) 차단 판정
# ---------------------------------------------------------------------------
echo ""
echo "================ 코드 리뷰 결과 요약 ================"
for s in "${SUMMARY[@]}"; do echo "  - $s"; done
echo "  합계: High=${TOTAL_HIGH}, Medium=${TOTAL_MEDIUM}"
echo "===================================================="

if [ "$TOTAL_HIGH" -ge "$HIGH_BLOCK_THRESHOLD" ] || \
   [ "$TOTAL_MEDIUM" -ge "$MEDIUM_BLOCK_THRESHOLD" ]; then
  echo ""
  echo "----------------- 지적 상세 -----------------"
  printf '%s\n' "$FULL_REPORT"
  echo ""
  echo "차단 사유:"
  if [ "$TOTAL_HIGH" -ge "$HIGH_BLOCK_THRESHOLD" ]; then
    echo "  - High 위반 ${TOTAL_HIGH}개 — High 가 1개 이상이면 즉시 차단"
  fi
  if [ "$TOTAL_MEDIUM" -ge "$MEDIUM_BLOCK_THRESHOLD" ]; then
    echo "  - Medium 위반 합계 ${TOTAL_MEDIUM}개 — Medium 합계가 3개 이상이면 차단"
  fi
  echo ""
  echo "Push blocked by code review."
  echo "Fix the issues above, then run git push again."
  echo "Temporary bypass, if absolutely necessary: git push --no-verify"
  exit 1
fi

echo ""
if [ "$TOTAL_HIGH" -eq 0 ] && [ "$TOTAL_MEDIUM" -eq 0 ]; then
  echo "이 diff에서 규칙 위반 없음"
else
  echo "경미한 지적이 있으나 차단 기준 미만 — push 를 허용합니다 (High=${TOTAL_HIGH}, Medium=${TOTAL_MEDIUM})."
  echo "----------------- 참고용 지적 -----------------"
  printf '%s\n' "$FULL_REPORT"
fi
exit 0
