// Command brain finds, proposes and saves notes in the Brain, a vault of Markdown files.
// docs/brain-command.md is its contract.
package main

import (
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"io"
	"os"
	"path/filepath"
)

// schemaVersion goes into every --json answer. It changes when a field is removed or changes its meaning.
const schemaVersion = 1

// Exit codes.
const (
	exitFound       = 0
	exitNone        = 1
	exitAmbiguous   = 2
	exitUnavailable = 3
	exitRefused     = 4
	exitProblems    = 5
	exitUsage       = 64
)

const usage = `usage: brain <command>

  project [folder]   the project of a folder: name, id, status, brief
    --list           every project instead
    --project <id>   the project with this id instead
    --json           the answer for programs

  find <words>       whether the notes hold anything relevant, and where
    --project <id>   search this project instead of the folder's
    --all            search every project
    --archive        also search archived projects, history and client memory
    --json           the answer for programs

  propose <record>   check the text on standard input and show the change; writes nothing
    --replaces <record>   the decision that this one replaces: an id, or path:line in an old list
    --json                the answer for programs

  save <proposal>    make a proposed change, after the owner's yes
    --json           the answer for programs

  lifecycle <id> active|dormant|archive|delete
                     show what changing a project's status, or deleting it, does; writes nothing
    --json           the answer for programs

  undo <proposal>    put back a saved lifecycle change
    --json           the answer for programs

  forget <proposal>  delete the backup of a saved lifecycle change, for good
    --json           the answer for programs

  resume [handoff]   the project's newest open handoff, and the records it links to
    --project <id>   of this project instead of the folder's
    --json           the answer for programs

  check              report problems in the notes; changes nothing
    --project <id>   only those of this project
    --json           the answer for programs

  Records: projects/<id>/brief, projects/<id>/decisions/<name>, projects/<id>/topics/<name>,
  projects/<id>/handoffs/<date>-<name>, knowledge/<name>

The Brain is $BRAIN_DIR, or ~/Brain.
`

func main() {
	os.Exit(run(os.Args[1:], os.Stdin, os.Stdout, os.Stderr))
}

func run(args []string, stdin io.Reader, stdout, stderr io.Writer) int {
	if len(args) == 0 {
		fmt.Fprint(stderr, usage)
		return exitUsage
	}
	switch args[0] {
	case "project":
		return runProject(args[1:], stdout, stderr)
	case "find":
		return runFind(args[1:], stdout, stderr)
	case "propose":
		return runPropose(args[1:], stdin, stdout, stderr)
	case "save":
		return runSave(args[1:], stdout, stderr)
	case "lifecycle":
		return runLifecycle(args[1:], stdout, stderr)
	case "undo", "forget":
		return runBackup(args[0], args[1:], stdout, stderr)
	case "resume":
		return runResume(args[1:], stdout, stderr)
	case "check":
		return runCheck(args[1:], stdout, stderr)
	case "help", "-h", "--help":
		fmt.Fprint(stdout, usage)
		return 0
	}
	fmt.Fprintf(stderr, "brain: unknown command %q\n\n%s", args[0], usage)
	return exitUsage
}

func usageError(stderr io.Writer, format string, args ...any) int {
	fmt.Fprintf(stderr, "brain: "+format+"\n", args...)
	return exitUsage
}

// parseArgs reads flags and other arguments in any order; the flag package stops at the first argument that is
// not a flag. Everything after "--" is an argument.
func parseArgs(flags *flag.FlagSet, args []string) ([]string, error) {
	flags.SetOutput(io.Discard)
	var rest []string
	for {
		if err := flags.Parse(args); err != nil {
			return nil, err
		}
		left := flags.Args()
		if len(left) == 0 {
			return rest, nil
		}
		if parsed := len(args) - len(left); parsed > 0 && args[parsed-1] == "--" {
			return append(rest, left...), nil
		}
		rest = append(rest, left[0])
		args = left[1:]
	}
}

// vaultDir is where the Brain should be. It may not exist.
func vaultDir() (string, error) {
	if dir := os.Getenv("BRAIN_DIR"); dir != "" {
		return filepath.Abs(dir)
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return "", errors.New("neither BRAIN_DIR nor HOME is set")
	}
	return filepath.Join(home, "Brain"), nil
}

func writeJSON(w io.Writer, value any) {
	enc := json.NewEncoder(w)
	enc.SetEscapeHTML(false)
	enc.SetIndent("", "  ")
	_ = enc.Encode(value)
}
