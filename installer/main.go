package main

import (
	"archive/zip"
	"bufio"
	"bytes"
	"crypto/sha256"
	"embed"
	"encoding/hex"
	"encoding/json"
	"fmt"
	"io"
	"io/fs"
	"net/http"
	"os"
	"path"
	"path/filepath"
	"sort"
	"strconv"
	"strings"
	"time"
)

//go:embed all:payload
var payload embed.FS

// Set at build time (-ldflags "-X main.Version=...").
var Version = "1.0.4"

// Default place to look for updates. Can be overridden without a rebuild by putting the
// address into a file named update_url.txt next to this program.
var DefaultManifestURL = ""

const (
	versionFile  = "scripts/viral_version.txt"
	configFile   = "scripts/lib/viral_config.luau"
	defaultsFile = "scripts/lib/viral_config.defaults.txt"
	maxZip       = 20 << 20
)

var in = bufio.NewReader(os.Stdin)

func ask(prompt string) string {
	fmt.Print(prompt)
	s, _ := in.ReadString('\n')
	return strings.TrimSpace(s)
}

func yes(prompt string) bool {
	a := strings.ToLower(ask(prompt + " (y/n): "))
	return a == "y" || a == "yes" || a == "j" || a == "ja"
}

func exists(p string) bool { _, err := os.Stat(p); return err == nil }

func isGameDir(d string) bool { return exists(filepath.Join(d, "vise.ini")) }

// Look for the VODKA folder (the one that contains vise.ini) near this program.
func findGameDir() string {
	var bases []string
	if exe, err := os.Executable(); err == nil {
		bases = append(bases, filepath.Dir(exe))
	}
	if wd, err := os.Getwd(); err == nil {
		bases = append(bases, wd)
	}
	seen := map[string]bool{}
	for _, b := range bases {
		a := b
		for i := 0; i < 5; i++ {
			if !seen[a] {
				seen[a] = true
				if isGameDir(a) {
					return a
				}
				if c := filepath.Join(a, "vodka-win64"); isGameDir(c) {
					return c
				}
				if ents, err := os.ReadDir(a); err == nil {
					for _, e := range ents {
						if e.IsDir() {
							if c := filepath.Join(a, e.Name(), "vodka-win64"); isGameDir(c) {
								return c
							}
						}
					}
				}
			}
			p := filepath.Dir(a)
			if p == a {
				break
			}
			a = p
		}
	}
	return ""
}

func chooseGameDir() string {
	if d := findGameDir(); d != "" {
		fmt.Println("Found your game folder:")
		fmt.Println("  " + d)
		if yes("Use this folder?") {
			return d
		}
	}
	for {
		fmt.Println()
		fmt.Println("Type or paste the path of your \"vodka-win64\" folder")
		fmt.Println("(tip: drag the folder into this window). Empty = cancel.")
		p := strings.Trim(ask("> "), "\"' ")
		if p == "" {
			return ""
		}
		if isGameDir(p) {
			return p
		}
		fmt.Println("That folder has no vise.ini, so it does not look like the VODKA folder with VISE.")
	}
}

func embeddedFiles() (map[string][]byte, error) {
	files := map[string][]byte{}
	err := fs.WalkDir(payload, "payload", func(p string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() {
			return err
		}
		b, err := payload.ReadFile(p)
		if err != nil {
			return err
		}
		files[strings.TrimPrefix(p, "payload/")] = b
		return nil
	})
	return files, err
}

func writeFile(game, rel string, data []byte) error {
	dst := filepath.Join(game, filepath.FromSlash(rel))
	if err := os.MkdirAll(filepath.Dir(dst), 0o755); err != nil {
		return err
	}
	tmp := dst + ".tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return err
	}
	return os.Rename(tmp, dst)
}

// Settings: the new file brings new settings and new default values, but every value you changed
// yourself is kept. The old file is always saved as a .bak first.
func mergedConfig(game string, files map[string][]byte) (map[string][]byte, string) {
	nw, ok := files[configFile]
	if !ok {
		return files, ""
	}
	dst := filepath.Join(game, filepath.FromSlash(configFile))
	old, err := os.ReadFile(dst)
	out := map[string][]byte{}
	for k, v := range files {
		out[k] = v
	}
	out[defaultsFile] = nw // remember what the shipped defaults were
	if err != nil {
		return out, ""
	}
	def, derr := os.ReadFile(filepath.Join(game, filepath.FromSlash(defaultsFile)))
	if derr != nil {
		if emb, e := embeddedFiles(); e == nil && emb[configFile] != nil {
			def = emb[configFile] // first update: compare against what this installer shipped
		} else {
			def = old
		}
	}
	merged, kept, added := mergeConfig(string(old), string(def), string(nw))
	out[configFile] = []byte(merged)
	msg := fmt.Sprintf("Settings: kept %d of your own values, %d new settings added.", kept, added)
	if !bytes.Equal([]byte(norm(string(old))), []byte(norm(merged))) {
		bak := dst + ".bak-" + time.Now().Format("20060102-150405")
		if os.WriteFile(bak, old, 0o644) == nil {
			msg += "\nYour old settings file was saved as: " + bak
		}
	}
	return out, msg
}

func installFiles(game string, files map[string][]byte, version string) error {
	files, msg := mergedConfig(game, files)
	names := make([]string, 0, len(files))
	for n := range files {
		names = append(names, n)
	}
	sort.Strings(names)
	for _, n := range names {
		if err := writeFile(game, n, files[n]); err != nil {
			return fmt.Errorf("could not write %s: %w", n, err)
		}
	}
	if msg != "" {
		fmt.Println(msg)
	}
	return writeFile(game, versionFile, []byte(version+"\n"))
}

func installedVersion(game string) string {
	b, err := os.ReadFile(filepath.Join(game, filepath.FromSlash(versionFile)))
	if err != nil {
		return ""
	}
	return strings.TrimSpace(string(b))
}

func doInstall(game string) {
	files, err := embeddedFiles()
	if err != nil || len(files) == 0 {
		fmt.Println("Installer is damaged (no files inside).")
		return
	}
	if err := installFiles(game, files, Version); err != nil {
		fmt.Println("Install failed:", err)
		return
	}
	fmt.Printf("\nInstalled Viral %s (%d files).\n", Version, len(files)+1)
	fmt.Println("Start the game. vise.log should show: [viral] loaded")
	fmt.Println("If the game is already running, the mod loads by itself within a few seconds.")
}

func doUninstall(game string) {
	if !yes("Remove Viral from this game folder?") {
		return
	}
	n := 0
	rm := func(p string) {
		if os.Remove(p) == nil {
			n++
		}
	}
	for _, rel := range []string{"scripts/viral.luau", "scripts/viral_posts_README.md", versionFile, defaultsFile} {
		rm(filepath.Join(game, filepath.FromSlash(rel)))
	}
	if m, _ := filepath.Glob(filepath.Join(game, "scripts", "lib", "viral_*.luau")); m != nil {
		for _, f := range m {
			rm(f)
		}
	}
	fmt.Printf("Removed %d files. Backups (*.bak-*) and your saved fame in the save game were not touched.\n", n)
}

// ---- updates ---------------------------------------------------------------------------

type manifest struct {
	Version string `json:"version"`
	URL     string `json:"url"`
	SHA256  string `json:"sha256"`
	Notes   string `json:"notes"`
}

func manifestURL() string {
	if exe, err := os.Executable(); err == nil {
		if b, err := os.ReadFile(filepath.Join(filepath.Dir(exe), "update_url.txt")); err == nil {
			if s := strings.TrimSpace(strings.SplitN(string(b), "\n", 2)[0]); s != "" {
				return s
			}
		}
	}
	return DefaultManifestURL
}

func parseVer(s string) []int {
	var out []int
	for _, p := range strings.Split(strings.TrimPrefix(strings.TrimSpace(s), "v"), ".") {
		n, _ := strconv.Atoi(p)
		out = append(out, n)
	}
	return out
}

func newer(a, b string) bool { // a newer than b
	x, y := parseVer(a), parseVer(b)
	for i := 0; i < 4; i++ {
		var p, q int
		if i < len(x) {
			p = x[i]
		}
		if i < len(y) {
			q = y[i]
		}
		if p != q {
			return p > q
		}
	}
	return false
}

func get(url string, limit int64) ([]byte, error) {
	if !strings.HasPrefix(url, "https://") {
		return nil, fmt.Errorf("only https addresses are allowed")
	}
	c := &http.Client{Timeout: 30 * time.Second,
		CheckRedirect: func(req *http.Request, via []*http.Request) error {
			if req.URL.Scheme != "https" || len(via) > 5 {
				return fmt.Errorf("redirect not allowed")
			}
			return nil
		}}
	r, err := c.Get(url)
	if err != nil {
		return nil, err
	}
	defer r.Body.Close()
	if r.StatusCode != 200 {
		return nil, fmt.Errorf("server answered %s", r.Status)
	}
	b, err := io.ReadAll(io.LimitReader(r.Body, limit+1))
	if err != nil {
		return nil, err
	}
	if int64(len(b)) > limit {
		return nil, fmt.Errorf("download too large")
	}
	return b, nil
}

// Only Viral's own files under scripts/ are ever taken from an update package.
func updateFiles(zipBytes []byte) (map[string][]byte, error) {
	zr, err := zip.NewReader(bytes.NewReader(zipBytes), int64(len(zipBytes)))
	if err != nil {
		return nil, err
	}
	files := map[string][]byte{}
	for _, f := range zr.File {
		if f.FileInfo().IsDir() {
			continue
		}
		name := strings.ReplaceAll(f.Name, "\\", "/")
		i := strings.Index("/"+name, "/scripts/")
		if i < 0 {
			continue
		}
		rel := path.Clean(name[i:]) // keeps "scripts/..."
		if rel != "" && strings.HasPrefix(rel, "/") {
			rel = rel[1:]
		}
		if !strings.HasPrefix(rel, "scripts/") || strings.Contains(rel, "..") {
			continue
		}
		base := path.Base(rel)
		ext := path.Ext(base)
		if !strings.HasPrefix(base, "viral") || (ext != ".luau" && ext != ".md") {
			continue
		}
		if d := path.Dir(rel); d != "scripts" && d != "scripts/lib" {
			continue
		}
		rc, err := f.Open()
		if err != nil {
			return nil, err
		}
		b, err := io.ReadAll(io.LimitReader(rc, 5<<20))
		rc.Close()
		if err != nil {
			return nil, err
		}
		files[rel] = b
	}
	if len(files) == 0 {
		return nil, fmt.Errorf("the package has no Viral files")
	}
	return files, nil
}

func doUpdate(game string) {
	url := manifestURL()
	if url == "" {
		fmt.Println("Updates are not set up in this installer yet (no update address).")
		fmt.Println("If you were given an address, put it in a text file named update_url.txt")
		fmt.Println("next to this program and try again.")
		return
	}
	fmt.Println("Checking for updates...")
	b, err := get(url, 1<<20)
	if err != nil {
		fmt.Println("Could not check for updates:", err)
		return
	}
	var m manifest
	if err := json.Unmarshal(b, &m); err != nil || m.Version == "" || m.URL == "" {
		fmt.Println("The update information is not valid.")
		return
	}
	cur := installedVersion(game)
	if cur == "" {
		cur = "0"
	}
	if !newer(m.Version, cur) {
		fmt.Printf("You are up to date (installed: %s).\n", installedVersion(game))
		return
	}
	fmt.Printf("New version available: %s (installed: %s)\n", m.Version, installedVersion(game))
	if m.Notes != "" {
		fmt.Println("What is new: " + m.Notes)
	}
	if !yes("Download and install it now?") {
		return
	}
	zb, err := get(m.URL, maxZip)
	if err != nil {
		fmt.Println("Download failed:", err)
		return
	}
	sum := sha256.Sum256(zb)
	if m.SHA256 == "" || !strings.EqualFold(hex.EncodeToString(sum[:]), strings.TrimSpace(m.SHA256)) {
		fmt.Println("The downloaded file does not match its checksum. Nothing was installed.")
		return
	}
	files, err := updateFiles(zb)
	if err != nil {
		fmt.Println("Update package problem:", err)
		return
	}
	if err := installFiles(game, files, m.Version); err != nil {
		fmt.Println("Update failed:", err)
		return
	}
	fmt.Printf("Updated to Viral %s.\n", m.Version)
}

func main() {
	fmt.Printf("Viral - Social Media Manhunt  (installer %s, BETA)\n", Version)
	fmt.Println("Unofficial fan-made mod. Not affiliated with Rockstar Games or Take-Two.")
	fmt.Println("Created by Sonur11")
	fmt.Println()
	game := chooseGameDir()
	if game == "" {
		fmt.Println("Cancelled.")
		ask("Press Enter to close.")
		return
	}
	for {
		iv := installedVersion(game)
		fmt.Println()
		if iv == "" {
			fmt.Println("Viral is not installed here yet.")
		} else {
			fmt.Println("Installed version: " + iv)
		}
		fmt.Println("  1) Install / repair")
		fmt.Println("  2) Check for updates")
		fmt.Println("  3) Uninstall")
		fmt.Println("  4) Exit")
		switch ask("Choose 1-4: ") {
		case "1":
			doInstall(game)
		case "2":
			doUpdate(game)
		case "3":
			doUninstall(game)
		case "4", "":
			return
		}
	}
}
