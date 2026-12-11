---
name: typescript
description: >-
  Write and review TypeScript code. Use when a task touches a `.ts`, `.tsx`, `.mts`, or `.cts`
  file, a `tsconfig.json`, or TypeScript lint and format configuration.
on_files: ['**/*.ts', '**/*.tsx', '**/*.mts', '**/*.cts', '**/tsconfig*.json']
user_invocable: false
---

# TypeScript

## Lints and safety

- **Shared config**: keep ESLint and Prettier rules in project config files so tooling enforces them without duplicating options in prose. Repositories using the shared preset install and extend [`@hakula139/eslint-config`](https://github.com/hakulab/eslint-config). Verify changes with `tsc --noEmit` and `eslint --max-warnings=0`.
- **Suppressions**: refactor types, signatures, or control flow before suppressing a diagnostic. When a suppression is genuinely justified, use `// eslint-disable-next-line <rule> -- <reason>`. Never use `// @ts-ignore`, and reserve `// @ts-expect-error -- <reason>` for negative type tests.
- **Type safety**: ban `any`, accepting `unknown` at untrusted boundaries and narrowing with runtime validation or type guards. Avoid non-null assertions (`!`) and unsafe `as` casts, using `satisfies`, type predicates, and control-flow narrowing to prove types.
- **Discarded promises**: await, return, or handle every promise. Mark an intentionally discarded promise with `void expr` and add a brief comment when the intent is non-obvious.

## Compiler baseline

Enable these `tsconfig.json` options (`erasableSyntaxOnly` requires TypeScript 5.8 and later).

| Category                   | Options                                                                                                  | Purpose                                                                                         |
| -------------------------- | -------------------------------------------------------------------------------------------------------- | ----------------------------------------------------------------------------------------------- |
| Type checking              | `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noPropertyAccessFromIndexSignature` | Guard nullability, indexed access, explicit `undefined`, and bracket access on index signatures |
| Control flow and overrides | `noFallthroughCasesInSwitch`, `noImplicitReturns`, `noImplicitOverride`                                  | Require explicit switch breaks, returns, and `override` annotations                             |
| Modules                    | `verbatimModuleSyntax`, `isolatedModules`, `moduleDetection: "force"`, `noUncheckedSideEffectImports`    | Keep module boundaries, single-file transpilation, and side-effect imports explicit             |
| Erasable syntax            | `erasableSyntaxOnly`                                                                                     | Disallow `enum` (including `const enum`), parameter properties, and runtime `namespace`         |

## Modules and imports

- **Type-only boundaries**: keep type-only imports and exports separate from value imports and exports so erasable type syntax strips cleanly without side effects.
- **Import groups**: group `node:` builtins, external packages, internal aliases, and relative imports with a blank line between groups, following the repository's ESLint config for sorting within each group.
- **Barrels and exports**: expose module and package boundaries through `index.ts` barrels, importing concrete sibling files directly inside a module when a barrel would create a cycle. Use named exports by default, reserving default exports for frameworks or config files that require them.

## Types and data

- **Immutability and precision**: use `readonly` and `readonly T[]` for immutable inputs and config, `satisfies` to validate object literals without widening their inferred types, and `as const` objects with derived union types to model closed sets.
- **Boundary annotations**: annotate return types on exported and public functions and library boundaries so declarations stay compatible with `isolatedDeclarations`, letting trivial internal helpers rely on inference.

## Errors

- **Thrown values**: throw only `Error` instances or custom `Error` subclasses that pass `{ cause }`, and narrow `catch (error)` from `unknown`.
- **Expected failures**: represent expected domain failures with discriminated-union result types (`{ ok: true; value: T } | { ok: false; error: E }`), reserving `throw` for unrecoverable errors and boundary violations.

## Layout

- **One-line-diff objects**: write multi-field object literals and object types with a newline after `{` so Prettier preserves one entry per line, letting the repository's Prettier config wrap other expressions.

## Testing

- **Whole-shape assertions**: assert full expected objects with `toStrictEqual` so missing, unexpected, or extra `undefined`-valued properties fail the test under `exactOptionalPropertyTypes`.
- **Type tests**: verify type contracts with `expectTypeOf` or reasoned `// @ts-expect-error -- <reason>` assertions.
