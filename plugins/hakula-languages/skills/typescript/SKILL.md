---
name: typescript
description: >-
  Write and review TypeScript code. Use when a task touches a `.ts`, `.tsx`, `.mts`, or `.cts`
  file, a `tsconfig.json`, or TypeScript lint and format configuration.
---

# TypeScript

## Compiler and lints

- **Compiler baseline**: enable `strict`, `noUncheckedIndexedAccess`, `exactOptionalPropertyTypes`, `noImplicitOverride`, `noPropertyAccessFromIndexSignature`, `noFallthroughCasesInSwitch`, and `noImplicitReturns` in `tsconfig.json`.
- **Modules and erasable syntax**: enable `verbatimModuleSyntax`, `isolatedModules`, `moduleDetection: "force"`, `noUncheckedSideEffectImports`, and `erasableSyntaxOnly` (TypeScript 5.8 and later), avoiding `enum` declarations (including `const enum`), parameter properties, and runtime `namespace` declarations.
- **Linting and type checking**: run `typescript-eslint` with `strictTypeChecked`, `stylisticTypeChecked`, and `parserOptions.projectService: true`, requiring zero warnings (`eslint --max-warnings=0`) alongside `tsc --noEmit`.
- **Suppressions**: refactor types, signatures, or control flow before suppressing a diagnostic. When a suppression is genuinely justified, use `// eslint-disable-next-line <rule> -- <reason>`. Never use `// @ts-ignore`, and reserve `// @ts-expect-error -- <reason>` for negative type tests.
- **Type safety**: ban `any`, accepting `unknown` at untrusted boundaries and narrowing with runtime validation or type guards. Avoid non-null assertions (`!`) and unsafe `as` casts, using `satisfies`, type predicates, and control-flow narrowing to prove types. Require exhaustive `switch` handling over unions (`@typescript-eslint/switch-exhaustiveness-check`).
- **Async safety**: enforce `@typescript-eslint/no-floating-promises` and `@typescript-eslint/no-misused-promises` so every promise is awaited, returned, or handled. Mark an intentionally discarded promise with `void expr` and add a brief comment when the intent is non-obvious.

## Modules and imports

- **Type-only imports and exports**: separate type-only declarations with `@typescript-eslint/consistent-type-imports` (`prefer: 'type-imports'`, `fixStyle: 'separate-type-imports'`), `@typescript-eslint/consistent-type-exports`, `@typescript-eslint/no-import-type-side-effects`, and core ESLint's `no-duplicate-imports` (`allowSeparateTypeImports: true`).
- **Import groups**: group `node:` builtins, external packages, internal aliases, and relative imports with a blank line between groups, placing value `import` declarations before `import type` declarations within each group.
- **Barrels and exports**: expose module and package boundaries through `index.ts` barrels, and import concrete sibling files directly inside a module when a barrel would create a cycle. Use named exports by default, reserving default exports for frameworks or config files that require them.

## Types and data

- **Immutability and precision**: use `readonly` and `readonly T[]` for immutable inputs and config, `satisfies` to validate object literals without widening their inferred types, and `as const` objects with derived union types to model closed sets.
- **Naming**: configure `@typescript-eslint/naming-convention` to require `PascalCase` for `typeLike` declarations (`interface`, `type`, `class`, and type parameters).
- **Boundary annotations**: annotate return types on exported and public functions and library boundaries so declarations stay compatible with `isolatedDeclarations`, letting trivial internal helpers rely on inference.
- **Template literals**: enforce `@typescript-eslint/restrict-template-expressions` so template interpolations accept only strings and numbers. Because overriding the rule after `strictTypeChecked` replaces its options object and resets omitted boolean flags to `true`, pass `allowNumber: true` alongside `allowAny: false`, `allowBoolean: false`, `allowNever: false`, `allowNullish: false`, and `allowRegExp: false`, plus `allow: []` when built-in types such as `Error`, `URL`, and `URLSearchParams` should also be rejected.

## Errors

- **Thrown values**: throw only `Error` instances or custom `Error` subclasses that pass `{ cause }`, and narrow `catch (error)` from `unknown`.
- **Expected failures**: represent expected domain failures with discriminated-union result types (`{ ok: true; value: T } | { ok: false; error: E }`), reserving `throw` for unrecoverable errors and boundary violations.

## Formatting and layout

- **Prettier baseline**: configure Prettier in project files so every invocation shares the same settings (`printWidth: 100`, `singleQuote: true`, `quoteProps: "consistent"`, `tabWidth: 2`, and `trailingComma: "all"`).
- **One-line-diff layout**: write multi-field object literals, object types, and interfaces with a newline after `{` so Prettier preserves one entry per line with trailing commas, and let Prettier wrap unions, intersections, chained calls, multi-clause conditions, and destructuring at `printWidth: 100`.
- **Control-flow braces**: always brace control-flow blocks (`curly`).

## Testing

- **Whole-shape assertions**: assert full expected objects with `toStrictEqual` so missing, unexpected, or extra `undefined`-valued properties fail the test under `exactOptionalPropertyTypes`.
- **Type tests**: verify type contracts with `expectTypeOf` or reasoned `// @ts-expect-error -- <reason>` assertions.
