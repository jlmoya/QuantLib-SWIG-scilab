# Scilab `list` of external objects (`_EObj`) <-> `std::vector<ext::shared_ptr<T>>`

Phase-2a Task 5 investigation, Scilab 2026.1.0, external_objects framework.

## Summary of findings

| Path | Mechanism | Result |
|------|-----------|--------|
| List arg to a **method** (framework invoke) | `ScilabObjects::getArgumentId` -> `wrapper.wrapList(len, ids)` | **BROKEN**: ids are all 0 |
| List arg to a **gateway** (constructor / free fn) | read the list directly with `getListItemAddress` + `ScilabObjects::getExternalId` | **WORKS** |
| List **return** from a method (framework unwrap) | `ScilabObjects::unwrap` -> `isunwrappable` -> `VariableType` | **IMPOSSIBLE**: no list `VariableType`, no `unwrapList` |

## Details

### 1. Method-arg path (automatic framework wrapping) — BROKEN

When a method is invoked on an `_EObj` (e.g. `sc.addAll(list(c1,r1))`), the framework
processes each argument with `org_modules_external_objects::ScilabObjects::getArgumentId`.
For a `list` argument it:

1. `getListItemNumber(pvApiCtx, listAddr, &n)`
2. for each item: `getListItemAddress(pvApiCtx, listAddr, k, &itemAddr)`
3. **recursively** calls `getArgumentId(itemAddr, ..., isRef=false, isClass=false, ...)`
4. calls `wrapper.wrapList(n, ids)` with the collected ids.

The fatal detail (verified by disassembly of `libsciexternal_objects.2026.dylib`,
`getArgumentId` at file-offset 0x61c4): the recursive call at 0x64ac sets
`w2 = 0` and `w3 = 0`, i.e. **`isRef=false, isClass=false` are hardcoded**. With
`isClass=false`, an `_EObj` (mlist, scilab type 17) element does NOT take the
external-object extraction branch (`cbz w25, ...` at 0x6244) and falls through the
numeric/string jump table, which does not match an mlist, so it wraps to id **0**.

Empirically, our `OOWrapper::wrapList` received `len=2: id=0 id=0` — the element
object ids are lost. There is no environment/wrapper hook to change this; it is
internal to `getArgumentId`.

### 2. Gateway path (manual read in a `sci_*` function) — WORKS

A per-function gateway (which is what SWIG emits for **constructors**, e.g.
`sci_new_Scene`, and free functions) owns `pvApiCtx` and can read the list itself:

```cpp
int* laddr=0; getVarAddressFromPosition(pvApiCtx, pos, &laddr);
if (!isListType(pvApiCtx, laddr)) { /* error */ }
int n=0; getListItemNumber(pvApiCtx, laddr, &n);
for (int k=1; k<=n; ++k) {
    int* iaddr=0; getListItemAddress(pvApiCtx, laddr, k, &iaddr);
    int objId = ScilabObjects::getExternalId(iaddr, pvApiCtx);   // real store id!
    ext::shared_ptr<void> raw = env.store().get(objId).obj;
    vec.push_back(ext::static_pointer_cast<T>(raw));
}
```

Verified: a probe gateway `scene_from_list(list(c1, r1))` returned the real store ids
(`objId=1`, `objId=2`, both valid), built the object, and `sc.totalArea()` = 9.14159.
`ScilabObjects::getExternalId` is the api call that turns an `_EObj` mlist address into
the environment store id.

**api_scilab list calls used (arg-read in a gateway):**
`isListType`, `getListItemNumber`, `getListItemAddress`, `ScilabObjects::getExternalId`.

### 3. Return path (method returns a list) — IMPOSSIBLE via invoke

The invoke result flows through `ScilabObjects::unwrap(idObj,pos,envId,pvApiCtx)`
(offset 0x59a8), which switches on `isunwrappable(id)` -> a `VariableType`
(`ExternalObjects.h`). The enum has **no list type** (only Single/Row/Mat of
double/string/bool/char/int/.../complex) and the wrapper has **no `unwrapList`**.
A `Nothing` result is turned into exactly **one** `_EObj`. So a method that returns
`vector<shared_ptr<T>>` returns a single (malformed) `_EObj`, not a list — confirmed:
`sh = sc.shapes(); size(sh)` raised "Function not defined ... %_EObj_size".

A list return would have to be built in a gateway with `createListInList` /
`createMListInList` + `createEnvironmentObjectAtPos`-style per-element minting, NOT
through the framework invoke/unwrap machinery.

## Implication for Part B (the curve)

`PiecewiseFlatForward(refDate, vector<shared_ptr<RateHelper>>, dayCounter)` is a
**constructor** — it is emitted as a `sci_new_PiecewiseFlatForward` gateway. The
working gateway path (section 2) applies: the curve's `vector<shared_ptr<RateHelper>>`
arg can be marshalled from a Scilab `list(helper1, helper2, ...)` by reading the list
directly in the constructor gateway. The strongly-preferred list approach IS viable
for the curve. The variadic `addHelper(h)` fallback is NOT needed.

What is NOT supported (and not needed for the curve): a list arg to an ordinary
**method** (framework invoke), and a list **return** from a method.

## What was implemented in this task

- Runtime (`scilaboo_runtime.hxx`): `OOSlot::VecObj` kind + `putVecObj`/`getVecObj`,
  and `OOWrapper::wrapList` (kept as a best-effort collector; unusable for objects in
  this framework version due to the hardcoded `isClass=false` recursion).
- Backend (`scilab.cxx`): `ooTypeCategory` recognizes `std::vector<shared_ptr<X>>`
  (category `vecobj`, with balanced-bracket element-type extraction `ooVecSharedPtrInner`),
  and the method thunk emits `swigOOargVecObj<X>` / `swigOOputVecObj<X>`. These compile
  and are correct C++, but the **method** invoke path cannot deliver/return them; the
  list-as-constructor-arg path (Part B) must be wired into the constructor gateway
  emitter (`constructorHandler`), not the method thunk.
