package main

import (
	"encoding/json"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
	"time"
)

const lifeIndex = `# Index

## Active

- [[projects/velox/brief|Velox]] a bot
- [[projects/velox-cli/brief|Velox CLI]] a framework

## Dormant

- [[projects/beta/brief|Beta]]

## Archived

- [[archive/projects/old/brief|Old]]

## Knowledge

- [[knowledge/x|X]] about velox
`

// newLife is a vault with a project, another one whose id begins with its id, and links between them.
func newLife(t *testing.T) string {
	t.Helper()
	vault, _ := newVault(t)
	write(t, vault, "INDEX.md", lifeIndex)
	write(t, vault, "projects/beta/brief.md", "# Beta\n")
	write(t, vault, "projects/velox/project.yml", "id: velox\nname: Velox\nstatus: active\nstatus_confirmed: 2026-01-01\nremotes: []\n")
	write(t, vault, "projects/velox/brief.md", "---\nupdated: 2026-01-01\n---\n# Velox\n\n[k](../../knowledge/x.md) [cli](../velox-cli/brief.md) [t](topics/a.md) [[projects/velox/topics/a]]\n")
	write(t, vault, "projects/velox/topics/a.md", "# A\n\n[up](../brief.md) [k](../../../knowledge/x.md#part)\n\n[ref]: ../../../knowledge/x.md\n")
	write(t, vault, "projects/velox/.hidden", "secret place [x](../../knowledge/x.md)\n")
	write(t, vault, "projects/velox/logo.bin", "\x00\xff\x01")
	write(t, vault, "projects/velox/run.sh", "#!/bin/sh\n")
	write(t, vault, "projects/velox-cli/project.yml", "id: velox-cli\nstatus: active\n")
	write(t, vault, "projects/velox-cli/brief.md", "# CLI\n\n[[projects/velox-cli/brief]] [v](../velox/brief.md)\n")
	write(t, vault, "archive/projects/old/brief.md", "# Old\n")
	write(t, vault, "knowledge/x.md", "# X\n\n[[projects/velox/brief|the bot]] and [notes](../projects/velox/topics/a.md)\nvelox needs care\nvelox-cli does not\n`[[projects/velox/brief]]`\n")
	write(t, vault, "archive/logs/l.md", "Worked on velox.\n")
	for name, mode := range map[string]fs.FileMode{"run.sh": 0o755, "logo.bin": 0o600, "topics": 0o750} {
		if err := os.Chmod(filepath.Join(vault, "projects/velox", name), mode); err != nil {
			t.Fatal(err)
		}
	}
	outside := t.TempDir()
	write(t, outside, "keep", "outside\n")
	if err := os.Symlink(outside, filepath.Join(vault, "projects/velox/out")); err != nil {
		t.Fatal(err)
	}
	return vault
}

// everything is every path of a vault with its mode and content or target.
func everything(t *testing.T, vault string) map[string]string {
	t.Helper()
	files := map[string]string{}
	err := filepath.WalkDir(vault, func(file string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		info, err := d.Info()
		if err != nil {
			return err
		}
		rel, _ := filepath.Rel(vault, file)
		if rel == "archive/projects" || rel == "archive" {
			return nil
		}
		text := info.Mode().String() + " "
		switch {
		case d.Type().IsRegular():
			data, err := os.ReadFile(file)
			files[rel] = text + string(data)
			return err
		case d.Type()&fs.ModeSymlink != 0:
			files[rel], err = os.Readlink(file)
			return err
		}
		files[rel] = text
		return nil
	})
	if err != nil {
		t.Fatal(err)
	}
	return files
}

func lifeJSON(t *testing.T, args ...string) lifecycleAnswer {
	t.Helper()
	code, out, errOut := brain(append([]string{"lifecycle", "--json"}, args...)...)
	var got lifecycleAnswer
	if err := json.Unmarshal([]byte(out), &got); err != nil {
		t.Fatalf("%v: exit %d, %v in %q, errors %q", args, code, err, out, errOut)
	}
	if strings.Contains(out, "null") || (code == exitFound) != (got.Outcome == "proposed") {
		t.Errorf("%v: exit %d, output %q", args, code, out)
	}
	return got
}

func mustLife(t *testing.T, args ...string) lifecycleAnswer {
	t.Helper()
	got := lifeJSON(t, args...)
	if got.Outcome != "proposed" {
		t.Fatalf("%v: refused: %q", args, got.Reasons)
	}
	return got
}

func saveJSON(t *testing.T, command, id string) (int, saveAnswer) {
	t.Helper()
	code, out, errOut := brain(command, id, "--json")
	var got saveAnswer
	if err := json.Unmarshal([]byte(out), &got); err != nil {
		t.Fatalf("%s: exit %d, %v in %q, errors %q", command, code, err, out, errOut)
	}
	return code, got
}

func mustRun(t *testing.T, command, id, outcome string) saveAnswer {
	t.Helper()
	code, got := saveJSON(t, command, id)
	if code != exitFound || got.Outcome != outcome {
		t.Fatalf("%s: exit %d, %+v", command, code, got)
	}
	return got
}

func same(t *testing.T, want, have map[string]string) {
	t.Helper()
	if diff := changed(want, have); diff != "" {
		t.Errorf("differs: %s", diff)
	}
}

func read(t *testing.T, vault, rel string) string {
	t.Helper()
	data, err := os.ReadFile(filepath.Join(vault, rel))
	if err != nil {
		t.Fatal(err)
	}
	return string(data)
}

func noBroken(t *testing.T, vault string, notes ...string) {
	t.Helper()
	for _, rel := range notes {
		if broken := brokenLinks(vault, rel, read(t, vault, rel)); len(broken) > 0 {
			t.Errorf("%s: broken %v in %q", rel, broken, read(t, vault, rel))
		}
	}
}

func TestArchiveAndBack(t *testing.T) {
	vault := newLife(t)
	before := everything(t, vault)
	got := mustLife(t, "velox", "archive")
	same(t, before, everything(t, vault))
	if len(got.Moves) != 1 || got.Moves[0] != (move{"projects/velox", "archive/projects/velox"}) || len(got.Deletes) != 0 {
		t.Errorf("%+v", got)
	}
	var mentioned []string
	for _, m := range got.Mentions {
		mentioned = append(mentioned, m.Path+" "+m.Text)
	}
	for _, want := range []string{"knowledge/x.md velox needs care", "knowledge/x.md `[[projects/velox/brief]]`", "archive/logs/l.md Worked on velox.", "INDEX.md - [[knowledge/x|X]] about velox"} {
		if !slices.Contains(mentioned, want) {
			t.Errorf("no mention %q in %q", want, mentioned)
		}
	}
	if slices.Contains(mentioned, "knowledge/x.md velox-cli does not") {
		t.Error("velox-cli counts as velox")
	}

	saved := mustRun(t, "save", got.Proposal, "saved")
	state, _ := stateDir()
	if saved.Backup != backupDir(state, got.Proposal) || len(saved.Warnings) != 0 {
		t.Errorf("%+v", saved)
	}
	if info, err := os.Stat(saved.Backup); err != nil || info.Mode().Perm() != 0o700 {
		t.Errorf("backup: %v %v", info, err)
	}
	const at = "archive/projects/velox/"
	noBroken(t, vault, at+"brief.md", at+"topics/a.md", "knowledge/x.md", "INDEX.md", "projects/velox-cli/brief.md")
	today := time.Now().Format(time.DateOnly)
	if yml := read(t, vault, at+"project.yml"); !strings.Contains(yml, "status: archived\nstatus_confirmed: "+today+"\n") || !strings.Contains(yml, "archived: "+today) {
		t.Errorf("yml %q", yml)
	}
	if index := read(t, vault, "INDEX.md"); !strings.Contains(index, "- [[archive/projects/old/brief|Old]]\n- [["+at+"brief|Velox]] a bot\n\n## Knowledge") {
		t.Errorf("index %q", index)
	}
	for rel, want := range map[string]string{
		at + "topics/a.md": "[ref]: ../../../../knowledge/x.md", at + "brief.md": "[cli](../../../projects/velox-cli/brief.md) [t](topics/a.md)",
		"projects/velox-cli/brief.md": "[[projects/velox-cli/brief]] [v](../../archive/projects/velox/brief.md)",
		"knowledge/x.md":              "`[[projects/velox/brief]]`", at + ".hidden": "[x](../../knowledge/x.md)",
	} {
		if !strings.Contains(read(t, vault, rel), want) {
			t.Errorf("%s: no %q in %q", rel, want, read(t, vault, rel))
		}
	}

	if again := lifeJSON(t, "velox", "archive"); again.Outcome != "refused" || again.Proposal != "" {
		t.Errorf("archived twice: %+v", again)
	}
	archived := everything(t, vault)
	back := mustLife(t, "velox", "active")
	mustRun(t, "save", back.Proposal, "saved")
	noBroken(t, vault, "projects/velox/brief.md", "projects/velox/topics/a.md", "knowledge/x.md", "INDEX.md", "projects/velox-cli/brief.md")
	if strings.Contains(read(t, vault, "projects/velox/project.yml"), "archived") {
		t.Error("still says archived")
	}
	mustRun(t, "undo", back.Proposal, "undone")
	same(t, archived, everything(t, vault))
	mustRun(t, "undo", got.Proposal, "undone")
	same(t, before, everything(t, vault))
	mustRun(t, "forget", got.Proposal, "forgotten")
	if code, _ := saveJSON(t, "undo", got.Proposal); code != exitRefused {
		t.Errorf("undo after forget: exit %d", code)
	}
	if code, _ := saveJSON(t, "forget", got.Proposal); code != exitRefused {
		t.Errorf("forget twice: exit %d", code)
	}
}

func TestDormantAndDelete(t *testing.T) {
	for _, change := range []string{"dormant", "delete"} {
		t.Run(change, func(t *testing.T) {
			vault := newLife(t)
			before := everything(t, vault)
			got := mustLife(t, "velox", change)
			saved := mustRun(t, "save", got.Proposal, "saved")
			index := read(t, vault, "INDEX.md")
			if change == "dormant" {
				if !strings.Contains(index, "- [[projects/beta/brief|Beta]]\n- [[projects/velox/brief|Velox]] a bot\n\n## Archived") {
					t.Errorf("index %q", index)
				}
			} else {
				if _, err := os.Lstat(filepath.Join(vault, "projects/velox")); err == nil || strings.Contains(index, "velox/brief") || !strings.Contains(index, "velox-cli") {
					t.Errorf("not deleted: %q", index)
				}
				if !slices.Contains(got.Deletes, "projects/velox/logo.bin") || !slices.Contains(got.Deletes, "projects/velox/out") ||
					!strings.Contains(strings.Join(got.Warnings, " "), "Git history") {
					t.Errorf("%+v", got)
				}
				if data, err := os.ReadFile(filepath.Join(saved.Backup, "files/logo.bin")); err != nil || string(data) != "\x00\xff\x01" {
					t.Errorf("backup: %q %v", data, err)
				}
				link := before["projects/velox/out"]
				if _, err := os.Stat(filepath.Join(link, "keep")); err != nil {
					t.Errorf("followed the link: %v", err)
				}
			}
			mustRun(t, "undo", got.Proposal, "undone")
			same(t, before, everything(t, vault))
		})
	}
}

func TestDeleteArchived(t *testing.T) {
	vault := newLife(t)
	before := everything(t, vault)
	got := mustLife(t, "old", "delete")
	mustRun(t, "save", got.Proposal, "saved")
	if _, err := os.Lstat(filepath.Join(vault, "archive/projects/old")); err == nil || strings.Contains(read(t, vault, "INDEX.md"), "old/brief") {
		t.Error("not deleted")
	}
	mustRun(t, "undo", got.Proposal, "undone")
	same(t, before, everything(t, vault))
}

func TestLifecycleRefuses(t *testing.T) {
	vault := newLife(t)
	for _, id := range []string{"../x", "", ".", "nobody", "projects/velox"} {
		if got := lifeJSON(t, id, "delete"); got.Outcome != "refused" || got.Proposal != "" {
			t.Errorf("%q: %+v", id, got)
		}
	}
	if got := lifeJSON(t, "velox", "active"); got.Outcome != "refused" {
		t.Errorf("active already: %+v", got)
	}
	for _, command := range []string{"undo", "forget"} {
		if code, _, _ := brain(command, "../x"); code != exitUsage {
			t.Errorf("%s: a path as an id: exit %d", command, code)
		}
		if code, got := saveJSON(t, command, "00000000"); code != exitRefused || got.Outcome != "refused" {
			t.Errorf("%s without a backup: %d %+v", command, code, got)
		}
	}
	if a, b := mustLife(t, "velox", "delete"), mustLife(t, "velox", "delete"); a.Proposal == b.Proposal {
		t.Error("the same id twice")
	}

	for name, meddle := range map[string]func(){
		"added":   func() { write(t, vault, "projects/velox/new.md", "new\n") },
		"removed": func() { _ = os.Remove(filepath.Join(vault, "projects/velox/new.md")) },
		"changed": func() { write(t, vault, "projects/velox/logo.bin", "other") },
		"link":    func() { write(t, vault, "knowledge/new.md", "[[projects/velox/brief]]\n") },
	} {
		if name == "removed" {
			write(t, vault, "projects/velox/new.md", "new\n")
		}
		got := mustLife(t, "velox", "archive")
		meddle()
		before := everything(t, vault)
		if code, saved := saveJSON(t, "save", got.Proposal); code != exitRefused || saved.Backup != "" {
			t.Errorf("%s: %d %+v", name, code, saved)
		}
		same(t, before, everything(t, vault))
	}
}

// Every cleanup changes INDEX.md; an earlier one can still be undone.
func TestUndoAfterAnotherProject(t *testing.T) {
	vault := newLife(t)
	first := mustLife(t, "velox", "archive")
	mustRun(t, "save", first.Proposal, "saved")
	write(t, vault, "archive/projects/velox/.DS_Store", "finder")
	write(t, vault, "archive/projects/velox/topics/new.md", "new\n")
	second := mustLife(t, "beta", "delete")
	mustRun(t, "save", second.Proposal, "saved")

	mustRun(t, "undo", first.Proposal, "undone")
	index := read(t, vault, "INDEX.md")
	if !strings.Contains(index, "- [[projects/velox/brief|Velox]] a bot\n") || strings.Contains(index, "beta") || strings.Contains(index, "archive/projects/velox") {
		t.Errorf("index %q", index)
	}
	if read(t, vault, "projects/velox/topics/new.md") != "new\n" || read(t, vault, "projects/velox/.DS_Store") != "finder" {
		t.Error("newer files are lost")
	}
	if _, err := os.Lstat(filepath.Join(vault, "projects/beta")); err == nil {
		t.Error("the other change is undone too")
	}
	before := everything(t, vault)
	if got := mustRun(t, "undo", first.Proposal, "undone"); len(got.Files) != 0 {
		t.Errorf("undo twice: %v", got.Files)
	}
	same(t, before, everything(t, vault))
}

func TestUndoRefuses(t *testing.T) {
	for name, meddle := range map[string]func(vault string){
		"conflict": func(vault string) {
			write(t, vault, "archive/projects/velox/project.yml", "id: velox\nstatus: other\n")
		},
		"gone": func(vault string) { _ = os.Remove(filepath.Join(vault, "knowledge/x.md")) },
		"both folders": func(vault string) {
			write(t, vault, "projects/velox/new.md", "new\n")
		},
	} {
		vault := newLife(t)
		got := mustLife(t, "velox", "archive")
		mustRun(t, "save", got.Proposal, "saved")
		meddle(vault)
		before := everything(t, vault)
		if code, undone := saveJSON(t, "undo", got.Proposal); code != exitRefused || len(undone.Reasons) != 1 {
			t.Errorf("%s: %d %+v", name, code, undone)
		}
		same(t, before, everything(t, vault))
	}

	vault := newLife(t)
	got := mustLife(t, "velox", "delete")
	mustRun(t, "save", got.Proposal, "saved")
	write(t, vault, "projects/velox/new.md", "new\n")
	before := everything(t, vault)
	if code, _ := saveJSON(t, "undo", got.Proposal); code != exitRefused {
		t.Errorf("a new folder where one was deleted: %d", code)
	}
	same(t, before, everything(t, vault))
}

// A save that was stopped after writing files, before or after moving the folder away.
func TestUndoHalfDone(t *testing.T) {
	for _, name := range []string{"archive", "delete", "delete, folder set aside"} {
		vault := newLife(t)
		before := everything(t, vault)
		action, aside, _ := strings.Cut(name, ",")
		got := mustLife(t, "velox", action)
		state, _ := stateDir()
		data, err := os.ReadFile(filepath.Join(state, got.Proposal+".json"))
		if err != nil {
			t.Fatal(err)
		}
		var stored proposal
		if err := json.Unmarshal(data, &stored); err != nil {
			t.Fatal(err)
		}
		p, err := planLifecycle(vault, "velox", action, stored.Lifecycle.Made, io.Discard)
		if err != nil {
			t.Fatal(err)
		}
		if err := writeBackup(backupDir(state, got.Proposal), vault, p); err != nil {
			t.Fatal(err)
		}
		for _, c := range p.Changes {
			if err := writeChange(vault, c); err != nil {
				t.Fatal(err)
			}
		}
		trash := filepath.Join(vault, "projects/.brain-delete-"+got.Proposal)
		if aside != "" {
			if err := os.Rename(filepath.Join(vault, "projects/velox"), trash); err != nil {
				t.Fatal(err)
			}
		}
		mustRun(t, "undo", got.Proposal, "undone")
		same(t, before, everything(t, vault))
	}
}

// Neighbouring lines of INDEX.md do not merge; everything else still goes back.
func TestUndoLeavesIndexThatDoesNotMerge(t *testing.T) {
	vault := newLife(t)
	first := mustLife(t, "velox", "delete")
	mustRun(t, "save", first.Proposal, "saved")
	second := mustLife(t, "velox-cli", "delete")
	mustRun(t, "save", second.Proposal, "saved")
	mustRun(t, "forget", second.Proposal, "forgotten")
	index := read(t, vault, "INDEX.md")
	code, out, _ := brain("undo", first.Proposal)
	if code != exitFound || !strings.Contains(out, "warning: INDEX.md was left as it is") || !strings.Contains(out, "- [[projects/velox/brief|Velox]] a bot") {
		t.Fatalf("exit %d, %s", code, out)
	}
	if read(t, vault, "INDEX.md") != index || read(t, vault, "projects/velox/logo.bin") != "\x00\xff\x01" {
		t.Error("not as expected")
	}
}

func TestTrashWithSomethingNewIsKept(t *testing.T) {
	vault := newLife(t)
	got := mustLife(t, "velox", "delete")
	tree, err := readTree(filepath.Join(vault, "projects/velox"))
	if err != nil {
		t.Fatal(err)
	}
	mustRun(t, "save", got.Proposal, "saved")
	trash := filepath.Join(vault, "projects/.brain-delete-"+got.Proposal)
	write(t, trash, "late.md", "late\n")
	if warning := dropTrash(trash, tree); !strings.Contains(warning, trash) {
		t.Errorf("save: %q", warning)
	}
	undone := mustRun(t, "undo", got.Proposal, "undone")
	if !strings.Contains(strings.Join(undone.Warnings, " "), trash) || read(t, trash, "late.md") != "late\n" {
		t.Errorf("%q", undone.Warnings)
	}
}

func TestMoveIntoEmptyListAtTheEnd(t *testing.T) {
	for after, want := range map[string]string{
		"## Dormant":     "## Dormant\n- x",
		"## Dormant\n":   "## Dormant\n- x\n",
		"## Dormant\n\n": "## Dormant\n\n- x\n",
	} {
		lines := strings.Split("## Active\n- x\n"+after, "\n")
		if got, _ := moveItems(lines, map[int]bool{1: true}, "Dormant"); got != "## Active\n"+want {
			t.Errorf("%q: %q", after, got)
		}
	}
}

// A status change only touches its own files, so other notes of the project may change in between.
func TestStatusKeepsNewerNotes(t *testing.T) {
	vault := newLife(t)
	got := mustLife(t, "velox", "dormant")
	write(t, vault, "projects/velox/new.md", "new\n")
	mustRun(t, "save", got.Proposal, "saved")
	write(t, vault, "projects/velox/brief.md", "newer\n")
	mustRun(t, "undo", got.Proposal, "undone")
	if read(t, vault, "projects/velox/brief.md") != "newer\n" || !strings.Contains(read(t, vault, "projects/velox/project.yml"), "status: active") {
		t.Error("undo lost a note or did not undo")
	}
}

func TestLifecycleAllOrNothing(t *testing.T) {
	if os.Getuid() == 0 {
		t.Skip("root can write everywhere")
	}
	lock := func(t *testing.T, dir string, f func()) {
		t.Helper()
		if err := os.Chmod(dir, 0o555); err != nil {
			t.Fatal(err)
		}
		defer func() { _ = os.Chmod(dir, 0o755) }()
		f()
	}
	for change, shut := range map[string]string{"archive": "archive/projects", "delete": "projects"} {
		vault := newLife(t)
		got := mustLife(t, "velox", change)
		before := everything(t, vault)
		lock(t, filepath.Join(vault, shut), func() {
			if code, saved := saveJSON(t, "save", got.Proposal); code != exitRefused {
				t.Errorf("%s: %d %+v", change, code, saved)
			}
		})
		same(t, before, everything(t, vault))
		state, _ := stateDir()
		if _, err := os.Lstat(backupDir(state, got.Proposal)); err == nil {
			t.Errorf("%s: the backup of a failed save is still there", change)
		}
		mustRun(t, "save", got.Proposal, "saved")

		// The vault's own folder holds INDEX.md, which is written after other changes.
		after := everything(t, vault)
		lock(t, vault, func() {
			if code, undone := saveJSON(t, "undo", got.Proposal); code != exitRefused {
				t.Errorf("undo %s: %d %+v", change, code, undone)
			}
		})
		same(t, after, everything(t, vault))
		mustRun(t, "undo", got.Proposal, "undone")
	}
}

func TestIndexWithoutLineOrList(t *testing.T) {
	for _, index := range []string{"# Index\n", "## Active\n- [[projects/velox/brief|Velox]]\n"} {
		vault := newLife(t)
		write(t, vault, "INDEX.md", index)
		got := mustLife(t, "velox", "dormant")
		if !strings.Contains(strings.Join(got.Warnings, " "), "INDEX.md has no") {
			t.Errorf("%q: %q", index, got.Warnings)
		}
		mustRun(t, "save", got.Proposal, "saved")
		if read(t, vault, "INDEX.md") != index {
			t.Errorf("%q: %q", index, read(t, vault, "INDEX.md"))
		}
	}
}

func TestLifecyclePlain(t *testing.T) {
	newLife(t)
	code, out, _ := brain("lifecycle", "velox", "delete")
	id := strings.TrimSuffix(strings.Fields(out)[1], ":")
	for _, want := range []string{"delete: projects/velox/logo.bin\n", "- - [[projects/velox/brief|Velox]]", "stays as it is: knowledge/x.md:4  velox needs care", "brain save " + id} {
		if code != exitFound || !strings.Contains(out, want) {
			t.Errorf("no %q in %s", want, out)
		}
	}
	if _, out, _ = brain("save", id); !strings.Contains(out, "\nbackup: ") || !strings.Contains(out, "undo: brain undo "+id+"\n") {
		t.Errorf("save: %s", out)
	}
	if _, out, _ = brain("undo", id); !strings.Contains(out, "put back: ") {
		t.Errorf("undo: %s", out)
	}
	if _, out, _ = brain("forget", id); !strings.Contains(out, "forgotten") {
		t.Errorf("forget: %s", out)
	}
}
