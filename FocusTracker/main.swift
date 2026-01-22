import AppKit

NSLog("main.swift starting")

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.run()
