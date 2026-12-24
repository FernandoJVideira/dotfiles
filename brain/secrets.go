package main

import (
	"regexp"
	"strings"
)

// secretKinds are forms that only a credential has.
var secretKinds = []struct {
	name    string
	pattern *regexp.Regexp
}{
	{"private key", regexp.MustCompile(`-----BEGIN [A-Z ]*PRIVATE KEY`)},
	{"GitHub token", regexp.MustCompile(`\b(gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,})`)},
	{"GitLab token", regexp.MustCompile(`\bglpat-[A-Za-z0-9_-]{16,}`)},
	{"npm token", regexp.MustCompile(`\bnpm_[A-Za-z0-9]{20,}`)},
	{"AWS key", regexp.MustCompile(`\b(AKIA|ASIA)[A-Z0-9]{16}\b`)},
	{"Google key", regexp.MustCompile(`\bAIza[A-Za-z0-9_-]{30,}`)},
	{"Slack token", regexp.MustCompile(`\bxox[abeprs]-[A-Za-z0-9-]{10,}`)},
	{"API key", regexp.MustCompile(`\bsk[-_][A-Za-z0-9_-]{20,}`)},
	{"Proton Pass token", regexp.MustCompile(`\bpst_[A-Za-z0-9]{16,}`)},
	{"age key", regexp.MustCompile(`\bAGE-SECRET-KEY-1[A-Z0-9]{20,}`)},
	{"web token", regexp.MustCompile(`\beyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}(\.[A-Za-z0-9_-]+)?`)},
	{"password in an address", regexp.MustCompile(`://[^/\s:@]+:[^/\s@$<{*]{3,}@`)},
}

// A name such as `password` followed by a value. The value decides: a sentence about a password is no secret.
var namedSecret = regexp.MustCompile(
	`(?i)(?:password|passwd|passphrase|secret|token|api[_-]?key|access[_-]?key|private[_-]?key)["'\x60]?\s*[:=]\s*["'\x60]?([^\s"'\x60,;]{8,})`)

type secretFinding struct {
	line int
	kind string
}

// findSecrets returns where a text looks like it holds a credential. It never returns the credential.
func findSecrets(text string) []secretFinding {
	var found []secretFinding
	for i, line := range strings.Split(text, "\n") {
		kind := ""
		for _, k := range secretKinds {
			if k.pattern.MatchString(line) {
				kind = k.name
				break
			}
		}
		if kind == "" {
			for _, m := range namedSecret.FindAllStringSubmatch(line, -1) {
				if looksRandom(m[1]) {
					kind = "password or token"
				}
			}
		}
		if kind != "" {
			found = append(found, secretFinding{i + 1, kind})
		}
	}
	return found
}

// privateKey is a whole key. One that does not end takes the rest of the text with it.
var privateKey = regexp.MustCompile(`(?s)-----BEGIN [A-Z ]*PRIVATE KEY.*?(-----END [A-Z ]*PRIVATE KEY( BLOCK)?-*|\z)`)

// hideSecrets puts the kind of a credential in its place, for text that an agent gets. The lines keep their numbers.
func hideSecrets(text string) string {
	hidden := func(kind string) string { return "[hidden: " + kind + "]" }
	text = privateKey.ReplaceAllStringFunc(text, func(key string) string {
		return hidden("private key") + strings.Repeat("\n", strings.Count(key, "\n"))
	})
	for _, k := range secretKinds {
		text = k.pattern.ReplaceAllStringFunc(text, func(match string) string {
			// Around a password in an address, so that the address can still be read.
			value := strings.TrimSuffix(strings.TrimPrefix(match, "://"), "@")
			return strings.Replace(match, value, hidden(k.name), 1)
		})
	}

	var b strings.Builder
	done := 0
	for _, m := range namedSecret.FindAllStringSubmatchIndex(text, -1) {
		if m[2] < done || !looksRandom(text[m[2]:m[3]]) {
			continue
		}
		b.WriteString(text[done:m[2]] + hidden("password or token"))
		// The pattern stops at a comma, which a password can have.
		done = len(text)
		if end := strings.IndexAny(text[m[3]:], " \t\r\n\"'`"); end >= 0 {
			done = m[3] + end
		}
	}
	return b.String() + text[done:]
}

// looksRandom tells a value from a word, a path or a placeholder: it has letters and digits and none of the
// characters that those have.
func looksRandom(value string) bool {
	return strings.ContainsAny(value, "0123456789") &&
		strings.ContainsAny(strings.ToLower(value), "abcdefghijklmnopqrstuvwxyz") &&
		!strings.ContainsAny(value, "/<>{}()[]") && !strings.HasPrefix(value, "$")
}
