#Requires AutoHotkey v2.0
gui := Gui("+AlwaysOnTop", "Private Test GUI")
gui.SetFont("s10 bold", "Segoe UI")
gui.BackColor := "1b1b2f"
gui.Add("Text", "x10 y10 cWhite", "Loaded from GitHub Private Repo")
gui.Add("Button", "x10 y40 w150", "OK").OnEvent("Click", (*) => ExitApp())
gui.Show()
