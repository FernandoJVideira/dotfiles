package main

import (
	"errors"
	"flag"
	"fmt"
	"io"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
)

// project is one project.yml. Paths are relative to the vault, with forward slashes.
type project struct {
	ID           string `json:"id"`
	Name         string `json:"name"`
	Status       string `json:"status"`
	Path         string `json:"path"`
	Brief        string `json:"brief,omitempty"`
	BriefUpdated string `json:"brief_updated,omitempty"`

	remotes []string
	aliases []string
}

// projectAnswer is what `brain project --json` prints.
type projectAnswer struct {
	SchemaVersion int       `json:"schema_version"`
	Outcome       string    `json:"outcome"` // found, none, ambiguous or unavailable
	Vault         string    `json:"vault"`
	Projects      []project `json:"projects"`
}

func runProject(args []string, stdout, stderr io.Writer) int {
	flags := flag.NewFlagSet("project", flag.ContinueOnError)
	list := flags.Bool("list", false, "")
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
	byID := false
	flags.Visit(func(f *flag.Flag) { byID = byID || f.Name == "project" })
	ways := len(rest)
	if *list {
		ways++
	}
	if byID {
		ways++
	}
	if ways > 1 {
		return usageError(stderr, "give one folder, --project or --list")
	}
	if byID && *id == "" {
		return usageError(stderr, "--project needs an id")
	}

	dir := "."
	if len(rest) == 1 {
		dir = rest[0]
	}
	if dir, err = filepath.Abs(dir); err != nil {
		return usageError(stderr, "%v", err)
	}
	if info, err := os.Stat(dir); err != nil || !info.IsDir() {
		return usageError(stderr, "not a folder: %s", dir)
	}
	vault, err := vaultDir()
	if err != nil {
		return usageError(stderr, "%v", err)
	}

	answer := projectAnswer{SchemaVersion: schemaVersion, Vault: vault, Projects: []project{}}
	what := dir // what was looked for, for the messages
	all, err := loadProjects(vault, stderr)
	switch {
	case err != nil:
	case *list:
		what = "the Brain"
		answer.Projects = append(answer.Projects, all...)
	case byID:
		what = *id
		answer.Projects = append(answer.Projects, projectsWithID(all, *id)...)
	default:
		answer.Projects = append(answer.Projects, projectsOfFolder(all, dir)...)
	}

	code := exitFound
	switch {
	case err != nil:
		answer.Outcome, code = "unavailable", exitUnavailable
	case len(answer.Projects) == 0:
		answer.Outcome, code = "none", exitNone
	case len(answer.Projects) > 1 && !*list:
		answer.Outcome, code = "ambiguous", exitAmbiguous
	default:
		answer.Outcome = "found"
	}
	if *asJSON {
		writeJSON(stdout, answer)
		return code
	}

	switch answer.Outcome {
	case "unavailable":
		fmt.Fprintf(stdout, "unavailable: no readable Brain at %s\n", vault)
	case "none":
		fmt.Fprintf(stdout, "none: no project for %s\n", what)
	case "ambiguous":
		fmt.Fprintf(stdout, "ambiguous: %d projects for %s\n", len(answer.Projects), what)
		for _, p := range answer.Projects {
			fmt.Fprintf(stdout, "%s  %s\n", p.title(), p.Path)
		}
	default:
		for _, p := range answer.Projects {
			fmt.Fprintln(stdout, p.title())
			if !*list {
				fmt.Fprintln(stdout, p.briefLine())
			}
		}
	}
	return code
}

func (p project) title() string {
	title := p.ID
	if p.Name != "" && p.Name != p.ID {
		title += " (" + p.Name + ")"
	}
	if p.Status != "" {
		title += ", " + p.Status
	}
	return title
}

func (p project) briefLine() string {
	if p.Brief == "" {
		return "no brief in " + p.Path
	}
	line := "brief: " + p.Brief
	if p.BriefUpdated != "" {
		line += ", updated " + p.BriefUpdated
	}
	return line
}

// loadProjects reads every project of the vault, archived ones last. A project that cannot be read is reported and
// left out; an error means that there is no Brain to read.
func loadProjects(vault string, stderr io.Writer) ([]project, error) {
	if _, err := os.ReadDir(filepath.Join(vault, "projects")); err != nil {
		return nil, err
	}
	var projects []project
	for _, parent := range []string{"projects", "archive/projects"} {
		entries, err := os.ReadDir(filepath.Join(vault, parent))
		if err != nil && !errors.Is(err, os.ErrNotExist) {
			fmt.Fprintf(stderr, "brain: skipped %s: %v\n", parent, err)
		}
		for _, entry := range entries {
			path := parent + "/" + entry.Name()
			data, err := os.ReadFile(filepath.Join(vault, path, "project.yml"))
			if err != nil {
				// A stray file or a folder without a project.yml is not a project.
				if info, statErr := os.Stat(filepath.Join(vault, path)); statErr == nil && info.IsDir() && !errors.Is(err, os.ErrNotExist) {
					fmt.Fprintf(stderr, "brain: skipped %s: %v\n", path, err)
				}
				continue
			}
			p := parseProject(string(data))
			p.Path = path
			if p.ID == "" {
				p.ID = entry.Name()
			}
			if brief, err := os.ReadFile(filepath.Join(vault, path, "brief.md")); err == nil {
				p.Brief = path + "/brief.md"
				p.BriefUpdated = frontMatter(string(brief), "updated")
			}
			projects = append(projects, p)
		}
	}
	return projects, nil
}

// parseProject reads the YAML that project.yml files use: `key: value`, and lists with one `- item` per line.
func parseProject(text string) project {
	var p project
	list := ""
	for line := range strings.Lines(text) {
		line = strings.TrimRight(line, " \t\r\n")
		if item, ok := strings.CutPrefix(strings.TrimLeft(line, " \t"), "- "); ok {
			switch list {
			case "remotes":
				p.remotes = append(p.remotes, normalizeRemote(yamlValue(item)))
			case "aliases":
				p.aliases = append(p.aliases, strings.ToLower(yamlValue(item)))
			}
			continue
		}
		key, value, ok := strings.Cut(line, ":")
		if !ok || key == "" || strings.ContainsAny(key[:1], " \t#") {
			continue
		}
		list = key
		switch key {
		case "id":
			p.ID = yamlValue(value)
		case "name":
			p.Name = yamlValue(value)
		case "status":
			p.Status = yamlValue(value)
		}
	}
	return p
}

// yamlValue removes the spaces around a plain value, and its quotes.
func yamlValue(s string) string {
	s = strings.TrimSpace(s)
	if len(s) >= 2 && (s[0] == '"' || s[0] == '\'') && s[len(s)-1] == s[0] {
		return s[1 : len(s)-1]
	}
	return s
}

// frontMatter is the value of a key in the block between the first two `---` lines of a note.
func frontMatter(text, key string) string {
	first := true
	for line := range strings.Lines(text) {
		line = strings.TrimRight(line, " \t\r\n")
		if first {
			if line != "---" {
				return ""
			}
			first = false
			continue
		}
		if line == "---" {
			return ""
		}
		if value, ok := strings.CutPrefix(line, key+":"); ok {
			return yamlValue(value)
		}
	}
	return ""
}

// chosenProjects returns the project given with --project, or else those of the current folder.
func chosenProjects(projects []project, flags *flag.FlagSet, id string) ([]project, error) {
	byID := false
	flags.Visit(func(f *flag.Flag) { byID = byID || f.Name == "project" })
	if byID {
		found := projectsWithID(projects, id)
		if len(found) == 0 {
			return nil, fmt.Errorf("no project has the id %q", id)
		}
		return found, nil
	}
	dir, err := filepath.Abs(".")
	if err != nil {
		return nil, err
	}
	return projectsOfFolder(projects, dir), nil
}

func projectsWithID(all []project, id string) []project {
	var found []project
	for _, p := range all {
		if p.ID == id {
			found = append(found, p)
		}
	}
	return found
}

// projectsOfFolder compares the folder's origin remote with the projects' remotes. Only a folder without a remote is
// compared by name with their aliases. A project's id is not an alias, and the home folder belongs to no project.
func projectsOfFolder(all []project, dir string) []project {
	if isHome(dir) {
		return nil
	}
	remote := normalizeRemote(git(dir, "remote", "get-url", "origin"))
	name := ""
	if remote == "" {
		if top := git(dir, "rev-parse", "--show-toplevel"); top != "" {
			dir = top
		}
		if isHome(dir) {
			return nil
		}
		name = strings.ToLower(filepath.Base(dir))
	}
	var found []project
	for _, p := range all {
		if remote != "" && slices.Contains(p.remotes, remote) || name != "" && slices.Contains(p.aliases, name) {
			found = append(found, p)
		}
	}
	return found
}

func isHome(dir string) bool {
	home, err := os.UserHomeDir()
	if err != nil {
		return false
	}
	a, errA := os.Stat(dir)
	b, errB := os.Stat(home)
	return errA == nil && errB == nil && os.SameFile(a, b)
}

// git runs one git command in a folder and returns its output, or nothing when it fails.
func git(dir string, args ...string) string {
	cmd := exec.Command("git", append([]string{"-C", dir}, args...)...)
	// A git hook sets these, and they would win over the folder.
	cmd.Env = slices.DeleteFunc(os.Environ(), func(v string) bool {
		return strings.HasPrefix(v, "GIT_DIR=") || strings.HasPrefix(v, "GIT_WORK_TREE=")
	})
	out, err := cmd.Output()
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(out))
}

var (
	remoteScheme = regexp.MustCompile(`^[^:/]+://`)
	remoteUser   = regexp.MustCompile(`^[^/]*@`)
	remotePort   = regexp.MustCompile(`^([^/:]+):[0-9]+/`)
	remoteColon  = regexp.MustCompile(`^([^/:]+):`)
)

// normalizeRemote turns the forms of a remote (git@host:owner/repo, ssh://, https://) into host/owner/repo in lower
// case, without credentials and port.
func normalizeRemote(remote string) string {
	r := strings.TrimSuffix(strings.TrimRight(strings.ToLower(remote), "/"), ".git")
	if remoteScheme.MatchString(r) {
		r = remoteUser.ReplaceAllString(remoteScheme.ReplaceAllString(r, ""), "")
		return remotePort.ReplaceAllString(r, "$1/")
	}
	return remoteColon.ReplaceAllString(remoteUser.ReplaceAllString(r, ""), "$1/")
}
