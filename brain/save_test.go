package main

import (
	"encoding/json"
	"io/fs"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

const (
	decisionPath = "projects/alpha/decisions/export-xlsx.md"
	decisionText = "---\nstatus: accepted\ndate: 2026-05-01\n---\n# The invoice export is XLSX\n\nThe accountant has a new program.\n"
	savedText    = "---\nstatus: accepted\ndate: 2026-05-01\nid: alpha/export-xlsx\n---\n# The invoice export is XLSX\n\nThe accountant has a new program.\n"
)

// snapshot is every file of a vault with its text.
func snapshot(t *testing.T, vault string) map[string]string {
	t.Helper()
	files := map[string]string{}
	err := filepath.WalkDir(vault, func(file string, d fs.DirEntry, err error) error {
		if err != nil || !d.Type().IsRegular() {
			return err
		}
		data, err := os.ReadFile(file)
		rel, _ := filepath.Rel(vault, file)
		files[rel] = string(data)
		return err
	})
	if err != nil {
		t.Fatal(err)
	}
	return files
}

// changed lists the files that differ between two snapshots.
func changed(a, b map[string]string) string {
	var names []string
	for name, text := range b {
		if old, ok := a[name]; !ok || old != text {
			names = append(names, name)
		}
	}
	for name := range a {
		if _, ok := b[name]; !ok {
			names = append(names, "-"+name)
		}
	}
	return strings.Join(names, " ")
}

func proposeJSON(t *testing.T, text string, args ...string) proposeAnswer {
	t.Helper()
	code, out, errOut := brainWith(text, append([]string{"propose", "--json"}, args...)...)
	var got proposeAnswer
	if err := json.Unmarshal([]byte(out), &got); err != nil {
		t.Fatalf("%v: exit %d, %v in %q, errors %q", args, code, err, out, errOut)
	}
	if strings.Contains(out, "null") || (code == exitFound) != (got.Outcome == "proposed") {
		t.Errorf("%v: exit %d, output %q", args, code, out)
	}
	return got
}

func mustPropose(t *testing.T, text string, args ...string) proposeAnswer {
	t.Helper()
	got := proposeJSON(t, text, args...)
	if got.Outcome != "proposed" {
		t.Fatalf("%v: refused: %q", args, got.Reasons)
	}
	return got
}

func mustSave(t *testing.T, id string) {
	t.Helper()
	if code, out, errOut := brain("save", id); code != exitFound {
		t.Fatalf("save: exit %d, %q %q", code, out, errOut)
	}
}

func TestProposeAndSave(t *testing.T) {
	vault, _ := newNotes(t)
	before := snapshot(t, vault)

	code, out, _ := brainWith(decisionText, "propose", decisionPath)
	if code != exitFound || !strings.HasPrefix(out, "proposal ") || !strings.Contains(out, "new decision, "+decisionPath) ||
		!strings.Contains(out, "+ The accountant has a new program.") || !strings.Contains(out, "+ id: alpha/export-xlsx") {
		t.Fatalf("exit %d, %s", code, out)
	}
	if !strings.Contains(out, "similar: projects/alpha/decisions.md:2") {
		t.Errorf("no similar entry: %s", out)
	}
	if diff := changed(before, snapshot(t, vault)); diff != "" {
		t.Fatalf("propose wrote %s", diff)
	}

	id := strings.TrimSuffix(strings.Fields(out)[1], ":")
	state, _ := stateDir()
	for path, mode := range map[string]fs.FileMode{state: 0o700, filepath.Join(state, id+".json"): 0o600} {
		if info, err := os.Stat(path); err != nil || info.Mode().Perm() != mode {
			t.Errorf("%s: %v, %v", path, info, err)
		}
	}

	code, out, _ = brain("save", id)
	if want := "saved: " + filepath.Join(vault, decisionPath) + "\n"; code != exitFound || out != want {
		t.Fatalf("exit %d, %q, want %q", code, out, want)
	}
	after := snapshot(t, vault)
	if diff := changed(before, after); diff != decisionPath || after[decisionPath] != savedText {
		t.Errorf("changed %q, text %q", diff, after[decisionPath])
	}
	if code, out, _ := brain("save", id); code != exitRefused || !strings.Contains(out, "there is no proposal") {
		t.Errorf("a second save: exit %d, %q", code, out)
	}
	if got := proposeJSON(t, savedText, decisionPath); got.Outcome != "refused" {
		t.Errorf("the same text again was %s", got.Outcome)
	}
	if got := findJSON(t, "accountant program"); !strings.Contains(places(got), "alpha/decisions/export-xlsx.md") {
		t.Errorf("find does not see it: %s", places(got))
	}
}

func TestProposeRefuses(t *testing.T) {
	vault, _ := newNotes(t)
	outside := t.TempDir()
	if err := os.Symlink(outside, filepath.Join(vault, "projects/beta/topics")); err != nil {
		t.Fatal(err)
	}
	write(t, vault, "elsewhere.md", "x\n")
	if err := os.Symlink(filepath.Join(vault, "elsewhere.md"), filepath.Join(vault, "knowledge/link.md")); err != nil {
		t.Fatal(err)
	}
	write(t, vault, "projects/alpha/decisions/gone.md", "---\nid: alpha/gone\nstatus: superseded\ndate: 2026-01-01\nsuperseded_by: alpha/csv-export\n---\n# Gone\n\nx\n")
	before := snapshot(t, vault)

	front := func(lines string) string { return "---\n" + lines + "\n---\n# Title\n\nText.\n" }
	page := front("updated: 2026-01-01")
	future := time.Now().AddDate(0, 0, 3).Format(time.DateOnly)
	secret := "ghp_" + strings.Repeat("a1B2", 9)
	tests := []struct{ name, record, text, reason string }{
		{"old list", "projects/alpha/decisions.md", page, "a record is"},
		{"index", "INDEX.md", page, "a record is"},
		{"dots", "projects/alpha/topics/../../beta/brief.md", page, "a record is"},
		{"dots as a project", "projects/../brief.md", page, "there is no project"},
		{"full path", filepath.Join(vault, "knowledge/x.md"), page, "a record is"},
		{"hidden", "knowledge/.x.md", page, "not the name"},
		{"conflict copy", "knowledge/x.conflict-mac.md", page, "not the name"},
		{"unknown project", "projects/nobody/brief.md", page, "there is no project"},
		{"archived project", "archive/projects/old/brief.md", page, "a record is"},
		{"new name with a space", "knowledge/my page.md", page, "small letters"},
		{"folder that is a link", "projects/beta/topics/x.md", page, "is a link"},
		{"file that is a link", "knowledge/link.md", page, "not a plain file"},
		{"empty", "knowledge/x.md", " \n", "no text"},
		{"only front matter", "knowledge/x.md", "---\nupdated: 2026-01-01\n---\n", "no text below"},
		{"open front matter", "knowledge/x.md", "---\nupdated: 2026-01-01\n", "does not end"},
		{"no date", "knowledge/x.md", "# Title\n", "updated: YYYY-MM-DD"},
		{"not UTF-8", "knowledge/x.md", page + "\xff\xfe", "UTF-8"},
		{"terminal escape", "knowledge/x.md", page + "a\x1b[2Kb", "line 7 has a control"},
		{"reordered text", "knowledge/x.md", page + "a‮b", "invisible"},
		{"too large", "knowledge/x.md", page + strings.Repeat("x", maxInput), "larger"},
		{"secret", "knowledge/x.md", page + secret, "line 7 looks like it holds a secret (GitHub token)"},
		{"decision without a date", decisionPath, front("status: accepted"), "date: YYYY-MM-DD"},
		{"decision with an impossible date", decisionPath, front("status: accepted\ndate: 2026-02-30"), "date: YYYY-MM-DD"},
		{"decision from the future", decisionPath, front("status: accepted\ndate: " + future), "in the future"},
		{"decision without a status", decisionPath, front("date: 2026-01-01"), "`status:`"},
		{"decision with another status", decisionPath, front("status: done\ndate: 2026-01-01"), "`status:`"},
		{"decision superseded by hand", decisionPath, front("status: superseded\ndate: 2026-01-01\nsuperseded_by: alpha/x"), "--replaces"},
		{"decision without a title", decisionPath, "---\nstatus: accepted\ndate: 2026-01-01\n---\nText.\n", "title"},
		{"decision with another id", decisionPath, front("id: alpha/other\nstatus: accepted\ndate: 2026-01-01"), "the id of this record is alpha/export-xlsx"},
		{"superseded decision brought back", "projects/alpha/decisions/gone.md", front("status: accepted\ndate: 2026-01-01"), "was superseded"},
		{"handoff without its date", "projects/alpha/handoffs/2026-01-02-x.md", front("date: 2026-01-01"), "starts with its date"},
	}
	for _, tt := range tests {
		code, out, _ := brainWith(tt.text, "propose", tt.record)
		if code != exitRefused || !strings.HasPrefix(out, "refused:") || !strings.Contains(out, tt.reason) {
			t.Errorf("%s: exit %d, %q, want %q", tt.name, code, out, tt.reason)
		}
		if strings.Contains(out, secret) {
			t.Errorf("%s: the secret is printed", tt.name)
		}
	}
	if diff := changed(before, snapshot(t, vault)); diff != "" {
		t.Errorf("wrote %s", diff)
	}
	state, _ := stateDir()
	if kept, _ := os.ReadDir(state); len(kept) > 0 {
		t.Errorf("%d refused texts were kept", len(kept))
	}
	if code, _, _ := brain("propose"); code != exitUsage {
		t.Errorf("no record: exit %d", code)
	}
	if code, _, _ := brain("save", "../x"); code != exitUsage {
		t.Errorf("a path as an id: exit %d", code)
	}
}

func TestReplaces(t *testing.T) {
	const list = "projects/alpha/decisions.md"
	replace := func(t *testing.T, vault, old string) (map[string]string, map[string]string) {
		t.Helper()
		before := snapshot(t, vault)
		got := mustPropose(t, decisionText, decisionPath, "--replaces", old)
		if len(got.Files) != 2 {
			t.Fatalf("%d files", len(got.Files))
		}
		mustSave(t, got.Proposal)
		return before, snapshot(t, vault)
	}

	t.Run("a decision file", func(t *testing.T) {
		for _, old := range []string{"alpha/csv-export", "projects/alpha/decisions/csv-export.md"} {
			vault, _ := newNotes(t)
			_, after := replace(t, vault, old)
			text := after["projects/alpha/decisions/csv-export.md"]
			if frontMatter(text, "status") != "superseded" || frontMatter(text, "superseded_by") != "alpha/export-xlsx" ||
				!strings.HasSuffix(text, "Every invoice export uses one format.\n") {
				t.Errorf("%s: old: %q", old, text)
			}
			if got := frontMatter(after[decisionPath], "supersedes"); got != "alpha/csv-export" {
				t.Errorf("%s: new: supersedes %q", old, got)
			}
		}
	})

	t.Run("an entry of an old list", func(t *testing.T) {
		vault, _ := newNotes(t)
		before, after := replace(t, vault, list+":4") // an entry of two lines
		want := strings.Replace(before[list], "blocked them.", "blocked them. (superseded by alpha/export-xlsx)", 1)
		if after[list] != want {
			t.Errorf("list: %q", after[list])
		}
		if got := frontMatter(after[decisionPath], "supersedes"); got != list+" 2026-01-07" {
			t.Errorf("new: supersedes %q", got)
		}
		for _, r := range findJSON(t, "queue mails").Results {
			if r.Line == 4 && r.Path == list && r.SupersededBy != "alpha/export-xlsx" {
				t.Errorf("find does not see the mark: %+v", r)
			}
		}
	})

	t.Run("refuses", func(t *testing.T) {
		newNotes(t)
		tests := []struct{ record, text, old, reason string }{
			{decisionPath, decisionText, list + ":3", "already"},
			{decisionPath, decisionText, list + ":1", "not a dated entry"},
			{decisionPath, decisionText, list + ":5", "not a dated entry"},
			{decisionPath, decisionText, list + ":999", "not a dated entry"},
			{decisionPath, decisionText, "INDEX.md:1", "not an entry"},
			{decisionPath, decisionText, "alpha/nothing", "there is no"},
			{decisionPath, decisionText, "nothing", "not a decision"},
			{decisionPath, strings.Replace(decisionText, "accepted", "proposed", 1), "alpha/csv-export", "only an accepted"},
			{"projects/alpha/decisions/csv-export.md", decisionText, "alpha/no-tax", "needs a new record"},
			{"knowledge/x.md", "---\nupdated: 2026-01-01\n---\nx\n", "alpha/no-tax", "is for decisions"},
		}
		for _, tt := range tests {
			got := proposeJSON(t, tt.text, tt.record, "--replaces", tt.old)
			if got.Outcome != "refused" || !strings.Contains(strings.Join(got.Reasons, " "), tt.reason) {
				t.Errorf("%s: %s %q, want %q", tt.old, got.Outcome, got.Reasons, tt.reason)
			}
		}
	})
}

func TestSaveRefuses(t *testing.T) {
	tests := []struct {
		name   string
		meddle func(t *testing.T, vault, proposal string)
		reason string
	}{
		{"the record appeared", func(t *testing.T, vault, _ string) { write(t, vault, decisionPath, "theirs\n") }, "changed since"},
		{"the replaced record changed", func(t *testing.T, vault, _ string) {
			write(t, vault, "projects/alpha/decisions/csv-export.md", "theirs\n")
		}, "changed since"},
		{"the replaced record is gone", func(t *testing.T, vault, _ string) {
			if err := os.Remove(filepath.Join(vault, "projects/alpha/decisions/csv-export.md")); err != nil {
				t.Fatal(err)
			}
		}, "changed since"},
		{"another Brain", func(t *testing.T, vault, _ string) {
			other := vault + "2"
			mkdir(t, filepath.Join(other, "projects"))
			t.Setenv("BRAIN_DIR", other)
		}, "is for the Brain at"},
		{"the proposal was edited", func(t *testing.T, _, proposal string) {
			data, _ := os.ReadFile(proposal)
			data = []byte(strings.Replace(string(data), "new program", "old program", 1))
			if err := os.WriteFile(proposal, data, 0o600); err != nil {
				t.Fatal(err)
			}
		}, "changed after it was shown"},
		{"the proposal is old", func(t *testing.T, _, proposal string) {
			old := time.Now().Add(-keepProposals - time.Hour)
			if err := os.Chtimes(proposal, old, old); err != nil {
				t.Fatal(err)
			}
		}, "there is no proposal"},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			vault, _ := newNotes(t)
			got := mustPropose(t, decisionText, decisionPath, "--replaces", "alpha/csv-export")
			state, _ := stateDir()
			tt.meddle(t, vault, filepath.Join(state, got.Proposal+".json"))
			before := snapshot(t, vault)
			code, out, _ := brain("save", got.Proposal)
			if code != exitRefused || !strings.Contains(out, tt.reason) || strings.Contains(out, "saved:") {
				t.Errorf("exit %d, %q", code, out)
			}
			if diff := changed(before, snapshot(t, vault)); diff != "" {
				t.Errorf("wrote %s", diff)
			}
		})
	}

	t.Run("no Brain", func(t *testing.T) {
		newVault(t)
		t.Setenv("BRAIN_DIR", t.TempDir())
		if code, _, _ := brain("save", "00000000"); code != exitUnavailable {
			t.Errorf("save: exit %d", code)
		}
		if code, _, _ := brainWith(decisionText, "propose", decisionPath); code != exitUnavailable {
			t.Errorf("propose: exit %d", code)
		}
	})
}

// When the second file cannot be written, the first one goes back to what it was.
func TestSaveAllOrNothing(t *testing.T) {
	if os.Getuid() == 0 {
		t.Skip("root can write everywhere")
	}
	vault, _ := newNotes(t)
	got := mustPropose(t, "---\nupdated: 2026-05-01\n---\n# Page\n\nText.\n", "knowledge/page.md")
	before := snapshot(t, vault)
	if err := os.Chmod(vault, 0o555); err != nil { // INDEX.md is in this folder
		t.Fatal(err)
	}
	code, out, _ := brain("save", got.Proposal)
	if err := os.Chmod(vault, 0o755); err != nil {
		t.Fatal(err)
	}
	if code != exitRefused || !strings.Contains(out, "INDEX.md could not be written") {
		t.Errorf("exit %d, %q", code, out)
	}
	if diff := changed(before, snapshot(t, vault)); diff != "" {
		t.Errorf("left %s", diff)
	}
	mustSave(t, got.Proposal) // the proposal is still there
}

func TestKnowledgeGoesInTheIndex(t *testing.T) {
	const page = "---\nsummary: what to vacuum\nupdated: 2026-05-01\n---\n# Post|gres [tips]\n\nText.\n"
	const line = "- [[knowledge/pg|Post gres tips]] what to vacuum\n"
	tests := []struct{ name, index, want string }{
		{"at the end", "# Index\n\n## Knowledge\n\n- [[knowledge/a|A]] a\n", "# Index\n\n## Knowledge\n\n- [[knowledge/a|A]] a\n" + line},
		{"before another part", "## Knowledge\n- [[knowledge/a|A]]\n\n## Later\ntext\n", "## Knowledge\n- [[knowledge/a|A]]\n" + line + "\n## Later\ntext\n"},
		{"an empty list", "## Knowledge\n\n", "## Knowledge\n\n" + line},
		{"no list", "# Index\n", "# Index\n\n## Knowledge\n\n" + line},
		{"listed already", "- [[knowledge/pg]]\n", "- [[knowledge/pg]]\n"},
	}
	for _, tt := range tests {
		vault, _ := newNotes(t)
		write(t, vault, "INDEX.md", tt.index)
		mustSave(t, mustPropose(t, page, "knowledge/pg").Proposal)
		if got := snapshot(t, vault)["INDEX.md"]; got != tt.want {
			t.Errorf("%s: %q, want %q", tt.name, got, tt.want)
		}
	}
}

func TestProposeWarns(t *testing.T) {
	vault, _ := newNotes(t)
	write(t, vault, "projects/alpha/brief.conflict-laptop.md", "theirs\n")
	text := "---\nupdated: 2026-05-01\n---\n# Alpha\n\n[[knowledge/postgres|ok]] [[postgres]] [ok](topics/caching.md) [web](https://example.com/x)\n" +
		"`[[in code]]` [[gone]] and [bad](topics/none.md#part)\n" + strings.Repeat("long ", 1000)
	got := strings.Join(mustPropose(t, text, "projects/alpha/brief").Warnings, "\n")
	for _, want := range []string{"long: ", "brief.conflict-laptop.md", "line 7 links to gone,", "line 7 links to topics/none.md,"} {
		if !strings.Contains(got, want) {
			t.Errorf("no %q in %q", want, got)
		}
	}
	if n := strings.Count(got, "\n"); n != 3 {
		t.Errorf("%d warnings: %q", n+1, got)
	}
	got = strings.Join(mustPropose(t, strings.Replace(savedText, "export-xlsx", "csv-export", 1), "projects/alpha/decisions/csv-export").Warnings, "\n")
	if !strings.Contains(got, "rewrites an accepted decision") {
		t.Errorf("no warning about the rewrite: %q", got)
	}
}

func TestFindSecrets(t *testing.T) {
	long := strings.Repeat("a1B2", 9)
	// Put together here, so that this file holds nothing that looks like a secret.
	secrets := []string{
		"-----BEGIN OPENSSH " + "PRIVATE KEY-----", "github_pat_" + long, "glpat-" + long, "AKIA" + "ABCDEFGH12345678",
		"sk-ant-" + long, "AGE-SECRET-KEY-1" + strings.ToUpper(long), "https://me:" + "hunter22@example.com",
		"password: " + "hunter2hunter2", `"api_key": "` + long + `"`, "TOKEN=" + long,
	}
	for _, s := range secrets {
		if got := findSecrets("fine\nuse " + s + " here"); len(got) != 1 || got[0].line != 2 {
			t.Errorf("%q: %v", s, got)
		}
	}
	for _, s := range []string{
		"The password: ask the owner.", "token: $GITHUB_TOKEN2", "passphrase = <the-one-from-2024>",
		"token: pass://Vault/item2/field", "git@github.com:owner/repo2.git", "ssh://git@host:2222/x",
		"commit 3a7d60c1b2a3d4e5f60718293a4b5c6d7e8f9012", "skein-agent-architecture-pack", "http://localhost:8080/a@b",
	} {
		if got := findSecrets(s); len(got) != 0 {
			t.Errorf("%q: %v", s, got)
		}
	}
}

func TestHideSecrets(t *testing.T) {
	long := strings.Repeat("a1B2", 9)
	key := "-----BEGIN OPENSSH " + "PRIVATE KEY-----\n" + long + "\n-----END OPENSSH " + "PRIVATE KEY-----"
	tests := []struct{ text, want string }{
		{"use ghp_" + long + ", then ghp_" + long + ".", "use [hidden: GitHub token], then [hidden: GitHub token]."},
		{"eyJ" + long + ".eyJ" + long + "." + long + " ok", "[hidden: web token] ok"},
		{"postgres://me:" + "hunter22@example.com/db", "postgres://[hidden: password in an address]@example.com/db"},
		{"password: " + "hunter2hunter2,x;y next", "password: [hidden: password or token] next"},
		{`{"api_key":"` + long + `","token":"` + long + `"}`, `{"api_key":"[hidden: password or token]","token":"[hidden: password or token]"}`},
		{"a\n" + key + "\nb", "a\n[hidden: private key]\n\n\nb"},
		{"a\n" + key[:50], "a\n[hidden: private key]\n"},
		{"The password: ask the owner.\ntoken: $GITHUB_TOKEN2", "The password: ask the owner.\ntoken: $GITHUB_TOKEN2"},
	}
	for _, tt := range tests {
		if got := hideSecrets(tt.text); got != tt.want {
			t.Errorf("%q: got %q, want %q", tt.text, got, tt.want)
		}
		if got := findSecrets(hideSecrets(tt.text)); len(got) != 0 {
			t.Errorf("%q: still there: %v", tt.text, got)
		}
	}
}

// What find and resume print goes into an agent's prompt.
func TestNoteWithSecretIsShownWithoutIt(t *testing.T) {
	vault, _ := newNotes(t)
	secret := "ghp_" + strings.Repeat("a1B2", 9)
	write(t, vault, "projects/alpha/topics/deploy.md", "# Deploy "+secret+"\n\nThe staging pipeline "+strings.Repeat("waits ", 28)+secret+" zeppelin\n")
	write(t, vault, "projects/alpha/handoffs/"+daysAgo(1)+"-deploy.md", handoffText(daysAgo(1), "", "Uses "+secret+". [[deploy]]"))
	for _, args := range [][]string{{"find", "staging", "pipeline"}, {"find", "zeppelin"}, {"resume"}} {
		for _, more := range [][]string{nil, {"--json"}} {
			_, out, _ := brain(append(args, more...)...)
			if strings.Contains(out, "a1B2") || !strings.Contains(out, "[hidden: GitHub token]") {
				t.Errorf("%v %v: %s", args, more, out)
			}
		}
	}
}

func TestDiffLines(t *testing.T) {
	tests := []struct{ before, after, want string }{
		{"", "a\nb\n", "+ a\n+ b\n"},
		{"a\n", "a\nb\n", "  a\n+ b\n"},
		{"1\n2\n3\n4\n5\n6\n7\n", "1\n2\n3\nx\n5\n6\n7\n", "  …\n  2\n  3\n- 4\n+ x\n  5\n  6\n"},
		{"a\nb\nc\n", "b\nc\nd\n", "- a\n  b\n  c\n+ d\n"},
	}
	for _, tt := range tests {
		if got := diffLines(tt.before, tt.after); got != tt.want {
			t.Errorf("%q to %q: %q, want %q", tt.before, tt.after, got, tt.want)
		}
	}
}
