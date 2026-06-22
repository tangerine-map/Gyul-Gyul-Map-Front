# JavaScript Logic Design Rules

프레임워크에 종속되지 않는 순수 JavaScript/TypeScript 로직 설계 기준.
목표: **코드를 읽으면 정책(비즈니스 의도)이 그대로 보인다.**

- 타입 시스템 규칙 → `../rules/typescript.md`
- 상세 예시·예외·반례·적용 기준 → `../docs/javascript-patterns.md`
- diff/커밋 리뷰 기준표 → `../review/javascript-review.md`

> **판단이 애매하면 `docs/javascript-patterns.md`를 연다.**
> 특히: Result 경계 처리 · groupBy 등 내부 mutation 허용 범위 · 조건문→데이터 구조 치환 기준 · 시간/랜덤 주입 · 매직 넘버 예외.

---

## 1. 벤더/구현 디테일을 고수준 흐름에서 숨긴다

한 함수는 한 추상화 레벨에서만 동작한다. 외부 API 호출 자체는 문제가 아니다. 벤더명·구현 디테일이 흐름에 노출되는 것이 문제다.

- 트리거: 흐름 함수 본문에 `stripe.charge()`, `axios.post()` 같은 벤더 호출이 직접 보임

```js
stripe.charge(userId, total)   // Bad
chargeCustomer(userId, total)  // Good
```

## 2. 정책은 이름으로 추출한다

비즈니스 규칙이 조건문 안에 묻히지 않게 한다.

- 트리거 ①: 조건식이 "왜 이 분기인가"를 설명하지 못함
- 트리거 ②: 부정 조건이 논리 연산자(`&&`/`||`)와 결합됨
- 트리거 ③: 같은 객체의 여러 필드를 반복 접근 (도메인 판정이 숨어 있음)

```js
if (user.age >= 18 && user.purchaseCount > 3 && !user.isBanned)  // Bad
if (isEligibleForDiscount(user))                                 // Good
```

## 3. Guard Clause로 전제 조건을 먼저 처리한다

중첩 대신 early return으로 흐름을 평탄하게 유지한다. "이 함수가 동작하는 조건"이 먼저 보여야 한다.

- 트리거: 본 로직이 if 중첩 안쪽으로 들어가 들여쓰기가 깊어짐

## 4. 함수는 한 가지 일만 한다

분리 신호 (하나라도 해당되면 의심):

- 함수 이름에 "and"가 포함됨
- 분기(if/else)가 3개 초과
- 중첩이 2단계 초과
- 고수준 흐름과 저수준 구현이 섞임
- 사이드 이펙트가 2개 이상

인자가 3개 초과면 객체로 묶는다.

## 5. 순수 함수와 사이드 이펙트를 분리한다

계산 함수는 값을 반환만 한다. 저장·요청·로깅·라우팅, 그리고 **`new Date()`·`Math.random()`·`crypto.randomUUID()` 같은 비결정적 의존성**도 사이드 이펙트다. 외부에서 주입받는다.

- 트리거: `calculate*`/`get*`/`parse*` 함수 본문에 `localStorage`/`fetch`/`new Date()`/`Math.random()`

## 6. 불변성

- 외부에서 받은 값(파라미터)은 변경하지 않는다.
- 함수 내부에서 새로 만든 임시 객체/배열은 명확한 목적이 있으면 변경해도 된다. (→ patterns)

```js
function updateName(user) { return { ...user, name: 'Alice' } }  // Good (외부값 불변)
```

## 7. 에러 핸들링

- 도메인 검증/파싱/사용자 입력 실패 → **Result** (`{ ok, value | error }`)
- 인프라 실패(네트워크/권한/서버 장애) → **throw / 런타임·라이브러리 에러 흐름**
- Result는 **입력/검증 경계에서 해소**하고, 내부 로직에는 정상 값만 넘긴다. (→ patterns)
- `throw`는 전제 조건 위반(프로그래밍 오류)에만.
- 에러를 `catch {}`로 삼키지 않는다.

## 8. 의도를 드러내는 네이밍

- boolean: 가능하면 `is`/`has`/`can`/`should`. `disabled`·`required`·`visible`처럼 도메인/HTML 관례와 직접 대응되면 예외.
- 함수: 동사로 시작, 구현이 아닌 **의도**를 묘사 (`callStripeWithAmount` → `chargeCustomer`).
- 도메인 임계값·비율·한계값은 상수화. 단 `0`·`1`·`-1`·`''`·`[]` 같은 언어 관용값은 제외. (→ patterns)
- 상수 케이싱: 모듈 레벨 `UPPER_SNAKE_CASE`, 함수 내부 `camelCase`.

## 9. 조건문보다 데이터 구조로 표현한다

분기마다 반환 타입과 동작이 동일하고 케이스가 3개 이상이면 룩업 테이블로 표현한다. 분기마다 하는 일이 다르면 강제하지 않는다. (→ patterns)

```js
const DISCOUNT_RATE_BY_USER_TYPE = { vip: 0.2, member: 0.1, guest: 0 }
```

## 10. 주석

WHY만 주석으로 남긴다. WHAT은 네이밍으로 해결한다.

---

## 작성 전 자가점검 (Self-check)

코드를 **작성하기 전·작성 중** 스스로 점검하는 용도다.
커밋된 diff를 평가하는 리뷰 기준표는 `../review/javascript-review.md`를 쓴다.

**추상화 / 정책 표현**
- [ ] 고수준 흐름에 벤더/구현 디테일이 노출되지 않았는가?
- [ ] 복잡한 조건식, 부정 조건의 논리 결합, 반복 필드 접근 도메인 판정에 이름이 있는가?

**제어 흐름 / 함수**
- [ ] 전제 조건을 guard clause로 먼저 처리했는가?
- [ ] 중첩이 2단계 이하인가?
- [ ] 함수 이름에 "and"가 없고, 인자 4개 이상이면 객체로 묶었는가?

**순수 함수 / 불변성**
- [ ] 계산 함수 안에 사이드 이펙트(저장/요청/로깅/시간/랜덤)가 없는가?
- [ ] 외부에서 받은 값을 직접 변경하지 않았는가?

**에러 핸들링**
- [ ] 도메인 실패는 Result, 인프라 실패는 런타임 흐름으로 구분했는가?
- [ ] Result를 경계에서 해소하고 내부 로직에는 정상 값만 넘겼는가?
- [ ] 에러를 삼키지(`catch {}`) 않았는가?

**네이밍 / 데이터 구조**
- [ ] boolean에 `is/has/can/should`를 가능한 한 붙였는가?
- [ ] 함수가 동사로 시작하며 의도를 묘사하는가?
- [ ] 도메인 임계값/비율이 매직 넘버로 남아 있지 않은가?
- [ ] 동작이 동일한 분기 3개 이상을 데이터 구조로 대체했는가?

**주석**
- [ ] WHAT 주석은 없고, WHY가 필요한 곳엔 주석이 있는가?
