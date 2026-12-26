package module

import "strings"

// Define o schema dos serviços de usuário
#Service: {
	name:        string
	command:     [...string]
	description: string | *name
	keepAlive:   bool | *true
	restartSec:  int | *5
}

options: user_services: {
	enable: bool | *true
	services: [string]: #Service
}

file: home: {
	if options.user_services.enable {
		if runtime.goos == "darwin" {
			for name, svc in options.user_services.services {
				"Library/LaunchAgents/user_service.\(name).plist": {
					type: "text"
					values: content: """
						<?xml version="1.0" encoding="UTF-8"?>
						<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
						<plist version="1.0">
						<dict>
						    <key>Label</key>
						    <string>user_service.\(name)</string>
						    <key>ProgramArguments</key>
						    <array>
						        \(strings.Join([for arg in svc.command { "<string>\(arg)</string>" }], "\n        "))
						    </array>
						    <key>RunAtLoad</key>
						    <true/>
						    <key>KeepAlive</key>
						    <true/>
						    <key>StandardOutPath</key>
						    <string>\(runtime.home)/.config/user-services/\(name).stdout.log</string>
						    <key>StandardErrorPath</key>
						    <string>\(runtime.home)/.config/user-services/\(name).stderr.log</string>
						</dict>
						</plist>
						""" + "\n"
				}
			}
		}

		if runtime.goos == "linux" {
			for name, svc in options.user_services.services {
				let cmdStr = strings.Join(svc.command, " ")
				let keepAlive = svc.keepAlive | *true
				let restartSec = svc.restartSec | *5
				let description = svc.description | *name
				let restartPolicy = [if keepAlive {"always"}, "no"][0]
				
				".config/systemd/user/\(name).service": {
					type: "text"
					values: content: """
						[Unit]
						Description=\(description)
						After=network.target

						[Service]
						ExecStart=\(cmdStr)
						Restart=\(restartPolicy)
						RestartSec=\(restartSec)

						[Install]
						WantedBy=default.target
						""" + "\n"
				}
				
				".config/systemd/user/default.target.wants/\(name).service": {
					type: "text"
					values: content: """
						[Unit]
						Description=\(description)
						After=network.target

						[Service]
						ExecStart=\(cmdStr)
						Restart=\(restartPolicy)
						RestartSec=\(restartSec)

						[Install]
						WantedBy=default.target
						""" + "\n"
				}
			}
		}
	}
}
