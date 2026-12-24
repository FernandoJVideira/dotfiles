package main

import (
	"errors"
	"fmt"
	"io"
	"io/fs"
	"os"
	"path"
	"path/filepath"
	"regexp"
	"strings"
	"unicode"
)

// entry is the part of a note that `find` shows as one result: a dated bullet, a section of a page, or a whole
// decision file.
type entry struct {
	path    string // relative to the vault
	kind    string // decision, topic, brief, handoff, knowledge, history, memory or note
	owner   string // a project's id, "knowledge" or "archive"
	heading string
	date    string
	status  string
	// supersededBy names the replacement of a superseded entry, when the note says it.
	supersededBy string
	conflict     bool // a copy that the sync left after a conflict
	lines        []noteLine
}

type noteLine struct {
	number int
	text   string
}

var (
	datedBullet  = regexp.MustCompile(`^- (\d{4}-\d{2}-\d{2})\s*\|\s*(.*)$`)
	datePattern  = regexp.MustCompile(`\b\d{4}-\d{2}-\d{2}\b`)
	heading      = regexp.MustCompile(`^#{1,6}\s+(.*)$`)
	supersededBy = regexp.MustCompile(`(?i)\(superseded by ([^)]+)\)`)
	superseded   = regexp.MustCompile(`(?i)^\W*superseded\b`)
	conflictCopy = regexp.MustCompile(`\.(conflict|from)-[^/]+$`)
)

// loadEntries reads the notes of every project and the shared knowledge. Unless archive is set it leaves out archived
// projects, the archive's own notes, history and client memory; `current` is searched even when it is archived.
func loadEntries(vault string, projects []project, current string, archive bool, stderr io.Writer) []entry {
	var entries []entry
	read := func(root, owner string, skip func(rel string) bool) {
		err := filepath.WalkDir(filepath.Join(vault, root), func(file string, d fs.DirEntry, err error) error {
			rel, relErr := filepath.Rel(vault, file)
			if relErr != nil {
				return relErr
			}
			rel = filepath.ToSlash(rel)
			if err != nil {
				if !errors.Is(err, fs.ErrNotExist) {
					fmt.Fprintf(stderr, "brain: skipped %s: %v\n", rel, err)
				}
				return nil
			}
			if rel != root && (strings.HasPrefix(d.Name(), ".") || skip != nil && skip(rel)) {
				if d.IsDir() {
					return filepath.SkipDir
				}
				return nil
			}
			// Only plain files: a link could lead out of the vault.
			if !d.Type().IsRegular() || path.Ext(rel) != ".md" {
				return nil
			}
			data, err := os.ReadFile(file)
			if err != nil {
				fmt.Fprintf(stderr, "brain: skipped %s: %v\n", rel, err)
				return nil
			}
			entries = append(entries, parseNote(rel, noteKind(strings.TrimPrefix(rel, root+"/"), owner), owner, string(data))...)
			return nil
		})
		if err != nil {
			fmt.Fprintf(stderr, "brain: skipped %s: %v\n", root, err)
		}
	}

	for _, p := range projects {
		if strings.HasPrefix(p.Path, "archive/") && !archive && p.ID != current {
			continue
		}
		read(p.Path, p.ID, func(rel string) bool {
			return !archive && (rel == p.Path+"/history" || rel == p.Path+"/memory")
		})
	}
	read("knowledge", "knowledge", nil)
	if archive {
		read("archive", "archive", func(rel string) bool { return rel == "archive/projects" })
	}
	return entries
}

// noteKind says what a note is from its path inside its project.
func noteKind(rel, owner string) string {
	if owner == "knowledge" {
		return "knowledge"
	}
	dir, _, nested := strings.Cut(rel, "/")
	if nested {
		switch dir {
		case "decisions":
			return "decision"
		case "topics":
			return "topic"
		case "handoffs":
			return "handoff"
		case "history", "memory":
			return dir
		}
		return "note"
	}
	switch name, _, _ := strings.Cut(rel, "."); name {
	case "decisions":
		return "decision"
	case "brief":
		return "brief"
	}
	return "note"
}

// parseNote cuts a note into entries. A dated bullet (`- 2026-01-02 | …`) is an entry of its own, and what is left of
// a section is another. A file in decisions/ is one entry.
func parseNote(rel, kind, owner, text string) []entry {
	text = strings.ToValidUTF8(text, "�")
	page := entry{path: rel, kind: kind, owner: owner, conflict: conflictCopy.MatchString(rel)}
	page.date = frontMatter(text, "date")
	if page.date == "" {
		page.date = frontMatter(text, "updated")
	}
	page.status = strings.ToLower(frontMatter(text, "status"))
	page.supersededBy = frontMatter(text, "superseded_by")
	summary := frontMatter(text, "summary")
	if page.supersededBy != "" || superseded.MatchString(summary) {
		page.status = "superseded"
	}
	whole := kind == "decision" && strings.Contains(rel, "/decisions/")
	if kind == "decision" && !whole && page.status == "" {
		page.status = "accepted" // the old lists hold decisions that were made
	}

	var entries []entry
	section := page
	bullet := -1 // the index in entries of the dated bullet being read
	flush := func() {
		if len(section.lines) > 0 {
			entries = append(entries, section)
		}
	}
	front, fence := false, false
	number := 0
	for line := range strings.Lines(text) {
		number++
		line = strings.TrimRight(line, " \t\r\n")
		if number == 1 && line == "---" {
			front = true
			continue
		}
		if front {
			if line == "---" {
				front = false
			} else if strings.HasPrefix(line, "summary:") {
				section.lines = append(section.lines, noteLine{number, summary})
			}
			continue
		}
		trimmed := strings.TrimSpace(line)
		if strings.HasPrefix(trimmed, "```") || strings.HasPrefix(trimmed, "~~~") {
			fence = !fence
		}
		if trimmed == "" {
			continue
		}
		if !fence && !whole {
			if m := heading.FindStringSubmatch(line); m != nil {
				flush()
				bullet = -1
				section = page
				section.heading = m[1]
				if date := datePattern.FindString(m[1]); date != "" {
					section.date = date
				}
				section.mark(m[1])
				section.lines = []noteLine{{number, ""}}
				continue
			}
			if m := datedBullet.FindStringSubmatch(line); m != nil {
				item := page
				item.date = m[1]
				item.lines = []noteLine{{number, m[2]}}
				item.mark(m[2])
				entries = append(entries, item)
				bullet = len(entries) - 1
				continue
			}
		}
		// Indented lines continue the bullet above them.
		if bullet >= 0 && (line[0] == ' ' || line[0] == '\t') {
			entries[bullet].lines = append(entries[bullet].lines, noteLine{number, trimmed})
			entries[bullet].mark(trimmed)
			continue
		}
		bullet = -1
		if whole && section.heading == "" {
			if m := heading.FindStringSubmatch(line); m != nil {
				section.heading = m[1]
				section.lines = append(section.lines, noteLine{number, ""})
				continue
			}
		}
		section.lines = append(section.lines, noteLine{number, trimmed})
	}
	flush()
	return entries
}

// mark notes that a text says of itself that it was superseded.
func (e *entry) mark(text string) {
	if m := supersededBy.FindStringSubmatch(text); m != nil {
		e.status, e.supersededBy = "superseded", strings.TrimSpace(m[1])
	} else if superseded.MatchString(text) {
		e.status = "superseded"
	}
}

// words are the runs of letters and digits of a text, in lower case.
func words(text string) []string {
	return strings.FieldsFunc(strings.ToLower(text), func(r rune) bool {
		return !unicode.IsLetter(r) && !unicode.IsDigit(r)
	})
}
