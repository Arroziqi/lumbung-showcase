package money

// Added for the public excerpt. In the private repository the ledger domain test reads this
// fixture; the ledger module is not published, so this test covers the part that needs only
// the kernel. The web test shared/lib/amounts.fixture.test.ts reads the same file.

import (
	"encoding/json"
	"os"
	"path/filepath"
	"testing"

	"lumbung/services/api/internal/kernel/quantity"
)

func TestAmountsFixture(t *testing.T) {
	t.Parallel()
	raw, err := os.ReadFile(filepath.Join("..", "..", "..", "..", "..", "contracts", "fixtures", "amounts.json"))
	if err != nil {
		t.Fatal(err)
	}
	var fixture struct {
		Items []struct {
			ID        string `json:"id"`
			Quantity  string `json:"quantity"`
			Basis     string `json:"basis"`
			Price     IDR    `json:"price"`
			UnitPrice IDR    `json:"unit_price"`
			Subtotal  IDR    `json:"subtotal"`
		} `json:"items"`
	}
	if err := json.Unmarshal(raw, &fixture); err != nil {
		t.Fatal(err)
	}
	if len(fixture.Items) == 0 {
		t.Fatal("no items in the fixture")
	}
	for _, it := range fixture.Items {
		t.Run(it.ID, func(t *testing.T) {
			t.Parallel()
			qty, err := quantity.Parse(it.Quantity)
			if err != nil {
				t.Fatal(err)
			}
			unit, sub := it.Price, it.Price
			if it.Basis == "unit" {
				sub = MulQty(it.Price, qty)
			} else {
				unit = DivQty(it.Price, qty)
			}
			if unit != it.UnitPrice || sub != it.Subtotal {
				t.Errorf("unit price %d, subtotal %d; want %d, %d", unit, sub, it.UnitPrice, it.Subtotal)
			}
		})
	}
}
