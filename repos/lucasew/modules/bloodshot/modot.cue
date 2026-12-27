package module

options: {}

// Bloodshot ships standalone CLI builds (macOS arm64 and Linux x86_64) on
// GitHub releases.
lazy_tools: {
	bloodshot: {
		ref: "github:anomalyco/bloodshot"
		global: true
		bins: ["bloodshot"]
	}
}
