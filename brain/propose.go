package main

import (
	"errors"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path"
	"path/filepath"
	"regexp"
	"slices"
	"strconv"
	"strings"
	"time"
	"unicode"
	"unicode/utf8"
)

const maxInput = 128 << 10 // bytes read from standard input

// longPage is the size in bytes from which propose warns, per kind.
var longPage = map[string]int{"brief": 4000, "decision": 5000, "handoff": 6000, "topic": 12000, "knowledge": 12000}

// recordPath is the table of docs/brain-command.md: what can be written, and what each path is.
var recordPath = regexp.MustCompile(
	`^(?:projects/([^/]+)/(?:(brief)|(decision)s/([^/]+)|(topic)s/([^/]+)|(handoff)s/([^/]+))|(knowledge)/([^/]+))\.md$`)

var (
	newName     = regexp.MustCompile(`^[a-z0-9]+(?:[-_][a-z0-9]+)*$`)
	handoffName = regexp.MustCompile(`^(\d{4}-\d{2}-\d{2})-.+$`)
)

// record is where a proposed text goes.
type record struct {
	path    string
	kind    string
	name    string  // without folder and extension; empty for a brief
	project project // empty for knowledge
}

// id is the stable name of a decision.
func (r record) id() string { return r.project.ID + "/" + r.name }

// proposeAnswer is what `brain propose --json` prints.
type proposeAnswer struct {
	SchemaVersion int      `json:"schema_version"`
	Outcome       string   `json:"outcome"` // proposed, refused or unavailable
	Proposal      string   `json:"proposal,omitempty"`
	Record        string   `json:"record"`
	Kind          string   `json:"kind,omitempty"`
	New           bool     `json:"new"`
	Files         []edit   `json:"files"`
	Similar       []result `json:"similar"`
	Warnings      []string `json:"warnings"`
	Reasons       []string `json:"reasons"` // why it was refused
}

type edit struct {
	Path string `json:"path"`
	Diff string `json:"diff"`
}

func runPropose(args []string, stdin io.Reader, stdout, stderr io.Writer) int {
	flags := flag.NewFlagSet("propose", flag.ContinueOnError)
	replaces := flags.String("replaces", "", "")
	asJSON := flags.Bool("json", false, "")
	rest, err := parseArgs(flags, args)
	if errors.Is(err, flag.ErrHelp) {
		fmt.Fprint(stdout, usage)
		return 0
	}
	if err != nil {
		return usageError(stderr, "%v", err)
	}
	if len(rest) != 1 {
		return usageError(stderr, "propose needs one record, and its text on standard input")
	}
	vault, err := vaultDir()
	if err != nil {
		return usageError(stderr, "%v", err)
	}

	answer := proposeAnswer{SchemaVersion: schemaVersion, Record: rest[0], Files: []edit{}, Similar: []result{}, Warnings: []string{}, Reasons: []string{}}
	finish := func(outcome string, code int) int {
		answer.Outcome = outcome
		if *asJSON {
			writeJSON(stdout, answer)
		} else {
			fmt.Fprint(stdout, answer.text(vault))
		}
		return code
	}
	refuse := func(reasons ...string) int {
		answer.Reasons = append(answer.Reasons, reasons...)
		return finish("refused", exitRefused)
	}

	projects, err := loadProjects(vault, stderr)
	if err != nil {
		return finish("unavailable", exitUnavailable)
	}
	target, err := parseRecord(projects, rest[0])
	if err != nil {
		return refuse(err.Error())
	}
	answer.Record, answer.Kind = target.path, target.kind
	before, exists, err := readRecord(vault, target.path)
	if err != nil {
		return refuse(err.Error())
	}
	answer.New = !exists
	if !exists && target.kind != "brief" && !newName.MatchString(target.name) {
		return refuse("a new record is named with small letters, digits and hyphens")
	}

	input, err := io.ReadAll(io.LimitReader(stdin, maxInput+1))
	if err != nil {
		return refuse("the text could not be read: " + err.Error())
	}
	if len(input) > maxInput {
		return refuse("the text is larger than 128 KB")
	}
	text, reasons := checkText(target, string(input), before, time.Now())
	if len(reasons) > 0 {
		return refuse(reasons...)
	}

	changes := []change{}
	if *replaces != "" {
		switch {
		case target.kind != "decision":
			return refuse("--replaces is for decisions")
		case exists:
			return refuse("--replaces needs a new record; " + target.path + " exists")
		case frontMatter(text, "status") != "accepted":
			return refuse("only an accepted decision can replace another")
		}
		old, name, err := supersede(vault, projects, *replaces, target.id())
		if err != nil {
			return refuse(err.Error())
		}
		if text, err = setFront(text, "supersedes", name); err != nil {
			return refuse(err.Error())
		}
		changes = append(changes, old)
	}
	if text == before {
		return refuse("the record already says exactly this")
	}
	changes = append([]change{newChange(target.path, before, exists, text)}, changes...)
	if target.kind == "knowledge" && !exists {
		index, indexExists, err := readRecord(vault, "INDEX.md")
		if err != nil {
			return refuse(err.Error())
		}
		if updated := addToIndex(index, target, text); updated != index {
			changes = append(changes, newChange("INDEX.md", index, indexExists, updated))
		}
	}

	answer.Warnings = append(answer.Warnings, warnings(vault, target, before, text)...)
	answer.Similar = append(answer.Similar, similar(vault, projects, target, text, *replaces, stderr)...)
	for _, c := range changes {
		answer.Files = append(answer.Files, edit{c.Path, diffLines(c.before, c.After)})
	}
	answer.Proposal, err = storeProposal(proposal{Vault: vault, Changes: changes})
	if err != nil {
		return refuse("the proposal could not be kept: " + err.Error())
	}
	return finish("proposed", exitFound)
}

// parseRecord checks a path against the table of records. `.md` may be left out.
func parseRecord(projects []project, name string) (record, error) {
	name = strings.TrimSuffix(name, ".md") + ".md"
	m := recordPath.FindStringSubmatch(name)
	if m == nil {
		return record{}, errors.New("a record is projects/<id>/brief, projects/<id>/decisions/<name>, projects/<id>/topics/<name>, projects/<id>/handoffs/<date>-<name> or knowledge/<name>")
	}
	r := record{path: name, kind: m[2] + m[3] + m[5] + m[7] + m[9], name: m[4] + m[6] + m[8] + m[10]}
	if strings.HasPrefix(r.name, ".") || conflictCopy.MatchString(name) {
		return record{}, fmt.Errorf("%s is not the name of a record", name)
	}
	if r.kind == "knowledge" {
		return r, nil
	}
	i := slices.IndexFunc(projects, func(p project) bool { return p.Path == "projects/"+m[1] })
	if i < 0 {
		return record{}, fmt.Errorf("there is no project in projects/%s", m[1])
	}
	r.project = projects[i]
	return r, nil
}

// readRecord reads a file of the vault. It refuses a path that a link leads out of the vault.
func readRecord(vault, rel string) (text string, exists bool, err error) {
	root, err := filepath.EvalSymlinks(vault)
	if err != nil {
		return "", false, err
	}
	// The nearest folder that exists has to be where its name says.
	for dir := path.Dir(rel); ; dir = path.Dir(dir) {
		real, err := filepath.EvalSymlinks(filepath.Join(root, dir))
		if errors.Is(err, fs.ErrNotExist) && dir != "." {
			continue
		}
		if err != nil {
			return "", false, err
		}
		if real != filepath.Join(root, dir) {
			return "", false, fmt.Errorf("%s is a link; records are only written inside the Brain", dir)
		}
		break
	}
	file := filepath.Join(root, rel)
	info, err := os.Lstat(file)
	if errors.Is(err, fs.ErrNotExist) {
		return "", false, nil
	}
	if err != nil {
		return "", false, err
	}
	if !info.Mode().IsRegular() {
		return "", false, fmt.Errorf("%s is not a plain file", rel)
	}
	data, err := os.ReadFile(file)
	return string(data), err == nil, err
}

// checkText returns the text as it will be written, or every reason to refuse it.
func checkText(target record, text, before string, now time.Time) (string, []string) {
	text = strings.ReplaceAll(text, "\r\n", "\n")
	if !utf8.ValidString(text) {
		return "", []string{"the text is not UTF-8"}
	}
	// What the owner approves has to be what is written, so nothing that a screen hides or reorders.
	if i := strings.IndexFunc(text, hidden); i >= 0 {
		return "", []string{fmt.Sprintf("line %d has a control or invisible character", 1+strings.Count(text[:i], "\n"))}
	}
	text = strings.TrimSpace(text)
	if text == "" {
		return "", []string{"there is no text on standard input"}
	}
	text += "\n"

	var reasons []string
	for _, s := range findSecrets(text) {
		reasons = append(reasons, fmt.Sprintf("line %d looks like it holds a secret (%s)", s.line, s.kind))
	}
	_, body, err := frontLines(text)
	if err != nil {
		return "", append(reasons, err.Error())
	}
	if strings.TrimSpace(strings.Join(body, "\n")) == "" {
		reasons = append(reasons, "there is no text below the front matter")
	}

	dateKey := "updated"
	if target.kind == "decision" || target.kind == "handoff" {
		dateKey = "date"
	}
	date := frontMatter(text, dateKey)
	if day, err := time.Parse(time.DateOnly, date); err != nil {
		reasons = append(reasons, fmt.Sprintf("the front matter needs `%s: YYYY-MM-DD`", dateKey))
	} else if day.After(now.AddDate(0, 0, 1)) {
		reasons = append(reasons, "the date "+date+" is in the future")
	}
	if target.kind == "handoff" {
		if m := handoffName.FindStringSubmatch(target.name); m == nil || m[1] != date {
			reasons = append(reasons, "a handoff's name starts with its date")
		}
		if status := frontMatter(text, "status"); status != "" && status != "open" && status != "done" {
			reasons = append(reasons, "the status of a handoff is open or done")
		}
	}
	if target.kind != "decision" {
		return text, reasons
	}

	switch status := frontMatter(text, "status"); status {
	case "proposed", "accepted", "rejected":
		if before != "" && frontMatter(before, "status") == "superseded" {
			reasons = append(reasons, "this decision was superseded; write a new one")
		}
	case "superseded":
		if by := frontMatter(text, "superseded_by"); by == "" || before == "" || by != frontMatter(before, "superseded_by") {
			reasons = append(reasons, "a decision is superseded by proposing the new one with --replaces")
		}
	default:
		reasons = append(reasons, "the front matter needs `status:` proposed, accepted or rejected")
	}
	if title(text) == "" {
		reasons = append(reasons, "a decision needs a title, `# …`")
	}
	switch id := frontMatter(text, "id"); {
	case id != "" && id != target.id():
		reasons = append(reasons, "the id of this record is "+target.id())
	case id == "" && len(reasons) == 0:
		if text, err = setFront(text, "id", target.id()); err != nil {
			reasons = append(reasons, err.Error())
		}
	}
	return text, reasons
}

func hidden(r rune) bool {
	if r == '\n' || r == '\t' || r == '‍' { // a joiner is part of many emoji
		return false
	}
	return unicode.IsControl(r) || unicode.Is(unicode.Cf, r)
}

// supersede returns the change that marks an old decision, and the name the new one gives it. The old decision is an
// entry of an old list (path:line), or a decision file by its id or path.
func supersede(vault string, projects []project, old, by string) (change, string, error) {
	if list, number, ok := strings.Cut(old, ":"); ok {
		line, err := strconv.Atoi(number)
		if err != nil || !strings.HasPrefix(list, "projects/") || path.Base(list) != "decisions.md" ||
			!slices.ContainsFunc(projects, func(p project) bool { return p.Path == path.Dir(list) }) {
			return change{}, "", fmt.Errorf("%s is not an entry of a project's decisions.md", old)
		}
		text, exists, err := readRecord(vault, list)
		if err != nil {
			return change{}, "", err
		}
		if !exists {
			return change{}, "", fmt.Errorf("there is no %s", list)
		}
		lines := strings.Split(text, "\n")
		for _, e := range parseNote(list, "decision", "", text) {
			if e.lines[0].number != line || !datedBullet.MatchString(strings.TrimRight(lines[line-1], " \t\r")) {
				continue
			}
			if e.status == "superseded" {
				return change{}, "", fmt.Errorf("%s was superseded already", old)
			}
			last := e.lines[len(e.lines)-1].number - 1
			content := strings.TrimRight(lines[last], " \t\r")
			end := ""
			if strings.HasSuffix(lines[last], "\r") {
				end = "\r"
			}
			lines[last] = content + " (superseded by " + by + ")" + end
			return newChange(list, text, true, strings.Join(lines, "\n")), list + " " + e.date, nil
		}
		return change{}, "", fmt.Errorf("%s is not a dated entry", old)
	}

	name := old
	if !strings.HasPrefix(name, "projects/") {
		id, file, _ := strings.Cut(old, "/")
		for _, p := range projects {
			if p.ID == id {
				name = p.Path + "/decisions/" + file
			}
		}
	}
	target, err := parseRecord(projects, name)
	if err != nil || target.kind != "decision" {
		return change{}, "", fmt.Errorf("%s is not a decision", old)
	}
	text, exists, err := readRecord(vault, target.path)
	if err != nil {
		return change{}, "", err
	}
	if !exists {
		return change{}, "", fmt.Errorf("there is no %s", target.path)
	}
	if frontMatter(text, "status") == "superseded" {
		return change{}, "", fmt.Errorf("%s was superseded already", old)
	}
	after, err := setFront(text, "status", "superseded")
	if err == nil {
		after, err = setFront(after, "superseded_by", by)
	}
	if err != nil {
		return change{}, "", fmt.Errorf("%s: %w", target.path, err)
	}
	return newChange(target.path, text, true, after), target.id(), nil
}

// addToIndex puts a new page at the end of the index's list of knowledge.
func addToIndex(index string, target record, text string) string {
	page := strings.TrimSuffix(target.path, ".md")
	if strings.Contains(index, "[["+page+"|") || strings.Contains(index, "[["+page+"]]") {
		return index
	}
	label := title(text)
	if label == "" {
		label = target.name
	}
	line := "- [[" + page + "|" + strings.NewReplacer("|", " ", "[", "", "]", "").Replace(label) + "]]"
	if summary := frontMatter(text, "summary"); summary != "" {
		line += " " + summary
	}
	lines := splitLines(index)
	at := -1
	inside := false
	for i, l := range lines {
		if m := heading.FindStringSubmatch(l); m != nil {
			inside = m[1] == "Knowledge"
		}
		if inside && strings.TrimSpace(l) != "" {
			at = i + 1
			if heading.MatchString(l) && (i+1 == len(lines) || strings.TrimSpace(lines[i+1]) == "") {
				at = min(i+2, len(lines)) // keep the empty line below the heading
			}
		}
	}
	if at < 0 {
		lines = append(lines, "", "## Knowledge", "")
		at = len(lines)
	}
	return strings.Join(slices.Insert(lines, at, line), "\n") + "\n"
}

// warnings are things the owner should know that do not stop a change.
func warnings(vault string, target record, before, text string) []string {
	var found []string
	if limit := longPage[target.kind]; len(text) > limit {
		found = append(found, fmt.Sprintf("long: %d bytes, where %d is the most a %s should have", len(text), limit, target.kind))
	}
	if target.kind == "decision" && frontMatter(before, "status") == "accepted" {
		found = append(found, "this rewrites an accepted decision. If the decision itself changed, propose a new one with --replaces")
	}
	if target.kind == "handoff" && frontMatter(text, "status") != "done" {
		if missing := missingParts(text); len(missing) > 0 {
			found = append(found, "a handoff should have the headings "+strings.Join(missing, ", "))
		}
	}
	base := strings.TrimSuffix(target.path, ".md")
	copies, _ := filepath.Glob(filepath.Join(vault, base) + ".conflict-*")
	for _, file := range copies {
		found = append(found, "the sync left another version of this record: "+path.Join(path.Dir(target.path), filepath.Base(file)))
	}
	for _, l := range brokenLinks(vault, target.path, text) {
		found = append(found, fmt.Sprintf("line %d links to %s, which is not there", l.line, l.target))
	}
	return found
}

// brokenLinks returns the links that lead nowhere in a text that is or will be at a path of the vault.
func brokenLinks(vault, rel, text string) []link {
	names := noteNames(vault)
	name := strings.ToLower(strings.TrimSuffix(path.Base(rel), ".md"))
	names[name] = append(names[name], rel)
	there := vaultHas(vault)
	var broken []link
	for _, l := range linksIn(text) {
		if _, ok := l.resolve(rel, func(p string) bool { return p == rel || there(p) }, names); !ok {
			broken = append(broken, l)
		}
	}
	return broken
}

// missingParts returns the headings that a handoff should have and does not.
func missingParts(text string) []string {
	have := map[string]bool{}
	for _, line := range strings.Split(text, "\n") {
		if m := heading.FindStringSubmatch(strings.TrimRight(line, " \t\r")); m != nil {
			have[strings.ToLower(m[1])] = true
		}
	}
	var missing []string
	for _, part := range handoffParts {
		if !have[strings.ToLower(part)] {
			missing = append(missing, part)
		}
	}
	return missing
}

func vaultHas(vault string) func(string) bool {
	return func(rel string) bool {
		_, err := os.Stat(filepath.Join(vault, rel))
		return err == nil
	}
}

// noteNames holds the paths of all notes by their name in small letters, without folder and extension.
func noteNames(vault string) map[string][]string {
	names := map[string][]string{}
	_ = filepath.WalkDir(vault, func(file string, d fs.DirEntry, err error) error {
		if err != nil {
			return nil
		}
		if d.IsDir() && file != vault && strings.HasPrefix(d.Name(), ".") {
			return filepath.SkipDir
		}
		if name, ok := strings.CutSuffix(d.Name(), ".md"); ok {
			if rel, err := filepath.Rel(vault, file); err == nil {
				names[strings.ToLower(name)] = append(names[strings.ToLower(name)], filepath.ToSlash(rel))
			}
		}
		return nil
	})
	return names
}

// similar returns up to three entries that may already say what a record says: those with most words of its title.
func similar(vault string, projects []project, target record, text, replaces string, stderr io.Writer) []result {
	terms := searchTerms([]string{title(text)})
	if title(text) == "" || target.kind == "brief" || target.kind == "handoff" {
		return nil
	}
	var here []project
	if target.kind != "knowledge" {
		here = []project{target.project}
	} else {
		here = projects
	}
	entries := loadEntries(vault, here, "", false, stderr)
	var close []result
	found, _ := search(entries, terms)
	for _, r := range found {
		if r.Path == target.path || fmt.Sprintf("%s:%d", r.Path, r.Line) == replaces || r.retired() > 0 ||
			len(r.Matches)*3 < len(terms)*2 || len(close) == 3 {
			continue
		}
		close = append(close, r)
	}
	return close
}

func (a proposeAnswer) text(vault string) string {
	var b strings.Builder
	switch a.Outcome {
	case "unavailable":
		return fmt.Sprintf("unavailable: no readable Brain at %s\n", vault)
	case "refused":
		return refusal(a.Reasons)
	}
	what := "change to"
	if a.New {
		what = "new"
	}
	fmt.Fprintf(&b, "proposal %s: %s %s, %s\n", a.Proposal, what, a.Kind, a.Record)
	for _, w := range a.Warnings {
		fmt.Fprintf(&b, "  warning: %s\n", w)
	}
	for _, r := range a.Similar {
		fmt.Fprintf(&b, "  similar: %s:%d  %s\n", r.Path, r.Line, r.Extract)
	}
	for _, f := range a.Files {
		fmt.Fprintf(&b, "\n%s\n%s", f.Path, f.Diff)
	}
	fmt.Fprintf(&b, "\nNothing is written yet. After the owner's yes: brain save %s\n", a.Proposal)
	return b.String()
}

func refusal(reasons []string) string {
	if len(reasons) == 1 {
		return "refused: " + reasons[0] + "\n"
	}
	return "refused:\n  " + strings.Join(reasons, "\n  ") + "\n"
}
