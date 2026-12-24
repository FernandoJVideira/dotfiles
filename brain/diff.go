package main

import (
	"fmt"
	"strings"
)

// diffLines shows how a text changes: every removed line with -, every added one with +, and up to two unchanged lines
// around them. Lines are never cut, because the owner approves what is shown here.
func diffLines(before, after string) string {
	const around = 2
	a, b := splitLines(before), splitLines(after)
	first := 0
	for first < len(a) && first < len(b) && a[first] == b[first] {
		first++
	}
	lastA, lastB := len(a), len(b)
	for lastA > first && lastB > first && a[lastA-1] == b[lastB-1] {
		lastA--
		lastB--
	}

	// common[i][j] is the number of lines that a[i:] and b[j:] have in common, in order, inside the changed part.
	x, y := a[first:lastA], b[first:lastB]
	common := make([][]int, len(x)+1)
	for i := range common {
		common[i] = make([]int, len(y)+1)
	}
	for i := len(x) - 1; i >= 0; i-- {
		for j := len(y) - 1; j >= 0; j-- {
			if x[i] == y[j] {
				common[i][j] = common[i+1][j+1] + 1
			} else {
				common[i][j] = max(common[i+1][j], common[i][j+1])
			}
		}
	}

	type change struct {
		sign byte
		text string
	}
	var all []change
	for _, line := range a[:first] {
		all = append(all, change{' ', line})
	}
	for i, j := 0, 0; i < len(x) || j < len(y); {
		switch {
		case i < len(x) && j < len(y) && x[i] == y[j]:
			all = append(all, change{' ', x[i]})
			i++
			j++
		case j == len(y) || i < len(x) && common[i+1][j] >= common[i][j+1]:
			all = append(all, change{'-', x[i]})
			i++
		default:
			all = append(all, change{'+', y[j]})
			j++
		}
	}
	for _, line := range a[lastA:] {
		all = append(all, change{' ', line})
	}

	near := make([]bool, len(all))
	for i, c := range all {
		if c.sign != ' ' {
			for k := max(0, i-around); k <= min(len(all)-1, i+around); k++ {
				near[k] = true
			}
		}
	}
	var out strings.Builder
	skipped := false
	for i, c := range all {
		if !near[i] {
			skipped = true
			continue
		}
		if skipped {
			out.WriteString("  …\n")
			skipped = false
		}
		fmt.Fprintf(&out, "%c %s\n", c.sign, c.text)
	}
	return out.String()
}

func splitLines(text string) []string {
	if text == "" {
		return nil
	}
	return strings.Split(strings.TrimSuffix(text, "\n"), "\n")
}
