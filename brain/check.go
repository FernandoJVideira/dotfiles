package main

import (
	"cmp"
	"errors"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path"
	"path/filepath"
	"slices"
	"strings"
	"time"
	"unicode/utf8"
)

const (
	briefStaleAfter = 90      // days
	maxChecked      = 1 << 20 // bytes; a larger file is reported and not read
	sameWords       = 0.5     // the part of the words that two entries share when they are likely duplicates
	fewestWords     = 6       // shorter entries are not compared
)

// The kinds of findings, in the order they are printed.
const (
	secretProblem    = "likely secret"
	unreadable       = "not checked"
	conflictProblem  = "conflict copy"
	identityProblem  = "project identity"
	indexProblem     = "not in INDEX.md"
	linkProblem      = "broken link"
	decisionProblem  = "decision record"
	revivedProblem   = "replaced line is back"
	dateProblem      = "no date"
	staleProblem     = "stale"
	longProblem      = "too long"
	orphanProblem    = "nothing links here"
	duplicateProblem = "likely duplicate"
)

var problemOrder = []string{
	secretProblem, unreadable, conflictProblem, identityProblem, indexProblem, linkProblem, decisionProblem, revivedProblem, dateProblem,
	staleProblem, longProblem, orphanProblem, duplicateProblem,
}

// finding is one thing that the owner should look at.
type finding struct {
	Path       string `json:"path"`
	Line       int    `json:"line,omitempty"`
	Problem    string `json:"problem"`
	Evidence   string `json:"evidence,omitempty"`
	Confidence string `json:"confidence"` // certain or likely
	Suggestion string `json:"suggestion"` // a treatment of spec 02, 15
}

// checkAnswer is what `brain check --json` prints.
type checkAnswer struct {
	SchemaVersion int       `json:"schema_version"`
	Outcome       string    `json:"outcome"` // clean, problems or unavailable
	Vault         string    `json:"vault"`
	Findings      []finding `json:"findings"`
}

func runCheck(args []string, stdout, stderr io.Writer) int {
	flags := flag.NewFlagSet("check", flag.ContinueOnError)
	id := flags.String("project", "", "")
	asJSON := flags.Bool("json", false, "")
	rest, err := parseArgs(flags, args)
	if errors.Is(err, flag.ErrHelp) {
		fmt.Fprint(stdout, usage)
		return 0
	}
	if err != nil {
		return usageError(stderr, "%v", err)
	}
	if len(rest) > 0 {
		return usageError(stderr, "check takes no arguments; use --project for one project")
	}
	vault, err := vaultDir()
	if err != nil {
		return usageError(stderr, "%v", err)
	}

	answer := checkAnswer{SchemaVersion: schemaVersion, Outcome: "clean", Vault: vault, Findings: []finding{}}
	code := exitFound
	projects, err := loadProjects(vault, stderr)
	if err != nil {
		answer.Outcome, code = "unavailable", exitUnavailable
	} else {
		var only []project
		flags.Visit(func(f *flag.Flag) {
			if f.Name == "project" {
				only = projectsWithID(projects, *id)
				if len(only) == 0 {
					err = fmt.Errorf("no project has the id %q", *id)
				}
			}
		})
		if err != nil {
			return usageError(stderr, "%v", err)
		}
		for _, f := range check(vault, projects, time.Now()) {
			if only == nil || slices.ContainsFunc(only, func(p project) bool { return within(f.Path, p.Path) }) {
				answer.Findings = append(answer.Findings, f)
			}
		}
		if len(answer.Findings) > 0 {
			answer.Outcome, code = "problems", exitProblems
		}
	}
	if *asJSON {
		writeJSON(stdout, answer)
	} else {
		fmt.Fprint(stdout, answer.text())
	}
	return code
}

// checker holds the files of a vault while they are checked.
type checker struct {
	vault    string
	projects []project
	files    []string          // in order
	texts    map[string]string // by path
	names    map[string][]string
	linked   map[string]bool // the notes that another note links to
	now      time.Time
	findings []finding
}

func check(vault string, projects []project, now time.Time) []finding {
	c := &checker{vault: vault, projects: projects, texts: map[string]string{}, names: noteNames(vault), linked: map[string]bool{}, now: now}
	c.read()
	c.checkProjects()
	c.checkLinks()
	for _, file := range c.files {
		c.checkFile(file, c.texts[file])
	}
	entries := loadEntries(c.vault, c.projects, "", false, io.Discard)
	c.checkRevived(entries)
	c.checkDuplicates(entries)
	slices.SortStableFunc(c.findings, func(a, b finding) int {
		return cmp.Or(cmp.Compare(slices.Index(problemOrder, a.Problem), slices.Index(problemOrder, b.Problem)),
			cmp.Compare(a.Path, b.Path), cmp.Compare(a.Line, b.Line))
	})
	return c.findings
}

func (c *checker) add(file string, line int, problem, evidence, confidence, suggestion string) {
	c.findings = append(c.findings, finding{visible(file), line, problem, visible(evidence), confidence, suggestion})
}

// read loads every file of the vault, but nothing in hidden folders and nothing behind a link.
func (c *checker) read() {
	_ = filepath.WalkDir(c.vault, func(file string, d fs.DirEntry, err error) error {
		rel, _ := filepath.Rel(c.vault, file)
		rel = filepath.ToSlash(rel)
		if err != nil {
			c.add(rel, 0, unreadable, "it cannot be read", "certain", "unknown")
			return nil
		}
		if rel != "." && strings.HasPrefix(d.Name(), ".") {
			if d.IsDir() {
				return filepath.SkipDir
			}
			return nil
		}
		if !d.Type().IsRegular() {
			return nil
		}
		if info, err := d.Info(); err == nil && info.Size() > maxChecked {
			c.add(rel, 0, unreadable, fmt.Sprintf("%d bytes, too large for a note", info.Size()), "certain", "unknown")
			return nil
		}
		data, err := os.ReadFile(file)
		if err != nil {
			c.add(rel, 0, unreadable, "it cannot be read", "certain", "unknown")
			return nil
		}
		if !utf8.Valid(data) && path.Ext(rel) != ".md" {
			return nil // a picture, for example
		}
		c.files = append(c.files, rel)
		c.texts[rel] = string(data)
		return nil
	})
}

func (c *checker) checkProjects() {
	for _, parent := range []string{"projects", "archive/projects"} {
		dirs, _ := os.ReadDir(filepath.Join(c.vault, parent))
		for _, dir := range dirs {
			rel := parent + "/" + dir.Name()
			if dir.IsDir() && !strings.HasPrefix(dir.Name(), ".") &&
				!slices.ContainsFunc(c.projects, func(p project) bool { return p.Path == rel }) {
				c.add(rel, 0, identityProblem, "the folder has no readable project.yml", "certain", "edit")
			}
		}
	}

	indexed := map[string]bool{}
	for _, l := range linksIn(c.texts["INDEX.md"]) {
		target, _ := l.resolve("INDEX.md", vaultHas(c.vault), c.names)
		for _, p := range c.projects {
			if within(target, p.Path) {
				indexed[p.Path] = true
			}
		}
	}
	for i, p := range c.projects {
		if p.Brief == "" {
			c.add(p.Path, 0, identityProblem, "the project has no brief.md", "certain", "edit")
		}
		if !indexed[p.Path] {
			c.add(p.Path, 0, indexProblem, "", "certain", "edit")
		}
		for _, other := range c.projects[i+1:] {
			if strings.EqualFold(p.ID, other.ID) {
				c.add(other.Path+"/project.yml", 0, identityProblem, "the id "+p.ID+" is also that of "+p.Path, "certain", "merge")
			}
			for _, remote := range p.remotes {
				if slices.Contains(other.remotes, remote) {
					c.add(other.Path+"/project.yml", 0, identityProblem, "the remote "+remote+" also belongs to "+p.Path, "certain", "merge")
				}
			}
			for _, alias := range p.aliases {
				if slices.Contains(other.aliases, alias) {
					c.add(other.Path+"/project.yml", 0, identityProblem, "the alias "+alias+" also belongs to "+p.Path, "certain", "edit")
				}
			}
		}
	}
}

// checkLinks finds the links that lead nowhere, and notes which pages are linked to.
func (c *checker) checkLinks() {
	for _, file := range c.files {
		if path.Ext(file) != ".md" {
			continue
		}
		for _, l := range linksIn(c.texts[file]) {
			target, there := l.resolve(file, vaultHas(c.vault), c.names)
			if there && target != file {
				c.linked[target] = true
			}
			if !there {
				suggestion := "edit"
				if old(file) {
					suggestion = "keep"
				}
				c.add(file, l.line, linkProblem, l.target, "certain", suggestion)
			}
		}
	}
}

func (c *checker) checkFile(file, text string) {
	for _, s := range findSecrets(text) {
		c.add(file, s.line, secretProblem, s.kind+". Change it where it is used: the Git history keeps it", "likely", "edit")
	}
	if path.Ext(file) != ".md" {
		return
	}
	if conflictCopy.MatchString(file) {
		c.add(file, 0, conflictProblem, "the sync kept a second version of a note", "certain", "merge")
		return
	}
	target, err := parseRecord(c.projects, file)
	if err != nil || old(file) {
		return // not a kind of record, or kept as it was
	}

	if limit := longPage[target.kind]; len(text) > limit {
		c.add(file, 0, longProblem, fmt.Sprintf("%d bytes, where %d is the most a %s should have", len(text), limit, target.kind), "certain", "edit")
	}
	if (target.kind == "topic" || target.kind == "knowledge") && !c.linked[file] && !c.mentioned(target) {
		c.add(file, 0, orphanProblem, "", "likely", "edit")
	}

	key := "updated"
	if target.kind == "decision" || target.kind == "handoff" {
		key = "date"
	}
	date := frontMatter(text, key)
	day, err := time.Parse(time.DateOnly, date)
	if err != nil {
		c.add(file, 0, dateProblem, "the front matter needs `"+key+": YYYY-MM-DD`", "certain", "edit")
	}
	today, _ := time.Parse(time.DateOnly, c.now.Format(time.DateOnly))
	age := int(today.Sub(day).Hours() / 24)
	switch {
	case target.kind == "decision":
		c.checkDecision(target, text)
	case err != nil:
	case target.kind == "brief" && target.project.Status == "active" && age > briefStaleAfter:
		c.add(file, 0, staleProblem, fmt.Sprintf("the brief of an active project was last updated %d days ago", age), "likely", "edit")
	case target.kind == "handoff" && !strings.EqualFold(frontMatter(text, "status"), "done") && age > staleAfter:
		c.add(file, 0, staleProblem, fmt.Sprintf("an open handoff of %d days ago", age), "likely", "edit")
	}
}

func (c *checker) checkDecision(target record, text string) {
	bad := func(evidence string) { c.add(target.path, 0, decisionProblem, evidence, "certain", "edit") }
	if id := frontMatter(text, "id"); id != target.id() {
		bad("the id should be " + target.id())
	}
	status, by := frontMatter(text, "status"), frontMatter(text, "superseded_by")
	if !slices.Contains([]string{"proposed", "accepted", "superseded", "rejected"}, status) {
		bad("the status should be proposed, accepted, superseded or rejected")
	}
	if status == "superseded" && by == "" {
		bad("it does not name the decision that replaced it")
	}
	if by != "" && status != "superseded" {
		bad("it was superseded by " + by + " and its status is " + cmp.Or(status, "missing"))
	}
	for _, key := range []string{"superseded_by", "supersedes"} {
		name := frontMatter(text, key)
		// An entry of an old list is named by the list and its date.
		if name != "" && !strings.HasPrefix(name, "projects/") && !c.hasDecision(name) {
			bad(key + " names " + name + ", which is not there")
		}
	}
}

func (c *checker) hasDecision(id string) bool {
	owner, name, _ := strings.Cut(id, "/")
	return slices.ContainsFunc(c.projects, func(p project) bool {
		_, there := c.texts[p.Path+"/decisions/"+name+".md"]
		return p.ID == owner && there
	})
}

// mentioned says whether another note of the project names a page by its path, without a link.
func (c *checker) mentioned(target record) bool {
	name := path.Base(path.Dir(target.path)) + "/" + target.name
	for _, file := range c.files {
		if file != target.path && (target.kind == "knowledge" || within(file, target.project.Path)) && strings.Contains(c.texts[file], name) {
			return true
		}
	}
	return false
}

// checkRevived finds replaced lines that came back. `decisions.md` keeps the lines of both machines, so when one marks a
// decision as superseded and the other adds a line next to it, the line without the mark is kept as well.
func (c *checker) checkRevived(entries []entry) {
	key := func(e entry) string {
		text := e.path + "|" + e.date
		for _, line := range e.lines {
			text += "|" + strings.TrimSpace(supersededBy.ReplaceAllString(line.text, ""))
		}
		return text
	}
	replaced := map[string]int{}
	for _, e := range entries {
		if e.supersededBy != "" && len(e.lines) > 0 {
			replaced[key(e)] = e.lines[0].number
		}
	}
	for _, e := range entries {
		if e.status == "superseded" || len(e.lines) == 0 {
			continue
		}
		if line, ok := replaced[key(e)]; ok {
			c.add(e.path, e.lines[0].number, revivedProblem, fmt.Sprintf("line %d is the same and says it was superseded", line), "certain", "edit")
		}
	}
}

// checkDuplicates compares the words of all current entries. It cannot see that two entries contradict each other.
func (c *checker) checkDuplicates(entries []entry) {
	type item struct {
		entry
		words map[string]bool
	}
	var items []item
	for _, e := range entries {
		if e.conflict || e.status == "superseded" || e.kind == "handoff" {
			continue
		}
		text := e.heading
		for _, line := range e.lines {
			text += " " + line.text
		}
		set := map[string]bool{}
		for _, word := range searchTerms([]string{text}) {
			set[stem(word)] = true
		}
		if len(set) >= fewestWords {
			items = append(items, item{e, set})
		}
	}
	for i, a := range items {
		for _, b := range items[i+1:] {
			small, large := a.words, b.words
			if len(small) > len(large) {
				small, large = large, small
			}
			if float64(len(small)) < sameWords*float64(len(large)) {
				continue
			}
			both := 0
			for word := range small {
				if large[word] {
					both++
				}
			}
			if share := float64(both) / float64(len(small)+len(large)-both); share >= sameWords {
				c.add(b.path, b.lines[0].number, duplicateProblem,
					fmt.Sprintf("%d%% of the words are also in %s:%d", int(share*100), a.path, a.lines[0].number), "likely", "merge")
			}
		}
	}
}

// within says whether a path of the vault is a folder or something in it.
func within(file, dir string) bool {
	return file == dir || strings.HasPrefix(file, dir+"/")
}

// old says whether a file is kept as it was: the archive, a project's history and what a client remembered.
func old(file string) bool {
	parts := strings.Split(file, "/")
	return parts[0] == "archive" || parts[0] == "projects" && len(parts) > 3 && (parts[2] == "history" || parts[2] == "memory")
}

func (a checkAnswer) text() string {
	switch a.Outcome {
	case "unavailable":
		return fmt.Sprintf("unavailable: no readable Brain at %s\n", a.Vault)
	case "clean":
		return "clean: no problems found\n"
	}
	var b strings.Builder
	noun := "problems"
	if len(a.Findings) == 1 {
		noun = "problem"
	}
	fmt.Fprintf(&b, "%d %s\n\n", len(a.Findings), noun)
	for _, f := range a.Findings {
		place := f.Path
		if f.Line > 0 {
			place = fmt.Sprintf("%s:%d", f.Path, f.Line)
		}
		problem := f.Problem
		if f.Evidence != "" {
			problem += ": " + f.Evidence
		}
		fmt.Fprintf(&b, "%s  %s\n  suggestion: %s (%s)\n", place, problem, f.Suggestion, f.Confidence)
	}
	return b.String()
}
