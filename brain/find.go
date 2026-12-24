package main

import (
	"cmp"
	"errors"
	"flag"
	"fmt"
	"io"
	"math"
	"slices"
	"strings"
	"unicode"
)

const (
	maxResults   = 5
	maxOutput    = 2048 // bytes of text output
	extractRunes = 220
	// An entry is relevant when it matches this share of the words asked for, rare words counting for more.
	minCoverage = 0.5
	// A task written as a whole sentence has many words that no single entry has. So an entry with a smaller share is
	// relevant too when it matches several words that together weigh this many times the rarest possible word.
	// Tried on real notes: lower lets in many unrelated entries, higher misses more of the right ones.
	minEvidence = 1.4
)

// findAnswer is what `brain find --json` prints.
type findAnswer struct {
	SchemaVersion int      `json:"schema_version"`
	Outcome       string   `json:"outcome"` // retrieve, skip, ambiguous or unavailable
	Vault         string   `json:"vault"`
	Searched      []string `json:"searched"` // project ids, "knowledge" and "archive"
	Total         int      `json:"total"`    // every match, also those not in results
	Results       []result `json:"results"`
	Elsewhere     []count  `json:"elsewhere"`
	Unknown       []string `json:"unknown"` // words that no note has
	// Projects are the candidates of an ambiguous folder.
	Projects []project `json:"projects,omitempty"`
}

type result struct {
	Path         string   `json:"path"`
	Line         int      `json:"line"`
	Kind         string   `json:"kind"`
	In           string   `json:"in"`
	Date         string   `json:"date,omitempty"`
	Status       string   `json:"status,omitempty"`
	SupersededBy string   `json:"superseded_by,omitempty"`
	Conflict     bool     `json:"conflict,omitempty"`
	Extract      string   `json:"extract"`
	Matches      []string `json:"matches"`

	score float64
}

type count struct {
	In    string `json:"in"`
	Count int    `json:"count"`
}

func runFind(args []string, stdout, stderr io.Writer) int {
	flags := flag.NewFlagSet("find", flag.ContinueOnError)
	id := flags.String("project", "", "")
	everywhere := flags.Bool("all", false, "")
	archive := flags.Bool("archive", false, "")
	asJSON := flags.Bool("json", false, "")
	rest, err := parseArgs(flags, args)
	if errors.Is(err, flag.ErrHelp) {
		fmt.Fprint(stdout, usage)
		return 0
	}
	if err != nil {
		return usageError(stderr, "%v", err)
	}
	terms := searchTerms(rest)
	if len(terms) == 0 {
		return usageError(stderr, "find needs words to look for")
	}
	byID := false
	flags.Visit(func(f *flag.Flag) { byID = byID || f.Name == "project" })
	if byID && *everywhere {
		return usageError(stderr, "give --project or --all")
	}
	vault, err := vaultDir()
	if err != nil {
		return usageError(stderr, "%v", err)
	}

	answer := findAnswer{SchemaVersion: schemaVersion, Vault: vault, Searched: []string{}, Results: []result{}, Elsewhere: []count{}, Unknown: []string{}}
	finish := func(outcome string, code int) int {
		answer.Outcome = outcome
		if *asJSON {
			writeJSON(stdout, answer)
		} else {
			fmt.Fprint(stdout, answer.text())
		}
		return code
	}
	projects, err := loadProjects(vault, stderr)
	if err != nil {
		return finish("unavailable", exitUnavailable)
	}

	var here []project
	if !*everywhere {
		if here, err = chosenProjects(projects, flags, *id); err != nil {
			return usageError(stderr, "%v", err)
		}
	}
	if len(here) > 1 {
		answer.Projects = here
		return finish("ambiguous", exitAmbiguous)
	}
	current := ""
	if len(here) == 1 {
		current = here[0].ID
	}

	entries := loadEntries(vault, projects, current, *archive, stderr)
	inScope := func(owner string) bool {
		return *everywhere || owner == current || owner == "knowledge" || owner == "archive"
	}
	for _, e := range entries {
		if inScope(e.owner) && !slices.Contains(answer.Searched, e.owner) {
			answer.Searched = append(answer.Searched, e.owner)
		}
	}
	var results []result
	found, unknown := search(entries, terms)
	answer.Unknown = append(answer.Unknown, unknown...)
	for _, r := range found {
		if inScope(r.In) {
			results = append(results, r)
			continue
		}
		i := slices.IndexFunc(answer.Elsewhere, func(c count) bool { return c.In == r.In })
		if i < 0 {
			i = len(answer.Elsewhere)
			answer.Elsewhere = append(answer.Elsewhere, count{In: r.In})
		}
		answer.Elsewhere[i].Count++
	}
	slices.SortStableFunc(answer.Elsewhere, func(a, b count) int { return cmp.Compare(b.Count, a.Count) })
	answer.Total = len(results)
	answer.Results = append(answer.Results, results[:min(len(results), maxResults)]...)
	if answer.Total == 0 {
		return finish("skip", exitNone)
	}
	return finish("retrieve", exitFound)
}

// stopWords say nothing about the subject. Agents tend to pass the question as it was asked, and a task often says how
// it wants to be done: "do it now, without asking first". The last two lines are the words of that.
var stopWords = strings.Fields(`a about an and are as at be by can did do does for from had has have how i in is it its
	my of on or our should so that the their there this to use was we were what when where which who why will with you
	choose chose chosen decide decided decision explain please reason
	after again all also am any anything ask asked asking before but comes done each every everything everywhere first
	gets give go if just like me more next no not now off one only out some start started tell then too want way without`)

// searchTerms are the words to look for, each once. "wait" and "waiting" are one word, and a single letter or digit is in
// too many dates and lists to mean anything.
func searchTerms(args []string) []string {
	var all, terms []string
	for _, word := range words(strings.Join(args, " ")) {
		if slices.ContainsFunc(all, func(other string) bool { return stem(other) == stem(word) }) {
			continue
		}
		all = append(all, word)
		if len(word) > 1 && !slices.Contains(stopWords, word) {
			terms = append(terms, word)
		}
	}
	if len(terms) == 0 {
		return all
	}
	return terms
}

// matchWord says how well a word of a note matches a term: 1 for the same word, less for another form of it or a
// longer word that starts with it, 0 for no match.
func matchWord(term, word string) float64 {
	if term == word {
		return 1
	}
	if stem(term) == stem(word) {
		return 0.9
	}
	if len(term) >= 4 && strings.HasPrefix(word, term) {
		return 0.6
	}
	return 0
}

// stem cuts the common English endings, so that "hooks" finds "hook" and "cached" finds "caching". What is left is not
// always a word; it only has to be the same for the forms of one word and different for others.
func stem(word string) string {
	if cut, ok := strings.CutSuffix(word, "ies"); ok && len(cut) >= 3 {
		return cut + "y"
	}
	for _, ending := range []string{"ing", "ed"} {
		cut, ok := strings.CutSuffix(word, ending)
		if !ok || len(cut) < 4 {
			continue
		}
		if last := cut[len(cut)-1]; last == cut[len(cut)-2] && last != 'l' && last != 's' {
			return cut[:len(cut)-1] // running, run
		}
		return cut
	}
	for _, ending := range []string{"ches", "shes", "xes", "sses", "zes"} {
		if strings.HasSuffix(word, ending) && len(word) > 4 {
			return word[:len(word)-2]
		}
	}
	if len(word) > 3 && strings.HasSuffix(word, "s") && !strings.HasSuffix(word, "ss") {
		word = word[:len(word)-1]
	}
	if len(word) > 4 {
		word = strings.TrimSuffix(word, "e")
	}
	return word
}

// search returns the relevant entries, best first, and the terms that no entry has. Superseded and rejected entries
// come after all others.
func search(entries []entry, terms []string) (results []result, unknown []string) {
	type match struct {
		entry   *entry
		quality []float64 // per term
		length  int
	}
	matches := make([]match, 0, len(entries))
	found := make([]int, len(terms)) // the number of entries with each term
	total := 0
	for i := range entries {
		m := match{entry: &entries[i], quality: make([]float64, len(terms))}
		look := func(text string) {
			for _, word := range words(text) {
				m.length++
				for t, term := range terms {
					m.quality[t] = max(m.quality[t], matchWord(term, word))
				}
			}
		}
		look(m.entry.heading)
		for _, line := range m.entry.lines {
			look(line.text)
		}
		total += m.length
		for t, q := range m.quality {
			if q > 0 {
				found[t]++
			}
		}
		matches = append(matches, m)
	}

	// Rare words weigh more. A word that is in no note says nothing about which entry is meant, so it weighs as little
	// as the most ordinary word that was found; it still counts against an entry that has none of the others.
	weights := make([]float64, len(terms))
	least := math.Inf(1)
	for t := range terms {
		if found[t] > 0 {
			weights[t] = math.Log(1 + float64(len(entries))/float64(found[t]))
			least = min(least, weights[t])
		} else {
			unknown = append(unknown, terms[t])
		}
	}
	if len(unknown) == len(terms) {
		return nil, unknown
	}
	all := 0.0
	for t := range terms {
		if found[t] == 0 {
			weights[t] = least
		}
		all += weights[t]
	}
	average := float64(total) / float64(max(len(entries), 1))
	evidence := minEvidence * math.Log(1+float64(len(entries)))

	for _, m := range matches {
		got, covered := 0.0, 0.0
		var matched []string
		for t, q := range m.quality {
			got += weights[t] * q
			if q > 0 {
				covered += weights[t]
				matched = append(matched, terms[t])
			}
		}
		enough := covered/all >= minCoverage || len(matched) > 1 && covered >= evidence
		if len(matched) == 0 || !enough {
			continue
		}
		// A long section matches more words by chance.
		score := got / (0.75 + 0.25*min(float64(m.length)/average, 4))
		if m.entry.kind == "decision" {
			score *= 1.1
		}
		if m.entry.conflict {
			score *= 0.9
		}
		line, extract := m.entry.extract(matched)
		results = append(results, result{
			Path: m.entry.path, Line: line, Kind: m.entry.kind, In: m.entry.owner, Date: m.entry.date,
			Status: hideSecrets(m.entry.status), SupersededBy: hideSecrets(m.entry.supersededBy), Conflict: m.entry.conflict,
			Extract: extract, Matches: matched, score: score,
		})
	}
	slices.SortStableFunc(results, func(a, b result) int {
		return cmp.Or(
			cmp.Compare(a.retired(), b.retired()),
			cmp.Compare(b.score, a.score),
			cmp.Compare(b.Date, a.Date),
		)
	})
	return results, unknown
}

func (r result) retired() int {
	if r.Status == "superseded" || r.Status == "rejected" {
		return 1
	}
	return 0
}

// extract is the line of the entry that matches most terms, cut to the part around them, with the section's heading.
func (e *entry) extract(terms []string) (line int, text string) {
	count := func(text string) int {
		n := 0
		all := words(text)
		for _, term := range terms {
			if slices.ContainsFunc(all, func(word string) bool { return matchWord(term, word) > 0 }) {
				n++
			}
		}
		return n
	}
	// Together, because a key has many lines. Only here, because doing it for every note is slow.
	var all []string
	for _, l := range e.lines {
		all = append(all, l.text)
	}
	lines := slices.Clone(e.lines)
	for i, text := range strings.Split(hideSecrets(strings.Join(all, "\n")), "\n") {
		lines[i].text = text
	}
	best := lines[0]
	bestCount := count(best.text)
	for _, l := range lines[1:] {
		if n := count(l.text); n > bestCount || best.text == "" {
			best, bestCount = l, n
		}
	}
	text = plain(best.text)
	title := plain(hideSecrets(e.heading))
	if len([]rune(title)) > 80 {
		title = string([]rune(title)[:79]) + "…"
	}
	room := extractRunes
	if title != "" {
		room -= len([]rune(title)) + 2
	}

	runes := []rune(text)
	if len(runes) > room {
		// The start says most. Move on only when another part has more of the words.
		start, startCount := 0, count(string(runes[:wordEnd(runes, room)]))
		for i := 1; i < len(runes); i++ {
			if runes[i-1] != ' ' || i < start+40 {
				continue // begin at a word, and look only at parts that differ enough
			}
			// Look at the first two thirds, so that some text follows the words.
			if n := count(string(runes[i:wordEnd(runes, i+room*2/3)])); n > startCount {
				start, startCount = i, n
			}
		}
		end := wordEnd(runes, start+room)
		text = strings.TrimSpace(string(runes[start:end]))
		if start > 0 {
			text = "…" + text
		}
		if end < len(runes) {
			text += "…"
		}
	}
	switch {
	case title == "":
		return best.number, text
	case text == "":
		return best.number, title
	}
	return best.number, title + ": " + text
}

// wordEnd is the last place at or before end where a word ends, unless that word is very long.
func wordEnd(text []rune, end int) int {
	if end >= len(text) {
		return len(text)
	}
	for i := end; i > end-40 && i > 0; i-- {
		if text[i] == ' ' {
			return i
		}
	}
	return end
}

// plain puts a text on one line and drops control characters, which a terminal would act on.
func plain(text string) string {
	return strings.Join(strings.Fields(strings.Map(func(r rune) rune {
		if unicode.IsControl(r) && !unicode.IsSpace(r) {
			return -1
		}
		return r
	}, text)), " ")
}

func (a findAnswer) text() string {
	var b strings.Builder
	where := strings.Join(a.Searched, ", ")
	if len(a.Searched) > 3 {
		where = fmt.Sprintf("%d places", len(a.Searched))
	}
	switch a.Outcome {
	case "unavailable":
		return fmt.Sprintf("unavailable: no readable Brain at %s\n", a.Vault)
	case "ambiguous":
		fmt.Fprintf(&b, "ambiguous: this folder matches %d projects. Choose one with --project\n", len(a.Projects))
		for _, p := range a.Projects {
			fmt.Fprintf(&b, "%s  %s\n", p.title(), p.Path)
		}
		return b.String()
	case "skip":
		b.WriteString("skip: nothing relevant")
		if where != "" {
			b.WriteString(" in " + where)
		}
		b.WriteString("\n")
	default:
		var shown strings.Builder
		n := 0
		for _, r := range a.Results {
			text := r.text()
			if n > 0 && shown.Len()+len(text) > maxOutput-200 { // the rest is for the lines around the results
				break
			}
			shown.WriteString(text)
			n++
		}
		fmt.Fprintf(&b, "retrieve: %d of %d matches in %s\n\n%s", n, a.Total, where, shown.String())
	}
	if len(a.Unknown) > 0 && a.Outcome == "retrieve" {
		fmt.Fprintf(&b, "\nIn no note: %s\n", strings.Join(a.Unknown[:min(len(a.Unknown), 5)], ", "))
	}
	if len(a.Elsewhere) > 0 {
		var others []string
		for _, c := range a.Elsewhere[:min(len(a.Elsewhere), 4)] {
			others = append(others, fmt.Sprintf("%s (%d)", c.In, c.Count))
		}
		if more := len(a.Elsewhere) - len(others); more > 0 {
			others = append(others, fmt.Sprintf("%d more", more))
		}
		fmt.Fprintf(&b, "\nAlso in: %s. Add --all to see them.\n", strings.Join(others, ", "))
	}
	return b.String()
}

func (r result) text() string {
	facts := []string{r.Kind, cmp.Or(r.Date, "undated")}
	switch {
	case r.SupersededBy != "":
		facts = append(facts, "superseded by "+plain(r.SupersededBy))
	case r.Status != "":
		facts = append(facts, plain(r.Status))
	case r.Kind == "decision":
		facts = append(facts, "no status")
	}
	if r.Conflict {
		facts = append(facts, "conflict copy")
	}
	return fmt.Sprintf("%s:%d  %s\n  %s\n  matches: %s\n", r.Path, r.Line, strings.Join(facts, ", "), r.Extract, strings.Join(r.Matches, ", "))
}
