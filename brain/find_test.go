package main

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

// newNotes is newVault with notes in it. The working directory is a checkout of alpha.
func newNotes(t *testing.T) (vault, work string) {
	t.Helper()
	vault, work = newVault(t)
	t.Chdir(repo(t, filepath.Join(work, "a"), "git@github.com:owner/alpha.git"))

	write(t, vault, "projects/alpha/decisions.md", `# Decisions
- 2026-01-05 | chose CSV for the invoice export over XLSX because the accountant reads only that.
- 2026-01-06 | chose XML for the invoice export format. (superseded by alpha/csv-export)
- 2026-01-07 | chose a queue for the mails
  because the export of many invoices blocked them.

## 2026-02-01 Printing
The printer needs a driver.
`)
	write(t, vault, "projects/alpha/decisions/csv-export.md", "---\nid: alpha/csv-export\nstatus: accepted\ndate: 2026-03-01\n---\n# Exports are CSV\n\nEvery invoice export uses one format.\n")
	write(t, vault, "projects/alpha/decisions/no-tax.md", "---\nid: alpha/no-tax\nstatus: rejected\ndate: 2026-03-02\n---\n# Taxes in the export\n\nThe invoice export format has no taxes.\n")
	write(t, vault, "projects/alpha/topics/caching.md", "---\nsummary: how pages are cached\nupdated: 2026-04-01\n---\nIntro.\n\n## Lifetime\n\nA page is cached for one hour.\n\n```sh\n# not a heading\nflush zebra\n```\n")
	write(t, vault, "projects/alpha/history/state.md", "The walrus is archived.\n")
	write(t, vault, "projects/alpha/memory/note.md", "The walrus is remembered.\n")
	write(t, vault, "projects/beta/decisions.md", "- 2026-01-01 | chose lighthouse audits for the invoice pages.\n")
	write(t, vault, "archive/projects/old/decisions.md", "- 2025-01-01 | chose a walrus as the logo.\n")
	write(t, vault, "archive/logs/x.md", "A walrus in a log.\n")
	write(t, vault, "knowledge/postgres.md", "Undated advice: vacuum the tables.\n")
	return vault, work
}

func findJSON(t *testing.T, args ...string) findAnswer {
	t.Helper()
	code, out, errOut := brain(append([]string{"find", "--json"}, args...)...)
	var got findAnswer
	if err := json.Unmarshal([]byte(out), &got); err != nil {
		t.Fatalf("%v: exit %d, %v in %q, errors %q", args, code, err, out, errOut)
	}
	if errOut != "" || strings.Contains(out, "null") {
		t.Errorf("%v: errors %q, output %q", args, errOut, out)
	}
	return got
}

func places(a findAnswer) string {
	var all []string
	for _, r := range a.Results {
		all = append(all, fmt.Sprintf("%s:%d", strings.TrimPrefix(r.Path, "projects/"), r.Line))
	}
	return strings.Join(all, " ")
}

func TestFindResults(t *testing.T) {
	newNotes(t)
	tests := []struct{ name, words, want string }{
		{"superseded and rejected last", "invoice export format", "alpha/decisions/csv-export.md:8 alpha/decisions.md:2 alpha/decisions.md:5 alpha/decisions/no-tax.md:8 alpha/decisions.md:3"},
		{"a bullet over two lines", "mails blocked", "alpha/decisions.md:4"},
		{"a dated section", "printer driver", "alpha/decisions.md:8"},
		{"a word only in the heading", "printing", "alpha/decisions.md:8"},
		{"another form of a word", "caching lifetimes", "alpha/topics/caching.md:9"},
		{"code is not a heading", "flush zebra", "alpha/topics/caching.md:13"},
		{"shared knowledge", "vacuum", "knowledge/postgres.md:1"},
		{"a question", "Why did we choose a queue for the mails?", "alpha/decisions.md:4"},
		{"a question with one word of substance", "Please explain the reason we decided on lifetimes", "alpha/topics/caching.md:9"},
		{"a long task", "Can you look into the office printer on the second floor, a colleague says that its driver crashes every single morning", "alpha/decisions.md:8"},
		{"a word that no note has", "printer strategy", "alpha/decisions.md:8"},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			if got := findJSON(t, tt.words); got.Outcome != "retrieve" || places(got) != tt.want {
				t.Errorf("got %s %q, want %q", got.Outcome, places(got), tt.want)
			}
		})
	}
}

func TestFindFacts(t *testing.T) {
	newNotes(t)
	got := findJSON(t, "xml")
	if r := got.Results[0]; r.Status != "superseded" || r.SupersededBy != "alpha/csv-export" || r.Date != "2026-01-06" || r.Kind != "decision" || r.In != "alpha" {
		t.Errorf("got %+v", r)
	}
	if r := findJSON(t, "printer").Results[0]; r.Date != "2026-02-01" || r.Status != "accepted" {
		t.Errorf("a dated heading: got %+v", r)
	}
	if r := findJSON(t, "cached", "hour").Results[0]; r.Date != "2026-04-01" || r.Kind != "topic" || r.Status != "" {
		t.Errorf("a topic: got %+v", r)
	}
	if got := findJSON(t, "printer", "strategy"); strings.Join(got.Unknown, " ") != "strategy" {
		t.Errorf("unknown words: got %q", got.Unknown)
	}
}

func TestFindText(t *testing.T) {
	newNotes(t)
	code, out, errOut := brain("find", "xml", "invoice")
	want := `retrieve: 1 of 1 matches in alpha, knowledge

projects/alpha/decisions.md:3  decision, 2026-01-06, superseded by alpha/csv-export
  chose XML for the invoice export format. (superseded by alpha/csv-export)
  matches: xml, invoice
`
	if code != exitFound || out != want || errOut != "" {
		t.Errorf("exit %d, errors %q, got\n%s\nwant\n%s", code, errOut, out, want)
	}
	if _, out, _ := brain("find", "vacuum"); !strings.Contains(out, "knowledge, undated\n") {
		t.Errorf("undated: got %q", out)
	}
}

func TestFindSkipShowsNoNotes(t *testing.T) {
	newNotes(t)
	code, out, _ := brain("find", "lighthouse")
	if want := "skip: nothing relevant in alpha, knowledge\n\nAlso in: beta (1). Add --all to see them.\n"; code != exitNone || out != want {
		t.Errorf("exit %d, got %q, want %q", code, out, want)
	}
	if code, out, _ := brain("find", "kubernetes", "ingress"); code != exitNone || out != "skip: nothing relevant in alpha, knowledge\n" {
		t.Errorf("exit %d, got %q", code, out)
	}
	// One word of a long task is not a match, however rare it is.
	if code, out, _ := brain("find", "Buy a new printer for the office on the second floor before the colleagues complain again"); code != exitNone {
		t.Errorf("exit %d, got %q", code, out)
	}
	// Nor are two words that many entries have.
	if code, out, _ := brain("find", "Send an invoice and an export to the colleagues on the second floor before Monday morning"); code != exitNone {
		t.Errorf("exit %d, got %q", code, out)
	}
	// One ordinary word out of three is not a match.
	if code, out, _ := brain("find", "invoice", "kubernetes", "ingress"); code != exitNone {
		t.Errorf("exit %d, got %q", code, out)
	}
}

func TestFindScope(t *testing.T) {
	_, work := newNotes(t)
	if got := findJSON(t, "lighthouse", "--all"); places(got) != "beta/decisions.md:1" || len(got.Elsewhere) != 0 {
		t.Errorf("--all: got %+v", got)
	}
	if got := findJSON(t, "lighthouse", "--project", "beta"); places(got) != "beta/decisions.md:1" {
		t.Errorf("--project: got %+v", got)
	}
	if got := findJSON(t, "walrus"); got.Outcome != "skip" || len(got.Elsewhere) != 0 {
		t.Errorf("without --archive: got %+v", got)
	}
	if got := findJSON(t, "walrus", "--archive"); got.Total != 3 || len(got.Elsewhere) != 1 || got.Elsewhere[0].In != "old" {
		t.Errorf("--archive: got %+v", got)
	}
	if got := findJSON(t, "walrus", "--project", "old"); places(got) != "archive/projects/old/decisions.md:1" {
		t.Errorf("an archived project by its id: got %+v", got)
	}

	nowhere := filepath.Join(work, "nothing")
	mkdir(t, nowhere)
	t.Chdir(nowhere)
	if got := findJSON(t, "lighthouse"); got.Outcome != "skip" || strings.Join(got.Searched, " ") != "knowledge" || len(got.Elsewhere) != 1 {
		t.Errorf("a folder without a project: got %+v", got)
	}
}

func TestFindAmbiguousSearchesNothing(t *testing.T) {
	_, work := newNotes(t)
	twin := filepath.Join(work, "twin")
	mkdir(t, twin)
	t.Chdir(twin)
	code, out, _ := brain("find", "invoice")
	if code != exitAmbiguous || !strings.HasPrefix(out, "ambiguous: ") || !strings.Contains(out, "twin1") || strings.Contains(out, "matches:") {
		t.Errorf("exit %d, got %q", code, out)
	}
	if got := findJSON(t, "invoice"); got.Outcome != "ambiguous" || len(got.Projects) != 2 || got.Total != 0 {
		t.Errorf("got %+v", got)
	}
}

func TestFindWithoutBrain(t *testing.T) {
	newNotes(t)
	t.Setenv("BRAIN_DIR", filepath.Join(t.TempDir(), "missing"))
	if code, out, errOut := brain("find", "invoice"); code != exitUnavailable || !strings.HasPrefix(out, "unavailable: ") || errOut != "" {
		t.Errorf("exit %d, got %q, errors %q", code, out, errOut)
	}
}

func TestFindIsBounded(t *testing.T) {
	vault, _ := newNotes(t)
	var list strings.Builder
	for i := range 40 {
		fmt.Fprintf(&list, "- 2026-05-%02d | %s giraffe %s\n", i%28+1, strings.Repeat("é long text ", 60), strings.Repeat("and more ", 60))
	}
	write(t, vault, "projects/alpha/decisions.md", list.String())
	_, out, _ := brain("find", "giraffe")
	if len(out) > maxOutput || !strings.Contains(out, " of 40 matches in ") {
		t.Errorf("%d bytes: %q", len(out), out)
	}
	if shown := strings.Count(out, "matches: giraffe"); shown < 3 || shown > maxResults || !strings.HasPrefix(out, fmt.Sprintf("retrieve: %d of 40", shown)) {
		t.Errorf("%d results in %q", shown, out)
	}
	got := findJSON(t, "giraffe")
	if len(got.Results) != maxResults || got.Total != 40 {
		t.Errorf("%d results of %d", len(got.Results), got.Total)
	}
	for _, r := range got.Results {
		if !strings.Contains(r.Extract, "giraffe") || len([]rune(r.Extract)) > extractRunes+2 {
			t.Errorf("extract %q", r.Extract)
		}
	}
}

func TestFindOddFiles(t *testing.T) {
	vault, _ := newNotes(t)
	write(t, vault, "projects/alpha/brief.conflict-laptop.md", "The ostrich \x1b[31mruns\x07 on\xff.\n")
	outside := filepath.Join(t.TempDir(), "secret.md")
	if err := os.WriteFile(outside, []byte("An ostrich outside the vault.\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(outside, filepath.Join(vault, "projects/alpha/link.md")); err != nil {
		t.Fatal(err)
	}
	code, out, _ := brain("find", "ostrich")
	if code != exitFound || !strings.Contains(out, "1 of 1") || !strings.Contains(out, "conflict copy") || strings.ContainsAny(out, "\x1b\x07") {
		t.Errorf("exit %d, got %q", code, out)
	}
}

func TestFindWrongUse(t *testing.T) {
	newNotes(t)
	for _, args := range [][]string{{}, {"--all"}, {"..."}, {"x", "--project", "missing"}, {"x", "--project", "alpha", "--all"}} {
		if code, out, errOut := brain(append([]string{"find"}, args...)...); code != exitUsage || out != "" || errOut == "" {
			t.Errorf("%v: exit %d, output %q, errors %q", args, code, out, errOut)
		}
	}
}

func TestStem(t *testing.T) {
	for _, same := range [][]string{
		{"hook", "hooks"}, {"cache", "caches", "cached", "caching"}, {"release", "releases", "released", "releasing"},
		{"run", "running"}, {"policy", "policies"}, {"box", "boxes"}, {"note", "notes"}, {"match", "matches"},
	} {
		for _, word := range same[1:] {
			if stem(word) != stem(same[0]) {
				t.Errorf("%s: %q, %s: %q", same[0], stem(same[0]), word, stem(word))
			}
		}
	}
	for _, other := range [][2]string{{"notes", "not"}, {"string", "str"}, {"need", "ne"}} {
		if stem(other[0]) == stem(other[1]) {
			t.Errorf("%s and %s are both %q", other[0], other[1], stem(other[0]))
		}
	}
}

func TestSearchTerms(t *testing.T) {
	for text, want := range map[string]string{
		"Why did we choose CSV?": "csv",
		// How a task wants to be done is not what it is about
		"Change the retries from 3 to 5. Do it now, without asking first.":    "change retries",
		"Continue where we left off. Only tell me what is done and what next": "continue left",
		"wait, waiting and waited": "wait",
		// Nothing else to go by
		"what now": "what now",
	} {
		if got := strings.Join(searchTerms([]string{text}), " "); got != want {
			t.Errorf("%q: %q, want %q", text, got, want)
		}
	}
}
