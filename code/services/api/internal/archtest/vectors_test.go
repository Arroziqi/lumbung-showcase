package archtest

import (
	"fmt"
	"go/ast"
	"go/parser"
	"go/token"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"testing"
)

// The spec tables that define golden vectors: TV for the budget engine, PV for the entry parser.
var vectorSpecs = []string{
	"docs/04-domain/budget-engine.md",
	// excerpt: the private repository also lists docs/02-requirements/srs-mvp2.md (PV, parser vectors).
}

var (
	vectorRow = regexp.MustCompile(`(?m)^\|\s*((?:TV|PV)-C?\d+)\s*\|`)
	vectorRef = regexp.MustCompile(`(TV|PV)[-_]?(C?\d+)`)
)

// definedVectors returns the IDs that have their own table row in a spec document.
func definedVectors(doc string) []string {
	var ids []string
	for _, m := range vectorRow.FindAllStringSubmatch(doc, -1) {
		ids = append(ids, m[1])
	}
	return ids
}

// testedVectors adds the IDs named by a test function or a string in it (a case or subtest
// name). Comments do not count: a mention is not a test.
func testedVectors(filename string, src any, into map[string]bool) error {
	f, err := parser.ParseFile(token.NewFileSet(), filename, src, parser.SkipObjectResolution)
	if err != nil {
		return err
	}
	add := func(s string) {
		for _, m := range vectorRef.FindAllStringSubmatch(s, -1) {
			into[m[1]+"-"+m[2]] = true
		}
	}
	ast.Inspect(f, func(n ast.Node) bool {
		switch n := n.(type) {
		case *ast.FuncDecl:
			add(n.Name.Name)
		case *ast.BasicLit:
			if n.Kind == token.STRING {
				add(n.Value)
			}
		}
		return true
	})
	return nil
}

// vectorProblems lists vectors defined twice, never tested, or tested but not in a spec.
func vectorProblems(defined []string, tested map[string]bool) []string {
	var out []string
	seen := map[string]bool{}
	for _, id := range defined {
		if seen[id] {
			out = append(out, fmt.Sprintf("%s is defined twice in the specs", id))
			continue
		}
		seen[id] = true
		if !tested[id] {
			out = append(out, fmt.Sprintf("%s is in the specs but no Go test names it", id))
		}
	}
	for id := range tested {
		if !seen[id] {
			out = append(out, fmt.Sprintf("%s is named by a Go test but is not in the specs", id))
		}
	}
	slices.Sort(out)
	return out
}

// Expected numbers live in the specs, so every golden vector needs a test and every vector a
// test names needs a spec row (testing strategy §3).
func TestGoldenVectorsAreTested(t *testing.T) {
	t.Parallel()
	api := filepath.Join("..", "..")
	repo := filepath.Join(api, "..", "..")
	var defined []string
	for _, p := range vectorSpecs {
		doc, err := os.ReadFile(filepath.Join(repo, filepath.FromSlash(p)))
		if err != nil {
			t.Fatal(err)
		}
		ids := definedVectors(string(doc))
		if len(ids) == 0 {
			t.Fatalf("%s: no vector rows found; did the table format change?", p)
		}
		defined = append(defined, ids...)
	}
	tested := map[string]bool{}
	err := filepath.WalkDir(api, func(p string, d fs.DirEntry, err error) error {
		// This file names made-up IDs to test the check itself.
		if err != nil || d.IsDir() || !strings.HasSuffix(p, "_test.go") || d.Name() == "vectors_test.go" && filepath.Base(filepath.Dir(p)) == "archtest" {
			return err
		}
		return testedVectors(p, nil, tested)
	})
	if err != nil {
		t.Fatal(err)
	}
	if v := vectorProblems(defined, tested); len(v) > 0 {
		t.Fatalf("golden vectors and tests disagree:\n%s", strings.Join(v, "\n"))
	}
}

// The check itself must catch each kind of problem.
func TestVectorCheckCatchesProblems(t *testing.T) {
	t.Parallel()
	doc := "| TV-901 | a |\n| TV-902 | b |\n| TV-903 | c |\n| TV-903 | again |\nTV-904 in prose is not a row\n"
	src := "package x\n// TV-902 only in a comment\nfunc TestEngine_TV901_x() { _ = \"TV-903 and PV-905\" }\n"
	tested := map[string]bool{}
	if err := testedVectors("x_test.go", src, tested); err != nil {
		t.Fatal(err)
	}
	want := []string{
		"PV-905 is named by a Go test but is not in the specs",
		"TV-902 is in the specs but no Go test names it",
		"TV-903 is defined twice in the specs",
	}
	if got := vectorProblems(definedVectors(doc), tested); !slices.Equal(got, want) {
		t.Errorf("got %q, want %q", got, want)
	}
}
