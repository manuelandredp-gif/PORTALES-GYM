// Run the dependency-free Deno validation tests under Node's TypeScript
// stripping runtime as well: node --experimental-strip-types this-file.mjs.
import test from 'node:test';
globalThis.Deno = { test };
await import('../supabase/functions/_shared/routine_validation_test.ts');
