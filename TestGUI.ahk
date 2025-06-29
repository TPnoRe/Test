PSLinkGUI := Gui("+AlwaysOnTop")
PSLinkGUI.SetFont("s8 bold", "Segoe UI")

PSLinkGUI.Add("Text", "x10 y8 cWhite", "Private Server Link")
PSLinkBox := PSLinkGUI.Add("Edit", "x10 y25 w280", "")

SavePSLinkButton := PSLinkGUI.Add("Button", "x10 y60 w120 +BackgroundTrans", "Save Link")

ConnectPSButton := PSLinkGUI.Add("Button", "x150 y60 w140 +BackgroundTrans", "Connect to PS")

PSLinkGUI.BackColor := "0c000a"
PSLinkGUI.MarginX := 20
PSLinkGUI.MarginY := 20
PSLinkGUI.OnEvent("Close", (*) => PSLinkGUI.Hide())
PSLinkGUI.Title := "Private Server Link Settings"

PSLinkGUI.Show("w300 h150")
