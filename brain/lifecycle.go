package main

import (
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"os"
	"os/exec"
	"path"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"time"
	"unicode/utf8"
)

// lifecycle is what a proposal does besides changing text. save builds the whole proposal again and compares, so
// everything that the owner was shown is in it.
type lifecycle struct {
	Project  string    `json:"project"`
	Change   string    `json:"change"`
	Made     string    `json:"made"`
	Folder   string    `json:"folder"`
	To       string    `json:"to"` // empty when the folder stays where it is, or is deleted
	Tree     []node    `json:"tree"`
	Mentions []mention `json:"mentions"`
	Warnings []string  `json:"warnings"`
}

// node is a folder, file or link of a project's folder. Path is relative to that folder.
type node struct {
	Path string      `json:"path"`
	Type string      `json:"type"` // d, f or l
	Mode fs.FileMode `json:"mode"`
	Hash string      `json:"hash"`
	Link string      `json:"link"`
}

type mention struct {
	Path string `json:"path"`
	Line int    `json:"line"`
	Text string `json:"text"`
}

type move struct {
	From string `json:"from"`
	To   string `json:"to"`
}

type lifecycleAnswer struct {
	SchemaVersion int       `json:"schema_version"`
	Outcome       string    `json:"outcome"` // proposed, refused or unavailable
	Proposal      string    `json:"proposal"`
	Project       string    `json:"project"`
	Change        string    `json:"change"`
	Edits         []edit    `json:"edits"`
	Moves         []move    `json:"moves"`
	Deletes       []string  `json:"deletes"`
	Mentions      []mention `json:"mentions"`
	Warnings      []string  `json:"warnings"`
	Reasons       []string  `json:"reasons"`
}

var (
	statusHeading = map[string]string{"active": "Active", "dormant": "Dormant", "archive": "Archived"}
	referenceLink = regexp.MustCompile(`^\s*\[[^\]^]+\]:\s*([^\s#<]+)`)
)

func runLifecycle(args []string, stdout, stderr io.Writer) int {
	flags := flag.NewFlagSet("lifecycle", flag.ContinueOnError)
	asJSON := flags.Bool("json", false, "")
	rest, err := parseArgs(flags, args)
	if errors.Is(err, flag.ErrHelp) {
		fmt.Fprint(stdout, usage)
		return 0
	}
	if err != nil {
		return usageError(stderr, "%v", err)
	}
	if len(rest) != 2 || rest[1] != "delete" && statusHeading[rest[1]] == "" {
		return usageError(stderr, "lifecycle needs a project id and one of active, dormant, archive or delete")
	}
	vault, err := vaultDir()
	if err != nil {
		return usageError(stderr, "%v", err)
	}

	answer := lifecycleAnswer{
		SchemaVersion: schemaVersion, Project: rest[0], Change: rest[1], Edits: []edit{}, Moves: []move{},
		Deletes: []string{}, Mentions: []mention{}, Warnings: []string{}, Reasons: []string{},
	}
	code := exitFound
	var p proposal
	if _, statErr := os.ReadDir(filepath.Join(vault, "projects")); statErr != nil {
		answer.Outcome, code = "unavailable", exitUnavailable
	} else if p, err = planLifecycle(vault, rest[0], rest[1], time.Now().Format(time.RFC3339Nano), stderr); err == nil {
		answer.Proposal, err = storeProposal(p)
	}
	switch {
	case code != exitFound:
	case err != nil:
		answer.Outcome, code = "refused", exitRefused
		answer.Reasons = append(answer.Reasons, err.Error())
	default:
		answer.Outcome = "proposed"
		l := p.Lifecycle
		for _, c := range p.Changes {
			answer.Edits = append(answer.Edits, edit{c.Path, hideSecrets(diffLines(c.before, c.After))})
		}
		if l.To != "" {
			answer.Moves = append(answer.Moves, move{l.Folder, l.To})
		}
		if l.Change == "delete" {
			for _, n := range l.Tree {
				if n.Type != "d" {
					answer.Deletes = append(answer.Deletes, l.Folder+"/"+n.Path)
				}
			}
		}
		for _, m := range l.Mentions {
			m.Text = hideSecrets(m.Text)
			answer.Mentions = append(answer.Mentions, m)
		}
		answer.Warnings = append(answer.Warnings, l.Warnings...)
	}

	if *asJSON {
		writeJSON(stdout, answer)
	} else {
		fmt.Fprint(stdout, answer.text(vault))
	}
	return code
}

func (a lifecycleAnswer) text(vault string) string {
	switch a.Outcome {
	case "unavailable":
		return fmt.Sprintf("unavailable: no readable Brain at %s\n", vault)
	case "refused":
		return refusal(a.Reasons)
	}
	var b strings.Builder
	fmt.Fprintf(&b, "proposal %s: %s %s\n", a.Proposal, a.Change, visible(a.Project))
	for _, w := range a.Warnings {
		fmt.Fprintf(&b, "  warning: %s\n", visible(w))
	}
	for _, e := range a.Edits {
		fmt.Fprintf(&b, "\n%s\n", visible(e.Path))
		for _, line := range splitLines(e.Diff) {
			fmt.Fprintln(&b, visible(line))
		}
	}
	b.WriteString("\n")
	for _, m := range a.Moves {
		fmt.Fprintf(&b, "move: %s to %s\n", visible(m.From), visible(m.To))
	}
	for _, file := range a.Deletes {
		fmt.Fprintf(&b, "delete: %s\n", visible(file))
	}
	for _, m := range a.Mentions {
		fmt.Fprintf(&b, "stays as it is: %s:%d  %s\n", visible(m.Path), m.Line, visible(m.Text))
	}
	fmt.Fprintf(&b, "\nNothing is written yet. After the owner's yes: brain save %s\n", a.Proposal)
	return b.String()
}

// planLifecycle works out everything that a change of a project's life does. It writes nothing.
func planLifecycle(vault, id, action, made string, stderr io.Writer) (proposal, error) {
	none := proposal{}
	root, err := filepath.EvalSymlinks(vault)
	if err != nil {
		return none, err
	}
	all, err := loadProjects(root, stderr)
	if err != nil {
		return none, err
	}
	found := projectsWithID(all, id)
	if len(found) != 1 {
		if len(found) == 0 {
			return none, fmt.Errorf("no project has the id %q", id)
		}
		return none, fmt.Errorf("%d projects have the id %q", len(found), id)
	}
	p := found[0]
	name := path.Base(p.Path)
	archived := strings.HasPrefix(p.Path, "archive/")
	l := &lifecycle{Project: id, Change: action, Made: made, Folder: p.Path, Mentions: []mention{}, Warnings: []string{}}

	status := action
	switch action {
	case "archive":
		status = "archived"
		if !archived {
			l.To = "archive/projects/" + name
		}
	case "active", "dormant":
		if archived {
			l.To = "projects/" + name
		}
	}
	if action != "delete" && l.To == "" && p.Status == status {
		return none, fmt.Errorf("%s is %s already", id, status)
	}

	yml, _, err := readRecord(root, p.Path+"/project.yml")
	if err != nil {
		return none, err
	}
	if l.To != "" {
		if _, _, err := readRecord(root, l.To+"/project.yml"); err != nil {
			return none, err
		}
		if _, err := os.Lstat(filepath.Join(root, l.To)); !errors.Is(err, fs.ErrNotExist) {
			return none, fmt.Errorf("%s is there already", l.To)
		}
	}
	// A folder that stays where it is has only its changed files to lose.
	if l.To != "" || action == "delete" {
		if l.Tree, err = readTree(filepath.Join(root, p.Path)); err != nil {
			return none, err
		}
	}

	moved := func(rel string) string {
		if l.To != "" && within(rel, l.Folder) {
			return l.To + strings.TrimPrefix(rel, l.Folder)
		}
		return rel
	}
	var changes []change
	if action != "delete" {
		date := made[:len(time.DateOnly)]
		after := setYAML(setYAML(yml, "status", status), "status_confirmed", date)
		if action == "archive" {
			after = setYAML(after, "archived", date)
		} else {
			after = setYAML(after, "archived", "")
		}
		if !utf8.ValidString(yml) || parseProject(after).Status != status {
			return none, fmt.Errorf("%s/project.yml cannot be changed safely; edit it by hand", p.Path)
		}
		if after != yml {
			changes = append(changes, newChange(p.Path+"/project.yml", yml, true, after))
		}
	} else {
		l.Warnings = append(l.Warnings, "the Git history of the vault still has these notes")
	}

	notes, err := vaultNotes(root)
	if err != nil {
		return none, err
	}
	names := noteNames(root)
	there := vaultHas(root)
	word := regexp.MustCompile(`(?i)(^|[^\p{L}\p{N}_-])(` + regexp.QuoteMeta(id) + `|` + regexp.QuoteMeta(name) + `)($|[^\p{L}\p{N}_-])`)
	namesIt := func(rel, line string) bool {
		if word.MatchString(line) {
			return true
		}
		for _, k := range linksIn(line) {
			if target, _ := k.resolve(rel, there, names); within(target, l.Folder) {
				return true
			}
		}
		return false
	}
	indexed := false
	for _, rel := range notes {
		inside := within(rel, l.Folder)
		if inside && l.To == "" {
			continue
		}
		data, err := os.ReadFile(filepath.Join(root, rel))
		if err != nil {
			return none, err
		}
		before := string(data)
		lines := strings.Split(before, "\n")
		after := lines
		if l.To != "" {
			after = relink(lines, rel, l.Folder, moved)
		}
		items := map[int]bool{}
		if rel == "INDEX.md" {
			items = indexItems(lines, l.Folder, there, names)
			indexed = len(items) > 0
		}
		if !inside {
			for i, line := range lines {
				if !items[i] && line == after[i] && namesIt(rel, line) {
					l.Mentions = append(l.Mentions, mention{rel, i + 1, strings.TrimSpace(line)})
				}
			}
		}
		text := strings.Join(after, "\n")
		if len(items) > 0 {
			var warning string
			text, warning = moveItems(after, items, statusHeading[action])
			if warning != "" {
				l.Warnings = append(l.Warnings, warning)
			}
		}
		switch {
		case text == before:
		case !utf8.ValidString(before):
			l.Warnings = append(l.Warnings, rel+" is not UTF-8 and is left as it is; change its links by hand")
		default:
			changes = append(changes, newChange(rel, before, true, text))
		}
	}
	if !indexed {
		l.Warnings = append(l.Warnings, "INDEX.md has no line for this project under Active, Dormant or Archived")
	}
	if l.To != "" {
		for _, n := range l.Tree {
			if n.Type == "l" && !filepath.IsAbs(n.Link) && !within(path.Join(l.Folder, path.Dir(n.Path), n.Link), l.Folder) {
				l.Warnings = append(l.Warnings, l.Folder+"/"+n.Path+" is a link out of the folder and will lead elsewhere after the move")
			}
		}
	}
	return proposal{Vault: vault, Changes: changes, Lifecycle: l}, nil
}

// setYAML sets a top-level key of a project.yml, or removes it when the value is empty.
func setYAML(text, key, value string) string {
	end := "\n"
	if strings.Contains(text, "\r\n") {
		end = "\r\n"
	}
	var b strings.Builder
	set := false
	for line := range strings.Lines(text) {
		if !strings.HasPrefix(line, key+":") {
			b.WriteString(line)
			continue
		}
		set = true
		if value != "" {
			b.WriteString(key + ": " + value + line[len(strings.TrimRight(line, "\r\n")):])
		}
	}
	out := b.String()
	if !set && value != "" {
		if out != "" && !strings.HasSuffix(out, "\n") {
			out += end
		}
		out += key + ": " + value + end
	}
	return out
}

// vaultNotes lists the Markdown files. Hidden files and folders and links are left alone.
func vaultNotes(root string) ([]string, error) {
	var notes []string
	err := filepath.WalkDir(root, func(file string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if file != root && strings.HasPrefix(d.Name(), ".") {
			if d.IsDir() {
				return filepath.SkipDir
			}
			return nil
		}
		if d.Type().IsRegular() && strings.HasSuffix(d.Name(), ".md") {
			rel, err := filepath.Rel(root, file)
			notes = append(notes, filepath.ToSlash(rel))
			return err
		}
		return nil
	})
	return notes, err
}

// relink returns the lines of the note rel with every link still leading to the same file after the folder moved.
func relink(lines []string, rel, folder string, moved func(string) string) []string {
	out := slices.Clone(lines)
	fence := false
	from := path.Dir(moved(rel))
	for i, line := range lines {
		if t := strings.TrimSpace(line); strings.HasPrefix(t, "```") || strings.HasPrefix(t, "~~~") {
			fence = !fence
		}
		if fence {
			continue
		}
		code := codeSpan.FindAllStringIndex(line, -1)
		type swap struct {
			from, to int
			text     string
		}
		var swaps []swap
		find := func(pattern *regexp.Regexp, change func(string) string) {
			for _, m := range pattern.FindAllStringSubmatchIndex(line, -1) {
				if slices.ContainsFunc(code, func(c []int) bool { return m[0] >= c[0] && m[0] < c[1] }) {
					continue
				}
				if old := line[m[2]:m[3]]; change(old) != old {
					swaps = append(swaps, swap{m[2], m[3], change(old)})
				}
			}
		}
		find(wikiLink, func(target string) string {
			t := strings.TrimPrefix(strings.TrimSpace(strings.TrimSuffix(target, `\`)), "/")
			if !within(t, folder) {
				return target
			}
			return strings.Replace(target, folder, moved(folder), 1)
		})
		relative := func(target string) string {
			if strings.Contains(target, ":") || strings.HasPrefix(target, "/") || strings.HasPrefix(target, "<") {
				return target
			}
			plain := strings.ReplaceAll(target, "%20", " ")
			old := path.Join(path.Dir(rel), plain)
			if old == ".." || strings.HasPrefix(old, "../") || path.Join(from, plain) == moved(old) {
				return target
			}
			next, err := filepath.Rel(from, moved(old))
			if err != nil {
				return target
			}
			next = filepath.ToSlash(next)
			if strings.HasSuffix(plain, "/") {
				next += "/"
			}
			return strings.ReplaceAll(next, " ", "%20")
		}
		find(markdownLink, relative)
		find(referenceLink, relative)
		slices.SortFunc(swaps, func(a, b swap) int { return b.from - a.from })
		for _, s := range swaps {
			out[i] = out[i][:s.from] + s.text + out[i][s.to:]
		}
	}
	return out
}

// indexItems returns the lines of the status lists that are the project's: a list item whose first link leads into the
// folder, with the indented lines below it.
func indexItems(lines []string, folder string, there func(string) bool, names map[string][]string) map[int]bool {
	items := map[int]bool{}
	section, mine := false, false
	for i, line := range lines {
		if m := heading.FindStringSubmatch(strings.TrimRight(line, "\r")); m != nil {
			section, mine = m[1] == "Active" || m[1] == "Dormant" || m[1] == "Archived", false
			continue
		}
		switch {
		case strings.HasPrefix(line, "- "):
			mine = false
			if links := linksIn(line); section && len(links) > 0 {
				target, _ := links[0].resolve("INDEX.md", there, names)
				mine = within(target, folder) || within(path.Clean(links[0].target), folder)
			}
		case !strings.HasPrefix(line, " ") && !strings.HasPrefix(line, "\t") || strings.TrimSpace(line) == "":
			mine = false
		}
		if mine {
			items[i] = true
		}
	}
	return items
}

// moveItems takes the project's lines out of the index and puts them at the end of the list `to`, or nowhere when `to`
// is empty. A list that is not there leaves them where they are.
func moveItems(lines []string, items map[int]bool, to string) (text, warning string) {
	var rest, taken []string
	current, inPlace := "", true
	for i, line := range lines {
		if m := heading.FindStringSubmatch(strings.TrimRight(line, "\r")); m != nil {
			current = m[1]
		}
		if items[i] {
			taken = append(taken, line)
			inPlace = inPlace && current == to
		} else {
			rest = append(rest, line)
		}
	}
	if to == "" {
		return strings.Join(rest, "\n"), ""
	}
	start := slices.IndexFunc(rest, func(line string) bool {
		m := heading.FindStringSubmatch(strings.TrimRight(line, "\r"))
		return m != nil && m[1] == to
	})
	if inPlace || start < 0 {
		if !inPlace {
			warning = "INDEX.md has no list " + to + "; the project's line stays where it is"
		}
		return strings.Join(lines, "\n"), warning
	}
	end := start + 1
	for end < len(rest) && !heading.MatchString(strings.TrimRight(rest[end], "\r")) {
		end++
	}
	for end > start+1 && strings.TrimSpace(rest[end-1]) == "" {
		end--
	}
	if end == start+1 && end+1 < len(rest) && strings.TrimSpace(rest[end]) == "" {
		end++
		if end < len(rest) && heading.MatchString(rest[end]) {
			taken = append(taken, "")
		}
	}
	return strings.Join(slices.Insert(rest, end, taken...), "\n"), ""
}

// readTree describes everything in a folder without following links.
func readTree(dir string) ([]node, error) {
	var tree []node
	err := filepath.WalkDir(dir, func(file string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		rel, err := filepath.Rel(dir, file)
		if err != nil {
			return err
		}
		info, err := d.Info()
		if err != nil {
			return err
		}
		n := node{Path: filepath.ToSlash(rel), Mode: info.Mode().Perm()}
		switch {
		case d.IsDir():
			n.Type = "d"
		case d.Type().IsRegular():
			data, err := os.ReadFile(file)
			if err != nil {
				return err
			}
			n.Type, n.Hash = "f", hash(string(data))
		case d.Type()&fs.ModeSymlink != 0:
			n.Type, n.Mode = "l", 0
			if n.Link, err = os.Readlink(file); err != nil {
				return err
			}
		default:
			return fmt.Errorf("%s is not a file, folder or link", file)
		}
		// JSON would change such a name.
		if !utf8.ValidString(n.Path) || !utf8.ValidString(n.Link) {
			return fmt.Errorf("%q has a name that is not UTF-8", file)
		}
		tree = append(tree, n)
		return nil
	})
	return tree, err
}

// backup is what `brain undo` needs, besides the copy of the folder in files/.
type backup struct {
	Proposal proposal          `json:"proposal"`
	Before   map[string]string `json:"before"` // the changed files as they were
}

func backupDir(state, id string) string { return filepath.Join(state, "backups", id) }

// writeBackup copies the project's folder and keeps the record, before anything is changed. The record comes last.
func writeBackup(dir, root string, p proposal) error {
	if err := os.MkdirAll(filepath.Join(dir, "files"), 0o700); err != nil {
		return err
	}
	l := p.Lifecycle
	for _, n := range l.Tree {
		to := filepath.Join(dir, "files", n.Path)
		switch n.Type {
		case "d":
			if err := os.MkdirAll(to, 0o700); err != nil {
				return err
			}
		case "f":
			data, err := os.ReadFile(filepath.Join(root, l.Folder, n.Path))
			if err == nil && hash(string(data)) != n.Hash {
				err = fmt.Errorf("%s changed while it was copied", n.Path)
			}
			if err == nil {
				err = writeFile(to, filepath.Dir(to), string(data), n.Mode)
			}
			if err != nil {
				return err
			}
		}
	}
	b := backup{Proposal: p, Before: map[string]string{}}
	for _, c := range p.Changes {
		b.Before[c.Path] = c.before
	}
	data, err := json.Marshal(b)
	if err != nil {
		return err
	}
	return writeFile(filepath.Join(dir, "record.json"), dir, string(data), 0o600)
}

// steps runs changes one after another. When one fails, those before it are taken back.
type steps struct {
	back []func() error
	left bool // something could not be taken back
}

func (s *steps) do(do, back func() error) error {
	if err := do(); err != nil {
		for i := len(s.back) - 1; i >= 0; i-- {
			if failed := s.back[i](); failed != nil {
				err, s.left = errors.Join(err, failed), true
			}
		}
		return err
	}
	s.back = append(s.back, back)
	return nil
}

// rewrite changes one file from one text to another, and back.
func (s *steps) rewrite(root, rel, from, to string) error {
	put := func(text string) func() error {
		return func() error {
			if err := writeChange(root, change{Path: rel, After: text}); err != nil {
				return fmt.Errorf("%s could not be written: %w", rel, err)
			}
			return nil
		}
	}
	// writeChange can fail after the file is in place.
	s.back = append(s.back, func() error {
		if now, err := os.ReadFile(filepath.Join(root, rel)); err != nil || string(now) != to {
			return nil
		}
		return put(from)()
	})
	return s.do(put(to), func() error { return nil })
}

func (s *steps) rename(from, to string) error {
	return s.do(func() error {
		if err := os.MkdirAll(filepath.Dir(to), 0o755); err != nil {
			return err
		}
		return os.Rename(from, to)
	}, func() error { return os.Rename(to, from) })
}

// removeAll also removes what is in folders without write permission. It does not follow links.
func removeAll(dir string) error {
	_ = filepath.WalkDir(dir, func(file string, d fs.DirEntry, err error) error {
		if d != nil && d.IsDir() {
			_ = os.Chmod(file, 0o700)
		}
		return nil
	})
	return os.RemoveAll(dir)
}

// applyLifecycle saves a lifecycle proposal. It returns the backup's folder.
func applyLifecycle(vault, state, id string, data []byte, stored proposal) (proposal, string, error) {
	l := stored.Lifecycle
	p, err := planLifecycle(vault, l.Project, l.Change, l.Made, io.Discard)
	if err == nil {
		var now []byte
		if now, err = json.Marshal(p); err == nil && string(now) != string(data) {
			err = errors.New("a file was changed, added or removed")
		}
	}
	if err != nil {
		return proposal{}, "", fmt.Errorf("the notes changed since the proposal; propose it again: %w", err)
	}
	root, err := filepath.EvalSymlinks(vault)
	if err != nil {
		return proposal{}, "", err
	}
	l = p.Lifecycle
	kept := backupDir(state, id)
	if _, err := os.Lstat(kept); !errors.Is(err, fs.ErrNotExist) {
		return proposal{}, "", fmt.Errorf("there is a backup %s already; propose it again", id)
	}
	if err := writeBackup(kept, root, p); err != nil {
		return proposal{}, "", errors.Join(fmt.Errorf("the backup could not be made: %w", err), removeAll(kept))
	}

	var s steps
	for _, c := range p.Changes {
		if err = s.rewrite(root, c.Path, c.before, c.After); err != nil {
			break
		}
	}
	folder := filepath.Join(root, l.Folder)
	trash := filepath.Join(tempDir(root, folder), ".brain-delete-"+id)
	switch {
	case err != nil:
	case l.Change == "delete":
		err = s.rename(folder, trash)
	case l.To != "":
		err = s.rename(folder, filepath.Join(root, l.To))
	}
	if err != nil {
		if s.left {
			return proposal{}, "", fmt.Errorf("it could not be done, and not everything was put back: %w (a copy is in %s)", err, kept)
		}
		return proposal{}, "", errors.Join(fmt.Errorf("it could not be done: %w", err), removeAll(kept))
	}
	if l.Change == "delete" {
		if warning := dropTrash(trash, l.Tree); warning != "" {
			l.Warnings = append(l.Warnings, warning)
		}
	}
	return p, kept, nil
}

// dropTrash removes what was set aside by a delete, unless it holds something that is not in the backup: a file can
// arrive between the check and the rename.
func dropTrash(trash string, tree []node) (warning string) {
	if _, err := os.Lstat(trash); errors.Is(err, fs.ErrNotExist) {
		return ""
	}
	now, err := readTree(trash)
	if err == nil {
		kept := map[node]bool{}
		for _, n := range tree {
			if n.Type == "d" {
				n.Mode = 0 // a removal that stopped halfway has changed it
			}
			kept[n] = true
		}
		for _, n := range now {
			if n.Type == "d" {
				n.Mode = 0
			}
			if !kept[n] {
				err = fmt.Errorf("%s is not in the backup", n.Path)
				break
			}
		}
	}
	if err == nil {
		err = removeAll(trash)
	}
	if err != nil {
		return "what was deleted is still in " + trash + ": " + err.Error()
	}
	return ""
}

// landed is where a path of the plan is after the save.
func (l *lifecycle) landed(rel string) string {
	if l.To != "" && within(rel, l.Folder) {
		return l.To + strings.TrimPrefix(rel, l.Folder)
	}
	return rel
}

// undoLifecycle puts back what a save did, also one that stopped halfway. Later changes to the same files are kept
// where they merge. It returns the paths put back.
func undoLifecycle(vault, state, id string) (files, warnings []string, err error) {
	kept := backupDir(state, id)
	data, err := os.ReadFile(filepath.Join(kept, "record.json"))
	if errors.Is(err, fs.ErrNotExist) {
		return nil, nil, fmt.Errorf("there is no backup %s", id)
	}
	var b backup
	if err == nil {
		err = json.Unmarshal(data, &b)
	}
	if err != nil || b.Proposal.Lifecycle == nil {
		return nil, nil, fmt.Errorf("the backup %s cannot be read: %v", id, err)
	}
	p, l := b.Proposal, b.Proposal.Lifecycle
	if p.Vault != vault {
		return nil, nil, fmt.Errorf("the backup %s is of the Brain at %s", id, p.Vault)
	}
	root, err := filepath.EvalSymlinks(vault)
	if err != nil {
		return nil, nil, err
	}

	there := func(rel string) (bool, error) {
		// Only for the check that no link leads out of the Brain.
		if _, _, err := readRecord(root, rel+"/project.yml"); err != nil {
			return false, err
		}
		_, err := os.Lstat(filepath.Join(root, rel))
		if errors.Is(err, fs.ErrNotExist) {
			return false, nil
		}
		return err == nil, err
	}
	folder := filepath.Join(root, l.Folder)
	old, err := there(l.Folder)
	if err != nil {
		return nil, nil, err
	}
	moveBack, restore := false, false
	switch {
	case l.To != "":
		moved, err := there(l.To)
		if err != nil {
			return nil, nil, err
		}
		if old == moved {
			return nil, nil, fmt.Errorf("the project's folder has to be in either %s or %s; nothing is changed", l.Folder, l.To)
		}
		moveBack = moved
	case l.Change == "delete" && !old:
		restore = true
	case l.Change == "delete":
		tree, err := readTree(folder)
		if err != nil {
			return nil, nil, err
		}
		if i := differs(l.Tree, tree); i != "" {
			return nil, nil, fmt.Errorf("%s/%s is not what was deleted; undo would lose it", l.Folder, i)
		}
	}

	// Every result is worked out before anything is written.
	type result struct{ path, now, text string }
	var results []result
	for _, c := range p.Changes {
		at := c.Path
		if moveBack {
			at = l.landed(at)
		}
		now, exists, err := readRecord(root, at)
		if err != nil {
			return nil, nil, err
		}
		if !exists {
			return nil, nil, fmt.Errorf("%s is gone; later changes to other projects may have to be undone first", at)
		}
		text := b.Before[c.Path]
		if now != text && now != c.After {
			merged, err := merge(now, c.After, text)
			switch {
			case err == nil:
				text = merged
			case c.Path == "INDEX.md":
				// Neighbouring lines of other projects often conflict, so it must not stop the rest.
				warnings = append(warnings, leftIndex(root, text, l.Folder, err))
				continue
			default:
				return nil, nil, fmt.Errorf("%s cannot be put back: %w; later changes to other projects may have to be undone first", at, err)
			}
		}
		if text != now {
			results = append(results, result{c.Path, now, text})
		}
	}

	var s steps
	switch {
	case restore:
		staging := filepath.Join(tempDir(root, folder), ".brain-restore-"+id)
		if err := removeAll(staging); err != nil {
			return nil, nil, err
		}
		if err := restoreTree(staging, filepath.Join(kept, "files"), l.Tree); err != nil {
			return nil, nil, errors.Join(err, removeAll(staging))
		}
		if err := s.rename(staging, folder); err != nil {
			return nil, nil, errors.Join(err, removeAll(staging))
		}
		s.back[len(s.back)-1] = func() error { return removeAll(folder) }
		err = s.do(func() error { return os.Chmod(folder, l.Tree[0].Mode) }, func() error { return nil })
	case moveBack:
		err = s.rename(filepath.Join(root, l.To), folder)
	}
	for _, r := range results {
		if err != nil {
			break
		}
		err = s.rewrite(root, r.path, r.now, r.text)
		files = append(files, filepath.Join(vault, r.path))
	}
	if err != nil {
		return nil, nil, fmt.Errorf("it could not be put back: %w", err)
	}
	if moveBack || restore {
		files = append(files, filepath.Join(vault, l.Folder))
	}
	if l.Change == "delete" {
		if warning := dropTrash(filepath.Join(tempDir(root, folder), ".brain-delete-"+id), l.Tree); warning != "" {
			warnings = append(warnings, warning)
		}
	}
	return files, warnings, nil
}

// leftIndex says what to put into INDEX.md by hand.
func leftIndex(root, before, folder string, why error) string {
	lines := strings.Split(before, "\n")
	items := indexItems(lines, folder, vaultHas(root), noteNames(root))
	warning := "INDEX.md was left as it is (" + why.Error() + "). Put the project's old line in by hand:"
	for i, line := range lines {
		if items[i] {
			warning += "\n" + line
		}
	}
	return warning
}

// merge applies to now what leads from base to other.
func merge(now, base, other string) (string, error) {
	dir, err := os.MkdirTemp("", "brain-merge-*")
	if err != nil {
		return "", err
	}
	defer os.RemoveAll(dir)
	args := []string{"merge-file", "-p"}
	for i, text := range []string{now, base, other} {
		file := filepath.Join(dir, []string{"now", "base", "other"}[i])
		if err := os.WriteFile(file, []byte(text), 0o600); err != nil {
			return "", err
		}
		args = append(args, file)
	}
	out, err := exec.Command("git", args...).Output()
	if errors.Is(err, exec.ErrNotFound) {
		return "", errors.New("it was changed since, and git is not there to merge")
	}
	if err != nil {
		return "", errors.New("it was changed since, and the changes do not merge")
	}
	return string(out), nil
}

// differs names the first path that two trees do not agree on.
func differs(want, have []node) string {
	for i := range max(len(want), len(have)) {
		switch {
		case i >= len(want):
			return have[i].Path
		case i >= len(have):
			return want[i].Path
		case want[i] != have[i]:
			return min(want[i].Path, have[i].Path)
		}
	}
	return ""
}

// restoreTree builds a folder from the backup. The mode of the folder itself is set after it is in place, because a
// folder without write permission cannot be moved.
func restoreTree(dir, files string, tree []node) error {
	for _, n := range tree {
		to := filepath.Join(dir, n.Path)
		var err error
		switch n.Type {
		case "d":
			err = os.MkdirAll(to, 0o700)
		case "l":
			err = os.Symlink(n.Link, to)
		default:
			var data []byte
			if data, err = os.ReadFile(filepath.Join(files, n.Path)); err == nil && hash(string(data)) != n.Hash {
				err = fmt.Errorf("the copy of %s in the backup is not what was deleted", n.Path)
			}
			if err == nil {
				err = writeFile(to, filepath.Dir(to), string(data), n.Mode)
			}
		}
		if err != nil {
			return err
		}
	}
	for i := len(tree) - 1; i > 0; i-- {
		if n := tree[i]; n.Type == "d" {
			if err := os.Chmod(filepath.Join(dir, n.Path), n.Mode); err != nil {
				return err
			}
		}
	}
	return nil
}

// runBackup is `brain undo` and `brain forget`.
func runBackup(command string, args []string, stdout, stderr io.Writer) int {
	flags := flag.NewFlagSet(command, flag.ContinueOnError)
	asJSON := flags.Bool("json", false, "")
	rest, err := parseArgs(flags, args)
	if errors.Is(err, flag.ErrHelp) {
		fmt.Fprint(stdout, usage)
		return 0
	}
	if err != nil {
		return usageError(stderr, "%v", err)
	}
	if len(rest) != 1 || !proposalID.MatchString(rest[0]) {
		return usageError(stderr, "%s needs the id of a saved proposal", command)
	}
	id := rest[0]
	vault, err := vaultDir()
	if err != nil {
		return usageError(stderr, "%v", err)
	}

	answer := saveAnswer{SchemaVersion: schemaVersion, Files: []string{}, Warnings: []string{}, Reasons: []string{}}
	code := exitFound
	if _, statErr := os.ReadDir(filepath.Join(vault, "projects")); statErr != nil && command == "undo" {
		answer.Outcome, code = "unavailable", exitUnavailable
	} else {
		var files, warnings []string
		state, unlock, err := lockState()
		if err == nil {
			defer unlock()
			if command == "undo" {
				answer.Outcome = "undone"
				files, warnings, err = undoLifecycle(vault, state, id)
			} else {
				answer.Outcome = "forgotten"
				if _, err = os.Lstat(backupDir(state, id)); errors.Is(err, fs.ErrNotExist) {
					err = fmt.Errorf("there is no backup %s", id)
				} else if err == nil {
					err = removeAll(backupDir(state, id))
				}
			}
		}
		if err != nil {
			answer.Outcome, code = "refused", exitRefused
			answer.Reasons = append(answer.Reasons, err.Error())
		} else {
			answer.Files = append(answer.Files, files...)
			answer.Warnings = append(answer.Warnings, warnings...)
		}
	}

	switch {
	case *asJSON:
		writeJSON(stdout, answer)
	case answer.Outcome == "unavailable":
		fmt.Fprintf(stdout, "unavailable: no readable Brain at %s\n", vault)
	case answer.Outcome == "refused":
		fmt.Fprint(stdout, refusal(answer.Reasons))
	case answer.Outcome == "forgotten":
		fmt.Fprintf(stdout, "forgotten: the backup %s is deleted\n", id)
	default:
		for _, file := range answer.Files {
			fmt.Fprintf(stdout, "put back: %s\n", file)
		}
		if len(answer.Files) == 0 {
			fmt.Fprintln(stdout, "undone: there was nothing to put back")
		}
		for _, w := range answer.Warnings {
			fmt.Fprintf(stdout, "  warning: %s\n", w)
		}
	}
	return code
}
