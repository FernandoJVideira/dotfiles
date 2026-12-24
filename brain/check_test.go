package main

import (
	"encoding/json"
	"fmt"
	"slices"
	"strings"
	"testing"
)

func checkJSON(t *testing.T, args ...string) (int, checkAnswer) {
	t.Helper()
	code, out, errOut := brain(append([]string{"check", "--json"}, args...)...)
	var got checkAnswer
	if err := json.Unmarshal([]byte(out), &got); err != nil {
		t.Fatalf("%v: exit %d, %v in %q, errors %q", args, code, err, out, errOut)
	}
	return code, got
}

// newClean makes a Brain that has nothing to report.
func newClean(t *testing.T) string {
	t.Helper()
	vault, _ := newVault(t)
	write(t, vault, "projects/empty/project.yml", "id: empty\nstatus: dormant\n")
	write(t, vault, "projects/twin2/project.yml", "id: twin2\nstatus: dormant\naliases:\n  - other\n")
	index := "# Index\n\n"
	for path, day := range map[string]string{
		"projects/alpha": daysAgo(briefStaleAfter), "projects/beta": daysAgo(1), "projects/twin1": daysAgo(1),
		"projects/twin2": "2020-01-01", "projects/empty": "2020-01-01", "archive/projects/old": "2020-01-01",
	} {
		write(t, vault, path+"/brief.md", "---\nupdated: "+day+"\n---\n# Brief\n")
		index += "- [[" + path + "/brief|x]]\n"
	}
	index += "- [[knowledge/postgres|Postgres]]\n"
	write(t, vault, "INDEX.md", index)
	write(t, vault, "knowledge/postgres.md", "---\nupdated: 2020-01-01\n---\n# Postgres\n\nVacuum the tables.\n")
	write(t, vault, "projects/alpha/topics/caching.md", "---\nupdated: 2020-01-01\n---\n# Caching\n\nOne hour.\n")
	write(t, vault, "projects/alpha/decisions.md", "- 2026-01-05 | the cache is described in `topics/caching.md`\n")
	write(t, vault, "projects/alpha/decisions/a.md", "---\nid: alpha/a\nstatus: superseded\ndate: 2026-01-01\nsuperseded_by: alpha/b\n---\n# A\n")
	write(t, vault, "projects/alpha/decisions/b.md", "---\nid: alpha/b\nstatus: accepted\ndate: 2026-01-02\nsupersedes: alpha/a\n---\n# B\n")
	write(t, vault, "projects/alpha/handoffs/"+daysAgo(staleAfter)+"-x.md", handoffText(daysAgo(staleAfter), "", "x"))
	write(t, vault, "projects/alpha/handoffs/2020-01-01-y.md", handoffText("2020-01-01", "status: done\n", "x"))
	return vault
}

func TestCheckClean(t *testing.T) {
	newClean(t)
	if code, out, errOut := brain("check"); code != exitFound || out != "clean: no problems found\n" || errOut != "" {
		t.Errorf("exit %d, %q, errors %q", code, out, errOut)
	}
	if code, out, _ := brain("check", "--json"); code != exitFound || !strings.Contains(out, `"findings": []`) {
		t.Errorf("exit %d, %q", code, out)
	}
}

func TestCheckFinds(t *testing.T) {
	secret := "ghp_" + strings.Repeat("a1B2", 9)
	const topic = "---\nupdated: 2026-01-01\n---\n# Topic\n\n"
	const entry = "chose a queue for the mails because the export of many invoices blocked every other request"
	decision := func(front string) string { return "---\n" + front + "\n---\n# Title\n" }
	tests := []struct {
		name, file, text string
		want             []string // path:line, problem and a part of the evidence
	}{
		{"secret", "projects/alpha/history/log.md", "x\n" + secret + "\n", []string{"projects/alpha/history/log.md:2|likely secret|GitHub token"}},
		{"secret in another file", "archive/logs/x.txt", secret, []string{"archive/logs/x.txt:1|likely secret|GitHub token"}},
		{"too large", "projects/alpha/dump.txt", strings.Repeat("x", maxChecked+1), []string{"projects/alpha/dump.txt:0|not checked|too large"}},
		{"conflict copy", "projects/alpha/brief.conflict-mac.md", "x", []string{"projects/alpha/brief.conflict-mac.md:0|conflict copy|second version"}},
		{"folder without a project", "projects/lost/brief.md", "x", []string{"projects/lost:0|project identity|no readable project.yml"}},
		{"new project", "projects/new/project.yml", "id: Alpha\nremotes:\n  - git@github.com:owner/beta.git\naliases:\n  - twin\n", []string{
			"projects/new:0|project identity|no brief.md",
			"projects/new/project.yml:0|project identity|the id alpha is also that of projects/alpha",
			"projects/new/project.yml:0|project identity|the remote github.com/owner/beta also belongs to projects/beta",
			"projects/twin1/project.yml:0|project identity|the alias twin also belongs to projects/new",
			"projects/new:0|not in INDEX.md|",
		}},
		{"broken links", "projects/alpha/notes.md", "[[gone]] [x](topics/none.md) [[postgres]]\n", []string{
			"projects/alpha/notes.md:1|broken link|gone", "projects/alpha/notes.md:1|broken link|topics/none.md"}},
		{"decision without anything", "projects/alpha/decisions/c.md", "# Title\n", []string{
			"projects/alpha/decisions/c.md:0|decision record|the id should be alpha/c",
			"projects/alpha/decisions/c.md:0|decision record|the status should be",
			"projects/alpha/decisions/c.md:0|no date|`date:"}},
		{"decision without its replacement", "projects/alpha/decisions/c.md", decision("id: alpha/c\nstatus: superseded\ndate: 2026-01-01"),
			[]string{"projects/alpha/decisions/c.md:0|decision record|does not name"}},
		{"decision with a lost replacement", "projects/alpha/decisions/c.md", decision("id: alpha/c\nstatus: accepted\ndate: 2026-01-01\nsuperseded_by: alpha/z"), []string{
			"projects/alpha/decisions/c.md:0|decision record|its status is accepted",
			"projects/alpha/decisions/c.md:0|decision record|superseded_by names alpha/z"}},
		{"old brief", "projects/beta/brief.md", "---\nupdated: " + daysAgo(briefStaleAfter+1) + "\n---\n# B\n", []string{"projects/beta/brief.md:0|stale|91 days ago"}},
		{"old handoff", "projects/alpha/handoffs/" + daysAgo(15) + "-z.md", handoffText(daysAgo(15), "", "x"), []string{
			"projects/alpha/handoffs/" + daysAgo(15) + "-z.md:0|stale|15 days ago"}},
		{"long and alone", "projects/alpha/topics/long.md", topic + strings.Repeat("long ", 3000), []string{
			"projects/alpha/topics/long.md:0|too long|12000", "projects/alpha/topics/long.md:0|nothing links here|"}},
		{"duplicates", "projects/beta/decisions.md", "- 2026-01-01 | " + entry + "\n- 2026-01-02 | something else entirely about colours, fonts, spacing and borders\n- 2026-01-03 | " + entry + " again\n",
			[]string{"projects/beta/decisions.md:3|likely duplicate|projects/beta/decisions.md:1"}},
		{"a replaced line that is back", "projects/beta/decisions.md", "- 2026-01-01 | use XML (superseded by 2026-01-03)\n- 2026-01-03 | use CSV\n- 2026-01-01 | use XML\n",
			[]string{"projects/beta/decisions.md:3|replaced line is back|line 1 is the same"}},
		{"a replaced duplicate", "projects/beta/decisions.md", "- 2026-01-01 | " + entry + " (superseded by beta/x)\n- 2026-01-03 | " + entry + "\n", nil},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			vault := newClean(t)
			write(t, vault, tt.file, tt.text)
			before := snapshot(t, vault)
			code, got := checkJSON(t)
			if (code == exitProblems) != (len(tt.want) > 0) {
				t.Errorf("exit %d", code)
			}
			var found []string
			for _, f := range got.Findings {
				found = append(found, fmt.Sprintf("%s:%d|%s|%s", f.Path, f.Line, f.Problem, f.Evidence))
				if f.Suggestion == "" || f.Confidence == "" {
					t.Errorf("incomplete: %+v", f)
				}
				if strings.Contains(f.Evidence, secret) {
					t.Error("the secret is printed")
				}
			}
			for _, want := range tt.want {
				start, end := want[:strings.LastIndex(want, "|")+1], want[strings.LastIndex(want, "|")+1:]
				if !slices.ContainsFunc(found, func(s string) bool { return strings.HasPrefix(s, start) && strings.Contains(s, end) }) {
					t.Errorf("no %s", want)
				}
			}
			if len(found) != len(tt.want) {
				t.Errorf("found:\n%s", strings.Join(found, "\n"))
			}
			if diff := changed(before, snapshot(t, vault)); diff != "" {
				t.Errorf("wrote %s", diff)
			}
		})
	}
}

func TestCheckProject(t *testing.T) {
	vault := newClean(t)
	write(t, vault, "projects/alpha/notes.md", "[[gone]]\n")
	write(t, vault, "projects/alpha/history/x.md", "[[gone]]\n")
	code, out, _ := brain("check")
	if want := "2 problems\n\nprojects/alpha/history/x.md:1  broken link: gone\n  suggestion: keep (certain)\nprojects/alpha/notes.md:1  broken link: gone\n  suggestion: edit (certain)\n"; code != exitProblems || out != want {
		t.Errorf("exit %d, %q", code, out)
	}
	if code, got := checkJSON(t, "--project", "alpha"); code != exitProblems || len(got.Findings) != 2 {
		t.Errorf("alpha: exit %d, %+v", code, got)
	}
	if code, got := checkJSON(t, "--project", "beta"); code != exitFound || got.Outcome != "clean" {
		t.Errorf("beta: exit %d, %+v", code, got)
	}
	for _, args := range [][]string{{"--project", "nobody"}, {"alpha"}} {
		if code, _, _ := brain(append([]string{"check"}, args...)...); code != exitUsage {
			t.Errorf("%v: exit %d", args, code)
		}
	}
	t.Setenv("BRAIN_DIR", t.TempDir())
	if code, _ := checkJSON(t); code != exitUnavailable {
		t.Errorf("no Brain: exit %d", code)
	}
}
