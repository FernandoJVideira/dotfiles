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
	staleAfter     = 14   // days
	maxHandoffText = 8000 // bytes that resume prints
)

// handoffParts are the headings that a handoff should have (spec 02, 4.6).
var handoffParts = []string{"Goal", "State", "Unverified", "Checks", "Next"}

// handoff is a record in projects/<id>/handoffs.
type handoff struct {
	Path     string `json:"path"`
	Title    string `json:"title,omitempty"`
	Date     string `json:"date,omitempty"`
	Status   string `json:"status"` // open or done
	Stale    bool   `json:"stale"`
	Conflict bool   `json:"conflict,omitempty"`

	text string
}

// linked is a record that a handoff links to. Path is empty when there is no such record.
type linked struct {
	Target       string `json:"target"`
	Path         string `json:"path,omitempty"`
	Title        string `json:"title,omitempty"`
	Date         string `json:"date,omitempty"`
	Status       string `json:"status,omitempty"`
	SupersededBy string `json:"superseded_by,omitempty"`
}

// resumeAnswer is what `brain resume --json` prints.
type resumeAnswer struct {
	SchemaVersion int       `json:"schema_version"`
	Outcome       string    `json:"outcome"` // resume, none, ambiguous or unavailable
	Vault         string    `json:"vault"`
	Projects      []project `json:"projects"`
	Handoff       *handoff  `json:"handoff,omitempty"`
	Text          string    `json:"text,omitempty"`
	Cut           bool      `json:"cut"` // the text is longer than what is shown
	Links         []linked  `json:"links"`
	Others        []handoff `json:"others"` // the other open handoffs, newest first

	why string
}

func runResume(args []string, stdout, stderr io.Writer) int {
	flags := flag.NewFlagSet("resume", flag.ContinueOnError)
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
	if len(rest) > 1 {
		return usageError(stderr, "resume takes one handoff")
	}
	vault, err := vaultDir()
	if err != nil {
		return usageError(stderr, "%v", err)
	}

	answer := resumeAnswer{SchemaVersion: schemaVersion, Vault: vault, Projects: []project{}, Links: []linked{}, Others: []handoff{}}
	finish := func(outcome string, code int) int {
		answer.Outcome = outcome
		if *asJSON {
			writeJSON(stdout, answer)
		} else {
			fmt.Fprint(stdout, answer.print())
		}
		return code
	}
	projects, err := loadProjects(vault, stderr)
	if err != nil {
		return finish("unavailable", exitUnavailable)
	}
	here, err := chosenProjects(projects, flags, *id)
	if err != nil {
		return usageError(stderr, "%v", err)
	}
	answer.Projects = append(answer.Projects, here...)
	if len(here) == 0 {
		answer.why = "this folder has no project"
		return finish("none", exitNone)
	}
	if len(here) > 1 {
		return finish("ambiguous", exitAmbiguous)
	}

	all := loadHandoffs(vault, here[0], time.Now(), stderr)
	if len(rest) == 1 {
		name := strings.TrimSuffix(path.Base(rest[0]), ".md") + ".md"
		i := slices.IndexFunc(all, func(h handoff) bool {
			return path.Base(h.Path) == name && (!strings.Contains(rest[0], "/") || h.Path == strings.TrimSuffix(rest[0], ".md")+".md")
		})
		if i < 0 {
			answer.why = "no handoff " + rest[0] + " in " + here[0].ID
			return finish("none", exitNone)
		}
		answer.Handoff = &all[i]
	}
	for i := range all {
		switch {
		case all[i].Status == "done" || answer.Handoff == &all[i]:
		case answer.Handoff == nil && !all[i].Conflict:
			answer.Handoff = &all[i]
		default:
			answer.Others = append(answer.Others, all[i])
		}
	}
	if answer.Handoff == nil {
		answer.why = "no open handoff in " + here[0].ID
		return finish("none", exitNone)
	}

	h := answer.Handoff
	_, body, _ := frontLines(h.text)
	answer.Text = visible(strings.TrimSpace(strings.Join(body, "\n")))
	if len(answer.Text) > maxHandoffText {
		end := maxHandoffText
		for !utf8.RuneStart(answer.Text[end]) {
			end--
		}
		answer.Text, answer.Cut = answer.Text[:end], true
	}
	answer.Links = append(answer.Links, linkedRecords(vault, h.Path, h.text)...)
	return finish("resume", exitFound)
}

// loadHandoffs returns the handoffs of a project, the newest first. Two of the same day are in the order of their names,
// because the sync does not keep the time of a file.
func loadHandoffs(vault string, p project, now time.Time, stderr io.Writer) []handoff {
	dir := p.Path + "/handoffs"
	files, err := os.ReadDir(filepath.Join(vault, dir))
	if err != nil && !errors.Is(err, fs.ErrNotExist) {
		fmt.Fprintf(stderr, "brain: skipped %s: %v\n", dir, err)
	}
	var all []handoff
	for _, file := range files {
		rel := dir + "/" + file.Name()
		if path.Ext(rel) != ".md" || strings.HasPrefix(file.Name(), ".") {
			continue
		}
		text, _, err := readRecord(vault, rel)
		if err != nil {
			fmt.Fprintf(stderr, "brain: skipped %s: %v\n", rel, err)
			continue
		}
		text = hideSecrets(text)
		h := handoff{Path: rel, Title: visible(title(text)), Date: frontMatter(text, "date"), Status: "open", Conflict: conflictCopy.MatchString(rel), text: text}
		if strings.EqualFold(frontMatter(text, "status"), "done") {
			h.Status = "done"
		}
		day, err := time.Parse(time.DateOnly, h.Date)
		if err != nil {
			h.Date = ""
			if m := handoffName.FindStringSubmatch(file.Name()); m != nil {
				if day, err = time.Parse(time.DateOnly, m[1]); err == nil {
					h.Date = m[1]
				}
			}
		}
		today, _ := time.Parse(time.DateOnly, now.Format(time.DateOnly))
		h.Stale = h.Date == "" || today.Sub(day) > staleAfter*24*time.Hour
		all = append(all, h)
	}
	slices.SortFunc(all, func(a, b handoff) int {
		return cmp.Or(cmp.Compare(b.Date, a.Date), cmp.Compare(b.Path, a.Path))
	})
	return all
}

// linkedRecords returns what a record links to, each once, in the order of the text.
func linkedRecords(vault, rel, text string) []linked {
	names := noteNames(vault)
	var records []linked
	for _, l := range linksIn(text) {
		target, there := l.resolve(rel, vaultHas(vault), names)
		if there && target == rel || slices.ContainsFunc(records, func(r linked) bool {
			return r.Target == l.target || target != "" && r.Path == target
		}) {
			continue
		}
		r := linked{Target: visible(l.target)}
		if there && filepath.IsLocal(target) {
			r.Path = visible(target)
			if note, exists, err := readRecord(vault, target); err == nil && exists && path.Ext(target) == ".md" {
				note = hideSecrets(note)
				r.Title = visible(title(note))
				r.Date = visible(cmp.Or(frontMatter(note, "date"), frontMatter(note, "updated")))
				r.Status = visible(frontMatter(note, "status"))
				r.SupersededBy = visible(frontMatter(note, "superseded_by"))
			}
		}
		records = append(records, r)
	}
	return records
}

// visible drops the characters that propose refuses, which a note edited by hand can have.
func visible(text string) string {
	return strings.Map(func(r rune) rune {
		if hidden(r) {
			return -1
		}
		return r
	}, strings.ToValidUTF8(text, "�"))
}

func (h handoff) String() string {
	parts := []string{h.Path, cmp.Or(h.Date, "undated")}
	if h.Status == "done" {
		parts = append(parts, "done")
	}
	if h.Conflict {
		parts = append(parts, "conflict copy")
	}
	if h.Stale {
		parts = append(parts, "possibly stale")
	}
	return strings.Join(parts, ", ")
}

func (r linked) String() string {
	if r.Path == "" {
		return r.Target + "  not found"
	}
	status := r.Status
	if r.SupersededBy != "" {
		status = "superseded by " + r.SupersededBy
	}
	var about []string
	for _, part := range []string{r.Title, r.Date, status} {
		if part != "" {
			about = append(about, part)
		}
	}
	return strings.TrimSpace(r.Path + "  " + strings.Join(about, ", "))
}

func (a resumeAnswer) print() string {
	var b strings.Builder
	switch a.Outcome {
	case "unavailable":
		return fmt.Sprintf("unavailable: no readable Brain at %s\n", a.Vault)
	case "none":
		return "none: " + a.why + "\n"
	case "ambiguous":
		fmt.Fprintf(&b, "ambiguous: %d projects for this folder; choose one with --project\n", len(a.Projects))
		for _, p := range a.Projects {
			fmt.Fprintf(&b, "%s  %s\n", p.title(), p.Path)
		}
		return b.String()
	}
	fmt.Fprintf(&b, "resume: %s\n%s\n\n%s\n", a.Handoff, a.Projects[0].briefLine(), a.Text)
	if a.Cut {
		fmt.Fprintf(&b, "… cut here; the rest is in %s\n", a.Handoff.Path)
	}
	if len(a.Links) > 0 {
		b.WriteString("\nLinks to:\n")
		for _, r := range a.Links {
			fmt.Fprintf(&b, "  %s\n", r)
		}
	}
	if len(a.Others) > 0 {
		b.WriteString("\nOther open handoffs:\n")
		for _, h := range a.Others[:min(len(a.Others), maxResults)] {
			fmt.Fprintf(&b, "  %s\n", h)
		}
		if more := len(a.Others) - maxResults; more > 0 {
			fmt.Fprintf(&b, "  and %d older\n", more)
		}
	}
	return b.String()
}
