package main

import (
	"bytes"
	"encoding/json"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
)

// newVault makes a throwaway Brain and home folder, and returns a folder to work in.
func newVault(t *testing.T) (vault, work string) {
	t.Helper()
	root := t.TempDir()
	vault, work = filepath.Join(root, "Brain"), filepath.Join(root, "work")
	t.Setenv("BRAIN_DIR", vault)
	t.Setenv("HOME", filepath.Join(root, "home"))
	t.Setenv("XDG_STATE_HOME", filepath.Join(root, "state"))
	t.Setenv("GIT_CONFIG_NOSYSTEM", "1")
	t.Setenv("GIT_CEILING_DIRECTORIES", root)
	mkdir(t, work)
	mkdir(t, filepath.Join(root, "home"))

	write(t, vault, "projects/alpha/project.yml", "id: alpha\nname: The Alpha\nstatus: active\nremotes:\n  - github.com/Owner/Alpha\n  - git.example.com/team/alpha\naliases: []\n")
	write(t, vault, "projects/alpha/brief.md", "---\nupdated: 2026-01-02\n---\n# Alpha\n")
	write(t, vault, "projects/beta/project.yml", "id: \"beta\"\r\nname: 'Beta'\r\nstatus: active\r\nremotes:\r\n- github.com/owner/beta\r\naliases:\r\n- oldbeta\r\n")
	write(t, vault, "projects/twin1/project.yml", "id: twin1\nstatus: active\nremotes: []\naliases:\n  - twin\n")
	write(t, vault, "projects/twin2/project.yml", "id: twin2\nstatus: dormant\nremotes: []\naliases:\n  - twin\n")
	write(t, vault, "projects/notes.md", "not a project\n")
	mkdir(t, filepath.Join(vault, "projects/empty"))
	write(t, vault, "archive/projects/old/project.yml", "id: old\nstatus: archived\nremotes:\n  - github.com/owner/old\n")
	return vault, work
}

func mkdir(t *testing.T, dir string) {
	t.Helper()
	if err := os.MkdirAll(dir, 0o755); err != nil {
		t.Fatal(err)
	}
}

func write(t *testing.T, vault, path, text string) {
	t.Helper()
	path = filepath.Join(vault, path)
	mkdir(t, filepath.Dir(path))
	if err := os.WriteFile(path, []byte(text), 0o644); err != nil {
		t.Fatal(err)
	}
}

// repo makes a git repository, with an origin unless it is empty.
func repo(t *testing.T, dir, origin string) string {
	t.Helper()
	mkdir(t, dir)
	runGit(t, dir, "init", "-q")
	if origin != "" {
		runGit(t, dir, "remote", "add", "origin", origin)
	}
	return dir
}

func runGit(t *testing.T, dir string, args ...string) {
	t.Helper()
	if out, err := exec.Command("git", append([]string{"-C", dir}, args...)...).CombinedOutput(); err != nil {
		t.Fatalf("git %v: %v\n%s", args, err, out)
	}
}

func brain(args ...string) (code int, stdout, stderr string) {
	return brainWith("", args...)
}

// brainWith runs a command with a text on standard input.
func brainWith(stdin string, args ...string) (code int, stdout, stderr string) {
	var out, errOut bytes.Buffer
	code = run(args, strings.NewReader(stdin), &out, &errOut)
	return code, out.String(), errOut.String()
}

func TestProjectOfFolder(t *testing.T) {
	_, work := newVault(t)
	dir := func(name string) string {
		path := filepath.Join(work, name)
		mkdir(t, path)
		return path
	}
	tests := []struct {
		name, dir string
		code      int
		first     string // how the first line starts
	}{
		{"scp form", repo(t, dir("a1"), "git@github.com:Owner/Alpha.git"), exitFound, "alpha (The Alpha), active"},
		{"ssh with port", repo(t, dir("a2"), "ssh://git@github.com:22/owner/alpha.git"), exitFound, "alpha "},
		{"https with credentials", repo(t, dir("a3"), "https://user:tok@GitHub.com/Owner/Alpha"), exitFound, "alpha "},
		{"trailing slash", repo(t, dir("a4"), "https://github.com/owner/alpha.git/"), exitFound, "alpha "},
		{"second remote of a project", repo(t, dir("a5"), "git@git.example.com:team/alpha.git"), exitFound, "alpha "},
		{"quoted values and Windows line ends", repo(t, dir("b1"), "git@github.com:owner/beta.git"), exitFound, "beta (Beta), active"},
		{"archived", repo(t, dir("o1"), "git@github.com:owner/old.git"), exitFound, "old, archived"},
		{"an unknown remote wins over a matching name", repo(t, dir("x/oldbeta"), "git@github.com:owner/other.git"), exitNone, "none: "},
		{"similar remote", repo(t, dir("a6"), "git@github.com:owner/alpha2.git"), exitNone, "none: "},
		{"name without a remote", repo(t, dir("y/OldBeta"), ""), exitFound, "beta "},
		{"subfolder of a repository", dir("y/OldBeta/sub/dir"), exitFound, "beta "},
		{"name outside git", dir("z/oldbeta"), exitFound, "beta "},
		{"an id is not an alias", dir("alpha"), exitNone, "none: "},
		{"unknown", dir("nothing"), exitNone, "none: "},
		{"two projects", dir("twin"), exitAmbiguous, "ambiguous: 2 projects"},
	}
	for _, tt := range tests {
		t.Run(tt.name, func(t *testing.T) {
			code, out, errOut := brain("project", tt.dir)
			if code != tt.code || !strings.HasPrefix(out, tt.first) || errOut != "" {
				t.Errorf("exit %d, output %q, errors %q; want exit %d, output starting %q", code, out, errOut, tt.code, tt.first)
			}
		})
	}
}

func TestProjectOutput(t *testing.T) {
	_, work := newVault(t)
	alpha := repo(t, filepath.Join(work, "a"), "git@github.com:owner/alpha.git")
	t.Chdir(alpha)
	_, out, _ := brain("project")
	if want := "alpha (The Alpha), active\nbrief: projects/alpha/brief.md, updated 2026-01-02\n"; out != want {
		t.Errorf("got %q, want %q", out, want)
	}
	_, out, _ = brain("project", "--project", "beta")
	if want := "beta (Beta), active\nno brief in projects/beta\n"; out != want {
		t.Errorf("got %q, want %q", out, want)
	}
	code, out, _ := brain("project", "--list")
	if want := "alpha (The Alpha), active\nbeta (Beta), active\ntwin1, active\ntwin2, dormant\nold, archived\n"; code != exitFound || out != want {
		t.Errorf("exit %d, got %q, want %q", code, out, want)
	}
	if code, _, _ := brain("project", "--project", "missing"); code != exitNone {
		t.Errorf("unknown id: exit %d", code)
	}
}

func TestHomeIsNoProject(t *testing.T) {
	vault, _ := newVault(t)
	home := os.Getenv("HOME")
	write(t, vault, "projects/alpha/project.yml", "id: alpha\naliases:\n  - home\n")
	if code, out, _ := brain("project", home); code != exitNone {
		t.Errorf("exit %d, %q", code, out)
	}
	repo(t, home, "")
	sub := filepath.Join(home, "sub")
	mkdir(t, sub)
	if code, out, _ := brain("project", sub); code != exitNone {
		t.Errorf("folder in a home that is a repository: exit %d, %q", code, out)
	}
}

func TestGitHookVariablesAreIgnored(t *testing.T) {
	_, work := newVault(t)
	alpha := repo(t, filepath.Join(work, "a"), "git@github.com:owner/alpha.git")
	other := repo(t, filepath.Join(work, "b"), "git@github.com:owner/beta.git")
	t.Setenv("GIT_DIR", filepath.Join(other, ".git"))
	if _, out, _ := brain("project", alpha); !strings.HasPrefix(out, "alpha ") {
		t.Errorf("got %q", out)
	}
}

func TestProjectJSON(t *testing.T) {
	vault, work := newVault(t)
	mkdir(t, filepath.Join(work, "twin"))
	mkdir(t, filepath.Join(work, "nothing"))
	tests := []struct {
		args    []string
		outcome string
		count   int
	}{
		{[]string{"--project", "alpha"}, "found", 1},
		{[]string{filepath.Join(work, "twin")}, "ambiguous", 2},
		{[]string{filepath.Join(work, "nothing")}, "none", 0},
	}
	for _, tt := range tests {
		_, out, _ := brain(append(append([]string{"project"}, tt.args...), "--json")...)
		var got projectAnswer
		if err := json.Unmarshal([]byte(out), &got); err != nil {
			t.Fatalf("%v: %v in %q", tt.args, err, out)
		}
		if got.SchemaVersion != 1 || got.Outcome != tt.outcome || got.Vault != vault || len(got.Projects) != tt.count {
			t.Errorf("%v: got %+v", tt.args, got)
		}
		if strings.Contains(out, "null") {
			t.Errorf("%v: null in %q", tt.args, out)
		}
	}
}

func TestNoBrain(t *testing.T) {
	_, work := newVault(t)
	t.Setenv("BRAIN_DIR", filepath.Join(work, "missing"))
	code, out, errOut := brain("project", work)
	if code != exitUnavailable || !strings.HasPrefix(out, "unavailable: ") || errOut != "" {
		t.Errorf("exit %d, output %q, errors %q", code, out, errOut)
	}
	if code, out, _ := brain("project", work, "--json"); code != exitUnavailable || !strings.Contains(out, `"projects": []`) {
		t.Errorf("exit %d, output %q", code, out)
	}
}

func TestUnreadableProjectIsReported(t *testing.T) {
	vault, _ := newVault(t)
	mkdir(t, filepath.Join(vault, "projects/broken/project.yml")) // a folder where the file should be
	code, out, errOut := brain("project", "--list")
	if code != exitFound || strings.Contains(out, "broken") || !strings.Contains(errOut, "skipped projects/broken") {
		t.Errorf("exit %d, output %q, errors %q", code, out, errOut)
	}
}

func TestWrongUse(t *testing.T) {
	_, work := newVault(t)
	for _, args := range [][]string{
		{},
		{"nonsense"},
		{"project", "--nonsense"},
		{"project", work, work},
		{"project", work, "--list"},
		{"project", "--list", "--project", "alpha"},
		{"project", "--project", ""},
		{"project", filepath.Join(work, "missing")},
	} {
		if code, out, errOut := brain(args...); code != exitUsage || out != "" || errOut == "" {
			t.Errorf("%v: exit %d, output %q, errors %q", args, code, out, errOut)
		}
	}
}
