# TypeScript Type System Rules

**타입은 구현을 설명하는 도구가 아니라, 도메인 제약과 의도를 컴파일 타임에 표현하는 도구다.**
아래 규칙은 모두 이 한 문장에서 나온다. 타입이 의도를 드러내고, 불가능한 상태를 막고, 우회(`as`/`!`/`any`)를 줄이는 방향이면 맞다.

- 로직 설계 규칙(함수, 불변성, 에러 핸들링, 네이밍, 주석) → `../rules/javascript.md`
- 상세 예시·예외·반례·적용 기준 → `../docs/typescript-patterns.md`
- diff/커밋 리뷰 기준표 → `../review/typescript-review.md`

> **판단이 애매하면 `docs/typescript-patterns.md`를 연다.**
> 특히: 데이터에서 타입 유도 적용조건 · `as` 경계 예외(DOM/서드파티/테스트) · `satisfies` vs `as` · Branded Type 생성 지점 · Utility Type 과용 반례.

---

## 1. 타입은 의도를 드러내는 문서다

타입 이름만 읽어도 값의 의도를 알 수 있어야 한다. 구현 디테일은 추론에 맡긴다.

```ts
function process(id: string, data: Record<string, unknown>): Promise<unknown>   // Bad
function processOrder(orderId: OrderId, payload: CreateOrderPayload): Promise<OrderResult>  // Good
```

## 2. 지역 변수는 추론, 공개 API는 반환 타입 명시

- 지역 변수: 추론 우선, 명시하지 않는다.
- 공개 API(라이브러리 계약, shared 유틸처럼 **여러 모듈에서 소비되는 함수**): 반환 타입 명시.
- 기준은 `export` 여부가 아니라 "여러 모듈에서 소비되는가". 파일 내부 함수·반환 타입이 명확한 React 컴포넌트/훅은 프로젝트 관례를 따른다.

```ts
const count = 0                                          // 지역 — 추론
export function parseUser(raw: unknown): Result<User>    // 공개 API — 명시
```

## 3. 불가능한 상태는 Discriminated Union으로 배제한다

모순된 상태 조합을 타입 시스템에서 표현 불가능하게 만든다. "도메인 제약을 컴파일 타임에"의 핵심 사례.

- 트리거: 한 타입 안에 서로 연관된 boolean/null 플래그가 여러 개 (`isLoading` + `error` + `data`)

```ts
type State =
  | { status: 'loading' }
  | { status: 'success'; data: User }
  | { status: 'error'; error: Error }
```

## 4. 런타임 값과 타입이 같이 필요하면 데이터에서 타입을 유도한다

타입만 필요하면 union 리터럴로 충분하다. **순회·룩업 등 런타임 값도 같이 필요할 때만** `as const` + `typeof`로 유도한다. (→ patterns)

```ts
type UserStatus = 'active' | 'inactive' | 'banned'   // 타입만 필요 — 이걸로 충분
```

## 5. 기본은 type, interface는 계약이 필요할 때만 쓴다

> TypeScript의 절대 원칙이 아니라 **프로젝트 일관성을 위한 선택**이다.

기본은 `type`. 다음 세 경우에만 `interface`:
- `class implements` 대상
- 선언 병합 / 라이브러리 타입 확장
- 외부 consumer가 구현해야 하는 플러그인/어댑터/Repository 계약

## 6. 타입 단언(as)을 최소화한다

외부/`unknown` 데이터를 검증 없이 `as`로 단언하지 않는다. 런타임 검증(`parse`)이나 타입 가드로 좁힌다.
`as const`는 금지 대상이 아니다. 객체 리터럴/설정값엔 `satisfies`가 더 맞다. DOM/서드파티/테스트 경계 단언은 근거가 있으면 허용. (→ patterns)

```ts
const user = response as User             // Bad
const user = UserSchema.parse(response)   // Good
const config = { ... } satisfies ApiConfig // Good
```

## 7. non-null assertion(!)은 최후의 수단이다

guard / narrowing / union에서 null 제거로 해결하고, 불가능할 때만 `!`.

```ts
user!.name                          // Bad
if (!user) return; user.name        // Good
```

## 8. any 대신 unknown + guard/parse를 쓴다

외부 입력·catch·JSON 파싱은 `unknown`으로 받고 **가드/parse로 좁힌다(`as`로 단언하지 않는다, §6)**.

```ts
function parse(raw: any)      // Bad
function parse(raw: unknown)  // Good — 이후 타입 가드로 좁힘 (→ patterns)
```

## 9. 타입 레벨에서 불변성을 표현한다 (readonly)

전역 강제는 아니다. 외부에서 받은 배열/객체를 변경하지 않는 함수는 `readonly` 파라미터를 고려한다. (`javascript.md`의 "외부 입력 불변"을 타입 레벨에서 보강)

```ts
function sum(items: readonly number[]): number
```

## 10. 기존 타입의 변형은 Utility Type을 우선 고려한다

부분집합·제외·선택값 변형은 복사하지 말고 `Pick`/`Omit`/`Partial`/`Required` 먼저. 단, 겹쳐서 읽기 어려워지면 새 타입 명시도 허용. (→ patterns)

```ts
type UserSummary = Pick<User, 'id' | 'name'>   // Good
```

## 11. Branded Type은 혼동이 잦은 도메인 원시값에만 고려한다

모든 ID를 Branded로 만들지 않는다. `UserId`/`OrderId`/`AssetId`처럼 자리를 바꿔 넣으면 버그가 되는 값에만. 생성 지점을 한 곳에 모은다. (→ patterns)

## 12. 제네릭 파라미터 이름은 문맥에 맞게 쓴다

문맥 충분하면 `T`/`K`/`V` (`Array<T>`, `Map<K, V>`). 역할이 중요할 때만 의미 있는 이름.

## 13. 타입/인터페이스 네이밍 — PascalCase, `I`/`T` 접두어 없음

```ts
interface IUserRepository   // Bad
interface UserRepository    // Good
```

---

## 작성 전 자가점검 (Self-check)

코드를 **작성하기 전·작성 중** 스스로 점검하는 용도다.
커밋된 diff를 평가하는 리뷰 기준표는 `../review/typescript-review.md`를 쓴다.

- [ ] 타입 이름만 읽어도 값의 의도를 알 수 있는가?
- [ ] 지역 변수는 추론, 공개 API(여러 모듈 소비)에는 반환 타입을 명시했는가?
- [ ] 연관된 플래그 여러 개 대신 Discriminated Union으로 모순 상태를 배제했는가?
- [ ] 데이터에서 타입을 유도한 건 런타임 값도 필요한 경우인가? (아니면 union 리터럴로 충분한가?)
- [ ] 기본은 `type`, `interface`는 implements/선언 병합/구현 계약으로 한정했는가?
- [ ] 외부/`unknown` 데이터를 `as`로 단언하지 않고 parse/가드로 좁혔는가? (경계 단언엔 근거가 있는가?)
- [ ] `!`를 guard/narrowing으로 대체할 수 있지 않은가?
- [ ] `any` 대신 `unknown` + 가드/parse를 사용했는가?
- [ ] 변경하지 않는 외부 배열/객체 파라미터에 `readonly`를 고려했는가?
- [ ] 기존 타입 변형에 Utility Type을 먼저 고려했는가?
- [ ] Branded Type을 남발하지 않았는가?
- [ ] 제네릭 이름이 문맥에 맞는가? 타입/인터페이스에 `I`/`T` 접두어가 없는가?
