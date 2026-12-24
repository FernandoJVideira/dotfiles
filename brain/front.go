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
	wiki   bool // [[target]], and not [text](target)
}

// linksIn returns the links of a note to other files of the vault. Code is left out.
func linksIn(text string) []link {
	var links []link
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
			links = append(links, link{i + 1, target, true})
		}
		for _, m := range markdownLink.FindAllStringSubmatch(line, -1) {
			if strings.Contains(m[1], ":") || strings.HasPrefix(m[1], "/") {
				continue // a web address, or a file outside the vault
			}
			links = append(links, link{i + 1, strings.ReplaceAll(m[1], "%20", " "), false})
		}
	}
	return links
}

// resolve finds the file that a link in the note rel leads to. exists says whether a path of the vault is there; names
// holds the paths of all notes by name, because Obsidian finds a note by its name alone. When several notes of other
// projects have that name, the link leads somewhere but the path is empty.
func (l link) resolve(rel string, exists func(string) bool, names map[string][]string) (target string, there bool) {
	if !l.wiki {
		target = path.Join(path.Dir(rel), l.target)
		return target, exists(target)
	}
	for _, target := range []string{l.target + ".md", l.target} {
		if exists(target) {
			return path.Clean(target), true
		}
	}
	found := names[strings.ToLower(strings.TrimSuffix(l.target, ".md"))]
	if len(found) == 1 {
		return found[0], true
	}
	if parts := strings.SplitN(rel, "/", 3); len(parts) == 3 {
		for _, target := range found {
			if strings.HasPrefix(target, parts[0]+"/"+parts[1]+"/") {
				return target, true
			}
		}
	}
	return "", len(found) > 0
}
