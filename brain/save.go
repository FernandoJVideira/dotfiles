package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"strings"
	"syscall"
	"time"
)

const keepProposals = 7 * 24 * time.Hour

// proposal is a change that waits for the owner's yes. Its id is taken from its content, so a yes to an id is a yes to
// exactly what was shown.
type proposal struct {
	Vault   string   `json:"vault"`
	Changes []change `json:"changes"`
}

// change is one file as it will be, and the hash of what it was; the hash is empty for a new file.
type change struct {
	Path   string `json:"path"`
	Was    string `json:"was"`
	After  string `json:"after"`
	before string
}

func newChange(path, before string, exists bool, after string) change {
	c := change{Path: path, After: after, before: before}
	if exists {
		c.Was = hash(before)
	}
	return c
}

func hash(text string) string {
	sum := sha256.Sum256([]byte(text))
	return hex.EncodeToString(sum[:])
}

var proposalID = regexp.MustCompile(`^[0-9a-f]{8}$`)

// stateDir holds the proposals. It is outside the Brain, which is synced.
func stateDir() (string, error) {
	state := os.Getenv("XDG_STATE_HOME")
	if !filepath.IsAbs(state) {
		home, err := os.UserHomeDir()
		if err != nil {
			return "", err
		}
		state = filepath.Join(home, ".local/state")
	}
	dir := filepath.Join(state, "brain")
	return dir, os.MkdirAll(dir, 0o700)
}

// storeProposal keeps a proposal and returns its id. It also removes the old ones.
func storeProposal(p proposal) (string, error) {
	dir, err := stateDir()
	if err != nil {
		return "", err
	}
	removeOldProposals(dir)
	data, err := json.Marshal(p)
	if err != nil {
		return "", err
	}
	id := hash(string(data))[:8]
	return id, writeFile(filepath.Join(dir, id+".json"), dir, string(data), 0o600)
}

func removeOldProposals(dir string) {
	files, _ := filepath.Glob(filepath.Join(dir, "*.json"))
	for _, file := range files {
		if info, err := os.Stat(file); err == nil && time.Since(info.ModTime()) > keepProposals {
			_ = os.Remove(file)
		}
	}
}

// writeFile puts a whole file in place, or leaves what was there. tmp is a folder on the same disk.
func writeFile(file, tmp, text string, mode fs.FileMode) error {
	f, err := os.CreateTemp(tmp, ".brain-*")
	if err != nil {
		return err
	}
	defer os.Remove(f.Name())
	_, err = f.WriteString(text)
	err = errors.Join(err, f.Chmod(mode), f.Sync(), f.Close())
	if err != nil {
		return err
	}
	return os.Rename(f.Name(), file)
}

// saveAnswer is what `brain save --json` prints. Files are full paths.
type saveAnswer struct {
	SchemaVersion int      `json:"schema_version"`
	Outcome       string   `json:"outcome"` // saved, refused or unavailable
	Files         []string `json:"files"`
	Warnings      []string `json:"warnings"`
	Reasons       []string `json:"reasons"`
}

func runSave(args []string, stdout, stderr io.Writer) int {
	flags := flag.NewFlagSet("save", flag.ContinueOnError)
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
		return usageError(stderr, "save needs the id that propose printed")
	}
	vault, err := vaultDir()
	if err != nil {
		return usageError(stderr, "%v", err)
	}

	answer := saveAnswer{SchemaVersion: schemaVersion, Files: []string{}, Warnings: []string{}, Reasons: []string{}}
	code := exitFound
	if _, statErr := os.ReadDir(filepath.Join(vault, "projects")); statErr != nil {
		answer.Outcome, code = "unavailable", exitUnavailable
	} else if saved, err := save(vault, rest[0]); err != nil {
		answer.Outcome, code = "refused", exitRefused
		answer.Reasons = append(answer.Reasons, err.Error())
	} else {
		answer.Outcome = "saved"
		for _, c := range saved {
			answer.Files = append(answer.Files, filepath.Join(vault, c.Path))
			for _, l := range brokenLinks(vault, c.Path, c.After) {
				answer.Warnings = append(answer.Warnings, fmt.Sprintf("%s:%d links to %s, which is not there", c.Path, l.line, l.target))
			}
		}
	}

	switch {
	case *asJSON:
		writeJSON(stdout, answer)
	case answer.Outcome == "unavailable":
		fmt.Fprintf(stdout, "unavailable: no readable Brain at %s\n", vault)
	case answer.Outcome == "refused":
		fmt.Fprint(stdout, refusal(answer.Reasons))
	default:
		for _, file := range answer.Files {
			fmt.Fprintf(stdout, "saved: %s\n", file)
		}
		for _, w := range answer.Warnings {
			fmt.Fprintf(stdout, "  warning: %s\n", w)
		}
	}
	return code
}

// save makes the changes of a proposal: all of them, or none.
func save(vault, id string) ([]change, error) {
	dir, err := stateDir()
	if err != nil {
		return nil, err
	}
	// One save at a time, so that nothing changes between looking at a file and writing it.
	lock, err := os.OpenFile(filepath.Join(dir, "lock"), os.O_CREATE|os.O_RDWR, 0o600)
	if err != nil {
		return nil, err
	}
	defer lock.Close()
	if err := syscall.Flock(int(lock.Fd()), syscall.LOCK_EX); err != nil {
		return nil, err
	}

	removeOldProposals(dir)
	file := filepath.Join(dir, id+".json")
	data, err := os.ReadFile(file)
	if errors.Is(err, fs.ErrNotExist) {
		return nil, fmt.Errorf("there is no proposal %s. It was saved already, or is older than 7 days", id)
	}
	if err != nil {
		return nil, err
	}
	var p proposal
	if err := json.Unmarshal(data, &p); err != nil || hash(string(data))[:8] != id {
		return nil, fmt.Errorf("proposal %s was changed after it was shown; propose it again", id)
	}
	if p.Vault != vault {
		return nil, fmt.Errorf("proposal %s is for the Brain at %s", id, p.Vault)
	}
	for i, c := range p.Changes {
		now, exists, err := readRecord(vault, c.Path)
		if err != nil {
			return nil, err
		}
		if exists != (c.Was != "") || exists && hash(now) != c.Was {
			return nil, fmt.Errorf("%s changed since the proposal; read it and propose again", c.Path)
		}
		p.Changes[i].before = now
	}

	for i, c := range p.Changes {
		if err := writeChange(vault, c); err != nil {
			err = fmt.Errorf("%s could not be written: %w", c.Path, err)
			for _, done := range p.Changes[:i+1] {
				err = errors.Join(err, undo(vault, done))
			}
			return nil, err
		}
	}
	_ = os.Remove(file)
	return p.Changes, nil
}

// writeChange writes one file and reads it back.
func writeChange(vault string, c change) error {
	file := filepath.Join(vault, c.Path)
	if err := os.MkdirAll(filepath.Dir(file), 0o755); err != nil {
		return err
	}
	mode := fs.FileMode(0o644)
	if info, err := os.Stat(file); err == nil {
		mode = info.Mode().Perm()
	}
	if err := writeFile(file, tempDir(vault, file), c.After, mode); err != nil {
		return err
	}
	now, err := os.ReadFile(file)
	if err == nil && !bytes.Equal(now, []byte(c.After)) {
		err = errors.New("it does not hold what was written")
	}
	return err
}

// tempDir is where a file is made before it is moved into place: inside .git, where the sync does not see it.
func tempDir(vault, file string) string {
	if git := filepath.Join(vault, ".git"); isDir(git) {
		return git
	}
	return filepath.Dir(file)
}

func isDir(path string) bool {
	info, err := os.Stat(path)
	return err == nil && info.IsDir()
}

// undo puts back what was there before a change that this save made.
func undo(vault string, c change) error {
	file := filepath.Join(vault, c.Path)
	now, err := os.ReadFile(file)
	if errors.Is(err, fs.ErrNotExist) || err == nil && string(now) == c.before {
		return nil
	}
	if err == nil && string(now) != c.After {
		return nil // someone else's change
	}
	if c.Was == "" {
		err = os.Remove(file)
	} else {
		err = writeFile(file, tempDir(vault, file), c.before, 0o644)
	}
	if err != nil {
		return fmt.Errorf("%s was changed and could not be put back: %s", c.Path, strings.TrimSpace(err.Error()))
	}
	return nil
}
