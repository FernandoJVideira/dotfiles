package main

import (
	"errors"
	"path"
	"regexp"
	"strings"
)

// frontLines cuts a note into the lines between the first two `---` lines and the rest, all without line ends.
func frontLines(text string) (front, body []string, err error) {
	lines := strings.Split(text, "\n")
	if strings.TrimRight(lines[0], " \t\r") != "---" {
		return nil, lines, nil
	}
	for i, line := range lines[1:] {
		if strings.TrimRight(line, " \t\r") == "---" {
			return lines[1 : i+1], lines[i+2:], nil
		}
	}
	return nil, lines, errors.New("the block that starts with --- does not end")
}

// setFront sets a key in the front matter of a note, which it adds when there is none.
func setFront(text, key, value string) (string, error) {
	front, body, err := frontLines(text)
	if err != nil {
		return "", err
	}
	line := key + ": " + value
	out := []string{"---"}
	set := false
	for _, old := range front {
		if strings.HasPrefix(old, key+":") {
			old, set = line, true
		}
		out = append(out, old)
	}
	if !set {
		out = append(out, line)
	}
	out = append(out, "---")
	return strings.Join(append(out, body...), "\n"), nil
}

// title is the first heading of a note.
func title(text string) string {
	_, body, _ := frontLines(text)
	for _, line := range body {
		if m := heading.FindStringSubmatch(strings.TrimRight(line, " \t\r")); m != nil {
			return m[1]
		}
	}
	return ""
}

var (
	wikiLink     = regexp.MustCompile(`\[\[([^\]|#]+)[^\]]*\]\]`)
	markdownLink = regexp.MustCompile(`\]\(([^)\s#]+)[^)]*\)`)
	codeSpan     = regexp.MustCompile("`[^`]*`")
)

type link struct {
	line   int
	target string
}

// brokenLinks returns the links of a note that lead to no file. exists says whether a path of the vault is there;
// names holds the names of all notes, without folder and extension, because Obsidian finds a note by its name alone.
func brokenLinks(rel, text string, exists func(string) bool, names map[string]bool) []link {
	var broken []link
	fence := false
	for i, line := range strings.Split(text, "\n") {
		if t := strings.TrimSpace(line); strings.HasPrefix(t, "```") || strings.HasPrefix(t, "~~~") {
			fence = !fence
		}
		if fence {
			continue
		}
		line = codeSpan.ReplaceAllString(line, "")
		for _, m := range wikiLink.FindAllStringSubmatch(line, -1) {
			target := strings.TrimSpace(strings.TrimSuffix(m[1], `\`)) // in a table the | is written \|
			if names[strings.ToLower(strings.TrimSuffix(target, ".md"))] || exists(target) || exists(target+".md") {
				continue
			}
			broken = append(broken, link{i + 1, target})
		}
		for _, m := range markdownLink.FindAllStringSubmatch(line, -1) {
			target := m[1]
			if strings.Contains(target, ":") || strings.HasPrefix(target, "/") {
				continue // a web address, or a file outside the vault
			}
			target = strings.ReplaceAll(target, "%20", " ")
			if !exists(path.Join(path.Dir(rel), target)) {
				broken = append(broken, link{i + 1, target})
			}
		}
	}
	return broken
}
