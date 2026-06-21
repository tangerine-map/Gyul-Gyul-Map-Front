# TypeScript Type System — Patterns & Exceptions

`rules/typescript.md`의 각 규칙에 대한 상세 예시, 예외, 반례, 적용 기준.
규칙이 애매하게 느껴지거나 경계 케이스를 판단할 때 이 문서를 참고한다.
섹션 번호는 `rules/typescript.md`와 1:1 대응한다.

> ⚠️ **번호 결합 주의:** 이 문서의 §번호와 `review/typescript-review.md`의 TR항목은
> `rules/typescript.md`의 섹션 순서에 묶여 있다. rules의 섹션 순서를 바꾸면
> 세 파일을 함께 갱신해야 참조가 깨지지 않는다.

---

## 1. 타입은 의도를 드러내는 문서다

타입 이름만 읽어도 값의 의도를 알 수 있어야 한다. 구현 디테일은 추론에 맡긴다.

```ts
// Bad
function process(id: string, data: Record<string, unknown>): Promise<unknown>

// Good
function processOrder(orderId: OrderId, payload: CreateOrderPayload): Promise<OrderResult>
```

---

## 2. 지역 변수는 추론, 공개 API는 반환 타입 명시

지역 변수는 추론을 우선한다. 공개 API는 반환 타입을 명시한다 — 의도치 않은 API 표면 변경을 막고, 타입 에러가 구현 안쪽이 아니라 시그니처에서 잡힌다.

기준은 `export` 여부가 아니라 **여러 모듈에서 소비되는가**이다. 파일 내부에서만 쓰이는 함수나 반환 타입이 관례적으로 명확한 React 컴포넌트/훅은 프로젝트 관례를 따른다.

```ts
// Bad — 지역 변수에 불필요한 명시
const count: number = 0
const items: string[] = ['a', 'b']

// Good — 지역 변수는 추론
const count = 0
const items = ['a', 'b']

// Good — 여러 모듈에서 소비되는 공개 API는 반환 타입 명시
export function parseUser(raw: unknown): Result<User> { ... }
```

---

## 3. 불가능한 상태는 Discriminated Union으로 배제한다

```ts
// Bad — isLoading true + error 존재 같은 모순 상태가 허용됨
type State = {
  isLoading: boolean
  error: Error | null
  data: User | null
}

// Good — 각 상태가 명확히 분리됨
type State =
  | { status: 'idle' }
  | { status: 'loading' }
  | { status: 'success'; data: User }
  | { status: 'error'; error: Error }
```

---

## 4. 데이터에서 타입을 유도하는 적용 조건

타입만 필요하면 union 리터럴로 충분하다. 굳이 const 객체로 만들지 않는다.
순회·룩업 등 **런타임 값도 같이 필요할 때만** 데이터에서 유도한다.

```ts
// Good — 타입만 필요하면 이걸로 충분
type UserStatus = 'active' | 'inactive' | 'banned'

// Good — 런타임에 값 목록/룩업이 필요할 때만 데이터에서 유도
const USER_STATUS = {
  ACTIVE: 'active',
  INACTIVE: 'inactive',
  BANNED: 'banned',
} as const

type UserStatus = (typeof USER_STATUS)[keyof typeof USER_STATUS]
```

판단 기준: **이 값들을 런타임에 순회하거나 룩업해야 하는가?** 아니라면 union 리터럴이 가볍고 낫다.

---

## 5. type vs interface

> 이 규칙은 TypeScript의 절대 원칙이 아니라 **프로젝트 일관성을 위한 선택**이다.

기본은 `type`. 다음 세 경우에만 `interface`를 쓴다.

- `class implements` 대상
- 선언 병합 / 라이브러리 타입 확장
- 외부 consumer가 구현해야 하는 플러그인/어댑터/Repository 계약

```ts
// 기본 — type
type User = { id: UserId; name: string; status: UserStatus }

// 구현 계약 — interface
interface Repository<TEntity> {
  findById(id: string): Promise<TEntity | null>
  save(entity: TEntity): Promise<TEntity>
}
```

---

## 6. 타입 단언(as)

`as`는 "값이 이 타입이라고 강제로 믿게" 만든다. 외부/`unknown` 데이터를 검증 없이 단언하면 런타임에 무너진다.

```ts
// Bad — 검증 없이 강제 단언
const user = response as User

// Good — 런타임 검증
const user = UserSchema.parse(response)

// Good — 타입 가드
if (isUser(response)) { ... }
```

### as const / satisfies는 다르다

`as const`는 금지 대상이 아니다. 객체 리터럴/설정값에는 `satisfies`가 더 맞다 — `as`가 값을 강제로 믿게 만드는 쪽이라면, `satisfies`는 값이 타입을 만족하는지 **검사하면서** 리터럴 타입도 보존한다.

```ts
// Good — satisfies (as ApiConfig 대신)
const config = {
  retryCount: 3,
  timeoutMs: 5000,
} satisfies ApiConfig
```

### 경계 예외

DOM API·서드파티 라이브러리·테스트처럼 타입 시스템이 표현하지 못하는 경계에서는 좁은 범위의 단언을 허용한다. 단, 단언 직전에 근거가 있어야 하고, 가능하면 `instanceof`/가드로 좁힌다.

```ts
// 가능하면 — instanceof로 좁힘
if (!(event.currentTarget instanceof HTMLButtonElement)) return
const button = event.currentTarget

// 불가능할 때만 — 좁은 범위 단언
const button = event.currentTarget as HTMLButtonElement
```

---

## 7. non-null assertion(!)

```ts
// Bad
user!.name

// Good
if (!user) return
user.name
```

guard, narrowing, union에서 null 제거로 해결하고, 그게 불가능할 때만 `!`를 쓴다.

---

## 8. any 대신 unknown + guard/parse

외부 입력, catch 블록, JSON 파싱에서는 `any`가 아니라 `unknown`으로 받는다. 그리고 `unknown`은 가드/parse로 좁히지, `as`로 단언하지 않는다(§6).

```ts
// Bad
function parse(raw: any) {
  return raw.value
}

// Good — 타입 가드 헬퍼로 좁힘
function hasValue(raw: unknown): raw is { value: unknown } {
  return typeof raw === 'object' && raw !== null && 'value' in raw
}

function parse(raw: unknown): string {
  if (!hasValue(raw)) {
    throw new Error('Invalid input shape')
  }
  return String(raw.value)
}
```

---

## 9. readonly로 불변성 표현

읽기 전용 데이터는 `readonly`로 표현한다. `javascript.md`의 "외부에서 받은 값은 변경하지 않는다"를 타입 레벨에서 보강한다. 전역 강제는 아니다 — 외부에서 받은 배열/객체를 변경하지 않는 함수에 고려한다.

```ts
type User = {
  readonly id: UserId
  name: string
}

function sum(items: readonly number[]): number {
  return items.reduce((acc, item) => acc + item, 0)
}
```

---

## 10. Utility Type 우선

기존 타입의 부분집합·제외·선택값 변형은 새로 복사하지 말고 `Pick`/`Omit`/`Partial`/`Required`를 먼저 고려한다. 원본이 바뀌면 변형도 따라간다.

```ts
// Bad — User와 중복, 원본 변경 시 동기화 누락
type UserSummary = {
  id: UserId
  name: string
}

// Good
type UserSummary = Pick<User, 'id' | 'name'>
```

### 과용 반례

Utility Type을 겹쳐서 타입 퍼즐이 되면 오히려 새 타입 명시가 낫다.

```ts
// Bad — 읽을 수 없는 타입 퍼즐
type FormValue = Partial<Omit<Pick<User, 'id' | 'name' | 'email'>, 'id'>>

// Good — 차라리 명시
type FormValue = {
  name?: string
  email?: string
}
```

---

## 11. Branded Type — 혼동 위험 + 생성 지점

모든 ID를 Branded Type으로 만들지 않는다. `UserId`/`OrderId`/`AssetId`처럼 같은 `string`/`number`지만 자리를 바꿔 넣으면 버그가 되는 값에만 고려한다.

```ts
type UserId = string & { readonly __brand: 'UserId' }
type OrderId = string & { readonly __brand: 'OrderId' }

function getOrder(userId: UserId, orderId: OrderId) { ... }
```

### 생성 지점을 한 곳에 모은다

Branded Type은 결국 어디선가 단언이 필요하다. 생성 경계를 명시하지 않으면 `as UserId`가 코드 전체에 퍼진다. 변환 함수 한 곳에 단언을 모은다.

```ts
// Good — 단언이 이 함수 한 곳에만 존재
function toUserId(value: string): UserId {
  return value as UserId
}

// 나머지 코드는 toUserId()를 거치고, as UserId를 직접 쓰지 않는다
```

---

## 12. 제네릭 파라미터 이름

문맥이 충분하면 `T`/`K`/`V`로 충분하다 (`Array<T>`, `Map<K, V>`가 자연스럽다). 파라미터의 역할이 중요한 경우에만 의미 있는 이름을 쓴다.

```ts
// 문맥이 충분 — 단일 문자로 충분
function first<T>(arr: T[]): T | undefined

// 역할이 중요 — 의미 있는 이름
function map<TItem, TResult>(arr: TItem[], fn: (item: TItem) => TResult): TResult[]
```

---

## 13. 타입/인터페이스 네이밍

```ts
// Bad
interface IUserRepository { ... }
type TOrderStatus = ...

// Good
interface UserRepository { ... }
type OrderStatus = ...
```
