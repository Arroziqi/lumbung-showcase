/**
 * EXCERPT: trimmed from the file openapi-typescript generates from the private OpenAPI 3.1
 * contract. Only the three operations the budgeting feature calls, and the types they use, are kept.
 */

export interface paths {
    "/households/{householdId}/budgets/{period}": {
        parameters: {
            query?: never;
            header?: never;
            path: {
                householdId: components["parameters"]["HouseholdId"];
                /**
                 * @description The budget period (ADR-0031): its start date `YYYY-MM-DD`, or `YYYY-MM` for a period
                 *     that starts on the 1st of that month (start day 1; the MVP 1 form). A date that does
                 *     not start one of the household's periods is 422 `not_period_start`.
                 */
                period: components["parameters"]["Period"];
            };
            cookie?: never;
        };
        /**
         * Budget of a period with reconciled segments
         * @description Any member. Pending rollovers run first, under the budget's row lock (ADR-0007,
         *     budget engine §4.4). `actual_amount` is the period's spending so far;
         *     `utilization_percent` = actual ÷ amount × 100, rounded half up to 1 decimal.
         */
        get: operations["getBudget"];
        /**
         * Create or change the budget of a period (owner)
         * @description Create → initial allocation (BR-006). Change → revision + future rebalance (BR-007).
         *     Same amount → no revision. The period starts at most 12 months after the current
         *     period's start (422 field code `period_too_far`); past periods may be changed but
         *     their frozen targets stay. A transition period is budgeted like any period (BR-033).
         */
        put: operations["putBudget"];
        post?: never;
        delete?: never;
        options?: never;
        head?: never;
        patch?: never;
        trace?: never;
    };
    "/households/{householdId}/budgets/{period}/revisions": {
        parameters: {
            query?: never;
            header?: never;
            path: {
                householdId: components["parameters"]["HouseholdId"];
                /**
                 * @description The budget period (ADR-0031): its start date `YYYY-MM-DD`, or `YYYY-MM` for a period
                 *     that starts on the 1st of that month (start day 1; the MVP 1 form). A date that does
                 *     not start one of the household's periods is 422 `not_period_start`.
                 */
                period: components["parameters"]["Period"];
            };
            cookie?: never;
        };
        /** Revision history of the monthly budget, newest first */
        get: operations["listBudgetRevisions"];
        put?: never;
        post?: never;
        delete?: never;
        options?: never;
        head?: never;
        patch?: never;
        trace?: never;
    };
}
export type webhooks = Record<string, never>;
export interface components {
    schemas: {
        /**
         * Format: int64
         * @description Integer IDR.
         */
        Money: number;
        /**
         * Format: int64
         * @description Integer IDR, may be negative (e.g. remaining budget, difference).
         */
        SignedMoney: number;
        /**
         * @description A budget period (ADR-0031, BR-032): `YYYY-MM` when the period is exactly that
         *     calendar month, otherwise its start date `YYYY-MM-DD`.
         * @example 2026-11
         * @example 2026-11-25
         */
        PeriodKey: string;
        /** @enum {string} */
        SegmentStatus: "closed" | "current" | "planned";
        Problem: {
            /**
             * Format: uri-reference
             * @example https://errors.pfa.app/version_conflict
             */
            type: string;
            title: string;
            status: number;
            detail?: string;
            instance?: string;
            /** @example version_conflict */
            code: string;
            request_id: string;
            errors?: {
                /** @example items[0].quantity */
                field: string;
                /** @example must_be_positive */
                code: string;
                message?: string;
            }[];
        };
        UserRef: {
            /** Format: uuid */
            id: string;
            full_name: string;
            avatar_url: string | null;
        };
        PutBudgetRequest: {
            amount: number;
            reason?: string | null;
        };
        /** @description The budget of one budget period (ADR-0031). */
        MonthlyBudget: {
            /** Format: uuid */
            id: string;
            period: components["schemas"]["PeriodKey"];
            /** Format: date */
            period_start: string;
            /** Format: date */
            period_end: string;
            amount: components["schemas"]["Money"];
            /** @constant */
            currency: "IDR";
            current_revision: number;
            /** Format: date-time */
            updated_at: string;
        };
        Segment: {
            period: components["schemas"]["PeriodKey"];
            /** Format: date */
            segment_start: string;
            /** Format: date */
            segment_end: string;
            day_count: number;
            /** @description null = untracked. */
            target_amount: components["schemas"]["Money"] | null;
            actual_amount?: components["schemas"]["Money"];
            status: components["schemas"]["SegmentStatus"];
        };
        MonthlyBudgetDetail: {
            budget: components["schemas"]["MonthlyBudget"];
            actual_amount: components["schemas"]["Money"];
            remaining_amount: components["schemas"]["SignedMoney"];
            /** @description 1 decimal; null if amount is 0. */
            utilization_percent: number | null;
            segments: components["schemas"]["Segment"][];
        };
        BudgetRevision: {
            revision_number: number;
            amount: components["schemas"]["Money"];
            reason?: string | null;
            changed_by: components["schemas"]["UserRef"];
            /** Format: date-time */
            created_at: string;
        };
    };
    responses: {
        /** @description `unauthenticated` or `invalid_credentials`. */
        Unauthenticated: {
            headers: {
                [name: string]: unknown;
            };
            content: {
                "application/problem+json": components["schemas"]["Problem"];
            };
        };
        /** @description `forbidden` or `invitation_email_mismatch`. */
        Forbidden: {
            headers: {
                [name: string]: unknown;
            };
            content: {
                "application/problem+json": components["schemas"]["Problem"];
            };
        };
        /** @description `not_found` (also returned for households the caller is not a member of). */
        NotFound: {
            headers: {
                [name: string]: unknown;
            };
            content: {
                "application/problem+json": components["schemas"]["Problem"];
            };
        };
        /** @description `validation_failed` with `errors[]`. */
        ValidationFailed: {
            headers: {
                [name: string]: unknown;
            };
            content: {
                "application/problem+json": components["schemas"]["Problem"];
            };
        };
    };
    parameters: {
        HouseholdId: string;
        /**
         * @description The budget period (ADR-0031): its start date `YYYY-MM-DD`, or `YYYY-MM` for a period
         *     that starts on the 1st of that month (start day 1; the MVP 1 form). A date that does
         *     not start one of the household's periods is 422 `not_period_start`.
         */
        Period: components["schemas"]["PeriodKey"];
    };
    requestBodies: never;
    headers: never;
    pathItems: never;
}
export type $defs = Record<string, never>;
export interface operations {
    getBudget: {
        parameters: {
            query?: never;
            header?: never;
            path: {
                householdId: components["parameters"]["HouseholdId"];
                /**
                 * @description The budget period (ADR-0031): its start date `YYYY-MM-DD`, or `YYYY-MM` for a period
                 *     that starts on the 1st of that month (start day 1; the MVP 1 form). A date that does
                 *     not start one of the household's periods is 422 `not_period_start`.
                 */
                period: components["parameters"]["Period"];
            };
            cookie?: never;
        };
        requestBody?: never;
        responses: {
            /** @description Budget detail. */
            200: {
                headers: {
                    [name: string]: unknown;
                };
                content: {
                    "application/json": components["schemas"]["MonthlyBudgetDetail"];
                };
            };
            401: components["responses"]["Unauthenticated"];
            404: components["responses"]["NotFound"];
            422: components["responses"]["ValidationFailed"];
        };
    };
    putBudget: {
        parameters: {
            query?: never;
            header?: never;
            path: {
                householdId: components["parameters"]["HouseholdId"];
                /**
                 * @description The budget period (ADR-0031): its start date `YYYY-MM-DD`, or `YYYY-MM` for a period
                 *     that starts on the 1st of that month (start day 1; the MVP 1 form). A date that does
                 *     not start one of the household's periods is 422 `not_period_start`.
                 */
                period: components["parameters"]["Period"];
            };
            cookie?: never;
        };
        requestBody: {
            content: {
                "application/json": components["schemas"]["PutBudgetRequest"];
            };
        };
        responses: {
            /** @description Changed or unchanged. */
            200: {
                headers: {
                    [name: string]: unknown;
                };
                content: {
                    "application/json": components["schemas"]["MonthlyBudgetDetail"];
                };
            };
            /** @description Created. */
            201: {
                headers: {
                    [name: string]: unknown;
                };
                content: {
                    "application/json": components["schemas"]["MonthlyBudgetDetail"];
                };
            };
            401: components["responses"]["Unauthenticated"];
            403: components["responses"]["Forbidden"];
            404: components["responses"]["NotFound"];
            422: components["responses"]["ValidationFailed"];
        };
    };
    listBudgetRevisions: {
        parameters: {
            query?: never;
            header?: never;
            path: {
                householdId: components["parameters"]["HouseholdId"];
                /**
                 * @description The budget period (ADR-0031): its start date `YYYY-MM-DD`, or `YYYY-MM` for a period
                 *     that starts on the 1st of that month (start day 1; the MVP 1 form). A date that does
                 *     not start one of the household's periods is 422 `not_period_start`.
                 */
                period: components["parameters"]["Period"];
            };
            cookie?: never;
        };
        requestBody?: never;
        responses: {
            /** @description Revisions, newest first. */
            200: {
                headers: {
                    [name: string]: unknown;
                };
                content: {
                    "application/json": {
                        data: components["schemas"]["BudgetRevision"][];
                    };
                };
            };
            401: components["responses"]["Unauthenticated"];
            404: components["responses"]["NotFound"];
            422: components["responses"]["ValidationFailed"];
        };
    };
}
