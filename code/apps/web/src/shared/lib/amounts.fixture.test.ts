// @vitest-environment node
// (reads the fixture from disk; jsdom would give import.meta.url a non-file scheme)
//
// Adapted for the public excerpt from features/ledger/model/amounts.parity.test.ts: the cases
// that need only shared/lib are kept, the ones that go through the (private) entry form are not.
// The Go test internal/kernel/money/amounts_fixture_test.go reads the same items.
import { readFileSync } from 'node:fs';
import { describe, expect, it } from 'vitest';
import { parseIDR } from './money';
import { computeItem, parseQty, qtyToApi } from './quantity';

interface Fixture {
  items: { id: string; quantity: string; basis: 'unit' | 'total'; price: number; unit_price: number; subtotal: number }[];
  quantities: { input: string; milli?: number; canonical?: string; error?: string; ui?: number }[];
  amount_inputs: { input: string; amount: number | null }[];
}

const fixture = JSON.parse(
  readFileSync(new URL('../../../../../contracts/fixtures/amounts.json', import.meta.url), 'utf8'),
) as Fixture;

describe('amounts.json (BR-002)', () => {
  it.each(fixture.items.map((c) => [c.id, c] as const))('item: %s', (_, c) => {
    const milli = parseQty(c.quantity);
    expect(milli).not.toBeNull();
    expect(computeItem(milli!, c.basis, c.price)).toEqual({ unitPrice: c.unit_price, subtotal: c.subtotal });
  });

  it.each(fixture.quantities.map((c) => [JSON.stringify(c.input), c] as const))('quantity %s', (_, c) => {
    const want = c.ui ?? (c.error ? null : c.milli);
    expect(parseQty(c.input)).toBe(want);
    if (!c.error) expect(qtyToApi(c.milli!)).toBe(c.canonical);
  });

  it.each(fixture.amount_inputs.map((c) => [JSON.stringify(c.input), c] as const))('amount input %s', (_, c) => {
    expect(parseIDR(c.input)).toBe(c.amount);
  });
});
