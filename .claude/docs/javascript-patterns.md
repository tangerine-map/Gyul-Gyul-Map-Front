# JavaScript Logic Design — Patterns & Exceptions

`rules/javascript.md`의 각 원칙에 대한 상세 예시, 예외, 반례, 적용 기준.
원칙이 애매하게 느껴지거나 경계 케이스를 판단할 때 이 문서를 참고한다.
섹션 번호는 `rules/javascript.md`와 1:1 대응한다.

> ⚠️ **번호 결합 주의:** 이 문서의 §번호와 `review/javascript-review.md`의 R항목은
> `rules/javascript.md`의 섹션 순서에 묶여 있다. rules의 섹션 순서를 바꾸면
> 세 파일을 함께 갱신해야 참조가 깨지지 않는다.

---

## 1. 벤더/구현 디테일 숨기기

핵심은 "API 호출 금지"가 아니라 "벤더/구현 디테일을 고수준 흐름에서 숨긴다"이다.
`chargeCustomer()`가 내부에서 외부 API를 호출해도, 이름이 의도를 드러내면 고수준 흐름에 있어도 된다.

```js
// Bad — stripe라는 벤더 디테일 + 할인 공식이 흐름에 노출됨
function processCheckout(cart) {
  const subtotal = cart.items.reduce((sum, item) => sum + item.price * item.quantity, 0)
  const discounted = subtotal > 50000 ? subtotal * 0.9 : subtotal
  const total = discounted * 1.1
  return stripe.charge(cart.userId, total)
}

// Good — 흐름만 보인다. 각 단계의 구현은 다른 함수에서
function processCheckout(cart) {
  const subtotal = calculateSubtotal(cart.items)
  const total = applyDiscountAndTax(subtotal)
  return chargeCustomer(cart.userId, total)
}
```

---

## 2. 정책은 이름으로 추출

### ① 조건식이 "왜"를 설명하지 못할 때

```js
// Bad
if (user.age >= 18 && user.purchaseCount > 3 && !user.isBanned) {
  applyDiscount(order)
}

// Good
if (isEligibleForDiscount(user)) {
  applyDiscount(order)
}

function isEligibleForDiscount(user) {
  return isAdult(user) && isLoyalCustomer(user) && !isBanned(user)
}
```

### ② 부정 조건이 논리 연산자와 결합될 때

단일 부정은 괜찮다. 논리 연산자와 결합되면 이름을 붙인다.

```js
// 괜찮음 — 단일 부정
if (!user.isBanned) return

// Bad — 부정 조건이 && 로 결합
if (!user.isBanned && !order.isCanceled) {
  proceedOrder(order)
}

// Good
if (canProceedOrder(user, order)) {
  proceedOrder(order)
}
```

### ③ 같은 객체의 여러 필드를 반복 접근할 때

조건 복잡도보다 "도메인 판정이 숨어 있는 것"이 문제다.

```js
// Bad
if (user.age >= 18 && user.purchaseCount > 3 && !user.isBanned) { ... }

// Good
if (isEligibleForDiscount(user)) { ... }
```

복잡한 배열 필터도 동일하다.

```js
// Bad
const results = items.filter(
  item => item.stock > 0 && item.price < budget && !item.isDiscontinued
)

// Good
const results = items.filter(isAvailableWithinBudget)
```

---

## 3. Guard Clause

```js
// Bad
function processOrder(order) {
  if (order) {
    if (order.isValid) {
      if (order.items.length > 0) {
        // 실제 로직
      }
    }
  }
}

// Good
function processOrder(order) {
  if (!order) return
  if (!order.isValid) return
  if (order.items.length === 0) return
  // 실제 로직
}
```

---

## 4. 함수 설계

### 중첩 2단계 초과 시 추출

```js
// Bad
function processItems(items) {
  for (const item of items) {
    if (item.isActive) {
      if (item.value > 0) { /* 로직 */ }
    }
  }
}

// Good
function processItems(items) {
  items.filter(isProcessable).forEach(processItem)
}

function isProcessable(item) {
  return item.isActive && item.value > 0
}
```

### 인자 3개 초과 → 객체로 묶기

```js
// Bad
function createUser(name, email, role, isVerified) { ... }

// Good
function createUser({ name, email, role, isVerified }) { ... }
```

---

## 5. 순수 함수와 사이드 이펙트 분리

### 저장/요청/로깅 분리

```js
// Bad — 계산 함수가 저장에 의존
function calculateTotalAndSave(order) {
  const total = calculateTotal(order)
  localStorage.setItem('total', String(total))
  return total
}

// Good
const total = calculateTotal(order)
saveTotal(total)
```

### 시간/랜덤도 사이드 이펙트 (자주 놓침)

`new Date()`, `Math.random()`, `crypto.randomUUID()`는 테스트를 어렵게 만드는 비결정적 외부 의존성이다. 함수 내부에서 생성하지 말고 주입한다.

```js
// Bad
function createOrder(items) {
  return {
    id: crypto.randomUUID(),
    createdAt: new Date(),
    items,
  }
}

// Good
function createOrder({ id, createdAt, items }) {
  return { id, createdAt, items }
}
```

---

## 6. 불변성 — 예외 (내부 임시 객체)

외부에서 받은 값은 변경하지 않는다. 하지만 함수 내부에서 새로 만든 임시 객체/배열은 명확한 목적이 있으면 변경해도 된다. 억지로 `reduce + spread`로 만들면 오히려 가독성이 떨어진다.

```js
// 허용 — 내부에서 새로 만든 임시 객체를 명확한 목적으로 변경
function groupByType(items) {
  const grouped = {}
  for (const item of items) {
    grouped[item.type] ??= []
    grouped[item.type].push(item)
  }
  return grouped
}

// 과한 적용 — 억지 불변으로 오히려 읽기 어려움
function groupByType(items) {
  return items.reduce((acc, item) => ({
    ...acc,
    [item.type]: [...(acc[item.type] ?? []), item],
  }), {})
}
```

기준: **변경 대상이 이 함수가 방금 만든 것인가?** 그렇다면 허용. 외부에서 들어온 것이면 금지.

---

## 7. 에러 핸들링

### 도메인 실패 → Result / 인프라 실패 → 런타임 흐름

```js
// 도메인 검증/파싱 → Result
function parseAge(raw) {
  const n = Number(raw)
  if (isNaN(n)) return { ok: false, error: 'Invalid age' }
  return { ok: true, value: n }
}

// 인프라 실패 → throw / query library 에러 흐름
async function fetchUser(id) {
  const res = await fetch(`/users/${id}`)
  if (!res.ok) throw new Error(`Failed to fetch user: ${res.status}`)
  return res.json()
}
```

### Result는 경계에서 해소한다

검증 이후 내부 로직에는 정상 값만 넘긴다. Result를 콜스택 전체에 전파하면 코드가 지저분해진다.

```js
// Bad — Result가 내부 로직까지 따라옴
function handleSubmit(raw) {
  const result = parseAge(raw)
  processAge(result)  // processAge가 Result 구조를 알아야 함
}

// Good — 경계에서 해소, 이후엔 정상 값만
function handleSubmit(raw) {
  const result = parseAge(raw)
  if (!result.ok) return showError(result.error)
  processAge(result.value)
}
```

### throw는 전제 조건 위반에만

```js
function getUserFromCache(id) {
  const user = cache.get(id)
  if (!user) throw new Error(`User ${id} not in cache — caller must populate cache first`)
  return user
}
```

---

## 8. 네이밍

### Boolean 접두어 예외

```js
// 원칙
const isActive = user.status === 'active'
const hasAdminPermission = role.includes('admin')

// 허용 — HTML/도메인 관례와 직접 대응
const disabled = !user.isVerified
const required = field.required
```

### 도메인 값 상수화 — 관용값 예외

비즈니스 임계값·비율은 상수로. 언어 관용값(`0`, `1`, `-1`, `''`, `[]`)은 상수화하지 않는다.

```js
// Bad — 관용값을 억지 상수화
const EMPTY_LENGTH = 0
if (items.length === EMPTY_LENGTH) return

// Good
if (items.length === 0) return                 // 관용값은 그대로
const DISCOUNT_THRESHOLD = 50_000              // 도메인 임계값은 상수
const DISCOUNT_RATE = 0.1
if (subtotal > DISCOUNT_THRESHOLD) return subtotal * (1 - DISCOUNT_RATE)
```

---

## 9. 조건문 → 데이터 구조

분기마다 반환 타입과 동작이 동일하고 케이스가 3개 이상일 때 적용한다.

```js
// Bad
function getDiscountRate(userType) {
  if (userType === 'vip') return 0.2
  if (userType === 'member') return 0.1
  return 0
}

// Good
const DISCOUNT_RATE_BY_USER_TYPE = {
  vip: 0.2,
  member: 0.1,
  guest: 0,
}

function getDiscountRate(userType) {
  return DISCOUNT_RATE_BY_USER_TYPE[userType] ?? 0
}
```

### 적용하지 않는 경우 (반례)

분기마다 하는 일이 다르면 테이블이 오히려 불명확해진다. 강제하지 않는다.

```js
// 테이블로 만들면 안 됨 — 분기마다 동작이 다름
if (userType === 'vip') {
  applyVipBenefits(user)
  notifyVipTeam(user)
} else if (userType === 'member') {
  sendWelcomeEmail(user)
}
```

---

## 10. 주석

```js
// Bad — WHAT 주석 (코드가 이미 말해줌)
// users 중 active 상태인 것만 필터링
const activeUsers = users.filter(u => u.isActive)

// Good — WHY 주석 (숨겨진 제약, 함정, 외부 의존성 이유)
// Stripe webhook은 동일 이벤트를 중복 전송할 수 있으므로 idempotency key로 중복 제거
const processed = await deduplicateByIdempotencyKey(events)
```
