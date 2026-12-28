// Added for the public excerpt. In the private repository this screen is covered by Playwright
// journeys against the real API; here only the HTTP client is replaced, so the page, its
// TanStack Query hooks and the Indonesian messages run for real.
import { QueryClient, QueryClientProvider } from '@tanstack/react-query';
import { cleanup, fireEvent, render, screen, waitFor, within } from '@testing-library/react';
import { NextIntlClientProvider } from 'next-intl';
import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest';
import messages from '@/shared/i18n/messages/id-ID.json';
import type { BudgetDetail } from '../api/budgets';
import { BudgetPage } from './budget-page';

const { GET, PUT } = vi.hoisted(() => ({ GET: vi.fn(), PUT: vi.fn() }));
vi.mock('@/shared/api/client', () => ({ api: { GET, PUT } }));

const segment = (start: string, end: string, target: number | null, actual: number, status: 'closed' | 'current' | 'planned') => ({
  period: '2027-02', segment_start: start, segment_end: end, day_count: 7, target_amount: target, actual_amount: actual, status,
});

/** February 2027 after its first week: golden vector TV-002 of the budget engine. */
const february: BudgetDetail = {
  budget: {
    id: '00000000-0000-4000-8000-000000000001', period: '2027-02', period_start: '2027-02-01', period_end: '2027-02-28',
    amount: 2_000_000, currency: 'IDR', current_revision: 1, updated_at: '2027-01-20T00:00:00Z',
  },
  actual_amount: 450_000,
  remaining_amount: 1_550_000,
  utilization_percent: 22.5,
  segments: [
    segment('2027-02-01', '2027-02-07', 500_000, 450_000, 'closed'),
    segment('2027-02-08', '2027-02-14', 516_667, 0, 'current'),
    segment('2027-02-15', '2027-02-21', 516_667, 0, 'planned'),
    segment('2027-02-22', '2027-02-28', 516_666, 0, 'planned'),
  ],
};

const ok = (data: unknown) => ({ data, response: new Response(null, { status: 200 }) });
const notFound = () => ({
  error: { type: 'about:blank', title: 'Not found', status: 404, code: 'not_found', request_id: 'r1' },
  response: new Response(null, { status: 404 }),
});

/** Serves the budgets by period; a period that is not listed answers 404. */
function serve(budgets: Record<string, BudgetDetail>) {
  GET.mockImplementation(async (path: string, { params }: { params: { path: { period: string } } }) => {
    if (path.endsWith('/revisions')) return ok({ data: [] });
    const found = budgets[params.path.period];
    return found ? ok(found) : notFound();
  });
}

function show(period: string, isOwner: boolean) {
  const client = new QueryClient({ defaultOptions: { queries: { retry: false } } });
  render(
    <QueryClientProvider client={client}>
      <NextIntlClientProvider locale="id-ID" timeZone="Asia/Jakarta" messages={messages}>
        <BudgetPage householdId="h1" period={period} isOwner={isOwner} />
      </NextIntlClientProvider>
    </QueryClientProvider>,
  );
}

beforeEach(() => {
  GET.mockReset();
  PUT.mockReset();
});
afterEach(cleanup);

describe('BudgetPage', () => {
  it('shows the weekly targets, their status and an exact total', async () => {
    serve({ '2027-02': february });
    show('2027-02', true);
    const table = await screen.findByRole('table');
    expect(within(table).getAllByRole('row').slice(1, 5).map((r) => r.textContent)).toEqual([
      '1–7 Feb7 hariRp500.000Rp450.000Selesai',
      '8–14 Feb7 hariRp516.667Rp0Berjalan',
      '15–21 Feb7 hariRp516.667—Akan datang',
      '22–28 Feb7 hariRp516.666—Akan datang',
    ]);
    // 500.000 (closed) + 1.550.000 spread over the three weeks left
    expect(within(table).getByLabelText('Total target').textContent).toBe('Rp2.050.000');
  });

  it('says so when a week is not tracked, and hides editing from members', async () => {
    const [first, ...rest] = february.segments;
    serve({ '2027-02': { ...february, segments: [{ ...first!, target_amount: null }, ...rest] } });
    show('2027-02', false);
    expect(await screen.findByText('Tidak dilacak')).toBeTruthy();
    expect(screen.queryByRole('button', { name: 'Ubah' })).toBeNull();
  });

  it('starts a new month from last month’s amount and sends integer rupiah (AC-015-2)', async () => {
    serve({ '2027-02': february });
    PUT.mockResolvedValue(ok({ ...february, budget: { ...february.budget, period: '2027-03', amount: 2_500_000 } }));
    show('2027-03', true);
    fireEvent.click(await screen.findByRole('button', { name: 'Atur anggaran (usul: Rp2.000.000)' }));
    const input = screen.getByLabelText('Anggaran bulan ini') as HTMLInputElement;
    expect(input.value).toBe('2000000');
    fireEvent.change(input, { target: { value: '2,5jt' } });
    fireEvent.click(screen.getByRole('button', { name: 'Simpan' }));
    expect(await screen.findByText('Anggaran disimpan.')).toBeTruthy();
    expect(PUT.mock.calls[0]?.[1]).toMatchObject({
      params: { path: { householdId: 'h1', period: '2027-03' } },
      body: { amount: 2_500_000, reason: null },
    });
  });

  it('explains an invalid amount next to the field and sends nothing', async () => {
    serve({});
    show('2027-02', true);
    fireEvent.click(await screen.findByRole('button', { name: 'Atur anggaran' }));
    const input = screen.getByLabelText('Anggaran bulan ini');
    fireEvent.change(input, { target: { value: 'dua juta' } });
    fireEvent.click(screen.getByRole('button', { name: 'Simpan' }));
    await waitFor(() => expect(input.getAttribute('aria-invalid')).toBe('true'));
    expect(screen.getByText('Isi anggaran 0 sampai Rp1 triliun, mis. 2jt.')).toBeTruthy();
    expect(PUT).not.toHaveBeenCalled();
  });
});
