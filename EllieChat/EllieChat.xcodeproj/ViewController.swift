// In ViewController.swift, problematic force casting:
if (message.body as! String != "open-preferences") {
    return
}

// Should be:
guard let messageBody = message.body as? String else { return }
if messageBody != "open-preferences" {
    return
}
