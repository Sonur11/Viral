package main

import (
	"regexp"
	"strings"
)

var keyLine = regexp.MustCompile(`^Config\.([A-Za-z0-9_]+)\s*=`)

type cfgBlock struct {
	key, body string
	tail      []string
}

type cfgDoc struct {
	header string
	blocks []cfgBlock
	footer string
}

func norm(s string) string {
	s = strings.ReplaceAll(s, "\r\n", "\n")
	lines := strings.Split(s, "\n")
	for i, l := range lines {
		lines[i] = strings.TrimRight(l, " \t")
	}
	return strings.Join(lines, "\n")
}

// Splits a viral_config.luau into: header, one block per "Config.NAME = ..." (a value can span
// many lines), and the footer from the final "return" on. Comment/blank lines right after a block
// belong to the file layout, not to the value.
func parseConfig(text string) cfgDoc {
	lines := strings.Split(norm(text), "\n")
	var d cfgDoc
	first, end := -1, len(lines)
	for i, l := range lines {
		if first < 0 && keyLine.MatchString(l) {
			first = i
		}
		if strings.HasPrefix(l, "return") {
			end = i
			break
		}
	}
	if first < 0 {
		d.header = strings.Join(lines, "\n")
		return d
	}
	d.header = strings.Join(lines[:first], "\n")
	if end < len(lines) {
		d.footer = strings.Join(lines[end:], "\n")
	}
	var starts []int
	for i := first; i < end; i++ {
		if keyLine.MatchString(lines[i]) {
			starts = append(starts, i)
		}
	}
	for n, s := range starts {
		e := end
		if n+1 < len(starts) {
			e = starts[n+1]
		}
		t := e
		for t > s+1 && (strings.TrimSpace(lines[t-1]) == "" || strings.HasPrefix(lines[t-1], "--")) {
			t--
		}
		d.blocks = append(d.blocks, cfgBlock{
			key:  keyLine.FindStringSubmatch(lines[s])[1],
			body: strings.Join(lines[s:t], "\n"),
			tail: lines[t:e],
		})
	}
	return d
}

// mergeConfig: start from the NEW file (so new settings and new default values arrive), but keep
// every value that the user changed, meaning old differs from the old shipped default.
// Returns the merged text, how many of your values were kept and how many settings are new.
func mergeConfig(oldText, oldDefault, newText string) (string, int, int) {
	o, d, n := parseConfig(oldText), parseConfig(oldDefault), parseConfig(newText)
	ob := map[string]string{}
	for _, b := range o.blocks {
		ob[b.key] = b.body
	}
	db := map[string]string{}
	for _, b := range d.blocks {
		db[b.key] = b.body
	}
	kept, added := 0, 0
	var out []string
	out = append(out, n.header)
	for _, b := range n.blocks {
		body := b.body
		ov, inOld := ob[b.key]
		if !inOld {
			added++
		} else if dv, inDef := db[b.key]; inDef && ov != dv && ov != b.body {
			body = ov
			kept++
		}
		out = append(out, body)
		out = append(out, b.tail...)
	}
	if n.footer != "" {
		out = append(out, n.footer)
	}
	return strings.Join(out, "\n"), kept, added
}
