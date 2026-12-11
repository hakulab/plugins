---
name: typescript
description: >-
  Write and review TypeScript code. Use when a task touches a `.ts`, `.tsx`, `.mts`, or `.cts`
  file, a `tsconfig.json`, or TypeScript lint and format configuration.
---

# TypeScript

## Compiler and lints

- **Compiler baseline**: enable `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noImplicitOverride`, `noPropertyAccessFromIndexSignature`, `noFallthroughCasesInSwitch`, and `noImplicitReturns` in `tsconfig.json`.
- **Modules and erasable syntax**: enable `verbatimModuleSyntax`, `isolatedModules`, `moduleDetection: "force"`, `noUncheckedSideEffectImports`, and `erasableSyntaxOnly` (TypeScript 5.8 and later), avoiding runtime `enum`, parameter properties, and runtime `namespace`.
- **Linting and type checking**: run `typescript-eslint` with `strictTypeChecked`, `stylisticTypeChecked`, and `parserOptions.projectService: true`, requiring zero warnings (`eslint --max-warnings=0`) alongside `tsc --noEmit`.
- **Suppressions**: refactor types, signatures, or control flow before suppressing a diagnostic. When a suppression is genuinely justified, use `// eslint-disable-next-line <rule> -- <reason>`. Never use `// @ts-ignore`, and reserve `// @ts-expect-error -- <reason>` for negative type tests.
- **Type safety**: ban `any`, accepting `unknown` at untrusted boundaries and narrowing with runtime validation or type guards. Avoid non-null assertions (`!`) and unsafe `as` casts, using `satisfies`, type predicates, and control-flow narrowing to prove types. Require exhaustive `switch` handling over unions (`switch-exhaustiveness-check`).
- **Async safety**: enforce `no-floating-promises` and `no-misused-promises` so every promise is awaited, returned, or handled. Mark an intentionally discarded promise with `void expr` and add a brief comment when the intent is non-obvious.

## Modules and imports

- **Type-only imports and exports**: separate type-only declarations with `consistent-type-imports` (`prefer: 'type-imports'`, `fixStyle: 'separate-type-imports'`), `consistent-type-exports`, `no-import-type-side-effects`, and `no-duplicate-imports` (`allowSeparateTypeImports: true`).
- **Import groups**: group `node:` builtins, external packages, internal aliases, and relative imports with a blank line between groups, placing value imports before type imports in named import lists.
- **Barrels and exports**: expose module and package boundaries through `index.ts` barrels, and import concrete sibling files directly inside a module when a barrel would create a cycle. Use named exports by default, reserving default exports for frameworks or config files that require them.

## Types and data

- **Immutability and precision**: use `readonly` and `ReadonlyArray<T>` for immutable inputs and config, `satisfies` to validate object literals without widening their inferred types, and `as const` objects with derived union types to model closed sets.
- **Naming**: use `PascalCase` for `typeLike` declarations (`interface`, `type`, `class`, and type parameters).
- **Boundary annotations**: annotate return types on exported and public functions and library boundaries so declarations stay compatible with `isolatedDeclarations`, letting trivial internal helpers rely on inference.
- **Template literals**: enforce `restrict-template-expressions` with `allowNumber: true` only, so template interpolations accept only strings and numbers.

## Errors

- **Thrown values**: throw only `Error` instances or custom `Error` subclasses that pass `{ cause }`, and narrow `catch (error)` from `unknown`.
- **Expected failures**: represent expected domain failures with discriminated-union result types (`{ ok: true; value: T } | { ok: false; error: E }`), reserving `throw` for unrecoverable errors and boundary violations.

## Formatting and layout

- **Prettier baseline**: configure Prettier in project files so every invocation shares the same settings (`printWidth: 100`, `singleQuote: true`, `quoteProps: "consistent"`, `tabWidth: 2`, and `trailingComma: "all"`).
- **One-line-diff layout**: write multi-field objects, config maps, and extensible option bags with a newline after `{` so Prettier preserves one entry per line with trailing commas. Split multi-member unions and intersections, chained calls, multi-clause conditions, and large destructuring lists across lines.
- **Control-flow braces**: always brace control-flow blocks (`curly`).

## Testing

- **Whole-shape assertions**: assert full expected objects with `toEqual` or `toStrictEqual` so unexpected or missing fields fail the test.
- **Order**: group tests in the same order as the code under test.
- **Type tests**: verify type contracts with `expectTypeOf` or reasoned `// @ts-expect-error -- <reason>` assertions.
