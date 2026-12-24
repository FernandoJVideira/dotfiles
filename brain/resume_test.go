package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

func daysAgo(n int) string { return time.Now().AddDate(0, 0, -n).Format(time.DateOnly) }

func handoffText(date, more, body string) string {
	return "---\ndate: " + date + "\n" + more + "---\n# Exports\n\n" + body + "\n"
}

func resumeJSON(t *testing.T, args ...string) (int, resumeAnswer) {
	t.Helper()
	code, out, errOut := brain(append([]string{"resume", "--json"}, args...)...)
	var got resumeAnswer
	if err := json.Unmarshal([]byte(out), &got); err != nil {
		t.Fatalf("%v: exit %d, %v in %q, errors %q", args, code, err, out, errOut)
	}
	if strings.Contains(out, "null") {
		t.Errorf("%v: null in %s", args, out)
	}
	return code, got
}

func TestResume(t *testing.T) {
	vault, _ := newNotes(t)
	const dir = "projects/alpha/handoffs/"
	if code, got := resumeJSON(t); code != exitNone || got.Outcome != "none" {
		t.Errorf("without handoffs: exit %d, %+v", code, got)
	}

	write(t, vault, "projects/alpha/decisions/csv-export.md", "---\nid: alpha/csv-export\nstatus: superseded\ndate: 2026-03-01\nsuperseded_by: alpha/new\n---\n# Exports are CSV\n\nx\n")
	write(t, vault, "projects/beta/brief.md", "---\nupdated: 2026-01-01\n---\n# Beta\n")
	write(t, vault, dir+daysAgo(20)+"-old.md", handoffText(daysAgo(20), "", "Old work."))
	write(t, vault, dir+daysAgo(14)+"-mails.md", handoffText(daysAgo(14), "status: open\n", "Mail work."))
	write(t, vault, dir+daysAgo(1)+"-exports.md", handoffText(daysAgo(1), "",
		"Goal\x1b[2K text. [[csv-export]] [[projects/alpha/decisions/csv-export|again]] [caching](../topics/caching.md)\n[[brief]] [[gone]] [out](../../../../secret.md) `[[code]]`"))
	write(t, vault, dir+daysAgo(1)+"-exports.conflict-laptop.md", handoffText(daysAgo(1), "", "Their work."))
	write(t, vault, dir+daysAgo(0)+"-finished.md", handoffText(daysAgo(0), "status: done\n", "Finished work."))
	write(t, vault, filepath.Join("..", "secret.md"), "---\nstatus: leaked\n---\n# Leaked\n")
	before := snapshot(t, vault)

	code, out, errOut := brain("resume")
	if code != exitFound || errOut != "" || !strings.HasPrefix(out, "resume: "+dir+daysAgo(1)+"-exports.md, "+daysAgo(1)+"\nbrief: ") {
		t.Fatalf("exit %d, %q, errors %q", code, out, errOut)
	}
	for _, want := range []string{
		"\n# Exports\n\nGoal[2K text.",
		"  projects/alpha/decisions/csv-export.md  Exports are CSV, 2026-03-01, superseded by alpha/new\n",
		"  projects/alpha/topics/caching.md  Lifetime, 2026-04-01\n",
		"  projects/alpha/brief.md  Alpha, 2026-01-02\n",
		"  gone  not found\n",
		"  ../../../../secret.md  not found\n",
		"-exports.conflict-laptop.md, " + daysAgo(1) + ", conflict copy\n",
		"-mails.md, " + daysAgo(14) + "\n",
		"-old.md, " + daysAgo(20) + ", possibly stale\n",
	} {
		if !strings.Contains(out, want) {
			t.Errorf("no %q in %s", want, out)
		}
	}
	for _, not := range []string{"Leaked", "leaked", "Finished", "finished", "Mail work", "Old work", "Their work", "code  "} {
		if strings.Contains(out, not) {
			t.Errorf("%q in %s", not, out)
		}
	}
	if strings.Count(out, "csv-export.md") != 1 {
		t.Errorf("a record is listed twice: %s", out)
	}

	for _, name := range []string{daysAgo(20) + "-old", dir + daysAgo(20) + "-old.md"} {
		if code, got := resumeJSON(t, name); code != exitFound || !got.Handoff.Stale || got.Text != "# Exports\n\nOld work." || len(got.Others) != 3 {
			t.Errorf("%s: exit %d, %+v", name, code, got)
		}
	}
	if _, got := resumeJSON(t, daysAgo(0)+"-finished"); got.Handoff == nil || got.Handoff.Status != "done" {
		t.Errorf("a finished one by name: %+v", got.Handoff)
	}
	if code, _ := resumeJSON(t, "projects/beta/handoffs/"+daysAgo(20)+"-old"); code != exitNone {
		t.Errorf("another project's path: exit %d", code)
	}
	if diff := changed(before, snapshot(t, vault)); diff != "" {
		t.Errorf("resume wrote %s", diff)
	}
}

func TestResumeProject(t *testing.T) {
	vault, work := newNotes(t)
	write(t, vault, "projects/beta/handoffs/2026-01-02-x.md", "No date in the front matter. "+strings.Repeat("é", maxHandoffText))
	code, got := resumeJSON(t, "--project", "beta")
	if code != exitFound || got.Handoff.Date != "2026-01-02" || !got.Handoff.Stale || !got.Cut || len(got.Text) > maxHandoffText || strings.Contains(got.Text, "�") {
		t.Errorf("exit %d, %+v, %d bytes", code, got.Handoff, len(got.Text))
	}
	if code, _, _ := brain("resume", "--project", "nobody"); code != exitUsage {
		t.Errorf("unknown project: exit %d", code)
	}
	if code, _, _ := brain("resume", "a", "b"); code != exitUsage {
		t.Errorf("two handoffs: exit %d", code)
	}
	twin := filepath.Join(work, "twin")
	mkdir(t, twin)
	t.Chdir(twin)
	if code, got := resumeJSON(t); code != exitAmbiguous || len(got.Projects) != 2 {
		t.Errorf("two projects: exit %d, %+v", code, got)
	}
	t.Chdir(work)
	if code, _ := resumeJSON(t); code != exitNone {
		t.Errorf("no project: exit %d", code)
	}
	t.Setenv("BRAIN_DIR", filepath.Join(work, "nothing"))
	if code, _ := resumeJSON(t); code != exitUnavailable {
		t.Errorf("no Brain: exit %d", code)
	}
	if err := os.Symlink(work, filepath.Join(vault, "projects/twin1/handoffs")); err != nil {
		t.Fatal(err)
	}
	write(t, work, "2026-01-01-x.md", "outside")
	t.Setenv("BRAIN_DIR", vault)
	if code, _, _ := brain("resume", "--project", "twin1"); code != exitNone {
		t.Errorf("a folder outside the Brain: exit %d", code)
	}
}

// A handoff that was proposed and saved in one session is what the next one gets.
func TestHandoffRoundTrip(t *testing.T) {
	newNotes(t)
	name := "projects/alpha/handoffs/" + daysAgo(0) + "-exports"
	body := "## Goal\n\na\n\n## State\n\nb\n\n## Unverified\n\nc\n\n## Checks\n\nd\n\n## Next\n\ne"
	got := mustPropose(t, handoffText(daysAgo(0), "", body), name)
	if len(got.Warnings) != 0 {
		t.Errorf("warnings: %q", got.Warnings)
	}
	mustSave(t, got.Proposal)
	if code, back := resumeJSON(t); code != exitFound || back.Text != "# Exports\n\n"+body {
		t.Errorf("exit %d, %q", code, back.Text)
	}

	got = mustPropose(t, handoffText(daysAgo(0), "", "## Goal\n\na\n\n## next\n\nb"), name)
	if len(got.Warnings) != 1 || !strings.HasSuffix(got.Warnings[0], "headings State, Unverified, Checks") {
		t.Errorf("warnings: %q", got.Warnings)
	}
	if got := proposeJSON(t, handoffText(daysAgo(0), "status: accepted\n", body), name); got.Outcome != "refused" {
		t.Errorf("another status: %+v", got)
	}

	mustSave(t, mustPropose(t, handoffText(daysAgo(0), "status: done\n", "Finished."), name).Proposal)
	if code, _ := resumeJSON(t); code != exitNone {
		t.Errorf("after it is done: exit %d", code)
	}
}
