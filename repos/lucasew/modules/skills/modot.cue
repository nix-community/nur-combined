package module

import "strings"

options: skills: {
	root: string | *".agents/skills"
	items: [string]: {
		from:        string
		version:     string | *"HEAD"
		origin:      string | *"skills"
		destination: string | *""
	}
}

#steps: "10_require": {
	op:       "require"
	patterns: skill: "SKILL.md"
}

inputs: {
	for name, src in options.skills.items if !strings.HasPrefix(src.from, "self") {
		"skills_\(name)": {
			from:    src.from
			version: src.version | *"HEAD"
		}
	}
}

file: home: {
	for name, value in options.skills.items {
		let root = options.skills.root | *".agents/skills"
		let dest = value.destination | *""
		let origin = value.origin | *"skills"
		let path = [
			if dest == "" {root},
			if dest != "" {"\(root)/\(dest)"},
		][0]
		let ref = [
			if strings.HasPrefix(value.from, "self") {"self:\(origin)"},
			if !strings.HasPrefix(value.from, "self") {"skills_\(name):\(origin)"},
		][0]
		"\(path)": {
			type:   "place"
			source: "\(name)": ref
			steps:  #steps
		}
	}
}
